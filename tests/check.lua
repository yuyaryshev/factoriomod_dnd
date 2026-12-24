-- Loaded only into the disposable example copy by tools/lab.py check.
-- Real Factorio GUI and storage, explicit calls to Lua handlers, no input claim.
local dnd = require("dnd.control")
local E = defines.events

local function run(p)
  local i = p.index
  local prefix = script.mod_name.."-dnd-"
  local calls = {}
  local h = dnd.handlers(function(e)
    assert(not storage.dnd[i].press, "callback before reset")
    calls[#calls+1]=e
  end,{pulse=true})
  local function fire(event,el)
    h[event]{name=event,element=el,player_index=i,tick=game.tick}
  end

  local root = p.gui.screen.add{type="frame",direction="vertical"}
  dnd.attach(root)
  local list = dnd.sortable(root,{id="a",group="g"})
  local handles,highlights = {},{}
  for n=1,4 do
    local row=root.add{type="flow"}
    row.style.horizontal_spacing=0
    highlights[n]=dnd.backdrop(row,356,32)
    handles[n]=row.add{type="button",style=prefix.."grip"}
    dnd.item(list,{handle=handles[n],id="id"..n,payload={n=n},highlight=highlights[n]})
  end
  dnd.sortable(root,{id="empty",group="g"})
  dnd.sortable(root,{id="other",group="x"})
  local s = storage.dnd[i]
  local gaps={}
  for _,t in pairs(s.targets) do
    gaps[t.list=="a" and t.index or t.list]=t
  end
  local function check_colors(active, preview)
    for n,back in ipairs(highlights) do
      if handles[n].valid then
        assert(handles[n].toggled == (s.press~=nil and handles[n]==s.press.source.element))
      end
      if active and handles[n]==s.press.source.element then
        assert(back.sprite==prefix.."source")
      else
        assert(not back.sprite or back.sprite=="")
      end
    end
    for _,t in pairs(gaps) do
      local lit = (active or preview) and t.group=="g"
      assert((t.rule.sprite or "") == (lit and "" or prefix.."idle"))
      for _,pixel in pairs(t.ink) do
        assert((pixel.sprite or "") == (lit and prefix.."active" or ""))
      end
    end
  end
  check_colors(false)
  local function begin(n)
    local handle=handles[n]
    fire(E.on_gui_hover,handle)
    assert(not s.press)
    fire(prefix.."down",handle)
    assert(s.press and not s.press.allowed)
    check_colors(false)
    fire(E.on_gui_leave,handle)
    fire(E.on_tick)
    check_colors(true)
  end
  local function drop(n,key,expected)
    local count=#calls
    begin(n)
    local t=gaps[key]
    fire(E.on_gui_hover,t.element)
    fire(E.on_gui_leave,handles[n])
    fire(E.on_gui_hover,t.element)
    assert(#calls==count)
    fire(E.on_tick)
    fire(E.on_tick)
    assert(not s.press)
    check_colors(false)
    assert(#calls==count+(expected and 1 or 0))
    if expected then
      local e=calls[#calls]
      assert(e.fromIndex==n and e.toIndex==expected and e.source=="a" and e.target==t.list)
      assert(e.payload.n==n and e.id=="id"..n and e.player_index==i and e.group=="g")
    end
  end

  fire(prefix.."down",handles[1])
  assert(not s.press)
  fire(E.on_gui_hover,handles[1])
  fire(E.on_gui_leave,handles[1])
  assert(not s.press)
  fire(E.on_gui_hover,handles[1])
  fire(prefix.."down",handles[1])
  h[E.on_tick]{tick=game.tick+8}
  check_colors(false,true)
  assert(not s.press.allowed)
  fire(E.on_gui_hover,gaps[4].element)
  fire(E.on_gui_click,handles[1])
  assert(not s.press and #calls==0)
  check_colors(false)
  handles[1].toggled=true
  fire(E.on_gui_hover,handles[1])
  fire(prefix.."down",handles[1])
  fire(prefix.."cancel")
  assert(handles[1].toggled)
  handles[1].toggled=false
  drop(2,2,nil)
  drop(2,3,nil)
  drop(1,5,4)
  drop(4,1,1)
  drop(3,2,2)
  drop(2,4,3)
  drop(3,"empty",1)
  drop(1,"other",nil)
  -- Stand in for the post-rebuild GUI. The moved row is now at index 3.
  local done={player_index=i,source="a",target="a",fromIndex=1,toIndex=3,id="id3"}
  dnd.confirm(done)
  assert(highlights[3].sprite==prefix.."arrival")
  assert(gaps[4].ink[7].sprite==prefix.."confirmed")
  assert(gaps[3].rule.sprite==prefix.."idle")
  assert((gaps[4].rule.sprite or "")=="")
  h[E.on_tick]{tick=game.tick+42}
  check_colors(false)
  done.fromIndex=4
  dnd.confirm(done)
  assert(gaps[3].ink[7].sprite==prefix.."confirmed")
  begin(1)
  fire(E.on_gui_hover,gaps[3].element)
  fire(E.on_gui_hover,gaps[4].element)
  fire(E.on_tick)
  assert(not s.press and #calls==5)
  check_colors(false)
  for _,event in ipairs({prefix.."cancel",E.on_gui_closed,E.on_gui_click,
                         E.on_player_left_game,E.on_player_display_scale_changed}) do
    begin(1)
    fire(event,root)
    assert(not s.press)
    check_colors(false)
  end
  begin(2)
  fire(E.on_gui_hover,s.press.outside)
  assert(not s.press)
  begin(2)
  handles[2].destroy()
  fire(E.on_tick)
  assert(not s.press)
  check_colors(false)
  begin(1)
  local outside=s.press.outside
  root.destroy()
  fire(E.on_tick)
  assert(not outside.valid and not storage.dnd[i] and #calls==5)
  log("DND-CHECK PASS moves="..#calls)
end

script.on_event(E.on_player_created,function(e) run(game.get_player(e.player_index)) end)
