class_name Reel extends RefCounted
## A large effect at full size, for the last scene: one picture per frame, too many to keep unpacked, so a few are unpacked ahead on other
## threads and two are on the graphics card, melting into each other. It comes in two nodes, `back` and `front`: whoever stands between
## them stands inside the effect. Made by tools/reel.mjs.

const AHEAD := 12

class Frame:
	var bytes: PackedByteArray
	var picture := Image.new()
	var task := -1
	func run() -> void:
		picture.load_webp_from_buffer(bytes)

class Sheet extends Node2D:
	var picture: Texture2D
	var cell: Vector2
	var foot: Vector2
	var drop := 0.0          # drawn this far below where it is sorted
	func _draw() -> void:
		if picture:
			draw_texture_rect_region(picture, Rect2(-foot + Vector2(0, drop / scale.y), cell), Rect2(Vector2.ZERO, cell))

var back := Sheet.new()
var front := Sheet.new()
var time := 0.0
var seconds := 3.0           # how long the whole reel takes
var hit := 0.7               # the part of it after which the blow lands
var _head: Dictionary
var _file: FileAccess
var _starts := PackedInt64Array()
var _frames := {}            # number -> Frame being unpacked or waiting to be shown
var _now: ImageTexture
var _next: ImageTexture
var _at := -1
var _lamp := PointLight2D.new()

static func open(name: String) -> Reel:
	var r := Reel.new()
	r._file = FileAccess.open(ReelStore.path(name), FileAccess.READ)
	if r._file == null:
		push_error("no reel called " + name)
		return null
	var length := r._file.get_32()
	r._head = JSON.parse_string(r._file.get_buffer(length).get_string_from_utf8())
	var start := 4 + length
	for s: float in r._head.sizes:
		r._starts.append(start)
		start += int(s)
	r.hit = r._head.hit
	for s: Sheet in [r.back, r.front]:
		s.cell = Vector2(r._head.cell[0], r._head.cell[1])
		s.foot = Vector2(r._head.foot[0], r._head.foot[1])
		s.material = ShaderMaterial.new()
		s.material.shader = preload("res://view/reel.gdshader")
		s.material.set_shader_parameter("front", s == r.front)
	r._lamp.texture = Fx.ball()
	r._lamp.color = Color(r._head.hue)
	r._lamp.energy = 0.0
	r._lamp.scale = Vector2(1.0, 0.7) * r.back.cell.x / 128.0
	r.back.add_child(r._lamp)
	r._ask(0)
	return r

func count() -> int:
	return int(_head.count)

## `side`: how many pixels of the island one side of the square it was drawn in takes.
func put(size: float, flip: bool) -> void:
	var k := size / float(_head.side)
	for s: Sheet in [back, front]:
		s.scale = Vector2(-k if flip else k, k)

func airy(light: float, gain := 1.0) -> void:
	for s: Sheet in [back, front]:
		s.material.set_shader_parameter("light", light)
		s.material.set_shader_parameter("gain", gain)

func _ask(from: int) -> void:
	for i in range(from, mini(from + AHEAD, count())):
		if not _frames.has(i):
			var f := Frame.new()
			_file.seek(_starts[i])
			f.bytes = _file.get_buffer(int(_head.sizes[i]))
			f.task = WorkerThreadPool.add_task(f.run)
			_frames[i] = f

func _take(i: int) -> Image:
	_ask(i)
	var f: Frame = _frames[i]
	WorkerThreadPool.wait_for_task_completion(f.task)
	_frames.erase(i)
	return f.picture

func done() -> bool:
	return time >= seconds

## 0..1: how far the reel has come.
func part() -> float:
	return clampf(time / seconds, 0.0, 1.0)

func tick(dt: float) -> void:
	time += dt
	var last := count() - 1
	var at := part() * last
	var n := mini(int(at), last)
	if n != _at:
		var after := mini(n + 1, last)
		if n == _at + 1 and _next:
			var swap := _now
			_now = _next
			_next = swap
		else:      # the first frame, or a jump
			_now = _show(_now, n)
		_next = _show(_next, after) if after > n else _now
		for i: int in _frames.keys():      # left behind by a jump
			if i <= after:
				_take(i)
		_at = n
		_ask(after + 1)
		for s: Sheet in [back, front]:
			s.picture = _now
			s.material.set_shader_parameter("next_", _next)
			s.queue_redraw()
	var k := clampf(at - n, 0.0, 1.0)
	for s: Sheet in [back, front]:
		s.material.set_shader_parameter("k", k)
	_lamp.energy = 1.4 * lerpf(_head.shine[n], _head.shine[mini(n + 1, last)], k) * back.modulate.a

func _show(into: ImageTexture, n: int) -> ImageTexture:
	var picture := _take(n)
	if into == null:
		return ImageTexture.create_from_image(picture)
	into.update(picture)
	return into

func fade(a: float) -> void:
	back.modulate.a = a
	front.modulate.a = a

## Every thread must have come home before the reel goes.
func close() -> void:
	for f: Frame in _frames.values():
		WorkerThreadPool.wait_for_task_completion(f.task)
	_frames.clear()
	for s: Sheet in [back, front]:
		if is_instance_valid(s):
			s.queue_free()
