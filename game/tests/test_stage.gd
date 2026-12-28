extends SceneTree
## The island from both sides, and every skill, move and ultimate shown on it, all without a picture.

var bad := 0
var high := 0.0
var aside := 0.0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("WRONG ", what)

func run(s: Stage, seconds: float) -> void:
	for i in int(seconds * 60.0):
		s.tick(1.0 / 60.0)

func leftovers(s: Stage) -> int:
	return s._fx.size() + s._plan.size() + s.over.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()

func _init() -> void:
	_go.call_deferred()

func event(name: String, r: Dictionary, to: Array[Stage.Unit]) -> Dictionary:
	return {name = name, to = to, land = float(r.land), spot = Vector2(to[0].lane, to[0].deep), way = r.get("way", "melee")}

## Pixels from the middle of the lane, across it, and above the ground.
func _on_lane(s: Stage, u: Stage.Unit, what: String) -> void:
	var from := s.arena.at(u.lane, 0)
	var along := (s.arena.at(u.lane, 5) - from).normalized()
	var ground := u.shadow.position - from
	aside = maxf(aside, absf(ground.cross(along)))
	check(absf(ground.cross(along)) < 1.0, "%s %s: %.0f px off its lane" % [u.id, what, ground.cross(along)])
	var at := u.rig.spot("body")
	check(absf(at.x - u.shadow.position.x - u.off * u.rig.scale.x) < 1.0, "%s %s: the body is not over its shadow" % [u.id, what])
	var up := u.shadow.position.y + u.rest - at.y
	high = maxf(high, up)
	check(up <= Stage.HOP * (3.2 if u.boss else 2.0) + 0.5, "%s %s: %.0f px in the air" % [u.id, what, up])
	check(absf(u.head.x - u.shadow.position.x) < 1.0, "%s %s: the health bar hangs beside it" % [u.id, what])

func _go() -> void:
	var s := Stage.new()
	root.add_child(s)
	var a := s.arena
	var team: Array[Stage.Unit] = []
	for i in 5:
		team.append(s.add(["1353", "8859041", "3257377", "8288762", "12182175"][i], ["beast", "aquatic", "plant", "bird", "reptile"][i], i, 0))
	var boss := s.add("werewolf", "bug", 2, 4.3, true)
	boss.boss = true
	var slime := s.add("slime", "plant", 1, 3, true)
	run(s, 0.5)
	var rules := Roster.rules()
	var shown := 0
	var most := 0.0

	for angle in 2:
		if angle == 1:
			s.turn_camera(1.0)
			var steps := 0
			var before := team[0].rig.position
			while s.turning() and steps < 200:
				s.tick(1.0 / 60.0)
				check(team[0].rig.position.distance_to(before) < 60.0, "an Axie jumps while the camera turns")
				before = team[0].rig.position
				steps += 1
			run(s, 0.5)
		check(a.turn == float(angle), "angle %d is reached exactly" % angle)
		for lane in a.lanes:
			var from := a.at(lane, 0)
			var to := a.at(lane, a.depth - 1)
			check(to.y > from.y + 200.0, "angle %d lane %d: the team must stand above the foes" % [angle, lane])
			check(signf(to.x - from.x) == (1.0 if angle == 0 else -1.0), "angle %d lane %d: wrong diagonal" % [angle, lane])
		for u in s.units:
			var want := (1.0 if angle == 0 else -1.0) * (-1.0 if u.foe else 1.0)
			check(u.rig.facing() == want, "angle %d: %s looks the wrong way" % [angle, u.id])
			check(u.shadow.position.distance_to(a.at(u.lane, u.deep)) < 8.0, "angle %d: %s left its shadow" % [angle, u.id])
		var p := a.at(1, 3)
		check(p.distance_to(a.at(1, 3, 40.0) + Vector2(0, 40)) < 0.01, "height lifts straight up")

		# every skill and ultimate, by someone of any class: it starts, it ends, everyone is back, nothing is left
		var all: Dictionary = rules.skills.duplicate()
		for c: String in rules.ults:
			all[c + "-ult"] = rules.ults[c]
		for key: String in all:
			var r: Dictionary = all[key]
			var u := team[shown % 5]
			var to: Array[Stage.Unit] = [boss]
			if r.way == "all" and r.aim == "all" or r.aim == "many":
				to = [boss, slime]
			if r.way == "aid":
				to = [team[2], team[3]]
			var ends := [0]
			var count := func(_u: Stage.Unit, _c: String) -> void: ends[0] += 1
			s.cast_ended.connect(count)
			s.cast(u, "" if key.ends_with("ult") else Roster.hand(u.id)[0], event(key, r, to), r)
			var foot := a.at(u.lane, u.deep)
			var out := 0.0
			for i in 150:
				s.tick(1.0 / 60.0)
				var body := u.rig.spot("body")
				out = maxf(out, maxf(absf(body.x - foot.x), foot.y + u.rest - body.y))
				check(u.lane == shown % 5 and u.deep == 0.0, "%s: the caster was moved to another place" % key)
			most = maxf(most, out)
			check(ends[0] == 1, "%s ends %d times" % [key, ends[0]])
			check(out <= Stage.LEAN * 2.0 + 0.5, "%s: the body is %d pixels out of its place" % [key, out])
			run(s, 3.4)
			s.cast_ended.disconnect(count)
			check(u.high == 0.0 and u.rig.anim == Rig.IDLE, "%s: the caster is not back at rest" % key)
			check(a.dim == 0.0, "%s leaves the island dark" % key)
			check(leftovers(s) == 0, "angle %d: %s leaves %d things behind" % [angle, key, leftovers(s)])
			shown += 1

	# a cheer, a dodge or a blow taken does not carry an Axie off either
	for anim: String in team[0].rig.data.anims:
		for u in team:
			u.rig.play(anim, false)
		for i in 80:
			s.tick(1.0 / 60.0)
			for u in team:
				check(absf(u.rig.spot("body").x - a.at(u.lane, u.deep).x) <= Stage.LEAN * 2.0 + 0.5, "%s carries %s off its place" % [anim, u.id])

	# a shield is seen as long as it is there
	s.aided(team[2], "plant", "shield", 2.0)
	run(s, 1.5)
	check(s._fx.filter(func(f: Fx) -> bool: return f.has_meta("shield")).size() == 1, "the shield is not seen")
	s.aided(team[2], "plant", "shield", 2.0)
	run(s, 0.6)
	check(s._fx.filter(func(f: Fx) -> bool: return f.has_meta("shield")).size() == 1, "a second shield is laid over the first")
	run(s, 2.0)
	check(leftovers(s) == 0, "the shield stays on")

	# every move of every foe: over its own lane from the first moment to the last, and never high in the air
	for key: String in rules.foes:
		var foe := s.add(key, rules.foes[key].cls, 3, 1.4, true)
		foe.boss = rules.foes[key].get("boss", false)
		run(s, 0.4)
		for r: Dictionary in rules.foes[key].moves:
			var to: Array[Stage.Unit] = [team[3]]
			s.act(foe, event(r.name, r, to), r)
			for i in 180:
				s.tick(1.0 / 60.0)
				_on_lane(s, foe, r.name)
			check(leftovers(s) == 0, "%s %s leaves something behind" % [key, r.name])
			shown += 1
		foe.walking = true
		for i in 90:
			s.tick(1.0 / 60.0)
			_on_lane(s, foe, "walk")
		check(foe.rig.anim == Stage.WALK, key + " does not walk")
		foe.walking = false
		foe.body = Fight.Body.new()      # frozen and poisoned: seen on it, and gone with it
		foe.body.states = {slow = {to = 9.0, much = 0.5}, poison = {to = 9.0, much = 1.0}}
		run(s, 1.0)
		check(foe.ice == 1.0 and foe.venom == 1.0 and s._fx.size() == 4, "%s: frost and venom are not seen" % key)
		if key != "slime":
			foe.body.states = {}
			run(s, 2.5)
			check(foe.ice == 0.0 and foe.venom == 0.0 and leftovers(s) == 0, "%s: frost or venom stays on" % key)
		s.fall(foe)
		run(s, 1.5)
		check(foe.gone and not s.units.has(foe), key + " does not fall apart")

	# one that falls in the middle of its own skill takes the rest of it along; an Axie lies down and gets up
	var goal: Array[Stage.Unit] = [boss]
	s.cast(team[0], Roster.hand("1353")[0], event("beast-back", rules.skills["beast-back"], goal), rules.skills["beast-back"])
	run(s, 0.3)
	s.fall(team[0])
	run(s, 2.5)
	check(team[0].rig.anim == Stage.DOWN and leftovers(s) == 0, "a fallen Axie goes on fighting")
	s.rise(team[0])
	run(s, 2.0)
	check(team[0].rig.anim == Rig.IDLE and not team[0].down, "it does not get up")

	# a turn in the middle of a skill: everything that belongs to the ground turns with it
	s.cast(team[1], Roster.hand("8859041")[0], event("aquatic-back", rules.skills["aquatic-back"], goal), rules.skills["aquatic-back"])
	run(s, 0.55)
	s.turn_camera(0.0)
	var pinned := 0
	for i in 200:
		s.tick(1.0 / 60.0)
		for f in s._fx:
			if f.has_meta("pin") and not f.has_meta("way") and not f is Glow:
				pinned += 1
				check(f.position.distance_to(a.at(boss.lane, boss.deep) + (f.get_meta("off") as Vector2)) < 0.01, "%s slid off its place while the camera turned" % f.name)
				check(signf(f.scale.x) == a.ahead(), "an effect still points the old way")
	check(pinned > 60, "the burst and the mark were not looked at")
	print("stage: 2 angles, %d skills, ultimates and moves; no Axie leans more than %.0f px out of its place, no foe leaves its lane by %.1f px or rises above %.0f px" % [shown, most, aside, high])
	s.free()
	quit(1 if bad else 0)
