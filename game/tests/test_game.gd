extends SceneTree
## The game as a player meets it: real clicks in the picker, a whole battle with the camera turning, the last scene, the result, and round again.

var bad := 0
var g: Battle

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("WRONG ", what)

func run(seconds: float, step := 1.0 / 30.0) -> void:
	for i in int(seconds / step):
		g.tick(step)

## Until the curtain has opened again.
func through(what: String) -> void:
	check(g.curtain.busy(), "no curtain " + what)
	for i in 400:
		if not g.curtain.busy():
			return
		g.tick(1.0 / 30.0)
	check(false, "the curtain stays shut " + what)

func mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e, true)

func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	root.push_input(e, true)

func click(at: Vector2) -> void:
	move(at)
	mouse(at, true)
	mouse(at, false)

func drag(from: Vector2, to: Vector2) -> void:
	move(from)
	mouse(from, true)
	move(from.lerp(to, 0.5))
	move(to)
	mouse(to, false)

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e, true)

func tile(id: String) -> Vector2:
	return g.pick._tiles[id].global_position + Pick.TILE / 2.0

func lane(i: int) -> Vector2:
	return g.stage.get_global_transform() * (g.stage.arena.at(i, 0) + Vector2(0, -44))

func middle(b: Control) -> Vector2:
	return b.global_position + b.size / 2.0

func nodes() -> int:
	return root.get_child(0).find_children("*", "", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()

func leftovers() -> int:
	return g.stage._fx.size() + g.stage._plan.size() + g.stage.over.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	root.size = Vector2i(1600, 900)
	g = load("res://main.tscn").instantiate()
	g.auto = false
	g.next_seed = 12
	root.add_child(g)
	await process_frame
	var which := OS.get_cmdline_user_args()
	if which.is_empty() or "pick" in which:
		await _picker()
	if which.is_empty() or "battle" in which:
		await _battle()
	if which.is_empty() or "scenes" in which:
		await _scenes()
	print("game: %s" % " ".join(which if which else PackedStringArray(["pick", "battle", "scenes"])))
	g.free()
	for i in 6:      # sounds still playing are let go
		OS.delay_msec(30)
		await process_frame
	quit(1 if bad else 0)

func _picker() -> void:
	run(0.5)
	check(g.pick != null and g.pick.missing() == 0, "it opens with a full team")
	var until := Time.get_ticks_msec() + 20000
	while Ahead.left() > 0 and Time.get_ticks_msec() < until:
		g.tick(0.0)
	check(Ahead.left() == 0, "%d things are never unpacked" % Ahead.left())
	for f: String in Roster.rules().foes:
		check(RigData._all.has(f), "%s is unpacked only when it appears" % f)
	for id in g.team:
		for c: String in Roster.hand(id).map(Roster.skill) + [Roster.cls(id) + "-ult"]:
			check(Fx._pics.has(c), "%s is unpacked only when it is needed" % c)
	var t := g.team.duplicate()
	check(t.size() == 5 and t.all(func(id: String) -> bool: return t.count(id) == 1), "five different Axies")
	click(tile(t[1]))
	check(g.team[1] == "" and g.pick.missing() == 1, "a click on a picked Axie sends it away")
	click(middle(g.pick._start))
	check(g.fight == null, "a battle began with four")
	click(tile("8288762"))
	check(g.team[1] == "8288762", "a click puts an Axie on the empty lane")
	check(g.pick.shown == "8288762" and g.pick._cards.size() == 4 and g.pick._cards[0].card == Roster.hand("8288762")[0], "its cards are shown")
	click(tile("223743"))
	check(not g.team.has("223743"), "a sixth Axie squeezed in")
	drag(lane(0), lane(3))
	check(g.team[0] == t[3] and g.team[3] == t[0], "dragging onto a taken lane swaps the two")
	drag(tile("223743"), lane(2))
	check(g.team[2] == "223743" and not g.team.has(t[2]), "dragging from the shelf replaces")
	drag(lane(4), middle(g.pick._board))
	check(g.team[4] == "" , "dragging to the shelf takes it off")
	click(tile("196553"))
	for i in 5:
		check(g.stage.units.filter(func(u: Stage.Unit) -> bool: return not u.foe and int(u.lane) == i and u.id == g.team[i]).size() == 1, "lane %d does not show its Axie" % i)
	for w in 5:
		click(middle(g.pick._waves[w]))
		check(g.pick.wave == w and g.stage.units.filter(func(u: Stage.Unit) -> bool: return u.foe).size() == Roster.rules().waves[w].foes.size(), "wave %d is not shown" % (w + 1))
		run(0.4)
	var words := g.pick._start.text
	click(middle(g.pick._lang))
	check(g.pick._start.text != words, "the language does not change")
	click(middle(g.pick._lang))
	for i in 2:
		click(middle(g._buttons.sound))
		check(Sound.silent == (i == 0) and AudioServer.is_bus_mute(0) == (i == 0), "the button does not silence the game")
	click(middle(g._buttons.turn))
	run(1.5)
	check(g.stage.arena.turn == 1.0, "the view does not turn in the picker")
	drag(lane(0), lane(1))
	check(g.team[1] == t[3], "lanes cannot be changed from the other side")
	g._clear()
	g.team = Battle.FIRST.duplicate()
	g.choose()

func _battle() -> void:
	var calm := -1
	for round_ in 2:
		run(0.4)
		click(middle(g.pick._start))
		click(middle(g.pick._start))
		check(g.fight == null, "the picture changes before the curtain is shut")
		through("before the battle")
		check(g.fight != null and g.pick == null and g.panel.rows.size() == 5, "the battle does not begin")
		check(g.fight.t < 1.3 * g.rate, "%.1f s of the battle went by unseen" % g.fight.t)
		if g.fight == null:
			return
		if round_ == 0:
			click(middle(g._buttons.speed))
			check(g.rate == 2.0, "it does not speed up")
		var f := g.fight
		var ticks := 0
		var rose := 0
		while f.state in ["rest", "wave"] and ticks < 20000:
			g.tick(1.0 / 40.0)
			ticks += 1
			if ticks % 700 == 0:
				click(middle(g._buttons.turn))
			for i in 5:
				var row := g.panel.rows[i]
				for c in row.cards:
					if c.cast == 1.0:
						rose += 1
			for u in g.stage.units:
				if u.body and u.dying < 0.0:
					check(absf(u.hp - u.body.hp / u.body.top) < 0.001, "health on screen differs from the battle")
					check(Vector2(u.lane, u.deep).distance_to(Vector2(u.body.lane, u.body.deep)) < 0.2, u.id + " is shown somewhere else")
		check(rose > 500, "cards hardly ever rise")
		check(f.ults > 5, "only %d ultimates came by themselves" % f.ults)
		check(f.state == "finisher" and g.cine != null and g.cine.hero.id == f.hero.key, "the last blow does not open its scene")
		var same := Roster.fight(g.team, 12)
		while same.state in ["rest", "wave"]:
			same.step()
		check(same.digest == f.digest, "the screen changed the battle: turning, speed or drawing reached the core")
		same.close()
		for s: String in ["wave", "clear", "warning", "boss-land", "hit", "crit", "hurt", "die", "swing", "freeze", "poison", "shield", "heal", "cut-in"] + g.team.map(func(id: String) -> String: return Roster.cls(id) + "-ult"):
			check(Sound.asked.has(s), "nobody hears " + s)
		if round_ == 1:
			run(1.0)
			key(KEY_ESCAPE)
			run(0.2)
			check(f.state == "won", "skipping the scene does not end the battle")
		run(9.6)
		check(g.cine == null and f.state == "won" and g.result != null, "no result after the scene")
		check(Sound.asked.has("hail") and Sound.asked.has("star-1"), "nobody hears the victory")
		check(not g.stage.units.any(func(u: Stage.Unit) -> bool: return u.foe), "a foe outlived the boss")
		run(2.0)
		check(leftovers() == 0, "%d things left behind by a battle" % leftovers())
		await process_frame
		click(middle(g.result._buttons[1]))
		through("on the way to the picker")
		check(g.pick != null and g.result == null and g.fight == null, "back to the picker")
		await process_frame
		run(1.0)
		await process_frame
		if calm < 0:
			calm = nodes()
		check(absi(nodes() - calm) <= 2, "nodes pile up: %d, then %d" % [calm, nodes()])
	# leaving in the middle, and losing
	click(middle(g.pick._start))
	run(9.0)
	click(middle(g._buttons.leave))
	through("when leaving")
	check(g.fight == null and g.pick != null, "one cannot leave a battle")
	check(leftovers() == 0, "a battle left early leaves things behind")
	g.start()
	run(6.0)
	for b in g.fight.team:
		g.fight._hurt(b, 99999.0, null, {})
	run(3.0)
	check(g.fight.state == "lost" and g.result != null, "a lost battle shows no result")
	check(Sound.asked.has("lost") and Sound.asked.has("down"), "nobody hears the defeat")
	click(middle(g.result._buttons[0]))
	through("before playing again")
	check(g.fight != null and g.result == null and g.fight.state in ["rest", "wave"] and g.fight.t < 1.3 * g.rate, "playing again does not start afresh")
	g.choose()
	run(0.5)

## The last scene for every class, played through and skipped, from both sides.
func _scenes() -> void:
	var team: Array[String] = ["3257377", "1353", "8859041", "9427661", "12182175"]
	for k in 6:
		if k == 5:
			team[0] = "8288762"
		g.team = team.duplicate()
		g._clear()
		g.start()
		run(0.3)
		if k % 2:
			g.turn()
		run(1.0)
		var f := g.fight
		f.state = "wave"
		f._coming.clear()
		f._spawn("werewolf", 2)
		f._spawn("slime", 1)
		g._tell()
		run(1.4)
		var hero := f.team[k % 5]
		f._hurt(f.boss, 999999.0, hero, {})
		g._tell()
		check(g.cine != null and g.cine.hero.id == hero.key, "%s: no scene" % hero.cls)
		check(not g.stage._fx.any(func(f: Fx) -> bool: return f.has_meta("part") or f.has_meta("way")), "%s: another Axie's skill hangs in the scene" % hero.cls)
		run(0.5)
		check(g.stage.pace == 0.0 and g.panel.position.x > TeamPanel.WIDE, "%s: the battle does not hold its breath" % hero.cls)
		check(f.state == "finisher", "%s: the boss fell before it was hit" % hero.cls)
		run(0.7)
		check(g.stage._fx.is_empty(), "%s: %d effects of the battle go on in the scene" % [hero.cls, g.stage._fx.size()])
		if k == 3:
			g.cine.skip()
			run(0.2)
		else:
			run(5.9)
		check(f.state == "won" and not g._map[f.boss.id].rig.visible, "%s: the boss still stands" % hero.cls)
		run(3.6)
		check(g.result != null and g.cine == null and g.stage.pace == 1.0, "%s: the scene does not end" % hero.cls)
		run(2.0)
		check(leftovers() == 0, "%s: the scene leaves %d things behind" % [hero.cls, leftovers()])
	g.choose()
