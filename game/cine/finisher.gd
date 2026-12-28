class_name Finisher extends CanvasLayer
## The last blow on the final boss, about eight seconds: the battle freezes, the winner's face crosses the dark in a band of its own
## light, a flare gathers, a close look with a storm behind it, everything is pulled into one point, the blow rushes past, the boss
## goes under, and a pillar of light finds the winner. All light is drawn by shaders (aura, rim) in the colours of the class.

signal done
signal blown      # the moment the boss breaks: the battle core may end it now

const ROAR := "attack/ranged/cast-low"   # the mixer's own fighting face: teeth set at a third, mouth open at half
const BAND := 0.0
const STAR := 1.15
const CLOSE := 1.75
const PULL := 2.75
const WAVE := 3.05
const SINK := 3.85
const LIGHT := 6.95
const END := 8.3
const STORM := 0
const RUSH := 1
const STRIP := 2
const FLARE := 3
const EMBERS := 4
const SWELL := 5
const REEL_UP := 105.0     # the camera looks this far above the feet of the boss
const CANVAS := 880.0     # pixels of the island the square of the big effect covers

var t := 0.0
var stage: Stage
var hide_hud: Callable     # takes 0 shown .. 1 out of sight
var hero: Stage.Unit
var boss: Stage.Unit
var _tone: Array[Color]
var _view: Vector2
var _beat := -1
var _root := Node2D.new()
var _night := ColorRect.new()     # what lies behind the light must be dark
var _back := ColorRect.new()      # storm, pull and rush: fills the picture
var _band := ColorRect.new()
var _dust := ColorRect.new()      # embers in front of the face
var _flare := ColorRect.new()
var _fire := ColorRect.new()
var _white := ColorRect.new()
var _room := SubViewport.new()    # the face is drawn here, then lit from behind by rim.gdshader
var _face: Rig
var _lit := ColorRect.new()
var _title := Node2D.new()
var _reel: Reel
var _place: Vector2       # where on the island the big effect stands
var _sparks: Glow
var _burst := false
var _broken := false
var _dir := 1.0

func start(on: Stage, hide: Callable, who: Stage.Unit, target: Stage.Unit) -> void:
	stage = on
	hide_hud = hide
	hero = who
	boss = target
	layer = 5
	_reel = Reel.open(who.cls + "-fin")
	_tone = Look.tone(who.cls)
	_view = stage.get_viewport_rect().size
	_dir = stage.arena.ahead()
	var sharp := clampf(stage.get_viewport().get_final_transform().get_scale().x, 1.0, 2.0)
	_room.transparent_bg = true
	_room.size = Vector2i(_view * sharp)
	_room.size_2d_override = Vector2i(_view)
	_room.size_2d_override_stretch = true
	_room.disable_3d = true
	add_child(_room)
	_face = Rig.make(who.id)
	_room.add_child(_face)
	add_child(_root)
	_night.color = Color(0.012, 0.015, 0.04, 0.0)
	_night.size = _view
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_night)
	_aura(_back, STORM)
	_aura(_band, STRIP)
	_root.add_child(_lit)
	_lit.size = _view
	_lit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lit.material = ShaderMaterial.new()
	_lit.material.shader = preload("res://cine/rim.gdshader")
	_paint(_lit, {who = _room.get_texture(), px = Vector2.ONE / _view, dark = _tone[0], mid = _tone[1], pale = _tone[2], from = Vector2(-0.45 * _dir, -0.9)})
	_aura(_dust, EMBERS)
	_root.add_child(_title)
	_title.draw.connect(_draw_title)
	_aura(_flare, FLARE)
	_aura(_fire, SWELL)
	_white.color = Color(1, 1, 1, 0)
	_white.material = CanvasItemMaterial.new()
	_white.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD      # a flash adds light; it lays no veil over the colours
	_white.size = _view
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_white)
	for r: CanvasItem in [_back, _dust, _flare, _fire]:
		r.visible = false
	stage.bars.visible = false
	tick(0.0)

func _aura(r: ColorRect, mode: int) -> void:
	r.size = _view
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = ShaderMaterial.new()
	r.material.shader = preload("res://cine/aura.gdshader")
	_paint(r, {grain = Arena.GRAIN, mode = mode, ratio = _view.x / _view.y, dir = _dir, dark = _tone[0], mid = _tone[1], pale = _tone[2]})
	_root.add_child(r)

func _paint(r: ColorRect, what: Dictionary) -> void:
	for k: String in what:
		(r.material as ShaderMaterial).set_shader_parameter(k, what[k])

func skip() -> void:
	if t < LIGHT:
		t = LIGHT

func _blow() -> void:
	if not _broken:
		_broken = true
		blown.emit()

static func out(k: float, power := 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), power)

func _part(from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)

func tick(dt: float) -> void:
	t += dt
	var beats := [BAND, STAR, CLOSE, PULL, WAVE, SINK, LIGHT, END]
	while _beat + 1 < beats.size() and t >= beats[_beat + 1]:
		_beat += 1
		_enter(_beat)
		if _beat == beats.size() - 1:
			return
	hide_hud.call(out(t / 0.3))
	_white.color.a = move_toward(_white.color.a, 0.0, dt * 4.0)
	_night.color.a = 0.62 * out(_part(0.0, 0.25)) * (1.0 - _part(SINK, SINK + 0.4))
	for r: ColorRect in [_back, _band, _dust, _flare, _fire]:
		_paint(r, {t = t + 3.0})
	match _beat:
		0: _do_band()
		1: _do_star(dt)
		2, 3: _do_close()
		4: _paint(_back, {k = _part(WAVE, SINK)})
		5: _do_sink(dt)
		6: _do_light()
	_fire.visible = t > SINK - 0.26 and t < SINK + 0.5
	_paint(_fire, {k = 0.5 * _part(SINK - 0.26, SINK) + 0.5 * out(_part(SINK, SINK + 0.5), 2.0), centre = Vector2(0.5 + (0.12 * _dir if t < SINK else 0.0), 0.5)})

## Where the camera must lean so a place on the island stands `across` the screen (0 left, 1 right).
func _aim(p: Vector2, across: float, zoom: float) -> Vector2:
	return p + Vector2(stage.centre.x - _view.x * across, 0) / zoom

func _flash(power: float) -> void:
	_white.color = Color(_tone[2], 0.75 * power * (0.35 if stage.calm else 1.0))

func _show(what: Array[CanvasItem]) -> void:
	for n: CanvasItem in [_back, _band, _lit, _dust, _title, _flare]:
		n.visible = n in what
	_room.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _lit in what else SubViewport.UPDATE_DISABLED

func _enter(beat: int) -> void:
	match beat:
		0:
			_show([_band, _lit, _title])
			stage.pace = 0.0
			stage.light([hero] as Array[Stage.Unit], 1.0)
			_face.scale = Vector2(0.95, 0.95)
			_face.face(_dir)
			_face.pose(ROAR, 0.2)
			Sound.play("cut-in")
		1:
			_show([_flare])
			stage.pace = 1.0
			stage.hush()      # what the battle left glowing stood still until now; behind the flash it goes
			stage.look_at = _aim(hero.rig.position, 0.5 - 0.12 * _dir, 1.7)
			stage.zoom = 1.7
			_flash(0.3)
			stage.pulse(0.4)
			_sparks = Glow.of("gather", _tone, CLOSE - STAR, 3.6)
			_root.add_child(_sparks)
			Sound.play("glint")
		2:
			_show([_back, _lit, _dust])
			_flash(0.55)
			_paint(_back, {mode = STORM, k = 0.0, power = 1.25, centre = Vector2(0.5 - _dir * 0.02, 0.44)})
			_paint(_lit, {strip = Vector3(0.5, 9.0, 0.0), rim = 1.2, spill = 1.0, shade = 0.12, ground = 0.55})
			_paint(_dust, {power = 1.0})
			Sound.play("stare")
		3:
			_dust.visible = false
			_face.pose(ROAR, 0.47)
			stage.pulse(0.8)
		4:
			_show([_back])
			_flash(0.45)
			_paint(_back, {mode = RUSH, k = 0.0, power = 1.0, centre = Vector2(0.5, 0.48)})
			Sound.play("rush")
		5:
			_show([])
			stage.pace = 1.0
			stage._zoom = 1.75
			stage.zoom = 1.48
			stage._lean = _aim(boss.rig.position + Vector2(0, -REEL_UP), 0.5, 1.48)
			stage.look_at = stage._lean
			stage.light([hero, boss] as Array[Stage.Unit], 0.85)
			hero.rig.play("attack/ranged/cast-high", false, "action/idle/normal")
			boss.rig.play("defense/hit-by-normal", true)
			for i in 4:
				stage.later(0.8 + i * 0.32, func() -> void:
					stage.hit(boss, 88 + randi() % 60, _tone))
			_reel.seconds = LIGHT - SINK - 0.05
			_reel.put(CANVAS, _dir < 0.0)
			_reel.airy(0.0 if hero.cls == "reptile" else 0.25, 1.2)      # a dragon is no light: it covers what is behind it
			_place = Vector2((boss.rig.transform * boss.rig.data.box.get_center()).x, stage.arena.at(boss.lane, boss.deep).y)
			for s: Reel.Sheet in [_reel.back, _reel.front]:
				stage.arena.actors.add_child(s)
			_reel.tick(0.0)
			Sound.play(hero.cls + "-ult", Vector2.INF, 1.2)
		6:
			_reel.close()
			_blow()
			_show([])
			stage.pace = 1.0
			stage.hush()
			boss.rig.visible = false
			boss.shadow.visible = false
			stage.light([] as Array[Stage.Unit], 0.0)
			stage.zoom = 1.5
			hero.rig.play("activity/victory-pose-back-flip", true)
			Sound.play("hail")
		7:
			done.emit()
			queue_free()

func _do_band() -> void:
	var open := out(_part(0.02, 0.20)) * (1.0 - pow(_part(STAR - 0.14, STAR), 2.0))
	var strip := Vector3(0.43, 0.215 * open + 0.0001, -0.10 * _dir)
	var slide := out(_part(0.06, 0.40), 4.0)
	_face.pose(ROAR, lerpf(0.2, 0.36, _part(0.2, STAR)))
	var eyes := _face.transform.affine_inverse() * _face.spot("eyes")
	var at := Vector2(_view.x * (0.5 - 0.21 * _dir), _view.y * 0.435)
	_face.position = at - _face.transform.basis_xform(eyes) + Vector2(-_dir * (1.0 - slide) * _view.x * 0.8 + _dir * t * 30.0, 0)
	_paint(_band, {strip = strip, centre = Vector2(at.x / _view.x, 0.40)})
	_paint(_lit, {strip = strip, rim = 1.0, spill = 0.55, shade = 0.10})
	_title.queue_redraw()

func _draw_title() -> void:
	var k := out(_part(0.26, 0.60), 4.0)
	var gone := _part(STAR - 0.15, STAR)
	if k <= 0.0 or gone >= 1.0:
		return
	var what := Words.t(hero.cls + "-ult")
	var room := _view.x * 0.52
	var size := 118
	while Look.wide(what, size, "title") > room:
		size -= 2
	var wide := Look.wide(what, size, "title")
	var c := Vector2(_view.x * (0.5 + 0.19 * _dir) - _dir * (1.0 - k) * 90.0, _view.y * 0.43)
	var a := k * (1.0 - gone)
	var tilt := -0.10 * _view.y / _view.x * _dir      # along the band
	_title.draw_set_transform_matrix(Transform2D(Vector2(1, tilt), Vector2(0, 1), c))
	Look.glow(_title, Vector2.ZERO, wide * 1.2, Color(_tone[0], 0.55 * a))
	Look.icon(_title, hero.cls, Vector2(-wide / 2.0 + 26, -size * 0.72 - 4), 60.0, Color(1, 1, 1, a))
	Look.text(_title, Vector2(-wide / 2.0 + 62, -size * 0.72 + 7), "Axie #%s" % hero.id, 32, Color(_tone[2], a), "bold", -1, 5.0)
	for i in 3:      # a breath of its own colour round the letters
		_title.draw_string_outline(Look.font("title"), Vector2(-wide / 2.0, size * 0.30), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 30 - i * 9, Color(_tone[1], 0.11 * a))
	Look.text(_title, Vector2(0, size * 0.30), what, size, Color(_tone[3], a), "title", 0, 5.0)
	Look.rule(_title, Vector2(0, size * 0.30 + 40), wide * 1.05 * k, 0.9 * a)

func _do_star(dt: float) -> void:
	var k := _part(STAR, CLOSE)
	var c := stage.get_global_transform() * stage.middle(hero)
	if is_instance_valid(_sparks) and not _sparks.is_queued_for_deletion():
		_sparks.position = c
		_sparks.tick(dt)
	_paint(_flare, {centre = c / _view, k = k, power = sin(minf(k * 1.25, 1.0) * PI) * 0.9 + pow(k, 6.0) * 2.0})

func _do_close() -> void:
	var k := _part(CLOSE, PULL)
	var q := _part(PULL, WAVE)
	var grow := lerpf(1.42, 1.66, out(k, 2.0)) * (1.0 - 0.10 * out(q))
	_face.scale = Vector2(grow, grow)
	_face.face(_dir)
	_face.position = Vector2(_view.x * (0.5 - 0.03 * _dir), _view.y * 1.04) + Vector2(_dir * k * 30.0, 90.0 * (grow - 1.6))
	_face.rotation = -0.05 * _dir
	if _beat == 2:
		_face.pose(ROAR, lerpf(0.13, 0.36, k))
		_paint(_back, {power = 1.05 + 0.45 * k + 0.12 * sin(t * 23.0)})
		_paint(_lit, {rim = 1.1 + 0.5 * k + 0.2 * sin(t * 23.0)})
	else:      # the light is drawn out of the picture: the body turns to a shape with a burning edge
		_paint(_back, {k = out(q / 0.35)})
		_paint(_lit, {rim = 1.9, spill = 1.3 * (1.0 - q), shade = out(q / 0.3), power = 1.0 - pow(q, 5.0)})

func _do_sink(dt: float) -> void:
	var k := _part(SINK, LIGHT)
	_reel.tick(dt)
	for s: Reel.Sheet in [_reel.back, _reel.front]:      # sorted just behind and just before the boss, wherever its own movement lifts it
		s.position = Vector2(_place.x, boss.rig.position.y + (-3.0 if s == _reel.back else 3.0))
		s.drop = _place.y - s.position.y
		s.queue_redraw()
	_reel.fade(1.0 - _part(LIGHT - 0.3, LIGHT))
	if _reel.part() >= _reel.hit and not _burst:
		_burst = true
		Sound.play("blow")
		_flash(0.7)
		stage.pulse(1.0)
		stage.freeze(0.1)
		stage.hit(boss, 1999, _tone, true)
		stage.zoom = 1.34
		stage.pin(stage.glow("burst", _tone, Vector2.ZERO, 0.7, 3.2), boss.lane, boss.deep, Vector2(0, -110))
		stage.pin(stage.glow("ring", _tone, Vector2.ZERO, 0.9, 3.4, stage.arena.flat), boss.lane, boss.deep)
		_blow()
	boss.rig.scale.y = boss.size * (1.0 - 0.06 * k)
	if _burst:
		var gone := clampf((t - SINK - _reel.hit * _reel.seconds - 0.05) / 0.65, 0.0, 1.0)
		boss.rig.burn(gone, _tone[2])
		boss.shadow.modulate.a = 1.0 - gone

## The winner stands left of the middle: the sheet with the stars comes in on the right.
func _do_light() -> void:
	stage.look_at = _aim(stage.arena.at(hero.lane, hero.deep) + Vector2(0, -70), 0.25, 1.5)
