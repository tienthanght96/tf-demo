class_name TeamPanel extends Control
## The column on the right: dark clear glass with a row for every Axie: its portrait, health and four cards, and the bowl with the thing of
## its class, round which fury runs. Full, the bowl turns to ivory: the ultimate is about to come.

const WIDE := 396.0
const HIGH := 172.0
const MEDAL := Vector2(346, 37)
const HEAD := Vector2(46, 38)

class Row:
	var unit: Stage.Unit
	var body: Fight.Body
	var board: Control
	var face: Rig
	var cards: Array[CardView] = []
	var fury := 0.0          # shown, follows the real one
	var pop := 0.0           # flash when the medal fills

var rows: Array[Row] = []
var _time := 0.0
var _left := 0.0

func clear() -> void:
	for r in rows:
		r.board.queue_free()
	rows.clear()

func setup(units: Array[Stage.Unit]) -> void:
	clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for u in units:
		var r := Row.new()
		r.unit = u
		r.body = u.body
		r.board = Control.new()
		r.board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.board.draw.connect(_draw_row.bind(r, rows.size()))
		add_child(r.board)
		r.face = Look.face(u.id, HEAD, 31.0, 0.135)
		r.board.add_child(r.face)
		var top := Control.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.draw.connect(_draw_top.bind(top, r, rows.size()))
		r.board.add_child(top)
		var hand := Roster.hand(u.id)
		for i in 4:
			var c := CardView.make(hand[i])
			c.position = Vector2(14 + i * 92.5, 74)
			r.board.add_child(c)
			r.cards.append(c)
		rows.append(r)

func arrange(area: Vector2) -> void:
	var gap := 7.0
	var top := maxf(6.0, (area.y - rows.size() * HIGH - (rows.size() - 1) * gap) / 2.0)
	_left = area.x - WIDE - 4.0
	for i in rows.size():
		rows[i].board.position = Vector2(_left, top + i * (HIGH + gap))
		rows[i].board.size = Vector2(WIDE, HIGH)
	queue_redraw()

## The rows come in one after another; `come` 0 out of sight .. 1 all there.
func slide(come: float) -> void:
	for i in rows.size():
		rows[i].board.position.x = _left + pow(1.0 - clampf(come * 1.7 - i * 0.14, 0.0, 1.0), 3.0) * (WIDE + 60.0)

func _draw() -> void:
	if rows.size():
		Look.side(self, _left, Vector2(size.x + 80.0, size.y))

func tick(dt: float) -> void:
	_time += dt
	for r in rows:
		var full := r.fury >= 1.0
		r.fury = move_toward(r.fury, r.body.fury, dt * 1.6)
		if r.fury >= 1.0 and not full:
			r.pop = 1.0
		r.pop = maxf(0.0, r.pop - dt * 1.4)
		if not r.unit.down:
			r.face.tick(dt)
		r.face.modulate = Color(0.42, 0.42, 0.5) if r.unit.down else Color.WHITE
		for i in 4:
			r.cards[i].wait = r.body.wait[i] / float(r.body.rules[i].cd)
			r.cards[i].off = r.unit.down
			r.cards[i].tick(dt)
		r.board.queue_redraw()
		r.board.get_child(1).queue_redraw()

func ready_(r: Row) -> bool:
	return r.fury >= 1.0 and not r.unit.down

func row(u: Stage.Unit) -> Row:
	for r in rows:
		if r.unit == u:
			return r
	return null

func card(u: Stage.Unit, id: String) -> CardView:
	var r := row(u)
	if r:
		for c in r.cards:
			if c.card == id:
				return c
	return null

func _draw_row(r: Row, i: int) -> void:
	var b := r.board
	if i > 0:
		Look.hair(b, Vector2(14, -4), WIDE - 32.0, 0.34)
	Look.icon(b, "bowl", HEAD, 72.0)
	var down := r.unit.down
	var name := "#" + r.unit.id
	Look.text(b, Vector2(94, 27), name, 20, Look.MUTED if down else Look.IVORY)
	Look.kind(b, Vector2(94 + Look.wide(name, 20) + 17.0, 20), r.body.near, 19.0)
	Look.text(b, Vector2(292, 27), str(roundi(r.unit.shown_hp * r.body.top)), 16, Look.MUTED, "body", 1)
	var fill := Look.VENOM if r.body.has("poison") else (Look.HP if r.unit.shown_hp > 0.3 else Look.FURY)
	Look.bar(b, Rect2(94, 38, 198, 6), r.unit.shown_hp, fill, r.unit.trail)
	if r.body.has("shield"):
		Look.bar(b, Rect2(94, 48, 198, 3), clampf(r.body.states.shield.much / r.body.top, 0.0, 1.0), Look.SKY)
	var x := 103.0
	for k: String in Stage.STATES:
		if r.body.has(k):
			Look.sign_(b, k, Vector2(x, 62), 17.0, Look.STATE[k])
			x += 21.0
	_medal(b, MEDAL, r)

func _draw_top(on: Control, r: Row, i: int) -> void:
	Look.number(on, Vector2(17, 14), i + 1, 24.0)

## The thing of its class in a bowl; fury runs round it like the hand of a clock.
func _medal(on: Control, at: Vector2, r: Row) -> void:
	var full := ready_(r)
	var tone := Look.tone(r.unit.cls)
	var beat := 0.5 + 0.5 * sin(_time * 4.0)
	var rad := 27.0 + 3.0 * r.pop * r.pop
	if full:
		Look.glow(on, at, rad * (4.4 + 0.5 * beat + 2.6 * r.pop), Color(tone[2].lerp(Look.GOLD, 0.6), 0.75))
	Look.icon(on, "bowl", at, rad * 2.0)
	if full:
		Look.icon(on, "plaque", at, rad * 1.84)
	var part := clampf(r.fury, 0.0, 1.0)
	if part > 0.01:
		on.draw_arc(at, rad + 2.5, -PI / 2.0, -PI / 2.0 + TAU * part, 56, Look.GOLD if full else Look.FURY, 2.6, true)
	Look.icon(on, r.unit.cls, at, rad * (1.36 + 0.07 * beat if full else 1.26), Color.WHITE if full else Color(0.74, 0.75, 0.78).lerp(Color(0.95, 0.95, 0.96), part))
