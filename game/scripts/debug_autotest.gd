extends Node
## Dev-only smoke test. Run the game with:  -- --autotest=<folder>
## Plays a full crop loop through real input events (till, plant, water, sleep, harvest),
## saves screenshots and a log, then quits.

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
	await _shot("01_wake_up")
	main.camera.zoom = 5.5

	# Day 1: till, plant, water 6 tiles in the column next to the path.
	for r in 6:
		var t := Vector2i(3, r)
		await _face(t)
		await _use_slot(0) # hoe
		await _use_slot(3 if r < 3 else 4) # turnip / carrot seeds
		await _use_slot(1) # watering can
	_log("day1 planted: " + str(main.plot.to_dict()))
	await _shot("02_planted_and_watered")

	for d in 3:
		await _sleep_and_wait(d == 0)
		for r in 6:
			await _face(Vector2i(3, r))
			await _use_slot(1)
		_log("day %d tiles: %s" % [Game.day, main.plot.to_dict()])
		if d == 1:
			await _shot("04_growing_day3")

	await _sleep_and_wait(false)
	_log("day %d ripe? %s" % [Game.day, [main.plot.is_ripe(Vector2i(3, 0)), main.plot.is_ripe(Vector2i(3, 5))]])
	await _face(Vector2i(3, 3))
	await _frames(5)
	await _shot("05_ripe_day5")
	for r in 6:
		await _face(Vector2i(3, r))
		var before: bool = main.plot.is_ripe(Vector2i(3, r))
		var tgt: Vector2i = main._target
		await _use_slot(2) # sickle (any item harvests ripe crops)
		_log("harvest r=%d target=%s ripe_before=%s ripe_after=%s" % [r, tgt, before, main.plot.is_ripe(Vector2i(3, r))])
	await _frames(20)
	await _shot("06_harvested")
	_log("inventory: %s energy=%d day=%d time=%s" % [Game.inventory, Game.energy, Game.day, Game.time_text()])

	# Evening lighting check
	Game.minutes = 19 * 60 + 30
	Game.time_changed.emit(Game.day, Game.minutes)
	await _frames(10)
	await _shot("07_evening")
	Game.minutes = 22 * 60
	Game.time_changed.emit(Game.day, Game.minutes)
	await _frames(10)
	await _shot("08_night")

	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


func _face(t: Vector2i) -> void:
	var p: CharacterBody3D = main.player
	p.global_position = main.plot.tile_center(t) + Vector3(0.5, -0.1, 0.0)
	p.velocity = Vector3.ZERO
	p.model.rotation.y = -PI / 2.0
	await _frames(3)


func _use_slot(slot: int) -> void:
	Game.select_slot(slot)
	await _frames(2)
	var expected: String = main.plot.action_for(main._target, Game.selected_item())
	var before := str(main.plot.to_dict()) + str(Game.inventory)
	await _press_use()
	if expected != "" and before == str(main.plot.to_dict()) + str(Game.inventory):
		_log("retry: '%s' on %s was dropped" % [expected, main._target])
		await _press_use()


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


func _sleep_and_wait(capture: bool) -> void:
	main.sleep(false)
	if capture:
		await _frames(75)
		await _shot("03_sleep_fade")
	while main._sleeping:
		await _frames(5)
	await _frames(10)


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
