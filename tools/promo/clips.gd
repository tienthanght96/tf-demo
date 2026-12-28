extends SceneTree
## One passage of real play for the promo film: tools/promo.sh clips <name> runs this once per passage, side by side.
## What leads up to a passage is played unseen inside the first frame; the film then begins at once.

const FIVE: Array[String] = ["3257377", "1353", "8859041", "9427661", "12182175"]
const HAND := ["..XX........", ".XooX.......", ".XooX.......", ".XooX.......", ".XooXXX.....", ".XooXooXXX..", ".XooXooXooXX", "XXooXooXooXoX", "XoXooooooooX.", "XooXoooooooX.", ".XoooooooooX.", "..XooooooooX.", "..XoooooooX..", "...XooooooX..", "...XXXXXXXX.."]

var game: Battle
var name_ := ""
var t := -1.0
var long := 5.0
var hand: Sprite2D
var plan: Array = []       # [when, what] in order
var at := Vector2(700, 760)
var way: Array = []        # [from, to, start, seconds]
var down := false

func _init() -> void:
	name_ = OS.get_cmdline_user_args()[0]
	seed(4)
	Words.use("en")
	game = load("res://main.tscn").instantiate()
	game.auto = false
	game.next_seed = 3
	if name_.begins_with("ult-") or name_.begins_with("fin-"):
		game.team = _team_with(name_.get_slice("-", 1))
	root.add_child(game)

func _team_with(cls: String) -> Array[String]:
	var team := FIVE.duplicate()
	if cls == "bird":
		team[2] = "8288762"
	return team

func _process(dt: float) -> bool:
	if t < 0.0:
		Sound.deaf = true
		call("_to_" + name_.get_slice("-", 0))
		Sound.deaf = false
		t = 0.0
	t += dt
	while not plan.is_empty() and t >= plan[0][0]:
		(plan.pop_front()[1] as Callable).call()
	_point()
	game.tick(dt)
	return t >= long

func run(seconds: float) -> void:
	for i in int(seconds * 60.0):
		game.tick(1.0 / 60.0)

func until(ok: Callable) -> void:
	for i in 60 * 400:
		if ok.call():
			return
		game.tick(1.0 / 60.0)
	push_error("SCRIPT ERROR: never came to " + name_)

func fight_to(seconds: float) -> void:
	game.start()
	game._come = 1.0
	game._slide()
	until(func() -> bool: return game.fight.t >= seconds)

# ---- the passages

func _to_pick() -> void:
	long = 10.4
	run(0.5)
	for id in FIVE:
		game.pick.toggle(id)
	run(1.0)
	hand = Sprite2D.new()
	hand.texture = _picture()
	hand.centered = false
	hand.offset = Vector2(-2.5, 0)
	hand.scale = Vector2(4, 4)
	hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var top := CanvasLayer.new()
	top.layer = 100
	root.add_child(top)
	top.add_child(hand)
	var p := game.pick
	var tile := func(i: int) -> Vector2: return p._tiles[FIVE[i]].global_position + Pick.TILE / 2.0
	var lane := func(i: int) -> Vector2: return game.stage.get_global_transform() * (game.stage.arena.at(i, 0) + Vector2(0, -44))
	var middle := func(b: Control) -> Vector2: return b.global_position + b.size / 2.0
	_go(0.25, 0.5, tile.bind(0)); _tap(0.8)
	_go(0.95, 0.35, tile.bind(1)); _press(1.35, true); _go(1.4, 0.65, lane.bind(1)); _press(2.1, false)
	_go(2.25, 0.4, tile.bind(2)); _press(2.7, true); _go(2.75, 0.6, lane.bind(2)); _press(3.4, false)
	_go(3.5, 0.35, tile.bind(3)); _tap(3.9)
	_go(4.0, 0.28, tile.bind(4)); _tap(4.32)
	_go(4.6, 0.5, func() -> Vector2: return middle.call(p._waves[1])); _tap(5.15)
	_go(5.45, 0.2, func() -> Vector2: return middle.call(p._waves[3])); _tap(5.7)
	_go(6.0, 0.2, func() -> Vector2: return middle.call(p._waves[4])); _tap(6.25)
	_go(6.9, 0.55, func() -> Vector2: return middle.call(p._start)); _tap(7.5)
	plan.append([7.9, func() -> void: hand.visible = false])

func _to_battle() -> void:
	long = 15.0
	fight_to(2.0)

func _to_cards() -> void:
	long = 6.5
	fight_to(float(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 38.0)

func _to_status() -> void:
	long = 9.0
	game.start()
	until(func() -> bool: return game.fight.boss != null)
	run(3.0)

func _to_turn() -> void:
	long = 4.6
	fight_to(33.0)
	plan = [[0.7, game.turn], [2.9, game.turn]]

func _to_boss() -> void:
	long = 9.5
	var f := Roster.fight(game.team, 3)
	while f.boss == null and f.state in ["rest", "wave"]:
		f.step()
	var when := f.t
	f.close()
	fight_to(when - 5.4)

## The last blow as this battle really ended, the sheet with the stars, and the mist back to the picker.
func _to_end() -> void:
	long = 19.0
	var f := Roster.fight(game.team, 3)
	while f.state in ["rest", "wave"]:
		f.step()
	var when := f.t
	f.close()
	fight_to(when - 1.2)

## An ultimate of one class, played when its Axie has somebody in front and there is a crowd to see it.
func _to_ult() -> void:
	long = 3.0
	var cls := name_.get_slice("-", 1)
	game.start()
	game._come = 1.0
	game._slide()
	var who: Fight.Body
	for u in game.fight.team:
		if u.cls == cls:
			who = u
	until(func() -> bool:
		var f := game.fight
		for u in f.team:      # nobody else takes the moment
			u.fury = minf(u.fury, 0.5)
		if f.wave < 1 or who.busy > 0.0 or not who.alive() or f._stage > 0.0:
			return false
		return f._targets(who, f._fit(f.rules.ults[cls], who.near)).size() >= (1 if who.near else 5))
	who.fury = 1.0

## The last scene of one class.
func _to_fin() -> void:
	long = 8.0
	var cls := name_.get_slice("-", 1)
	game.start()
	run(1.3)
	var f := game.fight
	f.state = "wave"
	f._coming.clear()
	f._spawn("werewolf", 2)
	game._tell()
	run(1.4)
	for u in f.team:
		if u.cls == cls:
			f._hurt(f.boss, 999999.0, u, {})
	game._tell()

# ---- the hand

func _go(when: float, seconds: float, to: Callable) -> void:
	plan.append([when, func() -> void: way = [at, to.call(), t, seconds]])
func _press(when: float, on: bool) -> void:
	plan.append([when, func() -> void: _mouse(on)])
func _tap(when: float) -> void:
	_press(when, true)
	_press(when + 0.09, false)

func _mouse(on: bool) -> void:
	down = on
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	e.position = at
	e.global_position = at
	root.push_input(e, true)

func _point() -> void:
	if hand == null:
		return
	if not way.is_empty():
		var k := clampf((t - way[2]) / way[3], 0.0, 1.0)
		at = (way[0] as Vector2).lerp(way[1], k * k * (3.0 - 2.0 * k))
		var e := InputEventMouseMotion.new()
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		if k >= 1.0:
			way = []
	hand.position = (at / 4.0).round() * 4.0 + (Vector2(0, 4) if down else Vector2.ZERO)

func _picture() -> ImageTexture:
	var im := Image.create_empty(13, 15, false, Image.FORMAT_RGBA8)
	for y in HAND.size():
		for x in (HAND[y] as String).length():
			im.set_pixel(x, y, {"X": Color("1a1230"), "o": Color("fff6e0"), ".": Color(0, 0, 0, 0)}[HAND[y][x]])
	return ImageTexture.create_from_image(im)
