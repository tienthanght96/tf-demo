extends SceneTree
## Puts the promo film together from the clips: what is seen at a moment depends on that moment alone, so parts of the film can be made side by side.
## usage (tools/promo.sh film): godot --path tools/promo --write-movie x.avi --fixed-fps 60 -s film.gd -- <cache dir> <class icons> <from> <to>
##        with "still" as the last word: one picture a moment, <from> being "1.5,20,33"

const DOTS := Vector2i(480, 270)
const INK := Color("fff6e0")
const DIM := Color("b9b2dc")
const NIGHT := Color("140a26")
const GOLD := Color("ffcb48")
const TONE := {aquatic = Color("4cc8ff"), plant = Color("a6e03a"), bird = Color("ff8fc8"), beast = Color("ffa63d"), bug = Color("ff5f66"), reptile = Color("b48cff")}
const RATE := 36.0      # letters a second

var home := ""
var film: Array = []
var total := 0.0
var now := 0.0
var stop := 0.0
var stills: Array = []
var art := {}
var tube := SubViewport.new()
var pixels := SubViewport.new()
var ink := Node2D.new()
var pic: TextureRect
var glass := ColorRect.new()
var body := FontVariation.new()      # what is said
var caps := FontVariation.new()      # small signs in capitals
var shot := {}
var t := 0.0
var wait := 0
var lasts := {}          # clip -> how many frames

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	home = a[0]
	film = JSON.parse_string(FileAccess.get_file_as_string("res://film.json")).shots
	for s in film:
		s.at = total
		s.n = film.find(s)
		total += s.long
	if a[-1] == "still":
		stills = Array(a[2].split(",")).map(func(x: String) -> float: return float(x))
	else:
		now = float(a[2])
		stop = minf(total, float(a[3]))
	for f in DirAccess.get_files_at(home + "/art"):
		art[f.get_basename()] = ImageTexture.create_from_image(Image.load_from_file(home + "/art/" + f))
	for c in TONE:
		art["class-" + c] = ImageTexture.create_from_image(Image.load_from_file(a[1] + "/" + c + ".png"))
	for f: Array in [[body, "Jersey10-Regular"], [caps, "PressStart2P-Regular"]]:
		var file := FontFile.new()
		file.load_dynamic_font(home + "/fonts/" + f[1] + ".ttf")
		file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		file.hinting = TextServer.HINTING_NORMAL
		file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		f[0].base_font = file
		f[0].opentype_features = {"liga": 0, "clig": 0}
	root.add_child(tube)
	tube.size = Vector2i(1920, 1080)
	tube.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pic = _frame(Rect2(0, 0, 1920, 1080))
	tube.add_child(pixels)
	pixels.size = DOTS
	pixels.transparent_bg = true
	pixels.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pixels.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	pixels.add_child(ink)
	ink.draw.connect(_ink)
	var big := TextureRect.new()
	big.texture = pixels.get_texture()
	big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	big.size = Vector2(1920, 1080)
	big.stretch_mode = TextureRect.STRETCH_SCALE
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tube.add_child(big)
	root.add_child(glass)
	glass.size = Vector2(1920, 1080)
	glass.material = ShaderMaterial.new()
	glass.material.shader = load("res://tube.gdshader")
	glass.material.set_shader_parameter("screen", tube.get_texture())

func _frame(r: Rect2) -> TextureRect:
	var f := TextureRect.new()
	f.position = r.position
	f.size = r.size
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	f.material = ShaderMaterial.new()
	f.material.shader = load("res://picture.gdshader")
	f.material.set_shader_parameter("dots", r.size)
	tube.add_child(f)
	return f

func _process(dt: float) -> bool:
	if not stills.is_empty():
		if wait == 0:
			now = stills[0]
		wait += 1
		if wait == 5:
			root.get_texture().get_image().save_png("%s/still-%05.1f.png" % [home, now])
			stills.pop_front()
			wait = 0
			if stills.is_empty():
				print("GL DONE")
				return true
	else:
		now += dt
	_show()
	return stills.is_empty() and now >= stop

func _put(on: TextureRect, clip: String, at: float) -> void:
	var dir := home + "/clips/" + clip + "/"
	if not lasts.has(clip):
		lasts[clip] = DirAccess.get_files_at(dir).size()
	var n := clampi(int(at * 60.0) + 2, 2, lasts[clip])      # the first frame of a clip may still be empty
	if on.get_meta("shows", "") == clip + str(n):
		return
	on.set_meta("shows", clip + str(n))
	var im := Image.new()
	im.load_jpg_from_buffer(FileAccess.get_file_as_bytes("%s%05d.jpg" % [dir, n]))
	if on.texture is ImageTexture and Vector2i(on.texture.get_size()) == im.get_size():
		(on.texture as ImageTexture).update(im)
	else:
		on.texture = ImageTexture.create_from_image(im)

func _show() -> void:
	for s in film:
		if now >= s.at:
			shot = s
	t = now - float(shot.at)
	var kind: String = shot.get("kind", "play")
	var hold: float = shot.get("hold", 0.0)
	pic.visible = kind in ["play", "title"]
	if pic.visible:
		_put(pic, shot.clip, float(shot.from) + maxf(0.0, t - hold) * float(shot.get("speed", 1.0)))
	var look := {block = 1.0, dark = 0.0, few = 0.0, part = Vector4(0, 0, 1, 1)}
	if hold > 0.0 and t < hold + 0.24:
		look.block = 32.0 if t < hold - 0.08 else [32.0, 24.0, 16.0, 12.0, 8.0, 4.0][clampi(int((t - hold + 0.08) / 0.053), 0, 5)]
		look.dark = 1.0 - smoothstep(hold - 0.05, hold + 0.2, t)
	var left := float(shot.long) - t
	var after: Dictionary = film[mini(int(shot.n) + 1, film.size() - 1)]
	if kind == "play" and left < 0.16 and after.has("hold"):
		look.block = [24.0, 16.0, 8.0][clampi(int(left / 0.053), 0, 2)]
	if kind == "title":
		look = {block = 8.0, dark = 0.75, few = 1.0, part = Vector4(0.0, 0.10, 0.75, 0.75)}
	if shot.has("zoom"):
		look.part = _part(shot.zoom, t)
	for k in look:
		pic.material.set_shader_parameter(k, look[k])
	var m := glass.material as ShaderMaterial
	m.set_shader_parameter("time", now)
	var first := now < float(film[0].long)
	var end := total - now
	m.set_shader_parameter("open", clampf((now - 0.35) / 0.32, 0.0, 1.0) if first else clampf((end - 0.25) / 0.3, 0.0, 1.0))
	var snow := 0.0
	var slip := 0.0
	if first:
		snow = 1.0 if t < 0.72 or t > 1.75 else 0.0
		slip = 1.0 if t > 1.45 else 0.0
	elif kind == "title" and t < 0.12:
		slip = 0.75
	elif t < 0.07 and shot.n > 1 and hold == 0.0:
		slip = 0.6
	m.set_shader_parameter("snow", snow)
	m.set_shader_parameter("slip", slip)
	var flash := 0.0
	if kind == "title":
		flash = maxf(0.0, 0.8 - absf(t - 0.78) * 9.0) if t > 0.77 else 0.0
	if hold > 0.0:
		flash = maxf(0.0, 0.35 - t * 5.0)
	m.set_shader_parameter("white", flash)
	ink.queue_redraw()

func _part(keys: Array, at: float) -> Vector4:
	var a: Array = keys[0]
	var b: Array = keys[0]
	for k in keys:
		if at >= k[0]:
			a = k
			b = k
		else:
			b = k
			break
	var f := smoothstep(float(a[0]), maxf(float(b[0]), float(a[0]) + 0.001), at) if b != a else 0.0
	var z := lerpf(a[3], b[3], f)
	var c := Vector2(lerpf(a[1], b[1], f), lerpf(a[2], b[2], f))
	var s := 1.0 / z
	c = c.clamp(Vector2(s, s) / 2.0, Vector2.ONE - Vector2(s, s) / 2.0)
	return Vector4(c.x - s / 2.0, c.y - s / 2.0, s, s)

# ---- everything made of dots

func _ink() -> void:
	match String(shot.get("kind", "play")):
		"boot": _boot()
		"title": _title()
		_: _play()

func _say(font: Font, size: int, at: Vector2, words: String, tone := INK, shade := true) -> void:
	at = at.round()
	if shade:
		ink.draw_string(font, at + Vector2(1, 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, NIGHT)
	ink.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tone)

func _wide(font: Font, size: int, words: String) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _mid(font: Font, size: int, y: float, words: String, tone := INK, x := 240.0) -> void:
	_say(font, size, Vector2(x - _wide(font, size, words) / 2.0, y), words, tone)

func _stamp(name: String, middle: Vector2) -> void:
	var p: Texture2D = art[name]
	ink.draw_texture(p, (middle - p.get_size() / 2.0).round())

## A window of an old role-playing game.
func _box(r: Rect2, tone := INK) -> void:
	ink.draw_rect(r.grow(1), NIGHT)
	ink.draw_rect(Rect2(r.position + Vector2(-2, 1), Vector2(r.size.x + 4, r.size.y - 2)), NIGHT)
	ink.draw_rect(r, tone)
	ink.draw_rect(r.grow(-1), NIGHT)
	var n := int(r.size.y) - 4
	for y in n:
		ink.draw_rect(Rect2(r.position + Vector2(2, 2 + y), Vector2(r.size.x - 4, 1)), Color("2b1f6b").lerp(Color("171040"), floorf(float(y) / n * 6.0) / 5.0))
	for c in [Vector2(0, 0), Vector2(r.size.x - 1, 0), Vector2(0, r.size.y - 1), r.size - Vector2.ONE]:
		ink.draw_rect(Rect2(r.position + c, Vector2.ONE), NIGHT)

func _wrap(words: String, wide: float) -> Array[String]:
	var out: Array[String] = [""]
	for w in words.split(" "):
		var next := w if out[-1] == "" else out[-1] + " " + w
		if _wide(body, 21, next) > wide:
			out.append(w)
		else:
			out[-1] = next
	return out

func _talk(s: Array) -> void:
	var k := t - float(s[0])
	if k < 0.0 or t > float(s[1]):
		return
	var place: Array = shot.get("box", [9, 206, 345])
	var lines := _wrap(s[3], float(place[2]) - 58.0)
	var tall := maxf(46.0, 14.0 + lines.size() * 15.0)
	var open := clampf(k / 0.1, 0.2, 1.0)
	var r := Rect2(place[0], place[1] - (0.0 if shot.has("box") else tall - 46.0), place[2], tall)
	_box(Rect2(r.position + Vector2(0, roundf(r.size.y * (1.0 - open) / 2.0)), Vector2(r.size.x, roundf(r.size.y * open))))
	if open < 1.0:
		return
	ink.draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(40, 40)), TONE[s[2]])
	ink.draw_texture(art["face-" + s[2]], r.position + Vector2(3, 3))
	var n := int((k - 0.1) * RATE)
	for i in lines.size():
		if n > 0:
			_say(body, 21, r.position + Vector2(51, 20 + i * 15 + (7 if lines.size() == 1 else 0)), lines[i].left(n))
		n -= lines[i].length()
	if n > 6 and fmod(t, 0.5) < 0.3:
		var c := r.position + r.size - Vector2(11, 8)
		for i in 3:
			ink.draw_rect(Rect2(c + Vector2(i, i), Vector2(5 - 2 * i, 1)), GOLD)

func _play() -> void:
	var hold: float = shot.get("hold", 0.0)
	if hold > 0.0 and t < hold + 0.12:
		var drop := roundf(pow(1.0 - clampf(t / 0.13, 0.0, 1.0), 2.0) * 60.0)
		var gone := roundf(maxf(0.0, t - hold) / 0.12 * 200.0)
		_stamp("stage-%d" % shot.n, Vector2(240, 146 - drop - gone))
		if t > 0.2:
			var up: float = 146.0 - art["stage-%d" % shot.n].get_height() / 2.0 - 12.0
			_mid(caps, 8, up - gone, shot.stage[0], GOLD)
	if shot.has("tag") and t > hold:
		var g: Array = shot.tag
		var k := clampf((t - hold) / 0.1, 0.0, 1.0)
		var wide := maxf(_wide(caps, 8, g[1]), _wide(body, 21, g[2])) + 54.0
		var r := Rect2(roundf(14.0 - (1.0 - k) * 200.0), 211, wide, 40)
		_box(r, TONE[g[0]])
		ink.draw_texture(art["class-" + g[0]], r.position + Vector2(5, 4))
		_say(caps, 8, r.position + Vector2(43, 17), g[1], TONE[g[0]])
		_say(body, 21, r.position + Vector2(43, 32), g[2])
	for s in shot.get("say", []):
		_talk(s)

func _boot() -> void:
	ink.draw_rect(Rect2(0, 0, 480, 270), Color("1420b8"))
	_say(caps, 16, Vector2(400, 40), "CH 3", Color("5dff6a"), false)
	_mid(caps, 8, 138, "INSERT CARTRIDGE")

func _title() -> void:
	var a := clampf((t - 0.25) / 0.16, 0.0, 1.0)
	var b := clampf((t - 0.58) / 0.16, 0.0, 1.0)
	if a > 0.0:
		_stamp("logo-1", Vector2(240 - roundf(pow(1.0 - a, 2.0) * 400.0), 62))
	if b > 0.0:
		_stamp("logo-2", Vector2(240 + roundf(pow(1.0 - b, 2.0) * 420.0), 122))
	if t > 0.95:
		_mid(body, 21, 180, "An auto-battler with real Axies")
	var fast := t > 2.8
	if t > 1.2 and fmod(t, 0.14 if fast else 0.7) < (0.07 if fast else 0.48):
		_mid(caps, 8, 218, "PRESS START", GOLD)
	if t > 0.95:
		_mid(caps, 8, 254, "DEMO BUILD  2026", DIM)
