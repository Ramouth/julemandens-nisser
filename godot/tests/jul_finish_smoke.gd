extends SceneTree
## Julemandens nisser can be finished: the real Julenat level, from the main
## menu's "Nyt spil" to the end screen, played through the game's own screens.
## The route is the demo bot's (godot/native/build/demo_bot, hasty style): its
## GOAL lines name the places it heads for, in order, and nothing here names one.
## Along the way this test does what the bot does at each stop: it recruits
## everyone a held hut offers (highest tier first), wears everything in the
## bag before a fight, takes the first answer a story choice accepts, and lets
## the game fight every battle (auto-battle). Every message, scene, pop-up and
## report is clicked on as a player would.
## At the end: every main quest done (side quests are optional: neither bot
## route finishes Iskrystaller, so an open one is noted), Grimlingekongen beaten, the end screen with
## the story's own heading and words under the jul ending picture (never the
## Raids cave), the star lit, no English left on it, and no script error.
## Run: godot --headless --path godot --script res://tests/jul_finish_smoke.gd

const ChapterScene = preload("res://scripts/chapter_scene.gd")
const EndScreen = preload("res://scripts/end_screen.gd")
const BattleReport = preload("res://scripts/battle_report.gd")
const TownScreen = preload("res://scripts/town_screen.gd")
const DIR := "user://jul_finish_smoke"
const KING := "Grimlingekongen"
## Words of the old game that must not be left on a Danish end screen.
const ENGLISH := ["Victory", "Defeat", "You ", "The ", "New expedition", "Continue", "Quit", "Main menu", "Day ", "Week ", "Gold ", "MAP COMPLETE", "Expedition"]

var failures := 0
var errors: ErrorCount
var chapter_star_lit := false
var battles := 0
var choice_tries: Dictionary = {}   # choice id -> options tried

class ErrorCount extends Logger:
    var script_errors: Array[String] = []
    func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
        if error_type == ERROR_TYPE_SCRIPT: script_errors.append("%s:%d %s %s" % [file, line, code, rationale])
    func _log_message(_message: String, _error: bool) -> void:
        pass

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    create_timer(170, true, false, true).timeout.connect(func(): push_error("Jul finish smoke timed out"); quit(1))   # real seconds
    _run.call_deferred()

func _run() -> void:
    Engine.time_scale = 8.0   # walks, fades and waits at eight times speed: the same game, sooner
    errors = ErrorCount.new()
    OS.add_logger(errors)
    var route := _bot_route()
    check(route.size() >= 5 and route.back().ends_with(KING), "The demo bot's route ends at %s: %s" % [KING, str(route)])
    if route.size() >= 5: await _play(route)
    check(errors.script_errors.is_empty(), "No script errors on the way: %s" % "\n".join(errors.script_errors.slice(0, 5)))
    print("Jul finish smoke: %s (%d battles)" % ["PASS" if failures == 0 else "FAIL (%d)" % failures, battles])
    quit(1 if failures else 0)

## The bot's stdout as text. On Windows Godot reads a child's output in the ANSI code
## page and keeps the CRLF line ends, so the bot's UTF-8 ("Tabt gavesæk") arrives as
## "Tabt gavesÃ¦k\r": undo both, so the names match the map's.
## Windows-1252's characters for bytes 0x80-0x9F (the UTF-8 of Æ, Ø, Å uses some).
const CP1252 := {0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85, 0x2020: 0x86, 0x2021: 0x87, 0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A, 0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91, 0x2019: 0x92, 0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97, 0x02DC: 0x98, 0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C, 0x017E: 0x9E, 0x0178: 0x9F}

func _bot_text(output: Array) -> String:
    var text := "\n".join(output).replace("\r", "")
    if OS.get_name() == "Windows":
        var bytes := PackedByteArray()
        for i in text.length():
            var code := text.unicode_at(i)
            if code > 255:
                if not CP1252.has(code):
                    return text   # not a code-page reading of UTF-8: leave it
                code = CP1252[code]
            bytes.append(code)
        var redone: String = bytes.get_string_from_utf8()
        if not redone.is_empty(): text = redone
    return text

## The places the demo bot heads for, in order (its GOAL lines: "GOAL day=N <why> <name>").
func _bot_route() -> Array[String]:
    var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
    var bot := repo.path_join("godot/native/build/demo_bot" + (".exe" if OS.get_name() == "Windows" else ""))
    var out: Array[String] = []
    if not FileAccess.file_exists(bot):
        check(false, "The demo bot is built (%s); scripts/build_godot_combat.sh builds it" % bot)
        return out
    var output: Array = []
    var code := OS.execute(bot, [repo, "campaign", repo.path_join("data/campaign.json"), "hasty", "1"], output, true)
    check(code == 0, "The demo bot finishes the campaign (exit %d)" % code)
    for line in _bot_text(output).split("\n"):
        if not line.begins_with("GOAL "): continue
        var words := line.split(" ", false).slice(2)   # past "GOAL" and "day=N"
        out.append(" ".join(words))
    return out

func _cell_named(scene: Node2D, name: String) -> Vector2i:
    for cell: Vector2i in scene.data.objects:
        if str(scene.data.objects[cell].get("name", "")) == name: return cell
    for cell: Vector2i in scene.map_view.concealed:
        if str(scene.map_view.concealed[cell].get("name", "")) == name: return cell
    return Vector2i(-9999, -9999)

## The goal's place: the longest end of the GOAL line that names an object on the map.
func _goal(scene: Node2D, line: String) -> Dictionary:
    var words := line.split(" ")
    for start in range(words.size()):
        var name := " ".join(words.slice(start))
        var cell := _cell_named(scene, name)
        if cell.x != -9999: return {"name": name, "cell": cell, "why": " ".join(words.slice(0, start))}
    return {}

func _play(route: Array[String]) -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    for file in ["campaign.save.json", "campaign_map.save.json", "campaign.resolved.json"]:
        if FileAccess.file_exists(DIR.path_join(file)): DirAccess.remove_absolute(DIR.path_join(file))
    var game: Node = load("res://scenes/game.tscn").instantiate()
    game.skip_intro = true
    game.save_dir = DIR
    root.add_child(game)
    await process_frame
    await process_frame
    var start: Button = null
    for button in game._menu_layer.find_children("*", "Button", true, false):
        if button.text == "Nyt spil": start = button
    check(start != null, "The main menu offers Nyt spil")
    if start == null: return
    start.pressed.emit()
    await _until(func(): return game.adventure != null, 8000)
    var scene: Node2D = game.adventure
    if scene == null or scene.adventure == null:
        check(false, "Nyt spil starts Julenat: " + str(game.campaign_error))
        return
    check(scene._is_jul(), "Julenat wears the jul package")
    var deadline := Time.get_ticks_msec() + 150000
    for line in route:
        var goal := _goal(scene, line)
        check(not goal.is_empty(), "The bot's goal is a place on the map: " + line)
        if goal.is_empty(): continue
        await _reach(game, scene, goal)
        if Time.get_ticks_msec() > deadline:
            check(false, "Julenat is finished in time (stopped at %s)" % goal.name)
            return
    # The ending: its scene, then the end screen.
    await _settle(game, scene, 20000, true)
    var ending: Control = scene.screens.top()
    check(ending != null and ending.get_script() == EndScreen, "Beating %s ends the game on the end screen (top: %s)" % [KING, ending])
    if ending == null or ending.get_script() != EndScreen: return
    var king := _cell_named(scene, KING)
    check(not scene._guarded(king), "%s is beaten" % KING)
    var quests: Array = scene.state.get("quests", [])
    var main: Array = quests.filter(func(quest): return quest.get("main", false))
    check(not main.is_empty() and main.all(func(quest): return quest.get("done", false)),
        "Every main quest is done: %s" % str(main.filter(func(quest): return not quest.get("done", false)).map(func(quest): return quest.title)))
    check(quests.any(func(quest): return not quest.get("main", false) and quest.get("done", false)), "A side quest was done on the way (Over elven)")
    var open: Array = quests.filter(func(quest): return not quest.get("done", false)).map(func(quest): return str(quest.title))
    if not open.is_empty(): print("note: side quests left open on the bot's hasty route (optional): %s" % ", ".join(open))
    var outcome := _story_ending()
    check(not outcome.is_empty() and ending.heading == str(outcome.get("heading", "")) and ending.body == str(outcome.get("body", "")),
        "The end screen has the story's own ending: '%s' / '%s'" % [ending.heading, ending.body])
    var picture: TextureRect = ending.find_child("Illustration", true, false)
    check(picture != null and picture.texture == Art.texture("screen.victory.jul") and Art.has_own_art("screen.victory.jul"), "The end screen shows Alma and Julemanden (the jul ending picture)")
    check(picture == null or picture.texture != Art.texture("screen.victory"), "…not the Raids cave")
    var night: Node = ending.find_child("WinterNight", true, false)
    check(chapter_star_lit and night != null and night.star_lit, "The star is lit again (the ending scene and the end screen)")
    var english: Array = []
    for label in ending.find_children("*", "Label", true, false) + ending.find_children("*", "Button", true, false):
        for word in ENGLISH:
            if word in str(label.text): english.append(str(label.text))
    check(english.is_empty(), "No English on the end screen: %s" % str(english))
    check(battles >= 5, "The way there was fought, not skipped (%d battles)" % battles)
    game.queue_free()
    await process_frame

## The ending the level's triggers give (heading, body), read from the staged level.
func _story_ending() -> Dictionary:
    var triggers: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/maps/jul_1_julenat.triggers.json"))
    if not triggers is Dictionary: return {}
    for trigger in triggers.get("triggers", []):
        for action in trigger.get("do", []):
            if action is Dictionary and action.has("ending"): return action.ending
    return {}

## Goes to the goal's place and does what is there; a guard is done when it is beaten.
func _reach(game: Node, scene: Node2D, goal: Dictionary) -> void:
    var cell: Vector2i = goal.cell
    var guard: bool = str(scene.map_view.object_at(cell).get("type", "")) == "guard"
    var stood: bool = scene.hero.cell == cell
    for attempt in 60:
        await _settle(game, scene)
        if scene.screens.top() != null and scene.screens.top().get_script() == EndScreen: return
        if guard and not scene._guarded(cell): return
        if not guard and scene.hero.cell == cell and not stood: return
        if stood:   # standing on it: step off, so that coming back is a visit
            stood = false
            if await _step_off(scene): continue
        _wear_everything(scene)
        scene.fog.reveal([[cell.x, cell.y]])
        var before: Vector2i = scene.hero.cell
        if scene.travel_to(cell):
            var walk_end := Time.get_ticks_msec() + 15000
            while scene.hero.moving and Time.get_ticks_msec() < walk_end:   # a find on the way pauses her under its pop-up
                await _pump(scene)
                await process_frame
            await _settle(game, scene)
        if scene.hero.cell == before and not is_instance_valid(scene.battle) and scene.screens.depth() == 0:
            scene.end_day()
            await _until(func(): return not scene.turn_busy, 4000)
    check(false, "Alma reaches %s (%s) from %s" % [goal.name, goal.why, scene.hero.cell])

func _step_off(scene: Node2D) -> bool:
    for direction: Vector2i in UmmMapData.DIRECTIONS:
        var next: Vector2i = scene.hero.cell + direction
        if not scene.data.tiles.has(next) or not scene.data.is_passable(next) or scene.data.objects.has(next) or scene._guarded(next): continue
        if scene.travel_to(next):
            await _until(func(): return not scene.hero.moving, 4000)
            return scene.hero.cell == next
    return false

## The bot wears everything in the bag before a fight.
func _wear_everything(scene: Node2D) -> void:
    for id in scene.state.get("backpack", []):
        var reply: Dictionary = scene.equip(str(id))
        if reply.get("ok", false): scene._apply_state(reply)

## Answers whatever the game shows until it waits for the next order.
func _settle(game: Node, scene: Node2D, timeout_ms := 60000, until_end := false) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    var quiet := 0
    while Time.get_ticks_msec() < deadline:
        var top: Control = scene.screens.top()
        if top != null and top.get_script() == EndScreen: return
        if await _pump(scene): quiet = 0
        elif scene.hero.moving or scene.turn_busy or scene.is_playing_story(): quiet = 0
        else:
            quiet += 1
            if quiet > 6 and not until_end: return
        await process_frame

## One answer to what is on screen; false when nothing asked for one.
func _pump(scene: Node2D) -> bool:
    if is_instance_valid(scene.popup):
        scene.popup.choose(0)
        return true
    if scene.dialogue.is_speaking():
        scene.dialogue.skip_all()
        return true
    if is_instance_valid(scene.battle) and scene.screens.top() == scene.battle:
        var battle: Control = scene.battle
        if not battle.has_meta("counted"):
            battle.set_meta("counted", true)
            battles += 1
            battle.animation_speed = 0.01
        if battle.state.get("result", "ongoing") != "ongoing":
            if not battle.busy and battle.return_button.visible: battle.return_button.pressed.emit()
        elif not battle.auto_battle and not battle.busy:
            battle.auto_button.button_pressed = true
        return true
    var top: Control = scene.screens.top()
    if top == null: return false
    match top.get_script():
        ChapterScene:
            if top.star_lit: chapter_star_lit = true
            if not top.choice.is_empty():
                var options: Array = top.choice.get("options", []).filter(func(option): return not option.get("locked", false))
                var id := str(top.choice.get("id", ""))
                var tried := int(choice_tries.get(id, 0))
                choice_tries[id] = tried + 1
                if not options.is_empty(): top.finished.emit({"choice": str(options[tried % options.size()].id)})
            else:
                top.advance()
        BattleReport:
            top.continue_button.pressed.emit()
        TownScreen:
            _recruit_all(scene, top.cell)
            top.finished.emit({})
        _:
            if top.get_script() != EndScreen and top.has_signal("finished"): top.finished.emit({})
    return true

## Everyone a held hut or town offers, highest tier first (the bot's recruit()).
func _recruit_all(scene: Node2D, cell: Vector2i) -> void:
    for town in scene.state.get("towns", []):
        if Vector2i(int(town.cell[0]), int(town.cell[1])) != cell: continue
        var pool: Dictionary = town.get("pool", {})
        var order: Array = pool.keys()
        order.sort_custom(func(a, b): return int(scene.unit_defs.get(a, {}).get("tier", 0)) > int(scene.unit_defs.get(b, {}).get("tier", 0)))
        for id in order:
            for n in range(int(pool[id]), 0, -1):
                if scene.recruit(cell, str(id), n).get("ok", false): break

func _until(condition: Callable, timeout_ms := 8000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while not condition.call() and Time.get_ticks_msec() < deadline:
        await process_frame
