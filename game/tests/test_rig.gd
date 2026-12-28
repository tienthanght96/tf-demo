extends SceneTree
## Every rig file loads, its tables make sense, and the player follows its rules. No picture needed: check_rig.mjs does that.

var bad := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("WRONG ", what)

func _init() -> void:
	var files := Array(DirAccess.get_files_at("res://rigs")).filter(func(f: String) -> bool: return f.ends_with(".rig"))
	var moves := 0
	for f: String in files:
		var d := RigData.of(f.get_basename())
		check(d.table.size() == d.width * d.rows * 4, f + ": table size")
		check(absf(d.box.end.y) < 160.0 and d.box.position.y < -400.0, f + ": feet are not at the origin")
		check(d.meshes.size() > 0 and d.atlas.get_width() <= 4096 and d.atlas.get_height() <= 4096, f + ": picture too large for the web")
		for s in (["body", "horn", "back", "mouth", "tail", "eyes"] if f.get_basename().is_valid_int() else ["body"]):      # skills grow from the parts of an Axie only
			check(d.spots.has(s), "%s: no place called %s" % [f, s])
		for k: String in d.anims:
			var a: RigData.Anim = d.anims[k]
			moves += 1
			check(a.at + a.t.size() <= d.rows and a.t[0] == 0.0 and absf(a.t[-1] - a.dur) < 0.001, "%s %s: moments" % [f, k])
			for i in a.t.size() - 1:
				check(a.t[i + 1] > a.t[i], "%s %s: time runs back" % [f, k])
	check(files.size() == Roster.ids().size() + Roster.rules().foes.size(), "one rig for every Axie and foe")

	var r := Rig.make("1353")
	r.face(1)
	check(r.scale.x < 0 and r.facing() > 0, "facing right mirrors the picture")
	r.face(1)
	check(r.scale.x < 0, "facing twice keeps the side")
	r.face(-1)
	check(r.scale.x > 0 and r.facing() < 0, "facing left is the picture as drawn")
	var ends := []
	r.ended.connect(func(a: String) -> void: ends.append(a))
	r.play("attack/melee/horn-gore", false)
	for i in 60:
		r.tick(1.0 / 60.0)
	check(ends == ["attack/melee/horn-gore"] and r.anim == Rig.IDLE, "an attack ends once, then idles")
	r.play("activity/victory-pose-back-flip", false, "")
	for i in 200:
		r.tick(1.0 / 60.0)
	check(ends.size() == 2 and r.anim == "activity/victory-pose-back-flip", "a held pose stays and ends once")
	r.free()
	print("rig files: %d rigs, %d animations" % [files.size(), moves])
	quit(1 if bad else 0)
