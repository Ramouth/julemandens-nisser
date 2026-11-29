extends Control
## Hero (H): the commander's paper doll (HoMM3). Seven slots around the
## commander; what is worn helps every troop stack in the army. Unworn items
## wait in the backpack. Click a backpack item to wear it, a worn one to take
## it off; cursed items will not come off. Keepsakes (a dog tag, a letter)
## are kept to be read, never worn: click one to read it.

signal finished(result: Dictionary)

const SLOTS := {   # slot -> [label, position on the doll]
    "helm": ["Hue", Vector2(250, 0)],
    "amulet": ["Amulet", Vector2(420, 70)],
    "weapon": ["Våben", Vector2(40, 150)],
    "armor": ["Tøj", Vector2(420, 170)],
    "trinket1": ["Smykke", Vector2(40, 260)],
    "trinket2": ["Smykke", Vector2(420, 270)],
    "boots": ["Støvler", Vector2(250, 370)],
}
const TEXT := Color("e8d8b8")
const DIM := Color("9a8468")
const GOLD := Color("f0c870")
const CURSED := Color("e0806a")

var host: Node   # desert.gd: state, item_defs, equip(), unequip()
var _doll: Control
var _pack: VBoxContainer
var _bonus: Label
var _message: Label
var _detail: RichTextLabel
var _keepsakes: VBoxContainer
var _detail_picture: TextureRect

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    theme = host.get_node("HUD/Layout").theme
    _panel(Rect2(60, 40, 1160, 720))
    var heading := _label("ALMA", 24, Color("f3dfb0"))
    heading.position = Vector2(90, 58)
    add_child(heading)
    var progress: Dictionary = host.state.get("hero_progress", {})
    var riding: int = host.state.get("specials", []).filter(func(sc): return sc.get("stationed") == null).size()
    var sub := _label("Niveau %d  ·  %d XP  ·  Venner %d/%d  ·  Grupper %d/%d  ·  det, Alma har på, hjælper hele flokken" % [
        int(progress.get("level", 1)), int(progress.get("xp", 0)), riding, int(host.state.get("max_riding", 2)),
        host.state.get("army", []).size(), int(host.state.get("max_stacks", 5))], 14, Color("c8b08a"))
    sub.name = "Sub"
    sub.position = Vector2(90, 96)
    add_child(sub)

    _doll = Control.new()
    _doll.position = Vector2(90, 140)
    _doll.size = Vector2(600, 460)
    add_child(_doll)
    var figure := TextureRect.new()
    figure.texture = Art.texture("hero.portrait")
    figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    figure.position = Vector2(200, 80)
    figure.size = Vector2(200, 280)
    _doll.add_child(figure)

    _bonus = _label("", 16, GOLD)
    _bonus.position = Vector2(90, 612)
    _bonus.size = Vector2(600, 24)
    add_child(_bonus)

    var pack_title := _label("RYGSÆK", 13, Color("ad854a"))
    pack_title.position = Vector2(730, 140)
    add_child(pack_title)
    var scroll := ScrollContainer.new()
    scroll.position = Vector2(730, 164)
    scroll.size = Vector2(460, 168)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(scroll)
    _pack = VBoxContainer.new()
    _pack.add_theme_constant_override("separation", 6)
    scroll.add_child(_pack)
    var keep_title := _label("MINDER  ·  til at læse, ikke til at tage på", 13, Color("ad854a"))
    keep_title.position = Vector2(730, 344)
    add_child(keep_title)
    var keep_scroll := ScrollContainer.new()
    keep_scroll.position = Vector2(730, 368)
    keep_scroll.size = Vector2(460, 92)
    keep_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(keep_scroll)
    _keepsakes = VBoxContainer.new()
    _keepsakes.name = "Keepsakes"
    _keepsakes.add_theme_constant_override("separation", 4)
    keep_scroll.add_child(_keepsakes)
    _detail_picture = TextureRect.new()
    _detail_picture.name = "DetailPicture"
    _detail_picture.position = Vector2(730, 476)
    _detail_picture.size = Vector2(120, 88)
    _detail_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _detail_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _detail_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _detail_picture.hide()
    add_child(_detail_picture)
    _detail = RichTextLabel.new()
    _detail.name = "Detail"
    _detail.bbcode_enabled = true
    _detail.position = Vector2(730, 476)
    _detail.size = Vector2(460, 206)
    _detail.add_theme_font_size_override("normal_font_size", 14)
    _detail.add_theme_color_override("default_color", TEXT)
    add_child(_detail)

    _message = _label("", 15, GOLD)
    _message.position = Vector2(90, 690)
    add_child(_message)
    var done := Button.new()
    done.name = "Done"
    done.text = "Færdig   Esc"
    done.position = Vector2(1020, 694)
    done.size = Vector2(170, 44)
    done.pressed.connect(func(): finished.emit({}))
    add_child(done)
    refresh()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_H]:
        finished.emit({})
        get_viewport().set_input_as_handled()

func refresh() -> void:
    var state: Dictionary = host.state
    for child in _doll.get_children():
        if child is Button:   # out of the tree now, so the new slot takes its name
            _doll.remove_child(child)
            child.queue_free()
    var worn: Dictionary = state.get("equipped", {})
    for slot in SLOTS:
        var id = worn.get(slot)
        var button := Button.new()
        button.name = slot
        button.position = SLOTS[slot][1]
        button.size = Vector2(150, 74)
        button.clip_text = true
        if id == null:
            button.text = "%s\n—" % SLOTS[slot][0]
            button.modulate = Color(1, 1, 1, 0.55)
        else:
            var item: Dictionary = host.item_defs.get(id, {"name": id})
            button.text = "%s\n%s" % [SLOTS[slot][0], item.name]
            if Art.has_art("item." + str(id)):   # the worn thing's picture on its slot
                button.icon = Art.texture("item." + str(id))
                button.expand_icon = true
                button.add_theme_constant_override("icon_max_width", 44)
                button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
            if item.get("cursed", false): button.add_theme_color_override("font_color", CURSED)
            button.pressed.connect(take_off.bind(slot))
            button.mouse_entered.connect(_describe.bind(str(id)))
        _doll.add_child(button)
    for child in _pack.get_children():
        _pack.remove_child(child)
        child.queue_free()
    var pack: Array = state.get("backpack", [])
    if pack.is_empty(): _pack.add_child(_label("Rygsækken er tom. Ting, du finder, havner her.", 14, DIM))
    for id in pack:
        var item: Dictionary = host.item_defs.get(id, {"name": id, "slot": "?"})
        var row := HBoxContainer.new()
        row.name = str(id)
        row.add_theme_constant_override("separation", 10)
        if Art.has_art("item." + str(id)):   # its picture, small, before its name
            var icon := TextureRect.new()
            icon.name = "Icon"
            icon.texture = Art.texture("item." + str(id))
            icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
            icon.custom_minimum_size = Vector2(44, 32)
            icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            icon.mouse_filter = Control.MOUSE_FILTER_PASS
            icon.mouse_entered.connect(_describe.bind(str(id)))
            row.add_child(icon)
        var name := _label("%s  ·  %s" % [item.name, _slot_name(str(item.get("slot", "")))], 14, CURSED if item.get("cursed", false) else TEXT)
        name.custom_minimum_size = Vector2(246 if row.has_node("Icon") else 300, 0)
        name.mouse_filter = Control.MOUSE_FILTER_PASS
        name.mouse_entered.connect(_describe.bind(str(id)))
        row.add_child(name)
        var wear := Button.new()
        wear.name = "Wear"
        wear.text = "Tag på"
        wear.pressed.connect(put_on.bind(str(id)))
        wear.mouse_entered.connect(_describe.bind(str(id)))
        row.add_child(wear)
        _pack.add_child(row)
    for child in _keepsakes.get_children(): child.queue_free()
    var keepsakes: Array = state.get("keepsakes", [])
    if keepsakes.is_empty(): _keepsakes.add_child(_label("Ingen endnu. Minder dukker op efter kampe og undervejs.", 14, DIM))
    for keepsake in keepsakes:
        var read := Button.new()
        read.name = "Keepsake_" + str(keepsake.id)
        read.text = "%s  ·  læs" % str(keepsake.name)
        read.alignment = HORIZONTAL_ALIGNMENT_LEFT
        read.pressed.connect(read_keepsake.bind(str(keepsake.id)))
        _keepsakes.add_child(read)
    var bonus: Dictionary = state.get("army_bonus", {})
    _bonus.text = "Hele flokken:  %+d angreb   %+d forsvar   %+d fart" % [int(bonus.get("attack", 0)), int(bonus.get("defense", 0)), int(bonus.get("speed", 0))]

func _slot_name(slot: String) -> String:
    return {"helm": "hue", "amulet": "amulet", "armor": "tøj", "weapon": "våben", "boots": "støvler", "trinket": "smykke"}.get(slot, slot)

func _effects(item: Dictionary) -> String:
    var parts: Array[String] = []
    for effect in item.get("passiveEffects", []):
        parts.append("%+d %s" % [int(effect.amount), {"defense": "forsvar", "attack": "angreb", "speed": "fart"}.get(str(effect.stat), str(effect.stat))])
    return ", ".join(parts)

func _describe(id: String) -> void:
    var item: Dictionary = host.item_defs.get(id, {})
    if item.is_empty(): return
    _show_text_only()
    if Art.has_art("item." + id):   # its picture beside the words, as a keepsake's
        _detail_picture.texture = Art.texture("item." + id)
        _detail_picture.show()
        _detail.position = Vector2(864, 476)
        _detail.size = Vector2(326, 206)
    var curse := "\n[color=#%s]Forbandet: Når den først er på, kan den ikke tages af igen.[/color]" % CURSED.to_html(false) if item.get("cursed", false) else ""
    var gives := "Til hele flokken: %s. Virker kun, når Alma har den på." % _effects(item) if not _effects(item).is_empty() else ""
    var spells: Array = []
    for spell in item.get("grantsSpells", []):
        spells.append(str(host.get("spell_defs").get(str(spell), {}).get("name", str(spell).capitalize())) if host.get("spell_defs") is Dictionary else str(spell))
    if not spells.is_empty():
        gives = ("%s\n" % gives if not gives.is_empty() else "") + "I kamp kan Alma kaste %s. Det virker, bare den er i rygsækken." % " og ".join(spells)
    _detail.text = "[b][color=#%s]%s[/color][/b]  (%s)\n%s\n[color=#%s]%s[/color]%s" % [
        GOLD.to_html(false), item.name, _slot_name(str(item.get("slot", ""))), item.get("description", ""),
        GOLD.to_html(false), gives, curse]

## Shows a keepsake's picture, name and full text in the detail area.
func read_keepsake(id: String) -> bool:
    for keepsake in host.state.get("keepsakes", []):
        if str(keepsake.id) != id: continue
        _detail_picture.texture = Art.texture("item." + id)
        _detail_picture.show()
        _detail.position = Vector2(864, 476)
        _detail.size = Vector2(326, 206)
        _detail.text = "[b][color=#%s]%s[/color][/b]\n[color=#%s]Et minde: til at læse, ikke til at tage på.[/color]\n\n%s" % [
            GOLD.to_html(false), str(keepsake.name), DIM.to_html(false), str(keepsake.text)]
        return true
    return false

func _show_text_only() -> void:
    _detail_picture.hide()
    _detail.position = Vector2(730, 476)
    _detail.size = Vector2(460, 206)

func put_on(id: String) -> bool:
    var reply: Dictionary = host.equip(id)
    _message.text = str(reply.get("error", "")) if not reply.get("ok", false) else "Alma har nu %s på." % host.item_defs.get(id, {"name": id}).name
    refresh()
    return reply.get("ok", false)

func take_off(slot: String) -> bool:
    var reply: Dictionary = host.unequip(slot)
    _message.text = str(reply.get("error", "")) if not reply.get("ok", false) else "Lagt tilbage i rygsækken."
    refresh()
    return reply.get("ok", false)

func _panel(rect: Rect2) -> void:
    var panel := Panel.new()
    panel.position = rect.position
    panel.size = rect.size
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color("211c14")
    style.border_color = Color("665032")
    style.set_border_width_all(1)
    panel.add_theme_stylebox_override("panel", style)
    add_child(panel)

func _label(text: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    return label
