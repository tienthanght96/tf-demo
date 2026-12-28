class_name Rig extends Node2D
## A Spine character on screen. Node2D position = the feet. Time only moves in tick(), so the stage can freeze or slow it.

signal ended(anim: String)

const IDLE := "action/idle/normal"
const SKIN := preload("res://view/rig.gdshader")
const EDGE := preload("res://view/rig_edge.gdshader")

var data: RigData
var anim := ""
var time := 0.0
var speed := 1.0
var loop := true
var turn := 0.0:           # 0 as drawn, three quarters to the side; 1 looking straight out of the picture
	set(v):
		if v != turn:
			turn = v
			for m: ShaderMaterial in ([_mat, _edge.material] if _edge else [_mat]):
				m.set_shader_parameter("turn", v)
var _then := ""            # looped after a one-shot ends; "" = hold the last frame
var _fade := 1.0
var _fade_time := 0.1
var _was := Vector3.ZERO
var _now := Vector3.ZERO
var _order := 0
var _mat := ShaderMaterial.new()
var _edge: Node2D

static func make(rig: String) -> Rig:
	var r := Rig.new()
	r.data = RigData.of(rig)
	r._bind(r._mat, SKIN)
	r.material = r._mat
	r.play(IDLE)
	return r

func _bind(m: ShaderMaterial, s: Shader) -> void:
	m.shader = s
	m.set_shader_parameter("atlas", data.atlas)
	m.set_shader_parameter("motion", data.motion)
	m.set_shader_parameter("org", Vector3(data.org.x, data.org.y, data.step))
	m.set_shader_parameter("yaw", data.yaw)
	m.set_shader_parameter("axis", data.axis)
	m.set_shader_parameter("tall", -data.box.position.y)
	m.set_shader_parameter("grain", Arena.GRAIN)

## `again` loops it; `then` is looped once a single play ends. An unknown name is an error, never silence.
func play(name: String, again := true, then := IDLE, blend := 0.1, rate := 1.0) -> void:
	if not data.anims.has(name):
		push_error("rig %s has no animation %s" % [data.name, name])
		return
	if anim != "" and blend > 0.0:
		_was = _now
		_fade = 0.0
		_fade_time = blend
	else:
		_fade = 1.0
	anim = name
	loop = again
	_then = then
	speed = rate
	time = 0.0
	_show()

func has(name: String) -> bool:
	return data.anims.has(name)

func length(name: String) -> float:
	return data.anims[name].dur

func tick(dt: float) -> void:
	var dur: float = data.anims[anim].dur
	time += dt * speed
	_fade = minf(1.0, _fade + dt / _fade_time)
	if loop:
		time = fposmod(time, maxf(dur, 0.001))
	elif time >= dur:
		var done := anim
		if _then != "":
			var over := time - dur
			play(_then, true, "", 0.12)
			time = over
		else:
			time = dur
			if speed == 0.0:
				return
			speed = 0.0
		_show()
		ended.emit(done)
		return
	_show()

func _show() -> void:
	var a: RigData.Anim = data.anims[anim]
	var i := clampi(a.t.bsearch(time, false) - 1, 0, a.t.size() - 1)
	var j := mini(i + 1, a.t.size() - 1)
	var f := 0.0 if i == j or a.cut.has(i) else clampf((time - a.t[i]) / (a.t[j] - a.t[i]), 0.0, 1.0)
	_now = Vector3(a.at + i, a.at + j, f)
	var order := a.order[i] if a.order else 0
	if order != _order:
		_order = order
		queue_redraw()
	for m: ShaderMaterial in ([_mat, _edge.material] if _edge else [_mat]):
		m.set_shader_parameter("now", _now)
		m.set_shader_parameter("was", _was)
		m.set_shader_parameter("fade", _fade)
	if _edge:
		_edge.queue_redraw()

func _draw() -> void:
	draw_mesh(data.meshes[_order], null)

## The one place that turns a character. Pictures face left; dir > 0 turns it right.
func face(dir: float) -> void:
	scale.x = absf(scale.x) * (-1.0 if dir > 0.0 else 1.0)

func facing() -> float:
	return -signf(scale.x)

## Where a named place (horn, mouth, back, tail, eyes, body) is now, in the parent's space.
func spot(name: String) -> Vector2:
	if not data.spots.has(name):
		return transform * data.box.get_center()
	var c := int(data.spots[name])
	return transform * data.cell(int(_now.x), c).lerp(data.cell(int(_now.y), c), _now.z)

## Shows only what fits a round bowl around `at` (in the parent's space).
func bowl(at: Vector2, radius: float) -> void:
	var c := transform.affine_inverse() * at
	_mat.set_shader_parameter("bowl", Vector3(c.x, c.y, radius / absf(scale.y)))

func flash(color: Color, amount: float) -> void:
	_mat.set_shader_parameter("flash", Color(color, amount))

## How far frost and venom have crept over the body, 0..1.
func ail(ice: float, venom: float) -> void:
	_mat.set_shader_parameter("ice", ice)
	_mat.set_shader_parameter("venom", venom)

func glow(color: Color, amount: float) -> void:
	_mat.set_shader_parameter("glow", Color(color, amount))

## Two inks only, for the black and white beat of a last blow.
func stark(amount: float, lit := Color.WHITE, unlit := Color.BLACK) -> void:
	_mat.set_shader_parameter("stark", amount)
	_mat.set_shader_parameter("lit", lit)
	_mat.set_shader_parameter("unlit", unlit)

## Holds one moment of an animation, 0 start .. 1 end.
func pose(name: String, part: float) -> void:
	if anim != name:
		play(name, false, "", 0.0)
	time = data.anims[name].dur * clampf(part, 0.0, 1.0)
	_show()

func burn(amount: float, color := Color(1, 0.8, 0.4)) -> void:
	_mat.set_shader_parameter("gone", amount)
	_mat.set_shader_parameter("ember", color)

## Outline of the silhouette, `px` wide in rig pixels. px 0 removes it.
func outline(color: Color, px: float) -> void:
	if px <= 0.0:
		if _edge:
			_edge.free()
			_edge = null
		return
	if not _edge:
		_edge = Node2D.new()
		_edge.show_behind_parent = true
		_edge.material = ShaderMaterial.new()
		_bind(_edge.material, EDGE)
		_edge.material.set_shader_parameter("turn", turn)
		_edge.draw.connect(_draw_edge)
		add_child(_edge)
	_edge.set_meta("px", px)
	(_edge.material as ShaderMaterial).set_shader_parameter("edge", color)
	_show()

func _draw_edge() -> void:
	var px: float = _edge.get_meta("px")
	var n := clampi(int(px * absf(global_scale.y) * 1.6), 10, 36)   # enough copies that the rim shows no steps
	for i in n:
		_edge.draw_set_transform(Vector2.from_angle(TAU * i / n) * px)
		_edge.draw_mesh(data.meshes[_order], null)
