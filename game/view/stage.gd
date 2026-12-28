class_name Stage extends Node2D
## The island with everyone on it. It shows what the battle core decided; it decides nothing. All movement runs on tick(), so it can
## freeze and slow down.

signal cast_started(unit: Unit, card: String, seconds: float)
signal cast_ended(unit: Unit, card: String)

const AXIE := 0.19
const WALK := "action/move-forward"
const FROST: Array[Color] = [Color("#2a6fc0"), Color("#7fd0f5"), Color("#d6f5ff"), Color("#ffffff"), Color("#17324f")]
const VENOM: Array[Color] = [Color("#4a1c86"), Color("#8a3fd0"), Color("#b6f04a"), Color("#f0ffd0"), Color("#241038")]
const STATES: Array[String] = ["stun", "slow", "poison", "boost"]
const DOWN := "activity/sleep"
const LEAN := 14.0             # pixels a body may lean out of its place, or rise in a blow, before it is held back; never twice as much
const HOP := 17.0              # the same for the leap of a foe: high enough to see, never so high that it seems to leave its lane
const LUNGE := 0.42            # how far along its lane, in cells, a foe may throw itself at an Axie

class Unit:
	var id: String
	var cls: String
	var rig: Rig
	var body: Fight.Body       # its page in the battle; null while a team is being picked
	var lane: float
	var deep: float
	var foe: bool
	var boss: bool
	var size: float
	var hp := 1.0
	var shown_hp := 1.0
	var shadow: Polygon2D
	var hurt := 0.0       # seconds the flash still lasts
	var struck_by := Color.WHITE      # its colour
	var side := 0.0
	var ice := 0.0        # how far frost and venom have crept over it
	var venom := 0.0
	var trail := 1.0      # follows the health bar down more slowly
	var glint := 0.0      # the light that runs round it while it casts
	var high := 0.0       # how far off the ground
	var push := 0.0       # pushed back by a blow, in cells
	var acting := 0.0     # until this moment it plays something of its own and does not flinch
	var walking := false
	var down := false
	var dying := -1.0     # since when it falls apart
	var gone := false     # taken off the island: nothing may touch it any more
	var hidden := false   # no bar over its head
	var tint := Color.WHITE
	var born := -9.0      # when it came onto the island
	var rest := 0.0       # height of the body above its place when it stands still
	var off := 0.0        # and how far beside it, in pixels of its rig
	var head := Vector2.ZERO      # where its health bar hangs

var arena := Arena.new()
var units: Array[Unit] = []
var over := Node2D.new()       # numbers, names, effects that nothing may cover
var bars := Node2D.new()
var plain := CanvasItemMaterial.new()
var pace := 1.0                # speed of the battle; 0 while a hit freezes it
var calm := false              # less flash, for people who ask for it
var centre := Vector2(600, 470)
var zoom := 1.0
var look_at := Vector2.ZERO    # where the camera leans to
var clock := 0.0
var _zoom := 1.0
var _haste := 6.0
var _lean := Vector2.ZERO
var _stop := 0.0
var _fx: Array[Fx] = []
var _marks: Array[Fx] = []
var _plan: Array[Dictionary] = []
var _turn_from := 0.0
var _turn_to := 0.0
var _turn_at := 1.0
var _dim_to := 0.0
var _lit: Array[Unit] = []
var _skills: Dictionary
var _looks: Dictionary

func _init() -> void:
	_skills = Arena.read("res://data/skills.json")
	_looks = Arena.read("res://data/looks.json")
	add_child(arena)
	bars.draw.connect(_draw_bars)
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED      # what must be read is not lit by the night
	bars.material = plain
	add_child(bars)
	add_child(over)

func skill(key: String) -> Dictionary:
	return _skills.get(key, {})

## Has every clip of these skills unpacked before it is needed.
func want(keys: Array) -> void:
	for k: String in keys:
		Fx.want(k)
		if skill(k).has("run"):
			Fx.want(skill(k).run)

func add(id: String, cls: String, lane: float, deep: float, foe := false) -> Unit:
	var u := Unit.new()
	u.id = id
	u.cls = cls
	u.lane = lane
	u.deep = deep
	u.foe = foe
	u.size = float(_looks.foes[id].size) if foe else AXIE
	u.rig = Rig.make(id)
	u.rig.scale = Vector2(u.size, u.size)
	u.rig.time = fposmod((lane + deep) * 0.37 + units.size() * 0.23, 1.3)      # so they do not breathe in step
	u.shadow = Polygon2D.new()
	var ring := PackedVector2Array()
	for i in 28:
		ring.append(Vector2.from_angle(TAU * i / 28.0) * Vector2(1.0, 0.42) * u.rig.data.box.size.x * u.size * (0.36 if foe else 0.31))
	u.shadow.polygon = ring
	u.shadow.color = Color(0.01, 0.02, 0.09, 0.55)
	arena.flat.add_child(u.shadow)
	arena.actors.add_child(u.rig)
	units.append(u)
	u.side = _side(u)
	u.off = u.rig.spot("body").x / u.rig.scale.x
	u.rest = (u.rig.transform.basis_xform(u.rig.transform.affine_inverse() * u.rig.spot("body"))).y
	_stand(u)
	return u

func remove(u: Unit) -> void:
	if u.gone:
		return
	u.gone = true
	units.erase(u)
	_lit.erase(u)
	u.rig.queue_free()
	u.shadow.queue_free()

## Everyone and everything off the island.
func reset() -> void:
	for u: Unit in units.duplicate():
		remove(u)
	hush()
	_plan.clear()
	for n in over.get_children():
		n.queue_free()
	light([], 0.0)
	pace = 1.0
	zoom = 1.0
	look_at = Vector2.ZERO
	_haste = 6.0
	bars.visible = true

## Before the last scene: nobody is on the way anywhere and nothing is planned.
func settle() -> void:
	_plan.clear()
	_haste = 6.0
	for n in over.get_children():
		if n is NameTag or n.is_in_group("number"):
			n.queue_free()
	for u in units:
		_travel(u)
		u.rig.glow(Color.WHITE, 0.0)
		u.acting = 0.0
		if not u.down and u.dying < 0.0:
			u.rig.play(Rig.IDLE, true, "", 0.15)
	for f: Fx in _fx.duplicate():
		if f.has_meta("part") or f.has_meta("way"):      # a skill cut short: its star and its shot have nowhere to go
			_fx.erase(f)
			f.queue_free()
		else:
			f.speed = maxf(f.speed, 3.0)

## A foe steps onto the island; the boss drops from above.
func arrive(u: Unit) -> void:
	u.born = clock
	if u.boss:
		_sound("boss-land", u, 0.55)
		later(0.55, func() -> void:
			pulse(1.0)
			light([], 0.0)
			later(0.8, func() -> void:
				zoom = 1.0
				look_at = Vector2.ZERO)
			pin(glow("ring", Look.tone(u.cls), Vector2.ZERO, 0.7, 3.0, arena.flat), u.lane, u.deep)
			glow("dust", Look.tone(u.cls), _ground(u), 0.6, 2.4, arena.actors), u)

## Everything that shines goes out at once.
func hush() -> void:
	for f in _fx:
		f.queue_free()
	_fx.clear()

func tinge(u: Unit, c: Color) -> void:
	u.tint = c

func _side(u: Unit) -> float:
	return arena.ahead() * (-1.0 if u.foe else 1.0)

## Puts a body on its place. It turns with the camera like something round: `turn` 1 is the moment it looks straight at us, and there the
## picture is mirrored unseen. An animation may throw it forward or back, but only along its own lane, never off it.
func _stand(u: Unit) -> void:
	var foot := arena.at(u.lane, u.deep + (u.push if u.foe else -u.push))
	u.side = _side(u)
	u.rig.turn = clampf(1.0 - absf(arena.turn * 2.0 - 1.0) + 0.05 + 0.05 * sin(clock * 1.7 + u.lane * 1.9), 0.0, 1.0)
	u.rig.scale = Vector2(u.size, u.size)
	u.rig.face(u.side)
	u.rig.position = foot - Vector2(0, u.high)
	var body := u.rig.spot("body")
	var out := body.x - foot.x - u.off * u.rig.scale.x      # what the animation adds, across the picture
	var cells := out * u.side / 118.0                       # forward is where it looks
	cells = clampf(cells, -LUNGE, LUNGE) if u.foe else (out - _held(out)) * u.side / 118.0
	var ahead := -1.0 if u.foe else 1.0
	var goal := arena.at(u.lane, u.deep + (u.push if u.foe else -u.push) + cells * ahead)
	if not u.foe:
		goal.y = lerpf(foot.y, goal.y, 0.5)
	var up := body.y + u.high - foot.y - u.rest      # how far the animation lifts it off its place
	var lift := 0.0
	if u.foe:
		lift = minf(0.0, _held(up, HOP * (1.6 if u.boss else 1.0)))
	elif u.acting > clock:
		lift = minf(0.0, _held(up))
	u.rig.position += Vector2(goal.x - foot.x - out, goal.y - foot.y - lift)
	u.shadow.position = goal
	u.head = goal + Vector2(0, u.rig.data.box.position.y * u.size * 0.94 - 10.0 - u.high + minf(0.0, up - lift))
	u.shadow.scale = Vector2.ONE * clampf(1.0 - (goal.y - u.rig.spot("body").y - 260.0 * u.size) / 420.0, 0.55, 1.0)

## How much of a drift is too much.
static func _held(far: float, free := LEAN) -> float:
	var out := absf(far) - free
	return signf(far) * (out - free * (1.0 - exp(-out / free))) if out > 0.0 else 0.0

## Place on the screen of a part of a unit, in the space of the arena.
func spot(u: Unit, part: String) -> Vector2:
	return u.rig.spot(part)

func middle(u: Unit) -> Vector2:
	return u.rig.position + Vector2(0, u.rig.data.box.get_center().y * u.size)

## `who`: forgotten when that one falls or leaves before its time.
func later(seconds: float, what: Callable, who: Unit = null) -> void:
	_plan.append({at = clock + seconds, what = what, who = who})

func forget(who: Unit) -> void:
	_plan = _plan.filter(func(p: Dictionary) -> bool: return p.who != who)

## A wave is beaten: light runs over the island, and the camera takes a breath.
func sweep() -> void:
	pulse(0.35)
	for i in 2:
		later(0.16 * i, func() -> void:
			pin(glow("ring", Result.GOLDEN, Vector2.ZERO, 1.3, 5.2, arena.flat), 2.0, 2.6))
	glide(_zoom, 2.2, 1.05)
	later(0.8, func() -> void: zoom = 1.0)

## The camera goes from one closeness to another in its own time.
func glide(from: float, haste := 6.0, to := 1.0) -> void:
	_zoom = from
	zoom = to
	_haste = haste

## The island darkens and the camera leans to the place where the boss will come down; when it stands, all goes back.
func await_boss() -> void:
	var nobody: Array[Unit] = []
	light(nobody, 0.75)
	glide(_zoom, 3.0, 1.16)
	look_at = arena.at(2.0, 4.4) * 0.45

func turn_camera(to: float, seconds := 0.9) -> void:
	Sound.play("turn")
	_turn_from = arena.turn
	_turn_to = to
	_turn_at = 0.0
	arena.set_meta("turn_time", seconds)

func turning() -> bool:
	return _turn_at < 1.0

## Heard from where that one stands on the screen.
func _sound(name: String, u: Unit, lead := -1.0) -> void:
	Sound.play(name, get_global_transform() * middle(u), lead)

## A heavy blow lights up the whole island for a moment. Nothing ever shakes.
func pulse(power: float) -> void:
	arena.lit = maxf(arena.lit, power * (0.3 if calm else 1.0))

func freeze(seconds: float) -> void:
	_stop = maxf(_stop, seconds)

func light(who: Array[Unit], dim: float) -> void:
	_lit = who
	_dim_to = dim

func fx(name: String, at: Vector2, size := 1.0, where: Node2D = null, flip := false) -> Fx:
	return _put(Fx.make(name, size, flip), at, where)

func glow(kind: String, tone: Array[Color], at: Vector2, seconds := 0.4, size := 1.0, where: Node2D = null) -> Glow:
	return _put(Glow.of(kind, tone, seconds, size), at, where)

func _put(f: Fx, at: Vector2, where: Node2D) -> Fx:
	f.position = at
	(where if where else over).add_child(f)
	_fx.append(f)
	f.ended.connect(func() -> void: _fx.erase(f))
	return f

## Keeps an effect on the body it belongs to.
func _ride(f: Fx) -> void:
	var u: Unit = f.get_meta("on")
	if u.gone:
		return
	f.position = middle(u) if f.has_meta("shield") else _ground(u) + Vector2(0, -44)
	if f.has_meta("shield") and u.body and not u.body.has("shield"):
		f.time = maxf(f.time, f.span * 0.9)

## Ties an effect to a place on the island, so it stays there while the camera turns.
func pin(f: Fx, lane: float, deep: float, off := Vector2.ZERO) -> Fx:
	f.set_meta("pin", Vector2(lane, deep))
	f.set_meta("off", off)
	_follow(f)
	return f

func _follow(f: Fx) -> void:
	var p: Vector2 = f.get_meta("pin")
	f.position = arena.at(p.x, p.y) + (f.get_meta("off") as Vector2)
	if f is Glow:       # it aims by turning; a painted clip is mirrored instead
		if f.has_meta("aim"):
			f.rotation = f.get_meta("aim")
	else:
		f.scale.x = absf(f.scale.x) * arena.ahead()

## An Axie plays one card or its ultimate, standing on its own place. The core has already chosen the targets and says when the first blow
## lands; blows themselves arrive as struck(). e: {name, to: Array[Unit], land, spot: Vector2(lane, deep), way}, r: the rule of the skill.
func cast(u: Unit, card: String, e: Dictionary, r: Dictionary) -> void:
	var c: PackedStringArray = String(e.name).split("-")
	var s := skill(e.name)
	var part := c[1] if c[1] != "ult" else "mouth"
	var tone := Look.tone(c[0])
	var land: float = e.land
	var times := int(r.get("times", 1))
	var gap := float(r.get("gap", 0.0))
	var ends := land + (times - 1) * gap
	var ult := c[1] == "ult"
	cast_started.emit(u, card, ends + 0.25)
	_sound(e.name, u, land)
	_act(u, s.anim, float(_looks.beats[s.anim]), land, ends + 0.3)
	_edge(u, tone, ends + 0.25)
	if ult:
		var bright: Array[Unit] = [u]
		bright.append_array(e.to)
		light(bright, 0.8)
		later(ends + 0.75, func() -> void: light([], 0.0))
	elif card != "":
		_name_tag(u, card, ends + 0.35)
	# the part glows up while the power gathers there
	var go := land * 0.52
	var g := glow("gather", tone, spot(u, part), go * 1.15, 1.9 if ult else 0.85)
	g.set_meta("part", [u, part])
	pin(glow("ring", tone, Vector2.ZERO, go * 1.6, 1.0 if ult else 0.42, arena.flat), u.lane, u.deep)
	for i in 14:
		later(go * i / 13.0, func() -> void: u.rig.glow(tone[2], 0.7 * sin(PI * minf(1.0, (i + 1) / 13.0))), u)
	later(go, func() -> void: _release(u, e, s, part, tone, land - go), u)
	_bloom(u, e, s, r)
	for i in times:
		later(land + i * gap, func() -> void: _impact(u, e, r, s, tone, i == times - 1), u)
	later(ends + 0.25, func() -> void: cast_ended.emit(u, card))

## What leaves the caster when the power is let go: a shot through the air, or something that runs along the ground.
func _release(u: Unit, e: Dictionary, s: Dictionary, part: String, tone: Array[Color], time: float) -> void:
	var spot_: Vector2 = e.spot
	match e.way:
		"run":
			pulse(0.14)
			if s.has("run"):
				var f := fx(s.run, Vector2.ZERO, s.size, arena.actors)
				f.speed = f.clip.count / float(f.clip.fps) / (time * 1.12)
				_send(f, Vector2(u.lane, u.deep + 0.5), Vector2(spot_.x, spot_.y - 0.55), 0.0, 0.0, time)
				return
			for i in 3:
				var b := glow("bolt", tone, Vector2.ZERO, time * 1.05, 1.15 - 0.2 * absf(i - 1.0))
				b.dim_lamp(0.4)
				_send(b, Vector2(u.lane + (i - 1) * 0.12, u.deep + 0.3), Vector2(spot_.x + (i - 1) * 0.3, spot_.y), 34.0, 30.0, time)
		"shot":
			for v: Unit in e.to:
				if not v.gone:
					var b := glow("bolt", tone, Vector2.ZERO, time * 1.05, 0.95)
					b.dim_lamp(1.0 / sqrt(e.to.size()))
					_send(b, Vector2(u.lane, u.deep), Vector2(v.lane, v.deep), maxf(20.0, _ground(u).y - spot(u, part).y), _tall(v) * 0.5, time)
		"ground":
			pin(glow("ring", tone, Vector2.ZERO, time * 1.6, 0.7, arena.flat), spot_.x, spot_.y)
		_ when String(e.name).ends_with("-ult"):
			pulse(0.4)
			pin(glow("ring", tone, Vector2.ZERO, 0.8, 2.8, arena.flat), u.lane, u.deep)

## The painted clip of the skill. It starts early enough to be at its brightest when the blow lands.
func _bloom(u: Unit, e: Dictionary, s: Dictionary, r: Dictionary) -> void:
	if not Fx.has(e.name):
		return
	var goals: Array[Vector2] = []
	var size: float = s.size
	if e.way == "aid":
		if r.aim in ["beside", "allies"]:
			goals = [Vector2(u.lane, u.deep)]
		else:
			for v: Unit in e.to:
				goals.append(Vector2(v.lane, v.deep))
	elif e.way == "all":
		var sum := Vector2.ZERO
		for v: Unit in e.to:
			sum += Vector2(v.lane, v.deep)
		goals = [sum / maxf(1.0, e.to.size())]
	elif e.way == "shot":
		for v: Unit in e.to:
			goals.append(Vector2(v.lane, v.deep))
		size *= 0.86 if goals.size() == 1 else 0.68
	elif e.way == "front":
		goals = [Vector2(u.lane, maxf(u.deep + 1.0, minf(e.spot.y, u.deep + 1.5)))]
	else:
		goals = [e.spot]
	var look := Fx.make(e.name, size)      # only to ask when it peaks
	var lead := minf(look.peak(), float(e.land) * 0.8)
	look.free()
	later(float(e.land) - lead, func() -> void:
		for i in goals.size():
			var at := goals[i]
			if e.way in ["shot", "ground"] and i < e.to.size() and not e.to[i].gone:
				at = Vector2(e.to[i].lane, e.to[i].deep)
			var f := fx(e.name, Vector2.ZERO, size, arena.actors)
			if String(e.name).ends_with("-ult"):
				f.airy(0.15, 0.94)      # large and bright: it needs its own drawing to be read
			f.dim_lamp(1.0 / sqrt(goals.size()))
			var over_ := 130.0 if e.way == "front" and String(e.name).ends_with("-ult") else 16.0      # what falls on the boss falls before it
			f.draw_offset = -over_      # sorted in front of whoever stands there, drawn on the same spot
			pin(f, at.x, at.y, Vector2(0, over_)), u)

## The moment a blow lands: a flash at the target and a wave on the ground. Numbers and health come with struck().
func _impact(u: Unit, e: Dictionary, r: Dictionary, s: Dictionary, tone: Array[Color], last: bool) -> void:
	if not r.has("hit"):
		return
	pulse(float(s.get("pulse", 0.2)) * (1.0 if last else 0.55))
	freeze(float(s.get("stop", 0.0)) * (1.0 if last else 0.6))
	var hit_any := false
	var share := 1.0 / sqrt(maxf(1.0, e.to.size()))      # many lamps on one spot would burn the ground white
	for v: Unit in e.to:
		if v.gone:
			continue
		hit_any = true
		var b := glow("burst", tone, Vector2.ZERO, 0.42 if last else 0.3, 1.05 if last else 0.7)
		b.dim_lamp(share)
		pin(b, v.lane, v.deep, Vector2(randf_range(-12, 12), -_tall(v) * 0.42 + randf_range(-10, 10)))
	var at: Vector2 = e.spot
	if last and (hit_any or e.way in ["ground", "run", "front"]):
		pin(glow("ring", tone, Vector2.ZERO, 0.6, 2.4 if e.way == "all" else 0.75, arena.flat), at.x, at.y)

## A foe's blow. e as in cast().
func act(u: Unit, e: Dictionary, _r: Dictionary) -> void:
	var look: Array = _looks.foes[u.id].moves[e.name]
	var land: float = e.land
	var tone := Look.tone(u.cls)
	_act(u, look[0], look[1], land, land + 0.3)
	if u.boss:
		_sound({howl = "howl", call = "call", bite = "boss-bite"}.get(e.name, "boss-swing"), u, land)
	elif e.way == "shot":
		later(land * 0.5, func() -> void: _sound("spit", u), u)
	elif e.way != "aid":
		_sound("swing", u, land)
	if u.boss:
		later(land * 0.3, func() -> void: u.rig.glow(tone[2], 0.35), u)
		later(land, func() -> void: u.rig.glow(tone[2], 0.0), u)
	if e.way == "shot":
		later(land * 0.5, func() -> void:
			for v: Unit in e.to:
				_send(glow("bolt", tone, Vector2.ZERO, land * 0.52, 0.62), Vector2(u.lane, u.deep), Vector2(v.lane, v.deep), _tall(u) * 0.55, _tall(v) * 0.5, land * 0.5), u)
	later(land, func() -> void:
		if e.way in ["aid", "call"]:
			glow("rise", tone, u.rig.position + Vector2(0, -60), 0.8, 0.8 if not u.boss else 1.7)
			return
		if e.way == "all":
			pin(glow("ring", tone, Vector2.ZERO, 0.9, 3.6, arena.flat), u.lane, u.deep)
			pulse(0.7)
		for v: Unit in e.to:
			pin(glow("burst", tone, Vector2.ZERO, 0.4 if u.boss else 0.3, 1.2 if u.boss else 0.6), v.lane, v.deep, Vector2(0, -42))
			if u.boss:
				pulse(0.4), u)

## Plays a one-shot so that its blow falls exactly `land` seconds from now.
func _act(u: Unit, anim: String, beat: float, land: float, until: float) -> void:
	var rate := clampf(u.rig.length(anim) * beat / land, 0.4, 2.2)
	var wait := maxf(0.0, land - u.rig.length(anim) * beat / rate)
	u.acting = clock + until
	u.walking = false
	if wait > 0.02:
		later(wait, func() -> void: u.rig.play(anim, false, Rig.IDLE, 0.1, rate), u)
	else:
		u.rig.play(anim, false, Rig.IDLE, 0.1, rate)

func _travel(u: Unit) -> void:
	u.high = 700.0 * (1.0 - pow((clock - u.born) / 0.55, 2.0)) if u.boss and clock - u.born < 0.55 else 0.0

func _ground(u: Unit) -> Vector2:
	return arena.at(u.lane, u.deep)

func _tall(u: Unit) -> float:
	return -u.rig.data.box.position.y * u.size

## Sends an effect from one place on the island to another, `high0` and `high1` pixels above the ground.
func _send(f: Fx, from: Vector2, to: Vector2, high0: float, high1: float, time: float) -> void:
	f.set_meta("way", {from = from, to = to, high0 = high0, high1 = high1, arc = 16.0 if f is Glow else 0.0, time = time, left = time})
	pin(f, from.x, from.y, Vector2(0, -high0))

## A blow from the core has landed. o: {crit, last, held, poison, mul}
func struck(u: Unit, by: Unit, damage: float, o: Dictionary) -> void:
	var tone := Look.tone(by.cls if by else "bug")
	if o.get("poison"):
		_number(u, roundi(damage), VENOM, 0)
		return
	hit(u, roundi(damage), tone, o.get("crit", false))
	_sound("block" if damage < 0.5 else ("crit" if o.get("crit") else "hit") if u.foe else "hurt", u)
	if damage < 0.5 and o.get("held", 0.0) > 0.0:
		glow("ring", Look.tone("aquatic"), middle(u), 0.3, 0.6)
	if o.get("last"):
		u.push = 0.16 if not u.boss else 0.05
	if u.acting <= clock and not u.down and u.dying < 0.0 and (not u.boss or o.get("crit") or o.get("ult")):
		var a := "defense/hit-by-normal"
		if not u.foe:
			a = "defense/hit-with-shield"
		u.walking = false
		u.rig.play(a, false, Rig.IDLE, 0.06, maxf(1.0, u.rig.length(a) / 0.6))

func hit(u: Unit, damage: int, tone: Array[Color], big := false) -> void:
	u.hurt = 0.15
	u.struck_by = tone[3].lerp(tone[2], 0.35)
	_number(u, damage, tone, 2 if big else 1)

func healed(u: Unit, much: float) -> void:
	_number(u, roundi(much), Look.tone("plant"), 3)
	_sound("heal", u)

## Help arrives. A shield stays around the body as long as it holds.
func aided(u: Unit, cls: String, what := "", time := 0.0) -> void:
	glow("rise", Look.tone(cls), _ground(u) + Vector2(0, -44), 0.8, 0.8).set_meta("on", u)
	if what in ["shield", "boost"]:
		_sound(what, u)
	if what == "shield":
		for f: Fx in _fx:
			if f.has_meta("shield") and f.get_meta("on") == u:
				f.time = maxf(f.time, f.span * 0.9)
		var b := glow("bubble", Look.tone(cls), Vector2.ZERO, time, _tall(u) / 118.0)
		b.set_meta("on", u)
		b.set_meta("shield", true)
		_ride(b)

## A foe falls apart; an Axie lies down until the wave is over.
func fall(u: Unit) -> void:
	forget(u)
	_sound("die" if u.foe else "down", u)
	u.rig.glow(Color.WHITE, 0.0)
	u.rig.outline(Color.WHITE, 0)
	if u.foe:
		u.dying = clock
		u.rig.play("defense/hit-die", false, "", 0.06, maxf(1.0, u.rig.length("defense/hit-die") / 0.8))
	else:
		u.down = true
		u.rig.play(DOWN, true, "", 0.25)
		glow("dust", Look.tone(u.cls), _ground(u), 0.5, 1.2, arena.actors)

func rise(u: Unit) -> void:
	u.down = false
	_sound("rise", u)
	u.rig.play("activity/entrance", false)
	aided(u, u.cls)

## look: 0 poison, 1 a blow, 2 a heavy one, 3 healing
func _number(u: Unit, damage: int, tone: Array[Color], look: int) -> void:
	if damage < 1 or over.get_tree() and get_tree().get_node_count_in_group("number") > 40:
		return
	var l := Label.new()
	l.text = ("+%d" if look == 3 else "%d") % damage
	l.add_theme_font_override("font", Look.font("title" if look == 2 else "bold"))
	l.add_theme_font_size_override("font_size", [21, 30, 46, 28][look])
	l.add_theme_color_override("font_color", [tone[2], Look.IVORY, Look.GOLD, Look.GOOD][look])
	l.add_theme_color_override("font_outline_color", Color(Look.INK, 0.62))
	l.add_theme_constant_override("outline_size", [5, 6, 8, 6][look])
	l.material = plain
	over.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2.0
	l.set_meta("born", clock)
	l.set_meta("from", middle(u) + Vector2(randf_range(-1, 1) * (110 if u.boss else 40), randf_range(-60, -10)) - l.size / 2.0)
	l.set_meta("push", Vector2(randf_range(-50, 50), [-60, -100, -140, -110][look]))
	l.add_to_group("number")

func _name_tag(u: Unit, card: String, seconds: float) -> void:
	var t := NameTag.new()
	t.card = card
	t.until = clock + seconds
	t.born = clock
	t.unit = u
	t.material = plain
	over.add_child(t)
	t.follow(self)

func tick(real: float) -> void:
	var dt := real * pace
	if _stop > 0.0:
		_stop -= real
		dt = 0.0
	clock += dt
	if _turn_at < 1.0:
		_turn_at = minf(1.0, _turn_at + real / float(arena.get_meta("turn_time")))
		var k := _turn_at * _turn_at * (3.0 - 2.0 * _turn_at)
		arena.turn = lerpf(_turn_from, _turn_to, k)
	while true:
		var due := -1
		for i in _plan.size():
			if _plan[i].at <= clock and (due < 0 or _plan[i].at < _plan[due].at):
				due = i
		if due < 0:
			break
		var todo := _plan[due]
		_plan.remove_at(due)
		if todo.who == null or not todo.who.gone:
			(todo.what as Callable).call()
	arena.dim = move_toward(arena.dim, _dim_to, real * 3.2)
	var seen: Array[Rect2] = []
	for u: Unit in units.duplicate():
		if u.dying >= 0.0:
			var gone := clock - u.dying - 0.3
			u.rig.burn(clampf(gone / 0.55, 0.0, 1.0), Look.tone(u.cls)[2])
			u.shadow.modulate.a = clampf(1.0 - gone / 0.55, 0.0, 1.0)
			if gone > 0.6:
				remove(u)
				continue
		if u.acting <= clock and not u.down and u.dying < 0.0 and u.rig.loop:
			var walks := u.walking and u.rig.has(WALK)
			if walks != (u.rig.anim == WALK) and u.rig.anim in [WALK, Rig.IDLE]:
				u.rig.play(WALK if walks else Rig.IDLE, true, "", 0.15)
		_travel(u)
		u.push = maxf(0.0, u.push - dt * 0.8)
		u.rig.tick(dt * (1.0 - 0.9 * u.ice * (float(u.body.states.slow.much) if u.body and u.body.has("slow") else 0.0)))
		_stand(u)
		_ail(u, dt)
		u.hurt = maxf(0.0, u.hurt - real)
		u.rig.flash(u.struck_by, 0.0 if u.hurt <= 0.0 else (0.3 if calm else 0.85) * minf(1.0, u.hurt / 0.09))
		var c := u.tint.lerp(Color(0.5, 0.52, 0.62), 0.55 if u.down else 0.0)
		if not _lit.is_empty() and not _lit.has(u):
			c = c.lerp(Color(0.3, 0.34, 0.5), arena.dim)
		u.rig.modulate = Color(c, clampf((clock - u.born) / 0.3, 0.0, 1.0) if u.dying < 0.0 else 1.0)
		u.shown_hp = lerpf(u.shown_hp, u.hp, 1.0 - exp(-real * 9.0))
		u.trail = maxf(u.shown_hp, move_toward(u.trail, u.shown_hp, real * (0.10 if u.boss else 0.35)))
		var b := u.rig.data.box
		seen.append(Rect2(u.rig.position + b.position * u.size * 0.8, b.size * u.size * 0.8))
	arena.tick(real, seen)
	for f: Fx in _fx.duplicate():
		if f.has_meta("way"):
			var w: Dictionary = f.get_meta("way")
			w.left -= dt
			var k := clampf(1.0 - w.left / w.time, 0.0, 1.0)
			f.set_meta("pin", (w.from as Vector2).lerp(w.to, k * k * 0.5 + k * 0.5))
			f.set_meta("off", Vector2(0, -lerpf(w.high0, w.high1, k) - sin(k * PI) * w.arc))
			if f is Glow and f.kind == "bolt":
				var line := arena.at(w.to.x, w.to.y, w.high1) - arena.at(w.from.x, w.from.y, w.high0)
				f.set_meta("aim", line.angle())
		elif f.has_meta("on"):
			_ride(f)
		elif f.has_meta("ail"):
			var of: Array = f.get_meta("ail")
			var u: Unit = of[0]
			var much: float = 0.0 if u.gone else u.get(of[1])
			(f as Glow).on(much)
			if much <= 0.0:
				_fx.erase(f)
				f.queue_free()
				continue
			f.position = u.shadow.position + (Vector2.ZERO if f.get_parent() == arena.flat else Vector2(0, -_tall(u) * 0.42))
		elif f.has_meta("part"):
			var of: Array = f.get_meta("part")
			if not of[0].gone:
				f.position = spot(of[0], of[1])
		if f.has_meta("pin"):
			_follow(f)
		f.tick(dt)
	for l: Node in over.get_children():
		if l.is_in_group("number"):
			var t: float = (clock - float(l.get_meta("born"))) / 0.95
			if t >= 1.0:
				l.queue_free()
				continue
			l.position = l.get_meta("from") + l.get_meta("push") * (1.0 - pow(1.0 - t, 3.0))
			l.scale = Vector2.ONE * (lerpf(1.9, 1.0, minf(1.0, t * 6.0)) if t < 0.17 else 1.0)
			l.modulate.a = clampf((1.0 - t) * 3.5, 0.0, 1.0)
		elif l is NameTag:
			l.follow(self)
	bars.queue_redraw()
	_camera(real)

func _camera(real: float) -> void:
	_zoom = lerpf(_zoom, zoom, 1.0 - exp(-real * _haste))
	_lean = _lean.lerp(look_at, 1.0 - exp(-real * _haste))
	scale = Vector2(_zoom, _zoom)
	position = centre - _lean * _zoom

## While it casts, a line of light runs round the body.
func _edge(u: Unit, tone: Array[Color], seconds: float) -> void:
	u.glint = clock + seconds
	u.rig.outline(tone[2], 9.0)

## Frost and venom creep over a body as long as the battle says so, and leave slowly.
func _ail(u: Unit, dt: float) -> void:
	if u.glint > 0.0 and clock > u.glint:
		u.glint = 0.0
		u.rig.outline(Color.WHITE, 0.0)
	var live := u.body != null and u.dying < 0.0 and not u.down
	for k: String in ["ice", "venom"]:
		var on: bool = live and u.body.has("slow" if k == "ice" else "poison")
		var was: float = u.get(k)
		var now := move_toward(was, 1.0 if on else 0.0, dt * (2.6 if on else 1.6))
		u.set(k, now)
		if now != was:
			u.rig.ail(u.ice, u.venom)
		if on and was <= 0.0:
			_sound("freeze" if k == "ice" else "poison", u)
			var tone := FROST if k == "ice" else VENOM
			var wide := u.rig.data.box.size.x * u.size
			var pool := glow("ice" if k == "ice" else "pool", tone, Vector2.ZERO, 3600.0, wide / 250.0, arena.flat)
			pool.set_meta("ail", [u, k])
			var up := glow("snow" if k == "ice" else "fume", tone, Vector2.ZERO, 3600.0, _tall(u) / 170.0)
			up.set_meta("ail", [u, k])
			if k == "ice":
				pin(glow("burst", tone, Vector2.ZERO, 0.45, wide / 170.0), u.lane, u.deep, Vector2(0, -_tall(u) * 0.35))

## Health, shield and states over every head.
func _draw_bars() -> void:
	for u in units:
		if u.hidden or u.rig.modulate.a < 0.5 or not u.rig.visible or u.dying >= 0.0:
			continue
		var w := 72.0 if not u.foe else clampf(u.rig.data.box.size.x * u.size * 0.62, 56.0, 110.0)
		var r := Rect2(u.head - Vector2(w / 2.0, 0), Vector2(w, 5.0))
		var fill := Look.HP_FOE if u.foe else Look.HP
		Look.bar(bars, r, u.shown_hp, fill.lerp(Look.VENOM, u.venom * 0.85), u.trail)
		if u.foe:      # its class, which decides who should face it
			Look.badge(bars, u.cls, r.position + Vector2(-13, 2), 19.0)
		if u.body == null:
			continue
		if u.body.has("shield"):
			Look.bar(bars, Rect2(r.position + Vector2(0, -6), Vector2(w, 2.5)), clampf(u.body.states.shield.much / u.body.top, 0.0, 1.0), Look.SKY)
		var x := r.position.x + 8.0
		for k in STATES:
			if u.body.has(k) and not (k == "boost" and u.boss):
				var at := Vector2(x, r.position.y - 17.0)
				bars.draw_circle(at, 10.5, Color(Look.INK, 0.55), true, -1.0, true)
				Look.sign_(bars, k, at, 15.0, Look.STATE[k])
				x += 23.0
