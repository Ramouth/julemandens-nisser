extends Node2D

const NO_CELL := Vector2i(9999, 9999)
@onready var map_view: Node2D = $Map
@onready var overlay: Node2D = $RouteOverlay
@onready var hero: Node2D = $Hero
@onready var camera: Camera2D = $Camera
@onready var sidebar: VBoxContainer = $HUD/Layout/Sidebar/Scroll/Content
@onready var notice: Label = $HUD/Layout/Notice

var data: UmmMapData
var _dragging := false
## The camera follows Alma: when she walks into the outer quarter of the map
## view it pans smoothly to bring her back to the middle. A hand pan (drag,
## arrow keys) holds it still until she sets off again.
const FOLLOW_MARGIN := 0.25
var follow_paused := false
var _following := false
var _hover := NO_CELL
var _preview: Array[Vector2i] = []
const ZOOM_MIN := 0.10
const ZOOM_MAX := 2.5
var _zoom_target := 0.75
var _zoom_tween: Tween
var _zoom_readout: Label
var _map_tools: PanelContainer
var _grid_button: CheckButton
const STARTING_ARMY := [{"id": "woad_runner", "count": 24}, {"id": "cruth_slinger", "count": 10}, {"id": "painted_blade", "count": 3}]
const ChapterScene = preload("res://scripts/chapter_scene.gd")
var _story_screen: Control
var _gate_dismissed := false
var _gate_button: Button

const EndScreen = preload("res://scripts/end_screen.gd")
## Fixed passage seed for tests; -1 picks a random old mine per expedition.
var passage_seed := -1
## Unit and item definitions the session reads (tests point it at a fixture copy).
var data_dir := "res://content/data"
var unit_names: Dictionary = {}
var unit_defs: Dictionary = {}
var item_defs: Dictionary = {}
var spell_defs: Dictionary = {}   # spells.json by id: the names an item's grantsSpells give
var _xp_title: Label
var _xp_bar: ProgressBar
var _xp_detail: Label
var _last_xp := -1
var _last_level := 1
var _chest_panel: Control
## The open HoMM3-style pop-up (site found, mine claimed, chest choice), if any.
var popup: Control
var _popup_queue: Array[Dictionary] = []
const TownScreen = preload("res://scripts/town_screen.gd")
const MapPopup = preload("res://scripts/map_popup.gd")
const HeroScreen = preload("res://scripts/hero_screen.gd")
const GatePuzzle = preload("res://scripts/gate_puzzle.gd")
const DialoguePanel = preload("res://scripts/dialogue_panel.gd")
const QuestLog = preload("res://scripts/quest_log.gd")
const GarrisonScreen = preload("res://scripts/garrison_screen.gd")
const PartyScreen = preload("res://scripts/party_screen.gd")
const TreeScreen = preload("res://scripts/tree_screen.gd")
const WorldScreen = preload("res://scripts/world_screen.gd")
const BattleReport = preload("res://scripts/battle_report.gd")
## While a battle's close is being handled, the story waits in its queue: the
## result and spoils screens go in front of it.
var _holding := false
var _battle_title := ""
var _garrison_button: Button
var _town_button: Button
var dialogue: PanelContainer
var quest_log: PanelContainer
var _offer_box: VBoxContainer
var _held_story: Array = []  # story events from a journey, played on arrival
## The engine's story events ("story" in every reply), played strictly in the
## order the actions ran: lines and notices in the dialogue panel, scenes (and a
## battle's result and spoils screens) full-screen. Entries are {"line": {...}}
## for the dialogue panel, {"frames": [...]} for a scene, {"report": ...} for a
## result screen.
var _story_queue: Array = []
var _story_busy := ""   # "" | "screen" (a scene or report is up) | "dialogue" (the panel is speaking)
var _scene_screen: Control
var _scene_epoch := 0   # bumped when queued story is dropped: waiters stand down
## Emitted when no scene or result screen is up or queued (lines may still play).
signal scenes_done
## Emitted when every queued story event has been shown, lines included.
signal story_done
var _rival_sprites: Dictionary = {}  # rival id -> Node2D on the map
var _quest_count := 0
const CombatView = preload("res://scripts/combat.gd")
const FogOverlay = preload("res://scripts/fog_overlay.gd")
const RESOURCES := ["Gold", "Wood", "Stone", "Obsidian", "Crystal"]
## What the player reads for the engine's ids (the ids themselves never change).
## The engine's resource labels (Resources.h): guld, træ, sten, kul, iskrystaller.
const RESOURCE_NAMES := {"Gold": "Guld", "Wood": "Træ", "Stone": "Sten", "Obsidian": "Kul", "Crystal": "Iskrystaller"}
## Always in the top bar; the others only once there is some, or some coming in.
const RESOURCES_SHOWN := ["Gold", "Crystal"]
const PICKUP_NAMES := {"gold": "guld", "wood": "træ", "stone": "sten", "obsidian": "kul", "crystal": "iskrystaller", "gave": "en julegave"}
const TERRAIN_NAMES := {"snow": "Sne", "grass": "Græs", "forest": "Skov", "mountain": "Bjerg", "highland": "Højland",
    "swamp": "Sump", "sand": "Sand", "dune": "Klit", "river": "Flod", "lake": "Sø", "oasis": "Oase", "rock": "Klippe",
    "ruins": "Ruiner", "wall": "Mur", "obsidian": "Obsidian"}
## Native rules (calendar, movement points, fog, ownership). Null if the extension is missing.
var adventure: RefCounted
var state: Dictionary = {}
var fog: Node2D
var _pending_steps: Array = []
var _destination := NO_CELL
## HoMM3 routes: the first click plans (the route stays drawn), a second click
## on the same hex sets off; Esc or a right-click cancels. Kept across days
## until the hero gets there.
var _planned := NO_CELL
var _right_press := Vector2.ZERO
var _calendar_label: Label
var _treasury_label: Label
var _moves_label: Label
var _end_day_button: Button
## Mirrors the native session's army; assigning pushes it to the session.
var army: Array = STARTING_ARMY.duplicate(true):
    set(value):
        army = value
        if adventure != null and not _mirroring:
            state = JSON.parse_string(adventure.set_army(JSON.stringify(value)))
var _mirroring := false   # true while `army` is copied from a snapshot (no push back)
var cleared_dungeons: Dictionary = {}
var battle: Control
## Injected by game.gd; when the scene runs alone (tests, F6) it makes its own.
var screens: ScreenStack
var game_root: Node
var _enter_button: Button
var _army_label: Label
var _restart_button: Button
var encounter: Dictionary = {}
## Campaign mode (set by game.gd): the native session that holds the campaign,
## and this map's entry {id, title, max_level, map, encounters, triggers}.
## Null when the scene runs on its own map_path (tests, F6).
var campaign: RefCounted
var campaign_map: Dictionary = {}
var campaign_save_path := "user://campaign.save.json"
## A map save to restore once the map is built (Continue); "" starts it fresh.
var resume_save := ""
## The campaign_advance reply once this map's ending has moved the campaign on.
var _campaign_step: Dictionary = {}

func _ready() -> void:
    camera.make_current()   # the previous map's camera may still be leaving the tree
    if screens == null:
        screens = ScreenStack.new()
        screens.name = "Screens"
        screens.base = self
        add_child(screens)
    data = map_view.data
    if not data.error.is_empty():
        notice.text = data.error
        set_process(false)
        set_process_unhandled_input(false)
        return
    overlay.data = data
    overlay.reparent(map_view)
    overlay.z_index = 10  # legible above scenery, below unexplored fog
    map_view.move_child(overlay, map_view.get_node("Scenery").get_index())
    # Reparent into the native Y-sorted scenery layer: feet decide occlusion.
    hero.reparent(map_view.get_node("Scenery"))
    fog = FogOverlay.new()
    fog.name = "Fog"
    fog.z_index = 20
    fog.data = data
    fog.margin = map_view.margin
    fog.void_colour = map_view.backdrop()
    fog.shroud_colour = map_view.art_theme.colour_or("shroud", fog.shroud_colour)
    map_view.add_child(fog)
    if not _start_adventure():
        return
    hero.place_at(_hero_cell())
    hero.entered_cell.connect(_entered_cell)
    hero.journey_finished.connect(_journey_finished)
    sidebar.get_node("Grid").toggled.connect(_toggle_grid)
    sidebar.get_node("Center").pressed.connect(center_hero)
    sidebar.get_node("Overview").pressed.connect(fit_map)
    # The map's tool bar has the grid, Find Alma and the whole map: the sidebar keeps
    # the room for the orders, so every button fits at 1920 x 1011 without scrolling.
    for twin in ["Grid", "Center", "Overview"]: sidebar.get_node(twin).hide()
    sidebar.add_theme_constant_override("separation", 6)
    sidebar.get_node("Portrait").custom_minimum_size.y = 76
    sidebar.get_node("Inspection").custom_minimum_size.y = 62
    sidebar.get_node("Route").custom_minimum_size.y = 40
    sidebar.get_node("Portrait").texture = Art.texture("hero.portrait")
    encounter = JSON.parse_string(FileAccess.get_file_as_string("res://content_source/dungeon_encounter.json"))
    var units: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_dir.path_join("units.json")))
    if units is Dictionary:
        for unit in units.units:
            unit_names[unit.id] = unit.name
            unit_defs[unit.id] = unit
    var items: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_dir.path_join("items.json")))
    if items is Dictionary:
        for item in items.items: item_defs[item.id] = item
    var spell_list: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_dir.path_join("spells.json")))
    if spell_list is Dictionary:
        for spell in spell_list.get("spells", []): spell_defs[spell.id] = spell
    map_view.art_theme.apply_ui($HUD/Layout)
    _build_expedition_controls()
    _build_turn_hud()
    $HUD/Layout/Header/Text/Title.text = data.title
    _apply_state(state)
    _quest_count = state.get("quests", []).size()
    _say(state)
    get_viewport().size_changed.connect(_resize_hud)
    _resize_hud()
    _build_map_tools()
    _entered_cell(hero.cell)
    fit_map()
    if campaign != null:
        notice.text = "%s. Tryk Q for at se dine opgaver." % str(campaign_map.get("title", data.title))
        if not resume_save.is_empty() and _map_save_matches(resume_save): _load_map_save(resume_save)
        else: _write_saves()   # each map's start is a Continue point

func _start_adventure() -> bool:
    if campaign != null: return _start_campaign_map()
    if not ClassDB.class_exists("UmmAdventure"):
        notice.text = "Spillets regler mangler. Byg spillet igen med ./scripts/run_godot.sh."
        set_process(false)
        set_process_unhandled_input(false)
        return false
    adventure = ClassDB.instantiate("UmmAdventure")
    var encounters: String = str(map_view.map_path).get_basename() + ".encounters.json"
    var triggers: String = str(map_view.map_path).get_basename() + ".triggers.json"
    var passage: int = passage_seed if passage_seed >= 0 else randi() % 1000000
    state = JSON.parse_string(adventure.start(ProjectSettings.globalize_path(map_view.map_path),
        ProjectSettings.globalize_path(data_dir),
        ProjectSettings.globalize_path(encounters) if FileAccess.file_exists(encounters) else "", passage,
        ProjectSettings.globalize_path(triggers) if FileAccess.file_exists(triggers) else ""))
    _quest_count = 0
    if not state.get("ok", false):
        notice.text = "Spillet kunne ikke starte: " + str(state.get("error", "ukendt fejl"))
        set_process(false)
        set_process_unhandled_input(false)
        return false
    var intro: Array = state.get("story", [])
    if state.get("map_start_army", false): _mirror_army()   # the map sets the company it starts with
    else: army = army  # push the expedition's army into the new session (replaces state)
    state.story = intro + state.get("story", [])
    return true

## Starts (or restarts) the campaign's current map with the carried company.
## The first map, carrying nothing yet, gets the expedition's starting army.
func _start_campaign_map() -> bool:
    adventure = campaign
    var seed: int = passage_seed if passage_seed >= 0 else randi() % 1000000
    state = JSON.parse_string(adventure.campaign_start_map(seed))
    _quest_count = 0
    if not state.get("ok", false):
        notice.text = "%s kunne ikke starte: %s" % [str(campaign_map.get("title", "Kortet")), str(state.get("error", "ukendt fejl"))]
        set_process(false)
        set_process_unhandled_input(false)
        return false
    var intro: Array = state.get("story", [])
    var carried: bool = state.get("campaign", {}).get("state", {}).get("carried", false)
    if carried or state.get("map_start_army", false): _mirror_army()   # the carried company, or the map's own start army
    else: army = army
    state.story = intro + state.get("story", [])
    return true

## Takes the session's army as the expedition's, without pushing it back.
func _mirror_army() -> void:
    _mirroring = true
    army = state.army.duplicate(true)
    _mirroring = false

## Called by the town screen. Returns the native reply (ok/error + snapshot).
func recruit(town: Vector2i, unit_id: String, count: int) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.recruit(town.x, town.y, unit_id, count))
    if reply.get("ok", false):
        state = reply
        army = reply.army.duplicate(true)
        _say(reply)
        _update_turn_hud()
        _update_expedition()
    return reply

## Called by the town screen: build in the town on `town` (one per day).
func build(town: Vector2i, building_id: String) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.build(town.x, town.y, building_id))
    if reply.get("ok", false):
        state = reply
        _say(reply)
        _update_turn_hud()
        _update_expedition()
    return reply

## Called by the town screen's marketplace.
func trade(give: String, get: String, amount: int) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.trade(give, get, amount))
    if reply.get("ok", false):
        state = reply
        _update_turn_hud()
    return reply

func trade_quote(give: String, get: String, amount: int) -> int:
    return int(JSON.parse_string(adventure.trade_quote(give, get, amount)).get("received", 0))

## Called by the garrison screen. Returns the native reply.
func transfer(site: Vector2i, unit_id: String, count: int, to_garrison: bool) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.transfer(site.x, site.y, unit_id, count, to_garrison))
    if reply.get("ok", false):
        state = reply
        army = reply.army.duplicate(true)
        _update_expedition()
    return reply

## Called by the party screen. Returns the native reply.
func station(id: String, stay: bool) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.station(id, stay))
    if reply.get("ok", false):
        _apply_state(reply)
        _say(reply)
    return reply

## Companions riding with the hero (not governing a town, not left behind).
func riding_count() -> int:
    return state.get("specials", []).filter(func(sc): return sc.get("stationed") == null).size()

func can_govern() -> bool:
    return _owned_town(hero.cell) and data.objects.get(hero.cell, {}).get("type", "") == "town"

func open_party() -> bool:
    if hero.moving or is_instance_valid(battle): return false
    var screen := PartyScreen.new()
    screen.host = self
    screens.push(screen, func(_result: Dictionary):
        _apply_state(state)
        _update_expedition())
    return true

## The commander's path (K): chosen at level 2; each level adds its next skill.
func open_tree() -> bool:
    if hero.moving or is_instance_valid(battle) or not _tree_open(): return false
    var screen := TreeScreen.new()
    screen.host = self
    screens.push(screen, func(_result: Dictionary):
        _apply_state(state)
        _update_expedition())
    return true

## The realm (M): the King's old realm as far as the player has learned it.
func open_world() -> bool:
    if hero.moving or is_instance_valid(battle): return false
    var screen := WorldScreen.new()
    screen.name = "WorldScreen"
    screen.host = self
    screens.push(screen)
    return true

func choose_path(id: String) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.choose_path(id))
    if reply.has("day"): _apply_state(reply)
    return reply

func open_hero() -> bool:
    if hero.moving or is_instance_valid(battle): return false
    var screen := HeroScreen.new()
    screen.host = self
    screens.push(screen, func(_result: Dictionary):
        _apply_state(state)
        _update_expedition())
    return true

## Called by the hero screen: the commander's paper doll.
func equip(item_id: String) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.equip(item_id))
    if reply.get("ok", false): state = reply
    return reply

func unequip(slot: String) -> Dictionary:
    var reply: Dictionary = JSON.parse_string(adventure.unequip(slot))
    if reply.get("ok", false): state = reply
    return reply

func open_garrison() -> bool:
    if _is_jul(): return false   # no rival bands on the jul map: R and the button are off
    if hero.moving or is_instance_valid(battle) or not _owned_site(hero.cell): return false
    var screen := GarrisonScreen.new()
    screen.host = self
    screen.cell = hero.cell
    screen.title = str(data.objects.get(hero.cell, {}).get("name", "Vagthold"))
    screens.push(screen, func(_result: Dictionary):
        _apply_state(state)
        _update_expedition())
    return true

func _owned_site(cell: Vector2i) -> bool:
    for o in state.get("owners", []):
        if o[0] == cell.x and o[1] == cell.y: return int(o[2]) == 1
    return false

func open_town() -> bool:
    if hero.moving or is_instance_valid(battle) or not _owned_town(hero.cell): return false
    var screen := TownScreen.new()
    screen.host = self
    screen.cell = hero.cell
    var landmark: Dictionary = data.objects.get(hero.cell, {})
    if landmark.get("type", "") == "dwelling":
        screen.view_art = map_view.object_texture(landmark)
        screen.eyebrow_text = "HYTTE  ·  NYE VENNER HVER UGE"
        screen.can_build = false
    elif data.ground == "grass" and Art.has_art("screen.town_varenhold"):
        screen.view_art = "screen.town_varenhold"
    screens.push(screen, func(_result: Dictionary):
        _apply_state(state)
        _update_expedition())
    return true

func _owned_town(cell: Vector2i) -> bool:
    for town in state.get("towns", []):
        if town.cell[0] == cell.x and town.cell[1] == cell.y: return int(town.owner) == 1
    return false

func _hero_cell() -> Vector2i:
    return Vector2i(state.hero[0], state.hero[1])

## The path screen has something to offer only where the commander can reach
## level 2 (a path is chosen there); on a map capped at level 1 it stays shut.
func _tree_open() -> bool:
    var hp: Dictionary = state.get("hero_progress", {})
    return int(hp.get("cap", hp.get("max", 10))) >= 2

## True on a snow map (the jul package): Christmas scenes, Christmas wording.
func _is_jul() -> bool:
    return map_view.art_theme.config.get("id", "") == "jul"

## The old game's world screen (M) stays in the code and its smoke test, but this
## game has no realm to show: no button, no key, unless a test turns it on.
var show_realm := false:
    set(value):
        show_realm = value
        var button: Node = sidebar.get_node_or_null("Realm") if sidebar != null else null
        if button != null: button.visible = value

## A terrain id as the player reads it; on a snow map the wood is a wood of Christmas trees.
func _terrain_name(terrain: String) -> String:
    if terrain == "forest" and map_view.art_theme.config.get("id", "") == "jul": return "Juletræer"
    return str(TERRAIN_NAMES.get(terrain, terrain.capitalize()))

func _apply_state(next: Dictionary) -> void:
    state = next
    if next.get("army") is Array and not _same_army(next.army, army):   # the story gave or took troops
        _mirroring = true
        army = next.army.duplicate(true)
        _mirroring = false
    fog.apply(state)
    map_view.set_opened(state.get("opened", []))
    var ruled: Dictionary = {}
    for c in state.get("ruled_out", []): ruled[Vector2i(c[0], c[1])] = true
    map_view.mark_ruled_out(ruled)
    _update_offers()
    var quests: Array = state.get("quests", [])
    if quests.size() > _quest_count and _quest_count > 0:
        notice.text = "Ny opgave: %s  (tryk Q for at se dine opgaver)" % quests[-1].title
    _quest_count = quests.size()
    if quest_log != null and quest_log.visible: quest_log.show_quests(quests, state.get("lore", []), _quest_progress())
    var guarded: Dictionary = {}
    for c in state.get("guarded", []): guarded[Vector2i(c[0], c[1])] = true
    map_view.set_cleared_guards(guarded)
    for cell: Vector2i in map_view.anchors:
        var anchor: Node2D = map_view.anchors[cell]
        var badge := anchor.get_node_or_null("GuardCount") as Label
        if guarded.has(cell) and badge == null:
            badge = Label.new()
            badge.name = "GuardCount"
            badge.position = Vector2(-80, -100)
            badge.size.x = 160
            badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            badge.add_theme_font_size_override("font_size", 17)
            badge.add_theme_color_override("font_color", Color("ffe2a0"))
            badge.add_theme_color_override("font_outline_color", Color("191610"))
            badge.add_theme_constant_override("outline_size", 6)
            anchor.add_child(badge)
        if badge != null:
            var count := 0
            for stack in _encounters_for(data.objects.get(cell, {})):
                count += int(stack.count)
            badge.text = "%d fjender" % count
            badge.visible = guarded.has(cell) and fog.is_explored(cell)
    map_view.remove_objects(state.get("vanished", []))
    map_view.mark_sites(state.get("sites", []))
    _show_xp_gain()
    _announce_levels(next)
    if quest_log != null and quest_log.visible: quest_log.show_quests(quests, state.get("lore", []), _quest_progress())
    _sync_rivals()
    _update_turn_hud()

func _same_army(a: Array, b: Array) -> bool:
    if a.size() != b.size(): return false
    for i in a.size():
        if str(a[i].get("id", "")) != str(b[i].get("id", "")) or int(a[i].get("count", 0)) != int(b[i].get("count", 0)): return false
        if bool(a[i].get("bitten", false)) != bool(b[i].get("bitten", false)): return false   # bitten in battle, or tended in town
    return true

## Each level-up pops up (HoMM3 style): what the level brought, or, at the
## first one, the choice of a path, which opens the path screen.
func _announce_levels(reply: Dictionary) -> void:
    var ups: Array = reply.get("level_ups", [])
    reply.erase("level_ups")          # the same reply is applied again later
    for up in ups:
        var skill := str(up.get("skill", ""))
        var spec := {"title": "NIVEAU %d" % int(up.level), "picture": "hero.portrait"}
        if skill.is_empty() and state.get("tree", {}).get("needs_path", false):
            spec.flavour = "Alma er blevet dygtigere. Nu skal du vælge en vej for hende. Valget kan ikke laves om."
            spec.buttons = ["Vælg en vej"]
            show_popup(spec, func(_choice: int): open_tree.call_deferred())
        elif not skill.is_empty():
            spec.flavour = "Alma bliver dygtigere på sin vej: %s." % str(state.get("tree", {}).get("chosen", "")).capitalize()
            spec.reward = "%s: %s" % [skill, str(up.get("text", ""))]
            show_popup(spec)
        else:
            show_popup(spec)

## Every experience gain floats over the hero; a level-up says what it bought.
func _show_xp_gain() -> void:
    var hp: Dictionary = state.get("hero_progress", {})
    if hp.is_empty(): return
    var xp := int(hp.xp)
    if _last_xp >= 0 and xp > _last_xp:
        var text := "+%d XP" % (xp - _last_xp)
        if int(hp.level) > _last_level:
            text += "   NIVEAU %d!" % int(hp.level)
            notice.text = "Du er nået til niveau %d." % int(hp.level)
        _float_text(text, Color("f0d070") if int(hp.level) == _last_level else Color("ffe9a0"))
    _last_xp = xp
    _last_level = int(hp.level)

func _float_text(text: String, color: Color) -> void:
    if hero == null or map_view == null: return
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color("2a1a10"))
    label.add_theme_constant_override("outline_size", 6)
    label.z_index = 50
    label.position = UmmMapData.cell_to_world(hero.cell) + Vector2(-60, -110)
    label.size = Vector2(160, 30)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_view.add_child(label)
    var tween := label.create_tween()
    tween.tween_property(label, "position:y", label.position.y - 50, 1.6)
    tween.parallel().tween_property(label, "modulate:a", 0.0, 1.6).set_delay(0.6)
    tween.tween_callback(label.queue_free)

## Experience a victory at 'cell' would give (from the native preview), 0 if none.
func _xp_at(cell: Vector2i) -> int:
    for e in state.get("encounter_xp", []):
        if e[0] == cell.x and e[1] == cell.y: return int(e[2])
    return 0

## "reaches level 3" when a gain would cross the next threshold.
func _level_note(gain: int) -> String:
    var hp: Dictionary = state.get("hero_progress", {})
    if hp.is_empty(): return ""
    return "  → niveau %d!" % (int(hp.level) + 1) if int(hp.xp) + gain >= int(hp.next) else ""

## The items the commander carries (the session's "items"), keepsakes aside:
## those have their own shelf on the Hero screen. [{id, name}]
func loot() -> Array:
    var keepsakes: Dictionary = {}
    for keepsake in state.get("keepsakes", []): keepsakes[str(keepsake.id)] = true
    var out: Array = []
    for id in state.get("items", []):
        if keepsakes.has(str(id)): continue
        out.append({"id": str(id), "name": str(item_defs.get(str(id), {}).get("name", str(id).capitalize()))})
    return out

## HoMM3 treasure chest: gold now, or experience for the companions.
func claim_chest(gold: bool) -> bool:
    if state.get("chest") == null: return false
    var reply: Dictionary = JSON.parse_string(adventure.claim_chest(gold))
    _apply_state(reply)
    _say(reply)
    notice.text = str(reply.get("found", ""))
    if is_instance_valid(_chest_panel):
        if _chest_panel == popup: popup = null
        _chest_panel.queue_free()
    _update_expedition()
    return true

func _offer_chest(chest: Dictionary) -> void:
    if is_instance_valid(_chest_panel): return
    var landmark: Dictionary = data.objects.get(hero.cell, {})
    show_popup({"title": str(landmark.get("name", "En kiste")),
        "flavour": "Du åbner den forsigtigt. Indeni ligger der guldmønter og en gammel dagbog.",
        "picture": map_view.object_texture(landmark),
        "buttons": ["Tag guldet  (+%d guld)" % int(chest.gold), "Læs dagbogen  (+%d XP%s)" % [int(chest.xp), _level_note(int(chest.xp))]]},
        func(choice: int): claim_chest(choice == 0))
    _chest_panel = popup

## HoMM3 pop-up: {title, flavour, reward, picture (an Art id; "" for none), buttons}.
## Queued if one is already open; `on_close` receives the chosen button's index.
func show_popup(spec: Dictionary, on_close := Callable()) -> void:
    if is_instance_valid(popup):
        _popup_queue.append({"spec": spec, "on_close": on_close})
        return
    var box := MapPopup.new()
    box.name = "MapPopup"
    box.title = str(spec.get("title", ""))
    box.flavour = str(spec.get("flavour", ""))
    box.reward = str(spec.get("reward", ""))
    var art := str(spec.get("picture", ""))
    if not art.is_empty(): box.picture = Art.texture(art)
    var labels: Array[String] = []
    for text in spec.get("buttons", ["OK"]): labels.append(str(text))
    box.buttons = labels
    box.theme = $HUD/Layout.theme
    box.closed.connect(func(choice: int):
        popup = null
        if on_close.is_valid(): on_close.call(choice)
        if not _popup_queue.is_empty():
            var next: Dictionary = _popup_queue.pop_front()
            show_popup(next.spec, next.on_close)
        elif hero.moving: hero.resume_journey())
    popup = box
    if hero.moving: hero.pause_journey()
    $HUD.add_child(box)

## A site's pop-up from the engine's "Name: what happened" line.
func _site_popup(cell: Vector2i, found: String) -> Dictionary:
    var landmark: Dictionary = data.objects.get(cell, {})
    var name := str(landmark.get("name", ""))
    var body := found.trim_prefix(name + ": ") if not name.is_empty() else found
    var kind := str(landmark.get("kind", ""))
    var flavour := ""
    match str(landmark.get("type", "")):
        "pickup":
            flavour = {"wood": "En stak brænde, pænt stablet under grantræerne.",
                "stone": "Tilhugne sten fra en gammel mur, lige til at tage med.",
                "gold": "Noget glimter i sneen. Det er guld!",
                "crystal": "Iskrystaller glimter i sneen mellem rødderne.",
                "obsidian": "En sæk kul. Den er tung, men den brænder godt.",
                "gave": "En julegave med rød sløjfe. Der står ikke noget navn på.",
                "campfire": "Et forladt bål. Nogen havde travlt med at komme væk og glemte deres ting."}.get(kind, "Her ligger noget, der er værd at tage med.")
        "artifact": flavour = "Halvt begravet ligger der noget og venter på at blive samlet op."
        "mill": flavour = "Mølleren tæller ugens betaling op." if not body.contains("nothing more") else "Mølleren ryster på hovedet: Du har fået ugens betaling."
        "stables": flavour = "Staldmesteren henter friske heste."
        "watchtower": flavour = "Fra toppen af tårnet kan du se langt ud over landet."
        "learning_stone": flavour = "Der er ristet runer dybt i stenen. I læser dem i fakkelskær."
        "obelisk": flavour = "En sort sten, ældre end alle huse her. Der bevæger sig lys under overfladen."
    if not body.is_empty(): body = body.left(1).to_upper() + body.substr(1)
    return {"title": name if not name.is_empty() else "Fundet", "flavour": flavour, "reward": body,
        "picture": map_view.object_texture(landmark) if not landmark.is_empty() else ""}

## What a site does, for the sidebar (HoMM3 right-click text).
func _site_text(cell: Vector2i, landmark: Dictionary) -> String:
    var used := false
    for entry in state.get("sites", []):
        if entry.cell[0] == cell.x and entry.cell[1] == cell.y: used = entry.used
    match str(landmark.get("type", "")):
        "pickup":
            var kind := str(landmark.get("kind", ""))
            if kind == "chest": return "Her er noget godt gemt: guld, eller XP til dig og dine venner."
            if kind == "campfire": return "En forladt lejr: guld og træ."
            if kind == "gave": return "En julegave. Gå hen og pak den op!"
            return "Noget, du kan samle op: %s." % str(PICKUP_NAMES.get(kind, kind))
        "artifact": return "Her ligger noget halvt begravet." + (" (taget)" if used else "")
        "mill":
            var pay := "+500 guld" if landmark.get("kind", "") == "watermill" else "+2 træ, +2 sten"
            return "Giver %s en gang om ugen.%s" % [pay, " Besøgt i denne uge." if used else ""]
        "stables": return "Friske heste: +3 skridt resten af ugen.%s" % [" Brugt i denne uge." if used else ""]
        "watchtower": return "Klatr op og se langt ud over landet.%s" % [" Besøgt." if used else ""]
        "learning_stone": return "Runer, der lærer dig noget: +400 XP, én gang.%s%s" % [_level_note(400) if not used else "", " Læst." if used else ""]
        "obelisk": return "En sort sten med violette årer. Den viser, hvor gangen ikke er.%s" % [" Læst." if used else ""]
        "dwelling":
            var unit := str(unit_names.get(str(landmark.get("kind", "")), str(landmark.get("kind", "")).capitalize()))
            return "En hytte. Når den er din, kan du hente flere herfra hver uge: %s." % unit
    return ""

## Shows war-bands the player can currently see; hides the rest.
func _sync_rivals() -> void:
    var seen: Dictionary = {}
    for rival in state.get("rivals", []):
        var id := int(rival.id)
        seen[id] = true
        var sprite: Node2D = _rival_sprites.get(id)
        if sprite == null:
            sprite = _make_rival_sprite(str(rival.name), str(rival.get("roster", "shariw")))
            _rival_sprites[id] = sprite
        sprite.visible = true
        if not sprite.has_meta("moving"):
            sprite.position = UmmMapData.cell_to_world(Vector2i(rival.cell[0], rival.cell[1]))
    for id in _rival_sprites:
        if not seen.has(id) and not _rival_sprites[id].has_meta("moving"):
            _rival_sprites[id].visible = false

func _make_rival_sprite(title: String, roster: String = "shariw") -> Node2D:
    var anchor := Node2D.new()
    anchor.name = title.validate_node_name()
    map_view.get_node("Scenery").add_child(anchor)
    var shadow := Polygon2D.new()
    var ring := PackedVector2Array()
    for i in 16: ring.append(Vector2(cos(i * TAU / 16) * 22, sin(i * TAU / 16) * 9))
    shadow.polygon = ring
    shadow.color = Color(0.72, 0.25, 0.17, 0.55)
    anchor.add_child(shadow)
    var sprite := Sprite2D.new()
    if roster == "cruths":
        var frame := AtlasTexture.new()
        frame.atlas = Art.texture("hero.idle")
        frame.region = Rect2(0, 0, 64, 64)
        sprite.texture = frame
    else:
        sprite.texture = Art.texture("hero.rival.shariw")
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    sprite.scale = Vector2.ONE if roster == "cruths" else Vector2(0.5, 0.5)
    sprite.position.y = -28
    anchor.add_child(sprite)
    var label := Label.new()
    label.text = title
    label.position = Vector2(-80, 4)
    label.size = Vector2(160, 20)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 12)
    label.add_theme_color_override("font_color", Color("ffb0a0"))
    label.add_theme_color_override("font_outline_color", Color("351810"))
    label.add_theme_constant_override("outline_size", 5)
    anchor.add_child(label)
    return anchor

## Animates the war-band moves the player could see during the Shariw turn.
func _animate_rivals(moves: Array) -> void:
    var tweens: Array[Tween] = []
    for move in moves:
        var sprite: Node2D = _rival_sprites.get(int(move.id))
        if sprite == null:
            sprite = _make_rival_sprite(str(move.get("name", "Fjendeflok")), str(move.get("roster", "shariw")))
            _rival_sprites[int(move.id)] = sprite
        sprite.visible = true
        sprite.set_meta("moving", true)
        var tween := create_tween()
        for c in move.path:
            tween.tween_property(sprite, "position", UmmMapData.cell_to_world(Vector2i(c[0], c[1])), 0.16)
        tween.tween_callback(func(): sprite.remove_meta("moving"))
        tweens.append(tween)
    for tween in tweens:
        if tween.is_running(): await tween.finished
    _sync_rivals()

func _rival_at(cell: Vector2i) -> Dictionary:
    for rival in state.get("rivals", []):
        if rival.cell[0] == cell.x and rival.cell[1] == cell.y: return rival
    return {}

## Ends the scenario when the Shariw sealed the passage.
func _check_lost() -> bool:
    if not state.get("lost", false): return false
    _show_end(false, str(state.get("lost_reason", "")))
    return true

func _guarded(cell: Vector2i) -> bool:
    if not _rival_at(cell).is_empty(): return true
    for c in state.get("guarded", []):
        if c[0] == cell.x and c[1] == cell.y: return true
    return false

func _army_text(stacks: Array) -> String:
    var parts: Array[String] = []
    for stack in stacks: parts.append("%d %s" % [stack.count, unit_names.get(stack.id, str(stack.id).replace("_", " "))])
    return ", ".join(parts)

## Plays what a native reply carries: its "story" events, strictly in the order
## the engine produced them. Lines and notices go to the dialogue panel (the
## player keeps control); a scene takes the screen and waits for the line before
## it to be heard. `shown_items`: ids the spoils screen already showed, whose
## "item" events are not announced again.
func _say(reply: Dictionary, shown_items: Array = []) -> void:
    var skip := shown_items.map(func(id): return str(id))
    for event in reply.get("story", []):
        var entry := _story_entry(event, skip)
        if entry.is_empty(): continue
        # A scene keeps the screen for the lines and scenes right after it, so a
        # moment plays as one sequence instead of cutting back to the map between.
        var last: Dictionary = _story_queue.back() if not _story_queue.is_empty() else {}
        if last.has("frames") and _joins_scene(entry):
            if entry.has("frames"): last.frames = last.frames + entry.frames
            else:
                var picture := str(last.frames.back().get("scene", ""))
                last.frames = last.frames + [{"scene": picture, "speaker": entry.line.speaker, "text": entry.line.text}]
            continue
        _story_queue.append(entry)
    _pump_story()

## Spoken lines and further scenes join an open scene; notices (journal, items,
## companions) stay on the map, where their keys work.
func _joins_scene(entry: Dictionary) -> bool:
    if entry.has("frames"): return true
    return entry.has("line") and not entry.line.has("title") and not str(entry.line.speaker).is_empty()

## What finding a commander's item means for the player, from items.json:
## a spell it grants ("Nu kan du kaste Stjerneskud i kamp."), or that it must be
## worn to help ("Tag den på under Alma og ting (H).").
func item_notice(id: String, name: String) -> String:
    var def: Dictionary = item_defs.get(id, {})
    var granted: Array = []
    for spell in def.get("grantsSpells", []):
        granted.append(str(spell_defs.get(str(spell), {}).get("name", str(spell).capitalize())))
    if not granted.is_empty():
        return "Du fandt %s! Nu kan du kaste %s i kamp. Den virker, bare Alma har den med." % [name, " og ".join(granted)]
    var plural := name.ends_with("er")   # Julemandens luffer, støvler
    return "Du fandt %s! Tag %s på under Alma og ting (H), så hjælper %s hele flokken." % [name, "dem" if plural else "den", "de" if plural else "den"]

## One engine story event as a queue entry ({} = nothing to show).
func _story_entry(event: Dictionary, skip: Array) -> Dictionary:
    match str(event.get("kind", "")):
        "line":
            return {"line": {"speaker": str(event.get("speaker", "")), "text": str(event.get("text", ""))}}
        "scene":
            return {"frames": event.get("frames", [])} if not event.get("frames", []).is_empty() else {}
        "lore":
            return {"line": {"speaker": "", "title": "Dagbog", "portrait": "",
                "text": "Nyt i din dagbog: %s. Tryk Q for at læse det." % str(event.get("title", ""))}}
        "item":
            var id := str(event.get("id", ""))
            if id in skip:
                skip.erase(id)   # the spoils screen showed this one
                return {}
            var keepsake := str(event.get("item_kind", "")) == "keepsake"
            return {"line": {"speaker": "", "title": "Fundet", "portrait": "item." + id,
                "text": "Du fandt: %s. Læs det på Almas side (H)." % str(event.get("name", id)) if keepsake
                    else item_notice(id, str(event.get("name", id)))}}
        "item_lost":
            return {"line": {"speaker": "", "title": "Givet væk", "portrait": "item." + str(event.get("id", "")),
                "text": "Du gav slip på: %s." % str(event.get("name", event.get("id", "")))}}
        "party":
            return {"line": {"speaker": "", "title": "Venner", "portrait": "portrait.companion." + str(event.get("id", "")),
                "text": str(event.get("text", "")) + "  (P: venner)"}}
    return {}

## Shows the next queued story entries: every line up to the next scene goes to
## the dialogue panel; a scene or report waits until the panel has been heard.
func _pump_story() -> void:
    if _holding: return
    while not _story_queue.is_empty():
        var entry: Dictionary = _story_queue[0]
        if entry.has("line"):
            if _story_busy == "screen" or dialogue == null: return
            _story_queue.pop_front()
            dialogue.say([entry.line])
            if _story_busy.is_empty(): _await_dialogue()
            continue
        if not _story_busy.is_empty(): break
        _story_queue.pop_front()
        _open_story_screen(entry)
        return
    if not is_showing_scene(): scenes_done.emit()
    if not is_playing_story(): story_done.emit()

func _await_dialogue() -> void:
    _story_busy = "dialogue"
    var epoch := _scene_epoch
    await dialogue.drained
    if epoch != _scene_epoch: return
    _story_busy = ""
    _pump_story()

func _open_story_screen(entry: Dictionary) -> void:
    _story_busy = "screen"
    var view: Control
    if entry.has("report"):
        view = BattleReport.new()
        view.name = "BattleReport" if entry.report == "result" else "Spoils"
        view.kind = str(entry.report)
        view.record = entry.get("record", {})
        view.spoils = entry.get("spoils", {})
        view.title = _battle_title
        view.unit_names = unit_names
        view.wounded_until = _wounded_days()
    else:
        view = ChapterScene.new()
        view.winter = _is_jul()
        view.outcome = {"frames": entry.get("frames", [])}
        view.heading = _scene_heading()
        view.close_label = "Tilbage til kortet"
    view.theme = $HUD/Layout.theme
    _scene_screen = view
    var epoch := _scene_epoch
    screens.push(view, func(_result: Dictionary):
        if epoch != _scene_epoch: return
        _scene_screen = null
        _story_busy = ""
        _pump_story())

## Companion id -> the day their wound heals, for the result screen.
func _wounded_days() -> Dictionary:
    var out: Dictionary = {}
    for sc in state.get("specials", []):
        if sc.get("wounded", false): out[str(sc.id)] = int(sc.get("wounded_until", 0))
    return out

## True while a story scene (or a battle's result screen) is on screen or waiting to be.
func is_showing_scene() -> bool:
    return _holding or _story_busy == "screen" or _story_queue.any(func(entry): return not entry.has("line"))

## True while any story (a line, a notice, a scene, a report) is on screen or queued.
func is_playing_story() -> bool:
    return _holding or not _story_busy.is_empty() or not _story_queue.is_empty()

## True while a battle's result or spoils screen is on screen or waiting.
func is_showing_report() -> bool:
    if is_instance_valid(_scene_screen) and _scene_screen is BattleReport: return true
    return _story_queue.any(func(entry): return entry.has("report"))

## Queues the result screen (and, after a victory that found anything, the
## spoils screen) ahead of every scene and line the battle set off.
func _report_battle(record: Dictionary, spoils: Dictionary) -> void:
    if not str(record.get("result", "")) in ["victory", "defeat", "retreat"]: return
    for item in spoils.get("items", []):   # what the find does for the player, on its card
        if item is Dictionary and str(item.get("kind", "")) != "keepsake" and not item.has("note"):
            item["note"] = item_notice(str(item.get("id", "")), str(item.get("name", item.get("id", ""))))
    var entries: Array = [{"report": "result", "record": record}]
    var found: bool = not spoils.get("resources", {}).is_empty() or not spoils.get("items", []).is_empty()
    if record.result == "victory" and found: entries.append({"report": "spoils", "spoils": spoils})
    for i in entries.size(): _story_queue.insert(i, entries[i])

## Where the scene happens: the landmark the hero stands on, else the map.
func _scene_heading() -> String:
    var place := ""
    if state.has("hero"): place = str(map_view.object_at(_hero_cell()).get("name", ""))
    if place.is_empty(): place = str(campaign_map.get("title", data.title))
    return place.to_upper()

## Drops story not yet seen (a load or restart replaces the session).
func _drop_scenes() -> void:
    _scene_epoch += 1
    _story_queue.clear()
    _story_busy = ""
    if is_instance_valid(_scene_screen): _scene_screen.finished.emit({})
    _scene_screen = null
    scenes_done.emit()
    story_done.emit()

func _update_offers() -> void:
    if _offer_box == null: return
    for child in _offer_box.get_children(): child.queue_free()
    for offer in state.get("offers", []):
        var button := Button.new()
        button.text = str(offer.label)
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        button.pressed.connect(accept_offer.bind(str(offer.id)))
        _offer_box.add_child(button)

func accept_offer(id: String) -> bool:
    var reply: Dictionary = JSON.parse_string(adventure.accept_offer(id))
    if not reply.get("ok", false):
        notice.text = str(reply.get("error", "Det tilbud findes ikke længere."))
        return false
    _apply_state(reply)
    _say(reply)
    return true

const SAVE_PATH := "user://quicksave.json"
## The map save; in campaign mode game.gd puts it beside the campaign save.
var save_path := SAVE_PATH

func save_game() -> bool:
    if adventure == null or hero.moving or is_instance_valid(battle) or turn_busy: return false
    if state.get("won", false): return false   # the map is over; the campaign has moved on
    var reply := _write_saves()
    notice.text = "Spillet er gemt (F9 henter det igen)." if reply.get("ok", false) else str(reply.get("error", "Spillet kunne ikke gemmes."))
    return reply.get("ok", false)

## The map save, and in campaign mode the campaign's position beside it.
func _write_saves() -> Dictionary:
    var extra := {"cleared_dungeons": cleared_dungeons.keys().map(func(c): return [c.x, c.y])}
    if campaign != null:
        extra["campaign_map"] = str(campaign_map.get("id", ""))
    var reply: Dictionary = JSON.parse_string(adventure.save_game(ProjectSettings.globalize_path(save_path), JSON.stringify(extra)))
    if reply.get("ok", false) and campaign != null:
        reply = JSON.parse_string(campaign.campaign_save(ProjectSettings.globalize_path(campaign_save_path)))
    if not reply.get("ok", false): push_warning("Could not save: " + str(reply.get("error", "")))
    return reply

## True when the map save at `path` was taken on this campaign map.
func _map_save_matches(path: String) -> bool:
    if not FileAccess.file_exists(path): return false
    var save: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return save is Dictionary and str(save.get("extra", {}).get("campaign_map", "")) == str(campaign_map.get("id", ""))

func load_game() -> bool:
    if adventure == null or hero.moving or is_instance_valid(battle) or turn_busy: return false
    if campaign != null and is_instance_valid(game_root):
        return game_root.continue_campaign()   # the save may stand on another map
    return _load_map_save(save_path)

func _load_map_save(path: String) -> bool:
    var reply: Dictionary = JSON.parse_string(adventure.load_game(ProjectSettings.globalize_path(path)))
    if not reply.get("ok", false):
        notice.text = str(reply.get("error", "Spillet kunne ikke hentes."))
        return false
    _gate_dismissed = false
    var extra: Dictionary = reply.get("extra", {})
    cleared_dungeons.clear()
    for c in extra.get("cleared_dungeons", []): cleared_dungeons[Vector2i(c[0], c[1])] = true
    if dialogue != null: dialogue.skip_all()
    _drop_scenes()
    _held_story = []
    for id in _rival_sprites: _rival_sprites[id].queue_free()
    _rival_sprites.clear()
    state = reply
    army = reply.army.duplicate(true)
    state = reply
    _last_xp = -1  # a loaded game is not a gain
    _quest_count = state.get("quests", []).size()
    _apply_state(state)
    hero.place_at(_hero_cell())
    _entered_cell(hero.cell)
    center_hero()
    notice.text = "Spillet er hentet: dag %d i uge %d." % [state.day_of_week, state.week]
    _say(reply)   # story still pending when the game was saved
    return true

func toggle_quest_log() -> void:
    quest_log.visible = not quest_log.visible
    if quest_log.visible: quest_log.show_quests(state.get("quests", []), state.get("lore", []), _quest_progress())

const WOLF_PACKS := ["Hill Wolves", "Den Wolves", "Hermit's Wolves", "Lowland Wolves", "Thornwood Wolves"]

func _quest_progress() -> Dictionary:
    var total := 0
    var remaining := 0
    var packs_remaining := 0
    var every: Dictionary = map_view.concealed.merged(data.objects)   # beaten packs are off the map, but count
    for cell: Vector2i in every:
        var landmark: Dictionary = every[cell]
        if not WOLF_PACKS.has(str(landmark.get("name", ""))): continue
        for stack in _encounter_entry(landmark).get("guards", []):
            total += int(stack.get("count", 0))
        if _guarded(cell):
            packs_remaining += 1
            for stack in _encounters_for(landmark):
                remaining += int(stack.get("count", 0))
    if total == 0: return {}
    return {"wolves": "Ulve tilbage: %d / %d   ·   Flokke tilbage: %d / %d" % [remaining, total, packs_remaining, WOLF_PACKS.size()]}

func _build_turn_hud() -> void:
    dialogue = DialoguePanel.new()
    dialogue.name = "Dialogue"
    $HUD/Layout.add_child(dialogue)
    dialogue.position = Vector2(28, 600)
    quest_log = QuestLog.new()
    quest_log.name = "QuestLog"
    $HUD/Layout.add_child(quest_log)
    quest_log.position = Vector2(40, 170)
    _offer_box = VBoxContainer.new()
    _offer_box.name = "Offers"
    sidebar.add_child(_offer_box)
    sidebar.move_child(_offer_box, sidebar.get_node("Spacer").get_index())
    var commander := Button.new()
    commander.name = "Hero"
    commander.text = "Alma og ting     H"
    commander.pressed.connect(open_hero)
    sidebar.add_child(commander)
    sidebar.move_child(commander, sidebar.get_node("Grid").get_index())
    var tree := Button.new()
    tree.name = "Tree"
    tree.text = "Almas vej     K"
    tree.pressed.connect(open_tree)
    sidebar.add_child(tree)
    sidebar.move_child(tree, sidebar.get_node("Grid").get_index())
    var party := Button.new()
    party.name = "Party"
    party.text = "Venner     P"
    party.pressed.connect(open_party)
    sidebar.add_child(party)
    sidebar.move_child(party, sidebar.get_node("Grid").get_index())
    var realm := Button.new()
    realm.name = "Realm"
    realm.text = "Riget     M"
    realm.pressed.connect(open_world)
    realm.visible = show_realm
    sidebar.add_child(realm)
    sidebar.move_child(realm, sidebar.get_node("Grid").get_index())
    var quests := Button.new()
    quests.name = "Quests"
    quests.text = "Opgaver     Q"
    quests.pressed.connect(toggle_quest_log)
    sidebar.add_child(quests)
    sidebar.move_child(quests, sidebar.get_node("Grid").get_index())
    _calendar_label = $HUD/Layout/Header/Text/Eyebrow
    _treasury_label = Label.new()
    _treasury_label.name = "Treasury"
    _treasury_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _treasury_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _treasury_label.add_theme_font_size_override("font_size", 14)
    $HUD/Layout/Header.add_child(_treasury_label)
    _moves_label = Label.new()
    _moves_label.name = "Moves"
    _moves_label.add_theme_font_size_override("font_size", 13)
    sidebar.add_child(_moves_label)
    sidebar.move_child(_moves_label, sidebar.get_node("Location").get_index() + 1)
    # Experience: always on screen, with what the next level brings.
    _xp_title = Label.new()
    _xp_title.name = "XpTitle"
    _xp_title.add_theme_font_size_override("font_size", 13)
    _xp_title.add_theme_color_override("font_color", Color("f0c870"))
    sidebar.add_child(_xp_title)
    sidebar.move_child(_xp_title, _moves_label.get_index() + 1)
    _xp_bar = ProgressBar.new()
    _xp_bar.name = "XpBar"
    _xp_bar.show_percentage = false
    _xp_bar.custom_minimum_size = Vector2(0, 10)
    var fill := StyleBoxFlat.new()
    fill.bg_color = Color("c9a24a")
    var back := StyleBoxFlat.new()
    back.bg_color = Color(0.2, 0.15, 0.1)
    back.border_color = Color("6b5230")
    back.set_border_width_all(1)
    _xp_bar.add_theme_stylebox_override("fill", fill)
    _xp_bar.add_theme_stylebox_override("background", back)
    sidebar.add_child(_xp_bar)
    sidebar.move_child(_xp_bar, _xp_title.get_index() + 1)
    _xp_detail = Label.new()
    _xp_detail.name = "XpDetail"
    _xp_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _xp_detail.add_theme_font_size_override("font_size", 12)
    _xp_detail.add_theme_color_override("font_color", Color("c8b08a"))
    sidebar.add_child(_xp_detail)
    sidebar.move_child(_xp_detail, _xp_bar.get_index() + 1)
    _end_day_button = Button.new()
    _end_day_button.name = "EndDay"
    _end_day_button.text = "Afslut dagen     E"
    _end_day_button.pressed.connect(end_day)
    sidebar.add_child(_end_day_button)
    sidebar.move_child(_end_day_button, sidebar.get_node("Grid").get_index())
    $HUD/Layout/Footer.text = "PILE / WASD flyt kortet  •  KLIK gå  •  E afslut dagen  •  T gå indenfor  •  %sP venner  •  Q opgaver  •  F5 gem  •  F9 hent" % ("" if _is_jul() else "R vagthold  •  ")

func _update_turn_hud() -> void:
    if not is_instance_valid(_calendar_label): return
    _calendar_label.text = "DAG %d   ·   UGE %d   ·   MÅNED %d" % [state.day_of_week, state.week, state.month]
    var parts: Array[String] = []
    for resource in RESOURCES:
        var net := int(state.income[resource]) - (int(state.get("upkeep", 0)) if resource == "Gold" else 0)
        if not resource in RESOURCES_SHOWN and int(state.treasury[resource]) == 0 and net == 0: continue   # Træ, Sten, Kul: nothing to tell
        var line := "%s %d" % [str(RESOURCE_NAMES.get(resource, resource)), state.treasury[resource]]
        if net != 0:
            line += " (%+d)" % net
        parts.append(line)
    _treasury_label.text = "    ".join(parts)
    _moves_label.text = "Skridt  %.1f / %.0f" % [state.moves, state.moves_max]
    var hp: Dictionary = state.get("hero_progress", {})
    if is_instance_valid(_xp_bar) and not hp.is_empty():
        var span := maxi(1, int(hp.next) - int(hp.prev))
        var needs: bool = state.get("tree", {}).get("needs_path", false)
        var cap := int(hp.get("cap", hp.get("max", 10)))
        var capped := cap < int(hp.get("max", 10))   # this map holds the commander back
        _xp_title.text = "Alma  ·  Niveau %d%s%s" % [int(hp.level), "  ·  højst %d" % cap if capped else "",
            "   ·   vælg din vej (K)" if needs else ""]
        _xp_bar.max_value = span
        _xp_bar.value = int(hp.xp) - int(hp.prev)
        if capped and int(hp.level) >= cap:
            _xp_detail.text = "Niveau %d er det højeste, du kan nå her." % cap
        elif int(hp.level) >= int(hp.get("max", 10)):
            _xp_detail.text = "Du har nået det højeste niveau: %d." % int(hp.level)
        else:
            _xp_detail.text = "%d / %d XP  ·  %d til niveau %d" % [
                int(hp.xp) - int(hp.prev), span, int(hp.next) - int(hp.xp), int(hp.level) + 1]
    var tree_button := sidebar.get_node_or_null("Tree") as Button
    if tree_button != null: tree_button.visible = _tree_open()
    _end_day_button.disabled = hero.moving or is_instance_valid(battle) or turn_busy or _story_blocks_exploration() or state.get("won", false)

## True while the Shariw turn animates; blocks another End Day.
var turn_busy := false

func end_day() -> void:
    if _story_blocks_exploration() or state.get("won", false): return
    if adventure == null or hero.moving or is_instance_valid(battle) or turn_busy: return
    var next: Dictionary = JSON.parse_string(adventure.end_day())
    if not next.get("ok", false): return
    turn_busy = true
    _apply_state(next)
    await _day_transition(str(next.get("tended", "")))
    _say(next)
    var message := "Det er dag %d i uge %d. Din flok er udhvilet." % [state.day_of_week, state.week]
    if state.get("story_choice", {}).get("id", "") == "ushari_at_night":
        message = "Natten falder på. Ushari kommer ad vejen fra vest."
    if not str(next.get("event", "")).is_empty():
        message += " " + str(next.event)
    notice.text = message
    if not str(next.get("tended", "")).is_empty():
        _float_text("De bidte er raske igen", Color("b9e0cc"))
        _update_expedition()
    _inspect(_hover)
    if _check_lost():
        turn_busy = false
        return
    var moves: Array = next.get("rival_moves", [])
    if not moves.is_empty():
        turn_busy = true
        _update_turn_hud()
        await _animate_rivals(moves)
    turn_busy = false
    _update_turn_hud()
    if state.get("encounter") != null and not is_instance_valid(battle):
        _engage()

## `tended`: the town where the bitten were cured tonight ("" if none).
func _day_transition(tended := "") -> void:
    var overlay := ColorRect.new()
    overlay.name = "DayTransition"
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.color = Color(0.02, 0.03, 0.06, 0.65)
    overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    $HUD.add_child(overlay)
    var words := Label.new()
    words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    var new_week := int(state.day_of_week) == 1
    words.text = "UGE %d\nEn ny uge begynder" % int(state.week) if new_week else "DAG %d  ·  UGE %d\nEn ny dag begynder" % [int(state.day_of_week), int(state.week)]
    if state.get("story_choice", {}).get("id", "") == "ushari_at_night":
        words.text = "NATTEN FALDER PÅ\nEn rytter på vejen fra vest"
    if not tended.is_empty():
        words.text += "\n\nDe bidte bliver passet i %s.\nSygdommen er væk." % tended
    words.add_theme_font_size_override("font_size", 32 if new_week else 26)
    words.add_theme_color_override("font_color", Color("edcf91"))
    overlay.add_child(words)
    overlay.modulate.a = 0.0
    var fade := create_tween()
    fade.tween_property(overlay, "modulate:a", 1.0, 0.15)
    fade.tween_interval(0.6 if new_week else 0.3)
    fade.tween_property(overlay, "modulate:a", 0.0, 0.25)
    await fade.finished
    overlay.queue_free()

func _resize_hud() -> void:
    var width := get_viewport_rect().size.x
    $HUD/Layout/Header.offset_right = width - 324.0
    $HUD/Layout/Footer.offset_right = width - 324.0
    $HUD/Layout/Notice.offset_right = width - 324.0

func _process(delta: float) -> void:
    _present_story()
    if is_instance_valid(_zoom_readout): _zoom_readout.text = "%d%%" % roundi(camera.zoom.x * 100.0)
    var direction := Vector2(
        float((Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))) - float((Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))),
        float((Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))) - float((Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))))
    if not direction.is_zero_approx() and not is_instance_valid(popup) and not dialogue.is_speaking() and not quest_log.visible:
        _stop_zoom()
        camera.position += direction.normalized() * 500.0 * delta / camera.zoom.x
        _clamp_camera()
        _hand_pan()
    _follow_hero(delta)
    if _dragging and not (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)):
        _dragging = false
    var screen := get_viewport().get_mouse_position()
    var cell := UmmMapData.world_to_cell(get_global_mouse_position()) if _over_map(screen) else NO_CELL
    if cell != _hover and not hero.moving:
        _inspect(cell)

func _over_map(point: Vector2) -> bool:
    var size := get_viewport_rect().size
    if is_instance_valid(_map_tools) and _map_tools.get_global_rect().has_point(point): return false
    return point.x >= 0 and point.x < size.x - 310 and point.y > 155 and point.y < size.y - 55

func _unhandled_input(event: InputEvent) -> void:
    if is_instance_valid(popup): return   # the pop-up has the player's attention
    if event is InputEventMouseButton:
        if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
            _dragging = event.pressed and _over_map(event.position)
        if event.button_index == MOUSE_BUTTON_RIGHT:   # a right-click (not a drag) cancels the plan
            if event.pressed: _right_press = event.position
            elif event.position.distance_to(_right_press) < 6.0 and _planned != NO_CELL: cancel_route()
        if not event.pressed or not _over_map(event.position):
            return
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            _zoom(1)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _zoom(-1)
        elif event.button_index == MOUSE_BUTTON_LEFT:
            var world_point: Vector2 = get_canvas_transform().affine_inverse() * event.position
            click_cell(UmmMapData.world_to_cell(world_point))
    elif event is InputEventMouseMotion and _dragging:
        _stop_zoom()
        camera.position -= event.relative / camera.zoom
        _clamp_camera()
        _hand_pan()
    elif event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_G:
                sidebar.get_node("Grid").button_pressed = not overlay.show_grid
            KEY_SPACE, KEY_ENTER:
                if dialogue.is_speaking(): dialogue.advance()
                elif event.keycode == KEY_ENTER and _planned != NO_CELL: travel_to(_planned)
                elif event.keycode == KEY_SPACE: center_hero()
            KEY_Q:
                toggle_quest_log()
            KEY_P:
                open_party()
            KEY_H:
                open_hero()
            KEY_K:
                open_tree()
            KEY_M:
                if show_realm: open_world()
            KEY_F5:
                save_game()
            KEY_F9:
                load_game()
            KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
                _zoom(1, _map_focus())
            KEY_MINUS, KEY_KP_SUBTRACT:
                _zoom(-1, _map_focus())
            KEY_HOME:
                fit_map()
            KEY_E:
                end_day()
            KEY_T:
                open_town()
            KEY_R:
                open_garrison()
            KEY_ESCAPE:
                if not hero.moving:
                    if _planned != NO_CELL: cancel_route()
                    elif is_instance_valid(game_root): game_root.open_game_menu()
                    else: _inspect(NO_CELL)

func _inspect(cell: Vector2i) -> void:
    _hover = cell
    overlay.hover = cell
    _preview.clear()
    overlay.reachable = -1
    if map_view.margin.has(cell):
        sidebar.get_node("Inspection").text = "Uden for kortet\nSkoven fortsætter, men din vej går ikke derud."
        sidebar.get_node("Route").text = "Uden for rækkevidde."
    elif not data.tiles.has(cell):
        sidebar.get_node("Inspection").text = "Hold musen over kortet for at se, hvad der er."
        sidebar.get_node("Route").text = "Klik på et felt for at gå derhen."
    elif fog != null and not fog.is_explored(cell):
        sidebar.get_node("Inspection").text = "Ukendt\n[%d, %d]" % [cell.x, cell.y]
        sidebar.get_node("Route").text = "Gå tættere på for at se mere."
    else:
        var tile: Dictionary = data.tiles[cell]
        var terrain := _terrain_name(str(tile.terrain))
        if tile.get("road", false):
            terrain += " · Vej"
        var landmark: Dictionary = data.objects.get(cell, {})
        var heading := str(landmark.get("name", terrain))
        sidebar.get_node("Inspection").text = "%s\n%s · [%d, %d]" % [heading, terrain, cell.x, cell.y]
        var rival := _rival_at(cell)
        if not rival.is_empty():
            sidebar.get_node("Inspection").text = "%s\n%s" % [rival.name, _army_text(rival.army)]
        elif _guarded(cell):
            sidebar.get_node("Inspection").text += "\nBevogtet af: " + _army_text(_encounters_for(landmark))
            for stack in _encounters_for(landmark):
                if "rabid" in unit_defs.get(str(stack.id), {}).get("abilities", []):
                    sidebar.get_node("Inspection").text += "\nGalskab: Et bid kan få dine egne til at gå amok."
                    break
        var xp_here := _xp_at(cell)
        if xp_here > 0:
            var gold := int(_encounter_entry(landmark).get("reward", {}).get("Gold", 0))
            sidebar.get_node("Inspection").text += "\nSejr: %s+%d XP%s" % [
                ("%d guld  ·  " % gold) if gold > 0 else "", xp_here, _level_note(xp_here)]
        var about := _site_text(cell, landmark)
        if not about.is_empty():
            sidebar.get_node("Inspection").text += "\n" + about
        if map_view.is_shut_bridge(cell):
            sidebar.get_node("Inspection").text = "Bro · lukket\n%s" % _bridge_keeper_text(cell)
            sidebar.get_node("Route").text = "Porten er spærret. Du kan ikke komme over endnu."
        elif not data.is_passable(cell):
            sidebar.get_node("Route").text = "Her kan du ikke gå."
        elif cell == hero.cell:
            sidebar.get_node("Route").text = "Her står du."
        else:
            var plan: Dictionary = JSON.parse_string(adventure.preview(cell.x, cell.y))
            for c in plan.path: _preview.append(Vector2i(c[0], c[1]))
            overlay.reachable = int(plan.reachable)
            if _preview.is_empty():
                sidebar.get_node("Route").text = "Der er ingen vej hertil."
            elif plan.reachable >= _preview.size():
                var verb := "angribe" if _guarded(cell) else "gå derhen"
                sidebar.get_node("Route").text = "%d felter · %.1f skridt\nKlik for at %s." % [_preview.size(), plan.cost, verb]
            elif plan.reachable > 0:
                sidebar.get_node("Route").text = "%d felter · %.1f skridt\nI dag når du %d af dem." % [_preview.size(), plan.cost, plan.reachable]
            else:
                sidebar.get_node("Route").text = "%d felter · %.1f skridt\nDu har ikke flere skridt i dag. Afslut dagen (E)." % [_preview.size(), plan.cost]
    overlay.origin = hero.cell
    overlay.path = _preview.duplicate()
    if _planned != NO_CELL and cell != _planned:   # the planned route stays drawn while you look around
        var kept: Dictionary = JSON.parse_string(adventure.preview(_planned.x, _planned.y))
        overlay.path.clear()
        for c in kept.path: overlay.path.append(Vector2i(c[0], c[1]))
        overlay.reachable = int(kept.reachable)
        if not _preview.is_empty(): sidebar.get_node("Route").text += "
(Klik for at vælge denne rute i stedet.)"
    elif _planned != NO_CELL and cell == _planned and not _preview.is_empty():
        sidebar.get_node("Route").text = sidebar.get_node("Route").text.split("\n")[0] + "\nKlik igen (eller Enter) for at gå · Esc fortryder."
    overlay.queue_redraw()

## Who holds a shut bridge: the nearest quest giver within two hexes, named.
func _bridge_keeper_text(cell: Vector2i) -> String:
    for other: Vector2i in data.objects:
        var landmark: Dictionary = data.objects[other]
        var d := other - cell
        if landmark.get("type", "") == "quest_giver" and (absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2 <= 2:
            return "%s passer på porten. Tal med %s for at høre, hvad der åbner den." % [landmark.get("name", "En portvagt"), landmark.get("name", "portvagten")]
    return "Porten er spærret fra den anden side."

## A left click on the map: plan a route there, or set off if it is the planned one.
func click_cell(cell: Vector2i) -> bool:
    if cell == _planned: return travel_to(cell)
    return plan_route(cell)

## Draws a route to `cell` and keeps it until the hero gets there or it is cancelled.
func plan_route(cell: Vector2i) -> bool:
    if hero.moving or is_instance_valid(battle) or turn_busy or is_instance_valid(popup): return false
    _inspect(cell)
    if _preview.is_empty(): return false
    _planned = cell
    _inspect(cell)
    var goal := str(data.objects.get(cell, {}).get("name", "feltet"))
    notice.text = "Ruten til %s er lagt. Klik igen (eller Enter) for at gå. Esc eller højreklik fortryder." % goal
    return true

func cancel_route() -> void:
    if _planned == NO_CELL: return
    _planned = NO_CELL
    notice.text = "Ruten er fortrudt."
    _inspect(_hover)

func travel_to(cell: Vector2i) -> bool:
    if hero.moving or is_instance_valid(battle) or turn_busy or is_instance_valid(popup):
        return false
    _inspect(cell)
    if _preview.is_empty():
        return false
    var reply: Dictionary = JSON.parse_string(adventure.travel(cell.x, cell.y))
    if not reply.get("ok", false):
        return false
    if reply.steps.is_empty():
        if reply.encounter != null:
            state = reply
            _say(reply)
            _engage()
            return true
        notice.text = "Du har ikke skridt nok i dag. Afslut dagen (E) og hvil dig."
        return false
    _pending_steps = reply.steps
    _destination = cell
    _held_story = reply.get("story", [])
    var walked: Array[Vector2i] = []
    for step in reply.steps: walked.append(Vector2i(step.cell[0], step.cell[1]))
    if reply.encounter != null:
        _destination = walked[-1]  # stop beside the guards, then fight
    overlay.path = walked.duplicate()
    overlay.reachable = -1
    notice.text = "På vej…"
    sidebar.get_node("Route").text = "På vej · %d felter" % walked.size()
    state = reply
    follow_paused = false   # she sets off: the camera goes with her again
    hero.follow(walked)
    _update_turn_hud()
    return true

func _entered_cell(cell: Vector2i) -> void:
    if not _at_gate(): _gate_dismissed = false
    if not _pending_steps.is_empty():
        var step: Dictionary = _pending_steps.pop_front()
        fog.reveal(step.revealed)
        if not str(step.capture).is_empty():
            notice.text = "%s er nu din og giver dig noget hver morgen." % step.capture
            var taken: Dictionary = data.objects.get(cell, {})
            if str(taken.get("type", "")) not in ["town", "dwelling"]:   # towns open their own screen
                show_popup({"title": str(step.capture), "flavour": "Nu er %s din. Så længe du har stedet, giver det dig noget hver morgen." % step.capture,
                    "picture": map_view.object_texture(taken)})
        if not str(step.get("found", "")).is_empty():
            notice.text = str(step.found)
            _found_on_journey = true
            show_popup(_site_popup(cell, str(step.found)))
    var landmark: Dictionary = data.objects.get(cell, {})
    sidebar.get_node("Location").text = str(landmark.get("name", "%s · [%d, %d]" % [_terrain_name(str(data.tiles[cell].terrain)), cell.x, cell.y]))
    overlay.origin = cell
    if not overlay.path.is_empty() and overlay.path[0] == cell:
        overlay.path.pop_front()
    overlay.queue_redraw()
    _update_expedition()

var _found_on_journey := false

func _journey_finished() -> void:
    if state.get("encounter") != null or not _held_story.is_empty(): focus_hero()   # it happens where she is
    elif not hero_in_comfort() and not follow_paused: _following = true   # a long walk that ended near the edge
    var captured := notice.text.ends_with("banner.") or _found_on_journey
    _found_on_journey = false
    _apply_state(state)
    if hero.cell == _planned or state.get("encounter") != null:
        _planned = NO_CELL           # arrived, or the road was barred: the plan is done
    if _check_lost(): return
    if not _held_story.is_empty():
        _say({"story": _held_story})
        _held_story = []
    if state.get("encounter") != null:
        _engage()
        return
    if state.get("chest") != null:
        _offer_chest(state.chest)
        return
    var object: Dictionary = data.objects.get(hero.cell, {})
    if captured and object.get("type", "") == "dwelling" and hero.cell == _destination:
        open_town.call_deferred()  # a freshly taken dwelling shows its recruits at once
    if hero.cell != _destination:
        notice.text = "Du har ikke flere skridt, så I slår lejr. Afslut dagen (E) for at gå videre."
    elif not captured:
        match object.get("type", ""):
            "town":
                notice.text = "%s · Der er lys i vinduerne." % object.name
                if _owned_town(hero.cell): open_town.call_deferred()
            "dwelling":
                notice.text = "%s · Nogen kigger nysgerrigt ud." % object.name
                if _owned_town(hero.cell): open_town.call_deferred()
            "dungeon": notice.text = "%s · En kold vind kommer fra den lukkede indgang." % object.name
            "artifact": notice.text = "%s · Der er kun et hul i jorden tilbage." % object.name
            "old_mine": notice.text = "%s · Skakten er tom og kold. Dybt nede er der noget, der trækker vejret, langsomt." % object.name
            "quest_giver":
                notice.text = ("%s · Her er en gammel indskrift. Du har skrevet den ned i din dagbog." if str(object.name).ends_with("Rune Stone") else "%s · En forladt lejr. Se i dagbogen, hvad du fandt.") % object.name
            "guard": notice.text = "%s · Bålet er koldt. Her er ingen lige nu." % object.name
            _: notice.text = "Du er fremme. Hvor vil du hen nu?"
    _hover = NO_CELL
    _inspect(hero.cell)
    _update_expedition()

func _build_expedition_controls() -> void:
    sidebar.add_theme_constant_override("separation", 6)
    sidebar.get_node("Portrait").custom_minimum_size.y = 76
    sidebar.get_node("Inspection").custom_minimum_size.y = 62
    sidebar.get_node("Route").custom_minimum_size.y = 40
    sidebar.get_node("Portrait").custom_minimum_size.y = 55
    sidebar.get_node("Inspection").custom_minimum_size.y = 48
    sidebar.get_node("Route").custom_minimum_size.y = 42
    _army_label = Label.new()
    _army_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _army_label.add_theme_font_size_override("font_size", 13)
    sidebar.add_child(_army_label)
    sidebar.move_child(_army_label, sidebar.get_node("Separator").get_index())
    _enter_button = Button.new()
    _enter_button.text = "Gå ind i hulen"
    _enter_button.pressed.connect(enter_dungeon)
    sidebar.add_child(_enter_button)
    sidebar.move_child(_enter_button, sidebar.get_node("Spacer").get_index())
    _gate_button = Button.new()
    _gate_button.name = "ReadGate"
    _gate_button.text = "Læs kortet sammen med Ushari"
    _gate_button.pressed.connect(func():
        _gate_dismissed = false
        _present_story())
    sidebar.add_child(_gate_button)
    sidebar.move_child(_gate_button, sidebar.get_node("Spacer").get_index())
    _town_button = Button.new()
    _town_button.name = "EnterTown"
    _town_button.text = "Gå indenfor     T"
    _town_button.pressed.connect(open_town)
    sidebar.add_child(_town_button)
    sidebar.move_child(_town_button, sidebar.get_node("Spacer").get_index())
    _garrison_button = Button.new()
    _garrison_button.name = "Garrison"
    _garrison_button.text = "Vagthold     R"
    _garrison_button.pressed.connect(open_garrison)
    sidebar.add_child(_garrison_button)
    sidebar.move_child(_garrison_button, sidebar.get_node("Spacer").get_index())
    _restart_button = Button.new()
    _restart_button.text = "Nyt spil"
    _restart_button.tooltip_text = "Start forfra med en ny flok. Alt, du har fundet, bliver nulstillet."
    if campaign != null:
        _restart_button.text = "Prøv kortet igen"
        _restart_button.tooltip_text = "Start kortet forfra med den flok, de ting og de venner, du havde med."
    _restart_button.pressed.connect(new_expedition)
    sidebar.add_child(_restart_button)
    sidebar.move_child(_restart_button, sidebar.get_node("Spacer").get_index())

func _update_expedition() -> void:
    if not is_instance_valid(_army_label): return
    _gate_button.visible = _at_gate()
    _gate_button.disabled = hero.moving
    var summary: Array[String] = []
    var bitten := false
    for stack in army:
        summary.append("%d %s%s" % [stack.count, str(unit_names.get(str(stack.id), str(stack.id).replace("_", " "))), " (bidt)" if stack.get("bitten", false) else ""])
        bitten = bitten or stack.get("bitten", false)
    _army_label.text = ", ".join(summary) if not army.is_empty() else "Din flok er slået. Start et nyt spil for at prøve igen."
    if bitten:
        _army_label.text += "\nDe bidte kan gå amok i kamp og angribe deres egne. Afslut dagen i en by, der er din, så bliver de raske."
    var companions: Array[String] = []
    for sc in state.get("specials", []):
        var note := " (passer en by)" if sc.stationed != null else (" (såret til dag %d)" % int(sc.wounded_until) if sc.get("wounded", false) else "")
        companions.append("%s niv. %d%s" % [sc.name, sc.level, note])
    for sc in state.get("departed", []):
        if sc.get("waiting", false): companions.append("%s (venter)" % sc.name)
    if not companions.is_empty():
        _army_label.text += "\nVenner %d/%d: %s" % [riding_count(), int(state.get("max_riding", 2)), ", ".join(companions)]
    var carried: Array[String] = []
    for item in loot(): carried.append(str(item.name))
    if not carried.is_empty():
        _army_label.text += "\nTing: %s  (H for at tage dem på)" % ", ".join(carried)
    var keepsakes: Array[String] = []
    for keepsake in state.get("keepsakes", []): keepsakes.append(str(keepsake.name))
    if not keepsakes.is_empty():
        _army_label.text += "\nMinder: %s  (H for at læse)" % ", ".join(keepsakes)
    var at_dungeon: bool = data.objects.get(hero.cell, {}).get("type", "") == "dungeon"
    _enter_button.visible = at_dungeon
    _enter_button.disabled = hero.moving or army.is_empty() or cleared_dungeons.has(hero.cell)
    _enter_button.text = "Hulen er tom" if cleared_dungeons.has(hero.cell) else "Gå ind i hulen"
    _restart_button.visible = army.is_empty()
    if is_instance_valid(_town_button):
        _town_button.visible = _owned_town(hero.cell)
        _town_button.disabled = hero.moving
        _garrison_button.visible = _owned_site(hero.cell) and not _is_jul()   # Julenat has no rival bands: nothing to garrison against
        _garrison_button.disabled = hero.moving

func enter_dungeon() -> bool:
    if hero.moving or is_instance_valid(battle) or army.is_empty() or cleared_dungeons.has(hero.cell): return false
    var landmark: Dictionary = data.objects.get(hero.cell, {})
    if landmark.get("type", "") != "dungeon": return false
    var guards := encounter
    var entry := _encounter_entry(landmark)
    if not entry.is_empty():
        guards = {"guards": entry.get("guards", []), "reward": entry.get("item", ""), "layout": entry.get("layout", "field")}
    return start_battle(guards, str(landmark.name) + "  /  Hulens vogtere", _dungeon_finished.bind(hero.cell))

## Pushes a combat screen. on_result receives the combat result Dictionary.
func start_battle(guards: Dictionary, title: String, on_result: Callable) -> bool:
    var view := CombatView.new()
    _battle_title = title
    screens.push(view, func(result: Dictionary):
        battle = null
        _holding = true      # the result screen goes before anything this battle sets off
        army = result.survivors.duplicate(true)
        _companions_after(result)
        on_result.call(result)
        _holding = false
        _pump_story()
        _update_expedition())
    # Companions ride in beside the troops (wounded or unpaid ones stay behind).
    var fighters: Array = army.duplicate(true)
    var bonus: Dictionary = state.get("army_bonus", {})   # commander's items, Drill Yard
    for stack in fighters:
        stack["attack_bonus"] = int(bonus.get("attack", 0))
        stack["defense_bonus"] = int(bonus.get("defense", 0))
        stack["speed_bonus"] = int(bonus.get("speed", 0))
        stack["readied_shot"] = bool(bonus.get("readied_shot", false))   # Marksmen's Tower
    guards["fieldworks"] = state.get("fieldwork_stock", {}).duplicate()
    guards["tactics"] = int(state.get("tactics_rank", 0))   # opening orders the commander may give
    guards["spells"] = bonus.get("spells", [])               # battle spells from the commander's items (Tryllestaven)
    guards["tips"] = state.get("tip_context", {})            # the engine decides which companion tip is due
    if not army.is_empty(): fighters.append_array(state.get("battle_companions", []))
    view.board.snowy = _is_jul()   # the jul map's battles stand in the snow
    if not view.begin(fighters, guards, title):
        view.finished.emit({"result": "error", "survivors": army.duplicate(true), "rewards": []})
        notice.text = "Kampen kunne ikke starte. Tjek, at spillet er bygget, og at datafilerne findes."
        return false
    battle = view
    _dragging = false
    return true

## Fallen companions: wounded for a few days, or gone if the battle was lost.
func _companions_after(result: Dictionary) -> void:
    var fallen: Array = result.get("fallen", [])
    if fallen.is_empty() or adventure == null: return
    var reply: Dictionary = JSON.parse_string(adventure.companions_fell(JSON.stringify(fallen), result.result == "defeat"))
    if reply.get("ok", false):
        _apply_state(reply)
        _say(reply)

func screen_covered() -> void:
    set_process(false)
    set_process_unhandled_input(false)
    $HUD.hide()

func screen_uncovered() -> void:
    $HUD.show()
    set_process(true)
    set_process_unhandled_input(true)

func _encounters_for(landmark: Dictionary) -> Array:
    for defender in state.get("defenders", []):
        if int(defender.cell[0]) == int(landmark.get("q", -999)) and int(defender.cell[1]) == int(landmark.get("r", -999)):
            return defender.army
    return _encounter_entry(landmark).get("guards", [])

## The map's encounter entry for an object (mirrors the native lookup).
func _encounter_entry(landmark: Dictionary) -> Dictionary:
    var path: String = str(campaign_map.get("encounters", "")) if campaign != null else str(map_view.map_path).get_basename() + ".encounters.json"
    if path.is_empty() or not FileAccess.file_exists(path): return {}
    if not has_meta("encounters"):
        set_meta("encounters", JSON.parse_string(FileAccess.get_file_as_string(path)))
    var table: Dictionary = get_meta("encounters")
    var key := "old_mine" if landmark.get("type", "") == "old_mine" else "guard"
    if table.get("objects", {}).has(landmark.get("name", "")):
        return table.objects[landmark.name]
    if landmark.get("type", "") == "dungeon": return {}
    return table.get("defaults", {}).get(key, {})

var _encounter_type := ""

## Starts the pending fight, once whoever is speaking has had their say
## (a battle screen would hide the transmission).
func _engage() -> void:
    if is_playing_story():
        if dialogue != null and dialogue.is_speaking():
            notice.text = "Klik på beskeden for at høre resten. Bagefter begynder kampen."
        var epoch := _scene_epoch
        await story_done
        if epoch != _scene_epoch or state.get("encounter") == null or is_instance_valid(battle): return   # walked away meanwhile
    if dialogue != null and dialogue.is_speaking():
        notice.text = "Klik på beskeden for at høre resten. Bagefter begynder kampen."
        await dialogue.drained
        if state.get("encounter") == null or is_instance_valid(battle): return
    if state.get("encounter_awaits_choice", false):
        # An engage trigger raised a conversation (the Northern Warrior, the Hooded
        # Stranger): it is answered first. _present_story shows it next frame, and
        # comes back here only if the answer leaves the fight standing.
        notice.text = "%s spærrer vejen." % str(state.encounter.get("name", "Nogen"))
        return
    _begin_encounter(state.encounter)

func _begin_encounter(encounter: Dictionary) -> void:
    _encounter_type = str(encounter.type)
    # The battlefield (combat_layouts.json id): an ambush lane, or the open field.
    var guards := {"guards": encounter.guards, "reward": encounter.item, "layout": encounter.get("layout", "field")}
    notice.text = ("%s angriber!" if encounter.type == "ambush" else "%s spærrer vejen!") % encounter.name
    if int(encounter.get("xp", 0)) > 0: notice.text += "  En sejr giver +%d XP." % int(encounter.xp)
    if army.is_empty() or not start_battle(guards, str(encounter.name), _encounter_finished):
        _apply_state(JSON.parse_string(adventure.resolve_encounter(false)))

func _encounter_finished(result: Dictionary) -> void:
    var victory: bool = result.result == "victory"
    result["encounter_type"] = _encounter_type
    var reply: Dictionary = JSON.parse_string(adventure.resolve_encounter(victory, JSON.stringify(result.get("enemy_survivors", null)), JSON.stringify(result.get("battle", null))))
    if not reply.get("ok", true):
        notice.text = str(reply.get("error", "Kampen kunne ikke afsluttes."))
        _apply_state(reply)
        return
    if result.result != "error": _report_battle(reply.get("battle", {}), reply.get("spoils", {}))
    var place := str(map_view.object_at(Vector2i(reply.hero[0], reply.hero[1])).get("name", "Fjenderne"))
    _apply_state(reply)
    var shown: Array = reply.get("spoils", {}).get("items", []).map(func(item): return str(item.get("id", "")))
    _say(reply, shown if result.result != "error" else [])
    hero.place_at(_hero_cell())
    _entered_cell(hero.cell)
    if _check_lost(): return
    if not victory:
        notice.text = "Du trækker dig tilbage. Fjenderne spærrer stadig vejen." if not army.is_empty() else ""
        _check_defeat()
        return
    if str(result.get("encounter_type", "")) in ["rival", "ambush"]:
        notice.text = "Fjendeflokken er slået!"
        center_hero()
        return
    match str(reply.get("find", "none")):
        "passage":
            notice.text = ("Under %s fører en trappe ned i mørket: den gamle gang!" if state.get("won", false) else "Ved %s viser Aldrens kort vejen frem.") % place
            if state.get("won", false): _show_end(true)
        "loot":
            notice.text = "%s gemmer ingen hemmeligheder, men her ligger en glemt bunke guld og iskrystaller." % place
        "collapse":
            notice.text = "%s ender i nedfaldne sten. Her er intet spor af Aldrens kort." % place
        _:
            notice.text = "Sejr! %s er slået, og vejen er fri." % place
    center_hero()

func _check_defeat() -> void:
    if army.is_empty():
        _show_end(false)

var _end_screen: Control

func _story_blocks_exploration() -> bool:
    var pending: Dictionary = state.get("story_choice", {})
    return not pending.is_empty() and not pending.get("allow_exploration", false)

func _at_gate() -> bool:
    var pending: Dictionary = state.get("story_choice", {})
    if pending.get("id", "") != "passage_gate": return false
    var at: Array = pending.get("at", [])
    return at.size() == 2 and hero.cell == Vector2i(int(at[0]), int(at[1]))

func _present_story() -> void:
    if state.is_empty() or is_instance_valid(_story_screen) or is_instance_valid(_end_screen): return
    if hero.moving or is_instance_valid(battle) or turn_busy or is_instance_valid(popup): return
    if screens.depth() > 0 or dialogue.is_speaking() or is_playing_story(): return
    var choice: Dictionary = state.get("story_choice", {})
    var outcome: Dictionary = state.get("story_outcome", {})
    if choice.is_empty() and outcome.is_empty(): return
    if choice.get("id", "") == "passage_gate" and (_gate_dismissed or not _at_gate()): return
    var scene: Control = GatePuzzle.new() if choice.get("id", "") == "passage_gate" else ChapterScene.new()
    scene.theme = $HUD/Layout.theme
    if scene is ChapterScene:
        scene.winter = _is_jul()
        scene.star_lit = not outcome.is_empty()   # the ending: the star on the tree shines again
    _story_screen = scene
    if scene is GatePuzzle:
        scene.readings = state.get("lore", []).filter(func(entry): return str(entry.title).begins_with("Gate rune"))
    scene.choice = choice
    scene.outcome = outcome
    screens.push(scene, func(result: Dictionary):
        _story_screen = null
        if result.has("choice"):
            var reply: Dictionary = JSON.parse_string(adventure.choose_story(str(result.choice)))
            if not reply.get("ok", false):
                notice.text = str(reply.get("error", "Valget kunne ikke gennemføres."))
                return
            _apply_state(reply)
            hero.place_at(_hero_cell())
            _say(reply)
            if state.get("encounter") != null:
                _engage.call_deferred()
                return
            # Keep the committed branch for the next chapter, even after restarting the demo
            # (outside a campaign; a campaign carries its flags itself).
            if campaign != null:
                _present_story()
                return
            var saved: Dictionary = JSON.parse_string(adventure.save_game(
                ProjectSettings.globalize_path("user://chapter_one.json"),
                JSON.stringify({"cleared_dungeons": cleared_dungeons.keys().map(func(c): return [c.x, c.y])})))
            if not saved.get("ok", false): push_warning("Could not save chapter outcome: " + str(saved.get("error", "")))
            _present_story()
        elif result.get("action", "") == "leave_gate":
            _gate_dismissed = true
            notice.text = "Kortet venter. Find de gamle indskrifter, og kom tilbage og læs ruten sammen med Ushari."
        else:
            _show_end(true))

func _show_end(victory: bool, reason := "") -> void:
    if is_instance_valid(_end_screen): return  # already showing
    if is_showing_scene():   # the scene the ending came with plays first
        var epoch := _scene_epoch
        await scenes_done
        if epoch != _scene_epoch or is_instance_valid(_end_screen): return
    var screen := EndScreen.new()
    screen.theme = $HUD/Layout.theme
    _end_screen = screen
    screen.victory = victory
    screen.winter = _is_jul()
    screen.illustration = "screen.victory" if victory else ("screen.sealed" if not reason.is_empty() else "")
    if _is_jul():   # the Raids pictures (a cave, a sealed gate) never show at Christmas
        screen.illustration = jul_ending_art() if victory else ""
    if not reason.is_empty():
        screen.heading = "Vejen er lukket"
        screen.body = reason + " Vejen er spærret, og du kan ikke komme videre herfra."
    elif victory and not state.get("story_outcome", {}).is_empty():
        screen.heading = str(state.story_outcome.heading)
        screen.body = str(state.story_outcome.body)
        screen.illustration = jul_ending_art() if _is_jul() else ""   # the story's own words, under Alma and Julemanden
    elif victory:
        screen.heading = "Du klarede det!"
        screen.body = "Vejen er fri, og julen kan begynde."
    else:
        screen.heading = "Du blev slået"
        screen.body = "Det gik ikke denne gang. Men julenatten er lang, og du kan prøve igen."
    screen.stats = "Dag %d · Uge %d · Guld %d" % [state.day_of_week, state.week, state.treasury.Gold]
    if campaign != null: _campaign_end(screen, victory, reason)
    screens.push(screen, _end_action)

## The jul ending picture (Alma and Julemanden under the lit star), or "" when
## its file is missing: its art fallback is the Raids cave, which must not show here.
func jul_ending_art() -> String:
    return "screen.victory.jul" if Art.has_own_art("screen.victory.jul") else ""

func _end_action(result: Dictionary) -> void:
    match str(result.get("action", "")):
        "quit": get_tree().quit()
        "continue": game_root.next_map(_campaign_step)
        "menu": game_root.return_to_menu()
        "new":
            if campaign != null and is_instance_valid(game_root): game_root._start_new_expedition()
            else: _restart()
        _: _restart()

## A campaign map's end: on a win the campaign moves on at once (and is saved
## there), and the screen offers the next map; a loss offers this map again.
func _campaign_end(screen: Control, victory: bool, reason: String) -> void:
    var title := str(campaign_map.get("title", data.title))
    screen.eyebrow = "%s  ·  %s" % [title.to_upper(), "KLARET" if victory else "TABT"]
    if not victory:
        if reason.is_empty():
            screen.heading = "Du blev slået"
            screen.body = "Din flok er slået og må flygte. Du kan prøve %s igen fra begyndelsen, med den flok du havde med." % title
        screen.actions = [["Prøv igen", "retry"], ["Hovedmenu", "menu"], ["Afslut", "quit"]]
        return
    var step: Dictionary = JSON.parse_string(campaign.campaign_advance())
    if not step.get("ok", false):
        screen.stats += "\nSpillet kunne ikke fortsætte: %s" % str(step.get("error", "ukendt fejl"))
        screen.actions = [["Hovedmenu", "menu"], ["Afslut", "quit"]]
        return
    _campaign_step = step
    var saved: Dictionary = JSON.parse_string(campaign.campaign_save(ProjectSettings.globalize_path(campaign_save_path)))
    if not saved.get("ok", false): push_warning("Could not save the campaign: " + str(saved.get("error", "")))
    if step.get("finished", false):
        screen.eyebrow = "%s  ·  JULEN ER REDDET" % title.to_upper()
        screen.actions = [["Nyt spil", "new"], ["Hovedmenu", "menu"], ["Afslut", "quit"]]
    else:
        var next: Dictionary = step.campaign.map
        screen.actions = [["Videre: %s" % str(next.get("title", "næste kort")), "continue"], ["Afslut", "quit"]]

func _dungeon_finished(result: Dictionary, cell: Vector2i) -> void:
    # A dungeon is not a map encounter: its record and loot come from the battle itself.
    var found: Array = []
    if result.result == "victory" and not cleared_dungeons.has(cell):
        for item in result.get("rewards", []):
            var def: Dictionary = item_defs.get(str(item.id), {})
            var keepsake := str(def.get("kind", "")) == "keepsake"
            found.append({"id": str(item.id), "name": str(item.name), "kind": "keepsake" if keepsake else "commander",
                "text": str(def.get("text", "")) if keepsake else str(item.get("description", ""))})
    _report_battle(result.get("battle", {"result": result.result}), {"resources": {}, "items": found})
    for id in result.get("battle", {}).get("tips", []):   # a dungeon is no map encounter: its tips are recorded here
        state = JSON.parse_string(adventure.tip_shown(str(id)))
    if result.result == "victory" and not cleared_dungeons.has(cell):
        cleared_dungeons[cell] = true
        for item in result.rewards:
            var reply: Dictionary = JSON.parse_string(adventure.add_item(str(item.id)))
            _apply_state(reply)
            _say(reply, found.map(func(f): return f.id))
    notice.text = {"victory": "Sejr! Dine venner er tilbage med det, de fandt.", "defeat": "Din flok er slået.", "retreat": "De, der klarede det, er tilbage. Hulen er stadig bevogtet."}.get(result.result, "Tilbage på kortet.")
    _check_defeat()

func new_expedition() -> void:
    if is_instance_valid(battle) or not army.is_empty(): return
    _restart()

func _restart() -> void:
    _gate_dismissed = false
    _end_screen = null
    _story_screen = null
    if dialogue != null: dialogue.skip_all()
    _drop_scenes()
    for id in _rival_sprites: _rival_sprites[id].queue_free()
    _rival_sprites.clear()
    army = STARTING_ARMY.duplicate(true)  # pushed into the new session by _start_adventure
    cleared_dungeons.clear()
    if not _start_adventure(): return
    _last_xp = -1
    _apply_state(state)
    _say(state)
    hero.place_at(_hero_cell())
    _entered_cell(hero.cell)
    center_hero()
    if campaign != null:
        notice.text = "Du går ind i %s igen, med den flok du havde med." % str(campaign_map.get("title", data.title))
        _write_saves()
    else:
        notice.text = "Et nyt spil begynder. Alt, du fandt før, er nulstillet."

func _build_map_tools() -> void:
    _map_tools = PanelContainer.new()
    _map_tools.name = "MapTools"
    _map_tools.position = Vector2(30, 164)
    var style := StyleBoxFlat.new()
    style.bg_color = map_view.art_theme.colour("panel")
    style.border_color = map_view.art_theme.colour("frame")
    style.set_border_width_all(1)
    style.set_content_margin_all(5)
    _map_tools.add_theme_stylebox_override("panel", style)
    $HUD/Layout.add_child(_map_tools)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 6)
    _map_tools.add_child(row)
    # [label, what it does]; the zoom readout sits between the two zoom buttons.
    for entry in [["−", "out"], ["", "readout"], ["+", "in"], ["Hele kortet", "fit"], ["Find Alma", "hero"]]:
        var label: String = entry[0]
        if entry[1] == "readout":
            _zoom_readout = Label.new()
            _zoom_readout.custom_minimum_size.x = 52
            _zoom_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            row.add_child(_zoom_readout)
            continue
        var button := Button.new()
        button.text = label
        button.custom_minimum_size = Vector2(38, 32)
        button.add_theme_font_size_override("font_size", 13)
        if entry[1] == "out": button.pressed.connect(func(): _zoom(-1, _map_focus()))
        elif entry[1] == "in": button.pressed.connect(func(): _zoom(1, _map_focus()))
        elif entry[1] == "fit": button.pressed.connect(fit_map)
        else: button.pressed.connect(center_hero)
        button.tooltip_text = "Musehjul eller + / −: zoom · Home: hele kortet · Mellemrum: find Alma"
        row.add_child(button)
    _grid_button = CheckButton.new()
    _grid_button.text = "Felter"
    _grid_button.custom_minimum_size.x = 110
    _grid_button.add_theme_font_size_override("font_size", 13)
    _grid_button.tooltip_text = "Vis felterne på kortet · G"
    _grid_button.toggled.connect(_toggle_grid)
    row.add_child(_grid_button)

func _toggle_grid(enabled: bool) -> void:
    overlay.show_grid = enabled
    sidebar.get_node("Grid").set_pressed_no_signal(enabled)
    if is_instance_valid(_grid_button): _grid_button.set_pressed_no_signal(enabled)

func _map_focus() -> Vector2:
    var viewport := get_viewport_rect().size
    return Vector2((viewport.x - 310.0) * 0.5, (viewport.y + 100.0) * 0.5)

func _stop_zoom() -> void:
    if _zoom_tween and _zoom_tween.is_valid(): _zoom_tween.kill()
    _zoom_target = camera.zoom.x

func _zoom(direction: int, at := Vector2(-1, -1)) -> void:
    if at.x < 0:
        at = get_viewport().get_mouse_position()
        if not _over_map(at): at = _map_focus()
    _set_zoom(_zoom_target * pow(1.2, direction), at)

func _set_zoom(value: float, at: Vector2, smooth := true) -> void:
    _stop_zoom()
    _zoom_target = clampf(value, ZOOM_MIN, ZOOM_MAX)
    var world_anchor := get_canvas_transform().affine_inverse() * at
    var old_zoom := camera.zoom
    var old_position := camera.position
    camera.zoom = Vector2.ONE * _zoom_target
    camera.force_update_scroll()
    camera.position += world_anchor - get_canvas_transform().affine_inverse() * at
    var destination := camera.position
    if smooth:
        camera.zoom = old_zoom
        camera.position = old_position
        _zoom_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _zoom_tween.tween_property(camera, "zoom", Vector2.ONE * _zoom_target, 0.16)
        _zoom_tween.tween_property(camera, "position", destination, 0.16)
    camera.force_update_scroll()

## The part of the window the map shows (left of the sidebar, under the header, over the footer).
func map_rect() -> Rect2:
    var size := get_viewport_rect().size
    return Rect2(Vector2(0, 155), Vector2(size.x - 310, size.y - 210))

## Where Alma stands on screen.
func hero_on_screen() -> Vector2:
    return get_canvas_transform() * hero.position

## True when Alma is inside the view's inner area (not in its outer quarter).
func hero_in_comfort() -> bool:
    var view := map_rect()
    return view.grow_individual(-view.size.x * FOLLOW_MARGIN, -view.size.y * FOLLOW_MARGIN, -view.size.x * FOLLOW_MARGIN, -view.size.y * FOLLOW_MARGIN).has_point(hero_on_screen())

func _hand_pan() -> void:
    follow_paused = true
    _following = false

## Brings Alma back to the middle, smoothly, when something happens where she
## stands (a fight, a line spoken, a long walk ending out of view); even after a hand pan.
func focus_hero() -> void:
    follow_paused = false
    if not hero_in_comfort(): _following = true

func _follow_hero(delta: float) -> void:
    if follow_paused or is_instance_valid(battle) or (_zoom_tween and _zoom_tween.is_valid()): return
    if not _following:
        if not hero.moving or hero_in_comfort(): return
        _following = true
    var offset := (_map_focus() - get_viewport_rect().size * 0.5) / camera.zoom
    var goal := hero.position - offset
    camera.position = camera.position.lerp(goal, 1.0 - exp(-5.0 * delta))
    camera.force_update_scroll()
    if camera.position.distance_to(goal) * camera.zoom.x < 12.0 and not hero.moving: _following = false

func center_hero() -> void:
    _stop_zoom()
    var offset := (_map_focus() - get_viewport_rect().size * 0.5) / camera.zoom
    camera.position = hero.position - offset
    camera.force_update_scroll()

func fit_map() -> void:
    _stop_zoom()
    var viewport := get_viewport_rect().size
    var available := viewport - Vector2(380, 250)
    var fit := clampf(minf(available.x / map_view.world_bounds.size.x, available.y / map_view.world_bounds.size.y), ZOOM_MIN, 1.0)
    _zoom_target = fit
    camera.zoom = Vector2.ONE * fit
    camera.position = map_view.world_bounds.get_center() - (_map_focus() - viewport * 0.5) / fit
    camera.force_update_scroll()

func _clamp_camera() -> void:
    var bounds: Rect2 = map_view.world_bounds.grow(250.0)
    camera.position = camera.position.clamp(bounds.position, bounds.end)
    camera.force_update_scroll()
