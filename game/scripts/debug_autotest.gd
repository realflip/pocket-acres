extends Node
## Dev-only smoke test. Run the game with:  -- --autotest=<folder>
## Milestone 4 run: title -> meet Hana -> feed (through the gate) -> pet -> sleep -> eggs + milk
## -> tooltip -> save/load -> new game. Simulated mouse input; screenshots + log, then quits.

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
	# Never touch the player's real save.
	Game.save_path = "user://autotest_save.json"
	Game.delete_save()
	Game.reset_all()
	_run.call_deferred()


func _run() -> void:
	main = get_tree().current_scene
	if "--touch" in OS.get_cmdline_user_args():
		await _run_touch()
		return
	await _frames(60)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	main.camera.zoom = 7.0

	# Hana puts 12 hay in the truck.
	Game.minutes = 9 * 60 + 30
	Game.time_changed.emit(Game.day, Game.minutes)
	await _frames(5)
	await _click_world(main.hana.position)
	await _wait_modal()
	for i in 5:
		if main.hud.is_modal_open():
			main.hud.modal.buttons["next"].pressed.emit()
			await _frames(5)
	await _frames(10)
	_log("hana gift -> truck cargo=%s carried=%d" % [Game.cargo, Game.carried_count()])
	_log("pumpkin by hand: '%s'" % Game.can_carry("pumpkin"))

	# Grab the wheelbarrow by the wheat field.
	await _click_world(main.barrow.position)
	await _wait_interact()
	_log("barrow held=%s capacity=%d" % [Game.barrow.held, Game.carry_capacity()])

	# Push it to the truck and unload the hay into it.
	await _click_world(main.truck.position + Vector3(-0.3, 0, 0))
	await _wait_modal()
	await _frames(10)
	await _shot("01_pushing_barrow_truck_panel")
	main.hud.modal.buttons["unload:hay"].pressed.emit()
	await _frames(10)
	_log("unloaded: hay=%d cargo=%s carried=%d/%d" % [Game.count("hay"), Game.cargo, Game.carried_count(), Game.carry_capacity()])
	main.hud.modal.buttons["close"].pressed.emit()
	await _frames(10)

	# Fill the hay feeder (through the gate). Look at it first so the click lands on screen.
	main.camera.focus_on(main.animals.FEEDER, 2.0)
	await _frames(50)
	await _click_world(main.animals.FEEDER)
	await _wait_interact()
	_log("feeder=%d hay left=%d in_pen=%s" % [Game.feeder, Game.count("hay"), main.animals.in_pen(main.player.global_position)])
	await _shot("02_feeder_filled")

	# Water trough running low -> marker -> refill.
	Game.water = 1
	main.animals.refresh()
	main.camera.focus_on(main.animals.TROUGH, 3.0)
	await _frames(40)
	await _shot("03_water_low")
	await _click_world(main.animals.TROUGH)
	await _wait_interact()
	_log("water refilled=%d" % Game.water)
	main.camera.focus_on(main.animals.TROUGH, 3.0)
	await _frames(40)
	await _shot("04_water_full")

	# Can't park with heavy hay; put it back in the truck, then park.
	_log("park with hay: '%s'" % Game.can_park())
	await _click_world(main.truck.position + Vector3(-0.3, 0, 0))
	await _wait_modal()
	await _frames(5)
	main.hud.modal.buttons["load_all:hay"].pressed.emit()
	await _frames(5)
	main.hud.modal.buttons["close"].pressed.emit()
	await _frames(5)
	main._do_interact({"kind": "barrow", "id": ""})
	await _frames(10)
	_log("parked: held=%s cargo=%s" % [Game.barrow.held, Game.cargo])

	# Chore click: camera pans, farmer stays.
	var before: Vector3 = main.player.global_position
	main.do_chore("water_trough")
	await _frames(60)
	var focus: Vector3 = main.camera._focus
	_log("chore focus dist to trough=%.2f farmer moved=%.2f" % [Vector2(focus.x - main.animals.TROUGH.x, focus.z - main.animals.TROUGH.z).length(), (main.player.global_position - before).length()])
	await _shot("05_chore_camera_focus")

	main.sleep(false)
	await _wait_sleep()
	_log("morning day %d eggs=%d daisy_ready=%s feeder=%d water=%d" % [Game.day, Game.eggs_waiting, Game.animals.cow_daisy.product_ready, Game.feeder, Game.water])
	await _click_world(main.animals.COOP_EGGS)
	await _wait_interact()
	_log("eggs by hand: egg=%d carried=%d/%d" % [Game.count("egg"), Game.carried_count(), Game.carry_capacity()])
	await _shot("06_morning")

	main.save_game()
	var b := JSON.stringify(Game.to_dict(main.plot.to_dict()))
	Game.barrow.held = true
	Game.water = 0
	Game.load_game()
	_log("save/load identical: %s" % (b == JSON.stringify(Game.to_dict(main.plot.to_dict()))))

	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


# ---------- touch run (with -- --touch) ----------
func _run_touch() -> void:
	await _frames(60)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(30)
	main.camera.zoom = 7.0
	_log("touch enabled=%s" % main.touch.enabled)
	await _shot("t01_touch_ui")

	# Joystick: push right for ~1 s.
	var c: Vector2 = main.touch.stick_base.get_global_rect().get_center()
	var p0: Vector3 = main.player.global_position
	_touch(0, c, true)
	await _frames(2)
	for i in 10:
		_drag_touch(0, c + Vector2(10.0 * (i + 1), 0))
		await _frames(1)
	await _frames(8)
	await _shot("t02_joystick")
	await _frames(40)
	_touch(0, c + Vector2(100, 0), false)
	await _frames(10)
	var d: Vector3 = main.player.global_position - p0
	_log("joystick moved %.2f (screen-right means +x,-z: %.2f, %.2f)" % [d.length(), d.x, d.z])

	# Walk to the field, then tap one tile with the hoe.
	main.camera.focus_on(main.plot.tile_center(Vector2i(3, 2)), 2.0)
	await _frames(60)
	await _click_world(main.plot.tile_center(Vector2i(3, 2)) + Vector3(0.9, 0, 0))
	await _wait_idle()
	Game.select_slot(0)
	await _tap_world(main.plot.tile_center(Vector2i(3, 0)))
	await _wait_idle()
	_log("tap tilled (3,0): %s prompt key=%s" % [main.plot.tiles[Vector2i(3, 0)].tilled, main.hud.prompt_key.text])

	# Long-press + drag over a 2x3 box.
	var a := _vp(main.plot.tile_center(Vector2i(2, 1)))
	var b := _vp(main.plot.tile_center(Vector2i(3, 3)))
	_touch(0, a, true)
	await _frames(40) # hold still -> selection starts
	for i in 8:
		_drag_touch(0, a.lerp(b, (i + 1) / 8.0))
		await _frames(2)
	await _shot("t03_longpress_select")
	_log("selecting=%s prompt='%s %s'" % [main._selecting, main.hud.prompt_key.text, main.hud.prompt_label.text])
	_touch(0, b, false)
	await _frames(3)
	await _wait_idle()
	_log("long-press tilled: %d" % _count("tilled"))

	# Pinch out to zoom in.
	var z0: float = main.camera.zoom
	var mid := Vector2(960, 540)
	_touch(0, mid - Vector2(60, 0), true)
	_touch(1, mid + Vector2(60, 0), true)
	await _frames(2)
	for i in 10:
		_drag_touch(1, mid + Vector2(60 + 20 * (i + 1), 0))
		await _frames(1)
	_touch(1, mid + Vector2(260, 0), false)
	_touch(0, mid - Vector2(60, 0), false)
	await _frames(10)
	_log("pinch zoom %.2f -> %.2f (tilled still %d)" % [z0, main.camera.zoom, _count("tilled")])

	# Zoom-out button + CART button (grab the wheelbarrow when next to it).
	var z1: float = main.camera.zoom
	_touch(0, main.touch.buttons["zoom_out"].get_global_rect().get_center(), true)
	_touch(0, main.touch.buttons["zoom_out"].get_global_rect().get_center(), false)
	await _frames(10)
	_log("zoom button %.2f -> %.2f" % [z1, main.camera.zoom])
	main.camera.zoom = 7.0
	await _frames(30)
	await _shot("t04_after")

	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


func _vp(world: Vector3) -> Vector2:
	return main.camera.unproject_position(world)


func _touch(index: int, vp_pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.pressed = pressed
	ev.position = get_viewport().get_screen_transform() * vp_pos
	Input.parse_input_event(ev)


func _drag_touch(index: int, vp_pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = get_viewport().get_screen_transform() * vp_pos
	Input.parse_input_event(ev)


func _tap_world(world: Vector3) -> void:
	var p := _vp(world)
	_touch(0, p, true)
	await _frames(4)
	_touch(0, p, false)
	await _frames(4)


func _wait_modal() -> void:
	var guard := 0
	while not main.hud.is_modal_open() and guard < 900:
		guard += 1
		await _frames(1)


func _wait_interact() -> void:
	await _frames(3)
	var guard := 0
	while (not main._interact.is_empty() or main.player.is_auto_walking()) and guard < 1500:
		guard += 1
		await _frames(1)
	await _frames(10)


func _motion_screen(vp_pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = get_viewport().get_screen_transform() * vp_pos
	ev.global_position = ev.position
	Input.parse_input_event(ev)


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
