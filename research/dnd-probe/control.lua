local E = defines.events

local function xy(v)
  return v and (v.x .. "," .. v.y) or "-"
end

local function trace(p, kind, el, cursor)
  local s = storage[p.index]
  if not s then return end
  s.serial = s.serial + 1
  log(("PROBE %d #%d %s %s cursor=%s root=%s nested=%s scale=%s pulse=%s arrow=%s"):format(
    game.tick, s.serial, kind, el and el.valid and el.name or "-", xy(cursor),
    xy(s.root.location), xy(s.zone.location), p.display_scale, tostring(s.pulse), xy(s.arrow.location)))
end

local function add(parent, kind, name, caption, w, h)
  local el = parent.add{type=kind, name=name, caption=caption, raise_hover_events=true}
  el.style.size = {w,h}
  return el
end

local function clear(s)
  s.pressed, s.left = nil, false
  if s.refresh then s.refresh.destroy() s.refresh=nil end
  if s.outside then s.outside.destroy() s.outside=nil end
end

local function build(p)
  local screen = p.gui.screen
  local root = screen.add{type="frame", direction="vertical", name="probe", raise_hover_events=true}
  root.location = {180,120}
  local title = add(root, "label", "title", "DnD probe   /   Shift+P = mark", 356,24)
  title.drag_target = root
  local buttons = root.add{type="flow"}
  add(buttons, "button", "pulse", "Pulse: off", 110,28)
  add(buttons, "button", "overlay", "Overlay", 82,28)
  add(buttons, "button", "scroll", "Scroll", 76,28)
  add(buttons, "button", "single", "Single", 90,28)
  local pane = root.add{type="scroll-pane",name="pane",raise_hover_events=true,
    horizontal_scroll_policy="never", vertical_scroll_policy="always"}
  pane.style.size = {390,244}
  local zone
  for i=1,9 do
    local z = add(pane, "button", "zone"..i, "---- "..i.." ----", 356,24)
    z.style="dnd_probe_native"
    z.style.size={356,24}
    if i==1 then zone=z end
    local row = pane.add{type="flow", name="row"..i, raise_hover_events=true}
    local kind = i%2==1 and "button" or "label"
    add(row,kind,"handle"..i,":: "..i,64,32)
    add(row,"label","body"..i,kind,285,32)
  end
  local arrow = screen.add{type="label", name="probe_arrow", caption=">>>", ignored_by_interaction=true}
  arrow.style.font_color = {1,0.8,0}
  arrow.location = {200,206}
  arrow.bring_to_front()
  storage[p.index] = {root=root, zone=zone, arrow=arrow, serial=0, pulse=false, anchors={}}
  trace(p,"ready-"..script.active_mods.base,arrow)
end

script.on_event(E.on_player_created, function(e) build(game.get_player(e.player_index)) end)
script.on_event("dnd-probe-down",function(e)
  local p = game.get_player(e.player_index)
  trace(p,"down",e.element,e.cursor_display_location)
  local s = storage[p.index]
  if s then
    clear(s)
    if e.element==s.root.title then
      s.poll_until=e.tick+180
      s.last=xy(s.root.location)
    elseif e.element and e.element.valid and e.element.name:match("^handle") then
      s.pressed=e.element
      s.timeout=e.tick+1800
      s.outside=add(p.gui.screen,"empty-widget","outside","",10000,10000)
      s.outside.location={0,0}
      s.root.bring_to_front()
      s.arrow.bring_to_front()
    end
  end
end)
script.on_event("dnd-probe-mark",function(e)
  local p=game.get_player(e.player_index)
  local s=storage[p.index]
  if s then
    s.arrow.location=e.cursor_display_location
    s.arrow.bring_to_front()
    trace(p,"mark",e.element,e.cursor_display_location)
  end
end)
script.on_event({E.on_gui_hover,E.on_gui_leave,E.on_gui_click,E.on_gui_location_changed,
  E.on_player_display_scale_changed},function(e)
  local p = game.get_player(e.player_index)
  local s = storage[p.index]
  if not s then return end
  local el = e.element
  trace(p,script.get_event_name(e.name),el,e.cursor_display_location)
  -- Optional experiment. Click zones to calibrate their screen positions.
  -- Keep this disabled during the A/B pulse comparison.
  if el and el.valid and s.single and el.name:match("^zone") then
    if e.name==E.on_gui_click then
      s.anchors[el.name]=e.cursor_display_location
    elseif e.name==E.on_gui_hover then
      el.caption=">>> "..el.name.." <<<"
      if s.anchors[el.name] then
        s.arrow.location=s.anchors[el.name]
        s.arrow.bring_to_front()
      end
      trace(p,"single",el)
    elseif e.name==E.on_gui_leave then
      el.caption="---- "..el.name:sub(5).." ----"
    end
  end
  if e.name==E.on_gui_leave and el==s.pressed then s.left=true end
  if e.name==E.on_gui_hover and s.left then
    trace(p,"candidate",el)
    clear(s)
  end
  if e.name==E.on_gui_click then
    clear(s)
    if not el.valid then return end
    if el.name=="pulse" then
      s.pulse=not s.pulse
      el.caption=s.pulse and "Pulse: on" or "Pulse: off"
    elseif el.name=="overlay" then
      s.arrow.visible=not s.arrow.visible
    elseif el.name=="single" then
      s.single=not s.single
      el.caption=s.single and "Single +" or "Single"
    elseif el.name=="scroll" then
      s.bottom=not s.bottom
      if s.bottom then s.root.pane.scroll_to_bottom() else s.root.pane.scroll_to_top() end
    end
  end
end)

script.on_event(E.on_tick,function(e)
  for index,s in pairs(storage) do
    if s.poll_until and e.tick<=s.poll_until and xy(s.root.location)~=s.last then
      s.last=xy(s.root.location)
      trace(game.get_player(index),"poll",s.root)
    end
    if s.pressed and (not s.pressed.valid or e.tick>s.timeout) then clear(s) end
    if s.left and s.pulse then
      if s.refresh then s.refresh.destroy() end
      s.refresh=game.get_player(index).gui.screen.add{type="empty-widget",ignored_by_interaction=true}
      s.refresh.style.size={1,1}
      s.refresh.location={-100,-100}
    end
  end
end)
