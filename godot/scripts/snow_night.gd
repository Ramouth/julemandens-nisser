extends Control
## A snowy night before Christmas, painted in code on a 320x200 grid of hard
## pixels (scaled up to cover the control): night sky, moon, a wood of spruces,
## falling snow. The intro shows it under a slide whose painting has not been
## delivered yet; `scene` adds that slide's own motif:
## 0 Nissehytten with lit windows · 1 the Christmas tree whose star has gone dark
## · 2 grimling eyes between the trees · 3 Alma setting out with her lantern
## · HOME (4) Nissehytten beside its Christmas tree, the star dark, or lit and
## warm when `star_lit` (the ending: the same place, the star shining again)
## · ROAD (5) a snowy path between the Christmas trees.
## The main menu and the story scenes of a snow map (chapter_scene.gd) use it too.
## `focus` is the grid row fraction kept in the middle when the control is wider
## than the picture (a story scene's band shows only part of the height).
## Decoration only: nothing reads it, and it draws nothing headless.

const W := 320
const H := 200
const HORIZON := 122
const SKY := [Color("0a1230"), Color("0d1838"), Color("111f44"), Color("16284f"), Color("1c315a")]
const STAR := Color("cfd8ea")
const MOON := Color("f1ecd2")
const FAR_WOOD := Color("14233f")
const SNOW := Color("a9bcd8")
const SNOW_LIGHT := Color("c9d7ea")
const SNOW_DARK := Color("8499bd")
const SPRUCE := Color("17332f")
const SPRUCE_LIGHT := Color("1f4a3c")
const INK := Color("0b1020")
const WARM := Color("f6c35a")

const HOME := 4
const ROAD := 5
var scene := 0:
    set(value):
        scene = value
        queue_redraw()
var star_lit := false:
    set(value):
        star_lit = value
        queue_redraw()
var focus := 0.5
var _time := 0.0
var _flakes: Array = []   # [x, y, fall speed, sway phase] in grid pixels
var _stars: Array[Vector2i] = []
var _origin := Vector2.ZERO
var _k := 1.0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var rng := RandomNumberGenerator.new()
    rng.seed = 2412
    for i in 110: _flakes.append([rng.randf() * W, rng.randf() * H, 7.0 + rng.randf() * 11.0, rng.randf() * TAU])
    for i in 46: _stars.append(Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, HORIZON - 34)))

func _process(delta: float) -> void:
    if not is_visible_in_tree(): return
    _time += delta
    queue_redraw()

## One grid rectangle, in hard pixels.
func _px(x: int, y: int, w: int, h: int, colour: Color) -> void:
    draw_rect(Rect2(_origin + Vector2(x, y) * _k, Vector2(w, h) * _k), colour)

## A spruce standing on (x, base): tiers that widen downwards, snow on each
## tier's upper-left edge (the light comes from the upper left).
func _spruce(x: int, base: int, height: int, colour: Color, snow := Color(0, 0, 0, 0)) -> void:
    var tier := maxi(4, height / 5)
    _px(x - 1, base - 2, 2, 3, INK)   # trunk
    for row in height - 2:
        var half := 1 + int((row % tier) * 0.8 + row * 0.22)
        var y := base - height + row
        _px(x - half, y, half * 2, 1, colour)
        if snow.a > 0.0 and row % tier <= 1: _px(x - half, y, maxi(1, half), 1, snow)

func _draw() -> void:
    _k = maxf(size.x / W, size.y / H)
    _origin = ((size - Vector2(W, H) * _k) * 0.5).floor()
    _origin.y = clampf(size.y * 0.5 - H * _k * focus, size.y - H * _k, 0.0)
    var band := HORIZON / SKY.size() + 1
    for i in SKY.size(): _px(0, i * band, W, band, SKY[i])
    for i in _stars.size():
        if (i + int(_time * 1.5)) % 11 != 0: _px(_stars[i].x, _stars[i].y, 1, 1, STAR)   # a slow twinkle
    for row in 11:   # the moon, a rough disc
        var half := int(sqrt(30.25 - (row - 5) * (row - 5)))
        _px(262 - half, 26 + row, half * 2 + 1, 1, MOON)
    # The far wood, a ragged dark line along the horizon.
    for i in 46:
        var x := i * 7 + (i * 37) % 5
        _spruce(x, HORIZON + 2, 14 + (i * 53) % 13, FAR_WOOD)
    # Snow: a ground of blue-white with long flat drifts.
    _px(0, HORIZON, W, H - HORIZON, SNOW)
    for i in 9:
        var y := HORIZON + 6 + i * 8
        _px((i * 97) % 200, y, 70 + (i * 41) % 90, 2, SNOW_LIGHT)
        _px((i * 131 + 60) % 230, y + 4, 50 + (i * 29) % 60, 1, SNOW_DARK)
    match scene:
        0: _hut()
        1: _great_tree()
        2: _eyes()
        3: _alma()
        HOME:
            _hut(-82)
            _great_tree(232, star_lit)
        _: _road()
    # The near wood frames the picture on both sides.
    for entry in [[18, 176, 70], [44, 190, 58], [-4, 198, 64], [296, 178, 74], [272, 192, 56], [322, 198, 60]]:
        _spruce(entry[0], entry[1], entry[2], SPRUCE, SNOW_LIGHT)
    for flake in _flakes:
        var y := int(fmod(flake[1] + flake[2] * _time, float(H)))
        var x := int(flake[0] + sin(_time * 0.6 + flake[3]) * 4.0)
        _px(x, y, 1, 1, Color(1, 1, 1, 0.9))

## Nissehytten: a small timber hut under a thick roof of snow, its windows lit.
func _hut(dx := 0) -> void:
    _px(dx + 132, 112, 58, 30, Color("4a2e20"))
    _px(dx + 132, 112, 58, 1, INK)
    for i in 12: _px(dx + 128 + i * 2, 110 - i, 66 - i * 4, 2, SNOW_LIGHT)   # the snowy roof
    _px(dx + 172, 92, 6, 10, Color("3a2418"))                                # chimney
    _px(dx + 171, 90, 8, 2, SNOW_LIGHT)
    for i in 4: _px(dx + 176 + i * 2 + int(sin(_time + i) * 1.5), 84 - i * 5, 3, 2, Color(0.8, 0.84, 0.9, 0.35))   # smoke
    for x in [dx + 140, dx + 172]:
        _px(x - 1, 119, 12, 11, INK)
        _px(x, 120, 10, 9, WARM)
        _px(x + 4, 120, 1, 9, INK)
        _px(x, 124, 10, 1, INK)
    _px(dx + 156, 124, 10, 18, Color("7c2226"))   # the red door
    _px(dx + 163, 133, 1, 1, WARM)
    _px(dx + 126, 142, 70, 3, SNOW_LIGHT)
    _px(dx + 136, 146, 50, 10, Color(0.96, 0.76, 0.35, 0.12))   # window light on the snow

## The Christmas tree in the clearing: decorated, but the star at its top is dark.
## With `lit` the star shines gold and its warm light lies on the tree and the snow.
func _great_tree(x := 160, lit := false) -> void:
    var dx := x - 160
    if lit:
        for ring in 4: _px(x - 9 - ring * 7, 59 - ring * 6, 19 + ring * 14, 19 + ring * 12, Color(0.97, 0.78, 0.36, 0.07))
        _px(x - 46, 166, 92, 8, Color(0.97, 0.78, 0.36, 0.22))   # gold on the snow at its foot
    _spruce(x, 168, 96, SPRUCE_LIGHT, SNOW_LIGHT)
    var baubles := [Vector2i(152, 104), Vector2i(166, 112), Vector2i(146, 124), Vector2i(172, 130), Vector2i(158, 138), Vector2i(140, 146), Vector2i(180, 148), Vector2i(164, 154)]
    for i in baubles.size():
        var colour := Color("c8322e") if i % 2 == 0 else Color("d9a93f")
        if lit and int(_time * 2.0 + i) % 5 == 0: colour = Color("fff2c0")   # the lights twinkle
        _px(dx + baubles[i].x, baubles[i].y, 2, 2, colour)
    # The star: dull grey pixels where a light should be, or the light itself.
    var star := Color("ffe680") if lit else Color("5c6478")
    _px(x - 1, 66, 3, 5, star)
    _px(x - 3, 68, 7, 1, star)
    _px(x, 68, 1, 1, Color("fffbe0") if lit else Color("434a5c"))
    if lit:
        _px(x, 63, 1, 3, star)
        _px(x - 6, 68, 3, 1, star)
        _px(x + 4, 68, 3, 1, star)

## A path trodden through the snow, running away between the Christmas trees.
func _road() -> void:
    for row in H - HORIZON - 4:
        var y := HORIZON + 4 + row
        var half := 2 + row * 24 / (H - HORIZON)
        var mid := 160 + int(sin(row * 0.09) * 7.0)
        _px(mid - half, y, half * 2, 1, SNOW_DARK)
        if row % 9 < 2: _px(mid - half / 2, y, maxi(1, half / 3), 1, SNOW)   # footprints and runner tracks
    for entry in [[112, 140, 34], [204, 140, 36], [88, 152, 46], [232, 154, 48], [60, 168, 58], [262, 170, 60]]:
        _spruce(entry[0], entry[1], entry[2], SPRUCE_LIGHT, SNOW_LIGHT)

## Grimlings in the wood: only their eyes show, and they blink.
func _eyes() -> void:
    for entry in [[96, 150, 44], [150, 158, 52], [206, 150, 46], [124, 170, 40], [182, 172, 42]]:
        _spruce(entry[0], entry[1], entry[2], SPRUCE, SNOW_LIGHT)
    var pairs := [Vector2i(108, 140), Vector2i(136, 151), Vector2i(166, 144), Vector2i(194, 156), Vector2i(222, 141), Vector2i(84, 152)]
    for i in pairs.size():
        if int(_time * 2.0 + i * 3) % 9 == 0: continue   # a blink
        _px(pairs[i].x, pairs[i].y, 2, 1, Color("d7e84a"))
        _px(pairs[i].x + 4, pairs[i].y, 2, 1, Color("d7e84a"))

## Alma on her way: red hat, green coat, a lantern, and her footprints behind her.
func _alma() -> void:
    for i in 7: _px(96 + i * 8, 172 - i, 2, 1, SNOW_DARK)   # footprints
    var x := 158
    var y := 150
    _px(x + 9, y + 9, 9, 9, Color(0.96, 0.76, 0.35, 0.18))   # lantern glow
    _px(x + 1, y - 9, 2, 2, Color("f3f0e6"))                 # the hat's bobble
    for row in 6: _px(x + 2 - row / 2, y - 7 + row, 2 + row, 1, Color("c8322e"))   # hat
    _px(x - 1, y - 1, 8, 1, Color("f3f0e6"))                 # its fur rim
    _px(x, y, 6, 5, Color("efc7a2"))                         # face
    _px(x + 1, y + 2, 1, 1, INK)
    _px(x + 4, y + 2, 1, 1, INK)
    _px(x - 2, y + 2, 2, 6, Color("d9a93f"))                 # a braid
    _px(x - 1, y + 5, 8, 9, Color("2f6b46"))                 # coat
    _px(x - 1, y + 9, 8, 1, INK)                             # belt
    _px(x + 7, y + 6, 4, 2, Color("2f6b46"))                 # arm
    _px(x + 11, y + 8, 1, 3, INK)                            # lantern
    _px(x + 10, y + 11, 3, 4, WARM)
    _px(x, y + 14, 2, 3, INK)                                # boots
    _px(x + 4, y + 14, 2, 3, INK)
