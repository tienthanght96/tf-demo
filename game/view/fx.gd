class_name Fx extends Node2D
## Plays one baked effect as light over the scene. The node stands where the effect touches the ground. Time only moves in tick().
## Frames melt into each other, so 30 pictures a second look smooth at 60, and each clip lights the ground and the fighters around it.

signal ended

static var _index: Dictionary
static var _pics := {}
static var _ball: Texture2D

var clip: Dictionary
var time := 0.0
var speed := 1.0
var middle := false      # the node stands in the middle of the picture: for effects born on a part, not on the ground
var low := false:        # only what lies in front of the foot: a target stands in the water, not behind it
	set(v):
		if v != low:
			low = v
			queue_redraw()
var draw_offset := 0.0   # drawn this far below where it is sorted
var stay := 0.0          # seconds the last frame fades out over
var _pic: Texture2D
var _mat := ShaderMaterial.new()
var _frame := -1
var _lamp: PointLight2D
var _power := 1.0

static func make(name: String, size := 1.0, flip := false) -> Fx:
	var f := Fx.new()
	f._pic = picture(name)
	f.clip = _index.get(name, {})
	f.scale = Vector2(-size if flip else size, size)
	f._mat.shader = preload("res://view/fx.gdshader")
	f.material = f._mat
	if f._pic:
		f.shine(Color(f.clip.hue), maxf(f.clip.cell[0], f.clip.cell[1]) * f._zoom() * 0.95, 1.5)
	return f

## A lamp that shines as brightly as the picture of the moment.
func shine(c: Color, wide: float, power: float) -> void:
	_lamp = PointLight2D.new()
	_lamp.texture = ball()
	_lamp.color = c
	_lamp.scale = Vector2(1.0, 0.7) * wide / 128.0
	_lamp.energy = 0.0
	_power = power
	add_child(_lamp)

func dim_lamp(by: float) -> void:
	_power *= by

## The round fall-off every lamp shares.
static func ball() -> Texture2D:
	if _ball == null:
		var g := GradientTexture2D.new()
		g.gradient = Gradient.new()
		g.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
		g.gradient.colors = PackedColorArray([Color.WHITE, Color(0.62, 0.62, 0.62), Color(0.2, 0.2, 0.2), Color.BLACK])
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 256
		g.height = 256
		_ball = g
	return _ball

## 0 paints over what is behind it and keeps its own drawing, 1 only adds light. A large bright effect over a bright body needs little.
func airy(light: float, gain := 1.0) -> void:
	_mat.set_shader_parameter("light", light)
	_mat.set_shader_parameter("gain", gain)

static func picture(name: String) -> Texture2D:
	if not _pics.has(name):
		if not _read().has(name):
			push_error("no effect called " + name)
			return null
		if not Ahead.take("fx/" + name):
			_pics[name] = webp("res://vfx/%s.webp" % name)
	return _pics[name]

## Asks for a clip ahead of time, so the first use does not stutter.
static func want(name: String) -> void:
	if not _pics.has(name) and _read().has(name):
		Ahead.want("fx/" + name, _unpack.bind("res://vfx/%s.webp" % name), func(i: Image) -> void: _pics[name] = ImageTexture.create_from_image(i))

## Lets go of a clip that will not be needed again soon.
static func drop(name: String) -> void:
	_pics.erase(name)

static func _read() -> Dictionary:
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string("res://vfx/index.json"))
	return _index

static func _unpack(path: String) -> Image:
	var i := Image.new()
	i.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	if i.detect_alpha() != Image.ALPHA_NONE:
		i.fix_alpha_edges()
	return i

static func webp(path: String) -> Texture2D:
	return ImageTexture.create_from_image(_unpack(path))

## Seconds until the effect is at its brightest: that is when the blow should land.
func peak() -> float:
	for i in clip.shine.size():
		if clip.shine[i] >= 0.72:
			return i / (float(clip.fps) * speed)
	return 0.0

static func has(name: String) -> bool:
	return _read().has(name)

func length() -> float:
	return clip.count / (float(clip.fps) * speed)

func tick(dt: float) -> void:
	time += dt * speed
	var last := int(clip.count) - 1
	var at := time * float(clip.fps)
	var n := mini(int(at), last)
	if at > last + 1:
		var over: float = time - clip.count / float(clip.fps)
		if over >= stay:
			ended.emit()
			queue_free()
			return
		modulate.a = 1.0 - over / stay
	var next := mini(n + 1, last)
	if n != _frame:
		_frame = n
		queue_redraw()
		_mat.set_shader_parameter("step_", (_cell(next) - _cell(n)) / _pic.get_size())
	_mat.set_shader_parameter("k", clampf(at - n, 0.0, 1.0))
	if _lamp:
		_lamp.energy = _power * lerpf(clip.shine[n], clip.shine[next], clampf(at - n, 0.0, 1.0)) * modulate.a

func _cell(n: int) -> Vector2:
	return Vector2(n % int(clip.columns), n / int(clip.columns)) * Vector2(clip.cell[0], clip.cell[1])

## Large clips are baked smaller than they are shown, to fit on one sheet.
func _zoom() -> float:
	return float(clip.get("zoom", 1.0))

func _draw() -> void:
	if _pic == null or _frame < 0:
		return
	var cell := Vector2(clip.cell[0], clip.cell[1])
	var foot := cell / 2.0 if middle else Vector2(clip.foot[0], clip.foot[1])
	var top := Vector2(0, foot.y if low else 0.0)
	draw_texture_rect_region(_pic, Rect2((top - foot) * _zoom() + Vector2(0, draw_offset / scale.y), (cell - top) * _zoom()), Rect2(_cell(_frame) + top, cell - top))
