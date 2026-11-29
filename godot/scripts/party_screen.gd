extends Control
## Companions (P): each companion's level and XP, battle stats at that level,
## aura, map abilities, upkeep and status (travelling, governing, wounded, unpaid).
## In an owned town a companion can be left to govern (+100 gold per level a
## day, no XP) or recalled. Companions who stayed behind wait, greyed out, below
## the riders. The header gives the engine's limits: riding companions out of
## max_riding, troop stacks out of max_stacks.

signal finished(result: Dictionary)

var host: Node   # desert.gd: provides state, station()
var _list: VBoxContainer
var _message: Label
var _limits: Label

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    theme = host.get_node("HUD/Layout").theme
    var panel := Panel.new()
    panel.position = Vector2(90, 60)
    panel.size = Vector2(1100, 680)
    var style := StyleBoxFlat.new()
    style.bg_color = Color("211c14")
    style.border_color = Color("665032")
    style.set_border_width_all(1)
    panel.add_theme_stylebox_override("panel", style)
    add_child(panel)
    var heading := _label("VENNER", 24, Color("f3dfb0"))
    heading.position = Vector2(120, 80)
    add_child(heading)
    var sub := _label("Dine særlige venner bliver stærkere for hver sejr, men de koster også mere at have med.", 14, Color("c8b08a"))
    sub.position = Vector2(120, 118)
    add_child(sub)
    _limits = _label("", 16, Color("f0c870"))
    _limits.name = "Limits"
    _limits.position = Vector2(640, 84)
    _limits.size = Vector2(520, 24)
    _limits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    add_child(_limits)
    var scroll := ScrollContainer.new()
    scroll.position = Vector2(120, 150)
    scroll.size = Vector2(1040, 500)
    add_child(scroll)
    _list = VBoxContainer.new()
    _list.add_theme_constant_override("separation", 18)
    scroll.add_child(_list)
    _message = _label("", 15, Color("f0c870"))
    _message.position = Vector2(120, 668)
    add_child(_message)
    var done := Button.new()
    done.name = "Done"
    done.text = "Færdig   Esc"
    done.position = Vector2(990, 680)
    done.size = Vector2(170, 44)
    done.pressed.connect(func(): finished.emit({}))
    add_child(done)
    refresh()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_P]:
        finished.emit({})
        get_viewport().set_input_as_handled()

func refresh() -> void:
    for child in _list.get_children(): child.queue_free()
    var specials: Array = host.state.get("specials", [])
    if specials.is_empty():
        _list.add_child(_label("Du har ingen særlige venner med endnu.", 16, Color("9a8468")))
    for sc in specials:
        _list.add_child(_card(sc))
    for sc in host.state.get("departed", []):
        if sc.get("waiting", false): _list.add_child(_waiting_card(sc))
    var riding: int = specials.filter(func(sc): return sc.get("stationed") == null).size()
    _limits.text = "Venner %d/%d   ·   Grupper %d/%d" % [riding, int(host.state.get("max_riding", 2)),
        host.state.get("army", []).size(), int(host.state.get("max_stacks", 5))]

## A companion who stayed behind: greyed, and where they are.
func _waiting_card(sc: Dictionary) -> Control:
    var row := HBoxContainer.new()
    row.name = "Waiting_" + str(sc.id)
    row.add_theme_constant_override("separation", 18)
    row.modulate = Color(0.6, 0.6, 0.6)
    var portrait := TextureRect.new()
    portrait.texture = Art.texture("portrait.companion." + str(sc.id), "portrait.default")
    portrait.custom_minimum_size = Vector2(96, 96)
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    row.add_child(portrait)
    var column := VBoxContainer.new()
    row.add_child(column)
    var title := str(sc.get("title", ""))
    column.add_child(_label("%s%s" % [sc.name, ("  ·  " + title) if not title.is_empty() else ""], 18, Color("c8b08a")))
    var status := _label("Niveau %d   ·   VENTER: blev tilbage, da flokken var fuld, og venter på besked fra dig." % int(sc.level), 13, Color("9a8468"))
    status.name = "Status"
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status.custom_minimum_size = Vector2(700, 0)
    column.add_child(status)
    return row

func _card(sc: Dictionary) -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 18)
    var portrait := TextureRect.new()
    portrait.texture = Art.texture("portrait.companion." + str(sc.id), "portrait.default")
    portrait.custom_minimum_size = Vector2(128, 128)
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    row.add_child(portrait)
    var column := VBoxContainer.new()
    column.custom_minimum_size = Vector2(700, 0)
    row.add_child(column)
    var status := "er med på turen"
    if sc.stationed != null: status = "passer en by (+%d guld om dagen)" % (100 * int(sc.level))
    if sc.get("wounded", false): status = "SÅRET til dag %d — er ikke med i kampe og kan ikke bruge sine evner" % int(sc.wounded_until)
    if int(sc.unpaid) >= 3: status = "IKKE BETALT i %d dage — bruger ikke sine evner og går efter 7" % int(sc.unpaid)
    elif int(sc.unpaid) > 0: status += "  ·  ikke betalt i %d dag(e)" % int(sc.unpaid)
    if int(sc.get("morale", 0)) < 0: status += "  ·  Lidt sur siden jeres snak"
    column.add_child(_label("%s%s" % [sc.name, ("  ·  " + str(sc.title)) if not str(sc.get("title", "")).is_empty() else ""], 18, Color("f0c870")))
    column.add_child(_label("Niveau %d   ·   XP %d / %d   ·   Koster %d guld om dagen   ·   %s" % [sc.level, sc.xp, sc.next, sc.upkeep, status], 13, Color("c8b08a")))
    var bar := ProgressBar.new()
    bar.max_value = maxi(1, int(sc.next))
    bar.value = int(sc.xp)
    bar.show_percentage = false
    bar.custom_minimum_size = Vector2(700, 8)
    column.add_child(bar)
    var battle := _battle_line(sc)
    if not battle.is_empty():
        var combat_stats := _label(battle, 14, Color("9fd4b4"))
        combat_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        combat_stats.custom_minimum_size = Vector2(700, 0)
        column.add_child(combat_stats)
    for ability in sc.abilities:
        var mark := "✓" if ability.unlocked else "Niv. %d" % int(ability.level)
        var line := _label("%s  %s — %s" % [mark, ability.name, ability.text], 14, Color("e8d8b8") if ability.unlocked else Color("7c7060"))
        line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        line.custom_minimum_size = Vector2(700, 0)
        column.add_child(line)
    var actions := VBoxContainer.new()
    row.add_child(actions)
    if sc.stationed == null and host.can_govern():
        var govern := Button.new()
        govern.text = "Pas på denne by"
        govern.pressed.connect(func(): _station(str(sc.id), true))
        actions.add_child(govern)
    elif sc.stationed != null:
        var recall := Button.new()
        recall.text = "Kald tilbage"
        recall.pressed.connect(func(): _station(str(sc.id), false))
        actions.add_child(recall)
    return row

## Live combat stats, including companion growth and attack type.
func _battle_line(sc: Dictionary) -> String:
    var unit: Dictionary = host.unit_defs.get(str(sc.id), {})
    if unit.is_empty(): return ""
    var n := maxi(0, int(sc.level) - 1)
    var grow: Dictionary = unit.get("levelGrowth", {})
    var dmg := int(grow.get("damage", 0)) * n
    var line := "I kamp: %d liv · angreb %d · forsvar %d · %d–%d skade · fart %d" % [
        int(unit.hitPoints) + int(grow.get("hitPoints", 0)) * n, int(unit.attack) + int(grow.get("attack", 0)) * n,
        int(unit.defense) + int(grow.get("defense", 0)) * n, int(unit.minDamage) + dmg, int(unit.maxDamage) + dmg, int(unit.speed)]
    if int(unit.get("shots", 0)) > 0: line += " · skyder (%d skud)" % int(unit.shots)
    if str(unit.get("attackType", "physical")) == "magical": line += " · magi går gennem rustning"
    var aura: Dictionary = unit.get("aura", {})
    if int(aura.get("defense", 0)) > 0: line += " · aura +%d forsvar (%d felter)" % [int(aura.defense), int(aura.radius)]
    return line

func _station(id: String, stay: bool) -> void:
    var reply: Dictionary = host.station(id, stay)
    _message.text = "" if reply.get("ok", false) else str(reply.get("error", ""))
    refresh()

func _label(text: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    return label
