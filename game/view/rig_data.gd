class_name RigData extends RefCounted
## One baked rig (tools/rig.mjs): part pictures, and a table with the place of every corner at chosen moments.
## Shared by every Rig of the same name.

class Anim:
	var at := 0                       ## first row in the table
	var dur := 0.0
	var t := PackedFloat32Array()     ## the moment of each row
	var cut := PackedInt32Array()     ## rows that jump to the next instead of moving there
	var order := PackedInt32Array()   ## which draw order each row uses; empty = always the first

static var _all := {}

var name := ""
var width := 0
var rows := 0
var org := Vector2.ZERO
var step := 1.0
var box := Rect2()        ## what shows while standing still; the feet are at y 0
var reach := Rect2()      ## what shows over every animation
var anims := {}           ## name -> Anim
var spots := {}           ## place name -> column
var meshes: Array[ArrayMesh] = []   ## one per draw order
var atlas: ImageTexture
var motion: ImageTexture
var table: PackedByteArray
var yaw := 0.7             ## how far the pictures look to the side
var axis := 0.0           ## what a character turns around

static func of(rig: String) -> RigData:
	if not _all.has(rig) and not Ahead.take("rig/" + rig):
		_all[rig] = RigData.new(rig, _unpack(rig))
	return _all[rig]

## Asks for a rig ahead of time, so its first appearance does not stutter.
static func want(rig: String) -> void:
	if not _all.has(rig):
		Ahead.want("rig/" + rig, _unpack.bind(rig), func(parts: Array) -> void: _all[rig] = RigData.new(rig, parts))

## The slow half, safe on any thread: [head, table picture, atlas picture].
static func _unpack(rig: String) -> Array:
	var raw := FileAccess.get_file_as_bytes("res://rigs/%s.rig" % rig)
	assert(raw.slice(0, 4).get_string_from_ascii() == "RIG1", "not a rig: " + rig)
	var a1 := 20 + raw.decode_u32(8)
	var a2 := a1 + raw.decode_u32(12)
	var head: Dictionary = JSON.parse_string(raw.slice(20, a1).decompress(raw.decode_u32(4), FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	var pic := Image.new()
	pic.load_webp_from_buffer(raw.slice(a1, a2))
	var skin := Image.new()
	skin.load_webp_from_buffer(raw.slice(a2, a2 + raw.decode_u32(16)))
	skin.convert(Image.FORMAT_RGBA8)
	skin.premultiply_alpha()   # the shader undoes this after sampling, so edges carry no dark or light fringe
	skin.generate_mipmaps()
	return [head, pic, skin]

func _init(rig: String, parts: Array) -> void:
	var head: Dictionary = parts[0]
	table = parts[1].get_data()
	motion = ImageTexture.create_from_image(parts[1])
	atlas = ImageTexture.create_from_image(parts[2])
	name = rig
	width = head.width
	rows = head.rows
	org = Vector2(head.org[0], head.org[1])
	step = head.step
	box = _rect(head.box)
	reach = _rect(head.reach)
	for k: String in head.anims:
		var d: Dictionary = head.anims[k]
		var a := Anim.new()
		a.at = d.at
		a.dur = d.dur
		a.t = PackedFloat32Array(d.t)
		a.cut = PackedInt32Array(d.get("cut", []))
		a.order = PackedInt32Array(d.get("order", []))
		anims[k] = a
	spots = head.spots
	var uv := Marshalls.base64_to_raw(head.uv).to_float32_array()
	var cols := Marshalls.base64_to_raw(head.cols)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var at := PackedVector2Array()
	var tex := PackedVector2Array()
	for i in uv.size() / 2:
		at.append(Vector2(cols.decode_u16(i * 4), cols.decode_u16(i * 4 + 2)))   # columns of the table, not places
		tex.append(Vector2(uv[i * 2], uv[i * 2 + 1]))
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = tex
	var round_ := _round(head.parts, at, tex)
	arrays[Mesh.ARRAY_CUSTOM0] = round_[0]
	arrays[Mesh.ARRAY_CUSTOM1] = round_[1]
	for s: String in head.idx:
		var b := Marshalls.base64_to_raw(s)
		var idx := PackedInt32Array()
		for i in b.size() / 2:
			idx.append(b.decode_u16(i * 2))
		arrays[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		m.custom_aabb = AABB(Vector3(reach.position.x, reach.position.y, -1), Vector3(reach.size.x, reach.size.y, 2))
		meshes.append(m)

func _rect(v: Array) -> Rect2:
	return Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])

## Place stored in one cell of the table.
func cell(row: int, col: int) -> Vector2:
	var o := (row * width + col) * 4
	return Vector2(table[o] * 256 + table[o + 1], table[o + 2] * 256 + table[o + 3]) / step + org

## What makes a flat picture turn like a round body. The pictures look three quarters to the left; for every part this says where its middle
## goes when the character looks straight out of the picture: face and horn to the middle, tail and back behind the body, ears to the two
## sides. The body keeps its outline and only its paint slides. The other half of a turn is the same thing mirrored, so both halves meet.
## Per corner, CUSTOM0: middle of the part, how deep it lies, how narrow it gets, how much its paint slides. CUSTOM1: place inside the part
## 0..1, width of the part on the atlas.
func _round(parts: Array, at: PackedVector2Array, tex: PackedVector2Array) -> Array:
	var axie := name.is_valid_int()
	var span := {}      # tint column -> [least, most] on the character and on the atlas
	var row: int = anims["action/idle/normal"].at
	for i in at.size():
		var q := cell(row, int(at[i].x))
		var b: Array = span.get_or_add(int(at[i].y), [q, q, tex[i], tex[i]])
		b[0] = q.min(b[0])
		b[1] = q.max(b[1])
		b[2] = tex[i].min(b[2])
		b[3] = tex[i].max(b[3])
	var mid := {}
	var half := 1.0
	var zero := 0.0
	var head_ := Vector2.ZERO      # sum of the middles of the head, and how many
	for p: Array in parts:
		var b: Array = span[int(p[2])]
		mid[int(p[2])] = (b[0].x + b[1].x) / 2.0
		if String(p[1]).begins_with("body") and (b[1].x - b[0].x) / 2.0 > half and not (axie and "light" in p[1]):
			half = (b[1].x - b[0].x) / 2.0
			zero = mid[int(p[2])]
		if String(p[1]) in ["head", "eyes", "jaw-upper", "mouth", "mouth-cavity", "shell", "mouth-01", "mouth-02"]:
			head_ += Vector2(mid[int(p[2])], 1.0)
	var face := head_.x / maxf(head_.y, 1.0)
	var beast := parts.any(func(p: Array) -> bool: return p[1] == "head")      # a head of its own on a long body: it moves as one piece
	var angle := deg_to_rad(52.0 if beast else 40.0)
	var how := {}      # tint column -> [deep, narrow, slide]
	for p: Array in parts:
		var n := String(p[1])
		var c: float = mid[int(p[2])]
		var goal := zero + (c - zero) * cos(angle)      # what lies on neither side: it only comes closer to the middle
		var narrow := 1.0
		var slide := 0.0
		if n.begins_with("body") or n in ["tank", "tank-crack"]:
			goal = c
			slide = 0.27 if not beast else 0.0
			narrow = 1.0 if not beast or boxy() else 0.72
		elif beast:
			if _has(n, ["eye", "mouth", "jaw", "horn", "ear", "head", "nose", "brow", "tongue", "oral", "tear", "liquid"]):
				goal = c - face + zero
			elif "tail" in n:
				goal = zero
				narrow = 0.6
			elif n == "back":
				goal = zero
				narrow = 0.7
		elif "ear" in n and axie:
			goal = zero + half * (0.86 if "left" in n else -0.86)
		elif "leg" in n and axie:
			goal = zero + half * (0.36 if "front-left" in n else (-0.36 if "front-right" in n else 0.5))
		elif axie and _has(n, ["tail", "back", "horn", "eyes", "mouth"]) or n in ["eyes", "mouth", "mouth-open"]:
			goal = zero
			narrow = 0.7 if "tail" in n else 1.0
		elif not axie and _has(n, ["eyes-", "part-", "shell"]):      # the front of a slime is one mask
			goal = c - face + zero
		how[int(p[2])] = [(goal - zero - (c - zero) * cos(angle)) / sin(angle), narrow, slide]
	yaw = angle
	axis = zero
	var one := PackedFloat32Array()
	var two := PackedFloat32Array()
	for i in at.size():
		var t := int(at[i].y)
		var b: Array = span[t]
		var h: Array = how[t]
		var q := cell(row, int(at[i].x))
		one.append_array([mid[t] - zero, h[0], h[1], h[2]])
		two.append_array([(q.x - b[0].x) / maxf(1.0, b[1].x - b[0].x), (q.y - b[0].y) / maxf(1.0, b[1].y - b[0].y), b[3].x - b[2].x, 0.0])
	return [one, two]

func boxy() -> bool:
	return name == "werewolf"

static func _has(n: String, any: Array) -> bool:
	return any.any(func(w: String) -> bool: return w in n)
