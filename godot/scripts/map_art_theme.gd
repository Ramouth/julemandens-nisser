extends RefCounted
## A biome package owns scenery, landmark overrides, sizing and UI colours together.
var config: Dictionary = {}

## `snowy`: the map is a snow map (map_view decides from the map's own data).
func load_for(ground: String, snowy := false) -> void:
    var id := "jul" if snowy else ("north" if ground == "grass" else "desert")
    config = JSON.parse_string(FileAccess.get_file_as_string("res://themes/%s.json" % id))

func colour(key: String) -> Color:
    return Color(str(config.palette[key]))

## A palette colour only some packages name (e.g. "backdrop"); `fallback` otherwise.
func colour_or(key: String, fallback: Color) -> Color:
    var palette: Dictionary = config.get("palette", {})
    return Color(str(palette[key])) if palette.has(key) else fallback

func apply_ui(layout: Control) -> void:
    var theme: Theme = layout.theme.duplicate(true)
    var panel: StyleBoxFlat = theme.get_stylebox("panel", "PanelContainer").duplicate()
    panel.bg_color = colour("panel")
    panel.border_color = colour("frame")
    theme.set_stylebox("panel", "PanelContainer", panel)
    var button: StyleBoxFlat = theme.get_stylebox("normal", "Button").duplicate()
    button.bg_color = colour("button")
    button.border_color = colour("frame")
    theme.set_stylebox("normal", "Button", button)
    theme.set_color("font_color", "Label", colour("text"))
    theme.set_color("font_color", "Button", colour("text"))
    layout.theme = theme
