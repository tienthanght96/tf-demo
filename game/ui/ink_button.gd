class_name InkButton extends BaseButton
## Something to press, in three shapes: a strip of ivory paper (the one press a screen is about) or of dark glass with words on it; a small
## ivory round with a sign and its words beside it, for the foot of the picture; a bowl that turns to ivory when it is chosen.

const BOWL := 50.0
const FOOT := 34.0

var text := ""
var font_size := 24
var icon := ""             # a sign from Look, or "" for letters only
var round_ := false
var main := false
var lit := false:
	set(v):
		if v != lit:
			lit = v
			queue_redraw()
var _soft := 0.0           # how far the light of the pointer has come

static func plate(what: String, thing := "", main_ := false, big := 24) -> InkButton:
	var b := _new()
	b.icon = thing
	b.main = main_
	b.say(what, big)
	return b

static func bowl(thing: String, what := "") -> InkButton:
	var b := _new()
	b.icon = thing
	b.round_ = true
	b.say(what, 18)
	return b

static func _new() -> InkButton:
	var b := InkButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void: Sound.play("main" if b.main else "click"))
	b.mouse_entered.connect(func() -> void: if not b.disabled: Sound.play("hover"))
	return b

func say(what: String, big := font_size, thing := icon) -> void:
	text = what
	font_size = big
	icon = thing
	if _foot():
		size = Vector2(FOOT + 10.0 + Look.wide(what, big), BOWL)
	elif round_:
		size = Vector2(BOWL, BOWL)
	else:
		size = Vector2(Look.wide(what, big, "title") + big * 3.2 + (big * 1.4 if icon != "" else 0.0), big * 2.4)
	queue_redraw()

func _foot() -> bool:
	return round_ and icon != "" and text != ""

func _process(dt: float) -> void:
	var to := 1.0 if is_hovered() and not disabled else 0.0
	if _soft != to:
		_soft = move_toward(_soft, to, dt * 8.0)
		queue_redraw()

func _draw() -> void:
	var down := Vector2(0, 1.5 if is_pressed() else 0.0)
	if _foot():
		var at := Vector2(FOOT / 2.0, BOWL / 2.0) + down
		draw_circle(at, FOOT * (0.5 + 0.03 * _soft) + 1.5, Color(Look.INK, 0.4), true, -1.0, true)
		draw_circle(at, FOOT * (0.5 + 0.03 * _soft), Look.IVORY.lerp(Color.WHITE, _soft), true, -1.0, true)
		Look.sign_(self, icon, at, FOOT * 0.66, Look.DARK)
		Look.text(self, Vector2(FOOT + 9.0, BOWL / 2.0 + font_size * 0.36) + down, text, font_size, Look.IVORY.lerp(Color.WHITE, _soft), "bold", -1, 5.0)
	elif round_:
		_bowl(down)
	else:
		_strip(Rect2(down, size))

func _strip(r: Rect2) -> void:
	if main:
		if not disabled:
			Look.round_(self, r.grow(-3.0), Color(Look.INK, 0.0), -1.0, Color(0, 0, 0, 0), 0, Color(Look.GOLD, 0.16 + 0.30 * _soft), int(9.0 + 7.0 * _soft))
		Look.paper(self, r, Color(0.66, 0.66, 0.64, 0.82) if disabled else Color.WHITE)
	else:
		Look.round_(self, r.grow(-3.0), Color(Look.INK, 0.62 - 0.12 * _soft), -1.0, Color(Look.LINE, 0.45 + 0.5 * _soft), 2)
	var ink := Look.DARK if main else Look.IVORY
	var w := Look.wide(text, font_size, "title") + (font_size * 1.35 if icon != "" else 0.0)
	var x := r.position.x + (size.x - w) / 2.0
	var y := r.position.y + size.y / 2.0
	if icon != "":
		Look.sign_(self, icon, Vector2(x + font_size * 0.48, y), font_size * 1.1, ink)
		x += font_size * 1.35
	Look.text(self, Vector2(x, y + font_size * 0.36), text, font_size, ink, "title")

func _bowl(down: Vector2) -> void:
	var c := Vector2(BOWL, BOWL) / 2.0 + down
	Look.icon(self, "bowl", c, BOWL)
	var on := maxf(_soft * 0.35, 1.0 if lit else 0.0)
	if on > 0.0:
		Look.icon(self, "plaque", c, BOWL * (0.84 + 0.08 * on), Color(1, 1, 1, on))
	var ink := Look.DARK if lit else Look.IVORY
	if icon != "":
		Look.sign_(self, icon, c, BOWL * 0.54, ink)
	else:
		Look.text(self, c + Vector2(0, 8.5), text, 23, ink, "title", 0)
	if lit:
		draw_set_transform(c + Vector2(0, -BOWL * 0.5 - 9.0), PI / 2.0)
		Look.sign_(self, "pointer", Vector2.ZERO, 15.0, Look.GOLD)
		draw_set_transform(Vector2.ZERO)
