extends SceneTree
## Plays many battles without a picture. tools/balance.mjs runs several of these at once and adds them up.
##   godot --headless --path game -s res://tests/balance.gd -- <first seed> <battles> <way>...   way: random, counter, against

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var all := {}
	for way in a.slice(2):
		all[way] = play(int(a[0]), int(a[1]), way)
	print("RESULT ", JSON.stringify(all))
	quit()

func play(first: int, many: int, order: String) -> Array:
	var ids := Roster.ids()
	var out := []
	for n in many:
		var rng := RandomNumberGenerator.new()
		rng.seed = first + n
		var team := pick(ids, rng, order)
		var f := Roster.fight(team, first + n)
		var marks := []
		var low := 1.0
		while f.state not in ["won", "lost"] and f.t < 900.0:
			f.step()
			if f.state == "finisher":
				f.finish()
			for e in f.events:
				if e.kind == "wave":
					marks.append(snappedf(e.t, 0.1))
			f.events.clear()
			if f.state == "wave":
				low = minf(low, f.team.reduce(func(m: float, b: Fight.Body) -> float: return m + maxf(b.hp, 0.0) / b.top, 0.0) / 5.0)
		out.append({team = team, won = f.state == "won", t = snappedf(f.t, 0.1), marks = marks, wave = f.wave, low = snappedf(low, 0.01), hero = f.hero.key if f.hero else "", stars = f.stars().map(func(s: Dictionary) -> int: return int(s.got)), falls = f.stars()[1].much, ults = f.ults,
			boss = snappedf(f.boss.hp / f.boss.top, 0.01) if f.boss else 1.0,
			sums = f.team.map(func(b: Fight.Body) -> Array: return [roundi(b.sums.deal), roundi(b.sums.heal), roundi(b.sums.shield), roundi(b.sums.take), b.sums.down])})
	return out

## Five different Axies. counter: each stands where its class beats what comes down the lane; against: where it loses.
func pick(ids: Array[String], rng: RandomNumberGenerator, order: String) -> Array:
	var bag := ids.duplicate()
	for i in range(bag.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var k: String = bag[i]
		bag[i] = bag[j]
		bag[j] = k
	if order == "random":
		return bag.slice(0, 5)
	var group: Dictionary = Roster.rules().counter.group
	var want := [0, 2, 1, 2, 0]                   # lanes hold aquatic, plant, beast, plant, aquatic foes
	if order == "against":
		want = [2, 1, 0, 1, 2]
	return want.map(func(g: int) -> String:
		var i := bag.find_custom(func(id: String) -> bool: return int(group[Roster.cls(id)]) == g)
		return bag.pop_at(i))
