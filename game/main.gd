class_name Battle extends Node2D
## The whole game on one island: pick a team, watch it fight, see how it went. The core (Fight) decides; this reads
## its events and tells the stage, the cards and the column what to show.

signal over(won: bool)

const FIRST: Array[String] = ["3257377", "1353", "8859041", "9427661", "12182175"]

var stage := Stage.new()
var hud := CanvasLayer.new()
var panel := TeamPanel.new()
var top := TopBar.new()
var pick: Pick
var fight: Fight
var result: Result
var cine: Finisher
var curtain := Curtain.new()
var team: Array[String] = FIRST.duplicate()
var auto := true             # tests and films drive tick() themselves
var next_seed := 0           # tests choose it; 0 = a new one every time
var rate := 1.0              # the player's speed
var _map := {}               # Fight.Body.id -> Stage.Unit
var _from := 0.0             # the stage's clock when the battle began
var _come := 1.0             # 0 what stands round the island is out of sight .. 1 in its place
var _buttons := {}
var _halo := Node2D.new()

func _ready() -> void:
	add_child(Sound.new())
	add_child(ReelStore.new())
	add_child(stage)
	add_child(hud)
	add_child(curtain)
	hud.add_child(top)
	hud.add_child(panel)
	stage.cast_started.connect(func(u: Stage.Unit, card: String, _s: float) -> void:
		var c := panel.card(u, card)
		if c: c.start())
	stage.cast_ended.connect(func(u: Stage.Unit, card: String) -> void:
		var c := panel.card(u, card)
		if c: c.stop())
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_halo.material = light
	stage.arena.flat.add_child(_halo)
	_halo.draw.connect(_draw_halo)
	_button("turn", "view", turn)
	_button("flash", "flash", calm)
	_button("sound", "sound", quieter)
	_button("speed", "speed1", faster)
	_button("leave", "leave", leave)
	get_viewport().size_changed.connect(_arrange)
	choose()
	if auto:
		go(func() -> void: pass, true)

func _button(key: String, thing: String, what: Callable) -> void:
	var b := InkButton.bowl(thing)
	b.pressed.connect(what)
	hud.add_child(b)
	_buttons[key] = b

func _arrange() -> void:
	var s := get_viewport_rect().size
	stage.centre = Vector2((s.x - TeamPanel.WIDE) / 2.0, s.y * 0.55)
	panel.size = s
	panel.arrange(s)
	top.size = Vector2(s.x - TeamPanel.WIDE - 10, s.y)
	_buttons.turn.say(Words.t("turn"))
	_buttons.flash.say(Words.t("flash.soft" if stage.calm else "flash.full"), 19, "calm" if stage.calm else "flash")
	_buttons.sound.say(Words.t("sound.off" if Sound.silent else "sound.on"), 19, "sound_none" if Sound.silent else "sound")
	_buttons.speed.say(Words.t("speed", {n = int(rate)}), 19, "speed" if rate > 1.0 else "speed1")
	_buttons.leave.say(Words.t("leave"))
	_buttons.speed.visible = fight != null
	_buttons.leave.visible = fight != null
	if result:
		result.size = s
	if result or cine:
		_hide_hud(1.0)
	else:
		_slide()

## 0 shown, 1 the column gone to the right, the buttons below, the bar above.
func _hide_hud(k: float) -> void:
	panel.position.x = k * (TeamPanel.WIDE + 60.0)
	top.high = k
	var s := get_viewport_rect().size
	var x := 24.0 if fight else s.x - TeamPanel.WIDE - 44.0
	for key in ["turn", "flash", "sound", "speed", "leave"]:
		var b: InkButton = _buttons[key]
		if fight:
			b.position = Vector2(x, s.y - 68 + k * 90.0)
			x += b.size.x + 24.0
		elif b.visible:
			x -= b.size.x + 20.0
			b.position = Vector2(x, s.y - 68 + k * 90.0)

## To the next picture through the curtain; what stands round the island then slides in. The functions it calls also work at once.
func go(where: Callable, shut := false) -> void:
	var signs: Array[String] = []
	for id in team:
		if id != "":
			signs.append(Roster.cls(id))
	if curtain.busy() or team.has("") and where == start:
		return
	curtain.through(signs, func() -> void:
		where.call()
		_come = 0.0
		_slide(), shut)

func _slide() -> void:
	var k := 1.0 - pow(1.0 - _come, 3.0)
	if pick:
		pick.come = k
		pick.arrange(get_viewport_rect().size)
	panel.slide(_come)
	_hide_hud(1.0 - k)

# ---- picking

func choose() -> void:
	_clear()
	panel.visible = false
	top.visible = false
	pick = Pick.new()
	hud.add_child(pick)
	hud.move_child(pick, 0)
	pick.setup(stage, team)
	pick.changed.connect(_stand_team)
	pick.started.connect(go.bind(start))
	_stand_team()
	_arrange()
	for f: String in Roster.rules().foes:
		RigData.want(f)

func _clear() -> void:
	if cine:
		cine.queue_free()
		cine = null
	if result:
		result.queue_free()
		result = null
	if pick:
		pick.leave()
		pick = null
	stage.reset()
	panel.clear()
	if fight:
		fight.close()
	fight = null
	top.boss = null
	top.wave = -1
	_map.clear()

## The team on its lanes and the wave being looked at, as they are now in the picker.
func _stand_team() -> void:
	team = pick.team.duplicate()
	for u: Stage.Unit in stage.units.duplicate():
		if u.foe or team[int(u.lane)] != u.id:
			stage.remove(u)
	for i in team.size():
		if team[i] != "" and not stage.units.any(func(u: Stage.Unit) -> bool: return not u.foe and int(u.lane) == i):
			var u := stage.add(team[i], Roster.cls(team[i]), i, 0)
			u.hidden = true
			u.rig.play("activity/entrance", false)
			stage.want(Roster.hand(u.id).map(Roster.skill) + [u.cls + "-ult"])
	for f in pick.foes():
		var u := stage.add(f[0], Roster.rules().foes[f[0]].cls, f[1], 5.2 + f[2] * 1.5 if f[0] != "werewolf" else 5.0, true)
		u.boss = Roster.rules().foes[f[0]].get("boss", false)
		u.hidden = true
	_arrange()

# ---- fighting

func start() -> void:
	if team.has(""):
		return
	var who := team.duplicate()
	_clear()
	fight = Roster.fight(who, next_seed if next_seed else randi() % 1000000 + 1)
	_from = stage.clock
	var units: Array[Stage.Unit] = []
	for b in fight.team:
		units.append(_add(b))
	panel.setup(units)
	panel.visible = true
	top.visible = true
	_arrange()

func _add(b: Fight.Body) -> Stage.Unit:
	var u := stage.add(b.key, b.cls, b.lane, b.deep, b.foe)
	u.body = b
	u.boss = b.boss
	u.hidden = b.boss
	_map[b.id] = u
	return u

func leave() -> void:
	if fight and cine == null:
		go(choose)

func turn() -> void:
	if not stage.turning() and cine == null and not curtain.busy():
		stage.turn_camera(0.0 if stage.arena.turn > 0.5 else 1.0)

func calm() -> void:
	stage.calm = not stage.calm
	_arrange()

func quieter() -> void:
	Sound.hush()
	_arrange()

func faster() -> void:
	rate = 1.0 if rate > 1.0 else 2.0
	_arrange()

func tick(dt: float) -> void:
	Ahead.step()
	Sound.rate = rate if fight and cine == null and result == null else 1.0
	curtain.tick(dt)
	if curtain.shut():      # nothing begins before it can be seen
		_from += dt * rate
	elif _come < 1.0:
		if _come == 0.0:
			stage.glide(1.14, 2.4)
		_come = minf(1.0, _come + dt / 1.2)
		_slide()
	if cine:
		cine.tick(dt)
	stage.tick(dt * (rate if fight and cine == null and result == null else 1.0))
	if fight:
		while fight.state in ["rest", "wave"] and fight.t < stage.clock - _from:
			fight.step()
			_tell()
		if cine == null:
			_follow()
		panel.tick(dt)
		top.turn = stage.arena.turn
		top.tick(dt)
	if pick:
		pick.tick(dt)
	if result:
		result.tick(dt)
	_halo.queue_redraw()

## Bodies move ten times a second; what is seen glides between two of those moments.
func _follow() -> void:
	var k := clampf((stage.clock - _from - fight.t) / Fight.DT + 1.0, 0.0, 1.0)
	for u in stage.units:
		if u.body and u.dying < 0.0:
			u.lane = lerpf(u.body.was.x, u.body.lane, k)
			u.deep = lerpf(u.body.was.y, u.body.deep, k)
			u.walking = u.body.moving
			u.hp = u.body.hp / u.body.top

func _tell() -> void:
	var list := fight.events.duplicate()
	fight.events.clear()
	for e in list:
		var u: Stage.Unit = _map.get(e.who.id) if e.has("who") else null
		match e.kind:
			"wave":
				top.wave = e.n
				Sound.play("warning" if e.boss else "wave")
				if e.boss:
					stage.await_boss()
					top.announce(Words.t("boss.warning"), Look.BAD, 2.2, "boss")
				else:
					top.announce(Words.t("wave", {n = e.n + 1}))
			"clear":
				Sound.play("clear")
				stage.sweep()
				top.announce(Words.t("clear", {n = e.n + 1}), Look.GOLD, 1.3)
			"spawn":
				u = _add(e.who)
				stage.arrive(u)
				if u.boss:
					top.boss = u
			"cast":
				var to: Array[Stage.Unit] = []
				for b: Fight.Body in e.to:
					if _map.has(b.id) and not _map[b.id].gone:
						to.append(_map[b.id])
				var shown: Dictionary = e.duplicate()
				shown.to = to
				if u.foe:
					stage.act(u, shown, _move(e.who, e.name))
				else:
					stage.cast(u, Roster.hand(u.id)[e.card] if e.has("card") else "", shown, Fight._fit(Roster.rules().ults[u.cls], e.who.near) if e.has("ult") else Roster.rules().skills[e.name])
			"hit":
				if u and not u.gone:
					stage.struck(u, _map.get(e.by.id) if e.by else null, e.much, e)
			"heal":
				stage.healed(u, e.much)
			"state":
				if e.what in ["shield", "boost"] and e.time < 100.0:
					stage.aided(u, e.by.cls, e.what, e.time)
			"rage":
				Sound.play("rage")
				top.announce(Words.t("rage"), Look.BAD, 1.2, "boss")
				stage.pulse(0.8)
				stage.tinge(u, Color(1.0, 0.72, 0.72))
			"die":
				if not (u.boss and cine):
					stage.fall(u)
			"rise":
				stage.rise(u)
			"finisher":
				_last_blow(u)
			"lost":
				stage.later(1.6, _end)

func _move(b: Fight.Body, name: String) -> Dictionary:
	for m in b.rules:
		if m.name == name:
			return m
	return {}

func _last_blow(hero: Stage.Unit) -> void:
	_follow()
	stage.settle()
	if ReelStore.path(hero.cls + "-fin") == "":      # a slow connection: the boss simply falls
		fight.finish()
		_tell()
		stage.remove(top.boss)
		_end()
		return
	cine = Finisher.new()
	add_child(cine)
	cine.blown.connect(func() -> void:
		fight.finish()
		_tell())
	cine.done.connect(func() -> void:
		cine = null
		stage.remove(top.boss)
		_end())
	cine.start(stage, _hide_hud, hero, top.boss)

func _end() -> void:
	if fight == null or result:
		return
	var won := fight.state == "won"
	for u in stage.units:
		if won and not u.foe and not u.down:
			u.rig.play("activity/victory-pose-back-flip", true)
	if not won:
		Sound.play("lost")
	_hide_hud(1.0)
	stage.bars.visible = false
	result = Result.make(fight)
	result.again.connect(go.bind(start))
	result.change.connect(go.bind(choose))
	result.struck.connect(func(n: int) -> void: stage.pulse(0.3 if n < 3 else 0.5))
	hud.add_child(result)
	result.size = get_viewport_rect().size
	result.tick(0.0)
	over.emit(won)

func _draw_halo() -> void:
	if fight == null or cine or result:
		return
	for b in fight.team:
		if b.alive() and b.fury >= 1.0:
			var at := stage.arena.at(b.lane, 0)
			_halo.draw_set_transform(at, 0.0, Vector2(1.0, 0.636))
			for i in 3:
				_halo.draw_arc(Vector2.ZERO, 56.0 + i * 5.0 + 4.0 * sin(stage.clock * 6.0 - i), 0.0, TAU, 48, Color(Look.GOLD, 0.55 - 0.16 * i), 9.0 - i * 2.5, true)
			_halo.draw_set_transform(Vector2.ZERO)

func _process(dt: float) -> void:
	if auto:
		tick(minf(dt, 0.05))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_R: turn()
			KEY_S: faster()
			KEY_ENTER, KEY_KP_ENTER:
				if pick: go(start)
			KEY_ESCAPE:
				if cine: cine.skip()
