class_name Glow extends Fx
## Light drawn by a shader in the colours of a class, sharp at any size: power gathering, a shot in flight, a wave on the ground, a shield.
## Painted clips (Fx) carry the blows; these carry everything around them.

const KINDS := ["gather", "bolt", "ring", "burst", "rise", "bubble", "dust", "ice", "pool", "snow", "fume"]
const BOX := {gather = Vector2(76, 76), bolt = Vector2(118, 46), ring = Vector2(190, 121), burst = Vector2(120, 120), rise = Vector2(74, 118), bubble = Vector2(78, 78), dust = Vector2(84, 40),
	ice = Vector2(190, 121), pool = Vector2(190, 121), snow = Vector2(92, 118), fume = Vector2(84, 118)}

static var shader: Shader = preload("res://view/glow.gdshader")

var kind := ""
var span := 0.4

static func of(what: String, tone: Array[Color], seconds: float, size := 1.0) -> Glow:
	var g := Glow.new()
	g.kind = what
	g.span = seconds
	g.scale = Vector2(size, size)
	g.clip = {count = 1, fps = 1.0 / seconds, foot = [0, 0], cell = [0, 0]}
	g._mat.shader = shader
	g._mat.set_shader_parameter("kind", KINDS.find(what))
	g._mat.set_shader_parameter("grain", Arena.GRAIN)
	g._mat.set_shader_parameter("dark", tone[0])
	g._mat.set_shader_parameter("mid", tone[1])
	g._mat.set_shader_parameter("pale", tone[2])
	g._mat.set_shader_parameter("seed", randf() * 10.0)
	g.material = g._mat
	if what in ["bolt", "burst", "gather"]:
		g.shine(tone[1], {gather = 150.0, bolt = 170.0, burst = 230.0}[what], {gather = 0.7, bolt = 0.9, burst = 1.3}[what])
	return g

## How much of a light that stays is there now.
func on(much: float) -> void:
	_mat.set_shader_parameter("much", much)

func length() -> float:
	return span / speed

func tick(dt: float) -> void:
	time += dt * speed
	if time >= span:
		ended.emit()
		queue_free()
		return
	var k := time / span
	_mat.set_shader_parameter("k", k)
	_mat.set_shader_parameter("age", time)
	if _lamp:
		_lamp.energy = _power * (k if kind == "gather" else (1.0 - k) * (1.0 - k) if kind == "burst" else 1.0)

func _draw() -> void:
	var b: Vector2 = BOX[kind]
	draw_rect(Rect2(-b, b * 2.0), Color.WHITE)
