extends SceneTree
## The map camera follows Alma.
## 1. A walk across a map much wider than the view keeps her on screen at
##    every step, and the camera pans as she nears the edge.
## 2. A hand pan (a right-drag, as a player does it) is not undone while she
##    stands still; the next walk brings the camera back to her.
## Run: godot --headless --path godot --script res://tests/follow_smoke.gd

const DIR := "user://follow_smoke"
const WEST := Vector2i(-20, 0)
const EAST := Vector2i(20, 0)
var failures := 0
var off_screen := 0
var steps := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    create_timer(180).timeout.connect(func(): push_error("Follow smoke timed out"); quit(1))
    _run.call_deferred()

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    root.size = Vector2i(1920, 1011)   # the user's window
    await _check_follow()
    print("Follow smoke: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
    quit(1 if failures else 0)

## A long snowy road, three hexes wide, forty-one long.
func _write_map() -> String:
    var tiles: Array = []
    for q in range(WEST.x - 1, EAST.x + 2):
        for r in range(-1, 2):
            var rim := q < WEST.x or q > EAST.x
            tiles.append({"q": q, "r": r, "terrain": "forest" if rim else "snow", "passable": not rim, "moveCost": 1.0})
    var path := DIR.path_join("vejen.json")
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify({"version": 1, "name": "Den lange vej", "ground": "snow", "start": {"q": WEST.x, "r": WEST.y}, "tiles": tiles, "objects": []}))
    file.close()
    return path

func _on_screen(scene: Node2D) -> bool:
    return scene.map_rect().has_point(scene.hero_on_screen())

func _check_follow() -> void:
    var scene: Node2D = load("res://scenes/desert.tscn").instantiate()
    scene.get_node("Map").map_path = _write_map()
    root.add_child(scene)
    await process_frame
    await process_frame
    if scene.adventure == null:
        check(false, "The fixture map starts")
        return
    scene.dialogue.skip_all()
    scene.fog.visible = false
    scene._set_zoom(1.0, scene._map_focus(), false)
    scene.center_hero()
    var view: Rect2 = scene.map_rect()
    var span: float = absf(UmmMapData.cell_to_world(EAST).x - UmmMapData.cell_to_world(WEST).x)
    check(span > view.size.x * 2.0, "The road is far wider than the view (%.0f px against %.0f)" % [span, view.size.x])
    scene.hero.entered_cell.connect(func(_cell):
        steps += 1
        if not _on_screen(scene): off_screen += 1)
    var start_camera: Vector2 = scene.camera.position
    # 1. Walk east, day after day, to the far end.
    for day in 8:
        scene.fog.reveal([[EAST.x, EAST.y]])
        await _until(func(): return not scene.turn_busy and not scene.hero.moving, 4000)
        if scene.hero.cell == EAST: break
        if scene.travel_to(EAST):
            while scene.hero.moving:
                check(_on_screen(scene), "Alma stays on screen while she walks (at %s, on screen %s)" % [scene.hero.cell, scene.hero_on_screen()])
                await process_frame
        if scene.hero.cell != EAST:
            scene.end_day()
            await _until(func(): return not scene.turn_busy, 4000)
    check(scene.hero.cell == EAST, "Alma reaches the far end of the road (at %s)" % scene.hero.cell)
    check(steps >= 30 and off_screen == 0, "At every step she was on screen (%d steps, %d off)" % [steps, off_screen])
    check(scene.camera.position.x - start_camera.x > view.size.x, "The camera went east with her (%.0f px)" % (scene.camera.position.x - start_camera.x))
    await _until(func(): return not scene._following, 3000)
    check(scene.hero_in_comfort(), "After the walk she stands inside the view's inner area: %s" % scene.hero_on_screen())

    # 2. A hand pan away from her stays put while she stands still.
    var grab: Vector2 = view.get_center()
    await _drag(grab, grab + Vector2(700, 0))
    var panned: Vector2 = scene.camera.position
    check(scene.follow_paused and not scene.hero_in_comfort(), "The right-drag moved the view away from Alma")
    for i in 30: await process_frame
    check(scene.camera.position == panned, "A hand pan is not undone while Alma stands still")
    # The next walk brings the camera back to her.
    scene.end_day()
    await _until(func(): return not scene.turn_busy, 4000)
    var back := EAST - Vector2i(6, 0)
    check(scene.travel_to(back), "Alma sets off west")
    check(not scene.follow_paused, "Setting off lets the camera follow again")
    await _until(func(): return not scene.hero.moving, 8000)
    await _until(func(): return not scene._following, 3000)
    check(scene.hero.cell == back and scene.hero_in_comfort(), "After the walk the camera is with her again: %s" % scene.hero_on_screen())
    scene.queue_free()
    await process_frame

func _drag(from: Vector2, to: Vector2) -> void:
    var press := InputEventMouseButton.new()
    press.button_index = MOUSE_BUTTON_RIGHT
    press.pressed = true
    press.position = from
    Input.parse_input_event(press)
    await process_frame
    var steps_n := 10
    for i in steps_n:
        var motion := InputEventMouseMotion.new()
        motion.position = from.lerp(to, float(i + 1) / steps_n)
        motion.relative = (to - from) / steps_n
        motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
        Input.parse_input_event(motion)
        await process_frame
    var release := press.duplicate()
    release.pressed = false
    release.position = to
    Input.parse_input_event(release)
    await process_frame

func _until(condition: Callable, timeout_ms := 8000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame
