class_name Look
## What the interface is made of: ivory and dark clear glass, thin grey lines that end in a dot, signs drawn with a soft round pen, and
## Axie's own class icons (tools/ui.sh packs both into art/ui.webp). No gold frames, no bevels, no shine: colour belongs to the
## classes, to health and to what is chosen.

const INK := Color("#11171c")
const IVORY := Color("#f4ecd8")
const MUTED := Color("#b9b8ab")
const LINE := Color("#d5d3c6")
const DARK := Color("#2c3136")        # letters on ivory
const NAVY := Color("#24426a")        # the flag of what is on now
const HP := Color("#62cf8f")
const HP_FOE := Color("#e56d62")
const FURY := Color("#f4c451")
const GOLD := Color("#ffd866")        # chosen, ready
const GOOD := Color("#8fdc9f")
const BAD := Color("#f49a86")
const SKY := Color("#8fcdf0")         # a shield
const VENOM := Color("#a87be8")
const STATE := {stun = Color("#ffd866"), slow = Color("#9fdcff"), poison = Color("#c39bf5"), boost = Color("#ffb066")}

const FACES := {
	body = preload("res://art/MPlusRounded-Medium.ttf"),
	bold = preload("res://art/MPlusRounded-Bold.ttf"),
	title = preload("res://art/MPlusRounded-ExtraBold.ttf"),
}
const SHEET := preload("res://art/ui.webp")
const STAR := preload("res://art/star.webp")

static var _tones: Dictionary
static var _fonts := {}
static var _at := {}
static var _soft: Texture2D
static var _box := StyleBoxFlat.new()

## dark, middle, light, white, line of a class
static func tone(cls: String) -> Array[Color]:
	if _tones.is_empty():
		_tones = JSON.parse_string(FileAccess.get_file_as_string("res://data/tones.json"))
	var out: Array[Color] = []
	for h: String in _tones[cls]:
		out.append(Color(h))
	return out

# ---- letters

static func font(face := "bold") -> Font:
	if not _fonts.has(face):
		var f := FontVariation.new()
		f.base_font = FACES[face]
		var ts := TextServerManager.get_primary_interface()
		f.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("tnum"): 1}      # figures as tall as capitals, all of one width
		_fonts[face] = f
	return _fonts[face]

static func wide(what: String, size: int, face := "bold") -> float:
	return font(face).get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## `at` is the left end of the line the letters stand on. align: -1 from there to the right, 0 centred on it, 1 ending there.
## halo: a soft dark edge for letters that stand on the island instead of on ink.
static func text(on: CanvasItem, at: Vector2, what: String, size: int, fill := IVORY, face := "bold", align := -1, halo := 0.0) -> void:
	var f := font(face)
	if align >= 0:
		at.x -= wide(what, size, face) * (0.5 if align == 0 else 1.0)
	if halo > 0.0:
		on.draw_string_outline(f, at + Vector2(0, 1), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(halo * 2.0), Color(INK, 0.16 * fill.a))
		on.draw_string_outline(f, at + Vector2(0, 1), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(halo), Color(INK, 0.50 * fill.a))
	on.draw_string(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fill)

## The same, but no wider than `room`: long names shrink.
static func fitted(on: CanvasItem, at: Vector2, what: String, size: int, room: float, fill := IVORY, face := "bold", align := -1) -> void:
	while size > 9 and wide(what, size, face) > room:
		size -= 1
	text(on, at, what, size, fill, face, align)

# ---- things

static func spot(name: String) -> Rect2:
	if _at.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/ui.json"))
		for k: String in d:
			_at[k] = Rect2(d[k][0], d[k][1], d[k][2], d[k][3])
	return _at[name]

## A thing around `at`; `size` is the wide side of its picture.
static func icon(on: CanvasItem, name: String, at: Vector2, size: float, tint := Color.WHITE) -> void:
	var r := spot(name)
	var s := Vector2(size, size * r.size.y / r.size.x)
	on.draw_texture_rect_region(SHEET, Rect2(at - s / 2.0, s), r, tint)

## A round light that thins out to nothing, for glows behind things.
static func soft() -> Texture2D:
	if _soft == null:
		var g := GradientTexture2D.new()
		g.gradient = Gradient.new()
		g.gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 1.0])
		g.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 128
		g.height = 128
		_soft = g
	return _soft

static func glow(on: CanvasItem, at: Vector2, size: float, tint: Color) -> void:
	on.draw_texture_rect(soft(), Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), false, tint)

## The turning star of the last picture; turn 0..1 brings it back to its face.
static func star(on: CanvasItem, at: Vector2, size: float, turn := 0.0, tint := Color.WHITE) -> void:
	var i := int(roundf(fposmod(turn, 1.0) * 16.0)) % 16
	var z := STAR.get_width() / 4.0
	on.draw_texture_rect_region(STAR, Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), Rect2(i % 4 * z, i / 4 * z, z, z), tint)

## A sign in one colour.
static func sign_(on: CanvasItem, name: String, at: Vector2, size: float, tint := IVORY) -> void:
	icon(on, name, at, size, tint)

## The class on a small dark round: for places where its icon alone would get lost.
static func badge(on: CanvasItem, cls: String, at: Vector2, size: float, alpha := 1.0) -> void:
	on.draw_circle(at, size * 0.5 + 1.0, Color(tone(cls)[1], 0.75 * alpha), true, -1.0, true)
	on.draw_circle(at, size * 0.5, Color(0.10, 0.12, 0.17, alpha), true, -1.0, true)
	icon(on, cls, at, size * 0.92, Color(1, 1, 1, alpha))

## A shape with round corners, or round ends when `radius` is left out.
static func round_(on: CanvasItem, r: Rect2, fill: Color, radius := -1.0, line := Color(0, 0, 0, 0), thick := 0, glow_ := Color(0, 0, 0, 0), wide_ := 0) -> void:
	_box.bg_color = fill
	_box.set_corner_radius_all(int(ceilf(minf(r.size.x, r.size.y) / 2.0)) if radius < 0.0 else int(radius))
	_box.corner_detail = 12
	_box.anti_aliasing_size = 0.8
	_box.border_color = line
	_box.set_border_width_all(thick)
	_box.shadow_color = glow_
	_box.shadow_size = wide_
	on.draw_style_box(_box, r)

## The dark that lies under words: full on one side of `r`, gone on the other. `from` points to the clear side.
static func veil(on: CanvasItem, r: Rect2, from: Vector2, alpha := 0.8, tint := INK) -> void:
	var n := 8
	var flat := absf(from.x) > 0.5
	for i in n:
		var a := i / float(n)
		var b := (i + 1.0) / n
		var ca := Color(tint, alpha * smoothstep(0.0, 1.0, a))
		var cb := Color(tint, alpha * smoothstep(0.0, 1.0, b))
		if from.x + from.y > 0.0:
			var keep := a
			a = 1.0 - b
			b = 1.0 - keep
			var c := ca
			ca = cb
			cb = c
		if flat:
			on.draw_polygon(PackedVector2Array([r.position + r.size * Vector2(a, 0), r.position + r.size * Vector2(b, 0), r.position + r.size * Vector2(b, 1), r.position + r.size * Vector2(a, 1)]), PackedColorArray([ca, cb, cb, ca]))
		else:
			on.draw_polygon(PackedVector2Array([r.position + r.size * Vector2(0, a), r.position + r.size * Vector2(1, a), r.position + r.size * Vector2(1, b), r.position + r.size * Vector2(0, b)]), PackedColorArray([ca, ca, cb, cb]))

## The dark under a whole side of the picture, from `x` to the right edge: it has no border, it only thins out towards the island.
static func side(on: CanvasItem, x: float, to: Vector2, alpha := 0.72) -> void:
	veil(on, Rect2(x - 84.0, 0, 110.0, to.y), Vector2.LEFT, alpha)
	on.draw_rect(Rect2(x + 26.0, 0, to.x - x - 26.0, to.y), Color(INK, alpha))

## A band of dark that is gone at both ends, for words in the middle of the picture.
static func band(on: CanvasItem, r: Rect2, alpha := 0.7) -> void:
	var end := r.size.x * 0.30
	veil(on, Rect2(r.position, Vector2(end, r.size.y)), Vector2.LEFT, alpha)
	on.draw_rect(Rect2(r.position + Vector2(end, 0), Vector2(r.size.x - 2.0 * end, r.size.y)), Color(INK, alpha))
	veil(on, Rect2(r.position + Vector2(r.size.x - end, 0), Vector2(end, r.size.y)), Vector2.RIGHT, alpha)

## Three pieces side by side: the ends keep their shape, the middle stretches. `shown` 0..1 uncovers it from the left.
static func _long(on: CanvasItem, name: String, r: Rect2, head: float, tail: float, tint: Color, shown := 1.0) -> void:
	var s := spot(name)
	var k := r.size.y / s.size.y
	k *= minf(1.0, r.size.x / ((head + tail) * k + 1.0))
	var x := [0.0, head * k, r.size.x - tail * k, r.size.x]
	var u := [0.0, head, s.size.x - tail, s.size.x]
	var end := r.size.x * shown
	for i in 3:
		if end <= x[i] or x[i + 1] - x[i] < 0.01:
			continue
		var part := minf(1.0, (end - x[i]) / (x[i + 1] - x[i]))
		on.draw_texture_rect_region(SHEET, Rect2(r.position + Vector2(x[i], 0), Vector2((x[i + 1] - x[i]) * part, r.size.y)), Rect2(s.position + Vector2(u[i], 0), Vector2((u[i + 1] - u[i]) * part, s.size.y)), tint)

## One pull of a wet brush, for a line of words on the island.
static func stroke(on: CanvasItem, r: Rect2, tint := Color(INK, 0.8), shown := 1.0) -> void:
	_long(on, "wash", r, 180.0, 620.0, tint, shown)

## A strip of ivory paper with round ends.
static func paper(on: CanvasItem, r: Rect2, tint := Color.WHITE) -> void:
	_long(on, "pill", r, 72.0, 72.0, tint)

## A thin line that ends in a dot on either side.
static func rule(on: CanvasItem, at: Vector2, wide_: float, alpha := 0.6) -> void:
	if wide_ < 8.0:
		return
	var half := Vector2(wide_ / 2.0, 0)
	on.draw_line(at - half, at + half, Color(LINE, 0.62 * alpha), 1.4, true)
	for s: float in [-1.0, 1.0]:
		on.draw_circle(at + half * s, 2.6, Color(LINE, alpha), true, -1.0, true)

## The same between two rows, from its left end.
static func hair(on: CanvasItem, from: Vector2, wide_: float, alpha := 0.42) -> void:
	rule(on, from + Vector2(wide_ / 2.0, 0), wide_, alpha)

## Health: thin, flat, round at the ends. `late` follows more slowly and shows how much was just lost.
static func bar(on: CanvasItem, r: Rect2, part: float, fill: Color, late := 0.0) -> void:
	round_(on, r.grow(1.2), Color(INK, 0.62))
	round_(on, r, Color(IVORY, 0.14))
	var least := r.size.y
	if late > part + 0.004:
		round_(on, Rect2(r.position, Vector2(maxf(least, r.size.x * minf(late, 1.0)), r.size.y)), Color(IVORY, 0.78))
	if part > 0.003:
		round_(on, Rect2(r.position, Vector2(maxf(least, r.size.x * minf(part, 1.0)), r.size.y)), fill)

## A number on a small round of ivory, or of dark glass.
static func number(on: CanvasItem, at: Vector2, n: int, size := 24.0, lit := true) -> void:
	on.draw_circle(at, size * 0.5 + 1.5, Color(INK, 0.45), true, -1.0, true)
	on.draw_circle(at, size * 0.5, IVORY if lit else NAVY, true, -1.0, true)
	text(on, at + Vector2(0, size * 0.235), str(n), int(size * 0.66), DARK if lit else IVORY, "title", 0)

## A sword for one that fights near, an arrow for one that shoots.
static func kind(on: CanvasItem, at: Vector2, near: bool, size := 20.0, tint := MUTED) -> void:
	icon(on, "near" if near else "far", at, size, tint)

## A picture with round corners and a thin line round it.
static func framed(on: CanvasItem, pic: Texture2D, r: Rect2, from: Rect2, radius: float, line: Color, thick := 1.5, tint := Color.WHITE) -> void:
	var p := PackedVector2Array()
	var u := PackedVector2Array()
	for i in 4:
		var c := Vector2(r.end.x - radius if i in [0, 3] else r.position.x + radius, r.end.y - radius if i in [0, 1] else r.position.y + radius)
		for j in 7:
			p.append(c + Vector2.from_angle((i + j / 6.0) * PI / 2.0) * radius)
	for q in p:
		u.append((from.position + (q - r.position) / r.size * from.size) / pic.get_size())
	on.draw_polygon(p, PackedColorArray([tint]), u, pic)
	p.append(p[0])
	on.draw_polyline(p, line, thick, true)

## A live portrait in a round bowl: cut by the rim below, free to rise over it above.
static func face(id: String, at: Vector2, radius: float, size: float) -> Rig:
	var f := Rig.make(id)
	f.scale = Vector2(size, size)
	f.face(-1)
	f.position = at + Vector2(0, radius * 0.04) - f.spot("eyes")
	f.bowl(at, radius)
	return f
