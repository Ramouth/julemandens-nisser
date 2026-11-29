extends SceneTree
## Julemandens nisser: Tryllestaven and its Stjerneskud, as a player meets them.
## 1. A battle with the spell shows the ★ Stjerneskud button; a click casts it:
##    stars fall (orders are refused while they do), every enemy stack loses
##    10 hit points, the log says so in Danish, and the button then counts the
##    rounds down with the engine's reason. Once ready again, S casts it a
##    second time, and that cast animates and hurts again.
## 2. A battle without spells has no button, and S does nothing.
## 3. Auto-battle with the wand casts it more than once.
## 4. On the map: the wand in Alma's bag gives every battle the spell; a cast
##    that kills the last grimling wins, and the spoils screen says where to
##    wear the boots it gave. The notices for a spell item and a wearable item differ,
##    and the hero screen (H) explains both and wears the hat.
## 5. The jul map: named places and the ice cave wear their own pictures, the
##    top bar names the resources in Danish, the sidebar drops what the tool bar
##    has, and there is no Vagthold.
## Run: godot --headless --path godot --script res://tests/spell_smoke.gd

const CombatView = preload("res://scripts/combat.gd")
const BattleReport = preload("res://scripts/battle_report.gd")
const HeroScreen = preload("res://scripts/hero_screen.gd")
const DIR := "user://spell_smoke"
const SPELL := "stjerneskud"
var failures := 0
var waiting: Array[String] = []   # what needs the engine's cooldown (cooldown / cooldown_left in state.spells)

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    create_timer(240).timeout.connect(func(): push_error("Spell smoke timed out"); quit(1))
    _run.call_deferred()

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    check(ClassDB.class_exists("UmmCombat"), "The native combat library loads")
    var spells: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/data/spells.json"))
    var listed: bool = spells is Dictionary and spells.get("spells", []).any(func(spell): return str(spell.get("id", "")) == SPELL)
    check(listed, "The staged spells.json has stjerneskud (run scripts/run_godot.sh --prepare)")
    if listed:
        await _check_cast_and_cooldown()
        await _check_no_spell()
        await _check_auto_battle()
        await _check_map()
        await _check_real_level()
    if not waiting.is_empty(): print("note: waits for the engine's spell cooldown: " + "; ".join(waiting))
    print("Spell smoke: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
    quit(1 if failures else 0)

# ---------------------------------------------------------------- 1. cast, cooldown, recast

func _battle(guards: Array, army: Array, spells: Array, speed := 0.02) -> Control:
    var view: Control = CombatView.new()
    root.add_child(view)
    await process_frame
    view.animation_speed = speed
    var encounter := {"guards": guards, "reward": "", "layout": "field", "seed": 3, "spells": spells}
    check(view.begin(army, encounter, "Grimlinger"), "The battle starts: " + view.log_view.get_parsed_text().right(200))
    return view

## Finishes deployment with the real button, then waits for the player's turn.
func _player_turn(view: Control, timeout_ms := 10000) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while Time.get_ticks_msec() < deadline and view.state.get("result", "") == "ongoing" \
            and (view.busy or view._deploying() or not view.state.get("player_turn", false)):
        if not view.busy and view._deploying() and view.begin_button.visible: view.begin_button.pressed.emit()
        await process_frame

func _enemy_hp(view: Control) -> Dictionary:
    var out := {}
    for unit in view.state.get("units", []):
        if not unit.get("player", false) and int(unit.count) > 0: out[str(unit.key)] = int(unit.hp)
    return out

func _spell_button(view: Control) -> Button:
    var buttons: Array = view.spell_buttons()
    return buttons[0] if not buttons.is_empty() else null

func _check_cast_and_cooldown() -> void:
    var view := await _battle([{"id": "grimling", "count": 30}, {"id": "stor_grimling", "count": 12}, {"id": "kul_grimling", "count": 10}],
        [{"id": "julebuk", "count": 120}], [SPELL], 1.0)
    check(view.log_view.get_parsed_text().contains("tasten S"), "The battle's short help names the spell and its key")
    check(view.log_view.get_parsed_text().split("\n", false).size() <= 4, "The opening help is a few short lines")
    await _player_turn(view)
    var button := _spell_button(view)
    check(button != null and button.is_visible_in_tree(), "A battle with Tryllestaven shows the spell button")
    if button == null: return
    await process_frame
    var spell: Dictionary = view.spells()[0]
    check(button.text.begins_with("★ Stjerneskud"), "The button is named ★ Stjerneskud: " + button.text)
    check(button.tooltip_text.contains(str(spell.get("description", "?"))), "Its tooltip is the spell's description")
    check(not button.disabled and spell.get("usable", false), "On the player's turn it can be cast")
    var before := _enemy_hp(view)
    var round_cast := int(view.state.get("round", 1))
    var active := str(view.state.get("active", ""))
    await _click(button)
    # The stars fall: no order goes through while they do.
    await _until(func(): return view.board.spell_playing, 2000)
    check(view.board.spell_playing and view.busy, "Clicking the button plays the shooting stars")
    var layer: Node = view.board.get_node_or_null("SpellLayer")
    check(layer != null and layer.find_children("Star", "Polygon2D", true, false).size() >= before.size(), "A star falls onto every enemy stack")
    check(_spell_button(view) != null and _spell_button(view).disabled, "The spell button is shut while it plays")
    check(not view.issue("defend"), "Orders are refused while the stars fall")
    await _key(KEY_S)
    check(not view.cast_spell(SPELL), "A second cast is refused while the first plays")
    await _until(func(): return not view.busy, 6000)
    check(view.board.spells_played == 1, "The animation played once (%d)" % view.board.spells_played)
    var after := _enemy_hp(view)
    for key in before:
        var lost: int = int(before[key]) - int(after.get(key, 0))
        check(lost == mini(10, int(before[key])), "Every enemy stack loses 10 hit points: %s lost %d" % [key, lost])
    var log: String = view.log_view.get_parsed_text()
    check(log.contains("Alma kaster Stjerneskud!") and log.contains("Grimlinger: 10 skade"), "The log says it in Danish: " + log.right(240))
    check(str(view.state.get("active", "")) == active, "The active stack keeps its turn")
    button = _spell_button(view)
    spell = view.spells()[0]
    check(button != null and button.disabled and not spell.get("usable", true), "After the cast the button is shut")
    var reason: String = str(spell.get("reason", ""))
    check(not reason.is_empty() and button.tooltip_text.contains(reason), "Its tooltip gives the engine's Danish reason: " + reason)
    if not spell.has("cooldown_left"):
        waiting.append("the button's countdown, and the recast after 5 rounds")
        check(false, "state.spells carries cooldown_left (the rebuilt native library)")
        view.queue_free()
        return
    var cooldown := int(spell.get("cooldown", 0))
    check(cooldown == 5 and int(spell.cooldown_left) == 5, "Stjerneskud cools down for 5 rounds: %s" % str(spell))
    check(reason.begins_with("Stjerneskud er klar igen om"), "The reason counts the rounds: " + reason)
    check(button.text.contains("klar om 5 runder"), "The button counts the rounds down: " + button.text)
    # Defend round after round until it is ready again.
    var deadline := Time.get_ticks_msec() + 60000
    while Time.get_ticks_msec() < deadline and view.state.result == "ongoing" and not view.spells()[0].get("usable", false):
        await _player_turn(view)
        if view.spells()[0].get("usable", false) or view.state.result != "ongoing": break
        var left := int(view.spells()[0].get("cooldown_left", 0))
        check(_spell_button(view).disabled and _spell_button(view).text.contains("klar om %d runde" % left), "The countdown is on the button: " + _spell_button(view).text)
        view.issue("defend")
        await process_frame
    await _player_turn(view)
    check(view.state.result == "ongoing", "The battle lasts until the spell is ready again")
    if view.state.result != "ongoing":
        view.queue_free()
        return
    check(int(view.state.round) == round_cast + cooldown, "Ready again in round %d (now round %d)" % [round_cast + cooldown, int(view.state.round)])
    button = _spell_button(view)
    check(button != null and not button.disabled, "The button opens again when it is ready")
    view.animation_speed = 0.05
    before = _enemy_hp(view)
    await _key(KEY_S)
    await _until(func(): return not view.busy, 6000)
    check(view.board.spells_played == 2, "S casts it a second time, and it animates again (%d)" % view.board.spells_played)
    after = _enemy_hp(view)
    for key in before:
        check(int(before[key]) - int(after.get(key, 0)) == mini(10, int(before[key])), "The second cast hurts every stack again: " + key)
    view.queue_free()
    await process_frame

# ---------------------------------------------------------------- 2. no spell

func _check_no_spell() -> void:
    var view := await _battle([{"id": "grimling", "count": 6}], [{"id": "nisse", "count": 20}], [])
    await _player_turn(view)
    check(view.spells().is_empty() and view.spell_buttons().is_empty() and not view._spell_box.visible, "A battle without spells shows no spell button")
    check(not view.log_view.get_parsed_text().contains("Stjerneskud"), "…and its help does not mention one")
    var before := _enemy_hp(view)
    await _key(KEY_S)
    await _until(func(): return not view.busy, 2000)
    check(_enemy_hp(view) == before and view.board.spells_played == 0, "S casts nothing without the wand")
    view.queue_free()
    await process_frame

# ---------------------------------------------------------------- 3. auto-battle

func _check_auto_battle() -> void:
    var view := await _battle([{"id": "stor_grimling", "count": 160}, {"id": "grimling", "count": 300}],
        [{"id": "julebuk", "count": 150}, {"id": "nisse", "count": 200}], [SPELL])
    await _player_turn(view)
    view.auto_button.button_pressed = true
    await _until(func(): return view.board.spells_played >= 2 or view.state.get("result", "") != "ongoing", 90000)
    check(view.board.spells_played >= 2, "Auto-battle with the wand casts Stjerneskud more than once (%d casts, round %d, %s)" % [
        view.board.spells_played, int(view.state.get("round", 0)), str(view.state.get("result", ""))])
    if view.board.spells_played < 2 and not view.spells().is_empty() and not view.spells()[0].has("cooldown_left"):
        waiting.append("auto-battle recasting")
    view.auto_button.button_pressed = false
    await _until(func(): return not view.busy, 4000)
    view.queue_free()
    await process_frame

# ---------------------------------------------------------------- 4 and 5. the map

const START := Vector2i(0, 0)
const GUARD := Vector2i(1, 0)

func _write_map() -> String:
    var tiles: Array = []
    for q in range(-4, 5):
        for r in range(maxi(-4, -q - 4), mini(4, -q + 4) + 1):
            var rim := (absi(q) + absi(r) + absi(q + r)) / 2 == 4
            tiles.append({"q": q, "r": r, "terrain": "forest" if rim else "snow", "passable": not rim, "moveCost": 1.0})
    var path := DIR.path_join("julenat.json")
    _write(path, {"version": 1, "name": "Julenat", "ground": "snow", "start": {"q": START.x, "r": START.y}, "tiles": tiles, "objects": [
        {"q": GUARD.x, "r": GUARD.y, "type": "guard", "name": "Grimlinger"},
        {"q": -2, "r": 0, "type": "quest_giver", "name": "Nissehytten"},
        {"q": 2, "r": -2, "type": "quest_giver", "name": "Julemandens værksted"},
        {"q": -1, "r": 2, "type": "quest_giver", "name": "Vejskiltet"},
        {"q": 0, "r": -3, "type": "crystal_mine", "name": "Isgrotten"},
        {"q": -3, "r": 1, "type": "pickup", "name": "Løse iskrystaller", "kind": "crystal"},
        {"q": 3, "r": 0, "type": "quest_giver", "name": "Et sted uden billede"}]})
    _write(DIR.path_join("julenat.encounters.json"), {"objects": {
        "Grimlinger": {"guards": [{"id": "grimling", "count": 1}], "reward": {}, "item": "julemandens_stoevler"}}})
    return path

func _write(path: String, value: Variant) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify(value, "  "))
    file.close()

func _check_map() -> void:
    var scene: Node2D = load("res://scenes/desert.tscn").instantiate()
    scene.get_node("Map").map_path = _write_map()
    root.add_child(scene)
    await process_frame
    await process_frame
    if scene.adventure == null:
        check(false, "The fixture map starts")
        return
    scene.dialogue.skip_all()
    _check_sites(scene)
    _check_top_bar(scene)
    await _check_sidebar(scene)
    # The notices: a spell item tells what it casts, a wearable item where to wear it.
    check(scene.item_notice("tryllestav", "Tryllestaven").begins_with("Du fandt Tryllestaven! Nu kan du kaste Stjerneskud i kamp."),
        "A spell item's notice names the spell: " + scene.item_notice("tryllestav", "Tryllestaven"))
    check(scene.item_notice("nissehue", "Nissehuen").begins_with("Du fandt Nissehuen! Tag den på under Alma og ting (H)"),
        "A wearable item's notice says where to wear it: " + scene.item_notice("nissehue", "Nissehuen"))
    check(scene.item_notice("julemandens_luffer", "Julemandens luffer").contains("Tag dem på"), "Plural gloves are 'dem'")
    var reply: Dictionary = JSON.parse_string(scene.adventure.add_item("tryllestav"))
    check(reply.get("ok", false), "Alma gets the wand: " + str(reply.get("error", "")))
    scene._apply_state(reply)
    scene._say(reply)
    await _until(func(): return scene.dialogue.is_speaking(), 2000)
    var said := str(scene.dialogue.current.get("text", "")) if scene.dialogue.is_speaking() else ""
    check(said.begins_with("Du fandt Tryllestaven! Nu kan du kaste Stjerneskud i kamp."), "Finding the wand on the map says what it does: " + said)
    var portrait := str(scene.dialogue.current.get("portrait", "")) if scene.dialogue.is_speaking() else ""
    check(portrait == "item.tryllestav" and Art.has_own_art(portrait), "The find shows the wand's own picture: " + portrait)
    scene.dialogue.skip_all()
    check(scene.state.get("army_bonus", {}).get("spells", []).has(SPELL), "The wand in the bag gives the army the spell: %s" % str(scene.state.get("army_bonus", {})))
    await _check_hero_screen(scene)
    # The fight: the wand's spell kills the last grimling, and the find is explained.
    scene.army = [{"id": "nisse", "count": 10}]
    scene.state.battle_companions = []
    scene.fog.reveal([[GUARD.x, GUARD.y]])
    check(scene.travel_to(GUARD), "Alma walks to the grimlings")
    await _until(func(): return is_instance_valid(scene.battle), 8000)
    var battle: Control = scene.battle
    check(battle != null, "The grimlings fight")
    if battle == null:
        scene.queue_free()
        return
    battle.animation_speed = 0.05
    await _player_turn(battle)
    var button := _spell_button(battle)
    check(button != null and not button.disabled, "A map battle with the wand in the bag has the spell")
    if button != null:
        await _click(button)
        await _until(func(): return battle.state.get("result", "") != "ongoing" and not battle.busy, 6000)
        check(battle.state.get("result", "") == "victory", "Stjerneskud kills the last grimling and wins the battle: " + str(battle.state.get("result", "")))
        check(battle.board.spells_played == 1 and battle.return_button.visible and not battle._spell_box.visible, "The battle ends cleanly: the stars played, the spell button is gone, the way back is offered")
        check(battle.log_view.get_parsed_text().contains("hele gruppen er ude"), "The log tells the stack is gone")
        await _click(battle.return_button)
        await _until(func(): return scene.screens.top() != null and scene.screens.top().get_script() == BattleReport, 4000)
        var spoils: Control = null
        for i in 3:
            var top: Control = scene.screens.top()
            if top == null or top.get_script() != BattleReport: break
            if top.kind == "spoils":
                spoils = top
                break
            var depth: int = scene.screens.depth()
            await _click(top.continue_button)
            await _until(func(): return scene.screens.depth() != depth or scene.screens.top() == null or scene.screens.top().kind == "spoils", 2000)
        check(spoils != null, "The victory's spoils screen shows the boots")
        if spoils != null:
            var note: Label = spoils.find_child("Note", true, false)
            var picture: TextureRect = spoils.find_child("Picture", true, false)
            check(picture != null and picture.texture == Art.texture("item.julemandens_stoevler") and Art.has_own_art("item.julemandens_stoevler"), "The spoils card shows the boots' own picture")
            check(note != null and note.text == "Du fandt Julemandens støvler! Tag dem på under Alma og ting (H), så hjælper de hele flokken.", "The spoils say where to wear the boots: " + (note.text if note else "?"))
            await _click(spoils.continue_button)
    scene.queue_free()
    await process_frame

## The Julenat level itself, when staged: its four places wear their pictures.
func _check_real_level() -> void:
    var level := "res://content/maps/jul_1_julenat.json"
    if not FileAccess.file_exists(level):
        print("note: %s is not staged; the real level's site art was not checked" % level)
        return
    var view: Node2D = load("res://scripts/map_view.gd").new()
    view.map_path = level
    root.add_child(view)
    await process_frame
    var expect := {"Nissehytten": "object.site.nissehytten", "Julemandens værksted": "object.site.julemandens_vaerksted",
        "Vejskiltet": "object.site.vejskiltet", "Isgrotten": "object.crystal_mine.jul"}
    var found := 0
    for cell: Vector2i in view.data.objects:
        var name := str(view.data.objects[cell].get("name", ""))
        if not expect.has(name): continue
        found += 1
        check(view.object_texture(view.data.objects[cell]) == expect[name], "Julenat's %s wears %s" % [name, expect[name]])
    check(found == expect.size(), "Julenat has all four places (%d)" % found)
    view.queue_free()
    await process_frame

func _check_hero_screen(scene: Node2D) -> void:
    var reply: Dictionary = JSON.parse_string(scene.adventure.add_item("nissehue"))
    scene._apply_state(reply)
    scene.dialogue.skip_all()
    await _key(KEY_H)
    var screen: Control = scene.screens.top()
    check(screen != null and screen.get_script() == HeroScreen, "H opens Alma's page")
    if screen == null or screen.get_script() != HeroScreen: return
    await process_frame
    var pack: Node = screen._pack
    check(pack.has_node("tryllestav") and pack.has_node("nissehue"), "Both finds wait in the bag")
    check(_has_text(pack, "Tryllestaven") and _has_text(pack, "Nissehuen  ·  hue"), "The bag names them in Danish")
    for id in ["nissehue", "tryllestav", "julemandens_luffer", "julemandens_stoevler"]:
        check(Art.has_own_art("item." + id) and Art.texture("item." + id) != Art.placeholder("item." + id), "The %s has its own icon" % id)
    for id in ["nissehue", "tryllestav"]:
        var icon: TextureRect = pack.get_node_or_null("%s/Icon" % id)
        check(icon != null and icon.texture == Art.texture("item." + id), "The bag row of the %s shows its icon" % id)
    screen._describe("tryllestav")
    check(screen._detail.get_parsed_text().contains("kaste Stjerneskud") and screen._detail.get_parsed_text().contains("rygsækken"), "The wand's page says it casts Stjerneskud from the bag: " + screen._detail.get_parsed_text())
    check(screen._detail_picture.visible and screen._detail_picture.texture == Art.texture("item.tryllestav"), "The wand's page shows its picture")
    screen._describe("nissehue")
    check(screen._detail.get_parsed_text().contains("+1 forsvar") and screen._detail.get_parsed_text().contains("har den på"), "The hat's page says it helps only when worn: " + screen._detail.get_parsed_text())
    var defense := int(scene.state.get("army_bonus", {}).get("defense", 0))
    var wear: Button = pack.get_node("nissehue/Wear")
    await _click(wear)
    await process_frame
    check(screen._message.text == "Alma har nu Nissehuen på.", "Tag på puts the hat on: " + screen._message.text)
    var slot: Button = screen._doll.get_node_or_null("helm")
    check(slot != null and slot.icon == Art.texture("item.nissehue"), "The worn hat shows on its slot")
    check(int(scene.state.get("army_bonus", {}).get("defense", 0)) == defense + 1, "Worn, the hat gives +1 forsvar")
    check(scene.state.get("army_bonus", {}).get("spells", []).has(SPELL), "The wand still gives the spell from the bag")
    await _key(KEY_ESCAPE)
    await process_frame
    check(not is_instance_valid(screen) or scene.screens.top() != screen, "Esc closes Alma's page")
    if is_instance_valid(screen) and scene.screens.top() == screen: screen.finished.emit({})
    await process_frame

func _check_sites(scene: Node2D) -> void:
    var expect := {"Nissehytten": "object.site.nissehytten", "Julemandens værksted": "object.site.julemandens_vaerksted",
        "Vejskiltet": "object.site.vejskiltet", "Isgrotten": "object.crystal_mine.jul"}
    for cell: Vector2i in scene.data.objects:
        var landmark: Dictionary = scene.data.objects[cell]
        var name := str(landmark.get("name", ""))
        if expect.has(name):
            var id: String = scene.map_view.object_texture(landmark)
            check(id == expect[name] and Art.has_own_art(id), "%s wears its own picture: %s" % [name, id])
            var sprite: Sprite2D = scene.map_view.anchors[cell].get_child(0)
            check(sprite.texture == Art.texture(expect[name]) and sprite.texture != Art.texture("object.quest_giver.north"), "%s is drawn with it on the map" % name)
        elif name == "Et sted uden billede":
            check(scene.map_view.object_texture(landmark) == "object.quest_giver.north", "A place without its own picture keeps its type's art")
    check(scene.map_view.site_art_id("Julemandens værksted") == "object.site.julemandens_vaerksted" and scene.map_view.site_art_id("") == "", "Site art ids are the name's slug")
    check(scene._site_text(Vector2i(-3, 1), scene.data.objects[Vector2i(-3, 1)]).contains("iskrystaller"), "A crystal pickup says iskrystaller: " + scene._site_text(Vector2i(-3, 1), scene.data.objects[Vector2i(-3, 1)]))

func _check_top_bar(scene: Node2D) -> void:
    # The jul game has guld and iskrystaller; the rest only shows if there is any.
    for resource in ["Wood", "Stone", "Obsidian"]:
        scene.state.treasury[resource] = 0
        scene.state.income[resource] = 0
    scene.state.treasury["Crystal"] = 3
    scene._update_turn_hud()
    var bar: String = scene._treasury_label.text
    check(bar.begins_with("Guld ") and bar.contains("Iskrystaller "), "The top bar has Guld and Iskrystaller: " + bar)
    check(not bar.contains("Krystal ") and not bar.contains("Obsidian"), "…not the old names: " + bar)
    check(not bar.contains("Træ") and not bar.contains("Sten") and not bar.contains("Kul"), "Resources at 0 with no income stay out of the bar: " + bar)
    scene.state.treasury["Obsidian"] = 2
    scene._update_turn_hud()
    check(scene._treasury_label.text.contains("Kul 2"), "Kul shows once there is some: " + scene._treasury_label.text)

func _check_sidebar(scene: Node2D) -> void:
    # The fit itself is checked on the campaign's HUD (jul_theme_smoke); this map has no campaign.
    var content: Control = scene.get_node("HUD/Layout/Sidebar/Scroll").get_child(0)
    for twin in ["Grid", "Center", "Overview"]:
        check(not content.get_node(twin).visible, "The map's tool bar has %s; the sidebar leaves it out" % twin)
    # Standing on a dwelling Alma holds: the jul map has no garrisons.
    scene.state.owners = [[scene.hero.cell.x, scene.hero.cell.y, 1]]
    scene._update_expedition()
    check(not scene._garrison_button.visible and not scene.open_garrison(), "No Vagthold button (or R) on the jul map")
    check(not scene.get_node("HUD/Layout/Footer").text.contains("vagthold"), "The key hints leave out R vagthold")
    scene.state.owners = []
    scene._update_expedition()
    for name in ["Hero", "Party", "Quests"]:
        var button: Control = content.get_node_or_null(name)
        check(button != null and button.visible, "The sidebar keeps " + name)
    await process_frame

# ---------------------------------------------------------------- helpers

func _has_text(node: Node, text: String) -> bool:
    for label in node.find_children("*", "Label", true, false):
        if text in label.text: return true
    return false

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
    await process_frame
    var point := control.get_global_transform_with_canvas() * (control.size / 2)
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
