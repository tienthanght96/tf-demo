class_name Arena extends Node2D
## The island. Everything on it has a place (lane, depth, height); at() turns that into the screen, so nothing else knows the camera.
## It is night: NIGHT darkens all of it, the moon and every effect are real lights that fall on ground, trees and fighters alike.
## turn 0: the team stands upper left and hits down right. turn 1: upper right, hits down left. Between them the camera really turns.

const ART := preload("res://art/arena.webp")
const GRAIN := preload("res://art/grain.webp")
const PROP := preload("res://view/prop.gdshader")
const SKY := preload("res://view/sky.gdshader")
const FIELD := preload("res://view/field.gdshader")
const AIR := preload("res://view/air.gdshader")
const NIGHT := Color(0.43, 0.46, 0.72)
const TILE := Vector2(151, 142)
const TOP: Array[Vector2] = [Vector2(75.5, 1), Vector2(150, 48), Vector2(75.5, 95), Vector2(1, 48)]

var turn := 0.0:
	set(v):
		turn = v
		_place()
var dim := 0.0:             # 0 as it is, 1 dark: the stage darkens under an ultimate so light reads
	set(v):
		dim = v
		var c := Color.WHITE.lerp(Color(0.34, 0.36, 0.52), v)
		ground.modulate = c
		field.modulate = c
		flat.modulate = c
		sky.material.set_shader_parameter("dim", v)
		moon.energy = 0.82 - 0.4 * v
		for p: Dictionary in _props:
			if p.node.get_parent() == actors:      # what lies flat is darkened with its layer
				p.node.self_modulate = Color(c, p.node.self_modulate.a)
var lit := 0.0               # a flash over the whole island, fades by itself
var _night := CanvasModulate.new()
var lanes: int
var depth: int
var ground := Node2D.new()
var field := Node2D.new()    # the stone the battle is fought on
var flat := Node2D.new()     # flowers, shadows, marks that skills leave
var actors := Node2D.new()   # trees and fighters, sorted by how near they are
var sky := ColorRect.new()
var moon := PointLight2D.new()
var motes := Node2D.new()
var _air: Array[ColorRect] = []
var _plan: Dictionary
var _art: Dictionary
var _cells := {}
var _props: Array[Dictionary] = []
var _unit: float             # pixels per cell along the ground
var _low: float              # how much the camera flattens depth
var _wave := 0.0

static func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _init() -> void:
	_plan = read("res://data/arena.json")
	_art = read("res://art/arena.json")
	lanes = int(_plan.lanes)
	depth = int(_plan.depth)
	_unit = float(_plan.step) * sqrt(2.0)
	_low = sin(deg_to_rad(float(_plan.tilt)))
	var rows: Array = _plan.map.rows
	for i in rows.size():
		for j in rows[i].length():
			var k: String = rows[i][j]
			if k != ".":
				_cells[Vector2i(i + int(_plan.map.from[0]), j + int(_plan.map.from[1]))] = _art[_plan.map.legend[k]]
	_night.color = NIGHT
	add_child(_night)
	_sheet(sky, SKY, Vector2(2400, 1600))
	add_child(sky)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground.draw.connect(_draw_ground)
	add_child(ground)
	field.material = ShaderMaterial.new()
	field.material.shader = FIELD
	field.material.set_shader_parameter("grain", GRAIN)
	field.draw.connect(_draw_field)
	add_child(field)
	add_child(flat)
	_mist(0.9, 0.0)
	actors.y_sort_enabled = true
	add_child(actors)
	_mist(0.35, 1.0)
	var add_ := CanvasItemMaterial.new()
	add_.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	motes.material = add_
	motes.draw.connect(_draw_motes)
	add_child(motes)
	moon.texture = Fx.ball()
	moon.color = Color(0.86, 0.93, 1.0)
	moon.scale = Vector2(6.4, 4.2)
	moon.energy = 0.82
	add_child(moon)
	var wind := ShaderMaterial.new()
	wind.shader = PROP
	for p: Array in _plan.flat:
		_prop(p, flat, null)
	for p: Array in _plan.props:
		_prop(p, actors, wind)
	_place()

func _prop(p: Array, into: Node2D, wind: Material) -> void:
	var r: Array = _art[p[0]]
	var s := Sprite2D.new()
	s.texture = ART
	s.region_enabled = true
	s.region_rect = Rect2(r[0], r[1], r[2], r[3])
	s.centered = false
	s.offset = Vector2(-r[2] / 2.0, -r[3] + (r[3] / 2.0 if wind == null else minf(22.0, r[3] * 0.28)))
	s.material = wind
	into.add_child(s)
	_props.append({node = s, spot = Vector2(p[1], p[2]), tall = wind != null and r[3] > 90, size = Vector2(r[2], r[3])})

func _angle() -> float:
	return PI / 4.0 + turn * PI / 2.0

## Screen place of a spot on the island, `high` pixels above the ground.
func at(lane: float, deep: float, high := 0.0) -> Vector2:
	var x := (deep - (depth - 1) / 2.0) * _unit
	var z := (lane - (lanes - 1) / 2.0) * _unit
	var a := _angle()
	return Vector2(x * cos(a) - z * sin(a), (x * sin(a) + z * cos(a)) * _low - high)

## Which way the team hits on the screen: 1 right, -1 left. Axies show their 90 degree side for 1 and the 0 degree side for -1.
func ahead() -> float:
	return 1.0 if turn < 0.5 else -1.0

func _place() -> void:
	ground.queue_redraw()
	field.queue_redraw()
	for r: ColorRect in _air + [sky]:
		(r.material as ShaderMaterial).set_shader_parameter("angle", _angle())
	for p in _props:
		p.node.position = at(p.spot.x, p.spot.y)

func tick(dt: float, watched: Array[Rect2]) -> void:
	_wave += dt
	motes.queue_redraw()
	if lit > 0.0 or _night.color != NIGHT:
		_night.color = NIGHT.lerp(Color(0.92, 0.95, 1.0), minf(0.75, lit * 0.6))
		lit = maxf(0.0, lit - dt * 3.2 * maxf(0.35, lit))
	for p in _props:
		if not p.tall:
			continue
		var s: Sprite2D = p.node
		var box := Rect2(s.position + s.offset, p.size).grow(-14.0)
		var hides := watched.any(func(r: Rect2) -> bool: return r.end.y < s.position.y and r.intersects(box))
		s.self_modulate.a = move_toward(s.self_modulate.a, 0.35 if hides else 1.0, dt * 4.0)

func _sheet(r: ColorRect, look: Shader, half: Vector2) -> void:
	r.position = -half
	r.size = half * 2.0
	r.material = ShaderMaterial.new()
	r.material.shader = look
	for k: String in {unit = _unit, low = _low}:
		r.material.set_shader_parameter(k, {unit = _unit, low = _low}[k])
	r.material.set_shader_parameter("grain", GRAIN)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _mist(mist: float, beams: float) -> void:
	var r := ColorRect.new()
	_sheet(r, AIR, Vector2(1500, 1000))
	r.material.set_shader_parameter("mist", mist)
	r.material.set_shader_parameter("beams", beams)
	_air.append(r)
	add_child(r)

func _draw_field() -> void:
	var a := Vector2(-0.5, -0.5)
	var b := Vector2(lanes - 0.5, depth - 0.5)
	var at_ := PackedVector2Array([at(a.x, a.y), at(b.x, a.y), at(b.x, b.y), at(a.x, b.y)])
	field.draw_polygon(at_, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2.ZERO, Vector2(lanes, 0), Vector2(lanes, depth), Vector2(0, depth)]))

## Little lights that drift over the island: they climb slowly, sway and blink.
func _draw_motes() -> void:
	var dot := Fx.ball()
	for i in 54:
		var h := fposmod(i * 0.61803, 1.0)
		var g := fposmod(i * 0.75487, 1.0)
		var life := fposmod(_wave * (0.05 + 0.05 * g) + h * 7.0, 1.0)
		var p := at(lerpf(-3.5, 7.5, h) + sin(_wave * 0.31 + i) * 0.4, lerpf(-3.5, 10.5, g) + cos(_wave * 0.23 + i * 2.0) * 0.4, 10.0 + life * 150.0)
		var c := (Color(0.55, 0.95, 1.0) if i % 3 else Color(1.0, 0.82, 0.45))
		var s := (3.0 + 4.0 * fposmod(i * 0.37, 1.0))
		var on := sin(life * PI) * (0.55 + 0.45 * sin(_wave * 2.1 + i * 1.7))
		motes.draw_texture_rect(dot, Rect2(p - Vector2(s, s) * 3.0, Vector2(s, s) * 6.0), false, Color(c, 0.30 * on))
		motes.draw_texture_rect(dot, Rect2(p - Vector2(s, s) * 0.8, Vector2(s, s) * 1.6), false, Color(c.lerp(Color.WHITE, 0.6), 0.95 * on))

func _draw_ground() -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var size := ART.get_size()
	var quad := func(p: Array[Vector2], t: Array[Vector2], from: Vector2, c: Color) -> void:
		var n := pts.size()
		for i in 4:
			pts.append(p[i])
			uvs.append((from + t[i]) / size)
			cols.append(c)
		idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var cliff := Vector2(0, float(_plan.cliff))
	var a := _angle()
	# the cliffs first, then the grass over their upper edge
	for side: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
		var n := Vector2(side.y * cos(a) - side.x * sin(a), side.y * sin(a) + side.x * cos(a))
		if n.y < 0.01:
			continue
		for c: Vector2i in _cells:
			if _cells.has(c + side):
				continue
			var from := Vector2(_cells[c][0], _cells[c][1])
			var m := Vector2(c) + Vector2(side) * 0.5
			var e := Vector2(side.y, side.x) * 0.5
			var p := at(m.x - e.x, m.y - e.y)
			var q := at(m.x + e.x, m.y + e.y)
			if p.x > q.x:
				var keep := p
				p = q
				q = keep
			var box: Array[Vector2] = [p, q, q + cliff, p + cliff]
			quad.call(box, [Vector2(1, 48), Vector2(75, 95), Vector2(75, 140), Vector2(1, 93)] as Array[Vector2], from, Color.WHITE)
			quad.call(box, [Vector2(76, 95), Vector2(150, 48), Vector2(150, 93), Vector2(76, 140)] as Array[Vector2], from, Color(1, 1, 1, smoothstep(-0.25, 0.25, n.x)))
	for c: Vector2i in _cells:
		var box: Array[Vector2] = [at(c.x - 0.5, c.y - 0.5), at(c.x - 0.5, c.y + 0.5), at(c.x + 0.5, c.y + 0.5), at(c.x + 0.5, c.y - 0.5)]
		quad.call(box, TOP, Vector2(_cells[c][0], _cells[c][1]), Color.WHITE)
	RenderingServer.canvas_item_add_triangle_array(ground.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), ART.get_rid())
