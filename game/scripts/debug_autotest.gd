extends Node
## Dev-only smoke test. Run the game with:  -- --autotest=<folder>
## Plays grow -> harvest -> load truck -> market (sell/buy) -> home -> plant -> save/load
## with simulated mouse input; saves screenshots and a log, then quits.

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
	_run.call_deferred()


func _run() -> void:
	main = get_tree().current_scene
	await _frames(40)
	main.camera.zoom = 7.0
	await _shot("01_wake_up_chores")

	# Walk near the field with a plain ground click, then farm 8 tiles of turnips.
	await _click_world(main.plot.tile_center(Vector2i(3, 2)) + Vector3(0.9, 0, 0))
	await _wait_idle()
	for step in [[0, "hoe"], [3, "turnip"], [1, "water"]]:
		Game.select_slot(step[0])
		await _drag(Vector2i(2, 0), Vector2i(3, 3), false)
		await _wait_idle()
	_log("day1 tilled=%d planted=%d watered=%d coins=%d chores=%s" % [_count("tilled"), _count("crop"), _count("watered"), Game.coins, Game.chores])

	for d in 2:
		main.sleep(false)
		await _wait_sleep()
		Game.select_slot(1)
		await _drag(Vector2i(2, 0), Vector2i(3, 3), false)
		await _wait_idle()
	main.sleep(false)
	await _wait_sleep()
	_log("day %d ripe=%s" % [Game.day, main.plot.is_ripe(Vector2i(2, 0))])
	Game.select_slot(2)
	await _drag(Vector2i(2, 0), Vector2i(3, 3), false)
	await _wait_idle()
	await _frames(20)
	_log("harvested: %s" % Game.inventory)
	await _shot("02_harvest_basket")

	# Market trip: click the truck (farmer walks over and the panel opens).
	Game.minutes = 9 * 60
	Game.time_changed.emit(Game.day, Game.minutes)
	await _click_world(main.truck.position + Vector3(-0.3, 0, 0))
	var guard := 0
	while not main.hud.is_modal_open() and guard < 900:
		guard += 1
		await _frames(1)
	await _frames(10)
	await _shot("03_truck_panel")
	main.hud.modal.buttons["load_all:turnip"].pressed.emit()
	await _frames(10)
	_log("loaded: cargo=%s basket=%s" % [Game.cargo, Game.inventory])
	await _shot("04_truck_loaded")
	var t0 := Game.minutes
	main.hud.modal.buttons["drive"].pressed.emit()
	guard = 0
	while not (main.hud.is_modal_open() and main.hud.modal.has_method("_sell_everything")) and guard < 900:
		guard += 1
		await _frames(1)
	await _frames(45)
	await _shot("05_market")
	var coins_before := Game.coins
	main.hud.modal.buttons["sell_all"].pressed.emit()
	await _frames(5)
	main.hud.modal.buttons["buy5:seed_wheat"].pressed.emit()
	await _frames(5)
	main.hud.modal.buttons["buy1:seed_pumpkin"].pressed.emit()
	await _frames(10)
	_log("market: coins %d -> %d cargo=%s" % [coins_before, Game.coins, Game.cargo])
	await _shot("06_market_after")
	main.hud.modal.buttons["home"].pressed.emit()
	guard = 0
	while (main._on_trip or main.hud.is_modal_open()) and guard < 900:
		guard += 1
		await _frames(1)
	await _frames(30)
	_log("home: time %s -> %s, inventory=%s cargo=%s" % [Game.time_text(t0), Game.time_text(), Game.inventory, Game.cargo])
	await _shot("07_back_home")

	# Plant the wheat we bought.
	await _click_world(main.plot.tile_center(Vector2i(1, 1)) + Vector3(1.6, 0, 0))
	await _wait_idle()
	Game.select_slot(0)
	await _drag(Vector2i(0, 0), Vector2i(1, 2), false)
	await _wait_idle()
	Game.select_slot(5)
	await _drag(Vector2i(0, 0), Vector2i(1, 2), false)
	await _wait_idle()
	_log("wheat planted: %d tiles with crop; seeds left=%d" % [_count("crop"), Game.count("seed_wheat")])
	await _shot("08_wheat_planted")

	# Save / load round trip.
	main.save_game()
	var before := JSON.stringify(Game.to_dict(main.plot.to_dict()))
	Game.coins = 0
	Game.inventory = {}
	main.plot.from_dict({})
	var plot_data := Game.load_game()
	main.plot.from_dict(plot_data)
	var after := JSON.stringify(Game.to_dict(main.plot.to_dict()))
	_log("save/load identical: %s" % (before == after))
	if before != after:
		_log("before=" + before)
		_log("after =" + after)
	Game.delete_save()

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
