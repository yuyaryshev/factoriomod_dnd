-- One copy per host mod. Use the data-stage mod name supplied by the caller.
return function(prefix)
  local function pixel(suffix, tint)
    data:extend{{type="sprite", name=prefix..suffix,
      filename="__core__/graphics/white-square.png", size=10, tint=tint,
      flags={"gui-icon"}}}
  end
  pixel("-dnd-idle", {91,91,91})
  pixel("-dnd-active", {1,0.8275,0.29})
  pixel("-dnd-confirmed", {1,1,1})
  pixel("-dnd-track", {66,54,32})
  pixel("-dnd-drop-track", {55,80,94})
  pixel("-dnd-source", {93,70,31})
  pixel("-dnd-arrival", {48,78,86})
  data.raw["gui-style"].default[prefix.."-dnd-band"] = {
    type="frame_style", padding=0,
    horizontal_flow_style={type="horizontal_flow_style",horizontal_spacing=0,vertical_align="center"},
    graphical_set={base={center={filename="__core__/graphics/white-square.png",
      size=1, tint={0.5,0.5,0.5}}}}
  }
  for suffix,key in pairs({down="mouse-button-1",cancel="mouse-button-2"}) do
    data:extend{{type="custom-input",name=prefix.."-dnd-"..suffix,
                 key_sequence=key,consuming="none"}}
  end
end
