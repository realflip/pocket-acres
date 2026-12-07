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
	await _frames(60)
	await _shot("01_title")
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	main.camera.zoom = 7.0

	# Meet Hana (she visits 9-5).
	Game.minutes = 9 * 60 + 30
	Game.time_changed.emit(Game.day, Game.minutes)
	await _frames(5)
	await _click_world(main.hana.position)
	await _wait_modal()
	await _frames(20)
	await _shot("02_hana_dialogue")
	for i in 4:
		if main.hud.is_modal_open():
			main.hud.modal.buttons["next"].pressed.emit()
			await _frames(5)
	await _frames(10)
	_log("hana met=%s hearts=%d hay=%d" % [Game.hana.met, Game.hana.hearts, Game.count("hay")])

	# Empty trough shows a floating hay marker; then use the chore shortcut to feed.
	main.camera.target = null
	main.camera._focus = main.animals.TROUGH + Vector3(0.6, 0, 0.6)
	await _frames(20)
	await _shot("03a_trough_empty")
	main.camera.target = main.player
	main.do_chore("feed")
	await _wait_interact()
	_log("trough=%d hay=%d player=%s in_pen=%s" % [Game.trough, Game.count("hay"), main.player.global_position, main.animals.in_pen(main.player.global_position)])
	main.camera.target = null
	main.camera._focus = main.animals.TROUGH + Vector3(0.6, 0, 0.6)
	await _frames(20)
	await _shot("03_trough_filled")
	main.camera.target = main.player

	# Pet a hen and a cow.
	for id in ["hen_pip", "cow_daisy"]:
		await _click_world(main.animals.position_of(id))
		await _wait_interact()
		await _frames(20)
		_log("%s petted=%s hearts=%d" % [id, Game.animals[id].petted, Game.animals[id].hearts])
	await _shot("04_petting")

	# Hover a hotbar slot to show its tooltip.
	var slot: Control = main.hud.slots[3]
	_motion_screen(slot.get_global_rect().get_center())
	await _frames(10)
	await _shot("05_tooltip")
	_log("tooltip visible=%s title=%s" % [main.hud.tip.visible, main.hud.tip_title.text])
	_motion_screen(Vector2(960, 500))
	await _frames(5)

	# Sleep: fed animals produce overnight.
	main.sleep(false)
	await _wait_sleep()
	_log("morning day %d eggs_waiting=%d daisy_ready=%s trough=%d" % [Game.day, Game.eggs_waiting, Game.animals.cow_daisy.product_ready, Game.trough])
	main.camera.zoom = 6.0
	await _click_world(main.animals.COOP_EGGS)
	await _frames(30)
	await _shot("06_morning_eggs_milk")
	await _wait_interact()
	await _click_world(main.animals.position_of("cow_daisy"))
	await _wait_interact()
	await _frames(20)
	_log("collected: egg=%d milk=%d chores=%s" % [Game.count("egg"), Game.count("milk"), Game.chores])
	await _shot("07_after_collecting")

	# Save / load round trip (now with animals + Hana).
	main.save_game()
	var before := JSON.stringify(Game.to_dict(main.plot.to_dict()))
	Game.animals.cow_daisy.hearts = 0
	Game.hana.hearts = 0
	Game.load_game()
	var after := JSON.stringify(Game.to_dict(main.plot.to_dict()))
	_log("save/load identical: %s" % (before == after))

	# New game: wipes the save and reloads the scene straight into a fresh farm.
	main.new_game()
	await _frames(30)
	main = get_tree().current_scene
	await _frames(30)
	_log("new game: day=%d coins=%d hay=%d hana_met=%s has_save=%s title=%s" % [Game.day, Game.coins, Game.count("hay"), Game.hana.met, Game.has_save(), main.title_layer != null])
	await _shot("08_new_game")

	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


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
