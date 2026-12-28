class_name Pick extends Control
## Choosing five Axies and their lanes, on the island itself. The shelf on the right holds everyone; a click picks, a drag places.
## It shows who comes down each lane, and whether the Axie standing there is strong or weak against them.

signal changed
signal started

const WIDE := TeamPanel.WIDE
const TILE := Vector2(88, 90)
const BOWL := Vector2(44, 47)

var stage: Stage
var team: Array[String] = []        # one per lane, "" for an empty lane
var wave := 0                       # the wave being looked at
var shown := ""                     # whose cards are on the board
var _tiles := {}                    # id -> Control
var _board := Control.new()
var _marks := Node2D.new()          # drawn over the island, in its space
var _start: InkButton
var _lang: InkButton
var _waves: Array[InkButton] = []
var _cards: Array[CardView] = []
var _held := ""                     # who is under the finger
var _from := -1                     # the lane it was taken from, -1 = the shelf
var _press := Vector2.ZERO
var _ghost: Rig
var _over := -1                     # the lane it would drop on
var come := 1.0                     # 0 the shelf and the buttons are out of sight .. 1 there
var _time := 0.0

func setup(on: Stage, who: Array[String]) -> void:
	stage = on
	team = who.duplicate()
	shown = team[0]
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	stage.add_child(_marks)
	_marks.draw.connect(_draw_marks)
	_marks.material = stage.plain
	var ids := Roster.ids()
	for i in ids.size():
		var t := Control.new()
		t.size = TILE
		t.position = Vector2(14 + (i % 4) * 93.5, 66 + (i / 4) * 97)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.draw.connect(_draw_tile.bind(t, ids[i]))
		_board.add_child(t)
		t.add_child(Look.face(ids[i], BOWL, 35.0, 0.15))
		var top := Control.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.draw.connect(_draw_tile_top.bind(top, ids[i]))
		t.add_child(top)
		_tiles[ids[i]] = t
	_start = _button(InkButton.plate("", "", true, 27), func() -> void:
		if missing() == 0:
			started.emit())
	_lang = _button(InkButton.bowl("tongue"), func() -> void:
		Words.next()
		_relabel())
	for i in Roster.rules().waves.size():
		var last: bool = Roster.rules().waves[i].get("boss", false)
		_waves.append(_button(InkButton.bowl("boss" if last else "", "" if last else str(i + 1)), _look.bind(i)))
	_relabel()
	_show(shown)

func _button(b: InkButton, what: Callable) -> InkButton:
	b.pressed.connect(what)
	add_child(b)
	return b

func _relabel() -> void:
	_lang.tooltip_text = Words.t("lang")
	arrange(size)
	queue_redraw()

func missing() -> int:
	return team.count("")

func arrange(area: Vector2) -> void:
	size = area
	_board.size = Vector2(WIDE, area.y)
	_board.position = Vector2(area.x - WIDE - 4 + (1.0 - come) * (WIDE + 90.0), 0)
	_start.say(Words.t("pick.start") if missing() == 0 else Words.t("pick.need", {n = missing()}), 27)
	_start.disabled = missing() > 0
	_start.size = Vector2(WIDE - 44, 62)
	_start.position = _board.position + Vector2(20, _board.size.y - 78)
	_lang.position = _board.position + Vector2(WIDE - _lang.size.x - 18, 10)
	var x := 26.0
	for b in _waves:
		b.position = Vector2(x, area.y - 66 + (1.0 - come) * 130.0)
		x += b.size.x + 14.0
	_marks.queue_redraw()
	_board.queue_redraw()
	queue_redraw()

func leave() -> void:
	_marks.queue_free()
	queue_free()

func _look(n: int) -> void:
	wave = n
	changed.emit()

## Foes of the wave on show, as [name, lane, order in the lane].
func foes() -> Array:
	var out := []
	var row := {}
	for f: Array in Roster.rules().waves[wave].foes:
		var n: int = row.get(f[1], 0)
		row[f[1]] = n + 1
		out.append([f[0], f[1], n])
	return out

## 1 this Axie is strong against what comes down the lane, -1 weak, 0 neither.
func edge(id: String, lane: int) -> int:
	var sum := 0.0
	var f := Roster.rules()
	for x: Array in foes():
		if int(x[1]) == lane or f.waves[wave].get("boss", false):
			var a := int(f.counter.group[Roster.cls(id)])
			var b := int(f.counter.group[f.foes[x[0]].cls])
			sum += 1.0 if (a + 1) % 3 == b else (-1.0 if (b + 1) % 3 == a else 0.0)
	return int(signf(sum))

func _show(id: String) -> void:
	shown = id
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var hand := Roster.hand(id)
	for i in 4:
		var c := CardView.make(hand[i])
		c.pivot_offset = Vector2.ZERO
		c.position = Vector2(16, _row(i) + 7)
		c.named = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_board.add_child(c)
		_cards.append(c)
	_board.queue_redraw()

## Where the row of a card begins.
func _row(i: int) -> float:
	return 404.0 + i * 100.0

func toggle(id: String) -> void:
	var at := team.find(id)
	Sound.play("away" if at >= 0 else "place" if team.has("") else "choose")
	if at >= 0:
		team[at] = ""
	elif team.has(""):
		team[team.find("")] = id
	_show(id)
	_changed()

## Puts an Axie on a lane; whoever stood there goes where it came from.
func place(id: String, lane: int) -> void:
	var from := team.find(id)
	if from >= 0:
		team[from] = team[lane]
	team[lane] = id
	Sound.play("place")
	_show(id)
	_changed()

func _changed() -> void:
	arrange(size)
	changed.emit()

func _lane_at(p: Vector2) -> int:
	var q := stage.get_global_transform().affine_inverse() * p
	var best := -1
	var least := 105.0
	for i in team.size():
		var d := (stage.arena.at(i, 0) + Vector2(0, -44)).distance_to(q)
		if d < least:
			least = d
			best = i
	return best

func _tile_at(p: Vector2) -> String:
	for id: String in _tiles:
		if Rect2(_tiles[id].global_position, TILE).has_point(p):
			return id
	return ""

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
			_held = _tile_at(e.position)
			_from = -1
			if _held == "" and not Rect2(_board.position, _board.size).has_point(e.position):
				_from = _lane_at(e.position)
				_held = team[_from] if _from >= 0 else ""
		elif _held != "":
			var id := _held
			var dragged := _ghost != null
			_drop()
			if dragged:
				var lane := _lane_at(e.position)
				if lane >= 0:
					place(id, lane)
				elif _from >= 0 and e.position.x > _board.position.x:
					toggle(id)
			elif _from < 0:
				toggle(id)
			else:
				Sound.play("choose")
				_show(id)
	elif e is InputEventMouseMotion:
		if _held != "" and _ghost == null and e.position.distance_to(_press) > 9.0:
			_ghost = Rig.make(_held)
			_ghost.scale = Vector2(Stage.AXIE, Stage.AXIE)
			_ghost.face(stage.arena.ahead())
			add_child(_ghost)
			_show(_held)
		if _ghost:
			_ghost.position = e.position + Vector2(0, 50)
			_over = _lane_at(e.position)
		elif _held == "":
			var id := _tile_at(e.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" or _lane_at(e.position) >= 0 else Control.CURSOR_ARROW

func _drop() -> void:
	if _ghost:
		_ghost.queue_free()
	_ghost = null
	_held = ""
	_over = -1

func tick(dt: float) -> void:
	_time += dt
	for id: String in _tiles:
		(_tiles[id].get_child(0) as Rig).tick(dt)
		_tiles[id].queue_redraw()
		_tiles[id].get_child(1).queue_redraw()
	if _ghost:
		_ghost.tick(dt)
	for i in _waves.size():
		_waves[i].lit = i == wave
	_marks.queue_redraw()

func _draw() -> void:
	Look.side(self, _board.position.x, size, 0.74)
	Look.text(self, Vector2(28, size.y - 92 + (1.0 - come) * 130.0), Words.t("pick.waves"), 18, Look.IVORY, "bold", -1, 5.0)

func _draw_board() -> void:
	Look.text(_board, Vector2(20, 45), Words.t("pick.title"), 30, Look.IVORY, "title")
	Look.hair(_board, Vector2(20, 62), WIDE - 42.0, 0.6)
	var cls := Roster.cls(shown)
	var y := 372.0
	Look.icon(_board, cls, Vector2(38, y + 8), 40.0)
	Look.text(_board, Vector2(66, y + 16), Words.t("cls." + cls), 23, Look.IVORY, "title")
	var x := 66.0 + Look.wide(Words.t("cls." + cls), 23, "title") + 10.0
	Look.text(_board, Vector2(x, y + 16), "#" + shown, 16, Look.MUTED, "body")
	var how := Words.t("near" if Roster.near(shown) else "far")
	Look.text(_board, Vector2(WIDE - 22, y + 16), how, 17, Look.IVORY, "bold", 1)
	Look.kind(_board, Vector2(WIDE - 37 - Look.wide(how, 17), y + 10), Roster.near(shown), 19.0, Look.IVORY)
	var hand := Roster.hand(shown)
	for i in 4:
		var key := Roster.skill(hand[i])
		var top := _row(i)
		Look.hair(_board, Vector2(20, top - 3), WIDE - 42.0, 0.6 if i == 0 else 0.26)
		var info := Cards.info(hand[i])
		Look.fitted(_board, Vector2(122, top + 27), info.name, 19, 190.0)
		var rest := Words.t("cooldown", {n = int(Roster.rules().skills[key].cd)})
		Look.text(_board, Vector2(WIDE - 22, top + 26), rest, 15, Look.MUTED, "body", 1)
		var reach := Roster.reach(shown, key)
		Look.text(_board, Vector2(122, top + 50), Words.t(reach[0], reach[1]), 16, Look.MUTED, "body")
		Look.text(_board, Vector2(122, top + 73), Words.t(key), 16, Look.IVORY, "body")

func _draw_tile(t: Control, id: String) -> void:
	Look.icon(t, "bowl", BOWL, 82.0)
	if team.has(id):
		Look.icon(t, "plaque", BOWL, 77.0)

func _draw_tile_top(on: Control, id: String) -> void:
	Look.badge(on, Roster.cls(id), BOWL + Vector2(28, 27), 25.0)
	var lane := team.find(id)
	if lane >= 0:
		Look.number(on, BOWL + Vector2(-29, -27), lane + 1, 25.0, false)
	if id == shown:
		on.draw_arc(BOWL, 42.0, 0.0, TAU, 72, Look.GOLD, 2.0, true)
		on.draw_set_transform(BOWL + Vector2(0, -46.0 + 1.5 * sin(_time * 4.0)), PI / 2.0)
		Look.sign_(on, "pointer", Vector2.ZERO, 17.0, Look.GOLD)
		on.draw_set_transform(Vector2.ZERO)

## On the island: the number of every lane, an empty place to fill, and how each Axie does against its lane.
func _draw_marks() -> void:
	var a := stage.arena
	for i in team.size():
		var foot := a.at(i, 0)
		if team[i] == "" or i == _over:
			var c := Look.GOLD if i == _over else Look.IVORY
			var k := 1.0 + 0.05 * sin(_time * 5.0)
			_marks.draw_set_transform(foot, 0.0, Vector2(k, k * 0.636))
			_marks.draw_circle(Vector2.ZERO, 58.0, Color(Look.INK, 0.30), true, -1.0, true)
			_marks.draw_arc(Vector2.ZERO, 58.0, 0.0, TAU, 72, c, 2.6, true)
			_marks.draw_arc(Vector2.ZERO, 51.0, 0.0, TAU, 72, Color(c, 0.35), 1.4, true)
			_marks.draw_set_transform(Vector2.ZERO)
		Look.number(_marks, a.at(i, -1.05) + Vector2(0, -22), i + 1, 32.0)
		if team[i] != "" and _held != team[i]:
			var e := edge(team[i], i)
			if e != 0:
				var what := Words.t("pick.good" if e > 0 else "pick.bad")
				var c := Look.GOOD if e > 0 else Look.BAD
				var w := Look.wide(what, 16) + 44.0
				Look.round_(_marks, Rect2(foot + Vector2(-w / 2.0, 12), Vector2(w, 28)), Color(Look.INK, 0.66))
				var mark := foot + Vector2(-w / 2.0 + 17, 26)
				_marks.draw_set_transform(mark, -PI / 2.0 * e)
				Look.sign_(_marks, "pointer", Vector2.ZERO, 14.0, c)
				_marks.draw_set_transform(Vector2.ZERO)
				Look.text(_marks, foot + Vector2(-w / 2.0 + 30, 32), what, 16, c)
	for u in stage.units:
		if u.foe:
			Look.badge(_marks, u.cls, a.at(u.lane, u.deep) + Vector2(0, 16), 23.0)
