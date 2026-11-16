extends SceneTree
## Run: godot --headless --audio-driver Dummy --path godot --script res://tests/town_roster_smoke.gd
## The town screen shows only the buildings of the town's own roster. The
## adventure snapshot's building_defs lists every roster the side holds a town
## of, so a side that has taken a town of another faction gets a mixed list.
## This feeds the screen such a snapshot (no native session: the ids here are
## invented on purpose, so the test does not depend on data/buildings.json;
## the one unit borrows a real id only so its card has art)
## and drives it as a player does: B for the Build tab, a click on Build,
## R for Recruit, M for the Market.
## Also: a building standing in the town that has no def, and a def that
## carries only an id, still get a plain labelled tile.

const TownScreen := "res://scripts/town_screen.gd"
const HOME := Vector2i(3, 4)     # a town of the second roster
const OTHER := Vector2i(9, 9)    # a town of the first
const OLD := Vector2i(1, 1)      # a town with no roster key (older snapshot)

## Stands in for desert.gd: what the town screen asks of its host.
class Host extends Node:
    var state := {}
    var unit_defs := {}
    var built: Array = []     # ids the screen asked to build
    func _init() -> void:
        var hud := Node.new()
        hud.name = "HUD"
        add_child(hud)
        var layout := Control.new()
        layout.name = "Layout"
        layout.theme = Theme.new()
        hud.add_child(layout)
    func build(cell: Vector2i, id: String) -> Dictionary:
        built.append(id)
        for town in state.towns:
            if town.cell[0] == cell.x and town.cell[1] == cell.y:
                town.buildings.append(id)
                town.blockers.erase(id)
        return {"ok": true}
    func recruit(_cell: Vector2i, _id: String, _count: int) -> Dictionary: return {"ok": false, "error": "stub"}
    func trade(_give: String, _get: String, _amount: int) -> Dictionary: return {"ok": false, "error": "stub"}
    func trade_quote(_give: String, _get: String, _amount: int) -> int: return 0

var failures := 0

func _initialize() -> void:
    create_timer(60.0).timeout.connect(func():
        push_error("Town roster smoke timed out")
        quit(1))
    _run.call_deferred()

func check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error("FAIL: " + message)

func _def(id: String, faction: String, name: String, extra := {}) -> Dictionary:
    var def := {"id": id, "faction": faction, "name": name, "description": name + " of the " + faction + ".",
        "cost": {"Gold": 100}, "requires": [], "unlocks": "", "income": 0, "growth": 0.0, "market": false}
    def.merge(extra, true)
    return def

func _state() -> Dictionary:
    return {
        "treasury": {"Gold": 5000, "Wood": 10, "Stone": 10, "Obsidian": 0, "Crystal": 0},
        "army": [], "max_stacks": 5, "market": false, "day_of_week": 1,
        "building_defs": [
            _def("first_hall", "first", "First Hall"),
            _def("first_market", "first", "First Bazaar", {"market": true}),
            _def("first_yard", "first", "First Yard", {"unlocks": "woad_runner"}),   # wrong roster's dwelling for the same unit
            _def("second_hall", "second", "Second Hall"),
            _def("second_market", "second", "Second Agora", {"market": true}),
            _def("second_yard", "second", "Second Yard", {"unlocks": "woad_runner"}),
            {"id": "second_mystery_works", "faction": "second"},   # a def with nothing but its id
        ],
        "towns": [
            {"cell": [HOME.x, HOME.y], "name": "Secondtown", "owner": 1, "roster": "second",
             "pool": {}, "locked": ["woad_runner"], "gold": 500, "growth_bonus": 0.0, "built_today_name": "",
             "buildings": ["second_hall", "not_in_any_def"],
             "blockers": {"second_market": "", "second_yard": "Needs the Second Agora.", "second_mystery_works": "Needs the Second Agora."}},
            {"cell": [OTHER.x, OTHER.y], "name": "Firsttown", "owner": 1, "roster": "first",
             "pool": {}, "locked": [], "gold": 500, "growth_bonus": 0.0, "built_today_name": "",
             "buildings": ["first_hall"], "blockers": {"first_market": "", "first_yard": ""}},
            {"cell": [OLD.x, OLD.y], "name": "Oldtown", "owner": 1,
             "pool": {}, "locked": [], "gold": 500, "growth_bonus": 0.0, "built_today_name": "",
             "buildings": [], "blockers": {}},
        ],
    }

func _open(host: Node, cell: Vector2i) -> Control:
    var screen: Control = load(TownScreen).new()
    screen.host = host
    screen.cell = cell
    root.add_child(screen)
    await process_frame
    return screen

func _close(screen: Control) -> void:
    root.remove_child(screen)
    screen.queue_free()
    await process_frame

func _cards(screen: Control) -> Array:
    return screen._buildings.get_children().filter(func(c): return not c.is_queued_for_deletion()).map(func(c): return str(c.name))

func _run() -> void:
    var host := Host.new()
    host.state = _state()
    host.unit_defs = {"woad_runner": {"id": "woad_runner", "name": "Woad Runner", "tier": 1, "attack": 1, "defense": 1,
        "hitPoints": 5, "minDamage": 1, "maxDamage": 2, "speed": 4, "shots": 0, "cost": {"Gold": 50}}}
    root.add_child(host)

    # A town of the second roster: B opens Build with only that roster's buildings.
    var screen: Control = await _open(host, HOME)
    _key(KEY_B)
    await process_frame
    check(screen.tab == "build" and screen._pages.build.visible, "B opens the Build tab")
    var shown := _cards(screen)
    var want := ["second_market", "second_yard", "second_mystery_works", "second_hall", "not_in_any_def"]
    check(shown == want, "Secondtown lists only its own roster, buildable first: %s" % str(shown))
    check(shown.filter(func(id): return id.begins_with("first_")).is_empty(), "No building of the first roster is shown: %s" % str(shown))

    # Fallbacks: a plain tile labelled from the id, never nothing or an error.
    var stray: Control = screen._buildings.get_node_or_null("not_in_any_def")
    check(stray != null and stray.visible, "A standing building with no def still has a tile")
    if stray != null:
        check(stray.find_child("Title", true, false).text == "Not In Any Def", "Its tile is labelled from its id: " + stray.find_child("Title", true, false).text)
        check(_texts(stray).has("✓ Built"), "Its tile says it is built: %s" % str(_texts(stray)))
        check(stray.find_child("Build", true, false) == null, "A building with no def offers no Build button")
    var bare: Control = screen._buildings.get_node_or_null("second_mystery_works")
    check(bare != null, "A def with only an id has a tile")
    if bare != null:
        check(bare.find_child("Title", true, false).text == "Second Mystery Works", "It is labelled from its id: " + bare.find_child("Title", true, false).text)
        check(_texts(bare).has("Needs the Second Agora."), "It still says why it cannot be built: %s" % str(_texts(bare)))
        check(_texts(bare).filter(func(t): return t.begins_with("Cost:")).is_empty(), "No cost is invented for it: %s" % str(_texts(bare)))

    # Recruit: the locked unit names this town's dwelling, not the other roster's.
    _key(KEY_R)
    await process_frame
    var hire: Button = screen._cards.get_node("woad_runner").find_child("Recruit", true, false)
    check(hire != null and hire.disabled and hire.text == "Build the Second Yard", "The locked unit names this roster's dwelling: " + (hire.text if hire != null else "none"))

    # Market: with none built, the hint names this roster's market building.
    _key(KEY_M)
    await process_frame
    check(screen._quote.text == "Build the Second Agora (Build tab) to trade.", "The market hint names this roster's market: " + screen._quote.text)

    # Build it with a click; the message names it and the list reorders.
    _key(KEY_B)
    for i in 3: await process_frame   # the rebuilt cards need a layout pass before they can be clicked
    var go: Button = screen._buildings.get_node("second_market").find_child("Build", true, false)
    check(go != null, "The buildable building has a Build button")
    if go != null:
        _click(go)
        await process_frame
        await process_frame
        check(host.built == ["second_market"], "Clicking Build asks the host for that building: %s" % str(host.built))
        check(screen._message.text == "Second Agora is built. The town can build again tomorrow.", "The message names what was built: " + screen._message.text)
        check(_cards(screen) == ["second_yard", "second_mystery_works", "second_hall", "second_market", "not_in_any_def"], "Still only the second roster after building: %s" % str(_cards(screen)))
    await _close(screen)

    # The first roster's town on the same snapshot shows the first roster only.
    screen = await _open(host, OTHER)
    _key(KEY_B)
    await process_frame
    check(_cards(screen) == ["first_market", "first_yard", "first_hall"], "Firsttown lists only the first roster: %s" % str(_cards(screen)))
    await _close(screen)

    # No roster on the town (older snapshot): every def, as before.
    screen = await _open(host, OLD)
    _key(KEY_B)
    await process_frame
    check(_cards(screen).size() == host.state.building_defs.size(), "A town with no roster lists every def: %s" % str(_cards(screen)))
    await _close(screen)
    _finish()

func _texts(node: Node) -> Array:
    return node.find_children("*", "Label", true, false).map(func(l): return l.text)

func _finish() -> void:
    print("Town roster: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
    quit(failures)

func _key(code: Key) -> void:
    var press := InputEventKey.new()
    press.keycode = code
    press.physical_keycode = code
    press.pressed = true
    root.push_input(press)

## A left click at the button's centre, through the viewport like a mouse.
func _click(button: Button) -> void:
    var at := button.get_global_transform_with_canvas() * (button.size / 2.0)
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        event.position = at
        root.push_input(event, true)
