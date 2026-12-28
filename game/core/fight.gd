class_name Fight extends RefCounted
## The whole battle in fixed 0.1 s steps: five Axies on their lanes, four waves of Chimeras and the boss. It knows no node, no real
## time and no screen; the same seed always gives the same battle. The view drains `events` and reads the bodies.
## Every number comes from data/rules.json.

const DT := 0.1

class Body:
	var id := 0
	var key := ""                  # number of the Axie, or name of the foe
	var cls := ""
	var foe := false
	var boss := false
	var near := false              # strikes only the place in front of it; otherwise it shoots
	var born := 0.0
	var lane := 0.0
	var deep := 0.0
	var was := Vector2.ZERO        # its place one step ago: the view moves between the two
	var top := 1.0
	var hp := 1.0
	var power := 1.0
	var fury := 0.0
	var skills: Array[String] = [] # card 0..3
	var rules: Array[Dictionary] = []   # what each card, or each move of a foe, does
	var wait := PackedFloat32Array()    # seconds until each is ready
	var busy := 0.0
	var moving := false
	var states := {}               # shield, slow, stun, poison, boost -> {to, much, by}
	var rule := {}                 # a foe's own page of the rules
	var sums := {deal = 0.0, heal = 0.0, shield = 0.0, take = 0.0, down = 0}

	func alive() -> bool:
		return hp > 0.0

	func has(state: String) -> bool:
		return states.has(state)

var rules: Dictionary
var rng := RandomNumberGenerator.new()
var all: Array[Body] = []
var team: Array[Body] = []
var foes: Array[Body] = []      # those standing on the island
var boss: Body
var hero: Body                  # who dealt the last blow to the boss
var events: Array[Dictionary] = []
var t := 0.0
var steps := 0
var wave := -1
var state := "rest"             # rest, wave, finisher, won, lost
var ults := 0                   # ultimates played so far
var digest := 0                 # sums up everything that has happened: two equal battles have equal digests
var _due: Array[Dictionary] = []
var _coming: Array = []
var _rest := 1.6
var _gate := 0.0
var _stage := 0.0               # until the next ultimate may begin
var _group: Dictionary

## `who`: five of {id, cls, skills}, in the order of the lanes.
func _init(rules_: Dictionary, who: Array, seed_: int) -> void:
	rules = rules_
	rng.seed = seed_
	_group = rules.counter.group
	for i in who.size():
		var b := Body.new()
		var c: Dictionary = rules.classes[who[i].cls]
		b.key = who[i].id
		b.cls = who[i].cls
		b.lane = i
		b.top = c.hp
		b.power = c.power
		b.near = c.near
		b.skills.assign(who[i].skills)
		for s in b.skills:
			b.rules.append(_fit(rules.skills[s], b.near))
			b.wait.append(float(rules.skills[s].cd) * float(rules.team.first) * rng.randf())
		_enter(b)
		team.append(b)

func _enter(b: Body) -> void:
	b.id = all.size()
	b.hp = b.top
	b.was = Vector2(b.lane, b.deep)
	all.append(b)

func _spawn(key: String, lane: float) -> Body:
	var r: Dictionary = rules.foes[key]
	var b := Body.new()
	b.key = key
	b.cls = r.cls
	b.foe = true
	b.boss = r.get("boss", false)
	b.lane = lane
	b.deep = 7.6
	b.born = t
	b.top = r.hp
	b.power = r.power
	b.rule = r
	for m: Dictionary in r.moves:
		b.rules.append(m)
		b.wait.append(float(m.get("first", 0.0)))
	_enter(b)
	foes.append(b)
	if b.boss:
		boss = b
	_say({kind = "spawn", who = b})
	return b

func _say(e: Dictionary) -> void:
	e.t = t
	digest = hash([digest, steps, e.kind, e.who.id if e.has("who") else -1, e.get("name", ""), roundi(e.get("much", 0.0) * 10.0)])
	events.append(e)

## Bodies point at each other through their states; let go of that when the battle is thrown away.
func close() -> void:
	for b in all:
		b.states.clear()

## The same card in the hands of two kinds of Axie. One that fights near strikes only the place right in front of it; one that fights far
## shoots. Nobody leaves its place. Cards that help the team are the same for both.
static func _fit(r: Dictionary, near: bool) -> Dictionary:
	if not r.has("hit"):
		return r
	var f := r.duplicate()
	if near:
		f.way = "front"
		f.aim = "near"
		f.sweep = r.has("area") or r.has("lane") or r.has("count") or r.aim == "all"      # everyone on that place, or only the nearest
		for k in ["area", "lane", "count", "reach"]:
			f.erase(k)
	elif r.way == "melee":
		f.way = "shot"
		f.reach = 9.0
	return f

## Whether a foe stands on the place right in front of this body. The boss is wide: it stands before three lanes.
func _front(u: Body, o: Body) -> bool:
	var wide: Array = o.rule.get("body", [0.5, 0.0])
	return absf(o.lane - u.lane) <= float(wide[0]) and o.deep - u.deep - float(wide[1]) <= float(rules.team.front)

## 1.4 against the class it beats, the inverse against the class that beats it.
func counter(a: String, b: String) -> float:
	var x := int(_group[a])
	var y := int(_group[b])
	var m := float(rules.counter.mul)
	return m if (x + 1) % 3 == y else (1.0 / m if (y + 1) % 3 == x else 1.0)

func step() -> void:
	if state in ["finisher", "won", "lost"]:
		return
	steps += 1
	t = steps * DT
	for b in team + foes:
		b.was = Vector2(b.lane, b.deep)
		b.moving = false
		b.busy = maxf(0.0, b.busy - DT)
		_states(b)
		if state == "finisher":
			return
		if b.alive() and not b.has("stun"):
			for i in b.wait.size():
				b.wait[i] = maxf(0.0, b.wait[i] - DT)
	while true:
		var next := -1
		for i in _due.size():
			if _due[i].at <= steps:
				next = i
				break
		if next < 0:
			break
		var d := _due[next]
		_due.remove_at(next)
		_land(d)
		if state == "finisher":
			return
	if state == "rest":
		_rest -= DT
		if _rest <= 0.0:
			_begin()
		return
	while not _coming.is_empty() and _coming[0][2] <= t:
		var c: Array = _coming.pop_front()
		_spawn(c[0], c[1])
	for f in foes.duplicate():
		if f.alive():
			_foe(f)
	_gate -= DT
	_stage -= DT
	for u in team:
		_axie(u)
	if foes.is_empty() and _coming.is_empty():
		_end_wave()
	elif team.all(func(u: Body) -> bool: return not u.alive()):
		state = "lost"
		_say({kind = "lost"})

func _begin() -> void:
	wave += 1
	state = "wave"
	var w: Dictionary = rules.waves[wave]
	_coming = []
	for f: Array in w.foes:
		_coming.append([f[0], f[1], t + float(f[2]) + 0.6])
	_coming.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or (a[2] == b[2] and a[1] < b[1]))
	_say({kind = "wave", n = wave, boss = w.get("boss", false)})

## Between waves everyone catches breath, and those who fell get up.
func _end_wave() -> void:
	state = "rest"
	_rest = rules.rest.time
	_due.clear()
	_say({kind = "clear", n = wave})
	for u in team:
		if u.alive():
			_heal(u, u.top * float(rules.rest.heal), null)
		else:
			u.hp = u.top * float(rules.rest.revive)
			u.busy = 0.8
			_say({kind = "rise", who = u})

func _states(b: Body) -> void:
	for k: String in b.states.keys():
		if not b.states.has(k):
			continue
		var s: Dictionary = b.states[k]
		if k == "poison" and b.alive() and steps % 5 == 0:
			_hurt(b, s.much * 0.5 * float(b.rule.get("venom", 1.0)), s.by, {poison = true})
			if state == "finisher":
				return
		if s.to <= t or not b.alive():
			b.states.erase(k)

func _give(b: Body, k: String, much: float, time: float, by: Body) -> void:
	if not b.alive():
		return
	if k == "stun":
		time *= float(b.rule.get("tough", 1.0))
	if k == "shield" and b.has("shield"):
		much = maxf(much, b.states.shield.much)
	elif b.has(k):
		much = maxf(much, b.states[k].much)
		time = maxf(time, b.states[k].to - t)
	b.states[k] = {to = t + time, much = much, by = by, full = much}
	_say({kind = "state", who = b, what = k, time = time, by = by})

## Seconds of work a body does per second: slowed ones do less.
func _pace(b: Body) -> float:
	return 1.0 - float(b.states.slow.much) if b.has("slow") else 1.0

func _friends(b: Body) -> Array[Body]:
	return (foes if b.foe else team).filter(func(o: Body) -> bool: return o.alive())

func _others(b: Body) -> Array[Body]:
	return (team if b.foe else foes).filter(func(o: Body) -> bool: return o.alive())

## How far apart two bodies are for choosing a target: the own lane counts most.
static func gap(a: Body, b: Body) -> float:
	return absf(a.lane - b.lane) * 1.3 + absf(a.deep - b.deep)

static func _far(a: Body, b: Body) -> float:
	return Vector2(a.lane - b.lane, a.deep - b.deep).length()

func _lowest(list: Array[Body], rate: Callable) -> Body:
	var best: Body = null
	var least := INF
	for b in list:
		var v: float = rate.call(b)
		if v < least - 0.0001:
			least = v
			best = b
	return best

## Who a skill or move goes to right now. Empty: it has no use yet.
func _targets(u: Body, r: Dictionary) -> Array[Body]:
	var out: Array[Body] = []
	match r.aim:
		"self":
			out = [u]
		"allies":
			if not foes.is_empty() and foes.any(func(f: Body) -> bool: return f.deep < 6.0):
				out = _friends(u)
		"hurt":
			var b := _lowest(_friends(u), func(o: Body) -> float: return o.hp / o.top)
			if b and b.hp < b.top * 0.78:
				out = [b]
		"beside":
			if foes.any(func(f: Body) -> bool: return f.deep < 3.6):
				out = _friends(u).filter(func(o: Body) -> bool: return absf(o.lane - u.lane) <= 1.0)
		_:
			var list := _others(u).filter(func(o: Body) -> bool: return _front(u, o)) if r.get("way") == "front" else _others(u).filter(func(o: Body) -> bool: return _far(u, o) <= float(r.get("reach", 99.0)) and (not o.foe or o.deep < 7.2))
			if list.is_empty():
				return out
			match r.aim:
				"all": out = list
				"weak": out = [_lowest(list, func(o: Body) -> float: return o.hp + gap(u, o) * 0.01)]
				"strong": out = [_lowest(list, func(o: Body) -> float: return -o.fury - o.hp / o.top * 0.5)]
				"many":
					list.sort_custom(func(a: Body, b: Body) -> bool: return gap(u, a) < gap(u, b) or (gap(u, a) == gap(u, b) and a.id < b.id))
					out = list.slice(0, int(r.count))
				_: out = [_lowest(list, func(o: Body) -> float: return gap(u, o))]
	return out

func _start(u: Body, r: Dictionary, name: String, to: Array[Body], more := {}) -> void:
	var land := float(r.land)
	u.busy = land + (int(r.get("times", 1)) - 1) * float(r.get("gap", 0.0)) + 0.35
	var spot := Vector2(to[0].lane, to[0].deep)
	var e := {kind = "cast", who = u, name = name, to = to, land = land, spot = spot, way = r.get("way", "melee")}
	e.merge(more)
	_say(e)
	for i in int(r.get("times", 1)):
		_due.append({at = steps + roundi((land + i * float(r.get("gap", 0.0))) / DT), who = u, rule = r, name = name, to = to, spot = spot, n = i})

func _axie(u: Body) -> void:
	if not u.alive() or u.busy > 0.0 or u.has("stun"):
		return
	if u.fury >= 1.0 and _stage <= 0.0:      # full of fury: the ultimate comes by itself, as soon as someone is there to take it, one at a time
		var r := _fit(rules.ults[u.cls], u.near)
		var to := _targets(u, r)
		if not to.is_empty():
			u.fury = 0.0
			ults += 1
			_stage = rules.team.stage
			_gate = rules.team.gate
			_start(u, r, u.cls + "-ult", to, {ult = true})
			return
	if _gate > 0.0:
		return
	var pick := -1
	var pick_to: Array[Body] = []
	for i in u.rules.size():      # of the ready cards that have a use, the one with the longest cooldown: strong ones do not sit idle
		if u.wait[i] <= 0.0 and (pick < 0 or u.rules[i].cd > u.rules[pick].cd):
			var to := _targets(u, u.rules[i])
			if not to.is_empty():
				pick = i
				pick_to = to
	if pick < 0:
		return
	u.wait[pick] = u.rules[pick].cd
	u.fury = minf(1.0, u.fury + float(rules.fury.cast))
	_gate = rules.team.gate
	_start(u, u.rules[pick], u.skills[pick], pick_to, {card = pick})

func _foe(f: Body) -> void:
	if f.busy > 0.0 or f.has("stun"):
		return
	var prey := _lowest(_others(f), func(o: Body) -> float: return gap(f, o))
	if prey == null:
		return
	var arrived: bool = f.deep <= float(f.rule.stop) + 0.6 if f.boss else _far(f, prey) <= f.rules.reduce(func(m: float, r: Dictionary) -> float: return maxf(m, float(r.get("reach", 0.0))), 0.0)
	if arrived:
		for i in f.rules.size():
			var r := f.rules[i]
			if f.wait[i] > 0.0:
				continue
			var to := _targets(f, r)
			if to.is_empty():
				continue
			f.wait[i] = float(r.every) / _pace(f)
			_start(f, r, r.name, to)
			return
	_walk(f, prey)      # one that shoots comes nearer too, or those who fight near could never reach it

func _walk(f: Body, prey: Body) -> void:
	var go := float(f.rule.speed) * _pace(f) * DT
	var to := Vector2(prey.lane, prey.deep + 1.0)
	var at := Vector2(f.lane, f.deep)
	if f.boss:
		var prowl: Array = f.rule.prowl.lanes      # it stalks along the front, so every lane gets its turn
		to = Vector2(prowl[int(maxf(0.0, t - f.born - 8.0) / float(f.rule.prowl.every)) % prowl.size()] if f.deep < 3.4 else f.lane, float(f.rule.stop))
	elif f.deep > to.y + 0.01:
		to.x = f.lane                       # down its own lane to the front, and across only from there, when no one is left on it
	var next := at.move_toward(to, go)
	for o in foes:      # nobody walks through the one in front
		if o != f and o.alive() and absf(o.lane - next.x) < 0.5 and o.deep <= f.deep and (o.deep < f.deep or o.id < f.id):
			var room := (float(o.rule.room) + float(f.rule.room)) / 2.0
			if Vector2(o.lane, o.deep).distance_to(next) < room and Vector2(o.lane, o.deep).distance_to(next) < Vector2(o.lane, o.deep).distance_to(at):
				return
	f.lane = next.x
	f.deep = next.y
	f.moving = next != at

func _land(d: Dictionary) -> void:
	var u: Body = d.who
	var r: Dictionary = d.rule
	if not u.alive() or (u.foe and u.has("stun")):
		return
	if r.has("call"):
		for c: Array in r["call"]:
			_spawn(c[0], c[1])
		return
	var to: Array[Body] = []
	to.assign(d.to.filter(func(b: Body) -> bool: return b.alive()))
	if r.get("way") == "front":
		var here := _others(u).filter(func(b: Body) -> bool: return _front(u, b))
		if r.sweep:
			to.assign(here)
		else:
			to.assign(to.filter(func(b: Body) -> bool: return b in here))
			if to.is_empty() and not here.is_empty():
				to = [_lowest(here, func(b: Body) -> float: return gap(u, b))]
	if r.has("hit"):
		if r.get("way") != "front" and to.is_empty() and r.aim != "all":       # its target fell meanwhile: whoever stands near that spot takes it
			var o := _lowest(_others(u), func(b: Body) -> float: return Vector2(b.lane, b.deep).distance_to(d.spot))
			if o and Vector2(o.lane, o.deep).distance_to(d.spot) < 1.6:
				to = [o]
		if not to.is_empty() and (r.has("area") or r.has("lane")):
			var c := to[0]
			to.assign(_others(u).filter(func(b: Body) -> bool: return b == c or (absf(b.lane - c.lane) < 0.5 if r.has("lane") else _far(b, c) <= float(r.area))))
		var last: bool = d.n == int(r.get("times", 1)) - 1
		for b in to:
			var much := float(r.hit) * u.power * counter(u.cls if u.foe else String(d.name).get_slice("-", 0), b.cls) * rng.randf_range(1.0 - float(rules.team.spread), 1.0 + float(rules.team.spread))
			if not u.foe and String(d.name).begins_with(u.cls):
				much *= float(rules.team.kin)
			if r.get("way") == "front":      # it had to wait for its foe to come: its blows are heavier
				much *= float(rules.team.close)
			if u.has("boost"):
				much *= 1.0 + float(u.states.boost.much)
			var crit := not u.foe and rng.randf() < float(rules.team.crit)
			if crit:
				much *= float(rules.team.critMul)
			if u.foe:
				much *= 1.0 + maxf(0.0, t - float(rules.storm.after)) * float(rules.storm.grow)
			var dealt := _hurt(b, much, u, {crit = crit, last = last, n = d.n, name = d.name, ult = String(d.name).ends_with("-ult")})
			if state == "finisher":
				return
			if r.has("drain") and dealt > 0.0:
				_heal(u, dealt * float(r.drain), u)
			if last and b.alive():
				if r.has("stun"):
					_give(b, "stun", 1.0, r.stun, u)
				if r.has("slow"):
					_give(b, "slow", r.slow[0], r.slow[1], u)
				if r.has("poison"):
					_give(b, "poison", float(r.poison[0]) * u.power, r.poison[1], u)
		if not last:
			return
		_aid(u, [u] as Array[Body], r.get("self", {}))
		_aid(u, _friends(u), r.get("allies", {}))
	else:
		_aid(u, to, r)

func _aid(u: Body, to: Array[Body], r: Dictionary) -> void:
	for b in to:
		if r.has("heal"):
			_heal(b, float(r.heal) * u.power, u)
		if r.has("shield"):
			_give(b, "shield", float(r.shield[0]) * u.power, r.shield[1], u)
			u.sums.shield += float(r.shield[0]) * u.power
		if r.has("boost"):
			_give(b, "boost", r.boost[0], r.boost[1], u)

func _heal(b: Body, much: float, by: Body) -> void:
	var real := minf(much, b.top - b.hp)
	if real < 1.0:
		return
	b.hp += real
	if by:
		by.sums.heal += real
	_say({kind = "heal", who = b, much = real, by = by})

func _hurt(b: Body, much: float, by: Body, more: Dictionary) -> float:
	if not b.alive():
		return 0.0
	var held := 0.0
	if b.has("shield"):
		held = minf(b.states.shield.much, much)
		b.states.shield.much -= held
		if b.states.shield.much <= 0.5:
			b.states.erase("shield")
	var real := minf(much - held, b.hp)
	b.hp -= real
	b.sums.take += real
	if by:
		by.sums.deal += real
		if not by.foe and by.alive():
			by.fury = minf(1.0, by.fury + float(rules.fury.deal) * real / by.power)
	if not b.foe:
		b.fury = minf(1.0, b.fury + float(rules.fury.take) * real / b.top)
	var e := {kind = "hit", who = b, by = by, much = real, held = held, mul = counter(by.cls, b.cls) if by else 1.0}
	e.merge(more)
	if b.boss and b.hp <= 0.0:
		b.hp = 1.0      # the last blow is not dealt here: it is played as a scene, then finish() ends it
		_say(e)
		_last_blow(by)
		return real
	_say(e)
	if b.boss and b.rule.has("rage") and not b.has("rage") and b.hp < b.top * float(b.rule.rage.at):
		b.states["rage"] = {to = INF, much = 1.0, by = b, full = 1.0}
		_give(b, "boost", b.rule.rage.boost, 999.0, b)
		_say({kind = "rage", who = b})
	if b.hp <= 0.0:
		_fall(b)
	return real

func _fall(b: Body) -> void:
	b.hp = 0.0
	b.states.clear()
	b.sums.down += 1
	if b.foe:
		foes.erase(b)
	_say({kind = "die", who = b})

func _last_blow(by: Body) -> void:
	hero = by
	if hero == null or not hero.alive():      # poison left by someone who has fallen since: the one who fought the boss hardest steps up
		hero = _lowest(team.filter(func(u: Body) -> bool: return u.alive()), func(u: Body) -> float: return -u.sums.deal)
	if hero == null:
		hero = by
	state = "finisher"
	_due.clear()
	_coming.clear()
	_say({kind = "finisher", who = hero})

## What the battle is worth, in the order it is shown: the boss is down, few have fallen, it was quick. {key, got, much, most}
func stars() -> Array[Dictionary]:
	var won := state == "won" or state == "finisher"
	var falls: int = team.reduce(func(n: int, b: Body) -> int: return n + int(b.sums.down), 0)
	return [
		{key = "boss", got = won, much = int(won), most = 1},
		{key = "down", got = won and falls <= int(rules.stars.down), much = falls, most = int(rules.stars.down)},
		{key = "time", got = won and t <= float(rules.stars.time), much = int(t), most = int(rules.stars.time)},
	]

## The scene has been shown: the boss and everyone it called are gone.
func finish() -> void:
	if state != "finisher":
		return
	for f in foes.duplicate():
		_fall(f)
	state = "won"
	_say({kind = "won"})
