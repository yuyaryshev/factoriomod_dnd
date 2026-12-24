local dnd = require("dnd.control")
local E = defines.events

local function draw(frame, model)
  dnd.attach(frame)
  local body = frame.body
  body.clear()
  for _,id in ipairs({"queue","reserve"}) do
    local header = body.add{type="label",style="caption_label",
      caption={"",{"dnd."..id},"   ·   ",#model[id]}}
    header.style.top_margin=6
    local rows = body.add{type="flow",name=id,direction="vertical"}
    rows.style.vertical_spacing=0
    local list = dnd.sortable(rows,{id=id,group="parts"})
    for _,part in ipairs(model[id]) do
      local row = rows.add{type="flow",direction="horizontal"}
      row.style.vertical_align="center"
      row.style.horizontal_spacing=0
      local highlight=dnd.backdrop(row,356,32)
      local handle = row.add{type="button",caption="::",name="grip"}
      handle.style.size={40,32}
      row.add{type="sprite",sprite="item/"..part}.style.left_margin=4
      row.add{type="label",caption={"item-name."..part}}.style.left_margin=4
      dnd.item(list,{handle=handle,id=part,payload={part=part},highlight=highlight})
    end
  end
  frame.status.caption={"dnd.status",model.moves,model.last or {"dnd.hint"}}
end

local function open(p)
  local frame = p.gui.screen.dnd_demo
  if not frame then
    frame = p.gui.screen.add{type="frame",name="dnd_demo",direction="vertical"}
    local title = frame.add{type="flow"}
    title.style.vertical_align="center"
    title.add{type="label",style="frame_title",caption={"dnd.title"},ignored_by_interaction=true}
    local grip=title.add{type="empty-widget",style="draggable_space_header"}
    title.style.width=356
    grip.style.horizontally_stretchable=true
    grip.style.height=24
    grip.drag_target=frame
    title.add{type="sprite-button",name="dnd_close",style="frame_action_button",
              sprite="utility/close"}
    frame.add{type="flow",name="body",direction="vertical"}
    frame.add{type="label",name="status"}
    frame.location={180,120}
  end
  storage.models = storage.models or {}
  storage.models[p.index] = storage.models[p.index] or {
    queue={"iron-plate","copper-plate","iron-gear-wheel","electronic-circuit"},
    reserve={}, moves=0}
  draw(frame,storage.models[p.index])
  p.opened=frame
end

local function close(p)
  dnd.detach(p.index)
  local frame=p.gui.screen.dnd_demo
  if frame then frame.destroy() end
end

local function onMove(e)
  local model = storage.models[e.player_index]
  local part = table.remove(model[e.source],e.fromIndex)
  assert(part==e.payload.part)
  table.insert(model[e.target],e.toIndex,part)
  model.moves=model.moves+1
  model.last={"",{"dnd."..e.source}," ",e.fromIndex," → ",{"dnd."..e.target}," ",e.toIndex}
  log(("DND move %d %s %d -> %s %d %s"):format(
      model.moves,e.source,e.fromIndex,e.target,e.toIndex,part))
  draw(game.get_player(e.player_index).gui.screen.dnd_demo,model)
  dnd.confirm(e)
end

local handlers=dnd.handlers(onMove,{pulse=true})
for event,fn in pairs(handlers) do script.on_event(event,fn) end
script.on_event(E.on_gui_click,function(e)
  handlers[e.name](e)
  if e.element.valid and e.element.name=="dnd_close" then close(game.get_player(e.player_index)) end
end)
script.on_event(E.on_gui_closed,function(e)
  handlers[e.name](e)
  if e.element and e.element.valid and e.element.name=="dnd_demo" then
    close(game.get_player(e.player_index))
  end
end)
script.on_event(E.on_player_removed,function(e)
  handlers[e.name](e)
  if storage.models then storage.models[e.player_index]=nil end
end)
script.on_event(E.on_player_created,function(e) open(game.get_player(e.player_index)) end)
commands.add_command("dnd",{"dnd.open"},function(e)
  if e.player_index then open(game.get_player(e.player_index)) end
end)
