class_name TopBar extends Control
## Over the island: the strip with the waves, the boss's health, and the band that announces what comes.

const NAMES := 5

var wave := -1
var boss: Stage.Unit
var high := 0.0            # 0 shown .. 1 lifted out of the picture
var turn := 0.0            # as the arena's: the bar keeps to the side where no Axie stands
var _time := 0.0
var _text := ""
var _tone := Look.IVORY
var _thing := ""
var _born := -9.0
var _stay := 1.5
var _since := 0.0          # when this wave began
var _seen := -1
var _come := 0.0           # 0 the strip hangs there .. 1 the boss has taken its place

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func announce(what: String, color := Look.IVORY, seconds := 1.5, thing := "") -> void:
	_text = what
	_tone = color
	_thing = thing
	_born = _time
	_stay = seconds

func tick(dt: float) -> void:
	_time += dt
	if _seen != wave:
		_seen = wave
		_since = _time - (9.0 if wave < 0 else 0.0)
	_come = move_toward(_come, 1.0, dt / 0.9) if boss and not boss.gone else 0.0
	queue_redraw()

func _draw() -> void:
	var y := -high * 160.0
	if boss and not boss.gone:
		if _come < 0.4:
			_waves(y - 110.0 * pow(_come / 0.4, 2.0))
		else:
			_boss_bar(y - 110.0 * pow(1.0 - (_come - 0.4) / 0.6, 3.0))
	else:
		_waves(y)
	_announce()

## The waves as a strip of paper that comes down from the edge of the picture; the flag hangs from the one that is on.
func _waves(y: float) -> void:
	var step := 62.0
	var w := step * NAMES + 26.0
	var x := size.x * lerpf(0.62, 0.38, turn) - w / 2.0
	var r := Rect2(x, y - 24, w, 64)
	Look.round_(self, r.grow(1.0), Color(Look.INK, 0.30), 22.0, Color(0, 0, 0, 0), 0, Color(Look.INK, 0.34), 14)
	Look.paper(self, r)
	for i in NAMES:
		var at := Vector2(x + 13.0 + (i + 0.5) * step, y + 19)
		var now := i == wave
		if now and wave > 0 and _time - _since < 0.62:      # the flag goes from the last wave to this one
			var k := clampf((_time - _since) / 0.55, 0.0, 1.0)
			at.x -= step * (1.0 - k * k * (3.0 - 2.0 * k))
			var flag := Vector2(at.x, y + 25.0 - 10.0 * sin(PI * k))
			Look.icon(self, "flag", flag + Vector2(0, 3), 88.0, Color(Look.INK, 0.28))
			Look.icon(self, "flag", flag, 84.0, Look.NAVY)
			at = Vector2(flag.x, y + 26.0 - 10.0 * sin(PI * k))
		elif now:
			var drop := 1.0 - pow(1.0 - clampf((_time - _since) / 0.45, 0.0, 1.0), 3.0)
			var flag := Vector2(at.x, y + 25.0 - 46.0 * (1.0 - drop))
			Look.icon(self, "flag", flag + Vector2(0, 3), 88.0, Color(Look.INK, 0.28))
			Look.icon(self, "flag", flag, 84.0, Look.NAVY)
			at.y += 7.0 * drop
		var ink := Look.IVORY if now else Color(Look.DARK, 0.38 if i < wave else 0.82)
		if i < NAMES - 1:
			Look.text(self, at + Vector2(0, 9.5 if now else 7.0), str(i + 1), 28 if now else 20, ink, "title" if now else "bold", 0)
		else:
			Look.sign_(self, "boss", at, 34.0 if now else 25.0, ink)

## The last wave has no more to count: the boss's health takes the place of the strip. The dot is where it gets angry.
func _boss_bar(y: float) -> void:
	var w := 470.0
	var x := size.x * lerpf(0.725, 0.275, turn) - w / 2.0 + 16.0      # clear of the names over the first lane
	Look.stroke(self, Rect2(x - 100, y - 2, w + 260, 86), Color(Look.INK, 0.74))
	Look.icon(self, "flag", Vector2(x - 34, y + 37), 92.0, Look.NAVY)
	Look.sign_(self, "boss", Vector2(x - 34, y + 34), 38.0)
	Look.text(self, Vector2(x + 14, y + 36), Words.t("foe." + boss.id), 25, Look.IVORY, "title")
	var fill := smoothstep(0.55, 1.0, _come)      # it fills up as it arrives
	var part := boss.shown_hp * fill
	var ill := boss.body.has("poison")
	Look.text(self, Vector2(x + w, y + 36), "%d%%" % ceili(part * 100.0), 18, Look.MUTED, "body", 1)
	var sx := x + w - 58.0
	for k: String in Stage.STATES:
		if boss.body.has(k) and k != "boost":
			Look.sign_(self, k, Vector2(sx, y + 30), 21.0, Look.STATE[k])
			sx -= 27.0
	var r := Rect2(x + 14, y + 48, w - 14, 8)
	Look.bar(self, r, part, Look.VENOM.lerp(Look.HP_FOE, 0.25) if ill else Look.HP_FOE, boss.trail * fill)
	var at := Vector2(r.position.x + r.size.x * float(boss.body.rule.rage.at), r.position.y + 4.0)
	draw_circle(at, 5.6, Color(Look.INK, 0.7), true, -1.0, true)
	draw_circle(at, 4.0, Look.MUTED if part <= float(boss.body.rule.rage.at) else Look.IVORY, true, -1.0, true)

## A band of dark opens from the middle, the words stand on it between two thin lines, and all of it thins out again.
func _announce() -> void:
	var t := _time - _born
	if t > _stay + 0.5 or _text == "":
		return
	var run := 1.0 - pow(1.0 - clampf(t / 0.42, 0.0, 1.0), 3.0)
	var gone := clampf((t - _stay) / 0.5, 0.0, 1.0)
	var big := 48
	var letters := Look.wide(_text, big, "title")
	var side := 70.0 if _thing != "" else 0.0
	var c := Vector2(size.x / 2.0, 176.0)
	var w := (letters + side + 380.0) * (0.6 + 0.4 * run)
	var a := run * (1.0 - gone)
	Look.band(self, Rect2(c.x - w / 2.0, c.y - 46, w, 92), 0.66 * a)
	Look.rule(self, c + Vector2(0, -46), w * 0.66 * run, 0.75 * a)
	Look.rule(self, c + Vector2(0, 46), w * 0.66 * run, 0.75 * a)
	var soft := clampf((t - 0.10) / 0.3, 0.0, 1.0) * (1.0 - gone)
	var x := c.x - (letters + side) / 2.0
	if _thing != "":
		Look.sign_(self, _thing, Vector2(x + 24, c.y), 56.0, Color(_tone, soft))
	Look.text(self, Vector2(x + side, c.y + big * 0.36), _text, big, Color(_tone, soft), "title")
