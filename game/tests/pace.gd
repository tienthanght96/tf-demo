extends SceneTree
## How long a frame of the battle takes: bash tools/gl.sh 60 --fullscreen --disable-vsync -s res://tests/pace.gd
## Prints milliseconds of script (the game's own tick) and the whole frame, over a battle played at double speed.

var game: Battle
var ticks: Array[float] = []
var frames: Array[float] = []
var last := 0
var worst := []
var seen := 0
var parts := {battle = [], scene = [], stars = []}      # frame times: fighting, the last scene, the sheet with the stars

func _init() -> void:
	game = load("res://main.tscn").instantiate()
	game.auto = false
	game.next_seed = 3
	root.add_child(game)

func _process(_dt: float) -> bool:
	var now := Time.get_ticks_usec()
	if last and game.fight:
		frames.append((now - last) / 1000.0)
		parts["stars" if game.result else ("scene" if game.cine else "battle")].append(frames[-1])
	last = now
	if game.pick:      # a player looks at the picker for a while; here, one second
		seen += 1
		if seen > 60:
			game.start()
		else:
			game.tick(1.0 / 60.0)
			return false
	var wave := game.fight.wave
	game.tick(1.0 / 30.0)
	var took := (Time.get_ticks_usec() - now) / 1000.0
	ticks.append(took)
	worst.append([took, game.fight.t, wave, game.cine != null])
	if game.result == null or game.result._time < 5.0:
		return false
	for k: String in parts:
		var a: Array = parts[k]
		a.sort()
		if a.size():
			print("%s: frame ms median %.2f, 99%% %.2f, worst %.2f over %d frames" % [k, a[a.size() / 2], a[int(a.size() * 0.99)], a[-1], a.size()])
	ticks.sort()
	frames.sort()
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("script ms: median %.2f, 99%% %.2f, worst %.2f; frame ms: median %.2f, 99%% %.2f, worst %.2f over %d frames" % [ticks[ticks.size() / 2], ticks[int(ticks.size() * 0.99)], ticks[-1], frames[frames.size() / 2], frames[int(frames.size() * 0.99)], frames[-1], frames.size()])
	print("slowest: ", worst.slice(0, 6).map(func(w: Array) -> String: return "%.1f ms at %.1f s of wave %d%s" % [w[0], w[1], w[2] + 1, " in the last scene" if w[3] else ""]))
	game.fight.close()
	return true
