extends SceneTree
## Every character turning from one side to the other, step by step, for people to look at:
##   bash tools/gl.sh 60 --fullscreen -s res://tests/show_turn.gd -- out=<folder> [name...]

var names: Array[String] = []
var out := ""
var wait := 0
var page := -1
var world := Node2D.new()

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		else:
			names.append(a)
	if names.is_empty():
		for f in DirAccess.get_files_at("res://rigs"):
			if f.ends_with(".rig"):
				names.append(f.get_basename())
	var back := ColorRect.new()
	back.color = Color("#5a6a86")
	back.size = Vector2(2400, 1400)
	root.add_child(back)
	root.add_child(world)

func _process(_dt: float) -> bool:
	wait -= 1
	if wait == 1:
		root.get_texture().get_image().save_webp("%s/turn-%d.webp" % [out, page], true, 0.92)
	if wait > 0:
		return false
	page += 1
	if page * 4 >= names.size():
		print("GL DONE")
		return true
	for c in world.get_children():
		c.queue_free()
	for i in 4:
		if page * 4 + i >= names.size():
			break
		for k in 9:
			var r := Rig.make(names[page * 4 + i])
			var z := minf(165.0 / r.data.box.size.x, 205.0 / r.data.box.size.y)
			r.scale = Vector2(z, z)
			r.position = Vector2(92 + k * 177, 215 + i * 222)
			r.turn = 1.0 - absf(k - 4) / 4.0
			r.face(-1.0 if k <= 4 else 1.0)
			world.add_child(r)
	wait = 4
	return false
