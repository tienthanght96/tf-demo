class_name CardView extends Control
## One card: its picture with round corners, its name below. Cast, it does not move: it flashes, stays lit, and a light runs round its
## edge as long as the skill plays; cooling down, a dark clock hand opens.

const SIZE := Vector2(86, 94)
const PIC := Vector2(86, 75)
const EDGE := 4.0
const SHEEN := preload("res://ui/card.gdshader")

var card: String
var cast := 0.0            # 1 while its skill plays
var wait := 0.0            # 1 just used .. 0 ready; the battle sets it
var off := false           # its Axie lies on the ground
var named := true
var _on := false
var _time := 0.0
var _flash := 0.0
var _face := Control.new()
var _mat := ShaderMaterial.new()

static func make(id: String) -> CardView:
	var c := CardView.new()
	c.card = id
	c.custom_minimum_size = SIZE
	c.size = SIZE
	var big := PIC + Vector2(EDGE, EDGE) * 2.0
	c._mat.shader = SHEEN
	c._mat.set_shader_parameter("light", Look.tone(Cards.info(id).cls)[2])
	c._mat.set_shader_parameter("size", big)
	c._mat.set_shader_parameter("edge", EDGE)
	c._face.material = c._mat
	c._face.position = -Vector2(EDGE, EDGE)
	c._face.size = big
	c._face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := 252.0 / PIC.x      # pixels of the painting to one of ours
	c._face.draw.connect(func() -> void: c._face.draw_texture_rect_region(Cards.picture(id), Rect2(Vector2.ZERO, big), Rect2(Vector2(19, 13) - Vector2(EDGE, EDGE) * k, big * k)))
	c.add_child(c._face)
	return c

func start() -> void:
	_on = true
	_time = 0.0
	_flash = 1.0

func stop() -> void:
	_on = false

func tick(dt: float) -> void:
	_time += dt
	var was := cast
	cast = move_toward(cast, 1.0 if _on else 0.0, dt * (9.0 if _on else 3.5))
	_flash = maxf(0.0, _flash - dt * 3.2)
	_mat.set_shader_parameter("run", _time * 0.62)
	_mat.set_shader_parameter("lift", cast)
	_mat.set_shader_parameter("flash", _flash * _flash)
	_mat.set_shader_parameter("wait", 1.0 if off else (0.0 if cast > 0.0 else wait))
	if cast != was:
		queue_redraw()

func _draw() -> void:
	var info := Cards.info(card)
	if cast > 0.0:
		Look.round_(self, Rect2(Vector2(3, 3), PIC - Vector2(6, 6)), Color(Look.INK, 0.4), 8.0, Color(0, 0, 0, 0), 0, Color(Look.tone(info.cls)[2], 0.42 * cast), 15)
	if named:
		Look.fitted(self, Vector2(SIZE.x / 2.0, SIZE.y - 4.5), info.name, 13, SIZE.x, Look.MUTED.lerp(Look.IVORY, 0.35 + 0.65 * cast), "bold", 0)
