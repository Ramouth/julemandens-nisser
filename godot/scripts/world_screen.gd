extends Control
## The realm (M): a picture of the King's old realm, not a list. His empty seat
## (the Walled Nation) in the centre, ringed by walls; the four realms around it,
## each in its land's colour and texture; each realm's piece of the regalia as a
## small pixel icon where the engine's ledger says it is.
##
## Everything named comes from the bridge (world_info, the snapshot's lore and
## the campaign position); nothing about realms or pieces is written here except
## how a land looks and where on the picture it lies.
##
## What the player has learned decides what is drawn:
##   realm names    the player's own realm (the campaign's first chapter) and
##                  every realm whose id is a chapter the campaign has reached
##                  (chapters are played in order: the first up to the current).
##                  The seat is named once "The Four Gifts" has been read.
##                  Unknown lands are drawn faint and unlabelled.
##   pieces         before "The Four Gifts": only the own realm's piece (the
##                  hero has seen it from the start). After: every piece.
##   held_by        a realm id: the icon in that realm. "hero": on the carried
##                  tray at the bottom. "lost": a question mark in its first
##                  holder's realm. Anything else ("red_banner"): a pennant on
##                  the road east, named ("Red Banner").
##   history        after "The Four Gifts", a caption of at most two lines,
##                  paged with "Read on".
signal finished(result: Dictionary)

## The codex entry that tells the player about the four gifts.
const GIFTS_LORE := "The Four Gifts"
const PIXEL := 8          # one land "pixel" on the picture
const ICON_PIXEL := 4     # one pixel of a regalia icon
const MAP_SIZE := Vector2(1200, 556)
const BG := Color("191610")
const PAPER := Color("f3dfb0")
const MUTED := Color("c8b08a")
const DIM := Color("8a7a62")
const GOLD := Color("d5b578")
const OUTLINE := Color("1a120c")

## Where each kind of land lies (the odyssey runs west to east) and its look.
const PLACES := {"lush": Vector2(-0.31, 0.0), "ice": Vector2(0.0, -0.34), "below": Vector2(0.0, 0.34),
    "desert": Vector2(0.31, 0.0), "seat": Vector2.ZERO}
const SPARE_PLACES := [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]
## Land palettes: base, light, dark, accent.
const LANDS := {
    "lush": [Color("4a7a3a"), Color("6a9a48"), Color("2e5230"), Color("1e3a22")],
    "ice": [Color("b8ccd8"), Color("e4eef2"), Color("8aa4b8"), Color("5e7e98")],
    "below": [Color("3a2e40"), Color("4a3c50"), Color("1c1420"), Color("b0502a")],
    "desert": [Color("c89c5c"), Color("e0bc7c"), Color("a07440"), Color("80582e")],
    "seat": [Color("8a8272"), Color("aaa290"), Color("4a4438"), Color("2e2a24")],
}
const OTHER_LAND := [Color("6a6458"), Color("847c6c"), Color("4a453c"), Color("35312a")]

## Regalia icons, 11 pixels wide, outlined automatically. g gold, m metal,
## h highlight, r red, w leather. Keyed by piece id; an unknown piece is a gem.
## Art ("icon.regalia.<id>" in art.json) replaces a drawing when it exists.
const ICONS := {
    "sword": ["     h     ", "    hmm    ", "    hmm    ", "    hmm    ", "    hmm    ", "    hmm    ",
        "    hmm    ", "  ggggrgg  ", "     w     ", "     w     ", "     g     "],
    "shield": ["mmmmmmmmmmm", "mhhmmgmmmmm", "mhmmmgmmmmm", "ggggggggggg", "mmmmmgmmmmm", "mmmmmgmmmmm",
        " mmmmgmmmm ", " mmmmgmmmm ", "  mmmgmmm  ", "   mmgmm   ", "    mgm    ", "     m     "],
    "armour": [" mm     mm ", "mhmm   mmhm", "mhmmmmmmmmm", "mmmmmmmmmmm", " mmmmgmmmm ", " mhmmgmmmm ",
        " mmmmgmmmm ", " mmmmgmmmm ", " ggggggggg ", " mmmmmmmmm "],
    "crown": ["g    g    g", "gg  ggg  gg", "ggg ggg ggg", "ggggggggggg", "ggrgggrgggr", "ggggggggggg",
        "hhhhhhhhhhh"],
}
const GEM := ["    g    ", "   ggg   ", "  gghgg  ", " gghhhgg ", "  ggggg  ", "   ggg   ", "    g    "]
const QUESTION := [" hhhhh ", "hh   hh", "     hh", "   hhh ", "   hh  ", "       ", "   hh  ", "   hh  "]
const ICON_COLOURS := {"g": Color("d8b04a"), "m": Color("9aa0a8"), "h": Color("e8ecee"), "r": Color("b8302a"),
    "w": Color("6a4428")}

var host: Node   # desert.gd: adventure (the bridge), state, campaign, game_root
var world: Dictionary = {}
## What refresh() put on the picture, for tests: one entry per realm drawn
## {id, name, land, known, labelled, centre}.
var drawn_realms: Array = []
## piece id → where it is drawn: "realm:<id>", "carried", "road:<holder>", "lost:<realm id>".
var marked_pieces: Dictionary = {}
var gifts_known := false
var history_page := 0

var _frame: Control
var _map: Control
var _labels: Control
var _subtitle: Label
var _caption: Label
var _read_on: Button
var _tray_label: Label
var _hint: Label
var _carried: Array = []        # regalia entries on the tray
var _on_road: Array = []        # [{piece, holder}]
var _placed: Array = []         # [{piece, realm, lost}]
var _own_realm := ""
var _here_realm := ""

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if host.has_node("HUD/Layout"): theme = host.get_node("HUD/Layout").theme
    var background := ColorRect.new()
    background.color = BG
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)
    _frame = Control.new()
    _frame.size = Vector2(1280, 800)
    add_child(_frame)
    _panel(Rect2(30, 22, 1220, 756), Color("1f1a12"), Color("6b5230"))
    _put(_label("THE REALM   ·   M", 12, Color("ad854a")), Vector2(56, 36))
    _subtitle = _label("", 24, PAPER)
    _subtitle.name = "Subtitle"
    _put(_subtitle, Vector2(56, 54))
    var done := Button.new()
    done.name = "Done"
    done.text = "Return to the map   Esc"
    done.position = Vector2(990, 40)
    done.size = Vector2(236, 40)
    done.pressed.connect(close)
    _frame.add_child(done)
    _map = Control.new()
    _map.name = "Picture"
    _map.position = Vector2(40, 98)
    _map.size = MAP_SIZE
    _map.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _map.draw.connect(_draw_picture)
    _frame.add_child(_map)
    _labels = Control.new()
    _labels.position = _map.position
    _labels.size = MAP_SIZE
    _labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _frame.add_child(_labels)
    _caption = _label("", 15, MUTED)
    _caption.name = "History"
    _caption.position = Vector2(56, 664)
    _caption.size = Vector2(640, 44)
    _caption.custom_minimum_size = Vector2(640, 0)
    _frame.add_child(_caption)
    _read_on = Button.new()
    _read_on.name = "ReadOn"
    _read_on.text = "Read on  ›"
    _read_on.position = Vector2(56, 720)
    _read_on.size = Vector2(140, 34)
    _read_on.pressed.connect(read_on)
    _frame.add_child(_read_on)
    _hint = _label("", 13, DIM)
    _hint.name = "Hint"
    _hint.position = Vector2(56, 680)
    _hint.size = Vector2(640, 60)
    _hint.custom_minimum_size = Vector2(640, 0)
    _frame.add_child(_hint)
    _tray_label = _label("", 12, Color("ad854a"))
    _tray_label.name = "Carried"
    _tray_label.position = Vector2(736, 664)
    _tray_label.size = Vector2(480, 20)
    _frame.add_child(_tray_label)
    get_viewport().size_changed.connect(_resize)
    _resize()
    refresh()

func _resize() -> void:
    var viewport := get_viewport_rect().size
    _frame.scale = Vector2.ONE * minf(viewport.x / 1280.0, viewport.y / 800.0)
    _frame.position = (viewport - _frame.size * _frame.scale) / 2.0

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_M]:
        get_viewport().set_input_as_handled()
        close()

func close() -> void:
    finished.emit({})

## Reads the world, the ledger and what has been learned, and redraws.
func refresh() -> void:
    for child in _labels.get_children():
        _labels.remove_child(child)
        child.queue_free()
    drawn_realms.clear()
    marked_pieces.clear()
    _carried.clear()
    _on_road.clear()
    _placed.clear()
    world = {}
    var bridge: Object = host.get("adventure")
    if bridge == null or not bridge.has_method("world_info"):
        _subtitle.text = "The realm cannot be drawn: this build's native rules have no world_info. Rebuild them."
        _map.queue_redraw()
        return
    var reply: Variant = JSON.parse_string(bridge.world_info())
    if not reply is Dictionary or not reply.get("ok", false):
        _subtitle.text = "No map of the realm yet: %s" % str(reply.get("error", "the world is not defined") if reply is Dictionary else "unreadable reply")
        _map.queue_redraw()
        return
    world = reply
    var lore: Array = host.state.get("lore", []) if host.get("state") is Dictionary else []
    gifts_known = lore.any(func(entry): return entry is Dictionary and str(entry.get("title", "")) == GIFTS_LORE)
    var reached := _reached_realms()
    var realms: Array = world.get("realms", [])
    var ids := realms.map(func(r): return str(r.id))
    _own_realm = str(reached[0]) if not reached.is_empty() else (str(ids[0]) if not ids.is_empty() else "")
    _here_realm = str(reached[-1]) if not reached.is_empty() else _own_realm
    if not (_own_realm in reached): reached.append(_own_realm)
    var spare := 0
    for realm in realms:
        var land := str(realm.get("land", ""))
        var place: Vector2
        if PLACES.has(land): place = PLACES[land]
        else:
            place = SPARE_PLACES[spare % SPARE_PLACES.size()]
            spare += 1
        var is_seat := str(realm.id) == str(world.get("king", {}).get("seat", ""))
        var known := str(realm.id) in reached or (is_seat and gifts_known)
        drawn_realms.append({"id": str(realm.id), "name": str(realm.name), "land": land, "known": known,
            "labelled": known, "seat": is_seat, "place": place, "centre": MAP_SIZE * 0.5 + place * MAP_SIZE})
    # The pieces the player knows of, and where the ledger puts them.
    var own_piece := ""
    for realm in realms:
        if str(realm.id) == _own_realm: own_piece = str(realm.get("piece", ""))
    for piece in world.get("regalia", []):
        if not gifts_known and str(piece.id) != own_piece: continue
        var held := str(piece.get("held_by", piece.get("holder", "")))
        if held == "hero":
            _carried.append(piece)
            marked_pieces[str(piece.id)] = "carried"
        elif held == "lost":
            _placed.append({"piece": piece, "realm": str(piece.get("holder", "")), "lost": true})
            marked_pieces[str(piece.id)] = "lost:" + str(piece.get("holder", ""))
        elif held in ids:
            _placed.append({"piece": piece, "realm": held, "lost": false})
            marked_pieces[str(piece.id)] = "realm:" + held
        else:
            _on_road.append({"piece": piece, "holder": held})
            marked_pieces[str(piece.id)] = "road:" + held
    _write_words()
    _map.queue_redraw()

## The realms the campaign has reached, in order: realm ids that are chapter
## ids from the first chapter up to the current one.
func _reached_realms() -> Array:
    var current := ""
    var campaign: Object = host.get("campaign")
    if campaign != null and campaign.has_method("campaign_current"):
        var reply: Variant = JSON.parse_string(campaign.campaign_current())
        if reply is Dictionary and reply.get("campaign", {}).get("chapter") is Dictionary:
            current = str(reply.campaign.chapter.get("id", ""))
    var chapters: Array = []
    var root: Object = host.get("game_root")
    if is_instance_valid(root) and root.has_method("chapter_ids"): chapters = root.chapter_ids()
    var reached: Array = []
    for id in chapters:
        reached.append(str(id))
        if str(id) == current: break
    if reached.is_empty() and not current.is_empty(): reached.append(current)
    var realm_ids: Array = world.get("realms", []).map(func(r): return str(r.id))
    return reached.filter(func(id): return id in realm_ids)

func _realm(id: String) -> Dictionary:
    for realm in drawn_realms:
        if realm.id == id: return realm
    return {}

func _write_words() -> void:
    var own: Dictionary = _realm(_own_realm)
    var seat: Dictionary = {}
    for realm in drawn_realms:
        if realm.seat: seat = realm
    if gifts_known:
        _subtitle.text = "%s's empty seat, and the realms he gave away" % str(world.get("king", {}).get("title", "The King")).capitalize()
    else:
        _subtitle.text = "What you know of the lands around %s" % str(own.get("name", "your home"))
    for realm in drawn_realms:
        if not realm.labelled: continue
        var radius := _radius(realm)
        var name := _label(str(realm.name).to_upper(), 12 if realm.seat else 15, PAPER if not realm.seat else Color("e8dcc0"))
        name.name = "Realm_" + str(realm.id)
        name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        name.autowrap_mode = TextServer.AUTOWRAP_OFF
        name.size = Vector2(260, 22)
        # Under each realm; the seat's name inside its court, below the throne.
        name.position = realm.centre + (Vector2(-130, 30) if realm.seat else Vector2(-130, radius.y + 6))
        name.add_theme_color_override("font_outline_color", OUTLINE)
        name.add_theme_constant_override("outline_size", 4)
        _labels.add_child(name)
        if realm.id == _here_realm:
            var here := _label("YOU ARE HERE", 11, GOLD)
            here.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            here.size = Vector2(260, 16)
            here.position = realm.centre + Vector2(-130, radius.y + 28)
            here.add_theme_color_override("font_outline_color", OUTLINE)
            here.add_theme_constant_override("outline_size", 4)
            _labels.add_child(here)
    if gifts_known:
        for entry in _placed:
            var realm: Dictionary = _realm(entry.realm)
            if realm.is_empty(): continue
            var words := _label("Lost" if entry.lost else str(entry.piece.name), 12, GOLD)
            words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            words.size = Vector2(200, 16)
            words.position = _piece_spot(realm) + Vector2(-100, 30)
            words.add_theme_color_override("font_outline_color", OUTLINE)
            words.add_theme_constant_override("outline_size", 4)
            _labels.add_child(words)
    for i in _on_road.size():
        var at := _road_spot(i)
        var words := _label(prettify(str(_on_road[i].holder)), 13, Color("e8c8a0"))
        words.name = "Holder_" + str(_on_road[i].holder)
        words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        words.size = Vector2(180, 18)
        words.position = at + Vector2(-90, 18)
        words.add_theme_color_override("font_outline_color", OUTLINE)
        words.add_theme_constant_override("outline_size", 4)
        _labels.add_child(words)
    # The tray: what the hero carries. The count of all pieces only once the
    # player knows how many there are.
    var total: int = world.get("regalia", []).size()
    var carried := int(world.get("carried", _carried.size()))
    _tray_label.visible = gifts_known or not _carried.is_empty()
    _tray_label.text = ("CARRIED   ·   %d of %d" % [carried, total]) if gifts_known else ("CARRIED   ·   %d" % carried)
    # The history: two lines at a time, once the gifts are known.
    var history: Array = world.get("history", [])
    _caption.visible = gifts_known and not history.is_empty()
    _read_on.visible = _caption.visible and history.size() > 2
    _hint.visible = not _caption.visible
    if _caption.visible:
        history_page = clampi(history_page, 0, (history.size() - 1) / 2)
        var lines := history.slice(history_page * 2, history_page * 2 + 2)
        _caption.text = "\n".join(lines.map(func(l): return str(l)))
        _read_on.text = "Read on  ›" if (history_page + 1) * 2 < history.size() else "From the start  ‹"
    else:
        _hint.text = "Lands you have not reached are drawn faint. What you learn on the road will fill this picture in."

## Pages the history caption on by two lines (back to the start after the last).
func read_on() -> void:
    var history: Array = world.get("history", [])
    if history.is_empty(): return
    history_page = 0 if (history_page + 1) * 2 >= history.size() else history_page + 1
    _relabel()

func _relabel() -> void:
    for child in _labels.get_children():
        _labels.remove_child(child)
        child.queue_free()
    _write_words()

## "red_banner" → "Red Banner".
static func prettify(holder: String) -> String:
    return " ".join(Array(holder.replace("-", "_").split("_", false)).map(func(word): return str(word).capitalize()))

# ── Drawing ───────────────────────────────────────────────────────────────────

func _radius(realm: Dictionary) -> Vector2:
    if realm.seat: return Vector2(96, 96)
    return Vector2(190, 96) if absf(realm.place.y) > absf(realm.place.x) else Vector2(170, 118)

func _piece_spot(realm: Dictionary) -> Vector2:
    return realm.centre + (Vector2(0, -2) if realm.seat else Vector2(0, -18))

## Points along the road east (west realm → seat → east realm), for holders
## that are no realm.
func _road() -> PackedVector2Array:
    var west := Vector2(MAP_SIZE.x * 0.5 + PLACES.lush.x * MAP_SIZE.x, MAP_SIZE.y * 0.5)
    var east := Vector2(MAP_SIZE.x * 0.5 + PLACES.desert.x * MAP_SIZE.x, MAP_SIZE.y * 0.5)
    return PackedVector2Array([west, east])

func _road_spot(i: int) -> Vector2:
    var road := _road()
    # East of the walls first (on the way east), then between the west and the walls.
    var t: float = [0.71, 0.29, 0.79, 0.21][i % 4]
    return road[0].lerp(road[1], t) + Vector2(-14, -2 + 34 * (i / 4))

func _draw_picture() -> void:
    if world.is_empty(): return
    # The road east under everything: the odyssey's way.
    var road := _road()
    var road_known := drawn_realms.any(func(r): return r.known and not r.seat)
    var step := 0.0
    while step <= 1.0:
        var at := road[0].lerp(road[1], step)
        _map.draw_rect(Rect2(_snap(at) - Vector2(3, 3), Vector2(6, 6)), Color("7a5e3a") if road_known else Color("3a3024"))
        step += 0.022
    for realm in drawn_realms:
        if not realm.seat: _draw_land(realm)
    for realm in drawn_realms:
        if realm.seat: _draw_seat(realm)
    # Pieces in realms, lost pieces, pieces on the road.
    for entry in _placed:
        var realm: Dictionary = _realm(entry.realm)
        if realm.is_empty(): continue
        var spot := _piece_spot(realm)
        _draw_plinth(spot)
        if entry.lost: _draw_bitmap(QUESTION, spot, ICON_PIXEL, 1.0)
        else: _draw_piece(str(entry.piece.id), spot, 1.0)
    for i in _on_road.size():
        var at := _road_spot(i)
        _draw_pennant(at)
        _draw_piece(str(_on_road[i].piece.id), at + Vector2(26, -6), 0.75)
    # The carried tray.
    if _tray_label.visible:
        var total: int = world.get("regalia", []).size()
        var slots: int = total if gifts_known else _carried.size()
        var origin := Vector2(736 - 40, 690 - 98)
        for i in slots:
            var rect := Rect2(origin + Vector2(i * 64, 0), Vector2(56, 56))
            _map.draw_rect(rect, Color("2a2218"))
            _map.draw_rect(rect, Color("6b5230"), false, 2)
            if i < _carried.size(): _draw_piece(str(_carried[i].id), rect.get_center(), 1.0)

func _snap(at: Vector2) -> Vector2:
    return Vector2(floorf(at.x / 2) * 2, floorf(at.y / 2) * 2)

static func _hash(x: int, y: int) -> int:
    var n := (x * 374761393 + y * 668265263) & 0x7fffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
    return (n ^ (n >> 16)) % 1000

func _palette(land: String) -> Array:
    return LANDS.get(land, OTHER_LAND)

func _shade(colour: Color, known: bool) -> Color:
    return colour if known else BG.lerp(colour, 0.28)

## One realm: a ragged blob of land pixels in its palette and pattern, dark-edged.
func _draw_land(realm: Dictionary) -> void:
    var radius := _radius(realm)
    var palette := _palette(realm.land)
    var centre: Vector2 = realm.centre
    var cells := {}
    var gx0 := int(floor((centre.x - radius.x - PIXEL) / PIXEL))
    var gx1 := int(ceil((centre.x + radius.x + PIXEL) / PIXEL))
    var gy0 := int(floor((centre.y - radius.y - PIXEL) / PIXEL))
    var gy1 := int(ceil((centre.y + radius.y + PIXEL) / PIXEL))
    for gx in range(gx0, gx1 + 1):
        for gy in range(gy0, gy1 + 1):
            var p := Vector2(gx * PIXEL + PIXEL * 0.5, gy * PIXEL + PIXEL * 0.5)
            var d := ((p.x - centre.x) / radius.x) ** 2 + ((p.y - centre.y) / radius.y) ** 2
            var ragged := 1.0 + (float(_hash(gx >> 1, gy >> 1)) / 1000.0 - 0.5) * 0.22
            if d <= ragged: cells[Vector2i(gx, gy)] = d
    for cell: Vector2i in cells:
        var d: float = cells[cell]
        var edge := false
        for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            if not cells.has(cell + n): edge = true
        var colour: Color = OUTLINE if edge else _land_colour(realm.land, palette, cell, d)
        _map.draw_rect(Rect2(cell.x * PIXEL, cell.y * PIXEL, PIXEL, PIXEL), _shade(colour, realm.known))

func _land_colour(land: String, palette: Array, cell: Vector2i, d: float) -> Color:
    var h := _hash(cell.x, cell.y)
    match land:
        "lush":   # meadow with copses of dark trees
            if _hash(cell.x / 3, cell.y / 3) < 260 and h < 620: return palette[3] if h < 300 else palette[2]
            return palette[1] if h < 260 else palette[0]
        "ice":    # pale fields with long cracks
            if posmod(cell.x + cell.y * 2, 9) == 0 and h < 700: return palette[3]
            return palette[1] if h < 300 else (palette[2] if h > 900 else palette[0])
        "below":  # sunken: darker towards the pit, a few embers
            if h < 22 and d > 0.25: return palette[3]
            if d < 0.3: return Color("0e0a10")
            if d < 0.62: return palette[2]
            return palette[1] if h < 200 else palette[0]
        "desert": # dune ridges
            if posmod(cell.y + int(round(sin(cell.x * 0.45) * 2.0)), 5) == 0: return palette[2]
            if posmod(cell.y + int(round(sin(cell.x * 0.45) * 2.0)), 5) == 1: return palette[1]
            return palette[3] if h < 40 else palette[0]
    return palette[1] if h < 250 else palette[0]

## The seat: a round wall with crenels, a paved court, an empty throne, and
## once the gifts are known, the King's red hand above it.
func _draw_seat(realm: Dictionary) -> void:
    var palette := _palette("seat")
    var centre: Vector2 = realm.centre
    var radius := _radius(realm).x
    var gx0 := int(floor((centre.x - radius - PIXEL * 2) / PIXEL))
    var gx1 := int(ceil((centre.x + radius + PIXEL * 2) / PIXEL))
    var gy0 := int(floor((centre.y - radius - PIXEL * 2) / PIXEL))
    var gy1 := int(ceil((centre.y + radius + PIXEL * 2) / PIXEL))
    for gx in range(gx0, gx1 + 1):
        for gy in range(gy0, gy1 + 1):
            var p := Vector2(gx * PIXEL + PIXEL * 0.5, gy * PIXEL + PIXEL * 0.5)
            var d := p.distance_to(centre) / radius
            var colour := Color.TRANSPARENT
            var angle := atan2(p.y - centre.y, p.x - centre.x)
            var crenel := posmod(int(round(angle / TAU * 36.0)), 2) == 0
            if d > 1.08: continue
            elif d > 1.0: colour = palette[1] if crenel else Color.TRANSPARENT
            elif d > 0.97: colour = OUTLINE
            elif d > 0.80: colour = palette[1] if posmod(gx + gy, 3) == 0 else palette[0]
            elif d > 0.76: colour = palette[2]
            elif d > 0.72: colour = OUTLINE
            else: colour = palette[3] if posmod(gx + gy, 2) == 0 else Color("37322a")
            if colour.a > 0.0:
                _map.draw_rect(Rect2(gx * PIXEL, gy * PIXEL, PIXEL, PIXEL), _shade(colour, realm.known))
    # Four gates, one towards each realm.
    for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        var gate: Vector2 = _snap(centre + dir * radius * 0.88)
        _map.draw_rect(Rect2(gate - Vector2(8, 8), Vector2(16, 16)), _shade(OUTLINE, realm.known))
    # The empty throne.
    var throne := [" www ", " wgw ", " www ", "wwwww", "w   w"]
    _draw_bitmap(throne, centre + Vector2(0, 12), 4, 1.0 if realm.known else 0.35, {"w": Color("5a4430"), "g": Color("8a6a3a")})
    if gifts_known:
        var hand := [" r r r ", " r r r r", " rrrrrr", "rrrrrr ", " rrrrr ", "  rrr  "]
        _draw_bitmap(hand, centre + Vector2(0, -30), 3, 1.0)

func _draw_plinth(at: Vector2) -> void:
    _map.draw_rect(Rect2(_snap(at) + Vector2(-26, 20), Vector2(52, 6)), Color(0, 0, 0, 0.45))

func _draw_pennant(at: Vector2) -> void:
    var base := _snap(at)
    _map.draw_rect(Rect2(base + Vector2(-2, -26), Vector2(4, 30)), Color("4a3422"))
    _draw_bitmap(["rrrrr", "rrrr ", "rrr  ", "rr   "], base + Vector2(10, -20), 3, 1.0, {"r": Color("9a3226")})

func _draw_piece(id: String, at: Vector2, alpha: float) -> void:
    var art_id := "icon.regalia." + id
    if Art.has_art(art_id):
        var texture := Art.texture(art_id)
        var size := Vector2(44, 44)
        _map.draw_texture_rect(texture, Rect2(_snap(at) - size * 0.5, size), false, Color(1, 1, 1, alpha))
        return
    _draw_bitmap(ICONS.get(id, GEM), at, ICON_PIXEL, alpha)

## A row-string pixel drawing centred on `at`, with a 1-pixel dark outline.
func _draw_bitmap(rows: Array, at: Vector2, pixel: int, alpha: float, colours: Dictionary = ICON_COLOURS) -> void:
    var height := rows.size()
    var width := 0
    for row in rows: width = maxi(width, str(row).length())
    var origin := _snap(at) - Vector2(width, height) * pixel * 0.5
    var filled := func(x: int, y: int) -> bool:
        return y >= 0 and y < height and x >= 0 and x < str(rows[y]).length() and str(rows[y])[x] != " "
    var outline := Color(OUTLINE, alpha)
    for y in range(-1, height + 1):
        for x in range(-1, width + 1):
            if filled.call(x, y): continue
            if filled.call(x + 1, y) or filled.call(x - 1, y) or filled.call(x, y + 1) or filled.call(x, y - 1):
                _map.draw_rect(Rect2(origin + Vector2(x, y) * pixel, Vector2(pixel, pixel)), outline)
    for y in height:
        var row := str(rows[y])
        for x in row.length():
            if row[x] == " ": continue
            var colour: Color = colours.get(row[x], Color("e8ecee"))
            _map.draw_rect(Rect2(origin + Vector2(x, y) * pixel, Vector2(pixel, pixel)), Color(colour, alpha))

# ── Widgets ───────────────────────────────────────────────────────────────────

func _put(control: Control, at: Vector2) -> void:
    control.position = at
    if control is Label: control.size = Vector2(900, 30)
    _frame.add_child(control)

func _panel(rect: Rect2, fill: Color, edge: Color) -> void:
    var panel := Panel.new()
    panel.position = rect.position
    panel.size = rect.size
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = edge
    style.set_border_width_all(2)
    panel.add_theme_stylebox_override("panel", style)
    _frame.add_child(panel)

func _label(text: String, font_size: int, colour: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", colour)
    return label
