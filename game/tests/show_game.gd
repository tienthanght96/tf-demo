extends SceneTree
## Plays the game by itself, for a film or for pictures of chosen moments.
##   film:     bash tools/gl.sh 300 --fullscreen --write-movie /tmp/a.avi --fixed-fps 30 -s res://tests/show_game.gd -- seed=3 cut=pick:0-4,0-20,fin:-2-12
##             with sound; whole passages only: a cut in the middle of the music is heard
##   pictures: bash tools/gl.sh 60 --fullscreen -s res://tests/show_game.gd -- out=<folder> seed=3 pick:1 5.5 fin:0.4 end:2
## A moment is "pick:s" in the picker, "s" in the battle, "fin:s" from the last blow, "end:s" from the result board, "wN:s" from wave N.
## Options: after=<s> (back to the picker so long after the result)  team=a,b,c,d,e  lang=vi  turn=<s> (turns the camera then)  look=<wave shown in the picker>

var game: Battle
var opt := {seed = "3", lang = "vi"}
var stops: Array[String] = []
var clock := 0.0
var marks := {}            # name -> when it began, on `clock`
var turns: Array[float] = []
var shot := 0
var wait := 0
var film: Array = []       # [name, from, to]
var _ends := 0.0
var _on := false           # inside a passage of the film
var _back := false         # the film came back to the picker and stays there

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			stops.append(a)
	for t in String(opt.get("turn", "")).split(",", false):
		turns.append(float(t))
	for c in String(opt.get("cut", "")).split(",", false):
		var name := c.get_slice(":", 0) if c.contains(":") else "go"
		var span := c.get_slice(":", 1) if c.contains(":") else c
		var dash := span.find("-", 1)
		film.append([name, float(span.left(dash)), float(span.substr(dash + 1))])
	seed(4)
	Words.use(opt.lang)
	game = load("res://main.tscn").instantiate()
	game.auto = false
	game.next_seed = int(opt.seed)
	if opt.has("team"):
		game.team.assign(String(opt.team).split(","))
	root.add_child(game)
	game.stage.set_meta("steady", true)
	marks.pick = 0.0

func _ready_at(name: String, at: float) -> bool:
	if name == "fin" and at < 0.0:      # before the last blow: by the battle's own clock, which stands still when a hit freezes the picture
		return game.fight != null and game.fight.t >= _last_blow_at() + at
	return marks.has(name) and clock >= float(marks[name]) + at

func _next() -> Array:
	var s := stops[0]
	return [s.get_slice(":", 0), float(s.get_slice(":", 1))] if s.contains(":") else ["go", float(s)]

func _process(dt: float) -> bool:
	if not film.is_empty():
		return _film(dt)
	if wait > 0:
		wait -= 1
		if wait == 0:
			shot += 1
			root.get_texture().get_image().save_webp("%s/%02d.webp" % [opt.out, shot], true, 0.9)
			stops.pop_front()
			if stops.is_empty():
				print("GL DONE")
		return stops.is_empty()
	var n := _next()
	var began := Time.get_ticks_msec()
	while not _ready_at(n[0], n[1]):
		_run(1.0 / 60.0)
		if clock > 900.0:
			print("never reached ", stops[0])
			return true
		if Time.get_ticks_msec() - began > 400:
			return false
	wait = 3
	return false

## Runs unseen to the start of a cut, then lets the frames through.
func _film(dt: float) -> bool:
	var c: Array = film[0]
	Sound.deaf = true
	while not _on and not _ready_at(c[0], c[1]):
		_run(1.0 / 60.0)
	_on = true
	Sound.deaf = false
	_run(dt)
	if _ready_at(c[0], c[2]):
		film.pop_front()
		_on = false
	return film.is_empty()

## Plays the same battle unseen to learn when it ends.
func _last_blow_at() -> float:
	if _ends > 0.0:
		return _ends
	var f := Roster.fight(game.team, int(opt.seed))
	while f.state in ["rest", "wave"]:
		f.step()
	_ends = f.t
	f.close()
	return _ends

func _run(dt: float) -> void:
	clock += dt
	if game.pick and opt.has("look") and game.pick.wave != int(opt.look):
		game.pick._look(int(opt.look))
	var leave_at := 0.0
	for c in film:
		if c[0] == "pick":
			leave_at = c[2]
	for s in stops:
		if s.begins_with("pick:"):
			leave_at = INF
	if game.pick and not _back and clock > leave_at + 0.05:
		if film.is_empty():
			game.start()
		else:      # a film goes the way a player goes
			game.go(game.start)
	if game.fight and not game.curtain.shut() and not marks.has("go"):
		marks.go = clock
	if game.fight:
		if game.top.wave >= 0 and not marks.has("w%d" % (game.top.wave + 1)):
			marks["w%d" % (game.top.wave + 1)] = clock
		if game.cine and not marks.has("fin"):
			marks.fin = clock
		if game.result and not marks.has("end"):
			marks.end = clock
		if marks.has("end") and opt.has("after") and clock - marks.end > float(opt.after):
			opt.erase("after")
			_back = true
			game.go(game.choose)
		if not turns.is_empty() and marks.has("go") and clock - marks.go > turns[0]:
			game.turn()
			turns.pop_front()
	game.tick(dt)
