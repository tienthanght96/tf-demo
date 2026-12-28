class_name Curtain extends CanvasLayer
## From one picture to the next: night mist closes, the classes of the team light up in it one after another, and it opens on
## something new. While it is shut the pictures the next scene needs are unpacked.

const SHUT := 0.70       # until nothing of the old picture is left
const HOLD := 0.55
const OPEN := 1.05
const LONGEST := 5.0     # it never waits for pictures longer than this

var _sheet := ColorRect.new()
var _signs := Node2D.new()
var _t := -1.0           # since it began; below 0 there is no curtain
var _opens := 0.0        # when it began to open; 0 not yet
var _todo: Callable
var _team: Array[String] = []

func _init() -> void:
	layer = 20
	_sheet.material = ShaderMaterial.new()
	_sheet.material.shader = preload("res://ui/curtain.gdshader")
	_sheet.material.set_shader_parameter("grain", Arena.GRAIN)
	add_child(_sheet)
	add_child(_signs)
	_signs.draw.connect(_draw_signs)
	visible = false

## Closes, does `what`, opens again. `classes`: whose signs shine meanwhile. `shut`: it is closed from the start.
func through(classes: Array[String], what: Callable, shut := false) -> void:
	if busy():
		return
	_team = classes
	_todo = what
	_opens = 0.0
	_t = SHUT if shut else 0.0
	var a := Look.tone(classes[0] if classes else "aquatic")
	var b := Look.tone(classes[-1] if classes else "bird")
	_sheet.material.set_shader_parameter("one", a[2])
	_sheet.material.set_shader_parameter("two", b[2])
	_sheet.material.set_shader_parameter("t", randf() * 40.0)
	visible = true
	if not shut:
		Sound.play("closed", Vector2.INF, SHUT)
	tick(0.0)

## Nothing can be clicked and no battle runs.
func busy() -> bool:
	return _t >= 0.0

## Nothing of the picture behind is to be seen.
func shut() -> bool:
	return _t >= SHUT and _opens == 0.0

func tick(dt: float) -> void:
	if _t < 0.0:
		return
	_t += dt
	var area := _sheet.get_viewport_rect().size
	_sheet.size = area
	if _t >= SHUT and _todo.is_valid():
		_todo.call()
		_todo = Callable()
	if _opens == 0.0 and _t >= SHUT + HOLD + 0.09 * _team.size() and (Ahead.left() == 0 or _t > LONGEST):
		_opens = _t
		Sound.play("opened")
	var k := clampf(_t / SHUT, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	if _opens > 0.0:
		var o := clampf((_t - _opens) / OPEN, 0.0, 1.0)
		k = 1.0 - o * o * (3.0 - 2.0 * o)
		if o >= 1.0:
			_t = -1.0
			visible = false
	_sheet.material.set_shader_parameter("k", k)
	_sheet.material.set_shader_parameter("ratio", area.x / area.y)
	_sheet.material.set_shader_parameter("t", float(_sheet.material.get_shader_parameter("t")) + dt)
	_signs.queue_redraw()

func _draw_signs() -> void:
	if _team.is_empty() or _t < SHUT * 0.6:
		return
	var c := _sheet.size / 2.0
	var gone := clampf((_t - _opens) / 0.30, 0.0, 1.0) if _opens > 0.0 else 0.0
	var since := _t - SHUT * 0.75
	var step := 104.0
	var wide := step * _team.size() + 60.0
	var run := 1.0 - pow(1.0 - clampf(since / 0.5, 0.0, 1.0), 3.0)
	Look.rule(_signs, c + Vector2(0, 58), wide * run, 0.8 * (1.0 - gone))
	for i in _team.size():
		var k := clampf((since - 0.09 * i) / 0.34, 0.0, 1.0)
		if k <= 0.0:
			continue
		var e := 1.0 - pow(1.0 - k, 3.0)
		var at := c + Vector2((i - (_team.size() - 1) / 2.0) * step, 14.0 * (1.0 - e) - 10.0 * gone)
		var a := e * (1.0 - gone)
		var flare := exp(-pow((since - 0.09 * i - 0.24) / 0.20, 2.0))
		Look.glow(_signs, at, 190.0 + 110.0 * flare, Color(Look.tone(_team[i])[2], (0.22 + 0.5 * flare) * a))
		Look.icon(_signs, _team[i], at, 74.0 * (0.8 + 0.2 * e + 0.08 * flare), Color(1, 1, 1, a))
