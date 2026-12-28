extends SceneTree
## A short film of three Axies and the boss moving, for people to look at. Record with:
##   bash tools/gl.sh 90 --write-movie /tmp/rig.avi --fixed-fps 30 -s res://tests/show_rig.gd

const CAST := [["3257377", 250.0, 0.42], ["1353", 620.0, 0.42], ["8859041", 960.0, 0.42], ["werewolf", 1350.0, 0.17]]
const PLAY := [  # axie animation, boss animation, seconds, facing
	["action/idle/normal", "action/idle/normal", 1.4, 1],
	["action/run", "action/move-forward", 1.6, 1],
	["attack/melee/horn-gore", "defense/hit-by-normal", 1.0, 1],
	["attack/melee/tail-roll", "defense/hit-by-normal", 1.2, 1],
	["attack/ranged/cast-high", "attack/melee/bite-attack", 1.2, 1],
	["attack/melee/mouth-bite", "attack/melee/bite-attack", 1.0, -1],
	["attack/ranged/cast-multi", "attack/ranged/cast-high", 1.5, -1],
	["activity/victory-pose-back-flip", "defense/hit-die", 1.7, -1],
]
var rigs: Array[Rig] = []
var names: Array[Label] = []
var step := -1
var left := 0.0
var clock := 0.0
var world := Node2D.new()

func _init() -> void:
	var back := ColorRect.new()
	back.color = Color("#33544c")
	back.size = Vector2(2400, 1400)
	root.add_child(back)
	root.add_child(world)
	for c: Array in CAST:
		var pad := Polygon2D.new()
		var ring := PackedVector2Array()
		for i in 40:
			ring.append(Vector2.from_angle(TAU * i / 40.0) * Vector2(150, 34))
		pad.polygon = ring
		pad.color = Color(0, 0, 0, 0.28)
		pad.position = Vector2(c[1], 642)
		world.add_child(pad)
		var r := Rig.make(c[0])
		r.scale = Vector2(c[2], c[2])
		r.position = Vector2(c[1], 640)
		world.add_child(r)
		rigs.append(r)
		var l := Label.new()
		l.position = Vector2(c[1] - 170, 700)
		l.size = Vector2(340, 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 22)
		world.add_child(l)
		names.append(l)

func _process(dt: float) -> bool:
	clock += dt
	left -= dt
	if left <= 0.0:
		step += 1
		if step >= PLAY.size():
			return _close(dt)
		left = PLAY[step][2]
		for i in rigs.size():
			var a: String = PLAY[step][1 if i == 3 else 0]
			rigs[i].face(PLAY[step][3] if i < 3 else -PLAY[step][3])
			rigs[i].play(a, a.contains("idle") or a.contains("run") or a.contains("move"), "" if a.contains("die") else Rig.IDLE)
			names[i].text = a.get_file()
	for r in rigs:
		r.tick(dt)
	return false

## Last part: a close look at one Axie, with an outline, to judge how sharp the parts stay.
func _close(dt: float) -> bool:
	var t := -left
	if t < 0.05:
		for i in 4:
			rigs[i].visible = i == 1
			names[i].visible = false
		for n in world.get_children():
			if n is Polygon2D:
				n.visible = false
		rigs[1].face(1)
		rigs[1].play("activity/prepare", true)
		rigs[1].outline(Color("#ffe08a"), 14)
	var k := ease(clampf(t / 0.35, 0, 1), 0.3)
	rigs[1].scale = Vector2(-1, 1) * lerpf(0.42, 1.75, k)
	rigs[1].position = Vector2(620, 640).lerp(Vector2(800, 1180), k)
	rigs[1].tick(dt)
	return t > 2.2
