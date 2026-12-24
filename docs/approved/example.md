--- НИЖЕ НЕ СОГЛАСОВАНО ---
# Минимальный пример подключения

Готовый [мод с двумя списками](../../example/dnd-example/control.lua) собирается командой `python tools/package.py`. В архив `.lab/dist/dnd-example_0.1.0.zip` библиотека попадает автоматически. Профиль для проверки описан в [протоколе](../research.md).

Ниже вариант для одного списка в новом моде с именем `my-mod`. Скопировать [lib/dnd](../../lib/dnd) в подкаталог `dnd`. Пример предполагает, что другие обработчики событий ещё не зарегистрированы.

**data.lua**

```lua
require("dnd.data")("my-mod")
```

**control.lua**

```lua
local dnd = require("dnd.control")

local function draw(player)
  local frame = player.gui.screen.order
  if not frame then
    frame = player.gui.screen.add{type="frame", name="order", direction="vertical"}
    frame.location = {180,120}
  end
  dnd.attach(frame)
  frame.clear()
  local rows = frame.add{type="flow", direction="vertical"}
  rows.style.vertical_spacing = 0
  local list = dnd.sortable(rows, {id="queue", group="parts"})
  for _,id in ipairs(storage.orders[player.index]) do
    local row = rows.add{type="flow"}
    local handle = row.add{type="button", caption="::"}
    handle.style.size = {40,32}
    row.add{type="label", caption=id}
    dnd.item(list, {handle=handle, id=id, payload={part=id}})
  end
end

local function onMove(e)
  local order = storage.orders[e.player_index]
  if order[e.fromIndex] ~= e.id then return end
  local item = table.remove(order, e.fromIndex)
  table.insert(order, e.toIndex, item)
  draw(game.get_player(e.player_index))
end

for event,handler in pairs(dnd.handlers(onMove, {pulse=true})) do
  script.on_event(event, handler)
end

script.on_event(defines.events.on_player_created, function(e)
  storage.orders = storage.orders or {}
  storage.orders[e.player_index] = {"Iron", "Copper", "Steel"}
  draw(game.get_player(e.player_index))
end)
```

Проверить на новой карте. Зажать ЛКМ на ручке первой строки, уйти с неё и отпустить на самой нижней полосе. Ожидаемый порядок — Copper, Steel, Iron. В полном примере окно повторно открывается командой `/dnd`, ПКМ отменяет перенос, внизу отображается счётчик изменений. Подробности полей и обработки закрытия приведены в [API](library.md).
