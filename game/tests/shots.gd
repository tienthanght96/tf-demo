extends SceneTree
## Draws rigs at given moments into sheet pictures, for tools/check_rig.mjs to compare with the original Spine runtime.
## Job file: {cell, cols, rows, back, sheets: [{file, items: [{rig, anim, t, scale, x, y, right?}]}]}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var view := SubViewport.new()
	view.size = Vector2i(job.cell * job.cols, job.cell * job.rows)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var back := ColorRect.new()
	back.color = Color(job.back)
	back.size = view.size
	view.add_child(back)
	var stage := Node2D.new()
	view.add_child(stage)
	for sheet: Dictionary in job.sheets:
		for c in stage.get_children():
			c.free()
		for i in sheet.items.size():
			var it: Dictionary = sheet.items[i]
			var box := Control.new()
			box.clip_contents = true
			box.size = Vector2(job.cell, job.cell)
			box.position = Vector2(i % int(job.cols), i / int(job.cols)) * job.cell
			stage.add_child(box)
			var r := Rig.make(it.rig)
			r.scale = Vector2(it.scale, it.scale)
			r.position = Vector2(it.x, it.y)
			r.face(1.0 if it.get("right") else -1.0)
			r.play(it.anim, true, "", 0.0)
			r.tick(it.t)
			box.add_child(r)
		await process_frame
		RenderingServer.force_draw(false)      # not a wait for the next frame: on a busy desk the window counts as hidden and none ever comes
		var pic := view.get_texture().get_image()
		if str(sheet.file).ends_with(".png"):
			pic.save_png(sheet.file)
		else:
			pic.convert(Image.FORMAT_RGBA8)
			var f := FileAccess.open(sheet.file, FileAccess.WRITE)
			f.store_buffer(pic.get_data())
			f.close()
	print("GL DONE")
	quit()
