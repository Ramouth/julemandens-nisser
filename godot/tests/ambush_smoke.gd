extends SceneTree
## Julemandens nisser: a hidden guard (encounters "hidden": true) is a forest
## ambush nobody sees coming.
## 1. Before it springs nothing gives it away: no figure, badge, name label or
##    hover text at its cell, no XP promise, and the wood is continuous there.
##    A planned route walks straight through it.
## 2. Walking in springs it: "… angriber!", the flank board with the BAGHOLD
##    banner (the enemy moves first), trees in the snow.
## 3. A retreat leaves it hidden; a win leaves an ordinary cell to walk through.
## Run: godot --headless --path godot --script res://tests/ambush_smoke.gd

const BattleReport = preload("res://scripts/battle_report.gd")
const DIR := "user://ambush_smoke"
const NAME := "Granbagholdet"
const START := Vector2i(-2, 0)
const AMBUSH := Vector2i(1, 0)
const BEYOND := Vector2i(3, 0)
var failures := 0
var layout := "corridor_ambush"

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    create_timer(180).timeout.connect(func(): push_error("Ambush smoke timed out"); quit(1))
    _run.call_deferred()

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    var layouts: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/data/combat_layouts.json"))
    if layouts is Dictionary and layouts.get("layouts", []).any(func(l): return str(l.get("id", "")) == "jul_granbaghold"):
        layout = "jul_granbaghold"
    else:
        print("note: jul_granbaghold is not staged yet; the ambush uses corridor_ambush")
    await _check_ambush()
    print("Ambush smoke: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
    quit(1 if failures else 0)

## A snow clearing with a passable band of forest across the road east; the
## ambush waits in the middle of the band, wood on both sides of it.
func _write_map() -> String:
    var tiles: Array = []
    for q in range(-5, 6):
        for r in range(maxi(-5, -q - 5), mini(5, -q + 5) + 1):
            var rim := (absi(q) + absi(r) + absi(q + r)) / 2 == 5
            var band := q >= 0 and q <= 2 and not rim
            tiles.append({"q": q, "r": r, "terrain": "forest" if rim or band else "snow", "passable": not rim, "moveCost": 1.0})
    var path := DIR.path_join("granskov.json")
    _write(path, {"version": 1, "name": "Granskoven", "ground": "snow", "start": {"q": START.x, "r": START.y}, "tiles": tiles, "objects": [
        {"q": AMBUSH.x, "r": AMBUSH.y, "type": "guard", "name": NAME}]})
    _write(DIR.path_join("granskov.encounters.json"), {"objects": {
        NAME: {"guards": [{"id": "grimling", "count": 20}], "reward": {"Gold": 50}, "hidden": true, "layout": layout}}})
    return path

func _write(path: String, value: Variant) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify(value, "  "))
    file.close()

func _trees_at(scene: Node2D, cell: Vector2i) -> int:
    return scene.map_view.get_node("Scenery").get_children().filter(func(node): return str(node.name).begins_with("Tree_%d_%d_" % [cell.x, cell.y])).size()

func _names_shown(scene: Node2D) -> bool:
    for label in scene.find_children("*", "Label", true, false):
        if label.is_visible_in_tree() and NAME in label.text: return true
    for node in scene.map_view.get_node("Scenery").get_children():
        if NAME in str(node.name): return true
    return false

## Nothing on the map tells of the ambush; its cell is wood like the cells around it.
func _hidden(scene: Node2D, when: String) -> void:
    check(not scene.map_view.anchors.has(AMBUSH) and not scene.data.objects.has(AMBUSH), "No figure stands at the ambush %s" % when)
    check(not scene._guarded(AMBUSH) and scene._xp_at(AMBUSH) == 0, "The engine lists no guard and no XP there %s" % when)
    check(_trees_at(scene, AMBUSH) >= 2 and _trees_at(scene, AMBUSH + Vector2i(0, -1)) >= 2 and _trees_at(scene, AMBUSH + Vector2i(0, 1)) >= 2,
        "The wood is continuous across the ambush %s (%d trees there)" % [when, _trees_at(scene, AMBUSH)])
    scene.fog.reveal([[AMBUSH.x, AMBUSH.y]])
    scene._inspect(AMBUSH)
    var text: String = scene.sidebar.get_node("Inspection").text
    check(text.begins_with("Juletræer") and not NAME in text and not "Bevogtet" in text and not "Sejr" in text,
        "Hovering the ambush shows only the wood %s: %s" % [when, text])
    check(not _names_shown(scene), "The ambush's name is nowhere on screen %s" % when)

func _check_ambush() -> void:
    var scene: Node2D = load("res://scenes/desert.tscn").instantiate()
    scene.get_node("Map").map_path = _write_map()
    root.add_child(scene)
    await process_frame
    await process_frame
    if scene.adventure == null:
        check(false, "The fixture map starts")
        return
    scene.dialogue.skip_all()
    scene.army = [{"id": "nisse", "count": 40}, {"id": "julebuk", "count": 6}]
    scene.state.battle_companions = []
    check(scene.map_view.concealed.has(AMBUSH), "The map keeps the hidden guard off the board")
    _hidden(scene, "before it springs")
    for cell in [BEYOND, AMBUSH]: scene.fog.reveal([[cell.x, cell.y]])
    check(scene.plan_route(BEYOND) and not "angribe" in scene.sidebar.get_node("Route").text, "A route east runs through the wood with no fight in view: " + scene.sidebar.get_node("Route").text)

    # It springs: the flank board, the enemy first.
    var battle := await _spring(scene)
    if battle == null: return
    check(scene.notice.text.begins_with(NAME + " angriber!"), "The map says who attacks: " + scene.notice.text)
    check(str(battle.state.get("layout", layout)) == layout or battle.state.get("obstacles", []).size() > 0, "The ambush is fought on the flank board")
    check(battle.state.get("enemy_first", false), "In an ambush the enemy moves first")
    check(battle._deploying() and "BAGHOLD" in battle.turn_label.text, "The BAGHOLD banner shows before the battle: " + battle.turn_label.text)
    check("BAGHOLD" in battle.inspection.get_parsed_text(), "…and the deployment panel explains it")
    check(battle.board.snowy and battle.state.get("obstacles", []).any(func(piece): return piece.kind == "tree"), "The board's trees stand in the snow")
    # Retreat: it stays hidden.
    await _idle(battle)
    var pulled: bool = battle.issue("retreat")
    check(pulled, "Alma can pull back from the ambush: " + battle.log_view.get_parsed_text().right(160))
    await _until(func(): return not battle.busy, 4000)
    await _close(scene, battle)
    check(not scene._guarded(AMBUSH), "After a retreat the ambush is not a guard on the map")
    _hidden(scene, "after a retreat")
    # Walk in again, and win.
    battle = await _spring(scene)
    if battle == null: return
    await _idle(battle)
    battle.auto_button.button_pressed = true
    await _until(func(): return battle.state.get("result", "") != "ongoing" and not battle.busy, 60000)
    check(battle.state.get("result", "") == "victory", "The second time Alma wins: " + str(battle.state.get("result", "")))
    await _close(scene, battle)
    _hidden(scene, "after the win")
    check(scene.travel_to(BEYOND), "The way east is open")
    await _until(func(): return not scene.hero.moving and not is_instance_valid(scene.battle), 8000)
    check(not is_instance_valid(scene.battle) and scene.hero.cell == BEYOND, "Walking through the old ambush is an ordinary walk (at %s)" % scene.hero.cell)
    scene.queue_free()
    await process_frame

## Walks east (ending the day when tired) until the ambush springs; the battle, or null.
func _spring(scene: Node2D) -> Control:
    for attempt in 3:
        await _until(func(): return not scene.turn_busy and not scene.hero.moving and not is_instance_valid(scene.popup), 4000)
        scene.dialogue.skip_all()
        if scene.travel_to(BEYOND):
            await _until(func(): return is_instance_valid(scene.battle) or (not scene.hero.moving and not scene.turn_busy), 8000)
            await _until(func(): return is_instance_valid(scene.battle), 1500)
            if is_instance_valid(scene.battle):
                scene.battle.animation_speed = 0.02
                return scene.battle
        scene.end_day()
        await _until(func(): return not scene.turn_busy, 4000)
    check(false, "Walking east springs the ambush (hero at %s: %s)" % [scene.hero.cell, scene.notice.text])
    return null

## Deployment done with the real button, then wait for the player's turn.
func _idle(battle: Control) -> void:
    var deadline := Time.get_ticks_msec() + 10000
    while Time.get_ticks_msec() < deadline and battle.state.get("result", "") == "ongoing" \
            and (battle.busy or battle._deploying() or not battle.state.get("player_turn", false)):
        if not battle.busy and battle._deploying() and battle.begin_button.visible: battle.begin_button.pressed.emit()
        await process_frame

## The way back, then every report screen, as Continue would.
func _close(scene: Node2D, battle: Control) -> void:
    await _until(func(): return battle.return_button.visible, 4000)
    battle.return_button.pressed.emit()
    await _until(func(): return not is_instance_valid(scene.battle), 4000)
    for i in 6:
        await process_frame
        var top: Control = scene.screens.top()
        if top == null or top.get_script() != BattleReport: break
        top.continue_button.pressed.emit()
    scene.dialogue.skip_all()
    await process_frame

func _until(condition: Callable, timeout_ms := 8000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame
