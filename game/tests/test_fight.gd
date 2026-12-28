extends SceneTree
## The core alone: the rules hold in every step of many battles, the same seed gives the same battle, and the boss only ever dies by a scene.

var bad := 0
var seen := {}      # skills cast, states given
var near_hits := 0
var far_hits := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		if bad < 30:
			print("WRONG ", what)

func _init() -> void:
	check(Roster.cls("1353") == "beast" and Roster.member("196553").skills.size() == 4, "the list is not there on the first question")
	var ids := Roster.ids()
	var won := 0
	var many := 36
	for n in many:
		var team := []
		for i in 5:
			team.append(ids[(n * 5 + i * 7 + n / 12) % ids.size()])
		if _battle(team, 500 + n):
			won += 1
	for k: String in Roster.rules().skills:
		check(seen.has(k), "nobody ever plays " + k)
	for c: String in Roster.rules().classes:
		check(seen.has(c + "-ult"), "nobody ever plays the ultimate of " + c)
	for k in ["shield", "slow", "stun", "poison", "boost"]:
		check(seen.has("state " + k), "nobody ever gets " + k)
	for k in ["howl", "call", "bite", "hit", "leap", "throw", "heal", "jump"]:
		check(seen.has(k), "no foe ever does " + k)
	check(near_hits > 1000 and far_hits > 1000, "%d blows from near, %d from afar: too few to tell" % [near_hits, far_hits])
	_same()
	_small()
	_reach()
	_stars()
	print("fight: %d battles step by step, %d won, %d skills and moves seen, %d blows from near all in front, %d from afar" % [many, won, seen.size(), near_hits, far_hits])
	quit(1 if bad else 0)

func _battle(team: Array, seed_: int) -> bool:
	var f := Roster.fight(team, seed_)
	var name := "seed %d: " % seed_
	var ends := {finisher = 0, won = 0, lost = 0}
	var last_on_boss: Fight.Body = null
	var boss_died := false
	var stunned := {}
	while f.state not in ["won", "lost"] and f.t < 600.0:
		stunned.clear()
		for b in f.team + f.foes:
			if b.has("stun") and b.states.stun.to > f.t + Fight.DT * 1.5:
				stunned[b.id] = true
		f.step()
		for b in f.team + f.foes:
			check(b.hp >= 0.0 and b.hp <= b.top + 0.01, name + "%s has %.1f of %.1f health" % [b.key, b.hp, b.top])
			check(b.fury >= 0.0 and b.fury <= 1.0, name + "fury out of range")
			check(b.deep >= -0.01 and b.deep <= 7.61 and b.lane >= -0.01 and b.lane <= 4.01, name + "%s left the island" % b.key)
			check(Vector2(b.lane, b.deep).distance_to(b.was) < 0.35, name + "%s jumped" % b.key)
			if not b.foe:
				check(b.deep == 0.0, name + "an Axie left its lane")
		for e in f.events:
			match e.kind:
				"cast":
					seen[e.name] = true
					check(e.who.alive() and not e.to.is_empty(), name + "%s cast by the dead or at nobody" % e.name)
					check(not stunned.has(e.who.id), name + "%s cast while stunned" % e.name)
				"hit":
					if e.by and not e.by.foe and e.by.near and not e.get("poison", false):
						near_hits += 1
						var wide: Array = e.who.rule.get("body", [0.5, 0.0])
						check(absf(e.who.lane - e.by.lane) <= float(wide[0]) + 0.15 and e.who.deep - float(wide[1]) <= float(Roster.rules().team.front) + 0.15,      # a foe takes one more step after the blow
							 name + "%s fights near but strikes %s at lane %.1f, %.1f deep" % [e.by.key, e.who.key, e.who.lane, e.who.deep])
					elif e.by and not e.by.foe and not e.get("ult", false) and e.who.deep > 3.0:
						far_hits += 1
					check(e.much >= 0.0 and e.held >= 0.0, name + "a blow heals")
					check(e.by == null or e.by.foe != e.who.foe, name + "a blow on a friend")
					if e.who.boss:
						last_on_boss = e.by
				"heal": check(e.much > 0.0, name + "an empty heal")
				"state": seen["state " + e.what] = true
				"die":
					check(not e.who.boss, name + "the boss died without its scene")
				"finisher":
					ends.finisher += 1
					check(e.who == f.hero and f.hero.alive() and not f.hero.foe, name + "the scene needs a living Axie")
					check(f.hero == last_on_boss or not last_on_boss.alive(), name + "the wrong Axie gets the last blow")
					check(f.boss.hp == 1.0 and f.boss.alive(), name + "the boss must hang on for the scene")
				"lost": ends.lost += 1
				"won": ends.won += 1
		f.events.clear()
		if f.state == "finisher":
			var t := f.steps
			f.step()
			check(f.steps == t, name + "time runs during the scene")
			f.finish()
			f.finish()
			for e in f.events:
				if e.kind == "die" and e.who.boss:
					boss_died = true
				if e.kind == "won":
					ends.won += 1
			f.events.clear()
			check(boss_died and f.foes.is_empty(), name + "someone survived the scene")
	check(f.state in ["won", "lost"], name + "no end after ten minutes")
	if f.state == "won":
		check(ends.finisher == 1 and ends.won == 1 and ends.lost == 0 and f.wave == 4, name + "won, but not by one scene in the last wave")
		check(f.stars()[0].got, name + "won without the star for the boss")
	else:
		check(ends.finisher == 0 and ends.lost == 1 and f.team.all(func(b: Fight.Body) -> bool: return not b.alive()), name + "lost with someone standing")
	f.close()
	return f.state == "won"

func _play(seed_: int) -> Fight:
	var f := Roster.fight(["1353", "8859041", "3257377", "8288762", "12182175"], seed_)
	var last := -9.0
	while f.state in ["rest", "wave"]:
		f.step()
		for e in f.events:
			if e.kind == "cast" and e.has("ult"):
				check(e.t - last >= float(Roster.rules().team.stage) - Fight.DT * 1.5, "two ultimates at once")
				last = e.t
		f.events.clear()
	return f

func _same() -> void:
	var a := _play(79)
	check(a.ults > 4, "hardly any ultimate comes")
	var b := _play(79)
	check(b.digest == a.digest and b.steps == a.steps, "the same seed gave another battle")
	var c := _play(78)
	check(c.digest != a.digest, "another seed gave the same battle")
	for f: Fight in [a, b, c]:
		f.close()

func _small() -> void:
	var f := Roster.fight(["1353", "8859041", "3257377", "8288762", "12182175"], 1)
	var m := float(Roster.rules().counter.mul)
	for p: Array in [["plant", "aquatic"], ["reptile", "bird"], ["aquatic", "beast"], ["bird", "bug"], ["beast", "plant"], ["bug", "reptile"]]:
		check(is_equal_approx(f.counter(p[0], p[1]), m) and is_equal_approx(f.counter(p[1], p[0]), 1.0 / m), "%s against %s" % p)
	check(f.counter("plant", "reptile") == 1.0 and f.counter("bug", "beast") == 1.0, "classes of one group are even")
	var u := f.team[0]
	var foe := f._spawn("slime", 0)
	# a shield takes the blow first
	f._give(u, "shield", 100.0, 5.0, u)
	f._hurt(u, 60.0, foe, {})
	check(u.hp == u.top and is_equal_approx(u.states.shield.much, 40.0), "the shield did not hold")
	f._hurt(u, 60.0, foe, {})
	check(is_equal_approx(u.top - u.hp, 20.0) and not u.has("shield"), "the shield did not break")
	# slow and stun
	var at := foe.deep
	f._foe(foe)
	var full := at - foe.deep
	f._give(foe, "slow", 0.4, 3.0, u)
	at = foe.deep
	f._foe(foe)
	check(absf((at - foe.deep) / full - 0.6) < 0.02, "a slowed foe does not walk at 60%")
	f._give(foe, "stun", 1.0, 1.0, u)
	at = foe.deep
	f._foe(foe)
	check(foe.deep == at, "a stunned foe walks")
	# the boss falls to poison left by someone who is down
	var w := f._spawn("werewolf", 2)
	w.hp = 5.0
	u.sums.deal = 10.0
	f.team[3].sums.deal = 999.0
	f._give(w, "poison", 50.0, 5.0, u)
	u.hp = 0.0
	f.state = "wave"
	f._coming.clear()
	for i in 6:
		f.step()
	check(f.state == "finisher" and f.hero == f.team[3], "poison of a fallen Axie: the hardest hitter should finish the boss")
	f.close()

## One foe, put on every place in turn: who fights near strikes it only right in front, who shoots reaches it anywhere down the island.
func _reach() -> void:
	var r := Roster.rules()
	for key: String in r.skills:
		if not r.skills[key].has("hit"):
			continue
		for near in [true, false]:
			var f := Fight.new(r, [{id = "a", cls = "beast" if near else "bird", skills = [key]}], 5)
			var u := f.team[0]
			check(u.near == near, "the kind of the class")
			for lane in 3:
				for deep: float in [1.0, 2.5, 5.0]:
					var foe := f._spawn("slime", lane)
					foe.deep = deep
					var could: bool = not f._targets(u, u.rules[0]).is_empty()
					check(could == (lane == 0 and deep == 1.0 if near else true), "%s, %s: a foe on lane %d, %.1f deep is %s" % [key, "near" if near else "far", lane, deep, "struck" if could else "out of reach"])
					f.foes.clear()
			f.close()

## Three stars: the boss is down, few fell, it did not take long. Each is lost by one too many and by nothing else, and a lost battle has none.
func _stars() -> void:
	var f := Roster.fight(["1353", "8859041", "3257377", "8288762", "12182175"], 1)
	var r: Dictionary = Roster.rules().stars
	var got := func() -> Array: return f.stars().map(func(s: Dictionary) -> bool: return s.got)
	check(got.call() == [false, false, false], "stars before the battle is won")
	f.state = "won"
	f.t = float(r.time)
	f.team[1].sums.down = int(r.down)
	check(got.call() == [true, true, true], "right on both limits should still be three stars")
	f.team[4].sums.down = 1
	check(got.call() == [true, false, true], "one more fall costs the second star only")
	f.team[4].sums.down = 0
	f.t = float(r.time) + 1.0
	check(got.call() == [true, true, false], "a second too long costs the third star only")
	f.t = 1.0
	f.state = "lost"
	check(got.call() == [false, false, false], "a lost battle gives stars")
	f.close()
