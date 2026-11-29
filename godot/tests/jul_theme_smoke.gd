extends SceneTree
## Julemandens nisser: the shell and the look.
## 1. Art that may not be delivered yet (art.json "optional") falls back instead
##    of showing a placeholder, whether or not its file has arrived.
## 2. A snow map (ground "snow", or mostly snow tiles) wears the jul package:
##    snow ground, Christmas trees for forest, the grimling guard, presents for
##    chests, snowfall, a night-blue backdrop. A grass map with a little snow
##    stays northern.
## 3. The game as a player meets it: the Danish intro (Space, Esc), the Danish
##    menu without the skirmish entry, "Nyt spil" straight onto the map, the
##    Danish HUD (E ends the day, Q the quest log, Esc the pause menu), a walk
##    to the map's ending and the end screen, then back to the main menu.
## Run: godot --headless --path godot --script res://tests/jul_theme_smoke.gd

const EndScreen = preload("res://scripts/end_screen.gd")
const ChapterScene = preload("res://scripts/chapter_scene.gd")
const SnowNight = preload("res://scripts/snow_night.gd")
const DIR := "user://jul_theme_smoke"
const GUARD := Vector2i(-3, 1)
const WORKSHOP := Vector2i(2, -1)
const CHEST := Vector2i(0, 2)
const HUT := Vector2i(-1, -1)
var failures := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    create_timer(120).timeout.connect(func(): push_error("Jul theme smoke timed out"); quit(1))
    _run.call_deferred()

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    _check_optional_art()
    await _check_map_theme()
    await _check_shell()
    print("Jul theme smoke: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
    quit(1 if failures else 0)

# ---------------------------------------------------------------- 1. optional art

func _check_optional_art() -> void:
    var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content_source/art.json"))
    var optional: Dictionary = registry.get("optional", {})
    for id in ["feature.juletrae_1", "feature.juletrae_2", "feature.juletrae_3", "object.guard.jul", "kind.gave",
            "slide.jul_01", "slide.jul_02", "slide.jul_03", "slide.jul_04"]:
        check(optional.has(id), "art.json lists %s as optional art" % id)
    var delivered := 0
    for id: String in optional:
        check(Art.is_listed(id), "Optional id is known to the registry: " + id)
        var entry: Variant = optional[id]
        var file := str(entry) if entry is String else str(entry.get("file", ""))
        if not Art.path(file).is_empty():
            delivered += 1
            check(Art.path(id) == Art.path(file), "Delivered optional art is what the id shows: " + id)
        elif registry.ids.has(id):   # a newer picture for a listed id: the listed one shows until it arrives
            var listed: Variant = registry.ids[id]
            check(Art.path(id) == Art.path(str(listed) if listed is String else str(listed.file)), "An undelivered replacement leaves the listed art in place: " + id)
        if id.begins_with("slide."): continue   # no fallback: the intro paints its own night
        check(Art.has_art(id), "Optional id shows real art (its own or its fallback): " + id)
        check(Art.texture(id) != Art.placeholder(id), "Optional id is not a placeholder: " + id)
    print("optional art: %d ids, %d delivered" % [optional.size(), delivered])
    # Whatever has been delivered, a missing file must fall back, not break.
    Art.override("feature.juletrae_1", "themes/jul/no_such_tree.png")
    Art.override("object.guard.jul", "objects/no_such_guard.png")
    Art.override("slide.jul_01", "intro/no_such_slide.png")
    check(not Art.has_own_art("feature.juletrae_1") and Art.path("feature.juletrae_1") == Art.path("tree.pine"),
        "A missing Christmas tree falls back to the northern pine")
    check(Art.path("object.guard.jul") == Art.path("object.guard.north"), "A missing grimling guard falls back to the northern guard")
    check(not Art.has_art("slide.jul_01") and Art.path("slide.jul_01") == "", "A missing slide has no art (the intro paints the night)")
    Art.clear_overrides()

# ---------------------------------------------------------------- 2. the jul package

## A small snow map: a ring of forest (impassable thicket) around open land,
## with a guard camp, a chest, a nisse hut and the workshop that ends the map.
## `open`: the terrain of the open land; `snow_cells`: how many of those are
## snow anyway when `open` is something else.
func _write_map(name: String, ground: String, open: String, snow_cells := 0) -> String:
    var tiles: Array = []
    var snowed := 0
    for q in range(-4, 5):
        for r in range(maxi(-4, -q - 4), mini(4, -q + 4) + 1):
            var rim := (absi(q) + absi(r) + absi(q + r)) / 2 == 4
            var terrain := "forest" if rim else open
            if not rim and snowed < snow_cells:
                terrain = "snow"
                snowed += 1
            tiles.append({"q": q, "r": r, "terrain": terrain, "passable": not rim, "moveCost": 1.5 if terrain != "grass" else 1.0})
    var path := DIR.path_join(name + ".json")
    _write(path, {"version": 1, "name": "Julenat", "ground": ground, "start": {"q": 0, "r": 0}, "tiles": tiles, "objects": [
        {"q": GUARD.x, "r": GUARD.y, "type": "guard", "name": "Grimlinger"},
        {"q": CHEST.x, "r": CHEST.y, "type": "pickup", "name": "Tabt gavesæk", "kind": "chest"},
        {"q": HUT.x, "r": HUT.y, "type": "dwelling", "name": "Nisseboet", "kind": "nisse"},
        {"q": WORKSHOP.x, "r": WORKSHOP.y, "type": "quest_giver", "name": "Julemandens værksted"}]})
    return path

func _write(path: String, value: Variant) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify(value, "  "))
    file.close()

func _view(map_path: String) -> Node2D:
    var view: Node2D = load("res://scripts/map_view.gd").new()
    view.map_path = map_path
    root.add_child(view)
    await process_frame
    return view

func _trees(view: Node2D) -> Array:
    return view.get_node("Scenery").get_children().filter(func(node): return str(node.name).begins_with("Tree_"))

func _check_map_theme() -> void:
    var clear: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
    for case in [["snow_tiles", "grass", "snow"], ["snow_ground", "snow", "snow"]]:
        var view := await _view(_write_map(case[0], case[1], case[2]))
        var label := "%s (ground %s)" % [case[0], case[1]]
        check(view.is_snow_map() and view.art_theme.config.id == "jul", "A snow map wears the jul package: " + label)
        var ground: Polygon2D = view.get_node("GrassFoundation")
        check(ground.material is ShaderMaterial and (ground.material as ShaderMaterial).shader == load("res://shaders/jul_snow.gdshader"), "The ground is the snow shader: " + label)
        var snow: Color = view.art_theme.colour("ground")
        check(snow.get_luminance() > 0.8 and snow.b >= snow.r, "The ground colour is blue-white snow: " + label)
        check(not view.get_node("TerrainFeatures").has_node("SnowField"), "No snow layer is laid over ground that is already snow: " + label)
        check(view.backdrop() == view.art_theme.colour("backdrop") and view.backdrop() != clear, "The package names its own backdrop: " + label)
        check(view.has_node("MarginVeil"), "The land beyond the map still fades out: " + label)
        var ids: Array = view.art_theme.config.scenery.trees
        check(ids.has("feature.juletrae_1") and ids.has("feature.juletrae_2") and ids.has("feature.juletrae_3"), "The forest is drawn from the three Christmas trees")
        var art: Array = ids.map(func(id): return Art.texture(str(id)))
        var trees := _trees(view)
        check(trees.size() >= 24, "Every forest hex of the rim has trees (%d): %s" % [trees.size(), label])
        for tree: Sprite2D in trees:
            check(art.has(tree.texture), "A forest tree is drawn from the package's trees: " + str(tree.name))
            var own: bool = ids.any(func(id): return Art.has_own_art(str(id)) and Art.texture(str(id)) == tree.texture)
            check((tree.material is ShaderMaterial) != own, "Delivered Christmas trees wear their own snow; stand-in pines get a snow cap: " + str(tree.name))
        check(not view.get_node("Scenery").get_children().any(func(node): return str(node.name).begins_with("Scrub_")), "No green undergrowth on a snow map: " + label)
        check(view.object_texture(view.data.objects[GUARD]) == "object.guard.jul", "Guards on a snow map are grimlings")
        var guard_sprite: Sprite2D = view.anchors[GUARD].get_child(0)
        check(guard_sprite.texture == Art.texture("object.guard.jul") and guard_sprite.texture != Art.placeholder("object.guard.jul"), "The guard camp shows real art")
        check(view.object_texture(view.data.objects[CHEST]) == "kind.gave", "A chest on a snow map is a present")
        check(view.object_texture(view.data.objects[HUT]) == "object.dwelling.nisse", "A nisse dwelling resolves its own art id")
        var flakes: Node = view.get_node_or_null("Snowfall/Flakes")
        check(flakes is CPUParticles2D and flakes.emitting, "Snow falls over a snow map")
        view.queue_free()
        await process_frame
    # With none of the trees delivered, the forest still stands: snow-capped northern pines.
    for id in ["feature.juletrae_1", "feature.juletrae_2", "feature.juletrae_3"]:
        Art.override(id, "themes/jul/no_such_%s.png" % id.get_slice(".", 1))
    var bare := await _view(DIR.path_join("snow_tiles.json"))
    var stand_ins := _trees(bare)
    check(stand_ins.size() >= 24, "The forest is drawn without any Christmas tree art (%d trees)" % stand_ins.size())
    for tree: Sprite2D in stand_ins:
        check(tree.texture != null and tree.texture != Art.placeholder("feature.juletrae_1") and tree.texture != Art.placeholder("feature.juletrae_2")
            and tree.texture != Art.placeholder("feature.juletrae_3"), "A stand-in tree is real art, not a placeholder: " + str(tree.name))
        check(tree.material is ShaderMaterial, "A stand-in pine carries a snow cap: " + str(tree.name))
    Art.clear_overrides()
    bare.queue_free()
    await process_frame
    # A meadow with a little snow is still the north.
    var meadow := await _view(_write_map("meadow", "grass", "grass", 5))
    check(not meadow.is_snow_map() and meadow.art_theme.config.id == "north", "A grass map with a few snow hexes keeps the North package")
    check(meadow.get_node("TerrainFeatures").has_node("SnowField") and not meadow.has_node("Snowfall"), "Its snow is the northern snow layer, and no snow falls")
    check(meadow.backdrop() == clear, "The north keeps the project's backdrop")
    meadow.queue_free()
    await process_frame
    # The real level, when the story builder's map has been staged.
    var level := "res://content/maps/jul_1_julenat.json"
    if FileAccess.file_exists(level):
        var real := await _view(level)
        check(real.art_theme.config.get("id", "") == "jul", "The Julenat level wears the jul package")
        check(_trees(real).size() > 100, "The Julenat labyrinth is a wood of Christmas trees (%d)" % _trees(real).size())
        real.queue_free()
        await process_frame
    else:
        print("note: %s is not staged; the real level was not checked" % level)

# ---------------------------------------------------------------- 3. the shell, as played

func _write_campaign() -> String:
    _write_map("julenat", "grass", "snow")
    _write(DIR.path_join("julenat.encounters.json"), {"objects": {
        "Grimlinger": {"guards": [{"id": "feral_dog", "count": 3}], "reward": {}}}})
    _write(DIR.path_join("julenat.triggers.json"), {
        "start_companions": [],
        "quests": [{"id": "find", "title": "Find Julemanden", "main": true, "text": "Gå til Julemandens værksted."}],
        "triggers": [
            {"id": "intro", "when": {"event": "start"}, "do": [{"quest": "find"}, {"say": [["Alma", "Jeg finder dig, Julemand."]]}]},
            {"id": "home", "when": {"event": "visit", "name": "Julemandens værksted"}, "do": [
                {"quest_done": "find"},
                {"ending": {"id": "jul_done", "heading": "Glædelig jul!", "body": "Julemanden er fri.", "frames": [
                    {"scene": "road", "text": "Kanen flyver hjem."}, {"scene": "home", "text": "Stjernen lyser igen."}]}}]}]})
    var path := DIR.path_join("campaign.json")
    _write(path, {"chapters": [{"id": "jul", "title": "Julemandens nisser", "maps": [
        {"id": "jul.t", "title": "Julenat", "map": "julenat.json", "encounters": "julenat.encounters.json",
         "triggers": "julenat.triggers.json", "max_level": 1}]}]})
    for file in ["campaign.save.json", "campaign_map.save.json", "campaign.resolved.json"]:
        if FileAccess.file_exists(DIR.path_join(file)): DirAccess.remove_absolute(DIR.path_join(file))
    return path

func _check_shell() -> void:
    check(str(ProjectSettings.get_setting("application/config/name")) == "Julemandens nisser", "The window is named Julemandens nisser")
    var game: Node = load("res://scenes/game.tscn").instantiate()
    game.campaign_path = _write_campaign()
    game.save_dir = DIR
    root.add_child(game)
    await process_frame
    await process_frame

    # The intro: Danish, short, Space moves on, Esc skips.
    var intro := _find_intro(game)
    check(intro != null and game.adventure == null, "The game opens on the intro")
    if intro != null:
        check(intro.TITLE == "JULEMANDENS NISSER", "The intro ends on the game's title")
        check(intro.slides.size() >= 3 and intro.slides.size() <= 4, "The intro is three or four slides")
        var danish := false
        for slide in intro.slides:
            check(slide.lines.size() >= 1 and slide.lines.size() <= 2, "A slide has one or two lines")
            check(str(slide.image).begins_with("slide.jul_"), "A slide names a Christmas painting: " + str(slide.image))
            for line in slide.lines: danish = danish or "Julemanden" in str(line)
        check(danish, "The intro tells of Julemanden")
        var missing: bool = intro.slides.any(func(slide): return not Art.has_art(str(slide.image)))
        check(intro._night.visible == missing, "The painted snowy night shows exactly when a slide's painting is missing")
        check(intro._slide == 0 and intro._line == 0, "The first slide shows its first line")
        check(intro._hint.text.begins_with("Klik"), "The intro's hint is Danish: " + intro._hint.text)
        await _key(KEY_SPACE)
        check(intro._line == 1 or intro._slide == 1, "Space moves the intro on")
        await _key(KEY_ESCAPE)
        await process_frame
    check(_find_intro(game) == null and is_instance_valid(game._menu_layer), "Esc skips to the main menu")

    # The main menu.
    await process_frame
    var menu: Node = game._menu_layer
    check(_has_text(menu, "JULEMANDENS NISSER"), "The menu carries the Danish title")
    check(not _has_text(menu, "RAIDS") and not _has_text(menu, "DESERT"), "The old title is gone")
    var night: Node = menu.find_child("SnowNight", true, false)
    check(night != null and night.visible and night.scene == SnowNight.HOME and not night.star_lit, "The menu stands in the snowy night at Nissehytten, the star dark")
    var shown: Array = _visible_buttons(menu).map(func(button): return button.text)
    check(shown == ["Nyt spil", "Fortsæt", "Afslut"], "The menu offers Nyt spil, Fortsæt, Afslut and nothing else: %s" % str(shown))
    var skirmish: Button = menu.find_child("Action_skirmish", true, false)
    check(skirmish != null and not skirmish.is_visible_in_tree(), "Battle skirmish is kept but hidden")
    var resume := _button(menu, "Fortsæt")
    check(resume != null and resume.disabled and not resume.tooltip_text.is_empty(), "Fortsæt is shut without a saved game, and says why")
    await _click(_button(menu, "Nyt spil"))
    await _until(func(): return game.adventure != null)
    check(game.adventure != null and _find_intro(game) == null, "Nyt spil goes straight to the map, with no cutscene")
    var scene: Node2D = game.adventure
    if scene == null or scene.adventure == null:
        check(false, "The fixture map starts: " + str(game.campaign_error))
        return
    await process_frame

    # The map: jul package, Danish HUD.
    check(scene.map_view.art_theme.config.id == "jul", "The snow map is drawn with the jul package in the game")
    check(scene.fog.void_colour == scene.map_view.backdrop(), "Unexplored fog is the package's backdrop colour")
    check(scene.notice.text.begins_with("Ny opgave: Find Julemanden"), "The first task is announced in Danish: " + scene.notice.text)
    check(scene.dialogue.is_speaking() and str(scene.dialogue.current.get("speaker", "")) == "Alma", "Alma speaks the map's first line")
    check(scene.dialogue._hint.text.begins_with("Klik"), "The message hint is Danish: " + scene.dialogue._hint.text)
    await _click_at(scene.dialogue.get_global_rect().get_center())
    check(not scene.dialogue.is_speaking(), "A click closes the message")
    check(scene.sidebar.get_node("Eyebrow").text == "DIN FLOK" and scene.sidebar.get_node("TerrainTitle").text == "FIND VEJ", "The sidebar headings are Danish")
    check(scene._end_day_button.text.begins_with("Afslut dagen"), "The end-day button is Danish")
    check(scene.get_node("HUD/Layout/Footer").text.contains("KLIK"), "The key hints are Danish")
    check(scene._calendar_label.text.begins_with("DAG 1") and scene._treasury_label.text.contains("Guld"), "Calendar and treasury are Danish: %s / %s" % [scene._calendar_label.text, scene._treasury_label.text])
    check(scene._moves_label.text.begins_with("Skridt"), "Movement is counted in skridt")
    var badge: Label = scene.map_view.anchors[GUARD].get_node_or_null("GuardCount")
    check(badge != null and badge.text == "3 fjender", "The guard camp counts its enemies in Danish")
    var thicket := Vector2i(4, -2)
    scene.fog.reveal([[thicket.x, thicket.y]])
    scene._inspect(thicket)
    check(scene.sidebar.get_node("Inspection").text.begins_with("Juletræer") and scene.sidebar.get_node("Route").text == "Her kan du ikke gå.",
        "The forest is named Juletræer and cannot be walked: " + scene.sidebar.get_node("Inspection").text)
    await _key(KEY_Q)
    check(scene.quest_log.visible and _has_text(scene.quest_log, "OPGAVER") and _has_text(scene.quest_log, "HOVEDOPGAVE") and _has_text(scene.quest_log, "Find Julemanden"),
        "Q opens the quest log in Danish")
    await _key(KEY_Q)
    check(not scene.quest_log.visible, "Q closes it again")
    # The old game's realm screen and the path screen (nothing to choose at level cap 1) are shut.
    check(not scene.sidebar.get_node("Realm").visible and not scene.sidebar.get_node("Tree").visible, "No realm button and no path button in the sidebar")
    # The sidebar's tallest moment: at a place Alma holds, with "Gå indenfor" showing too.
    var scroll: ScrollContainer = scene.get_node("HUD/Layout/Sidebar/Scroll")
    var window := root.size
    root.size = Vector2i(1920, 1011)   # the user's window, where the bottom rows were cut off
    scene._town_button.visible = true
    for i in 3: await process_frame
    var tall: float = scroll.get_child(0).get_combined_minimum_size().y
    check(tall <= scroll.size.y + 0.5, "The sidebar fits without scrolling, Gå indenfor shown (%.0f of %.0f)" % [tall, scroll.size.y])
    scene._town_button.visible = false
    root.size = window
    for i in 2: await process_frame
    check(not scene._garrison_button.visible and not scene.get_node("HUD/Layout/Footer").text.contains("vagthold"), "No Vagthold on the jul map")
    await _key(KEY_M)
    await _key(KEY_K)
    check(game.screens.depth() == 0, "M and K open nothing")
    await _key(KEY_E)
    await _until(func(): return not scene.turn_busy)
    check(scene._calendar_label.text.begins_with("DAG 2"), "E ends the day: " + scene._calendar_label.text)
    check(scene.notice.text.begins_with("Det er dag 2"), "The new day is announced in Danish: " + scene.notice.text)
    await _key(KEY_ESCAPE)
    var pause: Control = game.screens.top()
    check(pause != null and _has_text(pause, "PAUSE") and _button(pause, "Gem spillet") != null and _button(pause, "Hovedmenu") != null, "Esc opens the Danish pause menu")
    if pause != null: await _click(_button(pause, "Spil videre"))
    check(game.screens.depth() == 0, "Spil videre returns to the map")

    # Walk to the workshop: the map ends, and with it the game.
    await _walk(scene, WORKSHOP)
    # The ending's frames are the Christmas pictures: the road, then home with the star lit again.
    await _until(func(): return game.screens.top() != null and game.screens.top().get_script() == ChapterScene)
    var closing: Control = game.screens.top()
    check(closing != null and closing.get_script() == ChapterScene, "The ending plays its scene first")
    if closing != null and closing.get_script() == ChapterScene:
        for i in 2: await process_frame
        var picture: Control = closing.get_node_or_null("WinterNight")
        check(closing.winter and closing.star_lit and picture != null and picture.visible and picture.scene == SnowNight.ROAD,
            "The first ending frame is the snowy road")
        await _key(KEY_SPACE)
        await process_frame
        check(picture != null and picture.visible and picture.scene == SnowNight.HOME and picture.star_lit, "The second is Nissehytten with the star lit")
        check(closing._words.text == "Stjernen lyser igen.", "…under the frame's own words")
        await _key(KEY_SPACE)
    await _until(func(): return game.screens.top() != null and game.screens.top().get_script() == EndScreen)
    var ending: Control = game.screens.top()
    check(ending != null and ending.get_script() == EndScreen, "Reaching the workshop ends the game")
    if ending != null and ending.get_script() == EndScreen:
        check(_has_text(ending, "JULEN ER REDDET") and _has_text(ending, "Glædelig jul!"), "The end screen says Christmas is saved, with the map's own ending")
        check(ending.stats.begins_with("Dag ") and "Uge " in ending.stats and "Guld " in ending.stats, "The end screen's tally is Danish: " + ending.stats)
        var offered: Array = _visible_buttons(ending).map(func(button): return button.text)
        check(offered == ["Nyt spil", "Hovedmenu", "Afslut"], "The end screen offers Nyt spil, Hovedmenu, Afslut: %s" % str(offered))
        await _click(_button(ending, "Hovedmenu"))
        await process_frame
    check(game.adventure == null and is_instance_valid(game._menu_layer) and _has_text(game._menu_layer, "JULEMANDENS NISSER"), "Hovedmenu returns to the main menu")
    game.queue_free()
    await process_frame

# ---------------------------------------------------------------- helpers

func _find_intro(game: Node) -> Control:
    for node in game.find_children("*", "Control", true, false):
        if node.has_method("skip") and node.has_signal("finished") and not node.is_queued_for_deletion(): return node
    return null

func _has_text(node: Node, text: String) -> bool:
    for label in node.find_children("*", "Label", true, false):
        if text in label.text: return true
    return false

func _visible_buttons(node: Node) -> Array:
    return node.find_children("*", "Button", true, false).filter(func(button): return button.is_visible_in_tree())

func _button(node: Node, text: String) -> Button:
    if node == null: return null
    for button in node.find_children("*", "Button", true, false):
        if button.text == text: return button
    return null

func _key(keycode: Key) -> void:
    for pressed in [true, false]:
        var event := InputEventKey.new()
        event.keycode = keycode
        event.physical_keycode = keycode
        event.pressed = pressed
        root.push_input(event, true)
    await process_frame

func _click(control: Control) -> void:
    if control == null:
        check(false, "A button to click is missing")
        return
    for i in 2: await process_frame   # a screen just opened is laid out before it is clicked
    await _click_at(control.get_global_transform_with_canvas() * (control.size / 2))

func _click_at(point: Vector2) -> void:
    for pressed in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = pressed
        event.position = point
        root.push_input(event, true)
    await process_frame

func _until(condition: Callable, timeout_ms := 8000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame

## Plans a route with one click on the hex and sets off with a second, ending
## the day (E) when the hero runs out of movement on the way.
func _walk(scene: Node2D, cell: Vector2i) -> void:
    for attempt in 4:
        await _until(func(): return not scene.turn_busy and not is_instance_valid(scene.popup) and not scene.dialogue.is_speaking())
        scene._stop_zoom()
        var offset: Vector2 = (scene._map_focus() - scene.get_viewport_rect().size * 0.5) / scene.camera.zoom
        scene.camera.position = UmmMapData.cell_to_world(cell) - offset
        scene.camera.force_update_scroll()
        for click in 2:
            var press := InputEventMouseButton.new()
            press.button_index = MOUSE_BUTTON_LEFT
            press.pressed = true
            press.position = scene.get_canvas_transform() * UmmMapData.cell_to_world(cell)
            root.push_input(press, true)
            await process_frame
        await _until(func(): return not scene.hero.moving)
        if scene.hero.cell == cell: return
        await _key(KEY_E)
        await _until(func(): return not scene.turn_busy)
    check(false, "Could not walk to %s (stopped at %s: %s)" % [cell, scene.hero.cell, scene.notice.text])
