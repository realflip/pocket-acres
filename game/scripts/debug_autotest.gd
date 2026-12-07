extends Node
## Dev-only smoke test. Run the game with:  -- --autotest=<folder>
## Plays a full crop loop with simulated MOUSE input (click, Shift+drag, click the house),
## plus one keyboard E action, saves screenshots and a log, then quits.

var out_dir := ""
var main: Node
var log_lines: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			out_dir = a.trim_prefix("--autotest=")
	if out_dir == "":
		queue_free()
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	main = get_tree().current_scene
	await _frames(40)
	main.camera.zoom = 7.0
	await _shot("01_wake_up")

	# Walk near the field with a plain ground click.
	await _click_world(main.plot.tile_center(Vector2i(3, 2)) + Vector3(0.9, 0, 0))
	await _wait_idle()

	# Day 1: Shift+drag an 8-tile box (cols 2-3, rows 0-3) with the hoe.
	Game.select_slot(0)
	await _drag(Vector2i(2, 0), Vector2i(3, 3), true)
	await _wait_idle()
	_log("tilled: %d" % _count("tilled"))
	# Seeds: turnips in rows 0-1, carrots in rows 2-3.
	Game.select_slot(3)
	await _drag(Vector2i(2, 0), Vector2i(3, 1), false)
	await _wait_idle()
	Game.select_slot(4)
	await _drag(Vector2i(2, 2), Vector2i(3, 3), false)
	await _wait_idle()
	# Water the whole box (drag starts outside the grid to test clamping).
	Game.select_slot(1)
	await _drag(Vector2i(1, -1), Vector2i(4, 4), false)
	await _wait_idle()
	_log("planted: %d watered: %d" % [_count("crop"), _count("watered")])

	# Single click on a far tile: farmer should walk there and till it.
	Game.select_slot(0)
	await _click_tile(Vector2i(0, 9))
	await _wait_idle()
	_log("far click tilled (0,9): %s" % main.plot.tiles[Vector2i(0, 9)].tilled)
	await _shot("03_after_far_click")

	# Keyboard path still works: face a tile and press E.
	await _face(Vector2i(3, 6))
	await _press_use()
	_log("keyboard E tilled (3,6): %s" % main.plot.tiles[Vector2i(3, 6)].tilled)

	# Click the farmhouse steps to go to bed.
	await _click_world(main.HOUSE_DOOR)
	await _wait_sleep()
	_log("slept via click -> day %d" % Game.day)

	for d in 3:
		Game.select_slot(1)
		await _drag(Vector2i(2, 0), Vector2i(3, 3), false)
		await _wait_idle()
		if d == 1:
			await _shot("04_growing")
		main.sleep(false)
		await _wait_sleep()
	_log("day %d inventory before harvest: %s" % [Game.day, Game.inventory])
	Game.select_slot(2)
	await _drag(Vector2i(2, 0), Vector2i(3, 3), false, true)
	await _wait_idle()
	await _frames(15)
	await _shot("06_harvested")
	_log("inventory: %s energy=%d day=%d" % [Game.inventory, Game.energy, Game.day])

	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


# ---------- simulated mouse ----------
func _screen_pos(world: Vector3) -> Vector2:
	var vp: Vector2 = main.camera.unproject_position(world)
	return get_viewport().get_screen_transform() * vp


func _motion(world: Vector3, shift: bool) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _screen_pos(world)
	ev.global_position = ev.position
	ev.shift_pressed = shift
	Input.parse_input_event(ev)


func _button(world: Vector3, pressed: bool, shift: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = _screen_pos(world)
	ev.global_position = ev.position
	ev.shift_pressed = shift
	Input.parse_input_event(ev)


func _click_world(world: Vector3) -> void:
	_motion(world, false)
	await _frames(2)
	_button(world, true, false)
	await _frames(2)
	_button(world, false, false)
	await _frames(3)


func _click_tile(t: Vector2i) -> void:
	await _click_world(main.plot.tile_center(t))


func _tile_world(t: Vector2i) -> Vector3:
	return main.plot.origin + Vector3((t.x + 0.5) * 0.5, 0.0, (t.y + 0.5) * 0.5)


func _drag(a: Vector2i, b: Vector2i, screenshot: bool, ripe_shot: bool = false) -> void:
	var wa := _tile_world(a)
	var wb := _tile_world(b)
	_motion(wa, true)
	await _frames(2)
	_button(wa, true, true)
	await _frames(2)
	for i in 6:
		_motion(wa.lerp(wb, (i + 1) / 6.0), true)
		await _frames(2)
	if screenshot:
		await _shot("02_shift_drag_selection")
	if ripe_shot:
		await _shot("05_ripe_selected")
	_button(wb, false, true)
	await _frames(3)
	_log("drag %s..%s queued %d jobs (%s)" % [a, b, main.job_queue.size(), Game.selected_item()])


func _wait_idle() -> void:
	await _frames(4)
	var guard := 0
	while (not main.job_queue.is_empty() or main.player.is_auto_walking()) and guard < 2400:
		guard += 1
		await _frames(1)
	await _frames(10)


func _wait_sleep() -> void:
	var guard := 0
	while not main._sleeping and guard < 600:
		guard += 1
		await _frames(1)
	while main._sleeping:
		await _frames(5)
	await _frames(10)


# ---------- keyboard ----------
func _face(t: Vector2i) -> void:
	var p: CharacterBody3D = main.player
	p.global_position = main.plot.tile_center(t) + Vector3(0.5, -0.1, 0.0)
	p.velocity = Vector3.ZERO
	p.model.rotation.y = -PI / 2.0
	# Park the mouse off the field so the keyboard target is used.
	_motion(main.plot.tile_center(t) + Vector3(3, 0, -3), false)
	await _frames(4)


func _press_use() -> void:
	var ev := InputEventAction.new()
	ev.action = "use"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var up := InputEventAction.new()
	up.action = "use"
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(24)


# ---------- util ----------
func _count(key: String) -> int:
	var n := 0
	for t in main.plot.tiles:
		var d: Dictionary = main.plot.tiles[t]
		if key == "crop":
			n += 1 if d.crop != "" else 0
		elif d.get(key, false):
			n += 1
	return n


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	_log("%s player=%s day=%d %s" % [name, main.player.global_position, Game.day, Game.time_text()])


func _log(s: String) -> void:
	log_lines.append(s)
	print("[autotest] ", s)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
