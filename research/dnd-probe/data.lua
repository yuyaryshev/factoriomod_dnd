data:extend({
  {type="custom-input", name="dnd-probe-down", key_sequence="mouse-button-1", consuming="none"},
  {type="custom-input", name="dnd-probe-mark", key_sequence="SHIFT + P", consuming="none"}
})

-- Contrast control: only the native GUI renderer can turn a zone white.
local function fill(tint)
  return {base={center={filename="__core__/graphics/white-square.png", size=1, tint=tint}}}
end
data.raw["gui-style"].default.dnd_probe_native = {
  type="button_style", padding=0, height=24,
  default_graphical_set=fill({1,0.8275,0.29}),
  hovered_graphical_set=fill({1,1,1}),
  clicked_graphical_set=fill({1,0.6,0.1})
}
