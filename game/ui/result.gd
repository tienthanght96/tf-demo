class_name Result extends Control
## How it went. Won: the name of victory is written, then each star that was earned comes flying, turning, and strikes its place in the
## stone; three of them set the whole sheet alight. Below: what each Axie did, and what to do next. Lost: the same sheet, quiet.

signal again
signal change
signal struck(n: int)       # a star has landed: the island lights up

const WIDE := 800.0
const HIGH := 900.0
const TITLE := 0.30
const FIRST := 0.95         # when the first star lands
const NEXT := 0.52
const FLY := 0.46
const GOLDEN: Array[Color] = [Color("#7a3d06"), Color("#f0a024"), Color("#ffdf8c"), Color("#fff8e0"), Color("#2a1404")]

var fight: Fight
var stars: Array[Dictionary]
var won := false
var _sheet := Control.new()
var _top := Control.new()        # stars, over everything on the sheet
var _light := Control.new()      # what only adds light
var _faces: Array[Rig] = []
var _time := 0.0
var _hit := 0                    # stars that have landed
var _done := false
var _glows: Array[Fx] = []
var _buttons: Array[InkButton] = []

static func make(f: Fight) -> Result:
	var r := Result.new()
	r.fight = f
	r.won = f.state == "won"
	r.stars = f.stars()
	for c: Control in [r._sheet, r._light, r._top]:
		c.size = Vector2(WIDE, HIGH)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r._sheet.draw.connect(r._draw_sheet)
	r._top.draw.connect(r._draw_top)
	r._light.draw.connect(r._draw_light)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	r._light.material = add
	r.add_child(r._sheet)
	for i in f.team.size():
		var at := r._row(i) + Vector2(46, 30)
		var face := Look.face(f.team[i].key, at, 25.0, 0.11)
		r._sheet.add_child(face)
		r._faces.append(face)
	for k in ["again", "change"]:
		var b := InkButton.plate(Words.t(k), k, k == "again", 24)
		b.pressed.connect(func() -> void: r.emit_signal(k))
		r._sheet.add_child(b)
		r._buttons.append(b)
	var wide := r._buttons[0].size.x + r._buttons[1].size.x + 18.0
	r._buttons[0].position = Vector2((WIDE - wide) / 2.0, 812)
	r._buttons[1].position = r._buttons[0].position + Vector2(r._buttons[0].size.x + 18.0, 0)
	r._sheet.add_child(r._light)
	r._sheet.add_child(r._top)
	if not r.won:
		r._time = 0.0
		r._done = true
	return r

func _row(i: int) -> Vector2:
	return Vector2(40, 440 + i * 65)

func _place(i: int) -> Vector2:
	return Vector2(WIDE / 2.0 + (i - 1) * 196.0, 250.0 - (14.0 if i == 1 else 0.0))

func _big(i: int) -> float:
	return 186.0 if i == 1 else 158.0

func _got() -> int:
	return stars.reduce(func(n: int, s: Dictionary) -> int: return n + int(s.got), 0)

## The moment star i lands; they come from the left, the unearned are passed over.
func _lands(i: int) -> float:
	var n := 0
	for j in i:
		n += int(stars[j].got)
	return FIRST + n * NEXT

func _ends() -> float:
	return FIRST + maxi(0, _got() - 1) * NEXT

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not _done:
		_time = maxf(_time, _ends() + 0.6)      # no waiting for who has seen it

func tick(dt: float) -> void:
	_time += dt
	for f in _faces:
		f.tick(dt)
	for g: Fx in _glows.duplicate():
		g.tick(dt)
	var k := 1.0 - pow(1.0 - clampf(_time / 0.5, 0.0, 1.0), 4.0)
	_sheet.position = Vector2(size.x - WIDE * k, (size.y - HIGH) / 2.0)
	if won:
		for i in 3:
			if stars[i].got and _time >= _lands(i) and _hit <= i:
				_hit = i + 1
				_strike(i)
		if not _done and _time > _ends() + 0.3:
			_done = true
			if _got() == 3:
				_blaze()
	queue_redraw()
	for c: Control in [_sheet, _light, _top]:
		c.queue_redraw()

func _add(kind: String, at: Vector2, seconds: float, big: float, tall := 1.0) -> void:
	var g := Glow.of(kind, GOLDEN, seconds, big)
	g.scale.y *= tall
	g.position = at
	_light.add_child(g)
	_glows.append(g)
	g.ended.connect(func() -> void: _glows.erase(g))

func _strike(i: int) -> void:
	_add("burst", _place(i), 0.7, 2.3)
	_add("ring", _place(i), 0.6, 0.95, 1.57)
	_add("rise", _place(i) + Vector2(0, -30), 1.1, 1.5)
	Sound.play("star-%d" % [stars.slice(0, i + 1).filter(func(s: Dictionary) -> bool: return s.got).size()])
	struck.emit(i)

func _blaze() -> void:
	_add("ring", _place(1), 1.1, 2.6, 1.57)
	for i in 3:
		_add("rise", _place(i) + Vector2(0, -50), 1.8, 2.0)
		_add("burst", _place(i), 0.9, 1.6)
	Sound.play("stars")
	struck.emit(3)

func _part(from: float, long: float) -> float:
	return clampf((_time - from) / long, 0.0, 1.0)

static func _ease(k: float, power := 3.0) -> float:
	return 1.0 - pow(1.0 - k, power)

func _draw() -> void:
	Look.side(self, _sheet.position.x + 40.0, size, 0.80)

func _draw_sheet() -> void:
	var s := _sheet
	var c := WIDE / 2.0
	var k := _ease(_part(TITLE, 0.5))
	if won:
		Look.glow(s, Vector2(c, 92), 760.0 * k, Color(Look.FURY, 0.20 * k))
	Look.text(s, Vector2(c, 116 + 10.0 * (1.0 - k)), Words.t("won" if won else "lost"), 72, Color(Look.IVORY, k), "title", 0)
	Look.rule(s, Vector2(c, 146), 560.0 * k, 0.8 * k)
	for i in 3:
		Look.icon(s, "star_fill", _place(i), _big(i) * 0.98, Color(Look.INK, 0.55))
		Look.icon(s, "star_line", _place(i), _big(i) * 0.98, Color(Look.LINE, 0.5))
		var got: bool = stars[i].got and (_time > _lands(i) if won else false)
		var show := _part(TITLE + 0.2 + i * 0.08, 0.3)
		var y := 362.0
		Look.text(s, Vector2(_place(i).x, y), Words.t("star." + stars[i].key, {n = _said(i, stars[i].most)}), 19, Color(Look.IVORY if got else Look.MUTED, show), "bold", 0)
		var tone := Look.GOOD if stars[i].got else (Look.BAD if won else Look.MUTED)
		Look.text(s, Vector2(_place(i).x, y + 25), _said(i, stars[i].much) if i > 0 else Words.t("foe.werewolf"), 19, Color(tone, show), "body", 0)
	_table(s)

func _said(i: int, n: int) -> String:
	return "%d:%02d" % [n / 60, n % 60] if stars[i].key == "time" else str(n)

func _table(s: Control) -> void:
	var from := _ends() + 0.35 if won else 0.4
	var most := [1.0, 1.0, 1.0]
	for u in fight.team:
		most[0] = maxf(most[0], u.sums.deal)
		most[1] = maxf(most[1], u.sums.heal + u.sums.shield)
		most[2] = maxf(most[2], u.sums.take)
	var head := _part(from, 0.3)
	Look.hair(s, Vector2(40, 408), WIDE - 80.0, 0.6 * head)
	for j in 3:
		Look.text(s, Vector2(262 + j * 176, 434), Words.t(["deal", "aid", "take"][j]), 17, Color(Look.MUTED, head), "body")
	for i in fight.team.size():
		var u := fight.team[i]
		var a := _part(from + 0.08 * i, 0.35)
		var at := _row(i)
		_faces[i].modulate.a = a
		if a <= 0.0:
			continue
		if i > 0:
			Look.hair(s, at + Vector2(0, -2), WIDE - 80.0, 0.24 * a)
		Look.icon(s, "bowl", at + Vector2(46, 31), 58.0, Color(1, 1, 1, a))
		Look.badge(s, u.cls, at + Vector2(68, 50), 20.0, a)
		var last := won and u == fight.hero
		Look.text(s, at + Vector2(92, 29 if last else 38), "#" + u.key, 19, Color(Look.IVORY, a))
		if last:
			Look.text(s, at + Vector2(92, 51), Words.t("last"), 15, Color(Look.GOLD, a), "body")
		var grow := _ease(_part(from + 0.1 + 0.08 * i, 0.7))
		for j in 3:
			var much: float = [u.sums.deal, u.sums.heal + u.sums.shield, u.sums.take][j]
			var x := 222.0 + j * 176.0
			Look.text(s, at + Vector2(x, 31), str(roundi(much * grow)), 19, Color(Look.IVORY if much >= most[j] else Look.MUTED, a))
			Look.bar(s, Rect2(at + Vector2(x, 42), Vector2(142, 5)), much / most[j] * grow, [Look.FURY, Look.HP, Look.HP_FOE][j])
	if not won:
		Look.text(s, Vector2(WIDE / 2.0, 790), Words.t("lost.hint"), 17, Color(Look.MUTED, head), "body", 0)

## Stars in flight come from in front of the sheet: large, turning fast, then smaller and slower until they strike.
func _draw_top() -> void:
	if not won:
		return
	for i in 3:
		if not stars[i].got:
			continue
		var k := _part(_lands(i) - FLY, FLY)
		if k <= 0.0:
			continue
		var e := k * k
		var after := _time - _lands(i)
		var beat := 0.16 * exp(-after * 7.0) * cos(after * 22.0) if after > 0.0 else 0.0
		var size_ := _big(i) * (lerpf(3.4, 1.0, e) if k < 1.0 else 1.0 + beat)
		var turn := 3.0 * (1.0 - e)
		if after > 2.4:      # now and then one of them turns over and catches the light
			var idle := fposmod(after - 2.4 - i * 0.35, 4.2)
			turn = _ease(clampf(idle / 0.9, 0.0, 1.0), 2.0) if idle < 0.9 else 0.0
		var from := Vector2((i - 1) * 260.0, 420.0)
		Look.star(_top, _place(i) + from * (1.0 - e), size_, turn, Color(1, 1, 1, minf(1.0, k * 3.0)))

func _draw_light() -> void:
	if not won:
		return
	for i in 3:
		if not stars[i].got:
			continue
		var k := _part(_lands(i) - FLY, FLY)
		if k > 0.0 and k < 1.0:      # the light it drags behind
			var from := Vector2((i - 1) * 260.0, 420.0)
			for j in 9:
				var q := maxf(0.0, k - j * 0.045)
				var at := _place(i) + from * (1.0 - q * q)
				Look.glow(_light, at, _big(i) * lerpf(2.6, 1.0, q * q) * (1.0 - j * 0.07), Color(GOLDEN[1], 0.16 * k))
		elif k >= 1.0:
			Look.glow(_light, _place(i), _big(i) * (1.75 + 0.08 * sin(_time * 2.2 + i)), Color(GOLDEN[1], 0.30))
	if _got() == 3 and _done:      # embers over the whole sheet
		var a := _part(_ends() + 0.3, 1.0)
		for i in 46:
			var life := fposmod(i * 0.377 + _time * (0.05 + 0.05 * fposmod(i * 0.731, 1.0)), 1.0)
			var x := fposmod(i * 0.618, 1.0) * WIDE + sin(_time * 0.9 + i) * 16.0
			var size_ := 7.0 + 13.0 * fposmod(i * 0.271, 1.0)
			Look.glow(_light, Vector2(x, 420.0 - life * 460.0), size_, Color(GOLDEN[2], a * sin(PI * life) * (0.55 + 0.45 * sin(_time * 7.0 + i * 2.1))))
