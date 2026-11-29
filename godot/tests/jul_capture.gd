extends SceneTree
## Screenshots of Julemandens nisser's shell and look, for the user to judge. Not part of CI.
## Run (with a display): godot --path godot --position 4000,4000 --script res://tests/jul_capture.gd -- <out_dir>
## Saves (.png): jul_intro_1 … jul_intro_4 (each slide with its last line), jul_intro_title,
## jul_menu, then the real campaign from "Nyt spil": jul_scene_1 … (every frame of the opening
## scene), jul_map_start (at the hero, fog on), jul_recruit (the recruit screen at Nisseboet),
## jul_dialogue (a spoken line with its portrait), jul_map_overview (fog lifted), jul_map_wood
## (close on the Christmas trees and a guard), jul_battle (the first guard, Gavetyvene, at its
## start), jul_spell_1 (the same fight with Tryllestaven: Stjerneskud's stars falling) and
## jul_spell_2 (their impacts), jul_hero (Alma's page with the four gadgets, the hat worn),
## jul_ambush (a forest ambush before it starts: the flank
## board jul_granbaghold, BAGHOLD, snowy trees); and from a tiny fixture map whose ending uses the level's own ending frames:
## jul_ending_1 … (the star lit again), jul_end_screen (with Alma and Julemanden above the words)
## and jul_ending (that picture alone, screen.victory.jul).

const Intro = preload("res://scripts/intro.gd")
const EndScreen = preload("res://scripts/end_screen.gd")
const ChapterScene = preload("res://scripts/chapter_scene.gd")
const DIR := "user://jul_capture"
const CombatView = preload("res://scripts/combat.gd")

func _initialize() -> void:
    create_timer(240).timeout.connect(func(): push_error("Jul capture timed out"); quit(1))
    _run.call_deferred()

func _shot(name: String) -> void:
    for i in 2: await process_frame
    await RenderingServer.frame_post_draw
    var dir: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else OS.get_user_data_dir()
    DirAccess.make_dir_recursive_absolute(dir)
    root.get_texture().get_image().save_png(dir.path_join(name + ".png"))

func _run() -> void:
    DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # an off-screen window is otherwise throttled to about a frame a second
    var intro: Control = Intro.new()
    root.add_child(intro)
    for i in intro.slides.size():
        await create_timer(2.6).timeout          # the slide and its first line have faded in
        for line in intro.slides[i].lines.size() - 1: intro.advance()
        await create_timer(1.4).timeout
        await _shot("jul_intro_%d" % (i + 1))
        intro.advance()
    await create_timer(3.4).timeout
    await _shot("jul_intro_title")
    intro.queue_free()
    await process_frame

    print("intro done at %d ms" % Time.get_ticks_msec())
    DirAccess.make_dir_recursive_absolute(DIR)
    var game: Node = load("res://scenes/game.tscn").instantiate()
    game.skip_intro = true
    game.save_dir = DIR
    root.add_child(game)
    await _shot("jul_menu")
    _button(game._menu_layer, "Nyt spil").pressed.emit()
    await _until(func(): return game.adventure != null)
    var scene: Node2D = game.adventure
    if scene == null or scene.adventure == null:
        push_error("The Julenat level did not start: " + str(game.campaign_error))
        quit(1)
        return
    # The opening scene, frame by frame.
    await _until(func(): return game.screens.top() != null and game.screens.top().get_script() == ChapterScene, 3000)
    await _frames(game, "jul_scene_%d")
    await _until(func(): return game.screens.depth() == 0)
    scene.dialogue.skip_all()
    scene._set_zoom(0.9, scene._map_focus(), false)
    scene.center_hero()
    await _shot("jul_map_start")
    # Nisseboet: taking it opens its recruit screen; the nisser's line waits under it.
    var hut := _object(scene, "Nisseboet")
    if scene.travel_to(hut):
        await _until(func(): return not scene.hero.moving and game.screens.depth() > 0, 15000)
        await _shot("jul_recruit")
        while game.screens.depth() > 0:
            game.screens.top().finished.emit({})
            await process_frame
        if scene.dialogue.is_speaking(): await _shot("jul_dialogue")
        scene.dialogue.skip_all()
    else:
        push_warning("No route to Nisseboet: " + scene.notice.text)
    scene.fog.visible = false
    scene.fit_map()
    await _shot("jul_map_overview")
    var guard := _object(scene, "Gavetyvene")
    scene._set_zoom(1.6, scene._map_focus(), false)
    scene.camera.position = UmmMapData.cell_to_world(guard) - (scene._map_focus() - scene.get_viewport_rect().size * 0.5) / scene.camera.zoom
    scene.camera.force_update_scroll()
    await _shot("jul_map_wood")
    # The first fight, as the map would start it.
    var landmark: Dictionary = scene.data.objects[guard]
    var entry: Dictionary = scene._encounter_entry(landmark)
    scene.start_battle({"guards": scene._encounters_for(landmark), "reward": "", "layout": entry.get("layout", "field"), "seed": 1},
        str(landmark.name), func(_result): pass)
    await create_timer(1.5).timeout
    await _shot("jul_battle")
    await _spell(scene._encounters_for(landmark), scene.army.duplicate(true))
    await _ambush(scene.army.duplicate(true))
    await _hero_page(game, scene)
    game.queue_free()
    await process_frame
    print("level done at %d ms" % Time.get_ticks_msec())
    await _ending()
    print("all done at %d ms" % Time.get_ticks_msec())
    quit()

## The first fight again, with Tryllestaven: the spell button, then Stjerneskud
## mid-fall (jul_spell_1) and as the stars strike (jul_spell_2).
func _spell(guards: Array, army: Array) -> void:
    var layer := CanvasLayer.new()
    layer.layer = 100   # above the game's screens, which hold the first fight
    root.add_child(layer)
    var view: Control = CombatView.new()
    layer.add_child(view)
    await process_frame
    if not view.begin(army, {"guards": guards, "reward": "", "layout": "field", "seed": 1, "spells": ["stjerneskud"]}, "Gavetyvene"):
        push_warning("The spell battle did not start")
        layer.queue_free()
        return
    view.animation_speed = 0.3
    var deadline := Time.get_ticks_msec() + 15000
    while Time.get_ticks_msec() < deadline and (view.busy or view._deploying() or not view.state.get("player_turn", false)):
        if not view.busy and view._deploying(): view.begin_button.pressed.emit()
        await process_frame
    view.animation_speed = 1.0
    if view.spell_buttons().is_empty() or not view.cast_spell("stjerneskud"):
        push_warning("Stjerneskud could not be cast for the capture")
        layer.queue_free()
        return
    await create_timer(0.38).timeout
    await _shot("jul_spell_1")
    await _until(func(): return view.board.find_child("Sparkles", true, false) != null, 3000)
    await create_timer(0.12).timeout
    await _shot("jul_spell_2")
    await _until(func(): return not view.busy, 5000)
    layer.queue_free()
    await process_frame

## Alma's page (H) with the four jul gadgets: the hat worn, the rest in the bag, the wand described.
func _hero_page(game: Node, scene: Node2D) -> void:
    if is_instance_valid(scene.battle):
        scene.battle.finished.emit({"result": "retreat", "survivors": scene.army.duplicate(true), "rewards": []})
        await process_frame
    while game.screens.depth() > 0:
        game.screens.top().finished.emit({})
        await process_frame
    for id in ["nissehue", "tryllestav", "julemandens_luffer", "julemandens_stoevler"]:
        scene._apply_state(JSON.parse_string(scene.adventure.add_item(id)))
    scene.dialogue.skip_all()
    scene._apply_state(scene.equip("nissehue"))
    if not scene.open_hero():
        push_warning("The hero page did not open")
        return
    await process_frame
    var page: Control = game.screens.top()
    page._describe("tryllestav")
    await _shot("jul_hero")
    page.finished.emit({})
    await process_frame

## A hidden guard's fight as it springs: the flank board (jul_granbaghold once
## staged, else the old forest corridor), the enemy first, the trees in snow.
func _ambush(army: Array) -> void:
    var layouts: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/data/combat_layouts.json"))
    var board := "corridor_ambush"
    if layouts is Dictionary and layouts.get("layouts", []).any(func(l): return str(l.get("id", "")) == "jul_granbaghold"): board = "jul_granbaghold"
    else: push_warning("jul_granbaghold is not staged; jul_ambush shows corridor_ambush")
    var layer := CanvasLayer.new()
    layer.layer = 100
    root.add_child(layer)
    var view: Control = CombatView.new()
    layer.add_child(view)
    await process_frame
    view.board.snowy = true
    if view.begin(army, {"guards": [{"id": "grimling", "count": 12}, {"id": "stor_grimling", "count": 3}], "reward": "", "layout": board, "seed": 2}, "Granbagholdet"):
        await create_timer(0.8).timeout
        await _shot("jul_ambush")
    else:
        push_warning("The ambush battle did not start")
    layer.queue_free()
    await process_frame

## A tiny snow map whose only landmark ends the game with the level's own ending.
func _ending() -> void:
    var level: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/maps/jul_1_julenat.triggers.json"))
    var ending := {"id": "done", "heading": "Glædelig jul", "body": "", "frames": [{"scene": "road", "text": "…"}, {"scene": "home", "text": "…"}]}
    if level is Dictionary:
        for trigger in level.get("triggers", []):
            for action in trigger.get("do", []):
                if action.has("ending"): ending = action.ending
    var tiles: Array = []
    for q in range(-3, 4):
        for r in range(maxi(-3, -q - 3), mini(3, -q + 3) + 1):
            var rim := (absi(q) + absi(r) + absi(q + r)) / 2 == 3
            tiles.append({"q": q, "r": r, "terrain": "forest" if rim else "snow", "passable": not rim, "moveCost": 1.5})
    DirAccess.make_dir_recursive_absolute(DIR.path_join("end"))
    _write(DIR.path_join("end/map.json"), {"version": 1, "name": "Julenat", "ground": "grass", "start": {"q": 0, "r": 0}, "tiles": tiles,
        "objects": [{"q": 1, "r": 0, "type": "quest_giver", "name": "Julemandens værksted"}]})
    _write(DIR.path_join("end/map.triggers.json"), {"start_companions": [], "triggers": [
        {"id": "end", "when": {"event": "visit", "name": "Julemandens værksted"}, "do": [{"ending": ending}]}]})
    _write(DIR.path_join("end/campaign.json"), {"chapters": [{"id": "jul", "title": "Julemandens nisser", "maps": [
        {"id": "jul.end", "title": "Julenat", "map": "map.json", "triggers": "map.triggers.json", "max_level": 1}]}]})
    var game: Node = load("res://scenes/game.tscn").instantiate()
    game.skip_intro = true
    game.campaign_path = DIR.path_join("end/campaign.json")
    game.save_dir = DIR.path_join("end")
    root.add_child(game)
    await process_frame
    game._menu_layer.queue_free()   # the menu is not part of this picture
    if not game.new_campaign():
        push_warning("The ending fixture did not start: " + str(game.campaign_error))
        return
    var scene: Node2D = game.adventure
    scene.dialogue.skip_all()
    scene.travel_to(Vector2i(1, 0))
    await _until(func(): return game.screens.top() != null and game.screens.top().get_script() == ChapterScene, 10000)
    await _frames(game, "jul_ending_%d")
    await _until(func(): return game.screens.top() != null and game.screens.top().get_script() == EndScreen, 5000)
    await _shot("jul_end_screen")
    # The ending picture on its own, as the game draws it (nearest filtering, fitted to the window).
    var picture := TextureRect.new()
    picture.texture = Art.texture("screen.victory.jul")
    picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    var backdrop := ColorRect.new()
    backdrop.color = Color("0e1a2e")
    var layer := CanvasLayer.new()
    layer.layer = 100
    root.add_child(layer)
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    picture.set_anchors_preset(Control.PRESET_FULL_RECT)
    layer.add_child(backdrop)
    layer.add_child(picture)
    await _shot("jul_ending")
    layer.queue_free()
    game.queue_free()
    await process_frame

## Shoots every frame of the story scene on top, turning them as a player would.
func _frames(game: Node, pattern: String) -> void:
    var number := 1
    while game.screens.top() != null and game.screens.top().get_script() == ChapterScene and number < 12:
        var view: Control = game.screens.top()
        await create_timer(0.8).timeout     # the words fade in
        await _shot(pattern % number)
        number += 1
        view.advance()
        await process_frame

func _object(scene: Node2D, name: String) -> Vector2i:
    for cell: Vector2i in scene.data.objects:
        if str(scene.data.objects[cell].get("name", "")) == name: return cell
    return scene.hero.cell

func _button(node: Node, text: String) -> Button:
    for button in node.find_children("*", "Button", true, false):
        if button.text == text: return button
    return null

func _until(condition: Callable, timeout_ms := 8000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame

func _write(path: String, value: Variant) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify(value, "  "))
    file.close()
