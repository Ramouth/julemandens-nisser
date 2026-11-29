extends Control
## Main and in-game menus, sharing the game's parchment and brass palette.

signal finished(result: Dictionary)

const SnowNight = preload("res://scripts/snow_night.gd")

var in_game := false
var can_load := false
## A problem to tell the player (e.g. the campaign file is missing); "" for none.
var message := ""
## The old game's battle skirmish stays in the code (and its smoke test presses the
## button), but this game's menu does not show it.
var show_skirmish := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not in_game:   # the main menu stands in the snowy night outside Nissehytten
		var night: Control = SnowNight.new()
		night.name = "SnowNight"
		night.scene = SnowNight.HOME
		add_child(night)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.1, 0.3) if not in_game else Color(0.025, 0.02, 0.015, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 0)
	if not in_game:   # a solid night-blue card with a gold edge, readable over the snowy night
		var card := StyleBoxFlat.new()
		card.bg_color = Color(0.06, 0.1, 0.18, 0.94)
		card.border_color = Color("c9a24a")
		card.set_border_width_all(2)
		card.set_content_margin_all(26)
		panel.add_theme_stylebox_override("panel", card)
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)
	var title := Label.new()
	title.text = "JULEMANDENS NISSER" if not in_game else "PAUSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 29)
	title.add_theme_color_override("font_color", Color("e6c27a"))
	body.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "ET JULEEVENTYR" if not in_game else "Spillet venter på dig"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color("b99762"))
	body.add_child(subtitle)
	if not message.is_empty():
		var note := Label.new()
		note.name = "Message"
		note.text = message
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 13)
		note.add_theme_color_override("font_color", Color("d98a6a"))
		body.add_child(note)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	body.add_child(gap)
	if in_game:
		_add_button(body, "Spil videre", "resume", true)
		_add_button(body, "Gem spillet", "save")
		_add_button(body, "Hent gemt spil", "load", can_load)
		_add_button(body, "Hovedmenu", "main_menu")
		_add_button(body, "Afslut", "quit")
	else:
		_add_button(body, "Nyt spil", "new", true)
		_add_button(body, "Fortsæt", "load", can_load)
		_add_button(body, "Battle skirmish", "skirmish")
		_add_button(body, "Afslut", "quit")

func _add_button(parent: VBoxContainer, text: String, action: String, enabled := true) -> void:
	var button := Button.new()
	button.text = text
	button.name = "Action_" + action
	if action == "skirmish":
		button.tooltip_text = "One battle outside the campaign: both sides buy an army with the same gold. Against the AI, or a friend on this screen."
		button.visible = show_skirmish
	if action == "load" and not in_game and not enabled: button.tooltip_text = "Der er ikke noget gemt spil endnu."
	button.custom_minimum_size = Vector2(0, 48)
	button.disabled = not enabled
	button.pressed.connect(func(): finished.emit({"action": action}))
	parent.add_child(button)
	if enabled and (action == "new" or action == "resume"):
		button.grab_focus.call_deferred()
