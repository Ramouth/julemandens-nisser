extends SceneTree
## Run: godot --headless --audio-driver Dummy --path godot --script res://tests/world_screen_smoke.gd
## The realm screen on a fresh start of map 1.1 (Varenhold), as a player opens
## it: M on the adventure map opens it over the map; it draws all five realms
## from world_info (the player's own realm named, the rest faint and unnamed);
## the own realm's piece (the Sword) is marked; Escape closes it. The sidebar
## button opens it too.

const DIR := "user://world_screen_smoke"
const START_MAP := "1.1"
var failures := 0

func _initialize() -> void:
    create_timer(90.0).timeout.connect(func():
        push_error("World screen smoke timed out")
        quit(1))
    _run.call_deferred()

func check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error("FAIL: " + message)

func _run() -> void:
    check(ClassDB.class_exists("UmmAdventure"), "Native extension loads")
    var campaign_file := _campaign_from(START_MAP)
    check(not campaign_file.is_empty(), "The real campaign has map " + START_MAP)
    if campaign_file.is_empty(): return _finish()
    var game: Node = load("res://scenes/game.tscn").instantiate()
    game.campaign_path = campaign_file
    game.save_dir = DIR
    game.skip_intro = true
    root.add_child(game)
    await process_frame
    _button(game._menu_layer, "Nyt spil").pressed.emit()   # straight to the first map: no cutscene in between
    await _until(func(): return game.adventure != null)
    var scene: Node2D = game.adventure
    check(scene != null, "Map %s starts" % START_MAP)
    if scene == null: return _finish()
    scene.show_realm = true   # Julemandens nisser hides the realm (button and M); the screen itself is kept
    await _until(func():
        if scene.dialogue.is_speaking(): scene.dialogue.skip_all()
        return not scene.turn_busy and game.screens.depth() == 0 and not scene.dialogue.is_speaking())
    check(scene.adventure.has_method("world_info"), "The native bridge has world_info (rebuild godot/native if not)")
    if not scene.adventure.has_method("world_info"): return _finish()
    var info: Dictionary = JSON.parse_string(scene.adventure.world_info())
    check(info.get("ok", false), "world_info answers: " + str(info.get("error", "")))
    check(info.get("realms", []).size() == 5, "world_info has five realms (is data/world.json staged into content/data?)")

    # M opens the realm over the map.
    _key(KEY_M)
    await process_frame
    await process_frame
    var screen: Control = game.screens.top()
    check(screen != null and screen.name == "WorldScreen", "M on the adventure map opens the realm screen")
    if screen == null or screen.name != "WorldScreen": return _finish()
    check(screen.drawn_realms.size() == 5, "Five realms are drawn (four and the seat): %d" % screen.drawn_realms.size())
    var own := str(info.realms[0].id) if not info.get("realms", []).is_empty() else ""
    var first_chapter: Array = game.chapter_ids()
    if not first_chapter.is_empty(): own = str(first_chapter[0])
    var named: Array = screen.drawn_realms.filter(func(r): return r.labelled).map(func(r): return r.id)
    check(named == [own], "Only the player's own realm is named on 1.1: %s" % str(named))
    check(screen.drawn_realms.filter(func(r): return not r.known).size() == 4, "The other four lands are drawn faint")
    var sword := ""
    for realm in info.get("realms", []):
        if str(realm.id) == own: sword = str(realm.piece)
    var sword_name := ""
    for piece in info.get("regalia", []):
        if str(piece.id) == sword: sword_name = str(piece.name)
    check("Sword" in sword_name, "The own realm's piece is the Sword: " + sword_name)
    check(screen.marked_pieces.has(sword), "The Sword is marked on the picture: %s" % str(screen.marked_pieces))
    check(screen.marked_pieces.size() == 1, "Before \"The Four Gifts\" only the Sword is shown: %s" % str(screen.marked_pieces))
    var label: Label = screen.find_child("Realm_" + own, true, false)
    check(label != null and label.visible and not label.text.is_empty(), "The own realm's name is written under it")
    var hint: Label = screen.find_child("Hint", true, false)
    check(hint != null and hint.visible and "faint" in hint.text, "A hint says why lands are faint")
    var history: Label = screen.find_child("History", true, false)
    check(history != null and not history.visible, "The history is hidden until \"The Four Gifts\" is read")

    # Escape closes it and gives the map back.
    _key(KEY_ESCAPE)
    await process_frame
    await process_frame
    check(game.screens.depth() == 0, "Escape closes the realm screen")
    check(scene.get_node("HUD").visible, "The map's HUD is back")

    # The sidebar button opens it too; Escape closes again.
    var button: Button = scene.sidebar.get_node_or_null("Realm")
    check(button != null and button.visible, "The sidebar has a realm button")
    if button != null:
        button.pressed.emit()
        await process_frame
        check(game.screens.top() != null and game.screens.top().name == "WorldScreen", "The sidebar button opens the realm screen")
        _key(KEY_ESCAPE)
        await process_frame
        await process_frame
        check(game.screens.depth() == 0, "Escape closes it again")
    _finish()

## The old Marches campaign (kept as a test fixture), with its first chapter starting at `map_id`.
func _campaign_from(map_id: String) -> String:
    var source: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/marches_campaign.json"))
    if not source is Dictionary: return ""
    for chapter in source.get("chapters", []):
        var maps: Array = chapter.get("maps", [])
        var at := maps.find_custom(func(m): return str(m.get("id", "")) == map_id)
        if at < 0: continue
        chapter.maps = maps.slice(at)
        DirAccess.make_dir_recursive_absolute(DIR)
        for file in ["campaign.save.json", "campaign_map.save.json", "campaign.resolved.json"]:
            if FileAccess.file_exists(DIR.path_join(file)): DirAccess.remove_absolute(DIR.path_join(file))
        var path := DIR.path_join("campaign.json")
        var out := FileAccess.open(path, FileAccess.WRITE)
        out.store_string(JSON.stringify(source, "  "))
        out.close()
        return path
    return ""

func _finish() -> void:
    print("World screen: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
    quit(failures)

func _key(code: Key) -> void:
    var press := InputEventKey.new()
    press.keycode = code
    press.physical_keycode = code
    press.pressed = true
    root.push_input(press)

func _until(condition: Callable, timeout_ms := 8000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame

func _button(node: Node, text: String) -> Button:
    if node == null: return null
    for button in node.find_children("*", "Button", true, false):
        if (button as Button).text.begins_with(text): return button
    return null
