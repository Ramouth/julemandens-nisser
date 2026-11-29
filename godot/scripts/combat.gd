extends Control

signal finished(result: Dictionary)
const Board = preload("res://scripts/combat_board.gd")
const TEXT := Color("e8d8b3")
const DIM := Color("a8977a")
const FRIEND := Color("9fd4b4")
const FOE := Color("ff9f86")
const GOLD := Color("f7d580")
const MAD := Board.MAD_COLOR
## What a bite means, said wherever a bitten stack is described.
const BITE_RULE := "each of its turns it may go mad (15%) and attack the nearest stack, friend or foe"
const CURE_RULE := "End the day in a town you hold to cure it"
var bridge: RefCounted
var state: Dictionary = {}
var units: Dictionary = {}   # key -> unit dictionary of the current state
var busy := true
var animation_speed := 1.0
var auto_battle := false
var _returned := false
var _ai_scheduled := false
var board: Control
var heading: Label
var turn_label: Label
var order_caption: Label
var initiative: HBoxContainer
var status: RichTextLabel
## Red line at the top of the board: which companions the enemy can reach.
var warning: RichTextLabel
var _warning_back: ColorRect
## The status line's height: one line at its usual size, two when the text is long.
const STATUS_ROOM := 38.0
## The warning's height: one line, or two small ones over the top of the field.
const WARNING_LINE := 24.0
const WARNING_ROOM := 40.0
var inspection: RichTextLabel
var log_view: RichTextLabel
var defend: Button
const DEFEND_TEXT := "Forsvar · D   (+25% forsvar til næste tur)"
## One button per active ability of the stack whose turn it is (state.active_abilities).
var _ability_box: HBoxContainer
## The ability being aimed ("" when none): its legal hexes are lit and a click on one uses it.
var _ability_id := ""
## Pointer over an ability button: the status line explains it (and why it cannot be used).
var _ability_hover := ""
## What each side is called in the turn line, the inspector and the result.
## A skirmish names them ("Player 1", "Player 2", "The AI").
var side_names := {"player": "Din flok", "enemy": "Fjenden"}
## The button that closes the battle once it is over.
var return_text := "Tilbage til kortet"
## Hotseat: covers the field while the screen passes between the two players' deployments.
var handover: Control
var _handover_label: Label
var _handover_shown_for := ""
## Hotseat: an auto-battle tick made mid-animation, applied when it ends (-1 none, 0 off, 1 on).
var _auto_wish := -1
var retreat: Button
## The key to the board's colours and marks, under the buttons: only the lines
## that apply to what is on the board now.
var legend: RichTextLabel
## After the battle the turn-order band says what each side lost.
var _band_note: Label
var _handover_shade: ColorRect
## A skirmish swaps the deployment help in the log for the battle help when the fight starts.
var _battle_help_due := false
var auto_button: CheckButton
var return_button: Button
var confirm_retreat: ConfirmationDialog
## Plain-text combat log (newest last); the RichTextLabel shows it coloured.
var history: Array[String] = []
var _pinned_key := ""
var _hover_key := ""
var _hover_cell: Array = []
var _last_round := 1
var _pointer := Vector2.ZERO
## Move-and-attack option picked for the hovered target (standing hex, path, forecast).
var _stand: Dictionary = {}
## Ctrl/Shift+click waypoints: the active stack walks through them in order.
var waypoints: Array = []
## Pointer over the Defend button: the status line explains the stance.
var _defend_hover := false
var begin_button: Button
var skip_orders_button: Button
var _orders_scroll: ScrollContainer
var _marshal_panel: Control
var _marshal_selection: Label
var _marshal_help: Label
var _orders_list: VBoxContainer
var _fieldwork_box: VBoxContainer
var _fieldwork_kind := "barricade"
var _orders: Array = []   # Tactics: keys of your stacks that act first, in order
## Deployment: the stack picked up to be placed ("" when none).
var _place_key := ""
## The stack taken by madness this turn: its blows are logged as madness, not orders.
var _mad_key := ""
## Companion tips: the engine decides (CombatSession, from the encounter's
## "tips" = the adventure's tip_context) and puts the one now due in the reply's
## state.tip ({id, speaker, text}); this screen only shows it.
## The speech panel over the log: a companion's portrait and one line.
var tip_panel: Panel
var tip_portrait: TextureRect
var tip_speaker: Label
var tip_text: Label
## The tip shown in this battle, by id ("" when none yet).
var tip_shown := ""
var _tip_serial := 0           # stale auto-hide timers check this
## Banter: the reply's state.exchanges ({id, lines: [{speaker, text}], after_event})
## play line by line as speech bubbles over the speaker's stack, after the
## animation of event `after_event`; the tip panel and the log carry them too.
## The bubble now on screen (null when none) and every line spoken this battle,
## in order ({id, speaker, text, on_board}).
var speech_bubble: Control
var spoken: Array = []
## Reckless stacks (units "reckless": Aldren) take their own turns inside the
## reply of the action before (events "auto": true); the screen plays them as
## his charge and refuses orders for him.
const RECKLESS_RULE := "Charges on his own: on his turns he picks his own fight and takes no orders. You still place him before the battle."
const CHARGE := Color("ffb347")
## Where the rules data lives (a smoke test points this at a fixture copy).
var data_dir := "res://content/data"
## Who casts the player's spells, in the battle log ("Alma kaster Stjerneskud!").
var commander_name := "Alma"
## One button per commander spell (state.spells), above Defend; hidden with none.
var _spell_box: HBoxContainer
const SPELL_ROW_Y := 404.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    size = Vector2(1280, 800)
    var background := ColorRect.new()
    background.color = Color("191610")
    background.size = size
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    _panel(Rect2(24, 10, 1232, 142))
    _panel(Rect2(24, 160, 750, 456))
    _panel(Rect2(24, 622, 750, 40))
    _panel(Rect2(808, 160, 448, 502))
    _panel(Rect2(24, 670, 1232, 120))
    heading = _label(Vector2(40, 16), Vector2(560, 34), 24)
    heading.text = "KAMP"
    turn_label = _label(Vector2(600, 18), Vector2(640, 30), 18)
    turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    order_caption = _label(Vector2(40, 54), Vector2(1200, 20), 12)
    order_caption.text = "RÆKKEFØLGE · Fart + terning, højeste tal først · Står to hold lige, skiftes de til at starte"
    order_caption.add_theme_color_override("font_color", DIM)
    _band_note = _label(Vector2(40, 82), Vector2(1200, 60), 17)
    _band_note.name = "BandNote"
    _band_note.hide()
    initiative = HBoxContainer.new()
    initiative.position = Vector2(40, 74)
    initiative.size = Vector2(1200, 74)
    initiative.add_theme_constant_override("separation", 6)
    add_child(initiative)
    board = Board.new()
    board.position = Vector2(28, 162)
    board.size = Vector2(750, 450)
    add_child(board)
    board.cell_clicked.connect(_cell_clicked)
    board.cell_right_clicked.connect(_cell_right_clicked)
    board.cell_hovered.connect(_cell_hovered)
    board.pointer_moved.connect(_pointer_moved)
    status = _rich(Vector2(36, 623), Vector2(730, STATUS_ROOM), 15)
    status.name = "Status"
    status.scroll_active = false
    # Behind a warning of two lines, so it reads over the top row of the field.
    _warning_back = ColorRect.new()
    _warning_back.color = Color(0.098, 0.086, 0.063, 0.88)
    _warning_back.position = Vector2(28, 162)
    _warning_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _warning_back.hide()
    add_child(_warning_back)
    warning = _rich(Vector2(36, 164), Vector2(730, 24), 14)
    warning.name = "Warning"
    warning.scroll_active = false
    inspection = _rich(Vector2(826, 168), Vector2(418, 284), 16)
    inspection.scroll_active = false
    _ability_box = HBoxContainer.new()
    _ability_box.name = "Abilities"
    _ability_box.position = Vector2(830, 458)   # one row with Defend, which narrows to make room
    _ability_box.size = Vector2(266, 46)
    _ability_box.add_theme_constant_override("separation", 6)
    add_child(_ability_box)
    _ability_box.hide()
    _spell_box = HBoxContainer.new()
    _spell_box.name = "Spells"
    _spell_box.position = Vector2(830, SPELL_ROW_Y)
    _spell_box.size = Vector2(400, 46)
    _spell_box.add_theme_constant_override("separation", 6)
    add_child(_spell_box)
    _spell_box.hide()
    defend = _button(DEFEND_TEXT, Vector2(830, 458), _defend)
    defend.mouse_entered.connect(func():
        _defend_hover = true
        _update_status())
    defend.mouse_exited.connect(func():
        _defend_hover = false
        _update_status())
    _fieldwork_box = VBoxContainer.new()
    _fieldwork_box.position = Vector2(830, 341)
    _fieldwork_box.size = Vector2(400, 84)
    _fieldwork_box.add_theme_constant_override("separation", 8)
    add_child(_fieldwork_box)
    for kind in ["barricade", "stakes"]:
        var button := Button.new()
        button.name = kind
        button.custom_minimum_size.y = 36
        button.pressed.connect(func():
            _fieldwork_kind = kind
            _refresh())
        _fieldwork_box.add_child(button)
    _fieldwork_box.hide()
    _orders_scroll = ScrollContainer.new()
    _orders_scroll.position = Vector2(830, 286)
    _orders_scroll.size = Vector2(400, 100)
    _orders_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(_orders_scroll)
    _orders_list = VBoxContainer.new()
    _orders_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _orders_list.add_theme_constant_override("separation", 4)
    _orders_scroll.add_child(_orders_list)
    _orders_scroll.hide()
    skip_orders_button = _button("Skip skill · Use the dice order", Vector2(830, 392), _skip_orders)
    skip_orders_button.size.y = 36
    skip_orders_button.hide()
    begin_button = _button("Start kampen · Enter", Vector2(830, 458), give_orders)
    begin_button.hide()
    retreat = _button("Træk dig tilbage…", Vector2(830, 510), func(): confirm_retreat.popup_centered())
    retreat.size = Vector2(190, 36)
    auto_button = CheckButton.new()
    auto_button.text = "Lad spillet kæmpe"
    auto_button.position = Vector2(1030, 510)
    auto_button.size = Vector2(200, 36)
    auto_button.clip_text = true
    auto_button.add_theme_font_size_override("font_size", 14)
    auto_button.add_theme_color_override("font_color", TEXT)
    auto_button.toggled.connect(_auto_toggled)
    add_child(auto_button)
    legend = _rich(Vector2(826, 550), Vector2(420, 110), 12)
    legend.name = "Legend"
    legend.scroll_active = false
    return_button = _button(return_text, Vector2(830, 458), _return)
    return_button.hide()
    log_view = _rich(Vector2(40, 676), Vector2(1200, 108), 15)
    log_view.scroll_following = true
    confirm_retreat = ConfirmationDialog.new()
    confirm_retreat.title = "Vil du trække dig tilbage?"
    confirm_retreat.dialog_text = "Du beholder dem, der stadig står, men fjenden bliver, hvor den er.\nDu får ingenting, og dem, du har mistet, kommer ikke igen."
    confirm_retreat.confirmed.connect(func(): issue("retreat"))
    confirm_retreat.canceled.connect(_schedule_ai)
    add_child(confirm_retreat)
    _marshal_panel = Control.new()
    _marshal_panel.name = "MarshalOpening"
    _marshal_panel.size = size
    _marshal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(_marshal_panel)
    var shade := ColorRect.new()
    shade.size = size
    shade.color = Color(0.04, 0.04, 0.03, 0.96)
    _marshal_panel.add_child(shade)
    var title := _label(Vector2(240, 72), Vector2(800, 54), 32)
    title.text = "MARSHAL · CHOOSE YOUR STARTER"
    title.reparent(_marshal_panel)
    _marshal_help = _label(Vector2(240, 140), Vector2(800, 90), 20)
    _marshal_help.reparent(_marshal_panel)
    _orders_scroll.reparent(_marshal_panel)
    _orders_scroll.position = Vector2(240, 248)
    _orders_scroll.size = Vector2(800, 340)
    _marshal_selection = _label(Vector2(240, 604), Vector2(800, 62), 18)
    _marshal_selection.reparent(_marshal_panel)
    skip_orders_button.reparent(_marshal_panel)
    skip_orders_button.position = Vector2(240, 684)
    skip_orders_button.size = Vector2(380, 48)
    _marshal_panel.hide()
    _build_tip_panel()
    _build_handover()
    get_viewport().size_changed.connect(_resize)
    _resize()

## Sizes the board to the layout (11 x 5 field, 13 x 9 ambush lane, ...) and
## scales it down to fit the board panel, centred.
func _fit_board() -> void:
    var natural: Vector2 = board.natural_size()
    var fit := minf(1.0, minf(750.0 / natural.x, 450.0 / natural.y))
    board.size = natural
    board.scale = Vector2.ONE * fit
    board.position = Vector2(28, 162) + (Vector2(750, 450) - natural * fit) / 2.0
    board.set_mark_scale(clampf(1.0 / fit, 1.0, 1.25))   # chips stay readable on a field scaled down to fit

func _resize() -> void:
    var viewport_size := get_viewport_rect().size
    scale = Vector2.ONE * minf(viewport_size.x / 1280.0, viewport_size.y / 800.0)
    position = (viewport_size - size * scale) / 2.0
    if _handover_shade != null:   # the cover hides the whole window, not only the 1280 x 800 page
        _handover_shade.position = -position / scale
        _handover_shade.size = viewport_size / scale

func _label(at: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.position = at
    label.size = dimensions
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", TEXT)
    add_child(label)
    return label

func _rich(at: Vector2, dimensions: Vector2, font_size: int) -> RichTextLabel:
    var label := RichTextLabel.new()
    label.position = at
    label.size = dimensions
    label.bbcode_enabled = true
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for font in ["normal_font_size", "bold_font_size"]:
        label.add_theme_font_size_override(font, font_size)
    label.add_theme_color_override("default_color", TEXT)
    add_child(label)
    return label

func _button(text: String, at: Vector2, action: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.position = at
    button.size = Vector2(400, 46)
    _style_button(button)
    button.pressed.connect(action)
    add_child(button)
    return button

func _style_button(button: Button) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = Color("392b1c")
    style.border_color = Color("806037")
    style.set_border_width_all(1)
    button.add_theme_stylebox_override("normal", style)
    var hover := style.duplicate() as StyleBoxFlat
    hover.bg_color = Color("51402b")
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_color_override("font_color", TEXT)

func _panel(rect: Rect2) -> void:
    var panel := Panel.new()
    panel.position = rect.position
    panel.size = rect.size
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color("211c14")
    style.border_color = Color("665032")
    style.set_border_width_all(1)
    panel.add_theme_stylebox_override("panel", style)
    add_child(panel)

func begin(army: Array, encounter: Dictionary, title: String) -> bool:
    heading.text = title.to_upper()
    if not ClassDB.class_exists("UmmCombat"):
        _log("Kampreglerne mangler. Kør scripts/build_godot_combat.sh, og start Godot igen.")
        return false
    bridge = ClassDB.instantiate("UmmCombat")
    var reply := _decode_reply(bridge.begin_battle(ProjectSettings.globalize_path(data_dir),JSON.stringify(army), JSON.stringify(encounter)))
    if not reply.get("ok", false):
        _log(str(reply.get("error", "Kampen kunne ikke starte.")))
        return false
    _set_state(reply.state)
    board.sync(state)
    _fit_board()
    _log("Klik på en fjende for at angribe den. Klik på et grønt felt for at gå.", GOLD)
    _log("Angrib fra modsatte side af en ven: fjenden bliver KLEMT (+50 % skade, slår ikke igen). D: forsvar.", DIM)
    if not state.get("spells", []).is_empty():
        _log("Har du Tryllestaven, kan du kaste Stjerneskud med knappen til højre eller tasten S.", DIM)
    _consume(reply)
    return true

## A battle skirmish (UmmCombat.skirmish_start): two bought armies on a symmetric
## field, against the AI or a second player on this screen. `options` is the
## bridge's {layout, seed?, control, swap_sides, budget}; the engine checks both
## armies against the budget and its refusal comes back as last_error.
var last_error := ""
func begin_skirmish(first: Array, second: Array, options: Dictionary, title: String) -> bool:
    heading.text = title.to_upper()
    if not ClassDB.class_exists("UmmCombat"):
        last_error = "Native combat is missing. Run scripts/build_godot_combat.sh and restart Godot."
        _log(last_error)
        return false
    bridge = ClassDB.instantiate("UmmCombat")
    var reply := _decode_reply(bridge.skirmish_start(ProjectSettings.globalize_path(data_dir), JSON.stringify(first), JSON.stringify(second), JSON.stringify(options)))
    if not reply.get("ok", false):
        last_error = str(reply.get("error", "Could not start the skirmish."))
        _log(last_error, FOE)
        return false
    _set_state(reply.state)
    board.sync(state)
    _fit_board()
    retreat.text = "Concede the battle…"
    confirm_retreat.title = "Concede the battle?"
    confirm_retreat.dialog_text = "The side whose turn it is gives up the field, and the other side wins."
    _log("Before the battle each side places its stacks in its own deployment zone, the hexes inside the gold border: click a stack, then a hex of the zone. Finish placement (Enter) when done.", GOLD)
    _battle_help_due = true
    _consume(reply)
    return true

## The fight has started: the deployment help leaves the log and the battle help takes its place.
func _log_battle_help() -> void:
    _battle_help_due = false
    log_view.clear()
    _log("The battle begins. Click an enemy to walk up and strike it, a green hex to move, D to defend. A special character's abilities are the buttons on the right (keys 1, 2, 3): press one, then click a lit hex. Point at a button to read what it does and why it may be unavailable.", DIM)
    if _hotseat(): _log("Two players share this screen. The turn line (top right) names whose stack acts; orders go to that side only.", DIM)

## Who acts first when a stack of each army has the same initiative, from the engine's state.ties.
func _ties_text() -> String:
    var ties: Dictionary = state.get("ties", {}) if state.get("ties") is Dictionary else {}
    if not ties.has("this_round"): return "Står to hold lige, skiftes de til at starte"
    return "Står to hold lige, starter %s i denne runde og %s i den næste" % [_mid(_side_name(str(ties.this_round))), _mid(_side_name(str(ties.get("next_round", ""))))]

## A side's name inside a sentence: "the enemy", "your army", "Player 1".
func _mid(text: String) -> String:
    return text.substr(0, 1).to_lower() + text.substr(1) if text.begins_with("The ") or text.begins_with("Your ") or text.begins_with("Din ") or text == "Fjenden" else text

## A thing standing on the field (a layout's tree, a fieldwork), as the player reads it.
func _piece_name(kind: String) -> String:
    return str({"tree": "træet", "barricade": "barrikaden", "stakes": "pælene", "rock": "stenen", "obstacle": "en forhindring"}.get(kind, kind.replace("_", " ")))

func _hotseat() -> bool:
    return bool(state.get("hotseat", false))

## The side that gives orders now: "player" against the AI; in a hotseat battle
## whoever deploys, or whoever's stack acts.
func _side() -> String:
    if not _hotseat(): return "player"
    if _deploying(): return str(state.get("deploying_side", "player"))
    return str(state.get("actions_side", "player"))

## What every order carries as its `side` ("" against the AI: the engine's default).
func _order_side() -> String:
    return _side() if _hotseat() else ""

## The stack belongs to the side giving orders now.
func _mine(unit: Dictionary) -> bool:
    return str(unit.get("side", "player" if unit.get("player", false) else "enemy")) == _side()

## A human orders the active stack now (against the AI: the player's turn).
func _human_turn() -> bool:
    return bool(state.get("human_turn", false)) if _hotseat() else bool(state.get("player_turn", false))

func _side_name(side: String) -> String:
    return str(side_names.get(side, side))

func issue(action: String, cell := Vector2i.ZERO, from := Vector2i.ZERO) -> bool:
    if busy or state.is_empty() or state.result != "ongoing": return false
    if _reckless_turn() and action in ["move", "attack", "strike", "defend"]: return _refuse_reckless()
    var raw: String = bridge.strike(cell.x, cell.y, from.x, from.y, _order_side()) if action == "strike" else bridge.act(action, cell.x, cell.y, _order_side())
    var reply := _decode_reply(raw)
    if not reply.get("ok", false):
        _log(str(reply.get("error", "Det kan du ikke gøre nu.")), FOE)
        return false
    _clear_route()
    _consume(reply)
    return true

## Walk a chosen route; "strike" then attacks the enemy on `cell` from its end.
func issue_route(action: String, route: Array, cell := Vector2i.ZERO) -> bool:
    if busy or state.is_empty() or state.result != "ongoing": return false
    if _reckless_turn(): return _refuse_reckless()
    var reply := _decode_reply(bridge.route(action, JSON.stringify(route), cell.x, cell.y, _order_side()))
    if not reply.get("ok", false):
        _log(str(reply.get("error", "Den vej kan du ikke gå.")), FOE)
        return false
    _clear_route()
    _consume(reply)
    return true

func _decode_reply(raw: String) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(raw)
    if reply.get("ok", false):
        # Godot's JSON parser makes every number a float. Array equality is
        # type-sensitive, so normalize hex coordinates at this boundary.
        var cells: Array = reply.state.reachable + reply.state.attackable \
            + reply.state.get("deploy_zone", []) + reply.state.get("fieldwork_zone", []) + reply.state.get("attackable_obstacles", [])
        for obstacle in reply.state.get("obstacles", []): cells.append(obstacle.cell)
        for preview in reply.state.get("obstacle_previews", []):
            cells.append(preview.cell)
            if preview.has("best"): cells.append(preview.best)
            for option in preview.get("options", []):
                cells.append(option.from)
                cells.append_array(option.path)
        for event in reply.get("events", []):
            if event.has("cell"): cells.append(event.cell)
        for ability in reply.state.get("active_abilities", []): cells.append_array(ability.get("targets", []))
        for entry in reply.state.get("reaction_fire", []): cells.append(entry.cell)
        for unit in reply.state.units: cells.append(unit.cell)
        for work in reply.state.get("fieldworks", []): cells.append(work.cell)
        for preview in reply.state.get("previews", []):
            cells.append(preview.cell)
            if preview.has("best"): cells.append(preview.best)
            for option in preview.get("options", []):
                cells.append(option.from)
                cells.append_array(option.path)
        for cell in cells:
            cell[0] = int(cell[0])
            cell[1] = int(cell[1])
    return reply

func _set_state(next: Dictionary) -> void:
    state = next
    units.clear()
    for unit in state.get("units", []): units[unit.key] = unit

func _consume(reply: Dictionary) -> void:
    busy = true
    _ability_id = ""
    board.ability_mode = false
    board.set_hover("", "")
    _refresh()
    var strike := {}   # the attack event whose damage comes next
    var cast := {}     # the ability event whose shoves, statuses and obstacles come next
    _mad_key = str(state.get("active", "")) if state.get("mad_turn", false) else ""
    var exchanges := _due_exchanges(reply)
    var said := 0           # exchanges played so far
    var charging := ""      # the reckless stack whose own turn is playing ("" when none)
    var events: Array = reply.events
    for index in events.size():
        var event: Dictionary = events[index]
        while said < exchanges.size() and int(exchanges[said].get("after_event", events.size())) <= index:
            await _play_exchange(exchanges[said])
            said += 1
        if event.get("auto", false) and charging.is_empty():
            charging = await _announce_charge(event)
        elif not event.get("auto", false) and not charging.is_empty():
            charging = ""
            board.highlight_key = ""
        match event.type:
            "bitten":
                var cure := (" " + CURE_RULE + ".") if units.has(event.unit) and units[event.unit].player else ""
                _log("%s is BITTEN by %s and carries the rabies: %s.%s" % [_unit_label(event.unit), _unit_label(event.target), BITE_RULE, cure], MAD)
            "madness":
                _mad_key = event.unit
                var side := "Your" if units.has(event.unit) and units[event.unit].player else "The enemy's"
                _log("%s %s HAS GONE MAD from a rabid bite: it takes no orders this turn and attacks the nearest stack, friend or foe." % [side, _unit_label(event.unit)], MAD)
            "ability":
                cast = event
                _log_ability(event)
            "status": _log("%s is under %s for %d turn%s." % [_unit_label(event.unit), str(event.get("ability_name", "an effect")), int(event.get("turns", 0)), "" if int(event.get("turns", 0)) == 1 else "s"], DIM, event.unit)
            "shove": _log_shove(event, cast)
            "obstacle_placed": _log("Der står nu noget i vejen (%s). Feltet er spærret, til det bliver fjernet." % _piece_name(str(event.get("kind", "obstacle"))), DIM)
            "obstacle_cleared":
                var piece := str(event.get("kind", "obstacle")).replace("_", " ")
                if units.has(str(cast.get("unit", ""))): _log("%s removes the %s with %s: the hex is open." % [_unit_label(cast.unit), piece, str(cast.get("ability_name", "an ability"))], TEXT, cast.unit)
                else: _log("The %s is removed: the hex is open." % piece, DIM)
            "curse": _log("%s casts Binding Thread on %s: d6 = %d — %s." % [_unit_name(event.unit), _unit_name(event.target), int(event.roll), ("Bound and slowed" if event.get("slows", false) else "Weakened") if int(event.roll) >= 3 else "Resisted"], GOLD, event.target)
            "attack":
                strike = event
                cast = {}   # what follows is the blow's doing, not an earlier ability's
            "spell":
                strike = {}
                cast = {}
                _log_spell(event)
            "damage":
                if not event.has("spell"): _log_damage(event, strike)   # a spell's hits are in its own line
            "obstacle_attack":
                strike = event
                cast = {}
            "obstacle_damage": _log_obstacle_damage(event, strike)
            "move": _log("%s flytter sig." % _unit_label(event.unit), DIM, event.unit)
            "defend": _log("%s forsvarer sig: +25%% forsvar til næste tur." % _unit_label(event.unit), DIM, event.unit)
        await board.animate(event, animation_speed)
    while said < exchanges.size():
        await _play_exchange(exchanges[said])
        said += 1
    if not charging.is_empty(): board.highlight_key = ""
    _set_state(reply.state)
    board.sync(state)
    if not _deploying(): _place_key = ""
    board.place_key = _place_key
    if not bridge.acknowledge(int(reply.ticket)):
        _log("Noget gik galt i kampen. Du kan ikke give ordrer lige nu.", FOE)
        return
    busy = false
    if _battle_help_due and not _deploying() and state.result == "ongoing": _log_battle_help()
    if state.get("round", 1) > _last_round and state.result == "ongoing":
        _last_round = state.round
        _log("— Runde %d —" % _last_round, GOLD)
    _sync_hotseat()
    _refresh()
    if state.result != "ongoing":
        auto_battle = false
        auto_button.set_pressed_no_signal(false)
        _show_result()
    else:
        _schedule_ai()

## "Alma kaster Stjerneskud! Grimlinger: 10 skade, 2 ud · Isgrimlinger: 10 skade, hele gruppen er ude."
func _log_spell(event: Dictionary) -> void:
    var caster := commander_name if str(event.get("side", "player")) == "player" else "Fjenden"
    if _hotseat() or state.get("skirmish") != null: caster = _side_name(str(event.get("side", "player")))
    # Stacks of one kind are told together: "Grimlinger (4 grupper): 10 skade hver, 4 ud".
    var kinds: Array[String] = []
    var tally: Dictionary = {}   # name -> {groups, damage, kills, gone}
    for hit in event.get("hits", []):
        var name := _unit_name(str(hit.get("unit", "")))
        if not tally.has(name):
            kinds.append(name)
            tally[name] = {"groups": 0, "damage": int(hit.get("damage", 0)), "kills": 0, "gone": 0}
        tally[name].groups += 1
        tally[name].kills += int(hit.get("kills", 0))
        if hit.get("died", false): tally[name].gone += 1
    var parts: Array[String] = []
    for name in kinds:
        var t: Dictionary = tally[name]
        var outcome := "%d skade%s" % [t.damage, " hver" if t.groups > 1 else ""]
        if t.kills > 0: outcome += ", %d ud" % t.kills
        if t.gone == t.groups: outcome += ", hele gruppen er ude" if t.groups == 1 else ", alle grupperne er ude"
        elif t.gone > 0: outcome += ", %d grupper er ude" % t.gone if t.gone > 1 else ", 1 gruppe er ude"
        parts.append("%s%s: %s" % [name, " (%d grupper)" % t.groups if t.groups > 1 else "", outcome])
    var text := "%s kaster %s!" % [caster, str(event.get("spell_name", event.get("spell", "en trylleformel")))]
    if parts.is_empty(): text += " Der er ingen fjender at ramme."
    else: text += " " + " · ".join(parts) + "."
    _log(text, GOLD)

## The commander's spells now in the snapshot (state.spells; [] when none).
func spells() -> Array:
    return state.get("spells", []) if state.get("spells") is Array else []

func _spell(id: String) -> Dictionary:
    for spell in spells():
        if str(spell.get("id", "")) == id: return spell
    return {}

## The spell buttons now on screen.
func spell_buttons() -> Array:
    return _spell_box.get_children()

## The second line of a spell's button: ready, the rounds until it is, or what is in the way.
func _spell_line(spell: Dictionary) -> String:
    var wait := int(spell.get("cooldown_left", 0))
    var uses := int(spell.get("uses_left", -1))
    if wait > 0: return "klar om %d runde%s" % [wait, "" if wait == 1 else "r"]
    if uses == 0: return "brugt i denne kamp"
    var line := "tast S"
    if uses > 0 and int(spell.get("uses", 0)) > 0 and int(spell.get("cooldown", 0)) <= 0: line += "  ·  %d tilbage" % uses
    if not spell.get("usable", false): line = "ikke nu"
    return line

func _spell_tooltip(spell: Dictionary) -> String:
    var lines: Array[String] = [str(spell.get("description", ""))]
    if int(spell.get("cooldown", 0)) > 0:
        lines.append("Kan kastes igen %d runder efter. Din gruppe beholder sin tur." % int(spell.cooldown))
    else:
        lines.append("Din gruppe beholder sin tur.")
    if not spell.get("usable", false) and not str(spell.get("reason", "")).is_empty(): lines.append(str(spell.reason))
    return "\n".join(lines)

func _build_spells() -> void:
    for child in _spell_box.get_children():
        _spell_box.remove_child(child)
        child.queue_free()
    var list := spells()
    var ongoing: bool = state.get("result", "") == "ongoing"
    _spell_box.visible = ongoing and not list.is_empty() and _opening() == 0
    if not _spell_box.visible: return
    var locked: bool = busy or auto_battle or not _human_turn()
    for spell in list:
        var id := str(spell.get("id", ""))
        var button := Board.WrapTipButton.new()
        button.name = "Spell_" + id
        button.set_meta("spell", id)
        button.custom_minimum_size = Vector2(0, 46)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.clip_text = true
        button.add_theme_font_size_override("font_size", 14)
        _style_spell_button(button)
        button.text = "★ %s\n%s" % [str(spell.get("name", id)), _spell_line(spell)]
        button.disabled = locked or not spell.get("usable", false)
        button.tooltip_text = _spell_tooltip(spell)
        button.pressed.connect(cast_spell.bind(id))
        _spell_box.add_child(button)

## A spell button glows starlight blue-gold, apart from the brown orders.
func _style_spell_button(button: Button) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = Color("22304a")
    style.border_color = Color("f7d580")
    style.set_border_width_all(2)
    button.add_theme_stylebox_override("normal", style)
    var hover := style.duplicate() as StyleBoxFlat
    hover.bg_color = Color("324670")
    button.add_theme_stylebox_override("hover", hover)
    var off := style.duplicate() as StyleBoxFlat
    off.bg_color = Color("1c1f28")
    off.border_color = Color("5a5a6a")
    button.add_theme_stylebox_override("disabled", off)
    button.add_theme_color_override("font_color", Color("fff1a8"))
    button.add_theme_color_override("font_disabled_color", Color("8a8fa0"))

## The commander casts spell `id` (button or S); the engine decides whether it may.
func cast_spell(id: String) -> bool:
    if busy or state.is_empty() or state.result != "ongoing" or auto_battle: return false
    var spell := _spell(id)
    if spell.is_empty(): return false
    if not spell.get("usable", false):
        _log("%s kan ikke kastes nu: %s" % [str(spell.get("name", id)), str(spell.get("reason", ""))], FOE)
        return false
    var reply := _decode_reply(bridge.cast_spell(id, _order_side()))
    if not reply.get("ok", false):
        _log(str(reply.get("error", "Det kan du ikke kaste nu.")), FOE)
        return false
    _clear_route()
    _consume(reply)
    return true

## "Tarian (level 2) uses Far Shield on Woad Runners ×10." / "... : rolls 2 — it fails."
func _log_ability(event: Dictionary) -> void:
    var text := "%s uses %s" % [_unit_label(event.unit), str(event.get("ability_name", event.get("ability", "an ability")))]
    var target := str(event.get("target", ""))
    if units.has(target) and target != event.unit: text += " on " + _unit_label(target)
    var roll := int(event.get("roll", 0))
    if roll > 0: text += ": rolls %d — %s" % [roll, "it takes hold" if event.get("success", true) else "it fails"]
    elif not event.get("success", true): text += " — it fails"
    _log(text + ".", GOLD, event.unit)

## "Levy Spearman ×30 is dragged 2 hexes closer." / "… is called 2 hexes back toward Promachos (its own side)."
func _log_shove(event: Dictionary, cast: Dictionary) -> void:
    var hexes: int = event.get("path", []).size()
    var far := "%d hex%s" % [hexes, "" if hexes == 1 else "es"]
    var caster := str(cast.get("unit", ""))
    var own: bool = units.has(caster) and units.has(event.unit) and caster != event.unit and units[caster].player == units[event.unit].player
    var text := ""
    if own and event.get("pull", false): text = "%s is called %s back toward %s, on its own side" % [_unit_label(event.unit), far, _unit_name(caster)]
    elif own: text = "%s is moved %s by %s, on its own side" % [_unit_label(event.unit), far, _unit_name(caster)]
    elif event.get("pull", false): text = "%s is dragged closer %s" % [_unit_label(event.unit), far]
    else: text = "%s is thrown back %s" % [_unit_label(event.unit), far]
    if hexes == 0: text = "%s does not move: the way is blocked" % _unit_label(event.unit)
    elif event.get("stopped_short", false): text += " and stops short: the way is blocked"
    _log(text + ".", TEXT, event.unit)

func _log_damage(event: Dictionary, strike: Dictionary) -> void:
    var victim: String = event.unit
    var kills := int(event.get("kills", 0))
    var left := int(event.get("remaining", 0))
    var outcome := "%d skade" % event.damage
    if units.has(victim) and units[victim].get("companion", false):
        # One figure with a health number: it is hurt or it falls, it is not "1 slain (1 left)".
        # The health is the one on its badge on the field, which the board counts down blow by blow.
        var health: int = board.shown_hp(victim) - int(event.damage)
        if left == 0: outcome += " — %s falder" % units[victim].name
        elif health > 0: outcome += " — %s har %d liv tilbage" % [units[victim].name, health]
        else: outcome += " — %s står stadig" % units[victim].name
    else:
        if kills > 0: outcome += ", %d slået ud" % kills
        outcome += " — hele gruppen er ude" if left == 0 else " (%d tilbage)" % left
    if event.get("bodyguard", false) and not strike.is_empty():
        _log("   » %s steps in front of %s and takes %s." % [_unit_label(victim), _unit_name(strike.target), outcome], TEXT, victim)
    elif strike.is_empty() or strike.target != victim:
        _log("%s får %s." % [_unit_label(victim), outcome], TEXT, victim)
    elif strike.retaliation:
        _log("   » %s slår igen mod %s: %s." % [_unit_label(strike.unit), _unit_label(victim), outcome], TEXT, strike.unit)
    else:
        var verb := "skyder på" if strike.get("ranged", false) else "angriber"
        if strike.get("reaction", false): verb = "skyder på den fremstormende"
        if strike.get("opportunity", false):
            _log("%s når at slå %s, da den går væk: %s." % [_unit_label(strike.unit), _unit_label(victim), outcome], TEXT, strike.unit)
            return
        var pinned := " KLEMT (+50 %, slår ikke igen)" if strike.flanked else ""
        if strike.get("blocked", false): pinned += " hen over de andre (skuddet er spærret: halv skade)"
        if strike.unit == _mad_key and not _mad_key.is_empty():
            var own_side: bool = units.has(strike.unit) and units.has(victim) and units[strike.unit].player == units[victim].player
            var why := "its own side" if own_side else "the nearest stack"
            _log("In its madness %s %s %s (%s)%s: %s." % [_unit_label(strike.unit), verb, _unit_label(victim), why, pinned, outcome], MAD)
            return
        _log("%s %s %s%s: %s." % [_unit_label(strike.unit), verb, _unit_label(victim), pinned, outcome], TEXT, strike.unit)

## "Woad Runners ×10 hack at the tree: 34 damage (26 / 60 left)."
func _log_obstacle_damage(event: Dictionary, strike: Dictionary) -> void:
    var piece := _obstacle_at(event.cell)
    var kind := str(piece.get("kind", "obstacle")).replace("_", " ")
    var left := int(event.get("remaining", 0))
    var shot: bool = strike.get("ranged", false) and strike.get("type", "") == "obstacle_attack"
    var outcome := "%d skade" % int(event.damage)
    if left <= 0: outcome += " — %s er væk, og feltet er frit" % _piece_name(kind)
    else: outcome += " (%d / %d tilbage)" % [left, int(piece.get("max_hp", left))]
    _log("%s %s %s: %s." % [_unit_label(event.unit), "skyder på" if shot else "hugger løs på", _piece_name(kind), outcome], TEXT, event.unit)

## The obstacle (tree, barricade, stakes) on `cell`, or {}.
func _obstacle_at(cell: Array) -> Dictionary:
    if cell.is_empty(): return {}
    for piece in state.get("obstacles", []):
        if int(piece.cell[0]) == int(cell[0]) and int(piece.cell[1]) == int(cell[1]): return piece
    return {}

func _fieldwork_total() -> int:
    var stock: Dictionary = state.get("fieldwork_stock", {})
    return int(stock.get("barricade", 0)) + int(stock.get("stakes", 0))

func _unit_name(key: String) -> String:
    return units[key].name if units.has(key) else key

func _unit_label(key: String) -> String:
    if not units.has(key): return key
    if units[key].get("companion", false): return "%s (level %d)" % [units[key].name, int(units[key].level)]
    return "%s ×%d" % [units[key].name, units[key].count]

## The warning for every exposed companion, longest wording first:
## "Ushari is exposed to Brigands ×12, Grey Wolves ×8", then "Ushari is exposed
## to 2 enemy stacks", then the names alone. [] when nobody is exposed.
func _companion_warnings() -> Array:
    var full: Array[String] = []
    var counted: Array[String] = []
    var exposed: Array[String] = []
    for unit in state.get("units", []):
        if not _mine(unit) or not unit.get("companion", false) or int(unit.count) <= 0 or unit.get("hidden", false): continue
        var threats: Array = unit.get("threats", [])
        if threats.is_empty(): continue
        var names: Array[String] = []
        for key in threats: names.append(_unit_label(key))
        var guard := "" if str(unit.get("bodyguard", "")).is_empty() else " (a bodyguard takes half of melee blows)"
        full.append("%s is exposed to %s%s" % [unit.name, ", ".join(names), guard])
        counted.append("%s is exposed to %d enemy stack%s%s" % [unit.name, threats.size(), "" if threats.size() == 1 else "s", " (has a bodyguard)" if not guard.is_empty() else ""])
        exposed.append(str(unit.name))
    if full.is_empty(): return []
    var out: Array = []
    var red := Board.DANGER_COLOR.to_html(false)
    for wording in ["; ".join(full), "; ".join(counted), "Exposed to enemy stacks: %s" % ", ".join(exposed),
            "%d of your characters are exposed to enemy stacks" % exposed.size()]:
        out.append("[color=#%s]⚠ %s.[/color]" % [red, wording])
    return out

func _refresh() -> void:
    # No move range while orders are given, nor on a reckless stack's own turn.
    board.locked = busy or auto_battle or _opening() > 0 or _deploying() or _reckless_turn()
    board.queue_redraw()
    var ongoing: bool = state.get("result", "") == "ongoing"
    if ongoing:
        var player_turn: bool = state.get("player_turn", false)
        var whose := "DIN TUR" if player_turn and not auto_battle else ("SPILLET KÆMPER FOR DIG" if player_turn else "FJENDENS TUR")
        if _hotseat():
            # Two humans: name the side whose stack acts, so the right player takes the mouse.
            player_turn = str(state.get("active_side", "player")) == "player"
            whose = "%s'S TURN%s" % [_side_name(str(state.get("active_side", "player"))).to_upper(), " (AUTO-BATTLE)" if auto_battle else ""]
        elif state.get("skirmish") != null and not player_turn: whose = "%s'S TURN" % _side_name("enemy").to_upper()
        if busy: whose = "vent lidt…"
        if _deploying() and _hotseat():
            turn_label.text = "BEFORE BATTLE  ·  %s DEPLOYS" % _side_name(_side()).to_upper()
            turn_label.add_theme_color_override("font_color", FRIEND if _side() == "player" else FOE)
        elif _deploying():
            turn_label.text = "FØR KAMPEN  ·  STIL DIG OP" + ("  ·  BAGHOLD: FJENDEN STARTER" if state.get("enemy_first", false) else "")
            turn_label.add_theme_color_override("font_color", FOE if state.get("enemy_first", false) else GOLD)
        elif _opening() > 0:
            turn_label.text = "BEFORE BATTLE   ·   MARSHAL: CHOOSE WHO ACTS FIRST"
            turn_label.add_theme_color_override("font_color", GOLD)
        elif state.get("mad_turn", false):
            turn_label.text = "ROUND %d   ·   %s HAS GONE MAD" % [state.get("round", 1), _unit_label(state.get("active", "")).to_upper()]
            turn_label.add_theme_color_override("font_color", MAD)
        elif _reckless_turn():
            turn_label.text = "ROUND %d   ·   %s CHARGES ON HIS OWN" % [state.get("round", 1), _unit_name(state.get("active", "")).to_upper()]
            turn_label.add_theme_color_override("font_color", CHARGE)
        else:
            turn_label.text = "RUNDE %d   ·   %s   ·   %s" % [state.get("round", 1), _unit_label(state.get("active", "")), whose]
            turn_label.add_theme_color_override("font_color", FRIEND if player_turn else FOE)
    _build_abilities()
    _build_spells()
    _build_initiative()
    defend.disabled = busy or auto_battle or not _human_turn() or not ongoing or _reckless_turn()
    begin_button.visible = (_opening() > 0 or _deploying()) and ongoing
    var choosing := _opening() > 0 and not _deploying() and ongoing
    _marshal_panel.visible = choosing
    var button_parent: Node = _marshal_panel if choosing else self
    if begin_button.get_parent() != button_parent: begin_button.reparent(button_parent)
    begin_button.position = Vector2(660, 684) if choosing else Vector2(830, 458)
    begin_button.size = Vector2(380, 48) if choosing else Vector2(400, 46)
    var placed := "Færdig · start kampen · Enter"
    if _hotseat() and _side() == "player": placed = "Finish placement · hand over to %s · Enter" % _side_name("enemy")
    begin_button.text = placed if _deploying() else ("Pick your starter above" if _orders.is_empty() else "Begin with %s · Enter" % _unit_name(_orders[0]))
    _marshal_help.text = "1. Click a troop below to choose who acts first.\n2. Press Begin to enter the battlefield and move on green hexes.\nYour Marshal skill beats every enemy's initiative roll. Choose up to %d." % _opening()
    var chosen_names: Array[String] = []
    for key in _orders: chosen_names.append(_unit_name(key))
    _marshal_selection.text = "No starter selected. Click a troop above." if chosen_names.is_empty() else "YOUR OPENING ORDER: " + " → ".join(chosen_names) + "\nClick a selected troop again to remove it. Round 2 uses the dice order."
    _orders_scroll.visible = _opening() > 0 and not _deploying() and ongoing
    skip_orders_button.visible = _orders_scroll.visible
    skip_orders_button.disabled = busy
    _refresh_order_choices()
    _fieldwork_box.visible = _deploying() and ongoing and _fieldwork_total() > 0
    if int(state.get("fieldwork_stock", {}).get(_fieldwork_kind, 0)) == 0:
        _fieldwork_kind = "stakes" if int(state.get("fieldwork_stock", {}).get("stakes", 0)) > 0 else "barricade"
    for button in _fieldwork_box.get_children():
        var kind: String = button.name
        var stock := int(state.get("fieldwork_stock", {}).get(kind, 0))
        var used := 0
        for work in state.get("fieldworks", []):
            if work.kind == kind: used += 1
        button.text = ("› " if kind == _fieldwork_kind else "") + kind.capitalize() + "  ·  %d / %d placed" % [used, stock]
        button.disabled = busy or stock == 0
        button.tooltip_text = "Blocks movement and all arrows." if kind == "barricade" else "Blocks movement; arrows pass over it."
    # Once the battle is over only the way out is left: no greyed orders above it.
    defend.visible = not begin_button.visible and ongoing
    retreat.visible = ongoing
    auto_button.visible = ongoing
    begin_button.disabled = busy or (_opening() > 0 and not _deploying() and _orders.is_empty())
    retreat.disabled = busy or not ongoing
    auto_button.disabled = not ongoing or _opening() > 0 or (_hotseat() and _deploying())
    auto_button.tooltip_text = "Choose or explicitly skip Marshal orders before enabling auto-battle." if _opening() > 0 else "Lad spillet styre dine grupper, indtil du slår det fra igen."
    if _hotseat():
        auto_button.text = "Auto · %s" % _side_name(_side())
        auto_button.tooltip_text = "Each player places their own stacks first." if _deploying() else "Auto-battle: the AI commands this side's stacks. Applies to the side whose turn it is now; the other side keeps its own setting."
    _update_inspection()
    _update_legend()
    _update_status()

## The key under the buttons: what the colours and marks now on the board mean.
func _update_legend() -> void:
    var ongoing: bool = state.get("result", "") == "ongoing"
    legend.visible = ongoing and not (_opening() > 0 and not _deploying())
    if not legend.visible: return
    var lines: Array[String] = []
    var gold := GOLD.to_html(false)
    if _deploying():
        lines.append("[color=#%s]Guldkant, en prik på hvert felt[/color] = her må du stille dine grupper op." % gold)
        if _fieldwork_total() > 0: lines.append("[color=#b9b27c]Ochre hexes[/color] = where barricades and stakes may be built.")
        if _hotseat(): lines.append("The other army is not shown until both sides have placed theirs.")
        elif state.get("skirmish") != null: lines.append("%s's army already stands where it will start." % _side_name("enemy"))
        legend.text = "\n".join(lines)
        return
    if not _ability_id.is_empty():
        lines.append("[color=#d79be6]Pink hexes[/color] = where %s may be used." % str(_active_ability(_ability_id).get("name", "the ability")))
    else:
        lines.append("[color=#8fd6a0]Grøn[/color] = her kan gruppen gå hen · [color=#e0735a]rød[/color] = kan angribes")
    var kinds := {}
    var guarded := false
    var chipped := false
    for unit in state.get("units", []):
        if int(unit.count) <= 0 or unit.get("hidden", false): continue
        for area in Board.aura_areas(unit): kinds[area.kind] = true
        guarded = guarded or not str(unit.get("bodyguard", "")).is_empty()
        chipped = chipped or not Board.effect_chips(unit).is_empty()
    if not kinds.is_empty():
        var words: Array[String] = []
        for kind in ["defence", "attack", "speed", "hinder"]:
            if kinds.has(kind): words.append("[color=#%s]%s[/color]" % [Board.AURA_COLORS[kind].to_html(false), Board.AURA_WORDS[kind]])
        lines.append("Outlined area = an aura's reach: %s" % " · ".join(words))
    if guarded:
        lines.append("[color=#%s]Gold shield[/color] = bodyguard: takes half the melee blows aimed at the character beside it" % gold)
    if chipped:
        lines.append("Chips: D defence · A attack · S speed · M moves · %% damage, [color=#%s]+ raised[/color] [color=#%s]− lowered[/color] (point at a stack for numbers)" % [Board.BONUS_COLOR.to_html(false), Board.PENALTY_COLOR.to_html(false)])
    legend.text = "\n".join(lines)

# ── Turn order bar ────────────────────────────────────────────────────────────

func _build_initiative() -> void:
    for child in initiative.get_children():
        initiative.remove_child(child)
        child.queue_free()
    _band_note.visible = state.get("result", "") != "ongoing" and not state.is_empty()
    if _band_note.visible:
        # No turns left to show: the band says what the battle cost each side.
        order_caption.text = "KAMPEN ER SLUT · så meget kostede den"
        var costs: Array[String] = []
        for side in ["player", "enemy"]:
            var record: Dictionary = state.get("battle", {}).get("sides", {}).get(side, {})
            if record.is_empty(): continue
            var cost := "%s: mistede %d af %d" % [_side_name(side), int(record.get("troops_lost", 0)), int(record.get("troops", 0))]
            if int(record.get("characters", 0)) > 0: cost += ", %d of %d special character%s fallen" % [int(record.get("characters_fallen", 0)), int(record.characters), "" if int(record.characters) == 1 else "s"]
            costs.append(cost)
        _band_note.text = "\n".join(costs)
        return
    var slots := 0
    var order: Array = []
    if _opening() > 0: order.append_array(_orders)
    for slot in state.get("initiative", []):
        if units.get(slot.key, {}).get("hidden", false): continue   # hotseat deployment: the other side's army stays unseen
        if not slot.acted and units.has(slot.key) and slot.key not in order: order.append(slot.key)
    for key in order:
        initiative.add_child(_portrait(key, slots == 0, false, slots + 1))
        slots += 1
    order_caption.text = ("ROUND 1 PREVIEW · Marshal choices first, then speed + d6" if _opening() > 0 else "RÆKKEFØLGE · Fart + terning, højeste tal først") \
        + " · %s" % _ties_text()
    var next: Array = state.get("next_round", [])
    if not next.is_empty() and slots < 16:
        var divider := Label.new()
        divider.text = "RUNDE\n%d" % (int(state.round) + 1)
        divider.custom_minimum_size = Vector2(54, 70)
        divider.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        divider.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        divider.add_theme_font_size_override("font_size", 12)
        divider.add_theme_color_override("font_color", DIM)
        initiative.add_child(divider)
        var next_place := 0
        for key in next:
            if slots >= 16: break
            if units.get(key, {}).get("hidden", false): continue
            next_place += 1
            initiative.add_child(_portrait(key, false, true, next_place))
            slots += 1

func _portrait(key: String, active: bool, upcoming := false, place := 1) -> Control:
    var unit: Dictionary = units[key]
    var frame := Panel.new()
    frame.name = ("Next_" if upcoming else "Turn_") + key
    frame.custom_minimum_size = Vector2(62, 70)
    var who := _unit_label(key) + ((" · " + str(unit.get("style", ""))) if Board.uses_token(unit) else "")
    frame.tooltip_text = "%s · %s · Fart %d + terning %d = %d (højeste tal starter)" % [who, _owner_text(unit) if state.get("skirmish") != null else ("din" if unit.player else "fjende"), unit.speed, int(unit.get("initiative_roll", 0)), int(unit.get("initiative_score", unit.speed))]
    if unit.get("bitten", false): frame.tooltip_text += "\nBITTEN (rabies): " + BITE_RULE + "."
    if unit.get("reckless", false): frame.tooltip_text += "\nRECKLESS: " + RECKLESS_RULE
    var style := StyleBoxFlat.new()
    style.bg_color = Color("26372c") if unit.player else Color("3f2320")
    style.border_color = GOLD if active else (FRIEND if unit.player else FOE)
    style.set_border_width_all(3 if active else 1)
    frame.add_theme_stylebox_override("panel", style)
    frame.modulate = Color(1, 1, 1, 0.62) if upcoming else Color.WHITE
    if Board.uses_token(unit):
        # A class character: the same token as on the board (side colour, name letters, style mark).
        var token := Board.make_token(unit)
        token.position = Vector2(31, 27)
        token.scale = Vector2.ONE * 0.84
        frame.add_child(token)
    else:
        var picture := TextureRect.new()
        picture.texture = Board.unit_texture(unit.id)
        picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        picture.position = Vector2(4, 2)
        picture.size = Vector2(54, 48)
        picture.flip_h = not unit.player
        picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
        frame.add_child(picture)
    var count := Label.new()
    count.text = "%d+%d=%d" % [int(unit.speed), int(unit.get("initiative_roll", 0)), int(unit.get("initiative_score", unit.speed))]
    count.position = Vector2(0, 48)
    count.size = Vector2(62, 20)
    count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    count.add_theme_font_size_override("font_size", 13)
    count.add_theme_color_override("font_color", FRIEND if unit.player else FOE)
    count.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(count)
    var number := Label.new()
    number.text = str(place)
    number.position = Vector2(3, 0)
    number.add_theme_font_size_override("font_size", 14)
    number.add_theme_color_override("font_color", GOLD)
    number.add_theme_color_override("font_outline_color", Color.BLACK)
    number.add_theme_constant_override("outline_size", 5)
    number.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(number)
    if unit.get("bitten", false):
        var bite := Board._bite_mark()
        bite.position = Vector2(52, 10)
        bite.visible = true
        frame.add_child(bite)
    if _opening() > 0 and unit.player and not upcoming:
        frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        frame.tooltip_text += " · Click to choose or remove a Marshal opening order"
        frame.gui_input.connect(func(event: InputEvent):
            if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
                _toggle_order(unit.cell)
                frame.accept_event())
    frame.mouse_entered.connect(func():
        board.highlight_key = key
        _hover_key = key
        board.queue_redraw()
        _update_inspection())
    frame.mouse_exited.connect(func():
        board.highlight_key = ""
        _hover_key = ""
        board.queue_redraw()
        _update_inspection())
    return frame

# ── Stack inspection ──────────────────────────────────────────────────────────

## How tall the unit panel may be: down to the row of ability buttons and Defend.
func _inspection_room() -> float:
    return 230.0 if _spell_box != null and _spell_box.visible else 284.0

## Shows `text` in the unit panel at the largest size (from `largest` down to 12)
## at which all of it fits; only when even 12 is too much does the panel scroll.
## Shows in `label` the first of `texts` that fits `room` pixels of height at one
## of the font `sizes` (largest first; a text is tried at every size before the
## next, shorter, text). Returns which text it was, or -1 when none fits (the
## last one then stands at the smallest size).
func _fit_text(label: RichTextLabel, texts: Array, sizes: Array, room: float) -> int:
    for index in texts.size():
        label.text = str(texts[index])
        for font_size in sizes:
            for font in ["normal_font_size", "bold_font_size"]: label.add_theme_font_size_override(font, font_size)
            if label.get_content_height() <= room: return index
    return -1

## The status line: `text` whole if it fits its two lines, else `brief` (when
## given), else `text` without its last " · " parts, an ellipsis in their place:
## it never ends in the middle of a sentence.
func _show_status(text: String, brief := "") -> void:
    var texts: Array = [text]
    if not brief.is_empty(): texts.append(brief)
    var parts := (brief if not brief.is_empty() else text).split(" · ")
    for keep in range(parts.size() - 1, 0, -1): texts.append(" · ".join(parts.slice(0, keep)) + " · …")
    _fit_text(status, texts, [15, 14, 13, 12], STATUS_ROOM)
    # One line sits in the middle of the strip, two fill it.
    status.position.y = 623.0 + maxf(0.0, (STATUS_ROOM - status.get_content_height()) / 2.0)
    status.size.y = STATUS_ROOM

## The warning over the field: every exposed character with the stacks that can
## reach it, on one line if it fits, on two small ones if not; when even that is
## too much, how many stacks instead of their names.
func _show_warning(texts: Array) -> void:
    warning.size.y = WARNING_LINE
    _warning_back.hide()
    if texts.is_empty() or str(texts[0]).is_empty():
        warning.text = ""
        return
    if _fit_text(warning, [texts[0]], [14, 13, 12], WARNING_LINE) == 0: return
    warning.size.y = WARNING_ROOM
    _fit_text(warning, texts, [13, 12], WARNING_ROOM)
    _warning_back.size = Vector2(742, minf(WARNING_ROOM, warning.get_content_height()) + 6.0)
    _warning_back.show()

func _show_inspection(text: String, largest := 16) -> void:
    inspection.text = text
    inspection.scroll_active = false
    for font_size in range(largest, 11, -1):
        for font in ["normal_font_size", "bold_font_size"]: inspection.add_theme_font_size_override(font, font_size)
        if inspection.get_content_height() <= inspection.size.y: return
    inspection.scroll_active = true

func _update_inspection() -> void:
    inspection.size.y = _inspection_room()
    if _opening() > 0 and not _deploying():
        inspection.size.y = 110
        _show_inspection("[color=#f7d580][b]MARSHAL · OPENING ORDERS[/b][/color]\nChoose up to %d friendly stacks below, on the board, or in the turn bar. They act first in your chosen order.\nThis selects who acts; move on green hexes after starting. Round 2 uses the dice order." % _opening(), 14)
        return
    if _deploying():
        var unit: Dictionary = units.get(_hover_key, {})
        if not unit.is_empty() and int(unit.count) > 0:
            if _fieldwork_total() > 0: inspection.size.y = 168
            _inspect(unit)
            return
        var lines: Array[String] = ["[color=#f7d580][b]STIL DIG OP[/b][/color]",
            "Du må stille dig op inden for guldkanten. Klik på en af dine grupper og så på et felt for at stille den der (klik på en anden af dine grupper for at bytte plads). Højreklik eller Esc sætter den ned igen.",
            "Tryk Enter, når du er klar. Så starter kampen."]
        if _hotseat():
            lines[0] = "[color=#f7d580][b]DEPLOYMENT · %s[/b][/color]" % _side_name(_side()).to_upper()
            lines[2] = "The other army stays hidden until both sides have placed theirs. " + ("Finish placement (Enter) hands the screen to %s." % _side_name("enemy") if _side() == "player" else "Finish placement (Enter) starts the battle.")
        if state.get("enemy_first", false):
            lines.append("[color=#%s][b]BAGHOLD[/b]: Fjenden starter i første runde. Stil de svageste bagest.[/color]" % FOE.to_html(false))
        if state.get("obstacles", []).any(func(piece): return not piece.get("fieldwork", false)):
            lines.append("Træer spærrer både for at gå og for at skyde. Alle grupper kan fælde et træ, og så er feltet frit.")
        if _fieldwork_total() > 0:
            lines.append("[color=#f7d580]FIELDWORKS[/color]: choose one below, then click an ochre hex with no stack picked up. Barricades block arrows, stakes only movement. Right-click a piece to recover it.")
            inspection.size.y = 168
        _show_inspection("\n".join(lines), 14)
        return
    if state.get("result", "") != "ongoing" and not state.is_empty(): return
    for key in [_hover_key, _pinned_key, state.get("active", "")]:
        if units.has(key) and int(units[key].count) > 0:
            _inspect(units[key])
            return

func _inspect(unit: Dictionary) -> void:
    var colour := FRIEND if unit.player else FOE
    var lines: Array[String] = []
    var acting := "FIRST TO ACT, unless your orders say otherwise" if _opening() > 0 else ("STARTER, når kampen går i gang" if _deploying() else "HAR TUR NU")
    var tag := acting if unit.key == state.get("active", "") else ("bliver stående på skærmen · højreklik på et tomt felt for at slippe" if unit.key == _pinned_key else "")
    var companion: bool = unit.get("companion", false)
    var class_character := not str(unit.get("sc_class", "")).is_empty()
    if companion:
        # A class character wears its side's colour everywhere; a campaign companion keeps its gold.
        lines.append("[font_size=21][b][color=#%s]%s[/color][/b][/font_size]" % [(colour if class_character else GOLD).to_html(false), unit.name])
        var role := "Companion"
        if class_character:
            var style := str(unit.get("style", ""))
            role = "%s · %s" % [_owner_text(unit), style.capitalize() if not style.is_empty() else "Special character"]
            if Board.STYLE_HELP.has(style): role += " (%s)" % Board.STYLE_HELP[style]
        lines.append("[color=#%s]%s · level %d%s[/color]" % [DIM.to_html(false), role, int(unit.level), ("  ·  " + tag) if not tag.is_empty() else ""])
        lines.append("Health  %d / %d  ·  one figure: when it falls, it is out of the fight" % [unit.hp, unit.unit_hp])
    else:
        lines.append("[font_size=21][b][color=#%s]%s ×%d[/color][/b][/font_size]" % [colour.to_html(false), unit.name, unit.count])
        lines.append("[color=#%s]%s%s[/color]" % [DIM.to_html(false), _owner_text(unit), ("  ·  " + tag) if not tag.is_empty() else ""])
        lines.append("Liv  %d / %d på den forreste  ·  %d i alt" % [unit.get("hp_left", unit.unit_hp), unit.unit_hp, unit.hp])
    lines.append("Angreb %d  ·  Forsvar %d  ·  Skade %d–%d hver" % [unit.attack, unit.defense, unit.get("min_damage", 0), unit.get("max_damage", 0)])
    lines.append("Fart %d (højere fart kommer tidligere til)  ·  Går %d felter pr. tur" % [unit.speed, unit.get("move", 0)])
    if "witch_knife" in unit.get("abilities", []):
        lines.append("Knife: 4–7 physical damage (+1 per level); adjacent targets only.")
    elif unit.ranged and unit.get("engaged", false):
        lines.append("[color=#%s]I NÆRKAMP: En fjende står lige ved siden af. Den kan ikke skyde, kun slås (halv skade)[/color]" % FOE.to_html(false))
    elif unit.ranged: lines.append("Skyder  ·  %d / %d skud  ·  får ikke igen, når den skyder  ·  halv skade i nærkamp" % [unit.shots, unit.get("shots_max", unit.shots)])
    if unit.get("readied_shot", false) and int(unit.get("shots", 0)) > 0:
        lines.append("[color=#%s]Readied shot: fires once a round at an enemy moving closer[/color]" % GOLD.to_html(false))
    elif not unit.ranged: lines.append("Nærkamp  ·  kan kun angribe dem lige ved siden af")
    # What the chips on the stack stand for, in numbers.
    var raised := Board.BONUS_COLOR.to_html(false)
    if unit.get("defending", false):
        lines.append("[color=#%s][b]D+[/b] FORSVARER SIG: +25%% forsvar til næste tur[/color]" % raised)
    var from_auras := _aura_text(unit)
    if not from_auras.is_empty():
        var lowered: bool = "−" in from_auras and not "+" in from_auras
        lines.append("[color=#%s]From auras nearby: %s[/color]" % [Board.PENALTY_COLOR.to_html(false) if lowered else raised, from_auras])
    for entry in unit.get("statuses", []):
        var turns := int(entry.get("turns", 0))
        lines.append("[color=#%s]%s: %s · %d more turn%s[/color]" % [Board.OTHER_COLOR.to_html(false), str(entry.get("name", entry.get("id", ""))), _modifier_text(entry), turns, "" if turns == 1 else "s"])
    if int(unit.get("aura_radius", 0)) > 0:
        lines.append("[color=#%s]Aura (blue outline): stacks within %d hex get +%d defence while %s stands[/color]" % [GOLD.to_html(false), int(unit.aura_radius), int(unit.aura_defense), unit.name])
    for ability in unit.get("ability_list", []):
        lines.append(_ability_line(ability))
    if companion:
        var guard: String = unit.get("bodyguard", "")
        lines.append("Bodyguard (gold shield): %s" % (_unit_label(guard) + " takes half of each melee blow aimed at %s" % unit.name if not guard.is_empty() else "none — keep a stack beside %s" % unit.name))
    var notes: Array[String] = []
    if unit.get("mad", false):
        lines.append("[color=#%s][b]MAD[/b] this turn: takes no orders and attacks the nearest stack, friend or foe[/color]" % MAD.to_html(false))
    if unit.get("bitten", false):
        lines.append("[color=#%s][b]BITTEN[/b] (rabies): %s. %s.[/color]" % [MAD.to_html(false), BITE_RULE, CURE_RULE])
    if unit.get("reckless", false):
        lines.append("[color=#%s][b]Reckless[/b] · %s[/color]" % [CHARGE.to_html(false), RECKLESS_RULE])
    if "rabid" in unit.get("abilities", []):
        lines.append("[color=#%s]Rabid: 1 bite in 10 that lands infects the stack it hits[/color]" % MAD.to_html(false))
    notes.append("har slået igen i denne runde" if unit.get("retaliated", false) else "slår igen én gang i denne runde")
    var acted := false
    for slot in state.get("initiative", []):
        if slot.key == unit.key: acted = slot.acted
    if acted: notes.append("har haft sin tur")
    lines.append("[color=#%s]%s[/color]" % [DIM.to_html(false), " · ".join(notes)])
    var names: Array[String] = []
    for ability in unit.get("abilities", []):
        if str(ability) != "companion": names.append(str(ability).replace("_", " "))   # said in the lines above
    if not names.is_empty(): lines.append("[color=#%s]Særligt: %s[/color]" % [DIM.to_html(false), ", ".join(names)])
    _show_inspection("\n".join(lines))

## Whose a stack is, as the inspector says it.
func _owner_text(unit: Dictionary) -> String:
    if state.get("skirmish") != null: return _side_name(str(unit.get("side", "player" if unit.player else "enemy")))
    return "Din flok" if unit.player else "Fjende"

## "+2 defence, +20% damage" from a status entry or (aura_* keys) a unit.
func _modifier_text(entry: Dictionary) -> String:
    var text := Board.modifier_text(entry)
    return text if not text.is_empty() else "in effect"

func _aura_text(unit: Dictionary) -> String:
    return Board.modifier_text({"attack": unit.get("aura_attack", 0), "defense": unit.get("aura_bonus", 0),
        "speed": unit.get("aura_speed", 0), "damage_pct": unit.get("aura_damage_pct", 0)})

## One inspector line for an ability of the stack:
## "Aura · Kindred Ward (friends within 2 hexes: +2 defence): Friends within ..."
func _ability_line(ability: Dictionary) -> String:
    var kind := str(ability.get("kind", "passive"))
    var tag := kind.capitalize()
    var title := str(ability.get("name", ability.get("id", "")))
    var colour := GOLD if kind != "active" else Board.OTHER_COLOR
    var numbers := ""
    if kind == "aura":
        # The engine's numbers at this level, in the colour its reach is outlined in.
        var aura: Dictionary = ability.get("aura", {}).duplicate()
        if int(aura.get("radius", 0)) <= 0: aura["radius"] = int(ability.get("radius", 0))
        if int(aura.radius) > 0:
            numbers = " (%s)" % Board.aura_gives(aura)
            colour = Board.AURA_COLORS.get(Board.aura_kind(aura), GOLD)
    if kind == "active":
        tag = "Ability"
        if int(ability.get("cooldown_left", 0)) > 0: tag += " (ready in %d)" % int(ability.cooldown_left)
    return "[color=#%s]%s · [b]%s[/b]%s: %s[/color]" % [colour.to_html(false), tag, title, numbers, str(ability.get("description", ""))]

## The auras whose reach covers `cell`, for the status line: " · Inside Tarian's Kindred Ward (friends within 2 hexes: +2 defence)".
func _auras_at(cell: Array) -> String:
    if cell.is_empty(): return ""
    var parts: Array[String] = []
    for unit in state.get("units", []):
        if int(unit.count) <= 0 or unit.get("hidden", false): continue
        for area in Board.aura_areas(unit):
            if _hex_distance(unit.cell, cell) <= int(area.radius): parts.append("%s's %s (%s)" % [unit.name, area.name, area.gives])
    return (" · Inside " + ", ".join(parts)) if not parts.is_empty() else ""

# ── Abilities ─────────────────────────────────────────────────────────────────

## The active stack's ability `id` as the engine reports it now, or {}.
func _active_ability(id: String) -> Dictionary:
    for ability in state.get("active_abilities", []):
        if str(ability.get("id", "")) == id: return ability
    return {}

## The buttons now on screen, in key order (1, 2, 3).
func ability_buttons() -> Array:
    return _ability_box.get_children()

## One button per active ability of the stack whose turn it is; passive and aura
## abilities are in the inspector. Nothing here knows any ability by its id.
func _build_abilities() -> void:
    for child in _ability_box.get_children():
        _ability_box.remove_child(child)
        child.queue_free()
    var ongoing: bool = state.get("result", "") == "ongoing"
    var list: Array = []
    if ongoing and _opening() == 0 and not _deploying():
        for ability in state.get("active_abilities", []):
            if str(ability.get("kind", "")) == "active": list.append(ability)
    _ability_box.visible = not list.is_empty()
    var locked: bool = busy or auto_battle or not _human_turn() or _reckless_turn()
    if locked or not _active_ability(_ability_id).get("usable", false): _ability_id = ""
    for index in list.size():
        var ability: Dictionary = list[index]
        var id := str(ability.id)
        var button := Board.WrapTipButton.new()   # its tooltip holds the whole description, wrapped
        button.name = "Ability_" + id
        button.set_meta("ability", id)
        button.custom_minimum_size = Vector2(0, 46)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.clip_text = true
        button.add_theme_font_size_override("font_size", 13)
        _style_button(button)
        var wait := int(ability.get("cooldown_left", 0))
        var second := "key %d" % (index + 1)
        if wait > 0: second = "ready in %d turn%s" % [wait, "" if wait == 1 else "s"]
        elif not ability.get("usable", false): second = "not now"
        button.text = "Cancel · Esc" if id == _ability_id else "%s\n%s" % [str(ability.name), second]
        button.disabled = locked or not ability.get("usable", false)
        button.tooltip_text = _ability_help(ability, true)
        button.pressed.connect(press_ability.bind(id))
        button.mouse_entered.connect(func():
            _ability_hover = id
            _update_status())
        button.mouse_exited.connect(func():
            if _ability_hover == id: _ability_hover = ""
            _update_status())
        _ability_box.add_child(button)
    board.ability_mode = not _ability_id.is_empty()
    board.ability_targets = _active_ability(_ability_id).get("targets", []) if board.ability_mode else []
    # Ability buttons share their row with Defend: it narrows beside them, and has the row to itself otherwise.
    defend.clip_text = true
    defend.text = "Forsvar\ntast D" if _ability_box.visible else DEFEND_TEXT
    defend.add_theme_font_size_override("font_size", 13 if _ability_box.visible else 16)
    defend.position = Vector2(1100, 458) if _ability_box.visible else Vector2(830, 458)
    defend.size = Vector2(130, 46) if _ability_box.visible else Vector2(400, 46)
    defend.tooltip_text = "Forsvar: +25 % forsvar til gruppens næste tur. Turen slutter."

## "range 6, usable again after 2 turns, ends the turn"
func _ability_facts(ability: Dictionary) -> String:
    var facts: Array[String] = []
    if int(ability.get("range", 0)) > 0: facts.append("range %d" % int(ability.range))
    if int(ability.get("cooldown", 0)) > 0: facts.append("usable again after %d turn%s" % [int(ability.cooldown), "" if int(ability.cooldown) == 1 else "s"])
    facts.append("ends the turn" if ability.get("ends_turn", true) else "does not end the turn")
    return ", ".join(facts)

## What an ability does, how far, how often, and (when it cannot be used) why.
func _ability_help(ability: Dictionary, lines := false) -> String:
    var parts: Array[String] = [str(ability.get("description", ""))]
    parts.append(_ability_facts(ability).capitalize() + ".")
    if not ability.get("usable", false):
        var reason := str(ability.get("reason", ""))
        parts.append("Cannot be used now: %s" % (reason if not reason.is_empty() else "it is not this stack's turn."))
    return ("\n" if lines else " ").join(parts)

## An ability button (or its number key): abilities that need no target fire at
## once; the others light their legal hexes and wait for a click on one.
func press_ability(id: String) -> bool:
    var ability := _active_ability(id)
    if ability.is_empty() or busy or auto_battle or not _human_turn() or _reckless_turn(): return false
    if not ability.get("usable", false):
        _log("%s cannot be used now: %s" % [str(ability.get("name", id)), str(ability.get("reason", ""))], FOE)
        return false
    if str(ability.get("targeting", "")) in ["self", "none"]:
        var targets: Array = ability.get("targets", [])
        return use_ability(id, Vector2i(targets[0][0], targets[0][1]) if not targets.is_empty() else Vector2i.ZERO)
    _ability_id = "" if _ability_id == id else id
    _clear_route()
    _stand = {}
    _refresh()
    return true

## The active stack uses ability `id` on `cell` (the engine decides whether it may).
func use_ability(id: String, cell := Vector2i.ZERO) -> bool:
    if busy or state.is_empty() or state.result != "ongoing": return false
    if _reckless_turn(): return _refuse_reckless()
    var reply := _decode_reply(bridge.use_ability(id, cell.x, cell.y, _order_side()))
    if not reply.get("ok", false):
        _log(str(reply.get("error", "That ability cannot be used there.")), FOE)
        return false
    _clear_route()
    _consume(reply)
    return true

# ── Hotseat ───────────────────────────────────────────────────────────────────

func _build_handover() -> void:
    handover = Control.new()
    handover.name = "Handover"
    handover.size = size
    handover.mouse_filter = Control.MOUSE_FILTER_STOP
    handover.z_index = 60
    add_child(handover)
    _handover_shade = ColorRect.new()
    _handover_shade.name = "Shade"
    _handover_shade.size = size
    _handover_shade.color = Color("14110c")
    handover.add_child(_handover_shade)
    _handover_label = _label(Vector2(190, 250), Vector2(900, 180), 26)
    _handover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _handover_label.reparent(handover)
    var ready := _button("Show my deployment · Enter", Vector2(440, 470), close_handover)
    ready.name = "Ready"
    ready.reparent(handover)
    handover.hide()

## Each deployment of a hotseat battle opens behind a cover, so the player who is
## not placing can look away first. (The engine also hides the other army.)
func _sync_hotseat() -> void:
    if not _hotseat(): return
    if state.get("result", "") == "ongoing":
        auto_battle = bool(state.get("auto", {}).get(_side(), false))
        auto_button.set_pressed_no_signal(auto_battle)
    if _deploying() and state.get("result", "") == "ongoing" and _handover_shown_for != _side():
        _handover_shown_for = _side()
        var other := "enemy" if _side() == "player" else "player"
        _handover_label.text = "%s places their army now.\n\n%s: look away until %s.\nNeither side sees the other's placement." % [
            _side_name(_side()).to_upper(), _side_name(other), "it is your turn to place" if _side() == "player" else "the battle starts"]
        handover.show()
    elif not _deploying(): handover.hide()

func close_handover() -> void:
    handover.hide()

func _auto_toggled(enabled: bool) -> void:
    if not _hotseat():
        auto_battle = enabled
        _refresh()
        _schedule_ai()
        return
    _auto_wish = 1 if enabled else 0
    if not busy: _apply_auto()

## Hotseat: auto-battle is the engine's flag for one side (set_auto), here the side whose turn it is.
func _apply_auto() -> void:
    if _auto_wish < 0 or state.get("result", "") != "ongoing": return
    var enabled := _auto_wish == 1
    _auto_wish = -1
    var reply := _decode_reply(bridge.set_auto(_side(), enabled))
    if not reply.get("ok", false):
        _log(str(reply.get("error", "Det kunne ikke ændres lige nu.")), FOE)
        return
    _set_state(reply.state)
    board.sync(state)
    _log("Spillet kæmper %s for %s." % ["nu" if enabled else "ikke længere", _mid(_side_name(_side()))], DIM)
    _sync_hotseat()
    _refresh()
    _schedule_ai()

# ── Hover forecast ────────────────────────────────────────────────────────────

func _cell_hovered(cell: Vector2i, inside: bool) -> void:
    _hover_cell = [cell.x, cell.y] if inside else []
    board.hover_cell = _hover_cell
    var unit := _unit_at(_hover_cell)
    _hover_key = unit.key if not unit.is_empty() else ""
    _stand = _pick_stand()
    _update_inspection()
    _update_status()

func _pointer_moved(point: Vector2) -> void:
    _pointer = point
    if board.hover_kind == "attack" and _hover_options().size() > 1:
        var before := _stand
        _stand = _pick_stand()
        if _stand != before: _update_status()

# ── Routes (waypoints) ────────────────────────────────────────────────────────

func _occupied() -> Dictionary:
    var taken := {}
    for work in state.get("obstacles", state.get("fieldworks", [])): taken[Vector2i(work.cell[0], work.cell[1])] = true
    for unit in state.get("units", []):
        if int(unit.count) > 0 and unit.key != state.get("active", ""): taken[Vector2i(unit.cell[0], unit.cell[1])] = true
    return taken

func _neighbours(cell: Vector2i) -> Array:
    var out := []
    for d in [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]:
        var n: Vector2i = cell + d
        var col := n.x
        var row := n.y + (col - (col & 1)) / 2
        if col >= 0 and col < int(state.get("width", 11)) and row >= 0 and row < int(state.get("height", 5)): out.append(n)
    return out

## Shortest free path from `from` to `to` (cells after `from`), avoiding
## stacks and the hexes in `used`; [] when there is none.
func _segment(from: Vector2i, to: Vector2i, used: Dictionary) -> Array:
    if from == to: return []
    var blocked := _occupied()
    var previous := {from: from}
    var queue: Array[Vector2i] = [from]
    while not queue.is_empty():
        var current: Vector2i = queue.pop_front()
        if current == to: break
        for next in _neighbours(current):
            if previous.has(next) or blocked.has(next) or used.has(next): continue
            previous[next] = current
            queue.append(next)
    if not previous.has(to): return []
    var path := []
    var cell := to
    while cell != from:
        path.push_front([cell.x, cell.y])
        cell = previous[cell]
    return path

## The route through the waypoints to `dest` (cells after the active hex),
## or [] if it cannot be walked; its length may exceed the move range.
func _route_to(dest: Array) -> Array:
    var active: Dictionary = units.get(state.get("active", ""), {})
    if active.is_empty(): return []
    var at := Vector2i(active.cell[0], active.cell[1])
    var used := {at: true}
    var route := []
    for stop in waypoints + [dest]:
        var target := Vector2i(stop[0], stop[1])
        if target == at: continue
        var leg := _segment(at, target, used)
        if leg.is_empty(): return []
        for cell in leg: used[Vector2i(cell[0], cell[1])] = true
        route.append_array(leg)
        at = target
    return route

func _move_range() -> int:
    return int(units.get(state.get("active", ""), {}).get("move", 0))

## Hexes still reachable after walking through the waypoints.
func _route_reach() -> Array:
    if waypoints.is_empty(): return []
    var so_far := _route_to(waypoints[-1])
    var left := _move_range() - so_far.size()
    var used := {}
    var active: Dictionary = units.get(state.get("active", ""), {})
    used[Vector2i(active.cell[0], active.cell[1])] = true
    for cell in so_far: used[Vector2i(cell[0], cell[1])] = true
    var blocked := _occupied()
    var out := []
    var frontier: Array = [Vector2i(waypoints[-1][0], waypoints[-1][1])]
    for step in left:
        var next_frontier := []
        for cell in frontier:
            for n in _neighbours(cell):
                if used.has(n) or blocked.has(n): continue
                used[n] = true
                out.append([n.x, n.y])
                next_frontier.append(n)
        frontier = next_frontier
    return out

func _clear_route() -> void:
    waypoints.clear()
    board.waypoints = waypoints
    board.route_reach = []

## Ctrl/Shift+click: add a waypoint (or drop it and those after it if clicked again).
func _toggle_waypoint(cell: Array) -> void:
    var index := waypoints.find(cell)
    if index >= 0:
        waypoints = waypoints.slice(0, index)
    else:
        if not _unit_at(cell).is_empty(): return
        var route := _route_to(cell)
        if route.is_empty() or route.size() > _move_range():
            _log("Så langt kan gruppen ikke gå.", FOE)
            return
        waypoints.append(cell)
    board.waypoints = waypoints
    board.route_reach = _route_reach()
    _stand = _pick_stand()
    _update_status()

## Options (standing hexes) for attacking the hovered enemy; empty if none.
## With waypoints, only standing hexes the route can reach, carrying that route.
func _hover_options() -> Array:
    var unit := _unit_at(_hover_cell)
    if unit.is_empty():
        # An obstacle: each option carries the preview's "ranged" (a shot from where it stands).
        var preview := _obstacle_preview(_hover_cell)
        var out := []
        for option in preview.get("options", []):
            var copy: Dictionary = option.duplicate()
            copy["ranged"] = preview.ranged
            if not waypoints.is_empty():
                if preview.ranged: continue
                var route := _route_to(option.from)
                if route.is_empty() or route.size() > _move_range(): continue
                copy.path = route
            out.append(copy)
        return out
    for preview in state.get("previews", []):
        if preview.key != unit.key: continue
        if waypoints.is_empty(): return preview.get("options", [])
        var routed := []
        for option in preview.get("options", []):
            if option.get("ranged", false): continue
            var route := _route_to(option.from)
            if route.is_empty() or route.size() > _move_range(): continue
            var copy: Dictionary = option.duplicate()
            copy.path = route
            routed.append(copy)
        return routed
    return []

## HoMM3 sword cursor: the standing hex is the target's neighbour on the side
## the pointer sits on; if that side is not legal, the closest legal side.
func _pick_stand() -> Dictionary:
    var options := _hover_options()
    if options.is_empty(): return {}
    if options.size() == 1: return options[0]
    var centre := Board.cell_point(_hover_cell)
    var toward := _pointer - centre
    var best: Dictionary = options[0]
    var best_score := -INF
    for option in options:
        var side := Board.cell_point(option.from) - centre
        var score := toward.normalized().dot(side.normalized()) if toward.length() > 3.0 else -side.length()
        if score > best_score:
            best_score = score
            best = option
    if toward.length() <= 3.0:
        # Pointer dead centre: use the engine's own pick (pin first, then shortest walk).
        for preview in state.get("previews", []) + state.get("obstacle_previews", []):
            if preview.cell == _hover_cell:
                for option in options:
                    if option.from == preview.get("best", []): best = option
    return best

func _unit_at(cell: Array) -> Dictionary:
    if cell.is_empty(): return {}
    for unit in state.get("units", []):
        if unit.cell == cell and int(unit.count) > 0 and not unit.get("hidden", false): return unit
    return {}

func _range_text(low: int, high: int) -> String:
    return str(low) if low == high else "%d–%d" % [low, high]

func _update_status() -> void:
    var text := ""
    var brief := ""   # a shorter wording for the status line, when `text` is too long for it
    var kind := ""
    var label := ""
    var ongoing: bool = state.get("result", "") == "ongoing"
    var my_turn: bool = ongoing and not busy and not auto_battle and _human_turn() and not _deploying() and _opening() == 0 and not _reckless_turn()
    var deploy_ui: bool = ongoing and not busy and not auto_battle and _deploying()
    var unit := _unit_at(_hover_cell)
    var active: Dictionary = units.get(state.get("active", ""), {})
    if not ongoing:
        text = "Kampen er slut."
    elif _deploying():
        var deployed := _deploy_hover(unit)
        text = deployed[0]
        kind = deployed[1]
    elif _opening() > 0:
        var chosen: Array[String] = []
        for key in _orders: chosen.append(_unit_name(key))
        text = "[b]TACTICS[/b]: click up to %d stack%s to act first · %s · Enter" % [
            _opening(), "" if _opening() == 1 else "s", (" → ".join(chosen)) if not chosen.is_empty() else "none: usual order"]
    elif not my_turn:
        if state.get("mad_turn", false) and not busy: text = "[color=#%s]%s is mad (rabid bite): it attacks the nearest stack, friend or foe.[/color]" % [MAD.to_html(false), _unit_label(state.get("active", ""))]
        elif _reckless_turn() and not busy: text = "[color=#%s]%s charges on his own: he picks his own fight and takes no orders.[/color]" % [CHARGE.to_html(false), _unit_name(state.get("active", ""))]
        elif auto_battle: text = "Spillet kæmper for dig. Slå \"Lad spillet kæmpe\" fra for at styre selv igen."
        elif busy: text = "Vent lidt…"
        else: text = "Fjendens tur — %s tænker sig om." % _unit_label(state.get("active", ""))
        if not unit.is_empty(): text = "%s (%s) — højreklik for at beholde oplysningerne på skærmen." % [_unit_label(unit.key), "din" if _mine(unit) else "fjende"]
    elif not _ability_id.is_empty():
        var aimed := _active_ability(_ability_id)
        kind = "attack" if _hover_cell in aimed.get("targets", []) else "blocked"
        label = str(aimed.get("name", "")) if kind == "attack" else ""
        var aim := "[b]%s[/b] · click a lit hex to use it · Esc cancels" % str(aimed.get("name", "")).to_upper()
        text = "%s · %s" % [aim, str(aimed.get("description", ""))]
        # A long description stays whole in the button's tooltip and in the acting stack's panel.
        brief = "%s · %s · what it does: point at its button" % [aim, _ability_facts(aimed)]
    elif _hover_cell.is_empty():
        var how := "skyd" if active.get("ranged", false) and int(active.get("shots", 0)) > 0 and not active.get("engaged", false) else "slå"
        text = "%s: klik på fjende = %s · grønt felt = gå · [b]Ctrl+klik på grønt = gå via[/b] · D = forsvar" % [_unit_name(state.active), how]
        if _hotseat(): text = "%s · %s: enemy = %s · green hex = move · [b]Ctrl+click = waypoint[/b] · D = defend" % [_side_name(_side()).to_upper(), _unit_name(state.active), how]
        if not waypoints.is_empty():
            text = "Rute: %d punkt%s · klik på et grønt felt eller en fjende for at gå · Esc sletter" % [waypoints.size(), "" if waypoints.size() == 1 else "er"]

    elif not unit.is_empty() and not _mine(unit):
        var preview := {}
        for candidate in state.get("previews", []):
            if candidate.key == unit.key: preview = candidate
        if not _stand.is_empty() and _stand_matches(preview): preview = _stand
        if not waypoints.is_empty() and not preview.is_empty() and _hover_options().is_empty() and not preview.ranged:
            kind = "blocked"
            text = "[color=#%s]Din rute kan ikke nå hen til %s i denne tur[/color] — flyt et punkt, eller slet ruten (Esc)." % [FOE.to_html(false), _unit_label(unit.key)]
        elif preview.is_empty():
            kind = "blocked"
            text = "[color=#%s]%s er for langt væk i denne tur[/color] — %s kan gå %d felter og så slå en fjende lige ved siden af." % [FOE.to_html(false), _unit_label(unit.key), _unit_name(state.active), active.get("move", 0)]
        else:
            kind = "attack"
            var damage := _range_text(int(preview.damage_min), int(preview.damage_max))
            var kills := _range_text(int(preview.kills_min), int(preview.kills_max))
            var verb := "Skyd på" if preview.ranged else ("Gå hen og angrib" if not preview.get("path", []).is_empty() else "Angrib")
            text = "[b]%s %s[/b]: %s skade, slår %s af %d ud" % [verb, _unit_label(unit.key), damage, kills, unit.count]
            label = "%s skade · %s ud" % [damage, kills]
            if unit.get("companion", false):
                # One figure: the blow against its health, and whether it can fall to it.
                var fate := "it falls" if int(preview.kills_min) >= 1 else ("it may fall" if int(preview.kills_max) >= 1 else "")
                text = "[b]%s %s[/b]: %s damage of its %d health%s" % [verb, _unit_label(unit.key), damage, int(unit.hp), (" — " + fate) if not fate.is_empty() else ""]
                label = "%s dmg · %s" % [damage, fate if not fate.is_empty() else "of %d health" % int(unit.hp)]
            var incoming: Array = preview.get("reactions", [])
            if not incoming.is_empty():
                text = _reaction_text(incoming).trim_prefix(" · ") + " · " + text
                label = "⚠ volley first · " + label
            if unit.get("defending", false):
                text += " · [color=#%s]den forsvarer sig (+25%% forsvar)[/color]" % FRIEND.to_html(false)
                label += " · defending"
            if preview.pinned:
                text += " · [color=#%s]KLEMT: +50%%, slår ikke igen[/color]" % GOLD.to_html(false)
                label = "KLEMT +50%  ·  " + label
            elif not preview.ranged and _pin_spots().size() > 0:
                text += " · [color=#%s]fra de orange sider bliver den KLEMT (+50%%)[/color]" % GOLD.to_html(false)
            if preview.get("guarded", false):
                text += " · [color=#%s]a bodyguard takes %s of the blow[/color]" % [GOLD.to_html(false), _range_text(int(preview.guard_min), int(preview.guard_max))]
                label += " · shielded"
            if preview.ranged and preview.get("blocked", false):
                text += " · [color=#%s]SPÆRRET SKUD: halv skade[/color] (der står nogen i vejen)" % FOE.to_html(false)
                label += " · spærret ½"
            elif preview.ranged: text += " · frit skud: fuld skade, og den slår ikke igen"
            elif preview.retaliation:
                var toll := "slår %s ud" % _range_text(int(preview.retaliation_kills_min), int(preview.retaliation_kills_max))
                if active.get("companion", false): toll = "of %s's %d health" % [active.name, int(active.hp)]
                text += " · [color=#%s]de slår igen for %s (%s)[/color]" % [FOE.to_html(false), _range_text(int(preview.retaliation_min), int(preview.retaliation_max)), toll]
            elif int(preview.kills_min) >= int(unit.count): text += "" if unit.get("companion", false) else " · slår hele gruppen ud"
            elif unit.get("retaliated", false): text += " · slår ikke igen: det har den gjort i denne runde"
            else: text += " · no retaliation"
    elif not _obstacle_at(_hover_cell).is_empty():
        var piece := _obstacle_at(_hover_cell)
        var piece_name := str(piece.kind).replace("_", " ")
        var health := "%d / %d liv" % [int(piece.hp), int(piece.max_hp)] if int(piece.get("max_hp", 0)) > 0 else "kan ikke ødelægges"
        var sight := "spærrer for at gå og skyde" if piece.get("opaque", true) else "spærrer for at gå; man kan skyde hen over"
        var preview := _obstacle_preview(_hover_cell)
        if not _stand.is_empty() and _stand_matches(preview): preview = _merge_stand(preview)
        if preview.is_empty():
            kind = "blocked"
            text = "%s (%s): %s · for langt væk — stil dig ved siden af, eller skyd på det" % [_piece_name(piece_name).capitalize(), health, sight]
        else:
            kind = "attack"
            var damage := _range_text(int(preview.damage_min), int(preview.damage_max))
            var verb := "Skyd på" if preview.ranged else ("Gå hen og hug løs på" if not preview.get("path", []).is_empty() else "Hug løs på")
            var fells: bool = int(preview.damage_min) >= int(piece.hp)
            text = "[b]%s %s[/b] (%s): %s skade%s · slår ikke igen%s" % [verb, _piece_name(piece_name), health, damage, " — så er det væk, og feltet er frit" if fells else "", " · bruger et skud" if preview.ranged else ""]
            label = "%s skade · %s" % [damage, "væk" if fells else "%d liv" % int(piece.hp)]
            var incoming: Array = preview.get("reactions", [])
            if not incoming.is_empty():
                text = _reaction_text(incoming).trim_prefix(" · ") + " · " + text
                label = "⚠ volley first · " + label
    elif not unit.is_empty():
        text = "%s — %s." % [_unit_label(unit.key), "har tur nu" if unit.key == state.active else "din gruppe; højreklik for at se mere"]
    elif (_hover_cell in state.get("reachable", [])) if waypoints.is_empty() else (_hover_cell in board.route_reach or _hover_cell == waypoints[-1]):
        kind = "move"
        text = "Gå herhen uden at angribe. Så er turen slut for %s." % _unit_name(state.active)
        if not waypoints.is_empty():
            text = "Gå ad din rute (%d af %d felter, %d punkt%s). Så er turen slut for %s." % [_route_to(_hover_cell).size(), _move_range(), waypoints.size(), "" if waypoints.size() == 1 else "er", _unit_name(state.active)]
        var volley := _reactions_at(_hover_cell)
        if not volley.is_empty(): text = _reaction_text(volley).trim_prefix(" · ") + " · " + text
        var near: Array[String] = []
        for other in state.get("units", []):
            if not _mine(other) and int(other.count) > 0 and not (other.ranged and int(other.shots) > 0) \
                    and _hex_distance(other.cell, _hover_cell) - 1 <= int(other.move):
                near.append(_unit_label(other.key))
        if not near.is_empty():
            text += " [color=#%s]Pas på: %s kan nå herhen og slå først.[/color]" % [FOE.to_html(false), ", ".join(near)]
        text += _auras_at(_hover_cell)
    else:
        kind = "blocked"
        text = "For langt væk — %s kan gå op til %d felter og kan ikke gå gennem andre.%s" % [_unit_name(state.active), active.get("move", 0), _auras_at(_hover_cell)]
    if _defend_hover and my_turn: text = _defend_explanation(active)
    if not _ability_hover.is_empty() and ongoing and not _active_ability(_ability_hover).is_empty():
        var pointed := _active_ability(_ability_hover)
        text = "[b]%s[/b]: %s" % [str(pointed.get("name", "")), _ability_help(pointed)]
        brief = "[b]%s[/b] · %s · what it does: this button's tooltip" % [str(pointed.get("name", "")), _ability_facts(pointed)]
        if not pointed.get("usable", false):
            # A shut button: why comes first; the description follows only if there is room for all of it.
            var reason := str(pointed.get("reason", ""))
            brief = "[b]%s[/b] [color=#%s]cannot be used now: %s[/color]" % [str(pointed.get("name", "")), FOE.to_html(false),
                reason if not reason.is_empty() else "it is not this stack's turn."]
            text = "%s · %s" % [brief, str(pointed.get("description", ""))]
    _show_status(text, brief)
    _show_warning(_companion_warnings() if ongoing else [])
    var walking: bool = my_turn and kind == "attack" and not _stand.is_empty() and _stand_matches_cell()
    board.stand_cell = _stand.from if walking and not _stand.path.is_empty() else []
    board.walk_path = _stand.path if walking else []
    board.move_path = _route_to(_hover_cell) if my_turn and kind == "move" else []
    board.pin_spots = _pin_spots() if my_turn and kind == "attack" else []
    board.reaction_lines = []
    if my_turn and kind in ["move", "attack"]:
        var dest: Array = _hover_cell if kind == "move" else (_stand.get("from", []) as Array)
        var shots: Array = _reactions_at(dest) if kind == "move" else _stand.get("reactions", [])
        for shot in shots:
            if units.has(shot.key): board.reaction_lines.append([units[shot.key].cell, dest, shot.blocked])
    board.pin_stand = []
    board.pin_ally = []
    if my_turn and kind == "attack" and not _stand.is_empty() and _stand.get("pinned", false):
        # The ally on the far side: the hex mirrored through the target.
        var mirror := [2 * int(_hover_cell[0]) - int(_stand.from[0]), 2 * int(_hover_cell[1]) - int(_stand.from[1])]
        var ally := _unit_at(mirror)
        if not ally.is_empty() and _mine(ally):
            board.pin_stand = _stand.from
            board.pin_ally = mirror
    board.shot_line = []
    if my_turn and kind == "attack" and not _stand.is_empty() and _stand.get("ranged", false):
        board.shot_line = [active.cell, _hover_cell]
        board.shot_blocked = _stand.get("blocked", false)
    if not _ability_id.is_empty():
        board.pin_spots = []
        board.pin_stand = []
        board.pin_ally = []
        board.reaction_lines = []
        board.shot_line = []
        board.walk_path = []
        board.stand_cell = []
    if deploy_ui: board.shot_line = []
    board.set_hover(kind if my_turn or deploy_ui else "", label if my_turn else "")

## Standing hexes (of those legal for this hover) that would pin the target.
func _pin_spots() -> Array:
    var out := []
    for option in _hover_options():
        if option.get("pinned", false): out.append(option.from)
    return out

func _stand_matches(preview: Dictionary) -> bool:
    for option in preview.get("options", []):
        if option.from == _stand.get("from", []): return true
    return false

## The engine's forecast for breaking the obstacle on `cell` this turn, or {}.
func _obstacle_preview(cell: Array) -> Dictionary:
    if cell.is_empty(): return {}
    for preview in state.get("obstacle_previews", []):
        if preview.cell == cell: return preview
    return {}

## An obstacle preview with the chosen standing hex's walk and reactions.
func _merge_stand(preview: Dictionary) -> Dictionary:
    var merged := preview.duplicate()
    merged.path = _stand.get("path", [])
    merged.reactions = _stand.get("reactions", [])
    return merged

func _stand_matches_cell() -> bool:
    for preview in state.get("previews", []) + state.get("obstacle_previews", []):
        if preview.cell == _hover_cell: return _stand_matches(preview)
    return false

## Mirrors CombatEngine::damageMultiplier (without armour bypass).
static func _damage_multiplier(attack: int, defence: int) -> float:
    var diff := attack - defence
    if diff >= 0: return 1.0 + 0.05 * mini(diff, 20)
    return maxf(0.3, 1.0 + 0.025 * diff)

## What Defend would do for `unit`, in numbers, against the hardest-hitting enemy.
## Enemy shooters that would fire as the active stack walks to `cell`.
func _reactions_at(cell: Array) -> Array:
    for entry in state.get("reaction_fire", []):
        if entry.cell[0] == cell[0] and entry.cell[1] == cell[1]: return entry.shots
    return []

## " · ⚠ Brigand ×8 fires as you close in: 12–20" for a list of reaction shots.
func _reaction_text(shots: Array) -> String:
    if shots.is_empty(): return ""
    var parts: Array[String] = []
    var low := 0
    var high := 0
    var blows: Array[String] = []   # guardians striking a stack that steps out of reach
    for shot in shots:
        if shot.get("opportunity", false):
            blows.append("%s slår, når du går væk: %s" % [_unit_label(shot.key), _range_text(int(shot.damage_min), int(shot.damage_max))])
            continue
        parts.append(_unit_label(shot.key) + (" (spærret ½)" if shot.blocked else ""))
        low += int(shot.damage_min)
        high += int(shot.damage_max)
    var text := ""
    if not blows.is_empty(): text += " · [color=#%s]⚠ %s[/color]" % [FOE.to_html(false), " · ".join(blows)]
    if not parts.is_empty():
        text += " · [color=#%s]⚠ %s skyder, når du kommer nærmere: %s skade først[/color]" % [FOE.to_html(false), ", ".join(parts), _range_text(low, high)]
    return text

func _defend_explanation(unit: Dictionary) -> String:
    var defence := int(unit.get("defense", 0))
    var braced := defence + defence / 4
    var worst := {}
    for other in state.get("units", []):
        if not _mine(other) and int(other.count) > 0 and (worst.is_empty() or int(other.attack) > int(worst.attack)): worst = other
    var less := ""
    if not worst.is_empty():
        var before := _damage_multiplier(int(worst.attack), defence)
        var after := _damage_multiplier(int(worst.attack), braced)
        less = " · ca. %d%% mindre skade fra %s" % [roundi(100.0 * (1.0 - after / before)), _unit_name(worst.key)]
    return "[b]Forsvar[/b]: forsvar %d → %d%s · varer til næste tur · kan stadig slå igen" % [defence, braced, less]

static func _hex_distance(a: Array, b: Array) -> int:
    var dq: int = int(a[0]) - int(b[0])
    var dr: int = int(a[1]) - int(b[1])
    return (absi(dq) + absi(dr) + absi(dq + dr)) / 2

# ── Input ─────────────────────────────────────────────────────────────────────

## Tactics rank still to use: how many of your stacks you may order to act first.
func _deploying() -> bool:
    return bool(state.get("deploying", false))

func _opening() -> int:
    return int(state.get("opening", 0))

func _refresh_order_choices() -> void:
    for child in _orders_list.get_children():
        _orders_list.remove_child(child)
        child.queue_free()
    if not _orders_scroll.visible: return
    for unit in state.get("units", []):
        if not unit.player or int(unit.count) <= 0: continue
        var button := Button.new()
        button.name = unit.key
        var selected := _orders.find(unit.key)
        button.text = ("%d. SELECTED · " % (selected + 1) if selected >= 0 else "Choose starter · ") + "%s ×%d    |    Speed %d + roll %d = %d" % [unit.name, int(unit.count), int(unit.speed), int(unit.get("initiative_roll", 0)), int(unit.get("initiative_score", unit.speed))]
        button.icon = Board.unit_texture(unit.id)
        button.expand_icon = true
        button.add_theme_constant_override("icon_max_width", 42)
        button.add_theme_font_size_override("font_size", 18)
        button.tooltip_text = "Click again to remove this order." if selected >= 0 else "Choose this stack to act before the enemy in round one."
        button.toggle_mode = true
        button.button_pressed = selected >= 0
        button.disabled = busy or (selected < 0 and _orders.size() >= _opening())
        button.custom_minimum_size.y = 48
        button.pressed.connect(_toggle_order.bind(unit.cell))
        _orders_list.add_child(button)

func _skip_orders() -> bool:
    if busy or _opening() == 0 or _deploying(): return false
    if not issue_route("opening", []): return false
    _orders.clear()
    board.order_marks = {}
    _log("Marshal orders skipped. Highest speed + d6 total acts first.", DIM)
    return true

## Click your own stacks to put them in (or take them out of) the opening orders.
func _toggle_order(coordinates: Array) -> void:
    if busy or _opening() == 0 or _deploying(): return
    var unit := _unit_at(coordinates)
    if unit.is_empty() or not unit.player: return
    if unit.key in _orders: _orders.erase(unit.key)
    elif _orders.size() < _opening(): _orders.append(unit.key)
    else:
        _log("Your Tactics allow %d opening order%s. Click a numbered stack to take it back." % [_opening(), "" if _opening() == 1 else "s"], FOE)
        return
    board.order_marks = {}
    for i in _orders.size(): board.order_marks[_orders[i]] = i + 1
    board.queue_redraw()
    _refresh()

## Commits the selected opening orders and starts round 1. Skipping is a separate action.
func give_orders() -> bool:
    if _deploying(): return issue("deploy_done")
    if _opening() == 0 or _orders.is_empty(): return false
    var route: Array = []
    for key in _orders: route.append(units[key].cell)
    var names: Array[String] = []
    for key in _orders: names.append(_unit_label(key))
    if issue_route("opening", route):
        if not names.is_empty(): _log("Opening orders: %s act%s first." % [", then ".join(names), "s" if names.size() == 1 else ""], GOLD)
        _orders.clear()
        board.order_marks = {}
        return true
    return false

func _cell_clicked(cell: Vector2i) -> void:
    var coordinates := [cell.x, cell.y]
    if _deploying():
        if not busy and not auto_battle: _deploy_click(coordinates)
        return
    if _opening() > 0:
        if not busy: _toggle_order(coordinates)
        return
    if not busy and not auto_battle and _reckless_turn():
        _refuse_reckless()
        return
    if busy or auto_battle or not _human_turn(): return
    if not _ability_id.is_empty():
        var aimed := _active_ability(_ability_id)
        if coordinates in aimed.get("targets", []): use_ability(_ability_id, cell)
        else: _log("%s cannot be used there: click one of the lit hexes, or press Esc to cancel." % str(aimed.get("name", "That ability")), DIM)
        return
    if board.modified_click or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL):
        _toggle_waypoint(coordinates)
        return
    if not waypoints.is_empty():
        if coordinates in state.attackable and not _stand.is_empty() and coordinates == _hover_cell and _stand_matches_cell():
            issue_route("strike", _stand.path, cell)
        elif _unit_at(coordinates).is_empty():
            var route := _route_to(coordinates)
            if not route.is_empty() and route.size() <= _move_range(): issue_route("move", route)
            else: _log("Din rute kan ikke nå det felt i denne tur.", FOE)
        return
    if coordinates in state.attackable:
        if coordinates == _hover_cell and not _stand.is_empty() and _stand_matches_cell():
            issue("strike", cell, Vector2i(_stand.from[0], _stand.from[1]))
        else:
            issue("attack", cell)   # engine picks: pin first, then the shortest walk
    elif coordinates in state.reachable: issue("move", cell)

func _cell_right_clicked(cell: Vector2i) -> void:
    if _deploying():
        if busy or auto_battle: return
        var piece := _obstacle_at([cell.x, cell.y])
        if not piece.is_empty() and piece.get("fieldwork", true): issue("remove_fieldwork", cell)
        else: _set_place_key("")
        return
    var unit := _unit_at([cell.x, cell.y])
    _pinned_key = unit.key if not unit.is_empty() else ""
    if unit.is_empty() and not waypoints.is_empty():
        _clear_route()
        _stand = _pick_stand()
        _update_status()
    _update_inspection()

# ── Deployment ────────────────────────────────────────────────────────────────

func _set_place_key(key: String) -> void:
    _place_key = key
    board.place_key = key
    board.queue_redraw()
    _update_inspection()
    _update_status()

## A click before the battle: pick up one of your stacks, put it on a hex of your zone
## (or swap it with another of yours), or build a fieldwork.
func _deploy_click(cell: Array) -> void:
    var unit := _unit_at(cell)
    var placing: bool = state.get("unit_placement", true)
    if placing and not unit.is_empty() and _mine(unit):
        if _place_key.is_empty(): _set_place_key(unit.key)
        elif _place_key == unit.key: _set_place_key("")
        else: place_unit(_place_key, cell)
        return
    if placing and not _place_key.is_empty():
        if cell in state.get("deploy_zone", []) and unit.is_empty() and _obstacle_at(cell).is_empty(): place_unit(_place_key, cell)
        else: _log("%s kan kun stå på et frit felt inden for guldkanten." % _unit_label(_place_key), FOE)
        return
    if _fieldwork_total() > 0 and unit.is_empty():
        issue("place_" + _fieldwork_kind, Vector2i(cell[0], cell[1]))
        return
    if not unit.is_empty(): _log("Fjenden stiller sig selv op. Klik på en af dine egne grupper for at flytte den.", DIM)
    else: _log("Klik først på en af dine grupper og så på et felt inden for guldkanten.", DIM)

## Moves your stack `key` to `cell` in the deployment zone (onto another of yours: they swap).
func place_unit(key: String, cell: Array) -> bool:
    if busy or not _deploying() or not units.has(key): return false
    if not bridge.has_method("place_unit"):
        _log("This build cannot place stacks yet (UmmCombat.place_unit is missing). Finish placement to fight from the starting line.", FOE)
        return false
    var from: Array = units[key].cell
    var reply := _decode_reply(bridge.place_unit(int(cell[0]), int(cell[1]), int(from[0]), int(from[1]), _order_side()))
    if not reply.get("ok", false):
        _log(str(reply.get("error", "Der kan gruppen ikke stå.")), FOE)
        return false
    _place_key = ""
    board.place_key = ""
    _consume(reply)
    return true

func _deploy_hover(unit: Dictionary) -> Array:
    var placing: bool = state.get("unit_placement", true)
    var picked := _unit_label(_place_key) if not _place_key.is_empty() else ""
    if _hover_cell.is_empty():
        if not picked.is_empty(): return ["[b]STIL DIG OP[/b]: klik på et felt inden for guldkanten til %s · Esc sætter den ned" % picked, ""]
        var tail := " (fieldworks: ochre hexes)" if _fieldwork_total() > 0 else ""
        var after := "hands over to %s" % _side_name("enemy") if _hotseat() and _side() == "player" else "starter kampen"
        return ["[b]STIL DIG OP[/b]: klik på din gruppe og så på et felt inden for guldkanten%s · Enter %s" % [tail, after], ""]
    if placing and not unit.is_empty() and _mine(unit):
        if picked.is_empty(): return ["Tag fat i %s, og klik så på et felt inden for guldkanten." % _unit_label(unit.key), "move"]
        if unit.key == _place_key: return ["Sæt %s ned, hvor den står." % picked, "move"]
        return ["Byt plads mellem %s og %s." % [picked, _unit_label(unit.key)], "move"]
    if not unit.is_empty(): return ["%s (fjende) — den stiller sig selv op." % _unit_label(unit.key), "blocked"]
    var free: bool = _obstacle_at(_hover_cell).is_empty()
    if placing and not picked.is_empty():
        if free and _hover_cell in state.get("deploy_zone", []): return ["Stil %s her." % picked, "move"]
        return ["Uden for guldkanten: %s kan kun stå på et frit felt inden for den." % picked, "blocked"]
    if _fieldwork_total() > 0 and free and _hover_cell in state.get("fieldwork_zone", []):
        return ["Build a %s here · right-click a piece to recover it." % _fieldwork_kind, "move"]
    return ["Klik først på en af dine grupper og så på et felt inden for guldkanten.", "blocked"]

## Number key `index` (0 = key 1) presses that ability button, if it is there and enabled.
func _ability_key(index: int) -> void:
    var buttons := ability_buttons()
    if index < buttons.size() and not buttons[index].disabled: press_ability(str(buttons[index].get_meta("ability")))

func _defend() -> void:
    if not defend.disabled: issue("defend")

func _unhandled_key_input(event: InputEvent) -> void:
    if handover.visible:
        if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
            close_handover()
            get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and not event.echo and (_opening() > 0 or _deploying()) \
            and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
        give_orders()
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_C or (event.keycode >= KEY_1 and event.keycode <= KEY_9)):
        _ability_key(0 if event.keycode == KEY_C else event.keycode - KEY_1)   # C: the first ability, as Binding Thread always was
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _deploying() and not _place_key.is_empty():
        _set_place_key("")
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and not _ability_id.is_empty():
        _ability_id = ""
        _refresh()
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_D:
        _defend()
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_S and not spell_buttons().is_empty():
        var first: Button = spell_buttons()[0]
        if first.disabled:
            var spell := _spell(str(first.get_meta("spell")))
            if not busy and not str(spell.get("reason", "")).is_empty(): _log("%s kan ikke kastes nu: %s" % [str(spell.get("name", "")), str(spell.reason)], FOE)
        else: cast_spell(str(first.get_meta("spell")))
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and not waypoints.is_empty():
        _clear_route()
        _stand = _pick_stand()
        _update_status()
        get_viewport().set_input_as_handled()

func _schedule_ai() -> void:
    if _ai_scheduled or busy or state.is_empty() or state.result != "ongoing": return
    if _hotseat() and _auto_wish >= 0:
        _apply_auto()   # a tick made mid-animation
        return
    if _deploying():
        if auto_battle and not _hotseat(): issue("deploy_done")
        return
    if _opening() > 0: return      # only an explicit use/skip decision starts the battle
    if not _ai_plays(): return
    _ai_scheduled = true
    await get_tree().create_timer(0.35 * animation_speed).timeout
    _ai_scheduled = false
    if confirm_retreat.visible: return
    if not busy and state.result == "ongoing" and not _deploying() and _ai_plays(): issue("ai")

## The engine's AI plays the active stack: the enemy's (or a mad stack's) against
## the AI, or the player's own on auto-battle; with two humans, what the engine
## says (a side on auto-battle, a mad stack).
func _ai_plays() -> bool:
    if _hotseat(): return bool(state.get("ai_turn", false))
    return auto_battle or not state.player_turn

func _show_result() -> void:
    turn_label.text = {"victory": "SEJR — I vandt kampen", "defeat": "NEDERLAG — din flok er slået", "retreat": "TILBAGETOG — I slap væk"}.get(state.result, state.result)
    turn_label.add_theme_color_override("font_color", GOLD)
    handover.hide()
    if state.get("skirmish") != null:
        _show_skirmish_result()
        return
    _log(turn_label.text, GOLD)
    var survivors: Array[String] = []
    var bitten := false
    for unit in state.survivors:
        survivors.append("%d %s%s" % [unit.count, str(unit.get("name", str(unit.id).replace("_", " "))), " (bitten)" if unit.get("bitten", false) else ""])
        bitten = bitten or unit.get("bitten", false)
    var text := "[b]DE STÅR STADIG[/b]\n" + (", ".join(survivors) if not survivors.is_empty() else "Ingen") + "\n\n"
    if bitten:
        text += "[color=#%s][b]BITTEN[/b]: bitten stacks may go mad in the next battle. End the day in a town you hold to cure them.[/color]\n\n" % MAD.to_html(false)
    var fallen: Array = state.get("fallen", [])
    if not fallen.is_empty():
        var names: Array[String] = []
        for id in fallen: names.append(str(id).capitalize())
        var fate := "lost with the battle" if state.result == "defeat" else "carried from the field, wounded (they sit out battles until healed)"
        text += "[b][color=#%s]FALLEN[/color][/b]\n%s — %s\n\n" % [FOE.to_html(false), ", ".join(names), fate]
    text += "[b]LOOT[/b]\n"
    if state.rewards.is_empty(): text += "None"
    for item in state.rewards: text += item.name + "\n"
    inspection.size.y = 284
    _show_inspection(text)
    _show_status("Kampen er slut.")
    board.set_hover("", "")
    return_button.show()
    return_button.grab_focus()

## A skirmish has no survivors to carry home and no loot: say who holds the field
## and send the player on to the result screen (losses for both sides).
func _show_skirmish_result() -> void:
    var winner := str(state.get("battle", {}).get("winner", ""))
    var conceded := str(state.get("conceded", ""))
    turn_label.text = ("%s HOLDS THE FIELD" % _side_name(winner).to_upper()) if not winner.is_empty() else "THE BATTLE IS OVER"
    if not conceded.is_empty(): turn_label.text += " — %s CONCEDED" % _side_name(conceded).to_upper()
    _log(turn_label.text, GOLD)
    # The verdict is in the turn line and what it cost is in the band above: here, only what comes next.
    inspection.size.y = 284
    _show_inspection("[color=#%s][b]WHAT NOW[/b][/color]\nThe button below lists what every stack lost on both sides, and offers a rematch, a swap or a new setup." % GOLD.to_html(false))
    _show_status("Kampen er slut.")
    board.set_hover("", "")
    return_button.text = return_text
    return_button.show()
    return_button.grab_focus()

func _return() -> void:
    if busy or _returned or state.get("result", "ongoing") == "ongoing": return
    _returned = true
    finished.emit(state.duplicate(true))

func _log(message: String, colour := TEXT, actor := "") -> void:
    history.append(message)
    if history.size() > 200: history.pop_front()
    if not actor.is_empty() and units.has(actor):
        colour = FRIEND if units[actor].player else FOE
    log_view.append_text("[color=#%s]%s[/color]\n" % [colour.to_html(false), message.replace("[", "[lb]")])

# ── Companion tips ────────────────────────────────────────────────────────────

func _build_tip_panel() -> void:
    # Over the log strip, never over the board: the stack acting stays in view.
    tip_panel = Panel.new()
    tip_panel.name = "CompanionTip"
    tip_panel.position = Vector2(24, 670)
    tip_panel.size = Vector2(1232, 120)
    tip_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    tip_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    var style := StyleBoxFlat.new()
    style.bg_color = Color("2a2218")
    style.border_color = GOLD.darkened(0.25)
    style.set_border_width_all(2)
    tip_panel.add_theme_stylebox_override("panel", style)
    tip_panel.gui_input.connect(func(event: InputEvent):
        if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            dismiss_tip()
            tip_panel.accept_event())
    add_child(tip_panel)
    var frame := Panel.new()
    frame.position = Vector2(10, 8)
    frame.size = Vector2(104, 104)
    frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var frame_style := StyleBoxFlat.new()
    frame_style.bg_color = Color("191610")
    frame_style.border_color = Color("806037")
    frame_style.set_border_width_all(1)
    frame.add_theme_stylebox_override("panel", frame_style)
    tip_panel.add_child(frame)
    tip_portrait = TextureRect.new()
    tip_portrait.position = Vector2(2, 2)
    tip_portrait.size = Vector2(100, 100)
    tip_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    tip_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    tip_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    tip_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(tip_portrait)
    tip_speaker = _label(Vector2(130, 10), Vector2(900, 26), 18)
    tip_speaker.add_theme_color_override("font_color", GOLD)
    tip_speaker.reparent(tip_panel, false)
    var hint := _label(Vector2(930, 12), Vector2(290, 20), 12)
    hint.text = "klik for at lukke · kampen fortsætter"
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    hint.add_theme_color_override("font_color", DIM)
    hint.reparent(tip_panel, false)
    tip_text = _label(Vector2(130, 38), Vector2(1086, 76), 19)
    tip_text.reparent(tip_panel, false)
    tip_panel.hide()

## The exchanges due in this reply, in order: state.exchanges, or (an older
## bridge) state.tip shown after the reply's last event.
func _due_exchanges(reply: Dictionary) -> Array:
    var next: Dictionary = reply.get("state", {})
    var out: Array = []
    if next.get("exchanges") is Array:
        for exchange in next.exchanges:
            if exchange is Dictionary and not exchange.is_empty(): out.append(exchange)
        return out
    if next.get("tip") is Dictionary and not next.tip.is_empty():
        var tip: Dictionary = next.tip.duplicate()
        tip["after_event"] = reply.get("events", []).size()
        out.append(tip)
    return out

## Shows one tip or exchange now (all its lines, in order).
func show_tip(tip: Dictionary) -> void:
    await _play_exchange(tip)

## Plays an exchange line by line: a speech bubble over the speaker's stack, the
## tip panel (portrait, name, line) and the log ("Drest: “…”"). Each line but the
## last holds the battle for a readable pause; the last stays up while it goes on.
## A click on the panel skips the rest (still logged).
func _play_exchange(exchange: Dictionary) -> void:
    var lines: Array = exchange.get("lines", [])
    if lines.is_empty():
        lines = [{"speaker": exchange.get("speaker", ""), "text": exchange.get("text", "")}]
        lines.append_array(exchange.get("reply", []))
    tip_shown = str(exchange.get("id", ""))
    _tip_serial += 1
    var serial := _tip_serial
    var words := 0
    for index in lines.size():
        var line: Dictionary = lines[index]
        var speaker := str(line.get("speaker", ""))
        var text := str(line.get("text", ""))
        words += text.split(" ", false).size()
        _log("%s: “%s”" % [speaker, text], GOLD)
        if serial != _tip_serial:   # dismissed: the rest goes to the log only
            spoken.append({"id": tip_shown, "speaker": speaker, "text": text, "on_board": false, "skipped": true})
            continue
        _show_line_in_panel(speaker, text)
        var bubble := _speech_bubble(speaker, text)
        spoken.append({"id": tip_shown, "speaker": speaker, "text": text, "on_board": bubble.get_parent() != self})
        var seconds := _line_seconds(text)
        if index < lines.size() - 1:
            await get_tree().create_timer(seconds).timeout
            if serial != _tip_serial and is_instance_valid(bubble): bubble.queue_free()
        else:
            _fade_bubble_later(bubble, seconds)
    if serial == _tip_serial: _hide_tip_later(serial, words)

## How long one line stays readable (scaled like the animations).
func _line_seconds(text: String) -> float:
    return clampf(1.2 + text.split(" ", false).size() * 0.3, 1.8, 4.5) * animation_speed

func _show_line_in_panel(speaker: String, text: String) -> void:
    var portrait := "portrait." + speaker.to_lower().replace(" ", "_")
    tip_portrait.texture = Art.texture(portrait if Art.has_art(portrait) else "portrait.default")
    tip_speaker.text = speaker.to_upper()
    tip_text.text = "“%s”" % text
    tip_panel.show()

func _hide_tip_later(serial: int, words: int) -> void:
    await get_tree().create_timer(clampf(4.0 + words * 0.35, 7.0, 14.0)).timeout
    if serial == _tip_serial: dismiss_tip()

func dismiss_tip() -> void:
    _tip_serial += 1
    tip_panel.hide()
    if is_instance_valid(speech_bubble): speech_bubble.queue_free()

## The standing stack a speaker ("Drest") is on the board, or "".
func _speaker_key(speaker: String) -> String:
    var found := ""
    for unit in state.get("units", []):
        if int(unit.count) <= 0: continue
        if str(unit.name) == speaker or str(unit.id) == speaker.to_lower():
            if unit.player: return unit.key
            if found.is_empty(): found = unit.key
    return found

## A speech bubble over the speaker's stack (it follows the stack as it moves);
## off the board (not fighting, or fallen) it sits at the top of the field.
func _speech_bubble(speaker: String, text: String) -> Control:
    if is_instance_valid(speech_bubble): speech_bubble.queue_free()
    var key := _speaker_key(speaker)
    var actor: Node2D = board.actors.get(key) if not key.is_empty() else null
    var on_board: bool = actor != null and actor.visible
    var bubble := Panel.new()
    bubble.name = "SpeechBubble"
    bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bubble.z_index = 40
    var style := StyleBoxFlat.new()
    style.bg_color = Color("1d1810", 0.95)
    style.border_color = GOLD if on_board and units.get(key, {}).get("player", true) else (DIM if not on_board else FOE)
    style.set_border_width_all(2)
    bubble.add_theme_stylebox_override("panel", style)
    if on_board: actor.add_child(bubble)
    else: add_child(bubble)
    var name_label := Label.new()
    name_label.name = "Speaker"
    name_label.text = speaker.to_upper()
    name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    name_label.add_theme_font_size_override("font_size", 12)
    name_label.add_theme_color_override("font_color", GOLD)
    bubble.add_child(name_label)
    var line := Label.new()
    line.name = "Line"
    line.text = text
    line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    line.add_theme_font_size_override("font_size", 15)
    line.add_theme_color_override("font_color", TEXT)
    bubble.add_child(line)
    var font: Font = line.get_theme_font("font")
    var width := clampf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 4.0, 60.0, 280.0)
    var rows := maxi(1, roundi(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width - 4.0, 15).y / font.get_height(15)))
    var height := rows * (font.get_height(15) + 1.0) + 4.0   # the label's own line height, plus room
    width = maxf(width, font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 4.0)
    name_label.position = Vector2(8, 4)
    name_label.size = Vector2(width, 16)
    line.position = Vector2(8, 20)
    line.size = Vector2(width, height)
    bubble.size = Vector2(width + 16, height + 26)
    if not on_board:
        bubble.position = Vector2(40, 196)
    else:
        # Above the head (below it on the top row), kept inside the field.
        var above := actor.position.y - 62.0 - bubble.size.y >= -8.0
        var x := clampf(-bubble.size.x / 2.0, 4.0 - actor.position.x, board.size.x - 4.0 - bubble.size.x - actor.position.x)
        bubble.position = Vector2(x, -62.0 - bubble.size.y if above else 50.0)
        var tail := Polygon2D.new()
        tail.name = "Tail"
        var tip := Vector2(0, -54) if above else Vector2(0, 40)
        var root_x := clampf(0.0, bubble.position.x + 12.0, bubble.position.x + bubble.size.x - 12.0)
        var edge := bubble.position.y + (bubble.size.y - 1.0 if above else 1.0)
        var origin := bubble.position   # actor-local points into the bubble's own space
        tail.polygon = PackedVector2Array([Vector2(root_x - 7, edge) - origin, Vector2(root_x + 7, edge) - origin, tip - origin])
        tail.color = style.border_color
        tail.z_index = -1
        bubble.add_child(tail)
    speech_bubble = bubble
    return bubble

func _fade_bubble_later(bubble: Control, seconds: float) -> void:
    await get_tree().create_timer(seconds).timeout
    if not is_instance_valid(bubble): return
    var fade := create_tween()
    fade.tween_property(bubble, "modulate:a", 0.0, 0.3 * animation_speed)
    await fade.finished
    if is_instance_valid(bubble): bubble.queue_free()

# ── Reckless stacks ───────────────────────────────────────────────────────────

## The active stack is the player's and reckless (Aldren): he takes no orders.
func _reckless_turn() -> bool:
    if state.get("result", "") != "ongoing" or _deploying() or _opening() > 0: return false
    if state.get("auto_turn", false): return true
    var unit: Dictionary = units.get(state.get("active", ""), {})
    return unit.get("player", false) and unit.get("reckless", false)

func _refuse_reckless() -> bool:
    _log("%s charges on his own and takes no orders." % _unit_name(state.get("active", "")), FOE)
    return false

## The first event of a turn the session played itself: a beat after the
## player's action, then "CHARGES!" over the reckless stack, the turn line and
## the log say it is his own doing. Returns the stack's key.
func _announce_charge(event: Dictionary) -> String:
    var key := str(event.get("unit", ""))
    if not units.get(key, {}).get("reckless", false):
        key = ""
        for unit in state.get("units", []):
            if unit.player and unit.get("reckless", false) and int(unit.count) > 0:
                key = unit.key
                break
    if key.is_empty(): return "?"
    await get_tree().create_timer(0.45 * animation_speed).timeout
    turn_label.text = "ROUND %d   ·   %s CHARGES ON HIS OWN   ·   he takes no orders" % [state.get("round", 1), _unit_name(key).to_upper()]
    turn_label.add_theme_color_override("font_color", CHARGE)
    _show_status("[color=#%s]%s charges on his own: he picks his own fight and takes no orders.[/color]" % [CHARGE.to_html(false), _unit_name(key)])
    _log("%s charges on his own — he takes no orders." % _unit_label(key), CHARGE)
    board.highlight_key = key
    board.queue_redraw()
    var actor: Node2D = board.actors.get(key)
    if actor and actor.visible:
        board.float_text(actor, "CHARGES!", CHARGE, 0.9 * animation_speed)
        await get_tree().create_timer(0.4 * animation_speed).timeout
    return key
