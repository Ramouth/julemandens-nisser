extends Control

signal cell_clicked(cell: Vector2i)
signal cell_right_clicked(cell: Vector2i)
## Emitted when the pointer enters a new hex; inside is false when it leaves the grid.
signal cell_hovered(cell: Vector2i, inside: bool)
## Every pointer motion over the board (board-local), for picking the side of attack.
signal pointer_moved(point: Vector2)
const HEX := Vector2(80, 76)
const ORIGIN := Vector2(70, 70)
const PLAYER_COLOR := Color("789b88")
const ENEMY_COLOR := Color("bc7660")
const COMPANION_COLOR := Color("f7d580")
const DANGER_COLOR := Color("ff5a3c")
const PIN_COLOR := Color("ffb347")
## Rabies: the bite mark on a bitten stack, and the ring and tag of a mad one.
const MAD_COLOR := Color("e46ad2")
const INK := Color("16100a")
## Effect chips on a stack: a raised stat, a lowered one, any other effect.
const BONUS_COLOR := Color("8fd6a0")
const PENALTY_COLOR := Color("ff8f78")
const OTHER_COLOR := Color("d9b4ed")
## The hexes an aimed ability may be used on.
const TARGET_COLOR := Color("9464a0")
## An aura's reach is outlined in the colour of what it gives (aura_kind).
const AURA_COLORS := {"defence": Color("6fb7e8"), "attack": Color("f0a24a"), "speed": Color("efe58a"), "hinder": Color("c08ae0")}
const AURA_WORDS := {"defence": "defence", "attack": "attack or damage", "speed": "speed", "hinder": "weakens enemies"}
## What each style of special character does, in one line (the style word is the class's, from sc_classes.json).
const STYLE_HELP := {
    "defender": "makes the friends around it harder to hurt",
    "booster": "makes the friends around it hit harder or act sooner",
    "displacer": "pushes or pulls stacks out of their place",
    "changer": "changes the field itself: raises or removes obstacles"}
## The neighbour across each edge of hex_points (edge k runs from corner k to corner k + 1).
const EDGE_NEIGHBOURS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
## Where the effect chips sit: inside the stack's own hex, just above its count.
const CHIP_ROW := Vector2(0, 5)
const CHIP_SIZE := Vector2(20, 16)
const MAX_CHIPS := 3
var state: Dictionary = {}
var actors: Dictionary = {}
var locked := true
## An ability is being aimed: only `ability_targets` (the engine's legal hexes for it) are lit.
var ability_mode := false
var ability_targets: Array = []
## True when the last left click held Shift or Ctrl (set route waypoints).
var modified_click := false
## Hover feedback set by the combat screen: the hex under the pointer, what a
## click there would do ("attack", "move", "blocked", ""), and a short
## forecast drawn above an attack target.
var hover_cell: Array = []
var hover_kind := ""
var hover_label := ""
## A stack highlighted from outside the board (initiative bar hover).
var highlight_key := ""
## Move-and-attack preview: the hex the active stack would strike from, and
## the walk there (cells after the start, ending on stand_cell).
var stand_cell: Array = []
var walk_path: Array = []
## Shot preview: [from, to] cells of the active shooter's line, and whether a
## stack blocks it (half damage).
var shot_line: Array = []
var shot_blocked := false
## Player-chosen route: waypoint cells (in order), and when set, the hexes
## still reachable after them (replaces the plain reachable area).
var waypoints: Array = []
var route_reach: Array = []
## Route drawn for a plain move hover (cells after the start).
var move_path: Array = []
## Flanking: standing hexes that would pin the hovered enemy, and (when the
## chosen side pins) the stand + the ally opposite, drawn as a pincer.
var pin_spots: Array = []
## Reaction fire the hovered move would draw: [[shooter cell, destination, blocked], …].
var reaction_lines: Array = []
var order_marks: Dictionary = {}   # Tactics: unit key -> place in the opening orders (1, 2, 3)
var pin_stand: Array = []
var pin_ally: Array = []
## Deployment: the stack picked up to be placed (its hex is ringed).
var place_key := ""
## Obstacle hit points as they fall during an animation (cell -> hp), until the next sync.
## Chips are drawn this much larger than the board, so they stay readable when
## a large field is scaled down to fit its panel (set by the combat screen).
var mark_scale := 1.0
## A winter battle (the jul map): the field's trees carry snow on every tier.
var snowy := false
var _obstacle_hp: Dictionary = {}
## Obstacles an ability raised or removed during an animation, until the next sync.
var _raised: Array = []          # [{cell, kind}]
var _removed: Dictionary = {}    # cell -> true
var _forecast: Label
## Drawn above the unit sprites (the pincer must not hide behind them).
var _overlay: Node2D

## Unit art by unit id (shared sprites and placeholders come from the Art registry).
static func unit_texture(id: String) -> Texture2D:
    return Art.texture("unit." + id)

static func cell_point(cell: Array) -> Vector2:
    return ORIGIN + Vector2(float(cell[0]) * 60.0, (float(cell[1]) + float(cell[0]) * 0.5) * 76.0)

static func hex_points(center: Vector2) -> PackedVector2Array:
    var points := PackedVector2Array()
    for corner in range(6):
        var angle := float(corner) * TAU / 6.0
        points.append(center + Vector2(cos(angle) * HEX.x / 2, sin(angle) * HEX.y / sqrt(3.0)))
    return points

func _ready() -> void:
    _overlay = Node2D.new()
    _overlay.z_index = 15
    _overlay.draw.connect(_draw_pincer)
    add_child(_overlay)
    mouse_default_cursor_shape = Control.CURSOR_ARROW
    gui_input.connect(_clicked)
    mouse_exited.connect(func():
        if not hover_cell.is_empty():
            hover_cell = []
            cell_hovered.emit(Vector2i.ZERO, false))

## Battlefield size in hexes (the layout's width x height; the open field is 11 x 5).
func grid_width() -> int:
    return int(state.get("width", 11))

func grid_height() -> int:
    return int(state.get("height", 5))

## Every hex of the battlefield, as axial [q, r] cells (columns of offset rows).
func grid_cells() -> Array:
    var out := []
    for col in range(grid_width()):
        for row in range(grid_height()):
            out.append([col, row - (col - (col & 1)) / 2])
    return out

## The board's unscaled size for this layout: 750 x 450 for the 11 x 5 field.
func natural_size() -> Vector2:
    return Vector2(maxf(750.0, (grid_width() - 1) * 60.0 + 150.0), maxf(450.0, (grid_height() - 0.5) * 76.0 + 108.0))

func cell_at(point: Vector2) -> Array:
    for cell in grid_cells():
        if Geometry2D.is_point_in_polygon(point, hex_points(cell_point(cell))):
            return cell
    return []

func _clicked(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        pointer_moved.emit(event.position)
        var cell := cell_at(event.position)
        if cell != hover_cell:
            hover_cell = cell
            cell_hovered.emit(Vector2i(cell[0], cell[1]) if not cell.is_empty() else Vector2i.ZERO, not cell.is_empty())
        return
    if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
        var cell := cell_at(event.position)
        if cell.is_empty(): return
        if event.button_index == MOUSE_BUTTON_LEFT:
            modified_click = event.shift_pressed or event.ctrl_pressed or event.meta_pressed
            cell_clicked.emit(Vector2i(cell[0], cell[1]))
            modified_click = false
        else: cell_right_clicked.emit(Vector2i(cell[0], cell[1]))
        accept_event()

## Updates hover feedback and the pointer shape (sword-like cross for attacks).
func set_hover(kind: String, label: String) -> void:
    hover_kind = kind
    hover_label = label
    mouse_default_cursor_shape = {"attack": Control.CURSOR_CROSS, "move": Control.CURSOR_POINTING_HAND,
        "blocked": Control.CURSOR_FORBIDDEN}.get(kind, Control.CURSOR_ARROW)
    queue_redraw()

## Obstacles: trees of the layout and the player's fieldworks, each with an
## hp bar once it has been hit. (Older states without "obstacles" list only fieldworks.)
func _draw_obstacles() -> void:
    var pieces: Array = state.get("obstacles", state.get("fieldworks", [])) + _raised
    for piece in pieces:
        var cell := Vector2i(int(piece.cell[0]), int(piece.cell[1]))
        if _removed.has(cell): continue
        var hp := int(_obstacle_hp.get(cell, piece.get("hp", 0)))
        var max_hp := int(piece.get("max_hp", 0))
        if max_hp > 0 and hp <= 0: continue   # cut down during this animation
        var at := cell_point(piece.cell)
        if piece.kind == "tree": _draw_tree(at)
        else: _draw_fieldwork(at, str(piece.kind), piece.get("fieldwork", true))
        if max_hp > 0 and hp < max_hp: _draw_hp_bar(at, float(hp) / float(max_hp))

## A dark pine in the placeholder style: three stacked tiers on a short trunk, 1px outline.
func _draw_tree(at: Vector2) -> void:
    draw_ellipse_shadow(at)
    var ink := Color("16100a")
    draw_rect(Rect2(at + Vector2(-5, 2), Vector2(10, 14)), ink)
    draw_rect(Rect2(at + Vector2(-4, 3), Vector2(8, 12)), Color("5a4230"))
    for tier in [[8.0, -15.0, 23.0], [-4.0, -27.0, 18.0], [-15.0, -38.0, 12.0]]:
        var base: float = at.y + tier[0]
        var top: float = at.y + tier[1]
        var half: float = tier[2]
        var shape := PackedVector2Array([Vector2(at.x, top), Vector2(at.x + half, base), Vector2(at.x - half, base)])
        draw_colored_polygon(shape, Color("2f4a2c"))
        draw_colored_polygon(PackedVector2Array([Vector2(at.x, top), Vector2(at.x - half * 0.25, base), Vector2(at.x - half, base)]), Color("46683c"))
        if snowy:   # a cap of snow on the tier, a lip of it along the bough's edge
            var cap := (base - top) * 0.5
            draw_colored_polygon(PackedVector2Array([Vector2(at.x, top), Vector2(at.x + half * 0.5, top + cap), Vector2(at.x + half * 0.15, top + cap - 2.0),
                Vector2(at.x - half * 0.2, top + cap + 1.0), Vector2(at.x - half * 0.5, top + cap)]), Color("e9f1fa"))
            draw_line(Vector2(at.x - half + 2.0, base - 1.0), Vector2(at.x + half - 2.0, base - 1.0), Color("d3e2f2"), 2.0)
        shape.append(shape[0])
        draw_polyline(shape, ink, 1.0)

func _draw_hp_bar(at: Vector2, ratio: float) -> void:
    var bar := Rect2(at + Vector2(-20, 20), Vector2(40, 6))
    draw_rect(bar, Color("16100a"))
    var fill := Color("8fb36a") if ratio > 0.5 else (Color("d9a54a") if ratio > 0.25 else Color("c8553d"))
    draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2(38.0 * clampf(ratio, 0.0, 1.0), 4)), fill)

## The player's barricade or stakes, ringed in gold (built before the battle).
func _draw_fieldwork(at: Vector2, kind: String, ringed := true) -> void:
    draw_ellipse_shadow(at)
    if kind == "barricade":
        for i in range(-2, 3):
            var x := at.x + i * 10
            var top: float = at.y - 23 - (absi(i) % 2) * 3
            draw_colored_polygon(PackedVector2Array([Vector2(x - 4, at.y + 14), Vector2(x - 4, top), Vector2(x, top - 6), Vector2(x + 4, top), Vector2(x + 4, at.y + 14)]), Color("a28b61"))
            draw_line(Vector2(x - 2, top + 4), Vector2(x - 2, at.y + 10), Color("68583f"), 1, true)
        draw_line(at + Vector2(-28, -8), at + Vector2(28, -8), Color("4b4234"), 5, true)
        draw_line(at + Vector2(-28, 8), at + Vector2(28, 8), Color("4b4234"), 4, true)
    else:
        for i in range(-2, 3):
            var foot := at + Vector2(i * 11, 14)
            draw_line(foot, foot + Vector2(9, -31), Color("beac86"), 5, true)
            draw_line(foot + Vector2(-4, -2), foot + Vector2(12, -10), Color("69583f"), 3, true)
    if not ringed: return
    var outline := hex_points(at)
    outline.append(outline[0])
    draw_polyline(outline, Color("d5b578"), 1.5, true)

func draw_ellipse_shadow(at: Vector2) -> void:
    var points := PackedVector2Array()
    for i in 24:
        var angle := i * TAU / 24.0
        points.append(at + Vector2(cos(angle) * 33, sin(angle) * 12 + 16))
    draw_colored_polygon(points, Color(0.02, 0.03, 0.03, 0.45))

func _draw() -> void:
    var deploying: bool = state.get("deploying", false)
    var placing: bool = deploying and state.get("unit_placement", deploying)
    var stock: Dictionary = state.get("fieldwork_stock", {})
    var building: bool = deploying and int(stock.get("barricade", 0)) + int(stock.get("stakes", 0)) > 0
    var deploy_zone: Array = state.get("deploy_zone", [])
    var work_zone: Array = state.get("fieldwork_zone", [])
    for cell in grid_cells():
        var col: int = cell[0]
        var row: int = int(cell[1]) + (col - (col & 1)) / 2
        var points := hex_points(cell_point(cell))
        var fill := Color("38413c") if (col + row) % 2 else Color("3c4540")
        # Before battle: where your stacks may stand (green), where fieldworks may go (ochre).
        if building and cell in work_zone: fill = Color("58614c")
        if placing and cell in deploy_zone: fill = Color("4f6f50") if not (building and cell in work_zone) else Color("5a6e4c")
        if not locked and _orders_open():
            if cell in _reach(): fill = Color("4a6b53")
            if cell in state.get("attackable", []):
                # Enemies you can strike: red; obstacles you can break: a muted brown.
                fill = Color("5f4a35") if cell in state.get("attackable_obstacles", []) else Color("854637")
            if ability_mode:
                fill = TARGET_COLOR if cell in ability_targets else Color("2f3632")
        draw_colored_polygon(points, fill)
        points.append(points[0])
        draw_polyline(points, Color("667267"), 1.0, true)
    var playing: bool = not locked and _orders_open()
    if placing:
        # The deployment zone: one gold border round it, and a dot on every hex of it.
        _draw_perimeter(deploy_zone, COMPANION_COLOR, 3.0, 2.0)
        for cell in deploy_zone: draw_circle(cell_point(cell), 3.0, Color(COMPANION_COLOR, 0.8))   # under a stack's figure when the hex is taken
    elif playing and ability_mode:
        for cell in ability_targets:
            var lit := hex_points(cell_point(cell))
            lit.append(lit[0])
            draw_polyline(lit, Color("ffd9ff"), 2.5, true)
    elif playing:
        _draw_perimeter(_reach(), Color("b5e6c2"), 2.0, 2.0)   # how far the active stack can walk
    _draw_obstacles()
    _draw_companions()
    if not hover_cell.is_empty():
        var points := hex_points(cell_point(hover_cell))
        if playing and hover_kind == "move": draw_colored_polygon(points, Color(0.55, 0.85, 0.6, 0.28))
        points.append(points[0])
        var outline: Color = {"attack": Color("ff9d7a"), "move": Color("c9f0d2"), "blocked": Color("8a7a66")}.get(hover_kind, Color("e8d8b3"))
        draw_polyline(points, outline, 3.0 if hover_kind == "attack" else 2.0, true)
    if hover_kind == "attack":
        _draw_pins()
    if _overlay: _overlay.queue_redraw()
    if hover_kind == "attack" and not stand_cell.is_empty():
        _draw_walk()
    if hover_kind == "move" and not move_path.is_empty():
        _draw_route(move_path)
    if hover_kind in ["move", "attack"]:
        for line in reaction_lines:
            var from := cell_point(line[0])
            var to := cell_point(line[1])
            if line[2]: draw_dashed_line(from, to, Color(DANGER_COLOR, 0.8), 2.0, 8.0, true)
            else: draw_line(from, to, Color(DANGER_COLOR, 0.8), 2.0, true)
            draw_circle(to.lerp(from, 0.12), 5.0, DANGER_COLOR)
    _draw_waypoints()
    _draw_orders()
    if hover_kind == "attack" and shot_line.size() == 2:
        _draw_shot()
    for unit in state.get("units", []):
        if unit.count <= 0 or unit.get("hidden", false): continue
        var ring := ""
        if unit.key == state.get("active", "") and int(state.get("opening", 0)) == 0 and not state.get("deploying", false): ring = "active"
        elif unit.key == place_key and state.get("deploying", false): ring = "active"
        elif unit.key == highlight_key: ring = "highlight"
        if ring.is_empty(): continue
        var points := hex_points(cell_point(unit.cell))
        points.append(points[0])
        var ring_color := Color("f7d580") if ring == "active" else Color("ffffff")
        if ring == "active" and unit.get("mad", false): ring_color = MAD_COLOR
        draw_polyline(points, ring_color, 3.0, true)
    _draw_danger()
    _place_forecast()

## A human may give the active stack an order now: the player's turn, or in a
## hotseat battle the turn of whichever side is up.
func _orders_open() -> bool:
    if state.get("hotseat", false): return state.get("human_turn", false)
    return state.get("player_turn", false)

## How far a stack's aura reaches: its unit type's, or its widest aura ability's.
static func aura_reach(unit: Dictionary) -> int:
    var reach := 0
    for area in aura_areas(unit): reach = maxi(reach, int(area.radius))
    return reach

## "+2 defence, +20% damage" for a status entry, an aura or any {attack, defense, speed, move, damage_pct}.
static func modifier_text(entry: Dictionary) -> String:
    var parts: Array[String] = []
    for item in [["attack", "attack", ""], ["defense", "defence", ""], ["speed", "speed", ""], ["move", "moves", ""], ["damage_pct", "damage", "%"]]:
        var amount := int(entry.get(item[0], 0))
        if amount != 0: parts.append("%s%d%s %s" % ["+" if amount > 0 else "−", absi(amount), item[2], item[1]])
    return ", ".join(parts)

## What an aura is for, which picks its outline colour: "defence" | "attack" | "speed" | "hinder".
static func aura_kind(aura: Dictionary) -> String:
    var lowers := false
    for key in ["attack", "defense", "speed", "damage_pct"]:
        if int(aura.get(key, 0)) < 0: lowers = true
    if lowers or str(aura.get("affects", "friends")) == "foes": return "hinder"
    if int(aura.get("defense", 0)) > 0: return "defence"
    if int(aura.get("attack", 0)) > 0 or int(aura.get("damage_pct", 0)) > 0: return "attack"
    if int(aura.get("speed", 0)) > 0: return "speed"
    return "defence"

## "friends within 2 hexes: +2 defence" for an ability's `aura` (the engine's numbers).
static func aura_gives(aura: Dictionary) -> String:
    var who: String = {"friends": "friends", "foes": "enemies", "both": "every stack"}.get(str(aura.get("affects", "friends")), "friends")
    var radius := int(aura.get("radius", 0))
    var what := modifier_text(aura)
    return "%s within %d hex%s%s" % [who, radius, "" if radius == 1 else "es", (": " + what) if not what.is_empty() else ""]

## Every aura a stack carries: [{name, radius, kind, gives}] (its unit type's, then its aura abilities).
static func aura_areas(unit: Dictionary) -> Array:
    var out: Array = []
    if int(unit.get("aura_radius", 0)) > 0:
        var own := {"affects": "friends", "defense": int(unit.get("aura_defense", 0)), "radius": int(unit.aura_radius)}
        out.append({"name": "Aura", "radius": int(unit.aura_radius), "kind": "defence", "gives": aura_gives(own)})
    for ability in unit.get("ability_list", []):
        if str(ability.get("kind", "")) != "aura": continue
        var aura: Dictionary = ability.get("aura", {}).duplicate()
        if int(aura.get("radius", 0)) <= 0: aura["radius"] = int(ability.get("radius", 0))
        if int(aura.radius) <= 0: continue
        out.append({"name": str(ability.get("name", ability.get("id", "Aura"))), "radius": int(aura.radius), "kind": aura_kind(aura), "gives": aura_gives(aura)})
    return out

## What changes a stack's numbers right now, one chip per stat raised or lowered:
## [{code: "D+", sign: 1 | -1 | 0, text: "defence raised"}]. Auras, statuses and
## the Defend stance all count; a status that changes no number gets its initials.
## The numbers themselves are in the inspector.
static func effect_chips(unit: Dictionary) -> Array:
    var up := {}
    var down := {}
    var others: Array = []
    for item in [["D", "aura_bonus"], ["A", "aura_attack"], ["S", "aura_speed"], ["%", "aura_damage_pct"]]:
        var amount := int(unit.get(item[1], 0))
        if amount > 0: up[item[0]] = true
        elif amount < 0: down[item[0]] = true
    for entry in unit.get("statuses", []):
        var any := false
        for item in [["D", "defense"], ["A", "attack"], ["S", "speed"], ["M", "move"], ["%", "damage_pct"]]:
            var amount := int(entry.get(item[1], 0))
            if amount > 0: up[item[0]] = true
            elif amount < 0: down[item[0]] = true
            any = any or amount != 0
        if not any:
            var title := str(entry.get("name", entry.get("id", "?")))
            others.append({"code": title.substr(0, 1).to_upper() + title.substr(1, 1).to_lower(), "sign": 0, "text": title})
    if unit.get("defending", false): up["D"] = true
    var words := {"D": "defence", "A": "attack", "S": "speed", "M": "moves", "%": "damage"}
    var out: Array = []
    for code in ["D", "A", "S", "M", "%"]:
        if up.has(code): out.append({"code": code + "+", "sign": 1, "text": words[code] + " raised"})
        if down.has(code): out.append({"code": code + "−", "sign": -1, "text": words[code] + " lowered"})
    out.append_array(others)
    return out

## The chips now on stack `key`, as their texts ("D+", "A−", ...).
func chip_texts(key: String) -> Array:
    var actor: Node2D = actors.get(key)
    return actor.get_node("Effects").get_meta("codes", []) if actor != null else []

## Rebuilds a stack's chip row: centred on the stack, inside its own hex, never
## more than MAX_CHIPS wide (the last one then says how many more there are).
func _set_chips(actor: Node2D, chips: Array) -> void:
    var row: Node2D = actor.get_node("Effects")
    for child in row.get_children():
        row.remove_child(child)
        child.queue_free()
    var shown: Array = chips.duplicate()
    if shown.size() > MAX_CHIPS:
        shown = shown.slice(0, MAX_CHIPS - 1)
        shown.append({"code": "+%d" % (chips.size() - shown.size()), "sign": 0, "text": "more effects"})
    var codes: Array = []
    for chip in chips: codes.append(str(chip.code))
    row.set_meta("codes", codes)
    row.scale = Vector2.ONE * mark_scale
    var width := shown.size() * CHIP_SIZE.x + maxi(0, shown.size() - 1) * 1.0
    for index in shown.size():
        var chip: Dictionary = shown[index]
        var colour: Color = BONUS_COLOR if int(chip.sign) > 0 else (PENALTY_COLOR if int(chip.sign) < 0 else OTHER_COLOR)
        var plate := Panel.new()
        plate.name = "Chip%d" % index
        plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
        plate.position = Vector2(-width / 2.0 + index * (CHIP_SIZE.x + 1.0), -CHIP_SIZE.y / 2.0)
        plate.size = CHIP_SIZE
        var style := StyleBoxFlat.new()
        style.bg_color = colour
        style.border_color = INK
        style.set_border_width_all(1)
        plate.add_theme_stylebox_override("panel", style)
        var letter := Label.new()
        letter.text = str(chip.code)
        letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
        letter.position = Vector2(0, -2)
        letter.size = CHIP_SIZE + Vector2(0, 4)
        letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        letter.add_theme_font_size_override("font_size", 14)
        letter.add_theme_color_override("font_color", INK)
        plate.add_child(letter)
        row.add_child(plate)

## The chip row of stack `key` in board coordinates (for layout checks): Rect2() when it has none.
func chip_rect(key: String) -> Rect2:
    var actor: Node2D = actors.get(key)
    if actor == null: return Rect2()
    var row: Node2D = actor.get_node("Effects")
    if row.get_child_count() == 0: return Rect2()
    var first: Control = row.get_child(0)
    var last: Control = row.get_child(row.get_child_count() - 1)
    var box := Rect2(first.position, first.size).merge(Rect2(last.position, last.size))
    return Rect2(actor.position + row.position + box.position * row.scale, box.size * row.scale)

func set_mark_scale(value: float) -> void:
    mark_scale = value
    for actor in actors.values(): actor.get_node("Effects").scale = Vector2.ONE * mark_scale

## The hexes the active stack can walk to (after its waypoints, when a route is being drawn).
func _reach() -> Array:
    return route_reach if not waypoints.is_empty() else state.get("reachable", [])

## One line round a set of hexes: only the edges whose far side is outside the set.
func _draw_perimeter(cells: Array, colour: Color, width: float, inset := 0.0) -> void:
    var inside := {}
    for cell in cells: inside[Vector2i(int(cell[0]), int(cell[1]))] = true
    for at in inside:
        var centre := cell_point([at.x, at.y])
        var points := hex_points(centre)
        for edge in 6:
            if inside.has(at + EDGE_NEIGHBOURS[edge]): continue
            draw_line(points[edge].move_toward(centre, inset), points[(edge + 1) % 6].move_toward(centre, inset), colour, width, true)

# ── Special-character tokens ──────────────────────────────────────────────────

## A stack's side colour: the same green or red as its count, its ring and its turn-order frame.
static func side_color(unit: Dictionary) -> Color:
    return PLAYER_COLOR if unit.get("player", false) else ENEMY_COLOR

## A class character with no picture of its own is drawn as a token (make_token).
static func uses_token(unit: Dictionary) -> bool:
    return not str(unit.get("sc_class", "")).is_empty() and not Art.has_art("unit." + str(unit.get("id", "")))

## The first two letters of the class's name: "Ta" for Tarian.
static func token_letters(unit: Dictionary) -> String:
    var title := str(unit.get("name", unit.get("id", "?"))).strip_edges()
    return title.substr(0, 1).to_upper() + title.substr(1, 1).to_lower()

static func _disc(radius: float, colour: Color) -> Polygon2D:
    var points := PackedVector2Array()
    for step in 24: points.append(Vector2(cos(step * TAU / 24.0), sin(step * TAU / 24.0)) * radius)
    var disc := Polygon2D.new()
    disc.polygon = points
    disc.color = colour
    return disc

## The small sign of a class's style, drawn in the token's corner.
static func style_mark(style: String) -> PackedVector2Array:
    match style:
        "defender": return PackedVector2Array([Vector2(-5, -6), Vector2(5, -6), Vector2(5, 1), Vector2(0, 6), Vector2(-5, 1)])   # a shield
        "booster": return PackedVector2Array([Vector2(0, -6), Vector2(6, 1), Vector2(2, 1), Vector2(2, 6), Vector2(-2, 6), Vector2(-2, 1), Vector2(-6, 1)])   # an arrow up
        "displacer": return PackedVector2Array([Vector2(-7, 0), Vector2(-3, -4), Vector2(-3, -1.5), Vector2(3, -1.5), Vector2(3, -4), Vector2(7, 0), Vector2(3, 4), Vector2(3, 1.5), Vector2(-3, 1.5), Vector2(-3, 4)])   # an arrow both ways
        "changer": return PackedVector2Array([Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0)])   # a diamond
    return PackedVector2Array()

## A special character's token: a disc in its side's colour, the first two letters
## of its class name, and its style's mark. Centred on (0, 0), 50 px across.
static func make_token(unit: Dictionary) -> Node2D:
    var side := side_color(unit)
    var token := Node2D.new()
    token.name = "Token"
    token.set_meta("letters", token_letters(unit))
    token.set_meta("side", "player" if unit.get("player", false) else "enemy")
    token.add_child(_disc(25.0, INK))
    token.add_child(_disc(23.0, side.lightened(0.25)))
    token.add_child(_disc(19.0, side.darkened(0.55)))
    var letters := Label.new()
    letters.name = "Letters"
    letters.text = token_letters(unit)
    letters.mouse_filter = Control.MOUSE_FILTER_IGNORE
    letters.position = Vector2(-25, -17)
    letters.size = Vector2(50, 32)
    letters.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    letters.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    letters.add_theme_font_size_override("font_size", 22)
    letters.add_theme_color_override("font_color", Color("f6ecd0"))
    letters.add_theme_color_override("font_outline_color", INK)
    letters.add_theme_constant_override("outline_size", 5)
    token.add_child(letters)
    var shape := style_mark(str(unit.get("style", "")))
    if not shape.is_empty():
        var badge := Node2D.new()
        badge.name = "Style"
        badge.position = Vector2(18, -18)
        badge.add_child(_disc(10.0, INK))
        badge.add_child(_disc(8.5, side.darkened(0.55)))
        var mark := Polygon2D.new()
        mark.polygon = shape
        mark.scale = Vector2.ONE * 0.85
        mark.color = Color("f6ecd0")
        badge.add_child(mark)
        token.add_child(badge)
    return token

static func _hex_distance(a: Array, b: Array) -> int:
    var dq: int = int(a[0]) - int(b[0])
    var dr: int = int(a[1]) - int(b[1])
    return (absi(dq) + absi(dr) + absi(dq + dr)) / 2

## Aura reach: each aura's area is outlined in the colour of what it gives
## (AURA_COLORS), with a faint wash of the same colour inside.
func _draw_companions() -> void:
    var by_key := {}
    for unit in state.get("units", []): by_key[unit.key] = unit
    if state.get("deploying", false): return   # stacks are still being placed: auras wait for the fight
    for unit in state.get("units", []):
        if int(unit.count) <= 0 or unit.get("hidden", false): continue
        var areas := aura_areas(unit)
        for index in areas.size():
            var area: Dictionary = areas[index]
            var colour: Color = AURA_COLORS.get(area.kind, COMPANION_COLOR)
            var cells: Array = []
            for cell in grid_cells():
                var d := _hex_distance(cell, unit.cell)
                if d > int(area.radius): continue
                cells.append(cell)
                if d > 0 and not ability_mode: draw_colored_polygon(hex_points(cell_point(cell)), Color(colour, 0.07))
            # One outline per aura, in the colour of what it gives; a second aura sits inside the first.
            _draw_perimeter(cells, Color(colour, 0.9), 2.5, 4.0 + 4.0 * index)

## Red inner ring on every companion the enemy can reach next turn (drawn
## after the active/highlight rings so it is never hidden).
func _draw_danger() -> void:
    for unit in state.get("units", []):
        if int(unit.count) <= 0 or not unit.get("companion", false) or unit.get("threats", []).is_empty() or unit.get("hidden", false): continue
        var centre := cell_point(unit.cell)
        var points := PackedVector2Array()
        for p in hex_points(centre): points.append(centre + (p - centre) * 0.84)
        points.append(points[0])
        draw_polyline(points, DANGER_COLOR, 3.0, true)

func _active_cell() -> Array:
    for unit in state.get("units", []):
        if unit.key == state.get("active", ""): return unit.cell
    return []

## Dotted route from the active stack along `path`.
func _draw_route(path: Array) -> void:
    var start := _active_cell()
    if start.is_empty(): return
    var line := PackedVector2Array([cell_point(start)])
    for cell in path: line.append(cell_point(cell))
    draw_polyline(line, Color(0.75, 1.0, 0.8, 0.85), 3.0, true)
    for k in range(1, line.size()): draw_circle(line[k], 4.0, Color("c9f0d2"))

## Numbered gold markers on the chosen waypoints.
func _draw_waypoints() -> void:
    var font := get_theme_default_font()
    for i in waypoints.size():
        var at := cell_point(waypoints[i])
        draw_circle(at, 13.0, Color("16100a"))
        draw_circle(at, 11.0, COMPANION_COLOR)
        draw_string(font, at + Vector2(-5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color("16100a"))

## Tactics: a numbered gold badge on each stack given an opening order.
func _draw_orders() -> void:
    var font := get_theme_default_font()
    for unit in state.get("units", []):
        if not order_marks.has(unit.key): continue
        var at := cell_point(unit.cell) + Vector2(-22, -24)
        draw_circle(at, 13.0, Color("16100a"))
        draw_circle(at, 11.0, Color("f7d580"))
        draw_string(font, at + Vector2(-5, 6), str(order_marks[unit.key]), HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color("16100a"))

## Orange markers on every side that would pin the hovered enemy.
func _draw_pins() -> void:
    for cell in pin_spots:
        var centre := cell_point(cell)
        var points := PackedVector2Array()
        for p in hex_points(centre): points.append(centre + (p - centre) * 0.72)
        points.append(points[0])
        draw_polyline(points, Color(PIN_COLOR, 0.95), 2.5, true)

## Pincer over the sprites: two arrows closing on the target from opposite sides.
func _draw_pincer() -> void:
    if hover_kind != "attack" or pin_stand.is_empty() or pin_ally.is_empty() or hover_cell.is_empty(): return
    var t := cell_point(hover_cell) + Vector2(0, -20)
    for end in [pin_stand, pin_ally]:
        var from: Vector2 = cell_point(end) + Vector2(0, -20)
        var dir := (t - from).normalized()
        var tip := t - dir * 22.0
        _overlay.draw_line(from + dir * 14.0, tip, Color("16100a"), 7.0, true)
        _overlay.draw_line(from + dir * 14.0, tip, PIN_COLOR, 4.0, true)
        var head := PackedVector2Array([tip + dir * 12, tip + dir.orthogonal() * 9, tip - dir.orthogonal() * 9])
        _overlay.draw_colored_polygon(head, PIN_COLOR)

## Line of fire from the active shooter: gold if clear, red and dashed if a stack is in the way.
func _draw_shot() -> void:
    # Centre to centre: exactly the line the engine judges.
    var a := cell_point(shot_line[0])
    var b := cell_point(shot_line[1])
    if shot_blocked:
        draw_dashed_line(a, b, DANGER_COLOR, 3.0, 10.0, true)
    else:
        draw_line(a, b, Color(COMPANION_COLOR, 0.85), 3.0, true)

## Standing hex (sword side) and the dotted walk leading to it.
func _draw_walk() -> void:
    var active := {}
    for unit in state.get("units", []):
        if unit.key == state.get("active", ""): active = unit
    var points := hex_points(cell_point(stand_cell))
    draw_colored_polygon(points, Color(1.0, 0.72, 0.35, 0.35))
    points.append(points[0])
    draw_polyline(points, Color("ffd08a"), 3.0, true)
    if active.is_empty() or walk_path.is_empty(): return
    var line := PackedVector2Array([cell_point(active.cell)])
    for cell in walk_path: line.append(cell_point(cell))
    draw_polyline(line, Color(1.0, 0.85, 0.55, 0.85), 3.0, true)
    for k in range(1, line.size()):
        draw_circle(line[k], 5.0, Color("ffd08a"))
    # Arrowhead from the standing hex toward the target.
    var target := cell_point(hover_cell)
    var tip := cell_point(stand_cell).lerp(target, 0.42)
    var dir := (target - cell_point(stand_cell)).normalized()
    draw_colored_polygon(PackedVector2Array([tip + dir * 12, tip + dir.orthogonal() * 8, tip - dir.orthogonal() * 8]), Color("ffd08a"))

## Attack forecast box, kept above every sprite.
func _place_forecast() -> void:
    if _forecast == null:
        _forecast = Label.new()
        _forecast.z_index = 20
        _forecast.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _forecast.add_theme_font_size_override("font_size", 15)
        _forecast.add_theme_color_override("font_color", Color("ffe3c4"))
        var style := StyleBoxFlat.new()
        style.bg_color = Color(0.08, 0.05, 0.03, 0.94)
        style.border_color = Color("ff9d7a")
        style.set_border_width_all(1)
        style.set_content_margin_all(5)
        _forecast.add_theme_stylebox_override("normal", style)
        add_child(_forecast)
    _forecast.visible = hover_kind == "attack" and not hover_label.is_empty() and not hover_cell.is_empty()
    if not _forecast.visible: return
    _forecast.text = hover_label
    _forecast.size = Vector2.ZERO
    var box := _forecast.get_combined_minimum_size()
    # Above, below, right or left of the target: the first spot that covers
    # neither the standing hex nor a pinning ally (and fits on the board).
    var t := cell_point(hover_cell)
    var avoid: Array = []
    for cell in [stand_cell, pin_stand, pin_ally]:
        if not cell.is_empty(): avoid.append(cell_point(cell))
    if shot_line.size() == 2:   # keep the line of fire (and whatever blocks it) in view
        for k in range(1, 8): avoid.append(cell_point(shot_line[0]).lerp(cell_point(shot_line[1]), k / 8.0))
    var spots := [t + Vector2(-box.x / 2, -84), t + Vector2(-box.x / 2, 46),
                  t + Vector2(44, -box.y / 2 - 20), t + Vector2(-44 - box.x, -box.y / 2 - 20)]
    var at: Vector2 = spots[0]
    for spot in spots:
        var rect := Rect2(spot, box).grow(18)
        var fits: bool = spot.x >= 0 and spot.y >= 0 and spot.x + box.x <= size.x and spot.y + box.y <= size.y
        if fits and not avoid.any(func(p: Vector2): return rect.has_point(p)):
            at = spot
            break
    _forecast.position = Vector2(clampf(at.x, 2, size.x - box.x - 2), clampf(at.y, 2, size.y - box.y - 2))

func _add_shadow(actor: Node2D, team_color: Color) -> void:
    var points := PackedVector2Array()
    for step in range(24):
        var angle := float(step) * TAU / 24.0
        points.append(Vector2(cos(angle) * 24, sin(angle) * 9))
    var shadow := Polygon2D.new()
    shadow.polygon = points
    shadow.color = Color(0.09, 0.07, 0.04, 0.7)
    actor.add_child(shadow)
    points.append(points[0])
    var ring := Line2D.new()
    ring.points = points
    ring.default_color = team_color
    ring.width = 2.0
    actor.add_child(ring)

func sync(snapshot: Dictionary) -> void:
    state = snapshot
    _obstacle_hp.clear()
    _raised.clear()
    _removed.clear()
    for unit in state.units:
        if not actors.has(unit.key):
            var actor := Node2D.new()
            add_child(actor)
            actors[unit.key] = actor
            # A class character is its side's colour all over; a campaign companion keeps its gold.
            var gold: bool = unit.get("companion", false) and str(unit.get("sc_class", "")).is_empty()
            _add_shadow(actor, COMPANION_COLOR if gold else side_color(unit))
            if uses_token(unit):
                var token := make_token(unit)
                token.position.y = -13   # the whole disc inside its own hex, clear of the count above
                token.scale = Vector2.ONE * 0.9
                actor.add_child(token)
            else:
                var sprite := Sprite2D.new()
                sprite.name = "Sprite"
                sprite.texture = unit_texture(unit.id)
                sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
                var art_size := sprite.texture.get_size()
                sprite.scale = Vector2.ONE * minf(66.0 / art_size.x, 72.0 / art_size.y)
                sprite.position.y = -18
                sprite.flip_h = not unit.player
                actor.add_child(sprite)
            var badge := Label.new()
            badge.name = "Count"
            badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
            badge.position = Vector2(-35, 14)
            badge.size = Vector2(70, 24)
            badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            badge.add_theme_color_override("font_color", Color("b9e0cc") if unit.player else Color("ffb6a0"))
            badge.add_theme_color_override("font_outline_color", Color("16100a"))
            badge.add_theme_constant_override("outline_size", 6)
            badge.z_index = 4   # a count is never hidden under the figure of the stack next to it
            actor.add_child(badge)
            var shield := Polygon2D.new()
            shield.name = "Shield"
            shield.polygon = PackedVector2Array([Vector2(-8, -9), Vector2(8, -9), Vector2(8, 1), Vector2(0, 10), Vector2(-8, 1)])
            shield.color = COMPANION_COLOR
            shield.position = Vector2(30, -16)   # clear of the chip row
            shield.z_index = 5   # above neighbouring sprites and badges
            var rim := Line2D.new()
            rim.points = PackedVector2Array([Vector2(-8, -9), Vector2(8, -9), Vector2(8, 1), Vector2(0, 10), Vector2(-8, 1), Vector2(-8, -9)])
            rim.width = 2.0
            rim.default_color = Color("5a4424")
            shield.add_child(rim)
            shield.visible = false
            actor.add_child(shield)
            actor.add_child(_bite_mark())
            var effects := Node2D.new()   # the chip row: what raises or lowers this stack's numbers now
            effects.name = "Effects"
            effects.position = CHIP_ROW
            effects.z_index = 6
            actor.add_child(effects)
            var mad := Label.new()   # "MAD" beside the count on the turn madness takes it
            mad.name = "Mad"
            mad.text = "MAD"
            mad.mouse_filter = Control.MOUSE_FILTER_IGNORE
            mad.position = Vector2(15, 15)   # right of the head count, inside the hex
            mad.size = Vector2(30, 20)
            mad.add_theme_font_size_override("font_size", 14)
            mad.add_theme_color_override("font_color", MAD_COLOR)
            mad.add_theme_color_override("font_outline_color", Color("16100a"))
            mad.add_theme_constant_override("outline_size", 6)
            mad.z_index = 6
            mad.visible = false
            actor.add_child(mad)
        var node: Node2D = actors[unit.key]
        node.position = cell_point(unit.cell)
        node.visible = unit.count > 0 and not unit.get("hidden", false)
        node.modulate = Color.WHITE
        # Before the battle stacks are still being placed: the chips wait for the fight.
        _set_chips(node, [] if state.get("deploying", false) or int(unit.count) <= 0 else effect_chips(unit))
        node.set_meta("hp", int(unit.hp))
        node.set_meta("unit_hp", int(unit.unit_hp))
        node.set_meta("companion", unit.get("companion", false))
        node.get_node("Count").text = _badge(unit.get("companion", false), int(unit.hp), int(unit.unit_hp), int(unit.count))
        if unit.get("companion", false) and str(unit.get("sc_class", "")).is_empty(): node.get_node("Count").add_theme_color_override("font_color", COMPANION_COLOR)
        node.get_node("Shield").visible = false
        node.get_node("Bitten").visible = unit.get("bitten", false) and int(unit.count) > 0
        node.get_node("Mad").visible = unit.get("mad", false) and int(unit.count) > 0
    # A gold shield marks each stack guarding a companion (it takes half of the melee blows aimed at it).
    for unit in state.units:
        var guard: String = unit.get("bodyguard", "")
        if int(unit.count) > 0 and actors.has(guard): actors[guard].get_node("Shield").visible = true
    queue_redraw()

## Bite mark left of the head count: a dark wound with two fangs, rimmed in the madness colour.
static func _bite_mark() -> Node2D:
    var mark := Node2D.new()
    mark.name = "Bitten"
    mark.position = Vector2(-27, 26)
    mark.z_index = 5
    var disc := PackedVector2Array()
    for step in 12: disc.append(Vector2(cos(step * TAU / 12.0), sin(step * TAU / 12.0)) * 8.0)
    var wound := Polygon2D.new()
    wound.polygon = disc
    wound.color = Color("4a1018")
    mark.add_child(wound)
    var rim := Line2D.new()
    disc.append(disc[0])
    rim.points = disc
    rim.width = 2.0
    rim.default_color = MAD_COLOR
    mark.add_child(rim)
    for x in [-3.0, 3.0]:
        var fang := Polygon2D.new()
        fang.polygon = PackedVector2Array([Vector2(x - 2, -4), Vector2(x + 2, -4), Vector2(x, 3)])
        fang.color = Color("f3e6c4")
        mark.add_child(fang)
    mark.visible = false
    return mark

## Troops show their head count; a companion (one figure) shows its health.
## A button whose tooltip wraps: a long description (an ability's, a path's) is
## shown whole in a box 440 wide instead of on one line wider than the window.
class WrapTipButton extends Button:
    const TIP_WIDTH := 440.0
    func _make_custom_tooltip(for_text: String) -> Object:
        var longest := 0
        for line in for_text.split("\n"): longest = maxi(longest, line.length())
        if longest <= 60: return null   # short lines: the usual tooltip
        var label := Label.new()
        label.theme_type_variation = &"TooltipLabel"
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        label.custom_minimum_size.x = TIP_WIDTH
        label.text = for_text
        return label

## The health the stack's badge shows now (the board counts it down as damage plays), or -1 with no such stack.
func shown_hp(key: String) -> int:
    return int(actors[key].get_meta("hp", -1)) if actors.has(key) else -1

static func _badge(companion: bool, hp: int, unit_hp: int, count: int) -> String:
    return "♥ %d/%d" % [hp, unit_hp] if companion else "× %d" % count

func float_text(actor: Node2D, message: String, color: Color, duration: float) -> void:
    await float_at(actor.position, message, color, duration)

func float_at(point: Vector2, message: String, color: Color, duration: float) -> void:
    var label := Label.new()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.text = message
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.size = Vector2(140, 44)
    label.position = point + Vector2(-70, -86)
    label.add_theme_font_size_override("font_size", 19)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color("16100a"))
    label.add_theme_constant_override("outline_size", 6)
    add_child(label)
    var tween := create_tween().set_parallel()
    tween.tween_property(label, "position:y", label.position.y - 32, duration)
    tween.tween_property(label, "modulate:a", 0.0, duration)
    await tween.finished
    label.queue_free()

func animate(event: Dictionary, speed: float) -> void:
    var actor: Node2D = actors.get(event.unit)
    var target: Node2D = actors.get(event.target)
    var duration := 0.22 * speed
    match event.type:
        "move":
            if actor:
                for cell in event.path:
                    var tween := create_tween()
                    tween.tween_property(actor, "position", cell_point(cell), 0.12 * speed)
                    await tween.finished
        "curse":
            if actor and target:
                var thread := Line2D.new()
                thread.width = 2.5
                thread.default_color = Color("c299dd")
                thread.points = PackedVector2Array([actor.position + Vector2(0, -24), target.position + Vector2(0, -24)])
                add_child(thread)
                var fade := create_tween()
                fade.tween_property(thread, "modulate:a", 0.0, duration * 2)
                float_text(target, ("BOUND" if event.get("slows", false) else "WEAKENED") if int(event.roll) >= 3 else "RESISTED", Color("d9b4ed"), duration * 3)
                await fade.finished
                thread.queue_free()
        "attack":
            if actor and target:
                if event.flanked: float_text(target, "PINNED", Color("f7d580"), duration * 2)
                if event.get("blocked", false): float_text(target, "BLOCKED SHOT ½", Color("ffb08a"), duration * 3)
                if event.get("reaction", false): float_text(actor, "REACTION SHOT", Color("ff9d7a"), duration * 3)
                if event.get("opportunity", false): float_text(actor, "OPPORTUNITY STRIKE", Color("ff9d7a"), duration * 3)
                var start := actor.position
                if start.distance_to(target.position) > 100:
                    var projectile := Polygon2D.new()
                    projectile.polygon = PackedVector2Array([Vector2(-12, -2), Vector2(8, -2), Vector2(12, 0), Vector2(8, 2), Vector2(-12, 2)])
                    projectile.color = Color("f7d580")
                    projectile.position = start + Vector2(0, -24)
                    projectile.rotation = (target.position - start).angle()
                    add_child(projectile)
                    var tween := create_tween()
                    tween.tween_property(projectile, "position", target.position + Vector2(0, -24), duration)
                    await tween.finished
                    projectile.queue_free()
                else:
                    var tween := create_tween()
                    tween.tween_property(actor, "position", start.lerp(target.position, 0.35), duration * 0.5)
                    tween.tween_property(actor, "position", start, duration * 0.5)
                    await tween.finished
        "spell":
            await animate_spell(event, speed)
        "damage":
            # Damage events identify the damaged stack as `unit`, not `target`.
            # A spell's damage was shown by its "spell" event: the numbers are not shown twice.
            if actor and not event.has("spell"):
                var hp := maxi(0, int(actor.get_meta("hp")) - int(event.damage))
                actor.set_meta("hp", hp)
                var unit_hp := int(actor.get_meta("unit_hp"))
                actor.get_node("Count").text = _badge(actor.get_meta("companion", false), hp, unit_hp, ceili(float(hp) / float(unit_hp)))
                var kills := int(event.get("kills", 0))
                var guarding := "\nshields" if event.get("bodyguard", false) else ""
                # A special character is one figure: it falls, it is not "1 slain".
                var lost := ("\n%d slain" % kills) if kills > 0 else ""
                if actor.get_meta("companion", false): lost = "\nfalls" if int(event.get("remaining", 1)) == 0 else ""
                float_text(actor, "−%d%s%s" % [event.damage, lost, guarding], Color("ffbc91"), duration * 3)
                actor.modulate = Color(2.0, 0.45, 0.3)
                var tween := create_tween()
                tween.tween_property(actor, "modulate", Color.WHITE, duration)
                await tween.finished
        "death":
            if actor:
                var tween := create_tween()
                tween.tween_property(actor, "modulate:a", 0.0, duration)
                await tween.finished
                actor.hide()
        "obstacle_attack":
            # A stack hacks at (or shoots) an obstacle on event.cell.
            if actor and event.has("cell"):
                var aim := cell_point(event.cell)
                var start := actor.position
                if event.get("ranged", false):
                    var projectile := Polygon2D.new()
                    projectile.polygon = PackedVector2Array([Vector2(-12, -2), Vector2(8, -2), Vector2(12, 0), Vector2(8, 2), Vector2(-12, 2)])
                    projectile.color = Color("f7d580")
                    projectile.position = start + Vector2(0, -24)
                    projectile.rotation = (aim - start).angle()
                    add_child(projectile)
                    var flight := create_tween()
                    flight.tween_property(projectile, "position", aim + Vector2(0, -20), duration)
                    await flight.finished
                    projectile.queue_free()
                else:
                    var tween := create_tween()
                    tween.tween_property(actor, "position", start.lerp(aim, 0.35), duration * 0.5)
                    tween.tween_property(actor, "position", start, duration * 0.5)
                    await tween.finished
        "obstacle_damage":
            if event.has("cell"):
                var left := int(event.get("remaining", 0))
                _obstacle_hp[Vector2i(int(event.cell[0]), int(event.cell[1]))] = left
                queue_redraw()
                await float_at(cell_point(event.cell), "−%d%s" % [int(event.damage), "\nfelled" if left <= 0 else ""], Color("ffd9a0"), duration * 3)
        "defend":
            if actor:
                var chips: Array = [{"code": "D+", "sign": 1}]
                for code in actor.get_node("Effects").get_meta("codes", []):
                    if code != "D+": chips.append({"code": code, "sign": 1 if str(code).ends_with("+") else (-1 if str(code).ends_with("−") else 0)})
                _set_chips(actor, chips)
                await float_text(actor, "DEFEND", Color("b9e0cc"), duration)
        "ability":
            # Any ability: its name over the user, and a thread to the hex or stack it is used on.
            if actor:
                var aim: Vector2 = target.position if target else (cell_point(event.cell) if event.has("cell") else actor.position)
                float_text(actor, str(event.get("ability_name", "")).to_upper() + ("" if event.get("success", true) else "\nFAILS"), Color("d9b4ed"), duration * 4)
                if aim.distance_to(actor.position) > 1.0:
                    var thread := Line2D.new()
                    thread.width = 2.5
                    thread.default_color = Color("c299dd")
                    thread.points = PackedVector2Array([actor.position + Vector2(0, -24), aim + Vector2(0, -24)])
                    add_child(thread)
                    var fade := create_tween()
                    fade.tween_property(thread, "modulate:a", 0.0, duration * 2)
                    await fade.finished
                    thread.queue_free()
                else:
                    await get_tree().create_timer(duration).timeout
        "status":
            if actor:
                # Until the next sync says what it changes: a chip with the effect's initials.
                var title := str(event.get("ability_name", "?"))
                var chips: Array = []
                for code in actor.get_node("Effects").get_meta("codes", []): chips.append({"code": code, "sign": 1 if str(code).ends_with("+") else (-1 if str(code).ends_with("−") else 0)})
                chips.append({"code": title.substr(0, 1).to_upper() + title.substr(1, 1).to_lower(), "sign": 0})
                _set_chips(actor, chips)
                await float_text(actor, title, Color("d9b4ed"), duration * 2)
        "shove":
            # Thrown back or dragged closer: the stack slides along the engine's path.
            if actor:
                float_text(actor, "PULLED" if event.get("pull", false) else "PUSHED", Color("d9b4ed"), duration * 3)
                for cell in event.get("path", []):
                    var slide := create_tween()
                    slide.tween_property(actor, "position", cell_point(cell), 0.1 * speed)
                    await slide.finished
                if event.get("stopped_short", false): float_text(actor, "STOPPED", Color("ffb08a"), duration * 3)
        "obstacle_placed":
            if event.has("cell"):
                _raised.append({"cell": event.cell, "kind": str(event.get("kind", "tree")), "fieldwork": false})
                queue_redraw()
                await float_at(cell_point(event.cell), str(event.get("kind", "")).capitalize(), Color("ffd9a0"), duration * 2)
        "obstacle_cleared":
            if event.has("cell"):
                _removed[Vector2i(int(event.cell[0]), int(event.cell[1]))] = true
                queue_redraw()
                await float_at(cell_point(event.cell), "cleared", Color("ffd9a0"), duration * 2)
        "bitten":
            # `unit` is the stack that was bitten, `target` the biter.
            if actor:
                actor.get_node("Bitten").visible = true
                await float_text(actor, "BITTEN", MAD_COLOR, duration * 3)
        "madness":
            if actor:
                actor.get_node("Mad").visible = true
                actor.modulate = Color(1.8, 0.6, 1.6)
                var tween := create_tween()
                tween.tween_property(actor, "modulate", Color.WHITE, duration * 2)
                float_text(actor, "GONE MAD!", MAD_COLOR, duration * 4)
                await tween.finished
        _:
            await get_tree().process_frame

# ── Spells ────────────────────────────────────────────────────────────────────

## How many spell animations have played on this board (the smoke counts them).
var spells_played := 0
## True while a spell's stars are falling or bursting.
var spell_playing := false

## A commander's spell ("spell" event): for "all_enemies" damage, a shooting
## star (with two small ones beside it) falls diagonally from above the field
## onto every stack it hits, bursts in sparkles, the field flashes and shakes,
## and each stack shows its loss once. About 1.2 to 1.8 seconds at speed 1.
func animate_spell(event: Dictionary, speed: float) -> void:
    var hits: Array = event.get("hits", [])
    spell_playing = true
    var layer := Control.new()   # clips the stars to the field: they come in over its top edge
    layer.name = "SpellLayer"
    layer.z_index = 20
    layer.clip_contents = true
    layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.size = size
    add_child(layer)
    var fall := 0.55 * speed
    var stagger := minf(0.12, 0.6 / maxf(1.0, float(hits.size()))) * speed
    var flash := ColorRect.new()
    flash.name = "SpellFlash"
    flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    flash.size = size
    flash.color = Color(0.75, 0.85, 1.0, 0.0)
    layer.add_child(flash)
    var dim := create_tween()
    dim.tween_property(flash, "color:a", 0.18, 0.2 * speed)   # the night sky darkens a little as the stars come
    for index in hits.size():
        var hit: Dictionary = hits[index]
        _drop_star(layer, hit, index * stagger, fall, speed)
    var last := (maxi(0, hits.size() - 1)) * stagger + fall
    await get_tree().create_timer(maxf(0.01, last)).timeout
    # The impacts: a bright flash and a short shake of the whole field.
    flash.color = Color(1.0, 0.97, 0.85, 0.5)
    var fade := create_tween()
    fade.tween_property(flash, "color:a", 0.0, 0.35 * speed)
    var home := position
    var shake := create_tween()
    for step in 6:
        var push := Vector2(randf_range(-6, 6), randf_range(-5, 5)) * (1.0 - step / 6.0)
        shake.tween_property(self, "position", home + push, 0.04 * speed)
    shake.tween_property(self, "position", home, 0.04 * speed)
    await get_tree().create_timer(maxf(0.01, 0.6 * speed)).timeout
    position = home
    layer.queue_free()
    spell_playing = false
    spells_played += 1

## One shooting star (and two little ones) onto `hit.cell`, starting after `delay`.
func _drop_star(layer: Control, hit: Dictionary, delay: float, fall: float, speed: float) -> void:
    if delay > 0.0: await get_tree().create_timer(delay).timeout
    if not is_instance_valid(layer): return
    var aim: Vector2 = cell_point(hit.get("cell", [0, 0])) + Vector2(0, -20)
    var actor: Node2D = actors.get(str(hit.get("unit", "")))
    if actor: aim = actor.position + Vector2(0, -20)
    var start := Vector2(aim.x - 0.55 * (aim.y + 90.0), -90.0)   # from above the field, falling right and down
    for extra in [[Vector2(-26, 18), 0.55, 0.08], [Vector2(22, 10), 0.45, 0.16]]:
        _star(layer, start + extra[0], aim + extra[0] * 0.8, fall + extra[2] * speed, float(extra[1]), false)
    await _star(layer, start, aim, fall, 1.0, true)
    if not is_instance_valid(layer): return
    _burst(layer, aim, speed)
    if actor:
        var hp := maxi(0, int(actor.get_meta("hp", 0)) - int(hit.get("damage", 0)))
        actor.set_meta("hp", hp)
        var unit_hp := maxi(1, int(actor.get_meta("unit_hp", 1)))
        actor.get_node("Count").text = _badge(actor.get_meta("companion", false), hp, unit_hp, ceili(float(hp) / float(unit_hp)))
        actor.modulate = Color(1.9, 1.8, 1.2)
        create_tween().tween_property(actor, "modulate", Color.WHITE, 0.3 * speed)
    var kills := int(hit.get("kills", 0))
    var lost := ""
    if actor and actor.get_meta("companion", false): lost = "\nfalder" if hit.get("died", false) else ""
    elif kills > 0: lost = "\n%d ud" % kills
    float_at(aim + Vector2(0, 20), "−%d%s" % [int(hit.get("damage", 0)), lost], Color("fff1a8"), 0.9 * speed)

## A five-pointed star with a glowing tail, from `from` to `to` in `seconds`.
func _star(layer: Control, from: Vector2, to: Vector2, seconds: float, scale_by: float, bright: bool) -> void:
    var star := Node2D.new()
    star.position = from
    layer.add_child(star)
    var glow := CanvasItemMaterial.new()
    glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    var tail := Line2D.new()
    tail.name = "Tail"
    tail.width = 10.0 * scale_by
    var taper := Curve.new()
    taper.add_point(Vector2(0, 0))
    taper.add_point(Vector2(1, 1))
    tail.width_curve = taper
    var gradient := Gradient.new()
    gradient.set_color(0, Color(0.55, 0.7, 1.0, 0.0))
    gradient.set_color(1, Color(1.0, 0.95, 0.7, 0.9))
    tail.gradient = gradient
    tail.material = glow
    tail.begin_cap_mode = Line2D.LINE_CAP_ROUND
    tail.end_cap_mode = Line2D.LINE_CAP_ROUND
    var back := (from - to).normalized() * 70.0 * scale_by
    tail.points = PackedVector2Array([back, Vector2.ZERO])
    star.add_child(tail)
    var halo := Polygon2D.new()
    halo.polygon = _star_points(13.0 * scale_by, 6.0 * scale_by)
    halo.color = Color(1.0, 0.85, 0.4, 0.45)
    halo.material = glow
    star.add_child(halo)
    var core := Polygon2D.new()
    core.name = "Star"
    core.polygon = _star_points(8.0 * scale_by, 3.4 * scale_by)
    core.color = Color("fffbe6") if bright else Color("ffe9a0")
    star.add_child(core)
    var tween := create_tween().set_parallel()
    tween.tween_property(star, "position", to, maxf(0.01, seconds)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
    tween.tween_property(core, "rotation", TAU, maxf(0.01, seconds))
    await tween.finished
    if is_instance_valid(star): star.queue_free()

static func _star_points(outer: float, inner: float) -> PackedVector2Array:
    var points := PackedVector2Array()
    for corner in 10:
        var angle := -PI / 2.0 + corner * PI / 5.0
        var radius := outer if corner % 2 == 0 else inner
        points.append(Vector2(cos(angle), sin(angle)) * radius)
    return points

## Sparkles and a ring where a star lands.
func _burst(layer: Control, at: Vector2, speed: float) -> void:
    var sparks := CPUParticles2D.new()
    sparks.name = "Sparkles"
    sparks.position = at
    sparks.one_shot = true
    sparks.explosiveness = 1.0
    sparks.amount = 26
    sparks.lifetime = maxf(0.05, 0.6 * speed)
    sparks.direction = Vector2(0, -1)
    sparks.spread = 180.0
    sparks.initial_velocity_min = 60.0
    sparks.initial_velocity_max = 150.0
    sparks.gravity = Vector2(0, 160)
    sparks.scale_amount_min = 2.0
    sparks.scale_amount_max = 4.0
    var colours := Gradient.new()
    colours.set_color(0, Color("fffbe6"))
    colours.set_color(1, Color(0.6, 0.8, 1.0, 0.0))
    sparks.color_ramp = colours
    var glow := CanvasItemMaterial.new()
    glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    sparks.material = glow
    layer.add_child(sparks)
    sparks.emitting = true
    var ring := Line2D.new()
    ring.name = "Ring"
    ring.width = 3.0
    ring.default_color = Color(1.0, 0.92, 0.6, 0.9)
    ring.material = glow
    var circle := PackedVector2Array()
    for corner in 25: circle.append(Vector2(cos(corner * TAU / 24.0) * 14.0, sin(corner * TAU / 24.0) * 8.0))
    ring.points = circle
    ring.position = at + Vector2(0, 18)
    layer.add_child(ring)
    var grow := create_tween().set_parallel()
    grow.tween_property(ring, "scale", Vector2.ONE * 3.0, maxf(0.01, 0.45 * speed))
    grow.tween_property(ring, "modulate:a", 0.0, maxf(0.01, 0.45 * speed))
