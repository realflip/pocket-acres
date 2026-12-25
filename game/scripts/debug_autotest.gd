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
	Settings.skip_ask = true # (_test_9a checks the question itself)
	# Never touch the player's real save.
	Game.save_path = "user://autotest_save.json"
	Game.delete_save()
	if "--art" in OS.get_cmdline_user_args():
		# Art review: a laid-out blank farm (cabin, well, a row of every tree) and close-ups.
		Game.reset_all("blank")
		Game.layout.props = Game.layout.props.filter(func(p): return not (p.x >= 3 and p.x <= 20 and p.z >= 3 and p.z <= 22))
		for k in 8:
			Game.layout.props.append({"id": 900 + k, "kind": "tree", "x": 8 + k, "z": 13, "v": k})
		Game.layout.props.append({"id": 950, "kind": "well", "x": 15, "z": 9, "v": 0})
		Game.layout.props.append({"id": 951, "kind": "rock", "x": 8, "z": 11, "v": 0})
		Game.layout.house = {"x": 11, "z": 9, "rot": 0.0, "level": 1}
		Game.layout.setup_done = true
	elif "--build" in OS.get_cmdline_user_args():
		Game.reset_all("blank")
		# Keep the middle of the land clear so the scripted layout always fits.
		Game.layout.props = Game.layout.props.filter(func(p): return not (p.x >= 3 and p.x <= 20 and p.z >= 5 and p.z <= 22))
		Game.layout.props.append({"id": 999, "kind": "tree", "x": 11, "z": 15, "v": 0})
		Game.layout.props.append({"id": 998, "kind": "rock", "x": 16, "z": 9, "v": 1})
		Game.layout.props.append({"id": 996, "kind": "weed", "x": 16, "z": 10, "v": 0})
		# In the way of the cabin: placing it clears them for half the materials.
		Game.layout.props.append({"id": 995, "kind": "tree", "x": 9, "z": 9, "v": 1})
		Game.layout.props.append({"id": 994, "kind": "rock", "x": 8, "z": 10, "v": 0})
	else:
		Game.reset_all()
	_run.call_deferred()


func _run() -> void:
	main = get_tree().current_scene
	if "--touch" in OS.get_cmdline_user_args():
		await _run_touch()
		return
	if "--look" in OS.get_cmdline_user_args():
		await _run_look()
		return
	if "--only9a" in OS.get_cmdline_user_args(): # with --art: just the Dec 24 tester list (~1 min)
		Game.tutorial_step = -1
		await _frames(30)
		main.title_layer.get_child(0).continue_pressed.emit()
		await _frames(30)
		Game.minutes = 10 * 60
		Game.time_changed.emit(Game.day, Game.minutes)
		Game.clock_running = false
		await _test_9a()
		_finish()
		return
	for a in OS.get_cmdline_user_args(): # with --art: just some of the newest tests, e.g. --only=9b,9c
		if a.begins_with("--only="):
			Game.tutorial_step = -1
			await _frames(30)
			main.title_layer.get_child(0).continue_pressed.emit()
			await _frames(30)
			for n in a.trim_prefix("--only=").split(","):
				await call("_test_" + n)
			_finish()
			return
	if "--art" in OS.get_cmdline_user_args():
		await _run_art()
		return
	if "--cinematic" in OS.get_cmdline_user_args():
		Game.tutorial_step = -1
		await _run_cinematic()
		return
	if "--vfx" in OS.get_cmdline_user_args():
		Game.tutorial_step = -1
		await _run_vfx()
		return
	if "--build" in OS.get_cmdline_user_args():
		await _run_build()
		return
	if "--seasons" in OS.get_cmdline_user_args():
		Game.tutorial_step = -1
		await _run_seasons()
		return
	if "--phase1" in OS.get_cmdline_user_args():
		await _run_phase1()
		return
	Game.tutorial_step = -1
	Game.feeder = 0 # this run tests filling the feeder
	await _frames(60)
	await _shot("s00_title")
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	main.camera.zoom = 7.0
	if not Game.is_blank():
		var nt: int = main.farm.find_children("Tree8d_*", "", false, false).size()
		var old_shown := 0
		for o in main.farm.find_children("Old_A_tree_*", "", false, false):
			old_shown += 1 if (o as Node3D).visible else 0
		_log("8d starter trees: new=%d old still shown=%d" % [nt, old_shown])
		main.camera.target = null
		main.camera._focus = Vector3(-2.0, 0.6, -4.5)
		await _frames(20)
		await _shot("s00_starter_trees")
		main.camera.target = main.player
		await _frames(10)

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
	_log("two pumpkins by hand: '%s'" % Game.can_carry("pumpkin", 2))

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
	_log("barrow load before park: hay=%d" % Game.count("hay"))
	await _click_world(main.truck.position + Vector3(-0.3, 0, 0))
	await _wait_modal()
	await _frames(5)
	main.hud.modal.buttons["load:hay"].pressed.emit() # amount starts at All
	await _frames(5)
	main.hud.modal.buttons["close"].pressed.emit()
	await _frames(5)
	main._do_interact({"kind": "barrow", "id": ""})
	await _frames(10)
	_log("parked: held=%s cargo=%s" % [Game.barrow.held, Game.cargo])
	# Park a full barrow: the load stays in it, then comes back when grabbed.
	main._do_interact({"kind": "barrow", "id": ""})
	Game.add_item("hay", 5)
	Game.add_item("turnip", 3)
	main._do_interact({"kind": "barrow", "id": ""})
	await _frames(5)
	_log("park full: held=%s hands=%d barrow_load=%s" % [Game.barrow.held, Game.carried_count(), Game.barrow.load])
	main._do_interact({"kind": "barrow", "id": ""})
	await _frames(5)
	_log("grab again: held=%s hay=%d turnip=%d load=%s" % [Game.barrow.held, Game.count("hay"), Game.count("turnip"), Game.barrow.load])
	Game.remove_item("hay", 5)
	Game.remove_item("turnip", 3)
	main._do_interact({"kind": "barrow", "id": ""})
	await _frames(5)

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
	var j0: Dictionary = JSON.parse_string(b)
	var j1: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(main.plot.to_dict())))
	for k in j0:
		if JSON.stringify(j0[k]) != JSON.stringify(j1.get(k)):
			_log("  differs at %s: %s  vs  %s" % [k, JSON.stringify(j0[k]).left(300), JSON.stringify(j1.get(k)).left(300)])

	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


# ---------- look run (with -- --look): overview + close-up screenshots ----------
func _run_look() -> void:
	Game.tutorial_step = -1
	await _frames(40)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	_decorate_farm()
	Game.minutes = 8 * 60 + 30
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.clock_running = false
	var shots := [
		# name, focus (Godot), zoom, hud
		["l01_overview_hud", Vector3(0.5, 0.4, -0.3), 16.6, true],
		["l02_overview_clean", Vector3(0.5, 0.4, -0.3), 16.6, false],
		["l03_house", Vector3(1.5, 0.8, -5.3), 6.0, false],
		["l04_barn_wheat", Vector3(-4.0, 0.6, -1.0), 7.5, false],
		["l05_pen", Vector3(4.0, 0.4, 4.8), 6.5, false],
	]
	for sh in shots:
		main.hud.visible = sh[3]
		main.camera.target = null
		main.camera._focus = sh[1]
		main.camera.zoom = sh[2]
		main.camera.size = sh[2]
		await _frames(25)
		await _shot(sh[0])
	_finish()


## Art review (with -- --art): the cabin at each level, every tree, each farmer outfit,
## the mailbox and notice board, the tractor, a winter look and an overview.
func _run_art() -> void:
	Game.tutorial_step = -1
	await _frames(30)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(30)
	Game.minutes = 10 * 60
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.clock_running = false
	main.hud.visible = false
	main.camera.min_zoom = 1.5
	var hs: Dictionary = Game.layout.house
	var hw := Game.tile_world(hs.x, hs.z)
	for lvl in [1, 2, 3]:
		hs.level = lvl
		main.world.refresh_house()
		await _frames(6)
		_focus(hw + Vector3(0, 0.9, 0.3), 5.0)
		await _frames(20)
		await _shot("a_house_%d" % lvl)
		_log("house level %d nodes=%d chimneys=%d" % [lvl, main.world.house_node.find_children("*", "", true, false).size(), main.world.house_node.find_children("ChimneyTop", "Marker3D", true, false).size()])
	hs.level = 1
	hs.paint = 2
	main.world.refresh_house()
	await _frames(10)
	await _shot("a_house_1_painted")
	hs.erase("paint")
	main.world.refresh_house()
	_focus(Game.tile_world(11, 13) + Vector3(0, 0.9, 0), 6.0)
	await _frames(20)
	await _shot("a_trees")
	var p = main.player
	p.global_position = Game.tile_world(14, 11) + Vector3(0, 0.05, 0)
	for o in ["a", "b", "c", "d"]:
		Game.set_look(o, "m" if o in ["a", "b"] else "f")
		await _frames(4)
		p.model.rotation.y = 0.5
		_focus(p.global_position + Vector3(0, 0.45, 0), 2.4)
		await _frames(20)
		await _shot("a_farmer_%s" % o)
		_log("farmer %s hat pivot=%s" % [o, p.chibi.find_child("HatPivot", true, false) != null])
	await _test_held_art(p)
	# build-8z: the basket in the empty hand.
	var keep_inv: Dictionary = Game.inventory.duplicate(true)
	Game.add_item("carrot", 3)
	Game.add_item("tomato", 3)
	Game.put_away()
	p._refresh_held()
	for yaw in [0.5, -0.9]:
		p.model.rotation.y = yaw
		_focus(p.global_position + Vector3(0, 0.4, 0), 2.2)
		await _frames(20)
		await _shot("a_basket_%s" % ("front" if yaw > 0.0 else "side"))
	_log("8z basket art: held=%s" % p.held_id)
	Game.inventory = keep_inv
	Game.select_slot(0)
	p._refresh_held()
	await _test_motions_art(p)
	await _test_crops_art(p)
	await _test_garden_art()
	await _test_pond_art()
	_test_ui_sounds_8b()
	await _test_train_traffic_art()
	await _test_8w()
	await _test_8d_art(p)
	Game.set_look("a", "m")
	await _frames(4)
	p.model.rotation.y = 0.5
	_focus(p.global_position + Vector3(0, 0.4, 0), 7.5)
	await _frames(20)
	await _shot("a_farmer_game_zoom")
	var tr: Node3D = load("res://scripts/tractor.gd").new()
	main.add_child(tr)
	tr.position = Game.tile_world(15, 12)
	tr.rotation.y = 0.6
	_focus(tr.position + Vector3(0, 0.4, 0), 3.0)
	await _frames(20)
	await _shot("a_tractor")
	tr.queue_free()
	await _test_vehicles_8e_art()
	_focus(main.world.mailbox_pos + Vector3(-0.2, 0.6, 0), 3.4)
	await _frames(20)
	await _shot("a_mailbox_board")
	_focus(Vector3(0, 0.3, 1.0), 15.0)
	await _frames(25)
	await _shot("a_overview")
	# build-8d: autumn (the fields for sale, the wheat and the grass are a little brighter now).
	Game.day = Game.season_days * 2 + 4
	Game.day_started.emit(Game.day)
	await _frames(30)
	await _shot("a_autumn")
	_focus(Game.tile_world(8, 8) + Vector3(0, 0.3, 0), 7.0)
	await _frames(20)
	await _shot("a_autumn_fields")
	_log("8d autumn: season=%s" % Game.season())
	Game.day = Game.season_days * 3 + 4
	Game.day_started.emit(Game.day)
	await _frames(30)
	_focus(hw + Vector3(0, 0.6, 2.5), 8.0)
	await _frames(20)
	await _shot("a_winter")
	var wp := _ponds()
	if not wp.is_empty():
		var wn := _pond_node(wp[0])
		_focus(main.world.piece_center(wp[0]) + Vector3(0, 0.2, 0), 3.2)
		await _frames(20)
		await _shot("a_duck_pond_winter")
		_log("8d frozen pond: frozen=%s ducks=%d" % [wn.is_frozen() if wn else false, wn.ducks_out() if wn else -1])
	_log("art review done: season=%s roofs=%d snow roof=%s" % [Game.season(), FarmPieces.roof_mats.size(), FarmPieces.roof_mats[0].albedo_color if not FarmPieces.roof_mats.is_empty() else "-"])
	_finish()


## Plant a lived-in field for showcase shots/clips (not saved).
func _decorate_farm() -> void:
	var data := {}
	var crops := ["turnip", "carrot", "wheat", "pumpkin"]
	for c in 4:
		for r in 13:
			if r == 12:
				continue
			var crop: String = crops[(c + r / 4) % 4]
			var days: int = Game.CROPS[crop].days
			data["%d,%d" % [c, r]] = {"watered": (r % 3) != 0, "crop": crop, "age": clampi(days - (r % 3), 0, days)}
	main.plot.from_dict(data)
	Game.feeder = 6
	Game.water = 6
	Game.cargo = {"pumpkin": 6, "turnip": 8}
	Game.cargo_changed.emit()
	main.animals.refresh()


func _finish() -> void:
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	get_tree().quit()


# ---------- cinematic (with -- --cinematic, record using --write-movie) ----------
func _run_cinematic() -> void:
	await _frames(5)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(2)
	_decorate_farm()
	Game.minutes = 17 * 60 + 20
	Game.time_changed.emit(Game.day, Game.minutes)
	main.player.global_position = main.plot.tile_center(Vector2i(3, 2)) + Vector3(0.9, -0.1, 0)
	# Shot 1: wide drift over the farm, no HUD.
	main.hud.visible = false
	main.camera.target = null
	main.camera.zoom = 15.0
	main.camera.size = 15.0
	main.camera._focus = Vector3(-3.5, 0.4, 2.5)
	var title := _title_card()
	for i in 150:
		var t := i / 150.0
		main.camera._focus = Vector3(-3.5, 0.4, 2.5).lerp(Vector3(2.0, 0.4, -2.0), t)
		main.camera.zoom = lerpf(15.0, 10.0, t)
		await _frames(1)
	# Shot 2: gameplay, HUD on: shift-drag harvest the ripe column.
	main.hud.visible = true
	main.camera.target = main.player
	main.camera.zoom = 6.0
	main.camera.size = 6.0
	main.camera._focus = main.player.global_position
	Game.select_slot(2)
	var ripe: Array[Vector2i] = []
	for r in 12:
		if main.plot.is_ripe(Vector2i(3, r)):
			ripe.append(Vector2i(3, r))
	main.start_jobs(ripe.slice(0, 5), "sickle")
	await _frames(190)
	# Shot 3: the truck heads to market.
	main.hud.visible = false
	main.camera.target = null
	main.camera._focus = main.truck.position + Vector3(0.5, 0.3, 0)
	main.camera.zoom = 7.0
	main.truck.drive_away(3.5)
	for i in 110:
		main.camera._focus = main.camera._focus.lerp(main.truck.position + Vector3(0, 0.3, 0), 0.05)
		if i == 50:
			var tw := create_tween()
			tw.tween_property(title, "modulate:a", 1.0, 0.8)
		await _frames(1)
	await _frames(40)
	get_tree().quit()


func _title_card() -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -500
	box.offset_right = 500
	box.offset_top = -120
	box.offset_bottom = 120
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.modulate.a = 0.0
	layer.add_child(box)
	var logo := Label.new()
	logo.text = "Pocket Acres"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font", UiKit.font(true))
	logo.add_theme_font_size_override("font_size", 110)
	logo.add_theme_color_override("font_color", Color("ffd65a"))
	logo.add_theme_color_override("font_outline_color", Color("b5571a"))
	logo.add_theme_constant_override("outline_size", 26)
	box.add_child(logo)
	var sub := UiKit.label("devlog #1  ·  a cozy little farm", 34, Color("fff7e8"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_outline_color", UiKit.BROWN)
	sub.add_theme_constant_override("outline_size", 10)
	box.add_child(sub)
	return box


# ---------- touch run (with -- --touch) ----------
func _run_vfx() -> void:
	await _frames(20)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	main.hud.visible = false
	main.camera.target = null
	main.camera.zoom = 4.0
	main.camera.size = 4.0
	var c: Vector3 = main.plot.tile_center(Vector2i(1, 6))
	main.camera._focus = c
	main.player.global_position = c + Vector3(1.2, 0, 1.2)
	await _frames(20)
	for i in 2:
		Vfx.dust(main, c + Vector3(0, 0, -1.0))
		Vfx.splash(main, c + Vector3(0, 0, -0.3))
		Vfx.leaves(main, c + Vector3(0, 0, 0.4))
		Vfx.sparkle(main, c + Vector3(0, 0, 1.1))
		Vfx.float_text(main, c + Vector3(-0.8, 0, 0.3), "+1 Turnip")
		await _frames(7 if i == 0 else 14)
		await _shot("v%d_effects" % i)
		await _frames(40)
	_finish()


# ---------- phase 3a step 1: blank canvas + Build mode ----------
func _tile(i: int, j: int) -> Vector3:
	return Game.tile_world(i, j)


func _drag_world(a: Vector3, b: Vector3, steps: int = 10) -> void:
	_motion(a, false)
	await _frames(2)
	_button(a, true, false)
	await _frames(2)
	for k in steps:
		_motion(a.lerp(b, (k + 1) / float(steps)), false)
		await _frames(2)
	_button(b, false, false)
	await _frames(4)


func _run_build() -> void:
	Game.garden_side = 4 # (these tests were laid out on a 4 x 4 garden; _test_8z checks the real limit)
	await _frames(20)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	var b = main.build
	_log("blank start: active=%s setup=%s props=%d hud_visible=%s" % [b.active, b.first_setup, Game.layout.props.size(), main.hud.visible])
	var wells: Array = Game.layout.props.filter(func(p): return p.kind == "well")
	_log("well: %s nodes=%d" % [wells, main.world.find_children("Well", "", true, false).size()])
	main.camera._focus = Vector3(0, 0, 2.5)
	main.camera.zoom = 15.0
	main.camera.size = 15.0
	await _frames(20)
	await _shot("b01_setup_start")
	var wz0: float = main.camera.zoom
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = get_viewport().get_visible_rect().get_center()
	Input.parse_input_event(wheel)
	await _frames(3)
	_log("wheel zoom %.2f -> %.2f" % [wz0, main.camera.zoom])
	main.camera.zoom = 15.0
	main.camera.size = 15.0
	await _frames(10)

	# Cabin: hover a bad spot (edge) then place in the middle.
	b.select_tool("house")
	await _click_world(_tile(12, 0))
	_log("house on edge: placed=%s status='%s'" % [not Game.layout.house.is_empty(), b._status.text])
	b.rotate_house()
	b.rotate_house() # face south (+z)
	for spot in [Vector2i(12, 8), Vector2i(10, 8), Vector2i(14, 8), Vector2i(9, 9), Vector2i(15, 9)]:
		await _click_world(_tile(spot.x, spot.y))
		if not Game.layout.house.is_empty():
			break
	_log("house=%s door=%s '%s' lumber=%d stone=%d" % [Game.layout.house, main.house_door, b._status.text, Game.count("lumber"), Game.count("stone")])
	# You choose where the old well goes: first on the gate (refused), then near the field.
	_log("after cabin: tool=%s can finish=%s '%s'" % [b.tool, b._can_finish(), b._missing_text()])
	await _click_world(_tile(12, 16))
	_log("well on the gate: '%s' wells=%d" % [b._status.text, Game.layout.props.filter(func(p): return p.kind == "well").size()])
	await _click_world(_tile(9, 17))
	b.select_tool("well")
	await _click_world(_tile(8, 16))
	_log("well placed then moved: %s tool=%s" % [Game.layout.props.filter(func(p): return p.kind == "well"), b.tool])

	# Road from the south edge up to the cabin.
	b.select_tool("road")
	await _drag_world(_tile(12, 16), _tile(12, 11), 8)
	# A simulated drag can skip a tile when frames run slow: paint any gaps directly.
	var missed := 0
	for z in range(11, 17):
		if not Game.layout.roads.has(main.world.tile_key(Vector2i(12, z))):
			missed += 1
			b._painted.clear()
			b._paint(Vector2i(12, z))
	_log("roads=%d (drag missed %d)" % [Game.layout.roads.size(), missed])
	# Stone path beside it, then erase one tile.
	b.select_tool("path")
	await _drag_world(_tile(13, 10), _tile(15, 10), 6)
	b.select_tool("erase")
	await _click_world(_tile(15, 10))
	_log("after path+erase roads=%d" % Game.layout.roads.size())

	# Truck stop: first on grass (refused), then on the road.
	b.select_tool("stop")
	await _click_world(_tile(8, 8))
	_log("stop on grass: %s '%s'" % [Game.layout.stop, b._status.text])
	await _click_world(_tile(12, 13))
	_log("stop=%s truck at %s route=%d" % [Game.layout.stop, main.truck.park_pos, main.world.road_route(Vector2i(12, 13)).size()])

	# Field: too big first, then 4 x 4.
	b.select_tool("field")
	await _drag_world(_tile(7, 11), _tile(10, 16), 10)
	_log("field too big: %s '%s'" % [Game.fields(), b._status.text])
	await _drag_world(_tile(7, 12), _tile(10, 15), 8)
	_log("field=%s plot=%dx%d origin=%s" % [Game.fields(), main.plot.cols, main.plot.rows, main.plot.origin])

	# Buy the north-west corner parcel; roads can't go on land you don't own.
	b.select_tool("road")
	await _click_world(_tile(2, 2))
	_log("road on unowned: '%s'" % b._status.text)
	Game.coins = 7100
	b.select_tool("land")
	await _frames(5)
	await _shot("b02a_land_for_sale")
	await _click_world(_tile(2, 2))
	_log("corner parcel first: pending=%d '%s'" % [b._pending_parcel, b._status.text])
	await _click_world(_tile(2, 8))
	b._ok_btn.pressed.emit()
	await _frames(10)
	await _click_world(_tile(2, 2))
	b._ok_btn.pressed.emit()
	await _frames(10)
	_log("bought parcel 0: owned=%s coins=%d tile(2,2) owned=%s" % [Game.layout.owned, Game.coins, Game.owned(Vector2i(2, 2))])
	b.select_tool("field")
	await _frames(10)
	await _shot("b02_layout_done")

	b._done_btn.pressed.emit()
	await _frames(20)
	_log("done: active=%s setup_done=%s clock=%s tutorial_active=%s" % [b.active, Game.layout.setup_done, Game.clock_running, main.tutorial.is_active()])
	# The reported bug: water the soil first, then plant. The "Water them" step must still finish.
	Game.tutorial_step = 4
	main.tutorial._show_step()
	await _frames(10)
	for t in [Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2)]:
		var d: Dictionary = main.plot.tiles[t]
		d.tilled = true
		d.watered = true
		d.crop = "turnip"
		main.plot._refresh(t)
	await _frames(20)
	_log("water-before-plant: tutorial step now %d (was 4)" % Game.tutorial_step)
	main.tutorial.skip()
	await _frames(10)

	# Farm the new field.
	Game.minutes = 9 * 60
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.select_slot(0)
	main.camera.zoom = 7.0
	await _click_tile(Vector2i(1, 1))
	await _wait_idle()
	_log("tilled (1,1)=%s player=%s" % [main.plot.tiles[Vector2i(1, 1)].tilled, main.player.global_position])
	await _drag(Vector2i(0, 2), Vector2i(3, 2), false)
	await _wait_idle()
	await _shot("b03_farming_new_field")

	# Market trip along the road.
	Game.cargo = {"turnip": 5}
	Game.cargo_changed.emit()
	main.player.global_position = main.truck.stand_pos + Vector3(0, 0.05, 0)
	main.drive_to_market()
	await _frames(25)
	main.hud.visible = false
	main.camera.target = null
	main.camera._focus = Vector3(0, 0, 8)
	await _frames(5)
	await _shot("b04_truck_on_road")
	main.hud.visible = true
	await _wait_modal()
	await _frames(30)
	_log("market open=%s truck_visible=%s" % [main.hud.is_modal_open(), main.truck.visible])
	var mk = main.hud.modal
	var lumber_before := Game.count("lumber")
	if mk and mk.buttons.has("qty:lumber"):
		Game.add_coins(500)
		_type_qty(mk, "qty:lumber", 10)
		mk.buttons["deal"].pressed.emit()
		await _frames(5)
		if mk.buttons.has("upgrade:hoe"):
			Game.add_coins(500)
			mk.buttons["upgrade:hoe"].pressed.emit()
			mk.buttons["deal"].pressed.emit()
			await _frames(5)
		await _shot("b04c_market_all_rows")
		Game.add_coins(4000)
		for k in 2:
			if mk.buttons.has("truck_upgrade"):
				mk.buttons["truck_upgrade"].pressed.emit()
				mk.buttons["deal"].pressed.emit()
				await _frames(5)
		_log("truck upgrades: level=%d capacity=%d" % [Game.truck_level(), Game.truck_capacity])
		_log("sell-back offers: %s; trade-in value=%d van price=%d" % [Game.sell_back_offers(), Game.trade_in_value(), Game.van_price()])
		if mk.buttons.has("sell_back:trailer"):
			var c0 := Game.coins
			mk.buttons["sell_back:trailer"].pressed.emit()
			mk.buttons["deal"].pressed.emit()
			await _frames(5)
			_log("sold trailer: capacity=%d coins +%d has_trailer=%s" % [Game.truck_capacity, Game.coins - c0, Game.has_trailer()])
			if mk.buttons.has("truck_upgrade"):
				mk.buttons["truck_upgrade"].pressed.emit()
				mk.buttons["deal"].pressed.emit()
				await _frames(5)
		Game.add_coins(7000)
		await _frames(2)
		mk._refresh()
		await _frames(2)
		_log("van offered: %s" % mk.buttons.has("van"))
		await _shot("b25_depot_van")
		if mk.buttons.has("van"):
			var c1 := Game.coins
			mk.buttons["van"].pressed.emit()
			mk.buttons["deal"].pressed.emit()
			await _frames(5)
			_log("van: kind=%s capacity=%d trip=%d min paid=%d level=%d has_trailer=%s" % [Game.truck_kind, Game.truck_capacity, Game.travel_minutes(), c1 - Game.coins, Game.truck_level(), Game.has_trailer()])
	await _shot("b04b_hardware_store")
	_log("hardware: lumber in truck=%d" % Game.cargo_count("lumber"))
	main.drive_home()
	var guard := 0
	while main._on_trip and guard < 600:
		guard += 1
		await _frames(1)
	_log("home: truck=%s park=%s lumber %d -> %d" % [main.truck.position, main.truck.park_pos, lumber_before, Game.count("lumber")])
	_focus(main.truck.position, 5.0)
	await _frames(20)
	await _shot("b26_truck_parked")
	main.camera.target = main.player
	# Copper hoe: one swing tills 3 tiles in a row.
	_log("hoe level=%d name=%s" % [Game.tool_level("hoe"), Game.item_name("hoe")])
	Game.select_slot(0)
	var tb := 0
	for tt in main.plot.tiles:
		if main.plot.tiles[tt].tilled:
			tb += 1
	var e0 := Game.energy
	await _frames(30)
	var tj: Array[Vector2i] = [Vector2i(3, 6)]
	main.start_jobs(tj, "hoe")
	var gj := 0
	while not main.job_queue.is_empty() and gj < 600:
		gj += 1
		await _frames(1)
	await _frames(20)
	var ta := 0
	for tt in main.plot.tiles:
		if main.plot.tiles[tt].tilled:
			ta += 1
	_log("copper hoe: tilled %d -> %d, energy used %d" % [tb, ta, e0 - Game.energy])
	await _shot("b14_copper_hoe")
	# Iron hoe: one swing tills the 3 x 3 square for 1 energy.
	Game.add_coins(1600)
	_log("iron hoe offered: %s; bought=%s level=%d name=%s icon=%s" % [Game.next_tool_upgrade("hoe").get("name", ""), Game.buy_tool_upgrade("hoe"), Game.tool_level("hoe"), Game.item_name("hoe"), Game.item_icon("hoe")])
	_log("after iron: next=%s" % [Game.next_tool_upgrade("hoe")])
	var tb2 := 0
	for tt in main.plot.tiles:
		if main.plot.tiles[tt].tilled:
			tb2 += 1
	var e1 := Game.energy
	var ij: Array[Vector2i] = []
	for tt in main.plot.tiles:
		if main.plot.in_greenhouse(tt) or tt.x < 1 or tt.y < 1:
			continue
		var all_free := true
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var n: Vector2i = tt + Vector2i(dx, dy)
				if not main.plot.tiles.has(n) or main.plot.tiles[n].tilled or main.plot.tiles[n].get("spr", 0) > 0:
					all_free = false
		if all_free:
			ij.append(tt)
			break
	_log("iron hoe target: %s (plot %dx%d)" % [ij, main.plot.cols, main.plot.rows])
	Game.select_slot(0)
	main.start_jobs(ij, "hoe")
	gj = 0
	while not main.job_queue.is_empty() and gj < 600:
		gj += 1
		await _frames(1)
	await _frames(20)
	var ta2 := 0
	for tt in main.plot.tiles:
		if main.plot.tiles[tt].tilled:
			ta2 += 1
	_log("iron hoe: tilled %d -> %d, energy used %d" % [tb2, ta2, e1 - Game.energy])
	await _shot("b21_iron_hoe")
	# Wheelbarrow tray: 40 -> 60.
	Game.add_coins(600)
	var cap0 := Game.barrow_capacity()
	_log("barrow tray: bought=%s capacity %d -> %d; again=%s" % [Game.buy_barrow_tray(), cap0, Game.barrow_capacity(), Game.buy_barrow_tray()])
	# Sprinklers: place from the hotbar; each morning they water the tiles around them.
	Game.add_item("sprinkler", 1)
	Game.add_item("sprinkler_q", 1)
	_log("hotbar with sprinklers: %s" % [Game.hotbar()])
	var sj: Array[Vector2i] = [Vector2i(1, 2)]
	main.start_jobs(sj, "sprinkler")
	var gk := 0
	while not main.job_queue.is_empty() and gk < 600:
		gk += 1
		await _frames(1)
	var qj: Array[Vector2i] = [Vector2i(4, 5)]
	main.start_jobs(qj, "sprinkler_q")
	gk = 0
	while not main.job_queue.is_empty() and gk < 600:
		gk += 1
		await _frames(1)
	for tt in main.plot.tiles:
		if main.plot.tiles[tt].get("spr", 0) == 0:
			main.plot.tiles[tt].tilled = true
			main.plot.tiles[tt].watered = false
	main.plot.grow_day()
	var mu: Dictionary = main.plot.morning_update(false)
	var wet_b := 0
	var wet_q := 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if main.plot.tiles.get(Vector2i(1, 2) + Vector2i(dx, dz), {}).get("watered", false):
				wet_b += 1
			if main.plot.tiles.get(Vector2i(4, 5) + Vector2i(dx, dz), {}).get("watered", false):
				wet_q += 1
	_log("sprinklers: spr=%d,%d sprinkled=%d basic wet=%d (4) quality wet=%d (8) left=%d,%d" % [main.plot.tiles[Vector2i(1, 2)].get("spr", 0), main.plot.tiles[Vector2i(4, 5)].get("spr", 0), mu.sprinkled, wet_b, wet_q, Game.count("sprinkler"), Game.count("sprinkler_q")])
	main.camera.target = null
	main.camera._focus = main.plot.tile_center(Vector2i(3, 4))
	main.camera.zoom = 5.0
	main.camera.size = 5.0
	await _frames(30)
	await _shot("b20_sprinklers")
	main.camera.target = main.player
	main.camera.target = null
	main.camera._focus = main.truck.position + Vector3(-0.5, 0, 0)
	main.camera.zoom = 6.0
	main.camera.size = 6.0
	await _frames(30)
	await _shot("b15_truck_trailer")
	main.camera.target = main.player

	# Re-enter Build mode with B and shrink the field from a corner.
	var ev := InputEventKey.new()
	ev.keycode = KEY_B
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(10)
	_log("B -> build active=%s clock=%s" % [b.active, Game.clock_running])
	b.select_tool("field")
	main.camera._focus = Vector3(-4.5, 0, 2.0)
	main.camera.zoom = 9.0
	main.camera.size = 9.0
	await _frames(20)
	var f: Dictionary = Game.fields()[0]
	var corner := Vector3(-12.0 + f.x + f.w, 0.2, -12.0 + f.z + f.h)
	await _drag_world(corner, corner + Vector3(-1.0, 0, 0), 6)
	_log("resized field=%s plot=%dx%d tilled kept=%s" % [Game.fields(), main.plot.cols, main.plot.rows, main.plot.tiles.get(Vector2i(1, 1), {}).get("tilled", false)])
	# Move the field by dragging its middle: crops come along.
	var tilled_before := 0
	for t in main.plot.tiles:
		if main.plot.tiles[t].tilled:
			tilled_before += 1
	var mid := Vector3(-12.0 + f.x + 1.5, 0.1, -12.0 + f.z + 1.5)
	await _drag_world(mid, mid + Vector3(1.0, 0, 0), 8)
	var tilled_after := 0
	for t in main.plot.tiles:
		if main.plot.tiles[t].tilled:
			tilled_after += 1
	_log("moved field=%s tilled before=%d after=%d '%s'" % [Game.fields(), tilled_before, tilled_after, b._status.text])
	# More fields: draw a second one on open ground, then a third, and take the third up.
	# In the parcel's far corner, so a 4×4 greenhouse still fits in parcel 0 later.
	main.camera._focus = Vector3(-7.0, 0, -9.0)
	await _frames(10)
	await _drag_world(_tile(5, 0), _tile(6, 1), 6)
	var f2_ok: bool = Game.fields().size() == 2 and main.plot.field_count() == 2 and main.plot.has_tile(Vector2i(2000, 3))
	var f2_tile: Vector2i = main.plot.world_to_tile(main.plot.tile_center(Vector2i(2001, 2)))
	main.plot.use_item(Vector2i(2000, 0), "hoe", true)
	_log("second field: fields=%s ok=%s tile round trip=%s tilled=%s '%s'" % [Game.fields(), f2_ok, f2_tile, main.plot.tiles[Vector2i(2000, 0)].tilled, b._status.text])
	await _drag_world(_tile(3, 6), _tile(4, 7), 6)
	var n3: int = Game.fields().size()
	b.select_tool("erase")
	await _click_world(_tile(3, 6))
	_log("bulldoze field asks first: %s fields=%d" % [b._confirm != null and b._confirm.title == "Bulldoze this field?", Game.fields().size()])
	await _yes()
	_log("third field: drawn=%d after erase=%d second kept=%s '%s'" % [n3, Game.fields().size(), main.plot.tiles.get(Vector2i(2000, 0), {}).get("tilled", false), b._status.text])
	b.select_tool("field")
	await _shot("b05_resize_handles")

	# Animal pen, coop and barn (3a step 2).
	Game.add_coins(3000)
	b.select_tool("pen")
	main.camera._focus = Vector3(2.5, 0, 2.0)
	main.camera.zoom = 10.0
	main.camera.size = 10.0
	await _frames(20)
	await _drag_world(_tile(13, 11), _tile(16, 13), 8)
	_log("pen=%s coins=%d parts=%s" % [Game.pens(), Game.coins, b._layer.find_child("Resources", true, false) != null])
	var parts: Dictionary = main.world.pen_parts()
	_log("pen gate_in=%s trough=%s feeder=%s" % [parts.get("gate_in"), parts.get("trough_tile"), parts.get("feeder_tile")])
	# The gate can move to another side (R), and back.
	b.select_tool("pen")
	var sides: Array = parts.get("gate_sides", [])
	var seen := [parts.get("gate_side")]
	for k in sides.size():
		b.rotate_house()
		seen.append(main.world.pen_parts().gate_side)
	_log("pen gate sides=%s visited=%s" % [sides, seen])
	if sides.size() > 1:
		b.rotate_house() # one past the start
		await _frames(5)
		await _shot("b44_pen_gate_moved")
		while main.world.pen_parts().gate_side != parts.get("gate_side"):
			b.rotate_house()
	b.select_tool("coop")
	await _frames(5)
	await _click_world(_tile(16, 16))
	_log("coop outside pen refused: %s '%s'" % [Game.layout.pieces.size() == 0, b._status.text])
	await _click_world(_tile(13, 11))
	_log("coop=%s animals=%d coins=%d" % [Game.layout.pieces, Game.animals.size(), Game.coins])
	b.select_tool("barn")
	b.piece_rot = 0.0
	await _frames(5)
	await _click_world(_tile(14, 15))
	_log("barn facing away refused: '%s'" % b._status.text)
	b.piece_rot = PI
	await _click_world(_tile(14, 15))
	_log("barn into the coop's pen refused: '%s'" % b._status.text)
	# A pen of its own for the barn (north-west land), then the barn against it, door west.
	# One row down from parcel 0's edge, so the way north into parcel 0 stays open.
	b.select_tool("pen")
	main.camera._focus = Vector3(-8.0, 0, -3.5)
	await _frames(15)
	await _drag_world(_tile(0, 8), _tile(3, 10), 8)
	_log("second pen: pens=%s '%s'" % [Game.pens(), b._status.text])
	b.select_tool("barn")
	b.piece_rot = -PI / 2.0
	await _frames(5)
	await _click_world(_tile(5, 9))
	_log("pieces=%s animals=%s pen of each=%s" % [Game.layout.pieces.map(func(p): return p.kind), Game.animals.keys(), Game.layout.pieces.map(func(p): return p.get("pen", -1))])
	await _frames(20)
	await _shot("b07_pen_coop_barn")
	b.exit()
	await _frames(10)
	# Build them: not enough materials first, then lay them out and work in sessions.
	Game.remove_item("lumber", Game.count("lumber"))
	main._begin_interact({"kind": "site", "id": Game.layout.pieces[0].id})
	await _frames(240)
	_log("site with no lumber: stocked=%s" % Game.layout.pieces[0].stocked)
	Game.add_item("lumber", 80)
	Game.add_item("stone", 30)
	Game.energy = Game.MAX_ENERGY
	for pc in Game.layout.pieces:
		var sessions: int = Game.PIECES[pc.kind].sessions
		for k in sessions:
			var before_built: int = pc.built
			main._begin_interact({"kind": "site", "id": pc.id})
			var gb := 0
			while int(pc.built) == before_built and gb < 600:
				gb += 1
				await _frames(1)
			await _frames(5)
			await _choose_first({"coop": "chicken", "barn": "cow"}.get(pc.kind, ""))
			if pc.kind == "barn" and pc.built == 2:
				main.camera.target = null
				main.camera._focus = Vector3(2.5, 0, 2.5)
				main.camera.zoom = 7.5
				main.camera.size = 7.5
				await _frames(30)
				await _shot("b11_barn_half_built")
				main.camera.target = main.player
		_log("%s built=%d/%d stocked=%s animals=%d lumber=%d stone=%d energy=%d time=%s" % [pc.kind, pc.built, sessions, pc.stocked, Game.animals.size(), Game.count("lumber"), Game.count("stone"), Game.energy, Game.time_text() if Game.has_method("time_text") else str(Game.minutes)])
	Game.energy = Game.MAX_ENERGY

	# Animal ranch: buy hens (they arrive next morning), coop fills up, make room.
	Game.add_coins(5000)
	var r1 := Game.buy_animal("chicken")
	var r2 := Game.buy_animal("chicken")
	var r3 := Game.buy_animal("chicken")
	var coop_q: Dictionary = Game.done_piece("coop")
	_log("ranch: buy=%s,%s,%s incoming=%d residents=%d/%d" % [r1, r2, "'" + r3 + "'", coop_q.get("incoming", 0), Game.piece_residents(coop_q), Game.piece_room(coop_q)])
	var got_n := Game.deliver_animals()
	main._sync_animals()
	await _frames(10)
	_log("morning delivery: %d arrived, animals=%d hens=%d" % [got_n, Game.animals.size(), Game.animals.values().filter(func(a): return a.kind == "chicken").size()])
	Game.add_item("lumber", 40)
	Game.add_item("stone", 15)
	main._begin_interact({"kind": "home", "id": coop_q.id})
	await _wait_modal()
	await _frames(5)
	await _shot("b18_coop_panel")
	var hp = main.hud.modal
	if hp and hp.buttons.has("upgrade"):
		hp.buttons["upgrade"].pressed.emit()
	await _frames(150)
	_log("coop bigger: level=%d room=%d; buy another=%s" % [coop_q.level, Game.piece_room(coop_q), "'" + Game.buy_animal("chicken") + "'"])
	Game.energy = Game.MAX_ENERGY

	# Storage shed: blueprint, build, store, upgrade; then seasonal upkeep.
	main.enter_build()
	await _frames(10)
	b.select_tool("shed")
	b.piece_rot = 0.0
	await _frames(5)
	# A free spot for the shed (the field sits where (10, 12) used to be free).
	var shed_t := Vector2i(10, 12)
	if b._piece_problem("shed", b._piece_origin("shed", shed_t), 0.0) != "":
		for j in range(Game.START_OWNED.position.y, Game.START_OWNED.end.y):
			for i in range(Game.START_OWNED.position.x, Game.START_OWNED.end.x):
				if shed_t == Vector2i(10, 12) and b._piece_problem("shed", b._piece_origin("shed", Vector2i(i, j)), 0.0) == "":
					shed_t = Vector2i(i, j)
	_log("shed spot: %s" % shed_t)
	await _click_world(_tile(shed_t.x, shed_t.y))
	_log("shed blueprint: %s '%s'" % [Game.layout.pieces.filter(func(q): return q.kind == "shed"), b._status.text])
	b.exit()
	await _frames(10)
	Game.add_item("lumber", 70)
	Game.add_item("stone", 25)
	var shed_p: Dictionary = Game.layout.pieces.filter(func(q): return q.kind == "shed")[0] if not Game.layout.pieces.filter(func(q): return q.kind == "shed").is_empty() else {}
	Game.toast.connect(func(msg, _icon): _log("  toast: " + str(msg)))
	if not shed_p.is_empty():
		for k in Game.PIECES.shed.sessions:
			var bb: int = shed_p.built
			main._begin_interact({"kind": "site", "id": shed_p.id})
			var gs := 0
			while int(shed_p.built) == bb and gs < 600:
				gs += 1
				await _frames(1)
		_log("shed built=%d cap=%d player=%s interact=%s" % [shed_p.built, Game.shed_capacity(), main.player.global_position, main._interact])
		Game.add_item("turnip", 6)
		Game.add_item("egg", 3)
		main._begin_interact({"kind": "shed", "id": shed_p.id})
		await _wait_modal()
		var sp = main.hud.modal
		sp.buttons["store_everything"].pressed.emit()
		await _frames(5)
		await _shot("b12_shed_panel")
		_log("stored: turnip=%d egg=%d used=%d/%d carrying=%d" % [Game.shed_count("turnip"), Game.shed_count("egg"), Game.shed_used(), Game.shed_capacity(), Game.carried_count()])
		sp.buttons["plus:egg"].pressed.emit()
		await _frames(3)
		sp.buttons["take:egg"].pressed.emit()
		await _frames(3)
		_log("took 2 eggs back (stepper): carrying egg=%d shed egg=%d" % [Game.count("egg"), Game.shed_count("egg")])
		# Hay by hand: one at a time, even from the shed.
		Game.shed["hay"] = 4
		var hay0 := Game.count("hay")
		Game.take_from_shed("hay", 4)
		_log("hay from the shed by hand: took %d (barrow held=%s)" % [Game.count("hay") - hay0, Game.barrow.held])
		Game.store_in_shed("hay", Game.count("hay") - hay0)
		Game.shed.erase("hay")
		sp.buttons["upgrade"].pressed.emit()
		await _frames(120)
		_log("upgraded: level=%d cap=%d lumber=%d stone=%d" % [Game.shed_level, Game.shed_capacity(), Game.count("lumber"), Game.count("stone")])
		# A new season: upkeep due.
		var n_rep := Game.mark_repairs()
		main.world.refresh_pieces()
		_log("upkeep due on %d buildings; shed cap now %d" % [n_rep, Game.shed_capacity()])
		main.camera.target = null
		main.camera._focus = Vector3(0.5, 0, 1.5)
		main.camera.zoom = 9.0
		main.camera.size = 9.0
		await _frames(30)
		await _shot("b13_upkeep_due")
		main.camera.target = main.player
		Game.add_item("lumber", 10)
		var coop_p: Dictionary = Game.done_piece("coop")
		main._begin_interact({"kind": "repair", "id": coop_p.id})
		var gr := 0
		while coop_p.repair and gr < 2000:
			gr += 1
			await _frames(1)
		_log("coop repaired=%s lumber=%d" % [not coop_p.repair, Game.count("lumber")])
		# Build mode: a second barn is refused; Erase takes buildings down (two clicks).
		main.enter_build()
		await _frames(10)
		b.select_tool("barn")
		await _frames(3)
		await _click_world(_tile(8, 8))
		_log("second barn: '%s'" % b._status.text)
		b.select_tool("erase")
		await _frames(3)
		await _click_world(_tile(shed_t.x, shed_t.y))
		_log("erase full shed: '%s'" % b._status.text)
		for sid in Game.shed.keys():
			Game.take_from_shed(sid, 999)
		Game.shed.clear()
		await _click_world(_tile(shed_t.x, shed_t.y))
		_log("bulldoze shed asks: '%s' / '%s'" % [b._confirm.title if b._confirm else "no question", b._confirm.text if b._confirm else ""])
		var lum0 := Game.count("lumber")
		await _yes()
		_log("bulldoze shed yes: '%s' pieces=%s lumber %d -> %d" % [b._status.text, Game.layout.pieces.map(func(q): return q.kind), lum0, Game.count("lumber")])
		await _click_world(_tile(13, 11))
		await _yes()
		_log("erase coop: pieces=%s animals=%s" % [Game.layout.pieces.map(func(q): return q.kind), Game.animals.keys()])
		# Silo: blueprint, build, fill with hay; it tops up the feeder overnight.
		b.select_tool("silo")
		b.piece_rot = 0.0
		await _frames(3)
		await _click_world(_tile(11, 7))
		_log("silo blueprint: %s '%s'" % [Game.layout.pieces.filter(func(q): return q.kind == "silo").size(), b._status.text])
		b.exit()
		await _frames(10)
		Game.add_item("lumber", 30)
		Game.add_item("stone", 40)
		Game.energy = Game.MAX_ENERGY
		Game.minutes = 9 * 60 # building stops for the night at 10 PM
		var silo_l: Array = Game.layout.pieces.filter(func(q): return q.kind == "silo")
		if not silo_l.is_empty():
			var sp2: Dictionary = silo_l[0]
			for k in Game.PIECES.silo.sessions:
				var bb2: int = sp2.built
				main._begin_interact({"kind": "site", "id": sp2.id})
				var gq := 0
				while int(sp2.built) == bb2 and gq < 900:
					gq += 1
					await _frames(1)
			Game.add_item("hay", 10)
			main._begin_interact({"kind": "silo", "id": sp2.id})
			var gh := 0
			while Game.count("hay") > 0 and gh < 900:
				gh += 1
				await _frames(1)
			Game.feeder = 0
			var rep := Game.animals_overnight()
			_log("silo built=%d hay=%d/%d; overnight topped up %d, feeder=%d" % [sp2.built, Game.silo_hay, Game.silo_capacity(), rep.silo, Game.feeder])
			main.camera.target = null
			main.camera._focus = main.world.piece_center(sp2)
			main.camera.zoom = 7.0
			main.camera.size = 7.0
			await _frames(30)
			await _shot("b19_silo")
			main.camera.target = main.player
		else:
			b.exit()
	Game.energy = Game.MAX_ENERGY
	# Walk around things: from the west of the cabin to the trough stand, inside the pen.
	main.player.global_position = Game.tile_world(7, 8) + Vector3(0, 0.05, 0)
	await _frames(5)
	var route: Array[Vector3] = main.world.find_path(main.player.global_position, main.animals.TROUGH_STAND)
	_log("path to trough: %d waypoints" % route.size())
	main.go_to(main.animals.TROUGH_STAND, 0.2)
	var t0 := 0
	while main.player.auto_target != Vector3.INF and t0 < 900:
		t0 += 1
		await _frames(1)
	_log("walked to trough: dist=%.2f in_pen=%s frames=%d" % [Vector2(main.player.global_position.x - main.animals.TROUGH_STAND.x, main.player.global_position.z - main.animals.TROUGH_STAND.z).length(), main.animals.in_pen(main.player.global_position), t0])
	main.camera.target = null
	main.camera._focus = Vector3(2.5, 0, 2.5)
	main.camera.zoom = 7.5
	main.camera.size = 7.5
	await _frames(60)
	await _shot("b08_animals_in_pen")

	# Clearing with hotbar tools: axe (tree -> stump), shovel (stump), pickaxe (rock), scythe (weeds).
	main.camera.target = main.player
	_log("hotbar=%s" % [Game.hotbar()])
	var jobs := [["hoe", 996, "weed"], ["axe", 999, "tree"], ["shovel", 999, "stump"], ["pickaxe", 998, "rock"], ["scythe", 996, "weed"]]
	# Empty hands first: by hand the farmer carries only 5 lumber / 5 stone, so with full
	# hands the axe and pickaxe were refused (7e test gap). Put it all back afterwards.
	var kept := {"lumber": Game.count("lumber"), "stone": Game.count("stone"), "hay": Game.count("hay")}
	for id in kept:
		Game.remove_item(id, kept[id])
	for job in jobs:
		Game.select_slot(Game.hotbar().find(job[0]))
		var pr: Dictionary = main._prop_by_id(job[1])
		if pr.is_empty():
			_log("%s: prop %d missing" % [job[0], job[1]])
			continue
		_log("  %s at (%d,%d): thing=%s player=%s" % [pr.kind, pr.x, pr.z, main._thing_at(Game.tile_world(pr.x, pr.z) + Vector3(0, 0.1, 0)), main.player.global_position])
		await _click_world(Game.tile_world(pr.x, pr.z))
		_log("  interact=%s walking=%s" % [main._interact, main.player.is_auto_walking()])
		var g := 0
		while g < 500:
			g += 1
			await _frames(1)
			var now: Dictionary = main._prop_by_id(job[1])
			if now.is_empty() or now.kind != job[2] or (main._interact.is_empty() and not main.player.is_auto_walking() and g > 30):
				break
		var after: Dictionary = main._prop_by_id(job[1])
		_log("%s on %s: now=%s lumber=%d stone=%d hay=%d energy=%d" % [job[0], job[2], after.get("kind", "gone"), Game.count("lumber"), Game.count("stone"), Game.count("hay"), Game.energy])
		if job[0] == "axe":
			await _frames(30)
			await _shot("b09_stump")
	_log("tools gave: lumber=%d stone=%d hay=%d (hands were emptied first)" % [Game.count("lumber"), Game.count("stone"), Game.count("hay")])
	for id in kept:
		Game.add_item(id, kept[id])

	# Phase 3b / 3c features (they fill the farm up, so they come after the walking checks).
	Game.energy = Game.MAX_ENERGY
	await _test_greenhouse(b)
	await _test_house()
	await _test_tractor()
	await _test_machines(b)
	await _test_kitchen()
	await _test_journal()
	await _test_decor(b)
	await _test_new_animals(b)
	await _test_horse(b)
	await _test_roadster()
	await _test_playtest_fixes(b)
	await _test_playtest2(b)
	await _test_inbox_7i(b)
	await _test_inbox_8f(b)
	await _test_inbox_8i(b)
	await _test_8k()
	await _test_8l()
	await _test_8n()
	await _test_8o()
	await _test_8p()
	await _test_8q()
	await _test_8r()
	await _test_8s()
	Game.dlc = true
	await _test_8t()
	Game.dlc = false
	Game.dlc = true
	await _test_8u()
	Game.dlc = false
	await _test_8v()
	await _test_8w()
	await _test_8x()
	await _test_8y()
	await _test_8z()
	await _test_9a()
	await _test_9b()
	await _test_9c()
	await _test_9d()
	await _test_9e()
	await _test_9g()
	await _test_9h()
	await _test_9i()
	await _test_fields_7j(b)
	await _test_tools_7m(b)
	await _test_motions_7n()
	await _test_crops_8a()
	await _test_8d(b)
	await _test_chibi()
	await _test_ambience()

	# Season length setting.
	var s0 := Game.season()
	var d0 := Game.day_of_season()
	main.open_settings()
	await _frames(20)
	await _shot("b16_settings_season_length")
	var setp = main.hud.modal
	if setp and setp.buttons.has("season_7"):
		setp.buttons["season_7"].pressed.emit()
		await _frames(5)
	_log("season length %d: %s day %d (was %s day %d); melon %d days, turnip %d, corn regrow %d" % [Game.season_days, Game.season(), Game.day_of_season(), s0, d0, Game.crop_days("melon"), Game.crop_days("turnip"), Game.crop_regrow("corn")])
	main.close_settings()
	await _frames(5)
	Game.set_season_length(28)
	_log("back to %d: %s day %d, melon %d days" % [Game.season_days, Game.season(), Game.day_of_season(), Game.crop_days("melon")])

	# Save / load keeps the layout.
	main.save_game()
	var before: String = JSON.stringify(Game.layout)
	Game.layout = {}
	Game.load_game()
	var norm := func(v): return JSON.stringify(JSON.parse_string(JSON.stringify(v)))
	_log("save/load layout same=%s mode=%s" % [norm.call(Game.layout) == norm.call(JSON.parse_string(before)), Game.farm_mode])
	if norm.call(Game.layout) != norm.call(JSON.parse_string(before)):
		var lb: Dictionary = JSON.parse_string(before)
		for k in lb:
			if norm.call(lb[k]) != norm.call(Game.layout.get(k)):
				if lb[k] is Array:
					for i in lb[k].size():
						var x = lb[k][i]
						var y = Game.layout[k][i] if i < Game.layout[k].size() else null
						if norm.call(x) != norm.call(y):
							_log("  layout %s[%d]: %s  vs  %s" % [k, i, norm.call(x), norm.call(y)])
				else:
					_log("  layout differs at %s: %s  vs  %s" % [k, norm.call(lb[k]).left(300), norm.call(Game.layout.get(k)).left(300)])
	# Everything else the new features keep survives a save and load too.
	var full: Dictionary = Game.to_dict(main.plot.to_dict())
	main.save_game()
	Game.tractor = {}
	Game.kitchen = false
	Game.shipped = {}
	Game.big_bed = false
	Game.truck_kind = "pickup"
	Game.animals = {}
	var plot_back: Dictionary = Game.load_game()
	var again: Dictionary = Game.to_dict(plot_back)
	var diffs: Array = []
	for k in full:
		if norm.call(full[k]) != norm.call(again.get(k)):
			diffs.append(k)
	_log("save/load everything: differences=%s" % [diffs])
	main.camera.target = null
	main.camera._focus = Vector3(0, 0.4, 0)
	main.camera.zoom = 16.0
	main.camera.size = 16.0
	await _frames(40)
	await _shot("b06_overview")
	main.camera._focus = Vector3(1.0, 0, 13.0)
	main.camera.zoom = 8.0
	main.camera.size = 8.0
	await _frames(30)
	await _shot("b10_country_road")
	# The blank farm through the year (each skip sleeps into the next season).
	for sn in 3:
		main.debug_next_season()
		await _frames(20)
		var gs2 := 0
		while main._sleeping and gs2 < 1200:
			gs2 += 1
			await _frames(1)
		await _frames(60)
		main.hud.visible = false
		main.camera.target = null
		main.camera._focus = Vector3(1.5, 0, 1.0)
		main.camera.zoom = 13.0
		main.camera.size = 13.0
		await _frames(40)
		await _shot("b17_season_%s" % Game.season())
		main.hud.visible = true
	_finish()


# ---------- phase 2: seasons & weather ----------
func _set_day(d: int, w: String) -> void:
	Game.day = d
	Game.weather = w
	Game.weather_tomorrow = Game.roll_weather(d + 1)
	Game.minutes = 10 * 60
	Game._new_chores()
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.weather_changed.emit(w)
	Game.day_started.emit(d)


func _plant(t: Vector2i, crop: String, age: int) -> void:
	var d: Dictionary = main.plot.tiles[t]
	d.tilled = true
	d.watered = true
	d.crop = crop
	d.age = age
	main.plot._refresh(t)


func _overview(name: String) -> void:
	main.hud.visible = true
	main.camera.target = null
	main.camera._focus = Vector3(0.3, 0.4, 0.8)
	main.camera.zoom = 14.0
	main.camera.size = 14.0
	await _frames(90)
	await _shot(name)


func _run_seasons() -> void:
	await _frames(20)
	main.title_layer.get_child(0).continue_pressed.emit()
	await _frames(20)
	_log("day1: %s weather=%s tomorrow=%s hotbar=%s shop=%s" % [Game.date_text(), Game.weather, Game.weather_tomorrow, Game.hotbar(), Game.shop_items()])
	await _overview("s00_spring")

	# Last day of spring: a turnip (spring/autumn) and a carrot (spring only) are in the ground.
	_set_day(28, "sunny")
	_plant(Vector2i(0, 0), "turnip", 1)
	_plant(Vector2i(0, 1), "carrot", 1)
	main.sleep(false)
	await _wait_sleep()
	await _frames(60)
	_log("day29: %s tile0=%s tile1=%s hotbar=%s shop=%s" % [Game.date_text(), main.plot.tiles[Vector2i(0, 0)].crop, main.plot.tiles[Vector2i(0, 1)].crop, Game.hotbar(), Game.shop_items()])
	_log("plant carrot in summer: '%s'  plant tomato: '%s'" % [main.plot.action_for(Vector2i(0, 2), "seed_carrot"), "ok"])
	_log("8f clear withered: sickle='%s' shovel='%s' hoe='%s'" % [main.plot.action_for(Vector2i(0, 0), "sickle"), main.plot.action_for(Vector2i(0, 0), "shovel"), main.plot.action_for(Vector2i(0, 0), "hoe")])
	# A summer field
	var summer := ["tomato", "corn", "melon", "wheat"]
	for c in 4:
		for r in range(2, 12):
			_plant(Vector2i(c, r), summer[c], 1 + (r % 9))
	main.player.global_position = Vector3(-1.0, 0, 6.6)
	await _overview("s01_summer")
	main.camera._focus = main.plot.tile_center(Vector2i(1, 7))
	main.camera.zoom = 5.0
	main.camera.size = 5.0
	await _frames(40)
	await _shot("s01b_summer_crops_close")

	# Rain tomorrow: the field gets watered by itself.
	Game.weather_tomorrow = "rain"
	for t in main.plot.tiles:
		main.plot.tiles[t].watered = false
	main.sleep(false)
	await _wait_sleep()
	await _frames(30)
	var wet := 0
	for t in main.plot.tiles:
		if main.plot.tiles[t].crop != "" and main.plot.tiles[t].watered:
			wet += 1
	_log("rain day %s: weather=%s watered crops=%d chores=%s" % [Game.date_text(), Game.weather, wet, Game.chores.map(func(c): return c.kind)])
	await _overview("s02_summer_rain")
	_set_day(40, "storm")
	await _frames(240)
	await _shot("s02b_storm")

	# Autumn
	_set_day(57, "sunny")
	var autumn := ["pumpkin", "corn", "wheat", "turnip"]
	for c in 4:
		for r in range(0, 12):
			_plant(Vector2i(c, r), autumn[c], 1 + (r % 7))
	await _overview("s03_autumn")
	_log("autumn hotbar=%s" % [Game.hotbar()])

	# Winter
	_set_day(85, "snow")
	main.plot.morning_update(true)
	await _overview("s04_winter_snow")
	_log("winter: hotbar=%s shop=%s chores=%s withered=%d" % [Game.hotbar(), Game.shop_items(), Game.chores.map(func(c): return c.kind),
		main.plot.tiles.values().filter(func(d): return d.crop == "withered").size()])
	main.camera._focus = Vector3(2.0, 0.6, -3.0)
	main.camera.zoom = 6.0
	await _frames(40)
	await _shot("s04b_winter_house")

	# Save/load keeps the date + weather
	main.save_game()
	var w := Game.weather
	Game.weather = "sunny"
	Game.load_game()
	_log("save/load weather=%s (was %s) date=%s" % [Game.weather, w, Game.date_text()])
	_set_day(113, "sunny")
	await _overview("s05_spring_year2")
	# Debug skip: F9 from the last test day goes to the next season's day 1.
	var before := Game.season()
	main.debug_next_season()
	await _wait_sleep()
	main.debug_next_weather()
	_log("debug skip: %s -> %s weather=%s" % [before, Game.date_text(), Game.weather])
	# Clicking a HUD card must not move the farmer.
	main.player.stop_walking()
	await _frames(5)
	var p0: Vector3 = main.player.global_position
	var clock_pos: Vector2 = get_viewport().get_screen_transform() * main.hud.day_label.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = clock_pos
	mv.global_position = clock_pos
	Input.parse_input_event(mv)
	await _frames(3)
	var hov = get_viewport().gui_get_hovered_control()
	_log("hovered: %s filter=%s" % [hov, hov.mouse_filter if hov else -1])
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = clock_pos
		ev.global_position = clock_pos
		Input.parse_input_event(ev)
		await _frames(2)
	await _frames(40)
	_log("click on clock card: farmer moved %.2f (auto-walking=%s)" % [main.player.global_position.distance_to(p0), main.player.is_auto_walking()])
	_finish()


# ---------- phase 1: tutorial, settings, sound/VFX hooks ----------
func _run_phase1() -> void:
	await _frames(40)
	var title = main.title_layer.get_child(0)
	await _shot("p01_title")
	title.settings_pressed.emit()
	await _frames(15)
	await _shot("p02_title_settings")
	main.title_layer.get_child(main.title_layer.get_child_count() - 1).closed.emit()
	await _frames(5)
	title.continue_pressed.emit()
	await _frames(30)
	_log("tutorial active=%s step=%d" % [main.tutorial.is_active(), Game.tutorial_step])
	await _shot("p03_tut_welcome")

	# 1: walk
	Input.action_press("move_down")
	await _frames(50)
	Input.action_release("move_down")
	await _frames(60) # camera eases over to the field
	_log("after walk step=%d" % Game.tutorial_step)
	await _shot("p04_tut_till")

	# 2: till one tile, grab the dust puff
	await _click_tile(Vector2i(1, 5))
	var guard := 0
	while not main.plot.tiles[Vector2i(1, 5)].tilled and guard < 600:
		guard += 1
		await _frames(1)
	await _frames(4)
	await _shot("p05_vfx_till")
	await _wait_idle()
	_log("after till step=%d" % Game.tutorial_step)
	# 3: till 4 more with shift-drag
	await _drag(Vector2i(1, 6), Vector2i(1, 9), false)
	await _wait_idle()
	_log("after till x4 step=%d" % Game.tutorial_step)
	await _shot("p06_tut_plant_slot_arrow")
	# 4: plant
	Game.select_slot(3)
	await _drag(Vector2i(1, 5), Vector2i(1, 8), false)
	await _wait_idle()
	_log("after plant step=%d" % Game.tutorial_step)
	# 5: water (grab a frame mid-splash)
	Game.select_slot(1)
	await _drag(Vector2i(1, 5), Vector2i(1, 8), false)
	guard = 0
	while not main.plot.tiles[Vector2i(1, 5)].watered and guard < 600:
		guard += 1
		await _frames(1)
	await get_tree().create_timer(main.player.last_impact + 0.05).timeout # 7n: splash on the impact frame
	await _shot("p07_vfx_water")
	await _wait_idle()
	_log("after water step=%d" % Game.tutorial_step)
	await _frames(20)
	await _shot("p08_tut_animals")
	# 6: pet a cow
	await _click_world(main.animals.position_of("cow_daisy"))
	await _wait_interact()
	await _shot("p09_vfx_pet")
	_log("after pet step=%d" % Game.tutorial_step)
	# 7: open the truck
	await _click_world(main.truck.position)
	await _wait_modal()
	await _frames(10)
	_log("after truck step=%d modal=%s" % [Game.tutorial_step, main.hud.is_modal_open()])
	main.hud.modal.closed.emit()
	await _frames(20)
	await _shot("p10_tut_hana")
	# 8: info -> Next
	main.tutorial._next_btn.pressed.emit()
	await _frames(20)
	await _shot("p11_tut_bed")
	# 9: sleep
	main.sleep(false)
	await _wait_sleep()
	await _frames(100)
	_log("morning step=%d active=%s" % [Game.tutorial_step, main.tutorial.is_active()])
	await _shot("p12_tut_morning")
	main.tutorial._next_btn.pressed.emit()
	await _frames(10)
	_log("tutorial done step=%d active=%s" % [Game.tutorial_step, main.tutorial.is_active()])
	main.open_settings()
	await _frames(5)
	main.hud.modal.replay_tutorial.emit()
	await _frames(15)
	await _shot("p12b_replay_dialog")
	main.close_settings()
	main.tutorial.restart()
	Game.minutes = 7 * 60
	Game.tutorial_step = 7
	main.tutorial._show_step()
	await _frames(30)
	await _shot("p12c_hana_not_here")
	Game.minutes = 10 * 60
	main.tutorial._show_step()
	await _frames(30)
	_log("hana here step done=%s" % main.tutorial._steps[7].done)
	await _shot("p12d_hana_here")
	main.tutorial.skip()
	await _frames(5)

	# Settings via Esc
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(15)
	_log("esc -> modal=%s clock=%s" % [main.hud.is_modal_open(), Game.clock_running])
	await _shot("p13_settings_pause")
	main.hud.modal.sliders["music"].value = 0.3
	await _frames(3)
	_log("music setting=%.2f bus_db=%.1f" % [Settings.music, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))])
	Input.parse_input_event(esc)
	await _frames(10)
	_log("esc again -> modal=%s clock=%s" % [main.hud.is_modal_open(), Game.clock_running])
	Settings.set_value("music", 0.6)

	# Harvest sparkles + floating text
	_decorate_farm()
	Game.select_slot(2)
	main.player.global_position = main.plot.tile_center(Vector2i(3, 2)) + Vector3(0.9, -0.1, 0)
	main.camera.zoom = 6.0
	var ripe: Array[Vector2i] = []
	for r in 12:
		if main.plot.is_ripe(Vector2i(3, r)):
			ripe.append(Vector2i(3, r))
	main.start_jobs(ripe.slice(0, 3), "sickle")
	guard = 0
	while Game.count("turnip") + Game.count("carrot") + Game.count("wheat") + Game.count("pumpkin") == 0 and guard < 600:
		guard += 1
		await _frames(1)
	await _frames(12)
	await _shot("p14_vfx_harvest")
	await _wait_idle()
	_finish()


func _run_touch() -> void:
	Game.tutorial_step = -1
	Game.feeder = 0 # this run tests filling the feeder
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
	await _frames(15) # let the window's pop-in finish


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


## House upgrades: cabin -> cottage (bigger bed for sale) -> farmhouse.
func _test_house() -> void:
	var hs: Dictionary = Game.layout.house
	var hit: Dictionary = main._thing_at(Game.tile_world(hs.x, hs.z))
	_log("click on house: %s prompt='%s'" % [hit, main._thing_prompt(hit) if not hit.is_empty() else ""])
	main.open_house()
	await _frames(5)
	var hp = main.hud.modal
	_log("house panel open: %s buttons=%s work disabled=%s" % [hp != null and hp.get_script() == main.HousePanelScript, hp.buttons.keys() if hp else [], hp.buttons.work.disabled if hp and hp.buttons.has("work") else "n/a"])
	await _shot("b22_house_panel")
	main.close_panels()
	await _frames(5)
	for lvl in [2, 3]:
		var nx := Game.next_house()
		for id in nx.cost:
			Game.add_item(id, int(nx.cost[id]))
		for k in int(nx.sessions):
			Game.energy = Game.max_energy()
			Game.minutes = 9 * 60
			await main.house_session()
			await _frames(3)
			if k == 1:
				_log("house mid-build: level=%d work=%d" % [Game.house_level(), Game.house_work()])
				_focus(Game.tile_world(hs.x, hs.z), 5.5)
				await _frames(20)
				await _shot("b23_house_building_%d" % lvl)
		_log("house now level=%d (%s) work=%d max energy=%d" % [Game.house_level(), Game.HOUSES[Game.house_level() - 1].name, Game.house_work(), Game.max_energy()])
		_focus(Game.tile_world(hs.x, hs.z), 5.5)
		await _frames(20)
		await _shot("b24_house_level_%d" % lvl)
		# And from the front (turn it to face the camera for a moment).
		var r0: float = hs.rot
		hs.rot = 0.0
		main.world.refresh_house()
		await _frames(10)
		await _shot("b24_house_level_%d_front" % lvl)
		hs.rot = r0
		main.world.refresh_house()
		if lvl == 2:
			Game.add_coins(1200)
			_log("big bed: bought=%s max energy=%d" % [Game.buy_big_bed(), Game.max_energy()])
	_log("hud energy bar max=%d" % main.hud.energy_bar.max_value)
	main.camera.target = main.player


## Tractor: buy it and the three attachments, then till, seed and harvest a strip by driving.
func _test_tractor() -> void:
	Game.minutes = 8 * 60
	Game.add_coins(Game.TRACTOR.price + 5300)
	_log("tractor unlocked=%s bought=%s" % [Game.tractor_unlocked(), Game.buy_tractor()])
	for a in Game.ATTACHMENTS:
		Game.buy_attachment(a)
	main.refresh_tractor()
	await _frames(5)
	_log("tractor parked at %s atts=%s att=%s fuel=%d" % [main.tractor_node.position if main.tractor_node else null, Game.tractor.atts, Game.tractor.att, Game.tractor.fuel])
	var th: Dictionary = main._thing_at(main.tractor_node.position)
	_log("click tractor: %s '%s'" % [th, main._thing_prompt(th) if not th.is_empty() else ""])
	main.open_tractor()
	await _frames(5)
	await _shot("b27_tractor_panel")
	main.close_panels()
	# The tractor works big fields only (7j): first check it leaves a garden alone, then make
	# the first field a big one and work it with wheat in summer.
	var day0 := Game.day
	var kind0: String = Game.field_kind(Game.fields()[0]) if Game.is_blank() and not Game.fields().is_empty() else ""
	if kind0 != "":
		_log("tractor field kind before: %s (plot kind_at(0,0)=%s)" % [kind0, main.plot.kind_at(Vector2i(0, 0))])
		Game.layout.fields[0]["kind"] = "big"
		main.apply_layout()
		Game.day = Game.season_days + 3 # summer: wheat is in season
	# A clean row to work: the plot's middle row, cleared.
	var r: int = main.plot.rows / 2
	for c in main.plot.cols:
		for dr in [-1, 0, 1]:
			var tt := Vector2i(c, r + dr)
			if main.plot.tiles.has(tt):
				var d: Dictionary = main.plot.tiles[tt]
				d.tilled = false
				d.crop = ""
				d.age = 0
				d.spr = 0
				main.plot._refresh(tt)
	var a0: Vector3 = main.plot.tile_center(Vector2i(0, r)) - Vector3(0.9, 0, 0)
	var a1: Vector3 = main.plot.tile_center(Vector2i(main.plot.cols - 1, r)) + Vector3(0.9, 0, 0)
	main.go_to(main.tractor_node.position, 0.9)
	await _wait_walk()
	main.hop_on()
	await _frames(5)
	_log("riding=%s" % [main.player.ride != null])
	for pass_i in 3:
		var att: String = ["tiller", "seeder", "harvester"][pass_i]
		Game.tractor.att = att
		main.player.ride.refresh()
		var sc: String = "wheat" if kind0 != "" else "turnip"
		if att == "seeder":
			Game.add_item("seed_" + sc, 30)
			Game.select_item("seed_" + sc)
		if att == "harvester":
			for tt in main.plot.tiles:
				var d: Dictionary = main.plot.tiles[tt]
				if d.crop == sc:
					d.age = Game.crop_days(sc)
					main.plot._refresh(tt)
		var fuel0: int = Game.tractor.fuel
		# Drive to one end of the row, then along it (the bar trails behind you).
		var from: Vector3 = a0 if pass_i % 2 == 0 else a1
		var to: Vector3 = a1 if pass_i % 2 == 0 else a0
		main.go_to(from, 0.15)
		await _wait_walk()
		main.go_to(to, 0.15)
		await _wait_walk()
		var tilled := 0
		var planted := 0
		for tt in main.plot.tiles:
			if main.plot.tiles[tt].tilled:
				tilled += 1
			if main.plot.tiles[tt].crop == sc:
				planted += 1
		_log("tractor %s pass: tilled=%d %s=%d hopper=%d fuel %d -> %d" % [att, tilled, sc, planted, Game.hopper_used(), fuel0, Game.tractor.fuel])
		if pass_i == 0:
			_focus(main.player.global_position, 5.0)
			await _frames(15)
			await _shot("b28_tractor_tilling")
			main.camera.target = main.player
	main.hop_off()
	await _frames(5)
	_log("hopped off: riding=%s parked at %s" % [main.player.ride != null, main.tractor_node.position if main.tractor_node else null])
	if kind0 != "":
		# Back to a garden for the tests after this one (wheat left on it stays put).
		Game.layout.fields[0]["kind"] = kind0
		main.apply_layout()
		Game.day = day0
	var cg := Game.cargo_used()
	_log("hopper to truck: moved=%d cargo %d -> %d" % [Game.hopper_to_truck(), cg, Game.cargo_used()])
	Game.add_item("fuel", 2)
	_log("refuel: cans=%d fuel=%d" % [Game.refuel_tractor(), Game.tractor.fuel])


## Machines: place a preserves jar, a mill and a cheese press; fill them; collect next morning.
func _test_machines(b) -> void:
	Game.add_coins(1200 + 2500 + 1800)
	if not b.active:
		b.enter()
	var placed := []
	for kind in ["preserves", "mill", "press"]:
		b.select_tool(kind)
		b.piece_rot = 0.0
		await _frames(2)
		var spot := Vector2i(-1, -1)
		var best := 1e9
		for j in range(0, Game.LAND_SIZE):
			for i in range(0, Game.LAND_SIZE):
				var at: Vector2i = b._piece_origin(kind, Vector2i(i, j))
				if b._piece_problem(kind, at, 0.0) == "":
					var d := Vector2(i - 12, j - 10).length()
					if d < best:
						best = d
						spot = Vector2i(i, j)
		var c0 := Game.coins
		if spot.x >= 0:
			b._show_piece_ghost(spot)
			b._place_piece(spot)
		_log("machine %s at %s: '%s' coins -%d" % [kind, spot, b._status.text, c0 - Game.coins])
	b.exit()
	await _frames(10)
	Game.add_item("turnip", 6)
	Game.add_item("wheat", 12)
	Game.add_item("milk", 3)
	for p in Game.layout.pieces:
		if Game.MACHINES.has(p.kind):
			var input: String = {"preserves": "turnip", "mill": "wheat", "press": "milk"}[p.kind]
			var th: Dictionary = main._thing_at(main.world.piece_center(p))
			_log("%s: thing=%s prompt='%s' loaded=%d job=%s" % [p.kind, th.get("kind", ""), main._thing_prompt(th) if not th.is_empty() else "", Game.machine_load(p, input), p.job])
			placed.append(p)
	main.world.refresh_pieces()
	if not placed.is_empty():
		_focus(main.world.piece_center(placed[0]), 6.0)
		await _frames(20)
		await _shot("b29_machines_working")
	Game.day += 1
	main.world.refresh_pieces()
	await _frames(5)
	if not placed.is_empty():
		await _shot("b30_machines_ready")
	main.camera.target = main.player
	# Make room to carry them.
	for id in ["turnip", "carrot", "potato", "tomato", "egg", "milk", "wheat"]:
		Game.inventory.erase(id)
	for p in placed:
		var out := Game.machine_output(p.kind, p.job["in"])
		main.use_machine(p)
		await _frames(3)
		_log("collected from %s: %s=%d job=%s" % [p.kind, out, Game.count(out), p.job])
	Game.day -= 1


## Kitchen: buy it for the farmhouse, cook two meals, eat one from the hotbar.
func _test_kitchen() -> void:
	Game.add_coins(Game.KITCHEN.price)
	_log("kitchen: house level=%d bought=%s" % [Game.house_level(), Game.buy_kitchen()])
	for id in ["carrot", "potato", "flour", "cheese"]:
		Game.inventory.erase(id)
	Game.add_item("carrot", 2)
	Game.add_item("potato", 1)
	Game.add_item("flour", 1)
	Game.add_item("cheese", 1)
	main.open_house()
	await _frames(5)
	_log("house panel buttons: %s" % [main.hud.modal.buttons.keys()])
	main.hud.modal.buttons.kitchen.pressed.emit()
	await _frames(5)
	var kp = main.hud.modal
	_log("kitchen panel: can cook soup=%s toast=%s omelette=%s" % [not kp.buttons["cook:soup"].disabled, not kp.buttons["cook:cheese_toast"].disabled, not kp.buttons["cook:omelette"].disabled])
	var m0 := Game.minutes
	kp.buttons["cook:soup"].pressed.emit()
	await _frames(3)
	kp.buttons["cook:cheese_toast"].pressed.emit()
	await _frames(3)
	await _shot("b31_kitchen")
	_log("cooked: soup=%d toast=%d carrots=%d minutes +%d hotbar=%s" % [Game.count("soup"), Game.count("cheese_toast"), Game.count("carrot"), Game.minutes - m0, Game.hotbar()])
	main.close_panels()
	await _frames(3)
	Game.energy = 20
	Game.select_slot(Game.hotbar().find("cheese_toast"))
	main.use_pressed()
	await _frames(3)
	_log("ate toast: energy=%d toast left=%d" % [Game.energy, Game.count("cheese_toast")])
	Game.energy = Game.max_energy()


## Shipping log milestones and Hana's requests, then the journal.
func _test_journal() -> void:
	var c0 := Game.coins
	for id in Game.CROP_ITEMS:
		Game.cargo[id] = Game.cargo_count(id) + 2
	Game.cargo["jar_turnip"] = Game.cargo_count("jar_turnip") + 10
	Game.cargo_changed.emit()
	var got := 0
	for id in Game.CROP_ITEMS + ["jar_turnip"]:
		got += Game.sell_cargo(id, 99)
	_log("shipped total=%d earned=%d milestones=%s bonus=%d" % [Game.shipped_total(), Game.earned_total, Game.milestones_done, Game.coins - c0 - got])
	# Hana: ask, then deliver.
	Game.hana.hearts = 25
	Game.hana.talked = false
	Game.hana.met = true
	Game.hana.request = {}
	if Game.day % 2 == 1:
		Game.day += 1
	var conv: Dictionary = main.hana.conversation()
	_log("hana asks: %s %s" % [conv.get("request", {}), conv.lines])
	main._end_dialogue(conv)
	var r: Dictionary = Game.hana.request
	if not r.is_empty():
		Game.inventory.erase(r.item)
		Game.add_item(r.item, int(r.n))
		Game.hana.talked = true
		var c1 := Game.coins
		var conv2: Dictionary = main.hana.conversation()
		main._end_dialogue(conv2)
		_log("delivered: deliver=%s paid=%d hearts=%d done=%d request=%s" % [conv2.get("deliver", false), Game.coins - c1, Game.hana.hearts, Game.hana.done, Game.hana.request])
	# A request you don't fill in time.
	Game.hana.talked = false
	Game.day += 2
	var conv3: Dictionary = main.hana.conversation()
	main._end_dialogue(conv3)
	Game.day += 4
	Game.hana.talked = true
	var conv4: Dictionary = main.hana.conversation()
	main._end_dialogue(conv4)
	_log("expired: %s request now=%s" % [conv4.get("expire", false), Game.hana.request])
	Game.day = 1
	main.open_journal()
	await _frames(5)
	await _shot("b32_journal")
	main.close_panels()


## Decorations: paint a few from the Decor group, erase one, see the lamp at night.
func _test_decor(b) -> void:
	Game.add_coins(2000)
	if not b.active:
		b.enter()
	await _frames(3)
	var occ: Dictionary = main.world.occupancy()
	var free: Array = []
	for j in range(8, 17):
		for i in range(7, 17):
			var t := Vector2i(i, j)
			if Game.owned(t) and not occ.has(t):
				free.append(t)
	_log("decor: %d free tiles" % free.size())
	var wl: Array = Game.layout.get("props", []).filter(func(q): return q.kind == "well")
	if not wl.is_empty():
		_log("shed over the old well: '%s'" % b._piece_fits({"kind": "shed", "x": int(wl[0].x), "z": int(wl[0].z), "rot": 0, "id": -5}, {}, []))
	var kinds := ["flowers", "flowers", "hedge", "bench", "lamp", "scarecrow", "birdbath", "sapling", "apple", "windpump", "watertower"]
	var c0 := Game.coins
	for k in mini(kinds.size(), free.size()):
		b.select_tool("deco_" + kinds[k])
		b._painted.clear()
		b._paint(free[k])
	_log("decor placed: %d coins -%d sub-bar visible=%s" % [Game.layout.decor.size(), c0 - Game.coins, b._sub_bar.visible])
	await _frames(5)
	await _shot("b33_build_decor")
	b.select_tool("erase")
	b._painted.clear()
	if not free.is_empty():
		b._paint(free[0])
	_log("after erase: %d '%s'" % [Game.layout.decor.size(), b._status.text])
	b.select_tool("deco_flowers")
	b._painted.clear()
	if not free.is_empty():
		b._paint(free[0])
	# Paint: the house twice (red, then blue), the barn once.
	Game.add_coins(200)
	b.select_tool("paint")
	var hs: Dictionary = Game.layout.house
	b._press(Vector2i(hs.x, hs.z))
	b._press(Vector2i(hs.x, hs.z))
	var barn: Dictionary = Game.done_piece("barn")
	if not barn.is_empty():
		b._press(Vector2i(barn.x, barn.z))
	_log("paint: house=%s barn=%s '%s'" % [hs.get("paint", 0), barn.get("paint", 0), b._status.text])
	await _frames(5)
	await _shot("b39_paint")
	b.select_tool("coop")
	await _frames(3)
	await _shot("b34_build_buildings_group")
	b.exit()
	await _frames(5)
	Game.minutes = 20 * 60 + 30
	await _frames(80)
	if free.size() > 4:
		_focus(Game.tile_world(free[4].x, free[4].y), 6.0)
	await _frames(30)
	await _shot("b35_decor_evening")
	main.camera.target = main.player
	Game.minutes = 9 * 60


## Sheep and ducks: need the bigger barn / coop; wool every 3 fed days, a duck egg daily.
func _test_new_animals(b) -> void:
	var barn: Dictionary = Game.done_piece("barn")
	var coop: Dictionary = Game.done_piece("coop")
	_log("homes: barn=%s coop=%s" % [not barn.is_empty(), not coop.is_empty()])
	Game.add_coins(6000)
	if not barn.is_empty():
		barn.level = 1
		_log("sheep in a small barn: '%s'" % Game.buy_animal("sheep"))
		barn.level = 2
		_log("sheep in a bigger barn: '%s' residents=%d/%d" % [Game.buy_animal("sheep"), Game.piece_residents(barn), Game.piece_room(barn)])
	if coop.is_empty():
		# The erase test took the coop down: put one back in the pen, properly.
		if not b.active:
			b.enter()
		b.select_tool("coop")
		await _frames(2)
		var placed := false
		for rot in [0.0, PI / 2.0, PI, -PI / 2.0]:
			b.piece_rot = rot
			for j in range(0, Game.LAND_SIZE):
				for i in range(0, Game.LAND_SIZE):
					if placed:
						break
					var at: Vector2i = b._piece_origin("coop", Vector2i(i, j))
					if b._piece_problem("coop", at, rot) == "":
						b._show_piece_ghost(Vector2i(i, j))
						b._place_piece(Vector2i(i, j))
						placed = true
		b.exit()
		await _frames(3)
		for q in Game.layout.pieces:
			if q.kind == "coop":
				q.built = Game.PIECES.coop.sessions
				q.stocked = true
		main.world.refresh_pieces()
		coop = Game.done_piece("coop")
		_log("coop put back: %s" % [placed])
	if not coop.is_empty():
		coop.level = 2
		_log("duck: '%s'" % Game.buy_animal("duck"))
		_log("duck 2: '%s'" % Game.buy_animal("duck"))
	_log("arrived=%d" % Game.deliver_animals())
	main._sync_animals()
	var kinds := {}
	for id in Game.animals:
		kinds[Game.animals[id].kind] = int(kinds.get(Game.animals[id].kind, 0)) + 1
	_log("animals now: %s" % [kinds])
	for q in Game.layout.pieces:
		q.repair = false
	for d in 3:
		Game.feeder = Game.animals.size()
		Game.water = Game.animals.size()
		Game.animals_overnight()
	for id in Game.animals:
		var a: Dictionary = Game.animals[id]
		if a.kind in ["sheep", "duck"]:
			var prod := Game.product_of(a.kind)
			var n0 := Game.count(prod)
			var th: Dictionary = {"kind": "animal", "id": id}
			_log("%s %s ready=%s prompt='%s'" % [a.kind, a.name, a.product_ready, main._thing_prompt(th)])
			Game.inventory.erase("wool")
			main._do_interact(th)
			await _frames(3)
			_log("  -> %s %d" % [prod, Game.count(prod)])
	main.animals.refresh()
	_focus(main.animals.FEEDER, 5.5)
	await _frames(40)
	await _shot("b36_sheep_ducks")
	main.camera.target = main.player
	if not barn.is_empty():
		main.open_home(barn)
		await _frames(5)
		await _shot("b37_barn_panel")
		main.close_panels()


## Stable and horse: build the stable, buy a horse, ride it, hop off.
func _test_horse(b) -> void:
	if not b.active:
		b.enter()
	# Horses need a pen of their own: one in the north-west corner.
	b.select_tool("stable")
	b.piece_rot = 0.0
	await _frames(2)
	_log("stable with no free pen: '%s'" % b._piece_problem("stable", Vector2i(0, 4), PI))
	b.select_tool("pen")
	b._zone_idx = -1
	b._drag_corner = -1
	b._apply_field(Rect2i(0, 0, 3, 3))
	_log("horse pen: pens=%d '%s'" % [Game.pens().size(), b._status.text])
	b.select_tool("stable")
	var spot := Vector2i(-1, -1)
	var spot_rot := 0.0
	var best := 1e9
	for rot in [0.0, PI / 2.0, PI, -PI / 2.0]:
		for j in range(0, Game.LAND_SIZE):
			for i in range(0, Game.LAND_SIZE):
				var at: Vector2i = b._piece_origin("stable", Vector2i(i, j))
				if b._piece_problem("stable", at, rot) == "":
					var d := Vector2(i - 12, j - 12).length()
					if d < best:
						best = d
						spot = Vector2i(i, j)
						spot_rot = rot
	if spot.x >= 0:
		b.piece_rot = spot_rot
		b._show_piece_ghost(spot)
		b._place_piece(spot)
	b.exit()
	await _frames(5)
	var st: Dictionary = {}
	for q in Game.layout.pieces:
		if q.kind == "stable":
			st = q
	_log("stable at %s placed=%s" % [spot, not st.is_empty()])
	if st.is_empty():
		return
	st.built = Game.PIECES.stable.sessions
	st.stocked = true
	main.world.refresh_pieces()
	Game.add_coins(3000)
	_log("buy horse: '%s'" % Game.buy_animal("horse"))
	Game.deliver_animals()
	main._sync_animals()
	var hid := ""
	for id in Game.animals:
		if Game.animals[id].kind == "horse":
			hid = id
	_log("horse: %s %s" % [hid, Game.animals.get(hid, {}).get("name", "")])
	if hid == "":
		return
	var th: Dictionary = {"kind": "animal", "id": hid}
	_log("prompt '%s'" % main._thing_prompt(th))
	# (Walking up to it is the usual interact; here we start out on open ground.)
	main.player.global_position = Game.tile_world(12, 14) + Vector3(0, 0.05, 0)
	await _frames(3)
	main._do_interact(th)
	await _frames(5)
	_log("riding=%s kind=%s at %s" % [main.player.ride != null, main.ride_kind, main.player.global_position])
	var p0: Vector3 = main.player.global_position
	var target: Vector3 = Game.tile_world(8, 9)
	_log("ride path: %s" % [main.world.find_path(main.player.global_position, target)])
	main.go_to(target, 0.2)
	var t0 := Time.get_ticks_msec()
	await _wait_walk()
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	_log("rode %.1f units in %.2fs, %.2f from the target" % [Vector2(main.player.global_position.x - p0.x, main.player.global_position.z - p0.z).length(), secs, main.player.flat_dist(target)])
	_focus(main.player.global_position, 4.5)
	await _frames(20)
	await _shot("b38_riding_horse")
	main.camera.target = main.player
	main.hop_off()
	await _frames(5)
	_log("hopped off: riding=%s horse visible=%s in its own pen=%s" % [main.player.ride != null, main.herd_of(hid).critters[hid].node.visible, main.herd_of(hid).pen_key == Game.piece_pen_key(st)])
	# Each pen keeps its own feeder and trough.
	var keys: Array = Game.pen_keys()
	var herds_txt := []
	for k in keys:
		herds_txt.append("%s:%d animals hay=%d water=%d used=%d/%d" % [k, Game.herd(k).size(), int(Game.pen(k).hay), int(Game.pen(k).water), Game.pen_used(k), Game.pen_area(Game.pen_by_id(int(k)))])
	_log("pens: %s herds=%d" % [herds_txt, main.herds.size()])
	for k in keys:
		Game.pen(k).hay = 0
	var rep2 := Game.animals_overnight()
	_log("overnight per pen: %s names=%s" % [rep2.get("pens", {}), keys.map(func(k): return Game.pen_name(k))])
	# A pen too small for its animals can't shrink; an occupied pen can't be erased.
	if not b.active:
		b.enter()
	b.select_tool("pen")
	var barn_p: Dictionary = Game.done_piece("barn")
	if not barn_p.is_empty():
		var bk := Game.piece_pen_key(barn_p)
		var saved := [barn_p.get("extra", 0), barn_p.get("others", {}).duplicate(), barn_p.get("level", 1)]
		barn_p.level = 2
		barn_p.extra = 3 # four cows: 12 tiles of pen
		barn_p.others = {}
		for k in Game.pens().size():
			if str(int(Game.pens()[k].id)) == bk:
				b._zone_idx = k
		var q: Dictionary = Game.pens()[b._zone_idx]
		_log("shrink a pen with 4 cows to 3 x 3: '%s'  ranch cow: '%s'" % [b._pen_problem(Rect2i(q.x, q.z, 3, 3)), Game.ranch_no_room("cow")])
		barn_p.extra = saved[0]
		barn_p.others = saved[1]
		barn_p.level = saved[2]
	b.select_tool("erase")
	b._painted.clear()
	b._paint(Vector2i(1, 1))
	_log("erase occupied pen: pens=%d '%s'" % [Game.pens().size(), b._status.text])
	b.exit()
	await _frames(3)


## The vintage roadster: year 2, trade the van in, 20 cargo, 30-minute trips.
func _test_roadster() -> void:
	var d0 := Game.day
	_log("roadster in year 1: '%s'" % Game.vehicle_block("roadster"))
	Game.day = 4 * Game.season_days + 1
	Game.cargo = {}
	Game.cargo_changed.emit()
	Game.add_coins(8000)
	var c0 := Game.coins
	var ti := Game.trade_in_value()
	_log("roadster in year 2: '%s' trade-in=%d price=%d bought=%s kind=%s cap=%d trip=%d paid=%d" % [Game.vehicle_block("roadster"), ti, Game.vehicle_price("roadster"), Game.buy_vehicle("roadster", 1), Game.truck_kind, Game.truck_capacity, Game.travel_minutes(), c0 - Game.coins])
	await _frames(5)
	_log("roadster paint=%s; repaint sky blue=%s paint=%s" % [Game.VEHICLE_PAINTS[Game.truck_paint][0], Game.repaint_vehicle(2), Game.VEHICLE_PAINTS[Game.truck_paint][0]])
	# The barn hides the truck stop from the camera: show it off on open ground for a moment.
	var tp: Vector3 = main.truck.position
	main.truck.position = Game.tile_world(15, 9) + Vector3(0, 0.04, 0)
	_focus(main.truck.position, 3.5)
	await _frames(25)
	await _shot("b40_roadster")
	main.truck.position = tp
	main.camera.target = main.player
	Game.day = d0


## Fixes from the first play test.
func _test_playtest_fixes(b) -> void:
	# 1. The door asks before bed.
	var d0 := Game.day
	main.ask_bed()
	await _frames(3)
	var cp = main.hud.modal
	_log("bed question: %s '%s'" % [cp != null and cp.get_script() == main.ConfirmPanelScript, cp.text if cp else ""])
	await _shot("b41_bed_question")
	cp.buttons.no.pressed.emit()
	await _frames(3)
	_log("said not yet: modal=%s day %d -> %d" % [main.hud.is_modal_open(), d0, Game.day])
	# 2. Market tabs.
	var mk = main.MarketPanelScript.new()
	main.hud.open_modal(mk)
	await _frames(5)
	_log("market tabs: %s cards %s" % [mk._tab_list().map(func(t): return t[0]), mk._pages.keys().map(func(k): return "%s %d" % [k, mk._pages[k].grid.get_child_count()])])
	mk.buttons["tab:ranch"].pressed.emit()
	await _frames(5)
	await _shot("b42_market_ranch_tab")
	mk.show_tab("depot")
	await _frames(5)
	await _shot("b43_market_depot_tab")
	main.close_panels()
	await _frames(3)
	# 3. Progress bars and 3b. drying out.
	var tt := Vector2i(-1, -1)
	for t in main.plot.tiles:
		if not main.plot.in_greenhouse(t) and main.plot.tiles[t].get("spr", 0) == 0:
			tt = t
			break
	var d: Dictionary = main.plot.tiles[tt]
	d.tilled = true
	d.crop = "carrot"
	d.age = 1
	d.watered = true
	d["dry"] = 0
	main.plot._refresh(tt)
	await _frames(2)
	var fb: WorldBubble = main.plot.field_bubbles.get(main.plot.field_of(tt))
	_log("8f field bubble on a growing crop: %s short='%s' tone=%s; no bar=%s; status '%s'" % [fb != null, fb.text if fb else "", fb.tone if fb else "", d.node.get_node_or_null("Progress") == null, main.crop_status(tt)])
	var died := []
	for k in 3:
		d.watered = false
		died.append(main.plot.grow_day())
		if k == 1:
			_log("after 2 dry nights: dry=%d crop=%s status '%s'" % [d.dry, d.crop, main.crop_status(tt)])
	_log("after 3 dry nights: crop=%s died=%s" % [d.crop, died])
	# A row showing the three bar colours: watered, needs water today, wilting.
	var row: Array = []
	for t in main.plot.tiles:
		if not main.plot.in_greenhouse(t) and t.y == tt.y and main.plot.tiles[t].get("spr", 0) == 0 and t != tt:
			row.append(t)
	for k in mini(6, row.size()):
		var dd: Dictionary = main.plot.tiles[row[k]]
		dd.tilled = true
		dd.crop = ["turnip", "carrot", "potato"][k % 3]
		dd.age = 1 + k / 2
		dd.watered = k % 3 == 0
		dd["dry"] = 1 if k % 3 == 2 else 0
		main.plot._refresh(row[k])
	_focus(main.plot.tile_center(tt), 3.0)
	await _frames(3)
	# The farmer is elsewhere: show the bubbles anyway for the shot, and walk-up logic after.
	for k in main.plot.field_bubbles:
		main.plot.field_bubbles[k].visible = true
	main.plot._bubble_check = 999.0
	await _frames(22)
	fb = main.plot.field_bubbles.get(main.plot.field_of(tt))
	_log("8f field bubble after the dry nights: short='%s' tone=%s detail='%s'" % [fb.text if fb else "", fb.tone if fb else "", fb.detail.replace("\n", " | ") if fb else ""])
	await _shot("b47_crop_bars")
	main.plot._bubble_check = 0.0
	main.camera.target = main.player
	# 4. Game speed setting.
	Settings.set_value("game_speed", 2.0)
	_log("game speed set: %s (time scale in tests stays %s)" % [Settings.game_speed, Engine.time_scale])
	Settings.set_value("game_speed", 1.0)
	# 5. Pen gate side.
	if not b.active:
		b.enter()
	b.select_tool("pen")
	await _frames(2)
	var pp0: Dictionary = main.world.pen_parts()
	b.rotate_house()
	await _frames(3)
	var pp1: Dictionary = main.world.pen_parts()
	_log("pen gate: sides=%s side %s -> %s '%s'" % [pp0.get("gate_sides", []), pp0.get("gate_side", -1), pp1.get("gate_side", -1), b._status.text])
	await _shot("b44_pen_gate_moved")
	# 6. Decor ghost.
	b.select_tool("deco_bench")
	var occ: Dictionary = main.world.occupancy()
	var free := Vector2i(-1, -1)
	for j in range(8, 17):
		for i in range(7, 17):
			if free.x < 0 and Game.owned(Vector2i(i, j)) and not occ.has(Vector2i(i, j)):
				free = Vector2i(i, j)
	b._show_decor_ghost(free)
	_log("decor ghost at %s: %s ok=%s" % [free, b._ghost != null, b._ghost_ok])
	await _frames(3)
	await _shot("b45_decor_ghost")
	b._clear_ghost()
	# 7. A site built from part of the materials: put a shed up with 13 lumber.
	b.select_tool("shed")
	b.piece_rot = 0.0
	await _frames(2)
	var spot := Vector2i(-1, -1)
	for j in range(0, Game.LAND_SIZE):
		for i in range(0, Game.LAND_SIZE):
			if spot.x < 0 and b._piece_problem("shed", b._piece_origin("shed", Vector2i(i, j)), 0.0) == "":
				spot = Vector2i(i, j)
	if spot.x >= 0:
		b._show_piece_ghost(spot)
		_focus(Game.tile_world(spot.x, spot.y), 6.0)
		await _frames(10)
		await _shot("b48_shed_ghost_ok")
		var wl2: Array = Game.layout.get("props", []).filter(func(q): return q.kind == "well")
		if not wl2.is_empty():
			b._show_piece_ghost(Vector2i(int(wl2[0].x), int(wl2[0].z)))
			_focus(Game.tile_world(int(wl2[0].x), int(wl2[0].z)), 6.0)
			await _frames(10)
			await _shot("b49_shed_ghost_on_well")
		b._show_piece_ghost(spot)
		b._place_piece(spot)
	b.exit()
	await _frames(5)
	var shed: Dictionary = {}
	for q in Game.layout.pieces:
		if q.kind == "shed" and not Game.piece_done(q):
			shed = q
	if not shed.is_empty():
		Game.inventory.erase("lumber")
		Game.inventory.erase("stone")
		Game.add_item("lumber", 13)
		Game.energy = Game.max_energy()
		Game.minutes = 9 * 60
		await main._build_session({"kind": "site", "id": shed.id})
		_log("shed with 13 lumber: delivered=%s built=%d lumber left=%d prompt='%s'" % [shed.get("delivered", {}), shed.built, Game.count("lumber"), main._thing_prompt({"kind": "site", "id": shed.id})])
		Game.add_item("lumber", 20)
		Game.add_item("stone", 4)
		await main._build_session({"kind": "site", "id": shed.id})
		_log("then with all the lumber and 4 stone: delivered=%s built=%d (ready for %d)" % [shed.delivered, shed.built, Game.site_sessions_ready(shed, Game.PIECES.shed.cost, Game.PIECES.shed.sessions)])
		_focus(main.world.piece_center(shed), 5.0)
		await _frames(20)
		await _shot("b46_partial_site")
		main.camera.target = main.player
	# 8. Put the tool away.
	Game.select_slot(0)
	Game.toggle_slot(0)
	_log("toggle hoe off: slot=%d item='%s' hud label='%s'" % [Game.selected_slot, Game.selected_item(), main.hud.item_name_label.text])
	Game.toggle_slot(1)
	_log("toggle can on: slot=%d item='%s'" % [Game.selected_slot, Game.selected_item()])


## Second play test: keys in Build mode, resources line, forecast, greenhouse see-through, wells.
## The chibi farmer: every outfit, male and female; walking, a tool swing, a stretch.
func _test_chibi() -> void:
	if main.build and main.build.active:
		main.build.exit()
	await _frames(3)
	var p = main.player
	p.global_position = Game.tile_world(12, 14) + Vector3(0, 0.05, 0)
	for o in ["a", "b", "c", "d"]:
		for g in ["m", "f"]:
			Game.set_look(o, g)
			await _frames(4)
			var ch = p.chibi
			var ok: bool = ch != null and ch._head != null and ch._arm_r != null and ch._leg_l != null
			_log("chibi %s/%s ok=%s eyes=%d" % [o, g, ok, ch._eyes.size() if ch else -1])
			if g == "f" or o == "a":
				p.model.rotation.y = 0.6
				_focus(p.global_position + Vector3(0, 0.5, 0), 2.2)
				await _frames(20)
				await _shot("c_chibi_%s_%s" % [o, g])
	Game.set_look("a", "m")
	await _frames(4)
	# Walk a little, swing a tool, stretch.
	p.walk_to(p.global_position + Vector3(-1.5, 0, 0), 0.1)
	await _frames(20)
	await _shot("c_chibi_walk")
	await _frames(40)
	p.do_action(p.global_position + Vector3(0, 0, 1))
	await _frames(5)
	await _shot("c_chibi_swing")
	await _frames(30)
	p.chibi.emote("stretch")
	await _frames(25)
	await _shot("c_chibi_stretch")
	main.camera.target = p
	_log("chibi walk/swing/stretch done, classic back: %s" % [true])


## The farm feels alive: clouds, butterflies, birds, smoke, lit windows, puddles, fireflies,
## petals / leaves, a snowman, the miniature blur.
func _test_ambience() -> void:
	var a = main.ambience
	var d0 := Game.day
	var m0 := Game.minutes
	var w0 := Game.weather
	Game.day = 3 # spring
	Game.minutes = 11 * 60
	Game.weather = "sunny"
	a._on_new_day(Game.day)
	for b in a._birds:
		b.t = 0.0
	await _frames(60)
	var bf: int = a._butterflies.filter(func(x): return x.node.visible).size()
	var birds: int = a._birds.filter(func(x): return x.state == "perched").size()
	var clouds: int = a._clouds.filter(func(x): return x.visible).size()
	_log("alive day: butterflies=%d birds perched=%d clouds=%d petals=%s smoke=%d sway=%d blur=%s" % [bf, birds, clouds, a._petals.emitting, a._smoke.size(), a._swayers.size(), a._attrs.dof_blur_far_enabled])
	_focus(main.player.global_position, 9.0)
	await _frames(20)
	await _shot("d_alive_spring_day")
	# Walk toward a perched bird: it flies off.
	for b in a._birds:
		if b.state == "perched":
			main.player.global_position = Vector3(b.node.position.x + 0.5, 0.05, b.node.position.z + 0.5)
			break
	await _frames(10)
	_log("bird flew: %s" % [a._birds.any(func(x): return x.state == "flying")])
	# Dusk: lit windows and chimney smoke.
	Game.minutes = 19 * 60
	await _frames(30)
	_log("dusk: window glow=%.2f smoke on=%s" % [a._window_mats[0].emission_energy_multiplier if not a._window_mats.is_empty() else -1.0, a._smoke.values().any(func(p): return p.emitting)])
	_focus(main.world.door_point() if main.world else Vector3.ZERO, 6.0)
	await _frames(20)
	await _shot("d_alive_dusk")
	# Rain: puddles. Summer night: fireflies. Autumn: leaves. Winter: snowman.
	Game.weather = "rain"
	Game.minutes = 10 * 60
	await _frames(10)
	_log("rain puddles=%d" % a._puddles.filter(func(x): return x.visible).size())
	await _shot("d_alive_puddles")
	Game.weather = "sunny"
	Game.day = Game.season_days + 3
	Game.minutes = 21 * 60 + 30
	a._on_new_day(Game.day)
	await _frames(30)
	_log("summer night fireflies=%d" % a._fireflies.filter(func(x): return x.node.visible).size())
	_focus(main.player.global_position, 7.0)
	await _shot("d_alive_fireflies")
	Game.day = Game.season_days * 2 + 3
	Game.minutes = 11 * 60
	a._on_new_day(Game.day)
	await _frames(20)
	_log("autumn leaves=%s" % a._leaves.emitting)
	await _shot("d_alive_autumn")
	Game.day = Game.season_days * 3 + 3
	a._on_new_day(Game.day)
	await _frames(20)
	_log("winter snowman=%s at %s" % [a.has_snowman(), a._snowman.position if a.has_snowman() else Vector3.ZERO])
	if a.has_snowman():
		_focus(a._snowman.position, 5.0)
		await _frames(20)
		await _shot("d_alive_snowman")
	Game.day = d0
	Game.minutes = m0
	Game.weather = w0
	a._on_new_day(Game.day)
	main.camera.target = main.player
	await _frames(5)
	# The farm pet follows you, and naps on the porch at night.
	_log("pet: %s %s exists=%s" % [Game.pet.kind, Game.pet.name, main.pet != null])
	if main.pet:
		var p0: Vector3 = main.pet.position
		main.player.global_position = main.pet.position + Vector3(3.0, 0.05, 0)
		await _frames(60)
		_log("pet followed: moved %.2f, now %.2f from you" % [main.pet.position.distance_to(p0), Vector2(main.pet.position.x - main.player.global_position.x, main.pet.position.z - main.player.global_position.z).length()])
		_focus(main.player.global_position, 4.0)
		await _frames(10)
		await _shot("d_alive_pet")
		main._do_interact({"kind": "pet", "id": ""})
		Game.set_pet("cat")
		await _frames(5)
		_log("cat now: %s" % [main.pet != null and main.pet.kind == "cat"])
	# Animals: bedtime, and now and then a baby.
	Game.minutes = 22 * 60
	await _frames(240)
	var asleep := 0
	var total := 0
	for h in main.herds:
		for id in h.critters:
			total += 1
			if h.critters[id].asleep:
				asleep += 1
	_log("night: %d of %d animals asleep or in" % [asleep, total])
	Game.minutes = 8 * 60
	await _frames(10)
	for id in Game.animals:
		Game.animals[id].fed = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var births: Array = []
	for k in 80:
		births = Game.animal_births(rng)
		if not births.is_empty():
			break
	main.rebuild_herds()
	await _frames(5)
	_log("births: %s" % [births])
	Game.minutes = m0
	# Hay from the truck by hand: one at a time.
	var held0: bool = Game.barrow.held
	Game.barrow.held = false
	var hay_before := Game.count("hay")
	for id in Game.HEAVY:
		Game.inventory.erase(id)
	Game.cargo["hay"] = 5
	var got := Game.unload_cargo("hay", 5)
	var got2 := Game.unload_cargo("hay", 5)
	_log("hay from the truck by hand: took %d, then %d more (left in truck %d)" % [got, got2, Game.cargo_count("hay")])
	Game.cargo.erase("hay")
	Game.inventory["hay"] = hay_before
	Game.barrow.held = held0
	# Lumber is bulky: 5 by hand; the shed takes the rest and building sites use it from there.
	var lum0 := Game.count("lumber")
	var shed0: Dictionary = Game.shed.duplicate()
	Game.barrow.held = false
	Game.inventory["lumber"] = 0
	Game.cargo["lumber"] = 20
	var lg := Game.unload_cargo("lumber", 20)
	_log("lumber from the truck by hand: took %d (left %d) can_carry more: '%s'" % [lg, Game.cargo_count("lumber"), Game.can_carry("lumber")])
	Game.cargo.erase("lumber")
	Game.shed["lumber"] = 12
	var fake := {"delivered": {}, "stocked": false}
	var dropped := Game.site_drop_off(fake, {"lumber": 15})
	_log("site drop-off from hands + shed: %s, in hand %d, shed lumber %d, missing %s" % [dropped, Game.count("lumber"), Game.shed_count("lumber"), Game.site_missing(fake, {"lumber": 15})])
	Game.shed = shed0
	Game.inventory["lumber"] = lum0
	Game.barrow.held = held0
	# Pen gate where you click; a barn inside the pen.
	if not Game.pens().is_empty():
		var pen0: Dictionary = Game.pens()[0]
		var rr: Rect2i = main.world.pen_rect(pen0)
		var gb = main.build
		var before: Dictionary = main.world.pen_parts(pen0)
		var tries := [Vector2i(rr.position.x + 1, rr.position.y), Vector2i(rr.end.x - 1, rr.position.y + 1), Vector2i(rr.position.x, rr.end.y - 2), Vector2i(rr.position.x + 1, rr.end.y - 1)]
		var moved := false
		for gt in tries:
			if gb and not moved:
				gb._zone_idx = 0
				gb._set_gate(0, gt)
				moved = main.world.pen_parts(Game.pens()[0]).gate_in == gt
				_log("gate to %s: gate_in now %s (was %s) ok=%s" % [gt, main.world.pen_parts(Game.pens()[0]).gate_in, before.gate_in, moved])
		var big := {"id": 77, "x": 2, "z": 2, "w": 6, "h": 6}
		var inside := {"kind": "barn", "x": 4, "z": 4, "rot": 0.0, "id": -9}
		_log("barn inside a 6x6 pen: '%s'" % (gb._piece_fits(inside, big, []) if gb else "no build mode"))
	# Buildings fade when they hide a feeder you're at.
	var faded := []
	for h in main.herds:
		if h.active:
			main.player.global_position = h.FEEDER + Vector3(0, 0.05, 0)
			await _frames(40)
			var mx := 0.0
			for n in main.world._piece_nodes.values():
				mx = maxf(mx, float(n.get_meta("xr_a", 0.0)))
			faded.append("%s:%.2f" % [h.pen_key, mx])
	_log("x-ray at each feeder (max building fade): %s" % [faded])
	await _shot("d_xray_feeder")
	# Standing right behind the barn (as the camera sees it): the barn fades.
	var bp: Dictionary = Game.done_piece("barn")
	if not bp.is_empty():
		var fwd: Vector3 = -main.camera.global_transform.basis.z
		var flat := Vector3(fwd.x, 0, fwd.z).normalized()
		main.camera.target = main.player
		main.player.global_position = main.world.piece_center(bp) + flat * 1.9 + Vector3(0, 0.05, 0)
		await _frames(45)
		var bn = main.world._piece_nodes[int(bp.id)]
		_log("behind the barn: fade=%.2f see-through materials=%d" % [float(bn.get_meta("xr_a", 0.0)), (bn.get_meta("xr_fades", []) as Array).size()])
		await _shot("d_xray_behind_barn")
	# Feeding cadence: hens every 3 nights, big animals every 2.
	for k in Game.pen_keys():
		Game.pen(k).hay = Game.herd(k).size()
		Game.pen(k).water = Game.herd(k).size()
	for id in Game.animals:
		Game.animals[id].meal = 0
	var hay_left := []
	for night in 3:
		Game.animals_overnight()
		hay_left.append(Game.pen_keys().map(func(k): return int(Game.pen(k).hay)))
	_log("hay after nights 1-3 per pen (full=%s): %s" % [Game.pen_keys().map(func(k): return Game.herd(k).size()), hay_left])
	# Beyond the fence: Hana strolls, villagers on the road, the mail, the train, the boat.
	var cl = main.countryside
	if cl:
		Game.minutes = 10 * 60 + 5
		cl._next_walker = 0.0
		cl._next_train = 0.0
		cl._next_car = 0.0
		var h0: Vector3 = main.hana.position
		main.player.global_position = Game.tile_world(3, 3) + Vector3(0, 0.05, 0)
		await _frames(150)
		_log("beyond: walkers=%d mail=%s train=%s (%s %s) cars=%d (%s) boat=%s hana by the mailbox=%.2f (outside the farm=%s) village=%d" % [cl._walkers.size(), not cl._mail.is_empty(), cl._train.visible, cl.train_kind, cl.train_cars, cl.cars_sent, cl.last_car, cl._boat != null and cl._boat.visible, main.hana.position.distance_to(main.world.mailbox_pos), not Game.owned(Game.world_tile(main.hana.position)), main.world.village_houses.size()])
		# Talk to Hana by the mailbox, from inside the gate.
		main.player.global_position = Game.tile_world(10, 14) + Vector3(0, 0.05, 0)
		main.camera.target = main.player
		_focus(main.hana.position, 7.0)
		await _frames(20)
		_log("hana thing under the click: %s talk spot=%s" % [main._thing_at(main.hana.position), main.hana.talk_spot])
		await _click_world(main.hana.position)
		await _wait_modal()
		var talked: bool = main.hud.is_modal_open()
		for i in 6:
			if main.hud.is_modal_open() and main.hud.modal.buttons.has("next"):
				main.hud.modal.buttons["next"].pressed.emit()
				await _frames(5)
		if main.hud.is_modal_open() and main.hud.modal.buttons.has("close"):
			main.hud.modal.buttons["close"].pressed.emit()
		await _frames(5)
		_log("talked to Hana at the mailbox: %s, player stayed on the farm=%s (%.2f from her)" % [talked, Game.owned(Game.world_tile(main.player.global_position)), Vector2(main.player.global_position.x - main.hana.position.x, main.player.global_position.z - main.hana.position.z).length()])
		# The village: a request on the notice board, delivered from the mailbox.
		var vrng := RandomNumberGenerator.new()
		vrng.seed = 7
		for i in 6:
			Game.village_morning(vrng)
		var vid := ""
		for id in Game.VILLAGERS:
			if not Game.villager(id).request.is_empty():
				vid = id
				break
		_log("village requests: %s" % [Game.VILLAGERS.keys().map(func(id): return [id, Game.villager(id).request])])
		if vid != "":
			var rq: Dictionary = Game.villager(vid).request
			Game.add_item(rq.item, int(rq.n))
			var coins0 := Game.coins
			_focus(main.world.mailbox_pos, 7.0)
			await _frames(30)
			await _shot("v_board")
			_log("mailbox under the click: %s" % main._thing_at(main.world.mailbox_pos))
			await _click_world(main.world.mailbox_pos)
			await _wait_modal()
			await _shot("v_notice_board")
			var vp = main.hud.modal if main.hud.is_modal_open() else null
			if vp and vp.buttons.has("deliver:" + vid):
				vp.buttons["deliver:" + vid].pressed.emit()
				await _frames(5)
			_log("delivered to %s: +%d coins, pts=%d, request now %s" % [vid, Game.coins - coins0, int(Game.villager(vid).pts), Game.villager(vid).request])
			if main.hud.is_modal_open() and main.hud.modal.buttons.has("close"):
				main.hud.modal.buttons["close"].pressed.emit()
			await _frames(5)
		# Playtest 7g: clicking the notice board from deep in the farm said "Can't reach that spot"
		# (the lane outside the gate wasn't walkable for the path finder). Walk there from the door.
		if main.world.notice_pos != Vector3.INF:
			var w = main.world
			w.find_path(main.player.global_position, main.player.global_position) # make sure the walking grid is built
			var c0: Vector2i = w._free_cell_near(w._cell(main.house_door + Vector3(0, 0, 1.2)))
			main.player.global_position = w._cell_world(c0) + Vector3(0, 0.05, 0)
			main.player.stop_walking()
			await _frames(3)
			var nb_from := _flat_d(main.player.global_position, main.world.notice_pos)
			var stand: Vector3 = main._interact_pos({"kind": "mailbox", "id": ""})
			var nbp: Array = w.find_path(main.player.global_position, stand)
			var sc: Vector2i = w._cell(stand)
			_log("notice board path: stand on the lane is walkable=%s, %d waypoints" % [not w._nav.is_point_solid(sc), nbp.size()])
			main._begin_interact({"kind": "mailbox", "id": ""})
			for i in 900:
				await _frames(1)
				if main._interact.is_empty():
					break
			_log("notice board from by the house (%.1f away): board opened=%s, ended %.2f from the board" % [nb_from, main.hud.is_modal_open(), _flat_d(main.player.global_position, main.world.notice_pos)])
			if main.hud.is_modal_open() and main.hud.modal.buttons.has("close"):
				main.hud.modal.buttons["close"].pressed.emit()
			await _frames(5)
		# A neighbour drops by: talk over the fence.
		cl.start_visit("aiko")
		cl._visit.node.position = cl._visit_spot() + Vector3(0, 0, 0.8)
		cl._visit.path = [cl._visit_spot()]
		for i in 400:
			await _frames(1)
			if cl.visitor_id() != "":
				break
		var vpos: Vector3 = cl._visit.node.position if not cl._visit.is_empty() else Vector3.ZERO
		_focus(vpos, 7.0)
		await _frames(10)
		var pts0 := int(Game.villager("aiko").pts)
		_log("visitor waiting=%s under the click: %s" % [cl.visitor_id(), main._thing_at(vpos)])
		await _click_world(vpos)
		await _wait_modal()
		await _shot("v_visitor_talk")
		for i in 6:
			if main.hud.is_modal_open() and main.hud.modal.buttons.has("next"):
				main.hud.modal.buttons["next"].pressed.emit()
				await _frames(5)
		await _frames(5)
		_log("talked to Aiko over the fence: pts %d -> %d" % [pts0, int(Game.villager("aiko").pts)])
		# Hearts and gifts.
		var seeds0 := Game.count("seed_wheat")
		var g := Game.befriend("aiko", 30)
		_log("aiko hearts=%d gifts=%s seed_wheat +%d" % [Game.villager_hearts("aiko"), g, Game.count("seed_wheat") - seeds0])
		# Festival day: decorations, the crowd, and a basket.
		var vday0 := Game.day
		Game.day = vday0 - Game.day_of_season() + Game.festival_day()
		Game.minutes = 11 * 60
		await _frames(20)
		_log("festival day=%s (%s) deco=%s crowd=%d" % [Game.is_festival_day(), Game.festival().name, cl._fest_deco != null, cl._fest_people.size()])
		_focus(main.world.mailbox_pos + Vector3(0, 0, 1.0), 6.0)
		await _frames(10)
		await _shot("v_festival")
		var fav: String = Game.festival().favor[0]
		Game.add_item(fav, 6)
		Game.add_item("egg", 4)
		await _click_world(main.world.mailbox_pos)
		await _wait_modal()
		var fp = main.hud.modal if main.hud.is_modal_open() else null
		if fp:
			for i in 6:
				if fp.buttons.has("plus:" + fav):
					fp.buttons["plus:" + fav].pressed.emit()
					await _frames(3)
			for i in 4:
				if fp.buttons.has("plus:egg"):
					fp.buttons["plus:egg"].pressed.emit()
					await _frames(3)
			await _shot("v_festival_basket")
			var c1 := Game.coins
			if fp.buttons.has("enter"):
				fp.buttons["enter"].pressed.emit()
				await _frames(5)
			_log("festival basket: +%d coins ribbons=%s entered=%s" % [Game.coins - c1, Game.ribbons, Game.festival_entered])
			if main.hud.is_modal_open() and main.hud.modal.buttons.has("close"):
				main.hud.modal.buttons["close"].pressed.emit()
			await _frames(5)
		if Game.season() == "summer":
			Game.minutes = 21 * 60
			await _frames(60)
			await _shot("v_fireworks")
		Game.day = vday0
		Game.minutes = 10 * 60
		await _frames(10)
		_log("after the festival: deco=%s crowd=%d" % [cl._fest_deco != null, cl._fest_people.size()])
		_focus(main.hana.position, 4.0)
		await _frames(15)
		await _shot("d_hana_mailbox")
		_focus(Vector3(4.0, 0, 13.5), 9.0)
		await _frames(20)
		await _shot("d_alive_village_road")
		_focus(Vector3(cl._train.position.x if cl._train.visible else 0.0, 0, main.world.track_z), 9.0)
		await _frames(10)
		await _shot("d_alive_train")
		_focus(main.world.pond_center, 5.0)
		await _frames(10)
		await _shot("d_alive_boat")
		main.camera.target = main.player
		Game.minutes = m0


func _test_playtest2(b) -> void:
	# Vehicle colour: repaint the pickup; its blue panels take the new colour.
	Game.add_coins(300)
	var rp := Game.repaint_vehicle(1)
	await _frames(3)
	var painted := 0
	for mi in main.truck._model.find_children("*", "MeshInstance3D", true, false):
		for si in (mi as MeshInstance3D).mesh.get_surface_count():
			if (mi as MeshInstance3D).get_surface_override_material(si) != null:
				painted += 1
	_log("pickup repaint=%s paint=%s painted surfaces=%d" % [rp, Game.VEHICLE_PAINTS[Game.truck_paint][0], painted])
	if not b.active:
		b.enter()
	b.select_tool("coop")
	for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = true
		b.handle_input(ev)
	_log("after WASD the tool is still: %s" % b.tool)
	var ev2 := InputEventKey.new()
	ev2.keycode = KEY_6
	ev2.pressed = true
	b.handle_input(ev2)
	_log("key 6 -> %s; resources '%s'" % [b.tool, b._layer.find_child("Resources", true, false).text])
	b.exit()
	await _frames(3)
	_log("forecast: %s (tomorrow=%s)" % [Game.forecast(), Game.weather_tomorrow])
	# Greenhouse: step inside, the upper part hides.
	var gh: Dictionary = Game.done_piece("greenhouse")
	if not gh.is_empty():
		var p0: Vector3 = main.player.global_position
		main.player.global_position = main.world.piece_center(gh) + Vector3(0, 0.05, 0)
		await _frames(3)
		var up: Node3D = main.world._piece_nodes[int(gh.id)].get_node_or_null("Upper")
		_log("inside the greenhouse: upper visible=%s" % [up.visible if up else "?"])
		_focus(main.world.piece_center(gh), 5.0)
		await _frames(20)
		await _shot("b48_greenhouse_inside")
		main.camera.target = main.player
		main.player.global_position = Game.tile_world(12, 14) + Vector3(0, 0.05, 0)
		await _frames(3)
		_log("outside again: upper visible=%s" % [up.visible if up else "?"])
	# Watering uses water from the can; the well fills it.
	Game.can_water = 1
	var t := Vector2i(-1, -1)
	for tt in main.plot.tiles:
		var d: Dictionary = main.plot.tiles[tt]
		if d.tilled and not d.watered and d.crop == "" and not main.plot.in_greenhouse(tt):
			t = tt
			break
	var t2 := Vector2i(-1, -1)
	for tt in main.plot.tiles:
		var d: Dictionary = main.plot.tiles[tt]
		if tt != t and d.tilled and not d.watered and d.crop == "" and not main.plot.in_greenhouse(tt):
			t2 = tt
			break
	var a1: String = main.plot.use_item(t, "can", true) if t.x >= 0 else "?"
	var a2: String = main.plot.use_item(t2, "can", true) if t2.x >= 0 else "?"
	_log("water with 1 left: first='%s' second='%s' can=%d" % [a1, a2, Game.can_water])
	var wl: Dictionary = {}
	for pr in Game.layout.props:
		if pr.kind == "well":
			wl = pr
	if not wl.is_empty():
		var th: Dictionary = {"kind": "prop", "id": wl.id}
		Game.select_slot(Game.hotbar().find("can"))
		_log("well prompt: '%s'" % main._thing_prompt(th))
		main._swing_at_prop(th)
		_log("filled: can=%d/%d" % [Game.can_water, Game.can_capacity()])
		Game.select_slot(Game.hotbar().find("pickaxe"))
		main._swing_at_prop(th)
		_log("pickaxe on the only well: still there=%s" % [Game.layout.props.has(wl)])


func _wait_walk() -> void:
	var q := 0
	await _frames(2)
	while main.player.is_auto_walking() and q < 900:
		q += 1
		await _frames(1)


func _focus(at: Vector3, z: float) -> void:
	main.camera.target = null
	main.camera._focus = at
	main.camera.zoom = z
	main.camera.size = z


## Greenhouse: locked until autumn; blueprint, build, then a summer crop grows inside in winter.
func _test_greenhouse(b) -> void:
	var day0 := Game.day
	if not b.active:
		b.enter()
	b.select_tool("greenhouse")
	b.piece_rot = 0.0
	await _frames(3)
	var spot := Vector2i(-1, -1)
	var best := 1e9
	for j in range(0, Game.LAND_SIZE):
		for i in range(0, Game.LAND_SIZE):
			var at: Vector2i = b._piece_origin("greenhouse", Vector2i(i, j))
			if b._piece_fits({"kind": "greenhouse", "x": at.x, "z": at.y, "rot": 0.0, "id": -1}, {}, []) == "":
				var d := Vector2(i - 12, j - 12).length()
				if d < best:
					best = d
					spot = Vector2i(i, j)
	_log("greenhouse spot: %s owned=%s parcel=%s" % [spot, Game.layout.get("owned", []), Game.parcel_at(spot)])
	for tt in [Vector2i(6, 8), Vector2i(5, 5), Vector2i(4, 4), spot]:
		_log("  path to %s owned=%s: %d" % [tt, Game.owned(tt), main.world.find_path(main.player.global_position, Game.tile_world(tt.x, tt.y)).size()])
	_nav_map()
	if spot.x < 0:
		b.exit()
		return
	Game.day = 1 # spring, year 1: still locked
	b._show_piece_ghost(spot)
	if b._ghost_ok:
		b._place_piece(spot)
	_log("greenhouse locked: n=%d '%s'" % [Game.layout.pieces.filter(func(q): return q.kind == "greenhouse").size(), b._status.text])
	Game.day = 2 * Game.season_days + 1 # autumn
	b._show_piece_ghost(spot)
	if b._ghost_ok:
		b._place_piece(spot)
	_log("greenhouse blueprint: n=%d '%s'" % [Game.layout.pieces.filter(func(q): return q.kind == "greenhouse").size(), b._status.text])
	b.exit()
	await _frames(10)
	var gl: Array = Game.layout.pieces.filter(func(q): return q.kind == "greenhouse")
	if gl.is_empty():
		Game.day = day0
		return
	var gp: Dictionary = gl[0]
	var pth: Array = main.world.find_path(main.player.global_position, main.world.piece_center(gp))
	_log("path to greenhouse site from %s: %d pts, ends %s (centre %s) %s" % [main.player.global_position, pth.size(), pth[-1] if not pth.is_empty() else null, main.world.piece_center(gp), pth])
	Game.add_item("lumber", 60)
	Game.add_item("stone", 40)
	Game.add_item("glass", 20)
	for k in Game.PIECES.greenhouse.sessions:
		Game.energy = Game.MAX_ENERGY
		Game.minutes = 9 * 60
		var bb: int = gp.built
		main._begin_interact({"kind": "site", "id": gp.id})
		var q := 0
		while int(gp.built) == bb and q < 900:
			q += 1
			await _frames(1)
		if int(gp.built) == bb:
			_log("  greenhouse session %d: no progress, farmer at %s tile %s, %.2f from the centre (range %.2f), path now %s" % [k, main.player.global_position, Game.world_tile(main.player.global_position), Vector2(main.player.global_position.x, main.player.global_position.z).distance_to(Vector2(main.world.piece_center(gp).x, main.world.piece_center(gp).z)), main._interact_range({"kind": "site", "id": gp.id}), main.world.find_path(main.player.global_position, main.world.piece_center(gp))])
	var ght: Array = main.plot.tiles.keys().filter(func(t): return main.plot.in_greenhouse(t))
	_log("greenhouse built=%d/%d beds=%d glass left=%d" % [gp.built, Game.PIECES.greenhouse.sessions, ght.size(), Game.count("glass")])
	if ght.is_empty():
		Game.day = day0
		return
	# Winter: tomatoes are summer-only. Out in the field they can't be planted; inside they can.
	Game.day = 3 * Game.season_days + 1
	Game.add_item("seed_tomato", 4)
	var ft := Vector2i(-1, -1)
	for t in main.plot.tiles:
		if not main.plot.in_greenhouse(t):
			ft = t
			break
	if ft.x >= 0:
		main.plot.tiles[ft].tilled = true
		_log("winter field plant tomato: '%s'" % main.plot.action_for(ft, "seed_tomato"))
	_log("winter hotbar has tomato: %s; shop has tomato: %s" % ["seed_tomato" in Game.hotbar(), "seed_tomato" in Game.shop_items()])
	var gt := Vector2i(main.plot.GH + 2, 2)
	Game.energy = Game.MAX_ENERGY
	Game.minutes = 9 * 60
	var walk: Array = main.world.find_path(main.player.global_position, main.plot.tile_center(gt))
	_log("path into greenhouse: %d waypoints" % walk.size())
	main.go_to(main.plot.tile_center(gt), 0.2)
	var wq := 0
	while main.player.auto_target != Vector3.INF and wq < 900:
		wq += 1
		await _frames(1)
	_log("walked into greenhouse: dist=%.2f frames=%d" % [main.player.flat_dist(main.plot.tile_center(gt)), wq])
	for item in ["hoe", "seed_tomato", "can"]:
		main.plot.use_item(gt, item, true)
	_log("greenhouse tile: %s" % main.plot.tiles[gt].crop)
	Game.weather = "rain"
	var r: Dictionary = main.plot.morning_update(true)
	_log("rainy new-season morning: gh watered=%s crop=%s (field withered=%d)" % [main.plot.tiles[gt].watered, main.plot.tiles[gt].crop, r.withered])
	Game.weather = "sunny"
	for d in 7:
		main.plot.tiles[gt].watered = true
		main.plot.grow_day()
	_log("greenhouse tomato after a week: age=%d ripe=%s" % [main.plot.tiles[gt].age, main.plot.is_ripe(gt)])
	main.camera.target = null
	main.camera._focus = main.world.piece_center(gp)
	main.camera.zoom = 7.0
	main.camera.size = 7.0
	await _frames(30)
	await _shot("b20_greenhouse")
	main.camera.target = main.player
	Game.day = day0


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
	# build-7n: the last tile shows its change when the tool lands.
	await get_tree().create_timer(main.player.action_left() + 0.05).timeout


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
	if DisplayServer.get_name() == "headless": # (quick logic runs without a screen)
		await _frames(2)
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	_log("%s player=%s day=%d %s" % [name, main.player.global_position, Game.day, Game.time_text()])


## Diagnostic: one row per tile row. ' ' not owned, 'R' reachable from the farmer,
## '#' all walking cells solid, 'x' some free cells but none reachable; 'P' farmer.
## Then props / pieces / pens / fields in the owned parcels.
func _nav_map() -> void:
	var w = main.world
	w.find_path(main.player.global_position, main.player.global_position)
	var nav: AStarGrid2D = w._nav
	var n: int = w.nav_cells()
	var start: Vector2i = w._free_cell_near(w._cell(main.player.global_position))
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e: Vector2i = c + d
			if e.x >= 0 and e.y >= 0 and e.x < n and e.y < n and not seen.has(e) and not nav.is_point_solid(e):
				seen[e] = true
				q.append(e)
	var pt: Vector2i = Game.world_tile(main.player.global_position)
	for j in w.size:
		var row := ""
		for i in w.size:
			var t := Vector2i(i, j)
			if t == pt:
				row += "P"
				continue
			var free := 0
			var reach := 0
			for a in w.NAV:
				for b2 in w.NAV:
					var c := Vector2i((i + w.RING) * w.NAV + a, (j + w.RING) * w.NAV + b2)
					if not nav.is_point_solid(c):
						free += 1
						if seen.has(c):
							reach += 1
			if not Game.owned(t) and free == 0:
				row += " "
			elif reach > 0:
				row += "R"
			elif free > 0:
				row += "x"
			else:
				row += "#"
		_log("navmap %02d |%s|" % [j, row])
	for p in Game.layout.get("props", []):
		if Game.owned(Vector2i(p.x, p.z)) and not Game.START_OWNED.has_point(Vector2i(p.x, p.z)):
			_log("navmap prop %s (%d,%d)" % [p.kind, p.x, p.z])
	for p in Game.layout.get("pieces", []):
		_log("navmap piece %s (%d,%d) rot=%.2f" % [p.kind, p.x, p.z, p.rot])
	for p in Game.pens():
		_log("navmap pen %s" % [p])
	_log("navmap fields %s blockers=%s owned=%s" % [Game.fields(), w.nav_blockers, Game.layout.get("owned", [])])


## 8e: our own farm pickup (art/truck.glb) and the reworked wheelbarrow, empty and loaded.
func _test_vehicles_8e_art() -> void:
	var tk: Node3D = main.truck
	if tk:
		var pk := tk.get_node_or_null("Pickup")
		var own := pk != null and pk.scene_file_path.contains("/art/")
		var cargo0: Dictionary = Game.cargo.duplicate()
		Game.cargo["pumpkin"] = Game.cargo_count("pumpkin") + 8
		Game.cargo["wheat"] = Game.cargo_count("wheat") + 8
		tk._refresh_crates()
		_log("8e truck model own=%s crates=%d" % [own, tk._crates.get_child_count()])
		_focus(tk.position + Vector3(0, 0.45, 0), 3.4)
		await _frames(20)
		await _shot("a_truck_8e")
		Game.cargo = cargo0
		tk._refresh_crates()
	var wb: Node3D = main.barrow
	if wb and not Game.barrow.held:
		_focus(wb.position + Vector3(0, 0.3, 0), 2.0)
		await _frames(20)
		await _shot("a_barrow_8e")
		var load0: Dictionary = Game.barrow.get("load", {}).duplicate()
		Game.barrow.load = {"hay": 10, "pumpkin": 10}
		wb._refresh_load()
		_log("8e barrow load shown=%d" % wb._load.get_child_count())
		await _frames(10)
		await _shot("a_barrow_8e_loaded")
		Game.barrow.load = load0
		wb._refresh_load()


func _log(s: String) -> void:
	log_lines.append(s)
	print("[autotest] ", s)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## In Build mode: press Yes on the question that's up (Bulldoze / Move).
func _yes() -> void:
	var b = main.build
	if b._confirm != null:
		b._confirm.buttons["yes"].pressed.emit()
	await _frames(3)


## build-7i: truck Load/Unload 1 / 5 / all, Buy under the price label, rest, past midnight,
## Move / Bulldoze / Upgrade.
## build-8f: Marlon's Dec 17 playtest stickies: seed groups + picker, the shovel digs up
## (the sickle only harvests), partial upgrades, hoe energy, field bubbles when near.
## build-8n: Marlon's Dec 18 evening list.
func _test_8n() -> void:
	_log("8n sprinkler prices: %d / quality %d; fish in PRODUCE=%s forage in PRODUCE=%s" % [Game.ITEMS.sprinkler.buy, Game.ITEMS.sprinkler_q.buy, "perch" in Game.PRODUCE, "morel" in Game.PRODUCE])
	# Rest as often as you like until 7 PM.
	var m0 := Game.minutes
	var e0 := Game.energy
	Game.minutes = 10 * 60
	Game.energy = 20
	var g1 := Game.rest()
	Game.energy = 20
	var g2 := Game.rest()
	Game.minutes = 20 * 60
	Game.energy = 20
	_log("8n rest at 10 AM: +%d, again +%d; at 8 PM: '%s'" % [g1, g2, Game.rest_block()])
	Game.minutes = m0
	Game.energy = e0
	# Sickle upgrade: copper harvests the next tiles in a row.
	var has_up: bool = Game.TOOL_UPGRADES.has("sickle")
	Game.coins += 500
	var bought := Game.buy_tool_upgrade("sickle")
	_log("8n sickle upgrade: in shop=%s bought=%s level=%d icon=%s" % [has_up, bought, Game.tool_level("sickle"), ResourceLoader.exists("res://ui/icons/copper_sickle.png")])
	# Paint: pick a colour, pay once.
	var b = main.build
	var hs: Dictionary = Game.layout.get("house", {})
	if b and not hs.is_empty():
		var p0 := int(hs.get("paint", 0))
		var c0 := Game.coins
		b._open_palette(hs, "house", "cabin")
		await _frames(3)
		var pick := (p0 + 2) % Game.PAINTS.size()
		b.palette_buttons[(p0 + 1) % Game.PAINTS.size()].pressed.emit()
		b.palette_buttons[pick].pressed.emit()
		var coins_mid := Game.coins
		await _shot("m16_paint_palette")
		b.palette_buttons["ok"].pressed.emit()
		await _frames(2)
		_log("8n paint: %d -> %d, paid %d (nothing while picking: %s), palette closed=%s" % [p0, int(hs.paint), c0 - Game.coins, coins_mid == c0, b.palette == null])
		hs["paint"] = p0
		main.world.refresh_house()


## build-8o: no classic farmer, pause sign, badge icons, roadside stall, truck styles.
func _test_8o() -> void:
	Game.set_look("classic", "m")
	_log("8o classic gone: look '%s', outfits offered=%s" % [Game.look, main.hud.has_method("badge_color")])
	Game.set_look("a", "m")
	var w = main.world
	# Stall: put some carrots out, walk there, open the panel, then a day of passers-by.
	Game.add_item("carrot", 12)
	var put := Game.stall_put("carrot", 8)
	var t := {"kind": "stall", "id": ""}
	var at: Vector3 = main._interact_pos(t)
	var reach: bool = w.reaches(main.player.global_position, at)
	main.player.global_position = main.house_door + Vector3(0, 0.05, 0.6)
	main.go_to(at, 0.1)
	await _wait_walk()
	var near := Vector2(main.player.global_position.x - at.x, main.player.global_position.z - at.z).length()
	main.open_stall()
	await _frames(30)
	await _shot("o1_stall_panel")
	main.close_panels()
	await _frames(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var sold := 0
	var coins0 := Game.coins
	for h in range(7, 19):
		sold += int(Game.stall_hour(h, rng).n)
	_log("8o stall: put %d, reachable=%s walked to within %.2f, sold %d in a day for %d coins, left %d; price %d vs market %d" % [put, reach, near, sold, Game.coins - coins0, int(Game.stall.get("carrot", 0)), Game.stall_price("carrot"), int(Game.ITEMS.carrot.sell)])
	var y := Game.stall_new_day()
	_log("8o stall new day: yesterday %s" % [y])
	Game.stall_take("carrot", 99)
	# Truck styles (pickup only): buy one of each slot and look at it.
	var kind0 := Game.truck_kind
	var capk0 := Game.truck_capacity
	Game.truck_kind = "pickup"
	Game.truck_capacity = int(Game.TRUCK_UPGRADES[0].cap)
	_log("8o truck kind was '%s'" % kind0)
	if Game.truck_kind == "pickup":
		Game.coins += 3000
		var cap0 := Game.truck_capacity
		var got := []
		for k in ["decal:badge", "wheels:whitewall", "rack", "bumper"]:
			got.append(Game.buy_style(k))
		_log("8o truck styles bought=%s capacity %d -> %d level=%d" % [got, cap0, Game.truck_capacity, Game.truck_level()])
		await _frames(30)
		var tr = main.truck
		if tr:
			# Out in the open (the silo hides its usual spot from the camera), seen close up.
			var tp: Vector3 = tr.global_position
			var tr_rot: float = tr.rotation.y
			tr.global_position = main.player.global_position + Vector3(1.4, 0, 1.6)
			tr.rotation.y = 0.6
			_focus(tr.global_position + Vector3(0, 0.4, 0), 2.2)
			await _frames(8)
			await _shot("o2_truck_styles")
			Game.buy_style("wheels:spokes")
			Game.buy_style("decal:stripe")
			await _frames(30)
			await _shot("o3_truck_styles_b")
			tr.global_position = tp
			tr.rotation.y = tr_rot
		_log("8o styles now %s" % [Game.truck_style])
		Game.truck_style = {}
		Game.truck_kind = kind0
		Game.truck_capacity = capk0
		Game.cargo_changed.emit()
		await _frames(10)
	# Pet, part 1: hearts from a daily pat, a daily find from 2 hearts.
	if main.pet:
		Game.pet["love"] = 1
		Game.pet["pat_day"] = -1
		Game.pet["dug_day"] = -1
		main.pet.pat()
		var love_after := Game.pet_love()
		main.pet.pat()
		var dug: Dictionary = main.pet.dig()
		var again: Dictionary = main.pet.dig()
		_log("8o pet: hearts 1 -> %d (second pat same day: %d), dug=%s, dug again same day=%s" % [love_after, Game.pet_love(), dug, again])
	# Farmer: a shiver and a sigh, and a diary line.
	if main.player.chibi:
		main.player.chibi.emote("shiver")
		await _frames(12)
		await _shot("o5_shiver")
		await _frames(60)
		main.player.chibi.emote("sigh")
		await _frames(30)
		await _shot("o6_sigh")
	var line := Game.write_diary()
	Game.diary.pop_back()
	_log("8o diary line: '%s'" % line)
	# Pause screen with the farm-name sign.
	main.open_settings()
	await _frames(6)
	await _shot("o4_pause_sign")
	main.close_panels()
	await _frames(3)


## build-8x: the front yard and the testing tools.
func _test_8x() -> void:
	var w = main.world
	var h: Dictionary = Game.layout.get("house", {})
	if w and not h.is_empty():
		var occ: Dictionary = w.occupancy()
		var yt: Array = w.yard_tiles(h)
		_log("8x yard: depth=%d tiles=%s ok=%s drawn=%s occupancy=%s node=%s" % [w.yard_depth(h), yt, w.yard_ok(h), w.yard_drawn, yt.map(func(t): return occ.get(t, "-") + ("" if Game.owned(t) else "(not owned)")), w.house_node.find_child("FrontYard", true, false) != null])
		var lvl0 := int(h.get("level", 1))
		for lv in [1, 3]:
			h["level"] = lv
			w.refresh_house()
			await _frames(6)
			_focus(Game.tile_world(h.x, h.z) + w.house_front(h) * 2.0, 5.0)
			await _frames(20)
			await _shot("x_yard_level%d" % lv)
		h["level"] = lvl0
		w.refresh_house()
	# Testing tools.
	var c0 := Game.coins
	var l0 := Game.count("lumber")
	main.open_debug_tools()
	await _frames(6)
	await _shot("x_testing_tools")
	var n: int = main.debug_buttons.size()
	if main.debug_buttons.has("Money:+10,000"):
		main.debug_buttons["Money:+10,000"].pressed.emit()
	if main.debug_buttons.has("Materials:+50 of each"):
		main.debug_buttons["Materials:+50 of each"].pressed.emit()
	if main.debug_buttons.has("Weather:Rain"):
		main.debug_buttons["Weather:Rain"].pressed.emit()
	_log("8x testing tools: %d buttons, coins +%d, lumber +%d, weather '%s'" % [n, Game.coins - c0, Game.count("lumber") - l0, Game.weather])
	main.close_panels()
	Game.coins = c0
	Game.inventory["lumber"] = l0
	main._dbg_weather("sunny")
	await _frames(3)


## build-8y: chore rewards, silo refill, field fences, one house window, hammer.
## build-8z: Marlon's Dec 20 stickies, first batch.
func _test_8z() -> void:
	# Journal: Close on screen, with a long diary.
	var keep_diary: Array = Game.diary.duplicate(true)
	main.open_journal()
	await _frames(20)
	var jp = main.hud.modal
	if jp:
		var vh: float = jp.get_viewport_rect().size.y
		var cr: Rect2 = jp.buttons.close.get_global_rect()
		_log("8z journal: close bottom=%d of %d ok=%s scrolls=%s" % [cr.end.y, vh, cr.end.y <= vh, jp.scroll.get_v_scroll_bar().max_value > jp.scroll.size.y])
		await _shot("z_journal")
		jp.buttons.tab_calendar.pressed.emit()
		await _frames(10)
		_log("8z calendar: close ok=%s" % [jp.buttons.close.get_global_rect().end.y <= vh])
		await _shot("z_journal_calendar")
	main.close_panels()
	Game.diary = keep_diary
	await _frames(3)
	# Testing tools: pick a material.
	var s0 := Game.count("stone")
	main.open_debug_tools()
	await _frames(12)
	if main.debug_buttons.has("add:stone"):
		main.debug_buttons["amount:50"].pressed.emit()
		main.debug_buttons["add:stone"].pressed.emit()
	_log("8z testing tools: stone +%d (expect 50)" % (Game.count("stone") - s0))
	await _shot("z_testing_tools")
	main.close_panels()
	Game.remove_item("stone", 50)
	await _frames(3)
	# DLC parts are hidden: the door opens the house window, no market days.
	var was_dlc: bool = Game.dlc
	Game.dlc = false
	main.enter_house()
	await _frames(12)
	var hp = main.hud.modal
	_log("8z hidden: interior=%s house window=%s inside shown=%s market day=%s next=%d" % [main.interior != null, hp != null, hp.buttons.inside.visible if hp and hp.buttons.has("inside") else "-", Game.is_market_day(7), Game.days_to_market()])
	await _shot("z_house_window")
	main.close_panels()
	Game.dlc = was_dlc
	# Basket in hand.
	var inv: Dictionary = Game.inventory.duplicate(true)
	Game.add_item("carrot", 3)
	Game.add_item("tomato", 2)
	Game.put_away()
	main.player._refresh_held()
	await _frames(20)
	_log("8z basket: held='%s' item='%s'" % [main.player.held_id, Game.selected_item()])
	_focus(main.player.global_position + Vector3(0, 0.4, 0), 2.6)
	await _frames(25)
	await _shot("z_basket")
	Game.inventory = inv
	Game.select_slot(0)
	main.player._refresh_held()
	# Trailer load.
	var tk = main.truck
	var keep_cargo: Dictionary = Game.cargo.duplicate()
	var keep_cap: int = Game.truck_capacity
	var keep_kind: String = Game.truck_kind
	Game.truck_kind = "pickup"
	Game.truck_capacity = int(Game.TRUCK_UPGRADES[-1].cap) + Game.rack_bonus()
	tk._refresh_upgrades()
	if Game.has_trailer():
		Game.cargo = {"carrot": Game.truck_capacity}
		Game.cargo_changed.emit()
		await _frames(3)
		_log("8z trailer: full: bed crates=%d trailer crates=%d" % [tk._crates.get_child_count(), tk._trailer_crates.get_child_count()])
		_focus(tk.global_position, 5.0)
		await _frames(25)
		await _shot("z_trailer")
		Game.cargo = {"carrot": 2}
		Game.cargo_changed.emit()
		_log("8z trailer: nearly empty: bed=%d trailer=%d" % [tk._crates.get_child_count(), tk._trailer_crates.get_child_count()])
	else:
		_log("8z trailer: this farm has none")
	Game.truck_kind = keep_kind
	Game.truck_capacity = keep_cap
	tk._refresh_upgrades()
	Game.cargo = keep_cargo
	Game.cargo_changed.emit()
	if not Game.is_blank() or main.build == null:
		return
	# A scratch layout: a big field, and a pen with a barn in it at the edge of the land.
	var keep: Dictionary = Game.layout
	var keep_plot: Dictionary = main.plot.to_dict()
	var keep_tr: Dictionary = Game.tractor.duplicate(true)
	var L: Dictionary = keep.duplicate(true)
	L.fields = [{"x": 14, "z": 1, "w": 7, "h": 5, "kind": "big"}, {"x": 1, "z": 1, "w": 3, "h": 3, "kind": "garden"}]
	L.props = [{"id": 1, "kind": "stump", "x": 6, "z": 2, "v": 3}]
	L.decor = {}
	L.pieces = [{"id": 900, "kind": "barn", "x": 0, "z": 18, "rot": PI / 2.0, "pen": 77, "built": 99}]
	L.pens = [{"id": 77, "x": 0, "z": 18, "w": 5, "h": 4}]
	L.owned = Game.parcels().map(func(p): return p.id)
	Game.layout = L
	main.world.refresh_field()
	main.world.refresh_pieces()
	main.world.refresh_pen()
	main.layout_changed()
	await _frames(10)
	var pp: Dictionary = main.world.pen_parts(L.pens[0])
	_log("8z pen gate: in=%s out=%s out owned=%s under barn=%s" % [pp.gate_in, pp.gate_out, Game.owned(pp.gate_out), pp.gate_in in main.world.piece_tiles(L.pieces[0])])
	_focus(Game.tile_world(2, 20), 7.0)
	await _frames(25)
	await _shot("z_pen_edge")
	# Marlon's case: the barn covers the middle of both sides that face the farm.
	var all_owned: Array = L.owned
	L.owned = []
	L.pens[0] = {"id": 77, "x": 7, "z": 13, "w": 5, "h": 4}
	L.pieces[0].x = 9
	L.pieces[0].z = 13
	L.pieces[0].rot = -PI / 2.0
	main.world.refresh_pieces()
	main.world.refresh_pen()
	var pe: Dictionary = main.world.pen_parts(L.pens[0])
	_log("8z pen gate, barn over the middles: in=%s out=%s out owned=%s" % [pe.gate_in, pe.gate_out, Game.owned(pe.gate_out)])
	_focus(Game.tile_world(9, 14), 7.0)
	await _frames(25)
	await _shot("z_pen_corner")
	L.owned = all_owned
	L.pens[0] = {"id": 77, "x": 0, "z": 18, "w": 5, "h": 4}
	L.pieces[0].x = 0
	L.pieces[0].z = 18
	L.pieces[0].rot = PI / 2.0
	main.world.refresh_pieces()
	main.world.refresh_pen()
	var b = main.build
	var keep_tool: String = b.tool
	var keep_z: int = b._zone_idx
	b.tool = "pen"
	b._zone_idx = 0
	b._drag_corner = 2
	var why: String = b._pen_problem(Rect2i(0, 18, 6, 5))
	b._apply_pen(Rect2i(0, 18, 6, 5))
	_log("8z extend a pen round its barn: '%s' pen now %s" % [why, Game.layout.pens[0]])
	# Garden limit.
	b.tool = "field"
	b._zone_idx = -1
	b._drag_corner = -1
	var gs: int = Game.garden_side
	Game.garden_side = 3
	_log("8z garden 3x3: '%s'  4x3: '%s'" % [b._field_problem(Rect2i(16, 18, 3, 3)), b._field_problem(Rect2i(7, 5, 4, 3))])
	Game.garden_side = gs
	b.tool = keep_tool
	b._zone_idx = keep_z
	# Harvest drag round a sprinkler.
	var gt: Array[Vector2i] = []
	for c in 3:
		for r in 3:
			var t := Vector2i(2000 + c, r)
			gt.append(t)
			if main.plot.tiles.has(t):
				var d: Dictionary = main.plot.tiles[t]
				d.tilled = true
				if c == 1 and r == 1:
					d.spr = 2
				else:
					d.crop = "turnip"
					d.age = 99
				main.plot._refresh(t)
	main._sel_a = Vector2i(2000, 0)
	main._sel_b = Vector2i(2002, 2)
	var acts := {}
	for t in gt:
		var a: String = main._sel_action(t, "sickle")
		acts[a] = int(acts.get(a, 0)) + 1
	main._sel_a = Vector2i(2001, 1)
	main._sel_b = Vector2i(2001, 1)
	_log("8z harvest drag over 8 crops + a sprinkler: %s; clicked alone: '%s'" % [acts, main._sel_action(Vector2i(2001, 1), "sickle")])
	main._sel_a = Vector2i.ZERO
	main._sel_b = Vector2i.ZERO
	# Tractor: half the field ripe; bubble over that half; harvests; says when the hopper is full.
	for t in main.plot.tiles:
		if main.plot.field_of(t) == 0:
			var d: Dictionary = main.plot.tiles[t]
			d.tilled = true
			d.crop = "wheat"
			d.age = 99 if t.x < 5 else 1
			main.plot._refresh(t)
	await _frames(5)
	var wb = main.plot.crop_bubbles.get("0:wheat")
	_log("8z part-ripe bubble at x=%.2f, ripe half centre x=%.2f" % [wb.position.x if wb else -99.0, main.plot.tile_center(Vector2i(2, 0)).x])
	if not Game.has_tractor():
		Game.tractor = {"x": 0.0, "z": 0.0, "rot": 0.0, "fuel": 40, "att": "harvester", "atts": ["harvester"], "hopper": {}}
	Game.tractor.att = "harvester"
	Game.tractor.fuel = 40
	Game.tractor.hopper = {}
	var at: Vector3 = main.plot.tile_center(Vector2i(2, 4))
	main.player.global_position = Vector3(at.x, 0.05, at.z) + Vector3(0.85, 0, 0)
	main.player.model.rotation.y = PI / 2.0
	main._tractor_work()
	var h1 := Game.hopper_used()
	Game.tractor.hopper = {"wheat": Game.HOPPER_CAP}
	main.player.global_position += Vector3(0.5, 0, 0)
	main.tractor_note = ""
	main._tractor_note_at = -100000
	main._tractor_work()
	var n1: String = main.tractor_note
	Game.tractor.hopper = {}
	Game.tractor.att = "tiller"
	main._tractor_work()
	_log("8z tractor: hopper after a pass=%d; full: '%s'; tiller on ripe: '%s'" % [h1, n1, main.tractor_note])
	_focus(main.plot.tile_center(Vector2i(6, 4)), 7.0)
	await _frames(25)
	await _shot("z_tractor_field")
	# The stump sprouts.
	var kinds := []
	for k in Game.STUMP_SPROUT_DAYS:
		main.world.grow_trees()
		kinds.append(L.props[0].kind if not L.props.is_empty() else "gone")
	_log("8z stump by day (%s): %s" % [Game.season(), kinds])
	Game.tractor = keep_tr
	Game.layout = keep
	main.world.refresh_field()
	main.world.refresh_pieces()
	main.world.refresh_pen()
	main.layout_changed()
	main.plot.from_dict(keep_plot)
	main.world.refresh_fence()
	await _frames(10)


## build-9a: the tester's list of Dec 24.
func _slot_mouse(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = get_viewport().get_screen_transform() * at
	ev.global_position = ev.position
	Input.parse_input_event(ev)


## A coop or barn just finished: pick who moves in first.
func _choose_first(kind: String) -> void:
	if kind != "" and main.hud.is_modal_open() and main.hud.modal.get("buttons") != null and main.hud.modal.buttons.has("first:" + kind):
		main.hud.modal.buttons["first:" + kind].pressed.emit()
		await _frames(5)


## Things moved in a test are usable again straight away.
func _no_rebuilds() -> void:
	for p in Game.layout.get("pieces", []):
		p.erase("redo")
	for q in Game.pens():
		q.erase("redo")
	main.world.refresh_pieces()
	main.world.refresh_pen()
	main.layout_changed()


## A clean blank farm to test on (all the land yours, a cabin, a well), and back again.
func _stage_in(parts := {}) -> Dictionary:
	main.close_panels()
	var keep := {"layout": Game.layout, "plot": main.plot.to_dict(), "order": Game.hotbar_order.duplicate(), "animals": Game.animals.duplicate(true),
		"pens": Game.pen_state.duplicate(true), "inv": Game.inventory.duplicate(true), "pos": main.player.global_position, "clock": Game.clock_running,
		"min": Game.minutes, "tut": Game.tutorial_step, "energy": Game.energy, "shed": Game.shed.duplicate(true), "tractor": Game.tractor.duplicate(true), "coins": Game.coins}
	Game.tutorial_step = -1
	Game.clock_running = false
	Game.minutes = 10 * 60
	Game.time_changed.emit(Game.day, Game.minutes)
	var L: Dictionary = Game.layout.duplicate(true)
	L.house = {"x": 10, "z": 3, "rot": 0.0, "level": 1}
	L.fields = []
	L.props = [{"id": 1, "kind": "well", "x": 1, "z": 1, "v": 0}]
	L.decor = {}
	L.roads = {}
	L.stop = {}
	L.pieces = []
	L.pens = []
	L.erase("path_rot")
	L.owned = Game.parcels().map(func(p): return p.id)
	L.merge(parts, true)
	Game.layout = L
	Game.animals = {}
	for id in main.world._parcel_nodes.keys():
		main.world._parcel_nodes[id].free()
	main.world._parcel_nodes.clear()
	main.world.refresh_fence()
	_stage_refresh()
	main.player.global_position = Game.tile_world(11, 7) + Vector3(0, 0.05, 0)
	await _frames(20)
	return keep


func _stage_refresh() -> void:
	for id in main.world._prop_nodes.keys():
		main.world._prop_nodes[id].queue_free()
	main.world._prop_nodes.clear()
	for p in Game.layout.get("props", []):
		main.world._add_prop(p)
	main.world.refresh_field()
	main.world.refresh_roads()
	main.world.refresh_house()
	main.world.refresh_pieces()
	main.world.refresh_pen()
	main.layout_changed()


func _stage_out(keep: Dictionary) -> void:
	main.close_panels()
	if main.build.active:
		main.build.exit()
	Game.hotbar_order = keep.order
	Game.layout = keep.layout
	Game.animals = keep.animals
	Game.pen_state = keep.pens
	Game.inventory = keep.inv
	Game.shed = keep.shed
	Game.tractor = keep.tractor
	Game.energy = keep.energy
	Game.coins = keep.coins
	Game.cargo_changed.emit()
	_stage_refresh()
	for pc in Game.parcels():
		if not pc.id in Game.layout.get("owned", []):
			main.world._add_parcel(pc)
	main.rebuild_herds()
	main.plot.from_dict(keep.plot)
	main.world.refresh_fence()
	Game.minutes = keep.min
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.clock_running = keep.clock
	Game.tutorial_step = keep.tut
	Game.select_slot(0)
	main.player.global_position = keep.pos
	main.camera.target = main.player
	await _frames(15)


## Save, load it back, and say what came back different in the layout and animals.
func _round_trip() -> Array:
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(main.plot.to_dict())))
	var L2: Dictionary = Game._clean_layout(d.layout)
	var out := []
	for k in ["pieces", "pens", "fields"]:
		var a: Array = Game.layout.get(k, [])
		for i in a.size():
			for f in a[i]:
				if f in ["repair"]:
					continue
				var got = L2[k][i].get(f)
				if JSON.stringify(got) != JSON.stringify(a[i][f]) and not (got == null and str(a[i][f]) in ["{ }", "{  }", "{}", "[]"]):
					out.append("%s[%d].%s %s -> %s" % [k, i, f, a[i][f], got])
	return out


## build-9b: a pen on its own, who moves in first, and rebuilding what you moved.
func _test_9b() -> void:
	if not Game.is_blank() or main.build == null:
		return
	var b = main.build
	var keep: Dictionary = await _stage_in({"pens": [{"id": 5, "x": 4, "z": 10, "w": 5, "h": 4}, {"id": 6, "x": 13, "z": 10, "w": 4, "h": 4}]})
	Game.add_coins(20000)
	# 1. A pen alone keeps two animals, of any kind.
	var r := [Game.buy_animal("chicken"), Game.buy_animal("cow"), Game.ranch_no_room("horse")]
	_log("9b pen alone: hen '%s' cow '%s', loose %s" % [r[0], r[1], Game.pens().map(func(q): return Game.pen_loose(q))])
	r = [Game.buy_animal("sheep"), Game.buy_animal("duck"), Game.buy_animal("chicken")]
	_log("9b pens full after four: '%s' '%s' then '%s'" % r)
	_log("9b delivered %d" % Game.deliver_animals())
	main._sync_animals()
	await _frames(5)
	_log("9b animals: %s" % [Game.animals.keys().map(func(id): return "%s=%s in %s" % [id, Game.animals[id].name, Game.animal_pen(id)])])
	for k in ["5", "6"]:
		Game.pen(k).hay = 2
		Game.pen(k).water = 2
	for d in 3:
		Game.animals_overnight()
	main.refresh_herds()
	var h5 = main.herd_by_key("5")
	_log("9b nest: %s eggs=%d hit=%s" % [h5.NEST, int(Game.pen("5").eggs), h5.eggs_hit(h5.COOP_EGGS)])
	_focus(Game.tile_world(10, 12), 6.5)
	await _frames(20)
	await _shot("9b_pens_alone")
	Game.animals["hen_p5_0"].hearts = 30
	var hen_name: String = Game.animals["hen_p5_0"].name
	# 2. A coop in pen 5: the hen moves in; then choose the first animals.
	Game.layout.pieces.append({"id": 901, "kind": "coop", "x": 6, "z": 11, "rot": 0.0, "built": 1, "stocked": true, "repair": false, "level": 1, "extra": 0, "incoming": 0, "job": {}, "others": {}, "inc_others": {}, "paint": 0, "delivered": {}})
	main.world.refresh_pieces()
	main.world.refresh_pen()
	main.layout_changed()
	await main._build_session({"kind": "site", "id": 901})
	await _wait_modal()
	await _shot("9b_who_moves_in")
	var coop: Dictionary = main._piece_by_id(901)
	_log("9b coop done: waiting=%s free=%d asks=%s loose=%s hen moved in with her name and hearts=%s animals=%d" % [Game.first_waiting(coop), Game.piece_free(coop), main.hud.modal.buttons.keys(), Game.pen_loose(Game.pen_by_id(5)), Game.animals.values().any(func(a): return a.name == hen_name and int(a.hearts) == 30), Game.animals.size()])
	var before := Game.animals.size()
	await _choose_first("duck")
	_log("9b chose ducks: animals %d -> %d, coop %s room %d/%d prompt '%s'" % [before, Game.animals.size(), Game.piece_herd(coop), Game.piece_residents(coop), Game.piece_room(coop), main._thing_prompt({"kind": "home", "id": 901})])
	_log("9b save: %s" % [_round_trip()])
	# 3. Move the coop's pen: it can't be used until it's rebuilt.
	Game.add_item("lumber", 40)
	Game.add_item("stone", 40)
	b.enter()
	b.select_tool("pen")
	b._zone_idx = 0
	b._drag_corner = 4
	b._apply_pen(Rect2i(4, 14, 5, 4), false)
	_log("9b move pen asks: '%s'" % (b._confirm.text if b._confirm else "nothing: " + b._status.text))
	b._drag_corner = 4
	await _yes()
	b._drag_corner = -1
	b._zone_idx = 1
	b._drag_corner = 4
	b._apply_pen(Rect2i(13, 14, 4, 4), true)
	b._drag_corner = -1
	b.exit()
	await _frames(10)
	coop = main._piece_by_id(901)
	Game.pen("5").eggs = 3
	var hen_id: String = Game.animals.keys().filter(func(id): return Game.animals[id].kind == "duck" and Game.animal_pen(id) == "5")[0]
	Game.animals[hen_id].product_ready = true
	var hearts0: int = Game.animals[hen_id].hearts
	Game.pen("5").hay = 0
	Game.pen("5").water = 0
	for d in 3:
		Game.animals_overnight()
	_log("9b moved: coop redo=%s pen6 redo=%s usable=%s animals=%d eggs taken=%d duck gives=%s hearts %d -> %d" % [coop.get("redo", {}), Game.pen_by_id(6).get("redo", {}), Game.piece_done(coop), Game.animals.size(), Game.collect_eggs("5"), Game.milk_cow(hen_id), hearts0, Game.animals[hen_id].hearts])
	_log("9b save while rebuilding: %s" % [_round_trip()])
	_focus(Game.tile_world(10, 16), 6.5)
	await _frames(20)
	await _shot("9b_rebuilding")
	Game.energy = 100
	var th: Dictionary = main._thing_at(main.world.piece_center(coop))
	_log("9b click it: %s '%s'" % [th, main._thing_prompt(th)])
	var tp: Dictionary = main._thing_at(Game.tile_world(14, 15))
	main.player.global_position = main.world.gates[6].mid + Vector3(0, 0.05, 0.4)
	for k in 2:
		await main._build_session({"kind": "site", "id": 901})
	await main._rebuild_session({}, Game.pen_by_id(6))
	_log("9b rebuilt: coop usable=%s eggs taken=%d pen6 redo=%s (its click was %s) energy=%d" % [Game.piece_done(coop), Game.collect_eggs("5"), Game.pen_by_id(6).get("redo", {}), tp, Game.energy])
	# 4. The shed's things wait too; a well doesn't need rebuilding.
	var shed := {"id": 902, "kind": "shed", "built": 3}
	Game.layout.pieces.append(shed.merged({"x": 18, "z": 14, "rot": 0.0, "stocked": true, "repair": false, "level": 1, "extra": 0, "incoming": 0, "job": {}, "others": {}, "inc_others": {}, "paint": 0, "delivered": {}}))
	Game.shed = {"lumber": 30}
	Game.inventory.erase("lumber")
	var m0 := Game.material_count("lumber")
	Game.start_rebuild(Game.layout.pieces[-1])
	_log("9b shed: lumber you can use %d -> %d while it's rebuilt; well needs %d sessions" % [m0, Game.material_count("lumber"), Game.rebuild_sessions({"kind": "well", "built": 1})])
	await _stage_out(keep)


## Type a number into a panel's quantity box, as a player would.
func _type_qty(panel, key: String, n: int) -> void:
	var f: LineEdit = panel.buttons[key]
	f.text = str(n)
	f.text_changed.emit(f.text)


## build-9i: small daily price changes.
func _test_9i() -> void:
	var d0 := Game.day
	var ps := Game.price_seed
	Game.price_seed = 12345
	var a := []
	var ups := 0
	var downs := 0
	var most := 0
	var least := 9
	for d in range(1, 113):
		var m := Game.price_moves(d)
		most = maxi(most, m.size())
		least = mini(least, m.size())
		for it in m:
			ups += 1 if int(m[it]) > 0 else 0
			downs += 1 if int(m[it]) < 0 else 0
		a.append(m)
	Game._moves.clear()
	var same := true
	for d in range(1, 113):
		same = same and JSON.stringify(Game.price_moves(d)) == JSON.stringify(a[d - 1])
	Game.day = 23
	var it: String = Game.price_moves(23).keys()[0]
	var tr := Game.price_trend(it)
	var usual := int(Game.ITEMS[it].sell)
	var cargo := Game.cargo.duplicate()
	var c0 := Game.coins
	var ship := Game.shipped.duplicate()
	var mile := Game.milestones_done.duplicate()
	Game.milestones_done = Game.MILESTONES.map(func(m): return m[0])
	Game.cargo = {it: 10}
	Game.sell_cargo(it, 10)
	_log("9i a year of prices: %d to %d a day, %d up, %d down, same after a reload=%s; '%s'" % [least, most, ups, downs, same, Game.price_line()])
	_log("9i %s %+d: usual %d, today %d, sold 10 for %d" % [it, tr, usual, Game.sell_price(it), Game.coins - c0])
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(main.plot.to_dict())))
	_log("9i seed saved=%s" % (int(d.price_seed) == 12345))
	Game.add_coins(c0 - Game.coins)
	Game.cargo = cargo
	Game.shipped = ship
	Game.milestones_done = mile
	Game.day = d0
	Game.price_seed = ps


## build-9h: the market screen: stalls as cards, and one deal for everything.
func _test_9h() -> void:
	if not Game.is_blank() or main.build == null:
		return
	var coop := _new_piece(971, "coop", 3, 11, PI / 2.0)
	var st := _new_piece(972, "stable", 12, 11, PI / 2.0)
	var keep: Dictionary = await _stage_in({"fields": [{"x": 2, "z": 17, "w": 3, "h": 3, "kind": "garden"}, {"x": 8, "z": 16, "w": 6, "h": 5, "kind": "big"}], "pieces": [coop, st],
		"pens": [{"id": 6, "x": 4, "z": 10, "w": 6, "h": 5}, {"id": 7, "x": 14, "z": 10, "w": 5, "h": 5}]})
	var hold := {"day": Game.day, "cargo": Game.cargo.duplicate(), "cap": Game.truck_capacity, "kind": Game.truck_kind, "up": Game.tools_up.duplicate(), "vil": Game.village.duplicate(true), "hana": Game.hana.duplicate(true), "rod": Game.has_rod, "keep": Game.market_keep.duplicate(),
		"ship": Game.shipped.duplicate(), "mile": Game.milestones_done.duplicate(), "style": Game.truck_style.duplicate(), "paint": Game.truck_paint}
	Game.milestones_done = Game.MILESTONES.map(func(m): return m[0]) # (no bonuses in the middle of the sums)
	hold["price"] = Game.price_seed
	Game.price_seed = 5
	Game.day = Game.season_days * 2 + Game.season_days - 5 # autumn, 5 days left
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.truck_kind = "pickup"
	Game.truck_capacity = 60
	Game.truck_style = {}
	Game.tools_up = {}
	Game.market_keep = {}
	Game.inventory = {"seed_turnip": 5}
	Game.cargo = {"turnip": 18, "pumpkin": 6, "egg": 12, "milk": 5, "wheat": 12}
	Game.villager("taro").request = {"item": "turnip", "n": 4, "reward": 300, "due": Game.day + 4}
	Game.villager("aiko").request = {"item": "egg", "n": 6, "reward": 200, "due": Game.day + 4}
	Game.villager("kenji").request = {}
	Game.hana.request = {}
	Game.add_coins(10000 - Game.coins)
	var mk = load("res://scripts/market_panel.gd").new()
	main.hud.open_modal(mk)
	await _frames(12)
	_log("9h opens on '%s', deal '%s', make the deal off=%s, window %s of %s" % [mk.tab, mk.problem(), mk.buttons.deal.disabled, mk.find_child("Window", true, false).get_global_rect(), mk.size])
	# 1. Keep, neighbours, Sell everything.
	mk.buttons["keep:wheat"].pressed.emit()
	await _frames(3)
	mk.buttons["sell_all"].pressed.emit()
	await _frames(12)
	_log("9h sell everything: %s (18 turnips, 4 for Taro; 12 eggs, 6 for Aiko; wheat kept); held '%s'" % [mk.sell, mk._held_text()])
	await _shot("9h_1_sell")
	var sells: int = mk._net()
	# 2. Seeds: facts, warnings, Fill.
	mk.show_tab("seeds")
	await _frames(3)
	var gard := 0
	var big := 0
	for t in main.plot.tiles:
		if main.plot.tiles[t].crop == "" and int(main.plot.tiles[t].get("spr", 0)) == 0:
			gard += 1 if main.plot.kind_at(t) == "garden" else 0
			big += 1 if main.plot.kind_at(t) == "big" else 0
	_log("9h fill turnip=%d (garden %d empty, 5 seeds at home), oats=%d (field %d), pumpkin=%d (too late: greenhouse only); '%s'" % [mk.fill_for("seed_turnip"), gard, mk.fill_for("seed_oats"), big, mk.fill_for("seed_pumpkin"), mk.stall_line("seeds")])
	mk.buttons["fill:seed_turnip"].pressed.emit()
	await _frames(3)
	_type_qty(mk, "qty:seed_oats", 40)
	await _frames(12)
	await _shot("9h_2_seeds")
	var filled: int = mk.want.get("seed_turnip", 0)
	# 3. Hardware.
	mk.show_tab("hardware")
	_type_qty(mk, "qty:lumber", 10)
	mk.buttons["upgrade:hoe"].pressed.emit()
	await _frames(12)
	await _shot("9h_3_hardware")
	# 4. Depot: a van, and what doesn't go with it.
	mk.show_tab("depot")
	mk.buttons["style:bumper"].pressed.emit()
	var a1: Array = mk.adds.keys()
	mk.buttons["van"].pressed.emit()
	await _frames(12)
	_log("9h bumper then van: %s -> %s, room %d, roadster locked=%s" % [a1, mk.adds.keys(), mk._capacity(), mk.buttons.has("roadster") and mk.buttons["roadster"].disabled])
	await _shot("9h_4_depot")
	# 5. Ranch.
	mk.show_tab("ranch")
	_type_qty(mk, "qtyanimal:duck", 9)
	var ducks: int = mk.animals.get("duck", 0)
	await _frames(12)
	await _shot("9h_5_ranch")
	_log("9h ducks: asked 9, room for %d; cow '%s'" % [ducks, mk.buttons["animal:cow"].text])
	# 6. Short of coins, then without the van it goes through.
	Game.add_coins(4000 - Game.coins)
	await _frames(2)
	var broke: String = mk.problem()
	var off: bool = mk.buttons.deal.disabled
	mk.show_tab("depot")
	mk.buttons["van"].pressed.emit()
	await _frames(2)
	_log("9h 4,000 coins with the van: '%s' off=%s; without: '%s'" % [broke, off, mk.problem()])
	var net: int = mk._net()
	var c0 := Game.coins
	var hoe0 := Game.tool_level("hoe")
	mk.buttons.deal.pressed.emit()
	await _frames(20)
	_log("9h deal: coins %+d (said %+d), cargo %s, turnip seeds %d, hoe level %d -> %d, ducks coming %d, empty again=%s, receipt '%s' / '%s'" % [Game.coins - c0, net, Game.cargo, filled, hoe0, Game.tool_level("hoe"), Game.layout.pieces.reduce(func(a, p): return a + int(p.get("inc_others", {}).get("duck", 0)) + int(p.get("incoming", 0)), 0) + Game.pens().reduce(func(a, q): return a + int(q.get("loose_inc", {}).get("duck", 0)), 0), mk.is_empty_deal(), mk.receipt.best, mk.receipt.waiting])
	mk.show_tab("sell")
	await _frames(12)
	await _shot("9h_6_done")
	mk.buttons.more.pressed.emit()
	await _frames(2)
	# 7. Truck too full, held +, typing, driving off.
	Game.truck_capacity = 45
	mk.show_tab("hardware")
	_type_qty(mk, "qty:stone", 999)
	var most: int = mk.want.get("stone", 0)
	mk.clear_deal()
	mk.show_tab("sell")
	await _frames(3)
	var pk: QtyPicker = mk.buttons["qtysell:egg"].get_parent()
	pk.plus.button_down.emit()
	await get_tree().create_timer(0.8).timeout
	var held := pk.value
	pk.plus.button_up.emit()
	pk.plus.pressed.emit()
	Settings.skip_ask = false
	mk.buttons.home.pressed.emit()
	await _frames(3)
	_log("9h stone that fits=%d; held + reached %d, after letting go %d; letters typed: %d; driving off asks=%s" % [most, held, pk.value, _letters(pk), mk.ask != null])
	Settings.skip_ask = true
	main.close_panels()
	await _frames(3)
	# 8. Saved: the kept list.
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(main.plot.to_dict())))
	_log("9h kept in the save: %s; pens etc. %s" % [d.market_keep, _round_trip()])
	# 8b. (9j) every stall has its keeper, and something to say in every season.
	var said := []
	for si in 4:
		Game.day = Game.season_days * si + 3
		var kp = load("res://scripts/market_panel.gd").new()
		main.hud.open_modal(kp)
		await _frames(2)
		for w in ["seeds", "hardware", "depot", "ranch"]:
			if str(kp.stall_line(w)) == "":
				said.append("%d %s silent" % [si, w])
		main.close_panels()
		await _frames(2)
	_log("9j portraits %s, silent: %s" % [["rosa", "walt", "dale", "june"].map(func(p): return ResourceLoader.exists("res://ui/icons/portrait_%s.png" % p)), said])
	# 9. Winter, and the phone version.
	Game.day = Game.season_days * 3 + 4
	var win = load("res://scripts/market_panel.gd").new()
	main.hud.open_modal(win)
	win.show_tab("seeds")
	await _frames(12)
	await _shot("9h_7_winter")
	_log("9h winter: '%s'" % win.stall_line("seeds"))
	main.close_panels()
	Game.day = Game.season_days * 2 + Game.season_days - 5
	Game.cargo = {"turnip": 18, "pumpkin": 6, "egg": 12, "milk": 5, "wheat": 12}
	Game.truck_capacity = 60
	load("res://scripts/market_panel.gd").force_compact = true
	var ph = load("res://scripts/market_panel.gd").new()
	main.hud.open_modal(ph)
	await _frames(5)
	ph.buttons["sell_all"].pressed.emit()
	await _frames(12)
	await _shot("9h_p1_sell")
	ph.show_tab("seeds")
	ph.buttons["fill:seed_turnip"].pressed.emit()
	await _frames(12)
	await _shot("9h_p2_seeds")
	for tb in ["hardware", "depot", "ranch"]:
		ph.show_tab(tb)
		await _frames(12)
		await _shot("9h_p_" + tb)
	ph.buttons["see"].pressed.emit()
	await _frames(12)
	await _shot("9h_p3_deal")
	_log("9h phone: deal opens=%s, make the deal ready=%s" % [ph._deal_view.visible, not ph.buttons.deal_mini.disabled])
	load("res://scripts/market_panel.gd").force_compact = false
	main.close_panels()
	Game.day = hold.day
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.cargo = hold.cargo
	Game.truck_capacity = hold.cap
	Game.truck_kind = hold.kind
	Game.truck_style = hold.style
	Game.truck_paint = hold.paint
	Game.tools_up = hold.up
	Game.village = hold.vil
	Game.hana = hold.hana
	Game.has_rod = hold.rod
	Game.market_keep = hold.keep
	Game.price_seed = hold.price
	Game.shipped = hold.ship
	Game.milestones_done = hold.mile
	await _stage_out(keep)


## build-9g: gate settings, the horse that waits, quantity boxes, the market's one Purchase.
func _test_9g() -> void:
	if not Game.is_blank() or main.build == null:
		return
	var st := _new_piece(951, "stable", 3, 11, PI / 2.0)
	st.others = {"horse": 2}
	var keep: Dictionary = await _stage_in({"pieces": [st], "pens": [{"id": 5, "x": 5, "z": 10, "w": 5, "h": 5}]})
	Game.pen("5").hay = 9
	Game.pen("5").water = 9
	main.refresh_herds()
	var q: Dictionary = Game.pens()[0]
	var g: Dictionary = main.world.gates[5]
	var pp: Dictionary = main.world.pen_parts(q)
	var outside: Vector3 = Game.tile_world(pp.gate_out.x, pp.gate_out.y)
	var inside: Vector3 = Game.tile_world(pp.gate_in.x, pp.gate_in.y)
	if main.pet:
		main.pet.position = Vector3(-9, 0, -9)
	# 1. Clicks step the gate on, from across the farm, without walking there.
	Game.put_away()
	main.player.global_position = Game.tile_world(15, 5) + Vector3(0, 0.05, 0)
	var was: Vector3 = main.player.global_position
	var seen := [Game.gate_mode(q)]
	for k in 3:
		_focus(g.mid, 4.0)
		await _frames(12)
		await _click_world(g.mid)
		await _frames(8)
		seen.append(Game.gate_mode(q))
		await _shot("9g_gate_%s" % seen[-1])
	_log("9g gate clicks: %s, farmer moved %.2f, prompt '%s'" % [seen, _flat_d(was, main.player.global_position), main._thing_prompt({"kind": "gate", "id": 5})])
	# 2. Each setting: can the farmer walk in, by click and by pushing at it?
	var res := {}
	for m in ["auto", "open", "closed"]:
		while Game.gate_mode(q) != m:
			main.toggle_gate(5)
		main.player.global_position = outside + Vector3(pp.gate_dir.x, 0, pp.gate_dir.y) * 1.2 + Vector3(0, 0.05, 0)
		await _frames(40)
		var away: float = absf(angle_difference(g.leaf.rotation.y, g.open))
		main.go_to(inside, 0.15)
		await _wait_walk()
		var by_click: bool = Game.pen_has(q, Game.world_tile(main.player.global_position))
		main.player.global_position = outside + Vector3(0, 0.05, 0)
		await _frames(30)
		main.player.walk_to(inside, 0.1) # straight at the gate, no path finder
		await _wait_walk()
		res[m] = [by_click, Game.pen_has(q, Game.world_tile(main.player.global_position)), "%.1f" % away]
	_log("9g gate settings [walks in, pushes in, swing off open when away]: %s" % [res])
	# 3. Shut in: from inside, Auto lets you out.
	main.player.global_position = inside + Vector3(-pp.gate_dir.x, 0.05, -pp.gate_dir.y)
	await _frames(5)
	main.go_to(outside, 0.15)
	await _wait_walk()
	var stuck: bool = Game.pen_has(q, Game.world_tile(main.player.global_position))
	main.toggle_gate(5)
	main.go_to(outside, 0.15)
	await _wait_walk()
	_log("9g closed keeps the farmer in=%s, then %s lets him out=%s" % [stuck, Game.gate_mode(q), not Game.pen_has(q, Game.world_tile(main.player.global_position))])
	# 4. Ride out and hop off: the horse stays.
	var hid := ""
	for id in main.animals.critters if main.animals.active else main.herd_by_key("5").critters:
		if Game.animals[id].kind == "horse":
			hid = id
			break
	main.player.global_position = inside + Vector3(0, 0.05, 0)
	main.ride_horse(hid)
	main.go_to(Game.tile_world(16, 6), 0.2)
	await _wait_walk()
	main.hop_off()
	await _frames(10)
	var hh = main.herd_of(hid)
	var at: Vector3 = hh.position_of(hid)
	await get_tree().create_timer(1.5).timeout
	_log("9g hopped off: horse %.2f from the farmer, moved since %.2f, visible=%s out=%s button='%s'" % [_flat_d(at, main.player.global_position), _flat_d(at, hh.position_of(hid)), hh.critters[hid].node.visible, Game.animals[hid].has("out"), main.hud.horse_btn.text if main.hud.horse_btn and main.hud.horse_btn.visible else ""])
	_focus(at, 3.2)
	await _frames(20)
	await _shot("9g_horse_waits")
	# It's in the save, and a rebuilt pen leaves it where it is.
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(main.plot.to_dict())))
	main._animal_sig = ""
	main._sync_animals()
	await _frames(5)
	hh = main.herd_of(hid)
	_log("9g saved out=%s, after a rebuild %.2f away from its spot" % [d.animals[hid].has("out"), _flat_d(at, hh.position_of(hid))])
	# Click it: ride again.
	Game.put_away()
	await _click_world(at)
	await _wait_interact()
	await _frames(5)
	_log("9g clicked the waiting horse: riding=%s out=%s" % [main.ride_kind, Game.animals[hid].has("out")])
	main.hop_off()
	await _frames(5)
	# 5. A closed gate holds it up; Auto lets it in.
	while Game.gate_mode(q) != "closed":
		main.toggle_gate(5)
	main.hud.horse_btn.pressed.emit()
	for k in 1500:
		await _frames(1)
		if main._away.has(hid) and main._away[hid].told:
			break
	var wait_at: float = _flat_d(hh.position_of(hid), g.mid)
	main.toggle_gate(5)
	var opened := 9.0
	for k in 1500:
		await _frames(1)
		opened = minf(opened, absf(angle_difference(g.leaf.rotation.y, g.open)))
		if not main._away.has(hid):
			break
	_log("9g sent home: waited %.2f from the closed gate; on auto the gate opened to within %.2f and it is home=%s" % [wait_at, opened, hh.in_pen(hh.position_of(hid)) and not Game.animals[hid].has("out")])
	# 6. Evening: it goes by itself. Next morning: home, wherever it was.
	main.player.global_position = Game.tile_world(12, 8) + Vector3(0, 0.05, 0)
	main.ride_horse(hid)
	main.hop_off()
	Game.minutes = 19 * 60 + 5
	await _frames(30)
	var goes: bool = main._away.has(hid) and main._away[hid].go
	Game.animals[hid].erase("out")
	await _frames(5)
	_log("9g evening: heading home=%s; morning: in its pen=%s" % [goes, hh.in_pen(hh.position_of(hid))])
	Game.minutes = 10 * 60

	# 7. Truck space by size.
	var cargo0: Dictionary = Game.cargo.duplicate()
	var cap0 := Game.truck_capacity
	Game.truck_capacity = 30
	Game.cargo = {"seed_turnip": 11, "glass": 5, "hay": 3}
	_log("9g truck: 11 seeds + 5 glass + 3 hay = %d spaces; room for %d turnip seeds, %d hay, %d lumber" % [Game.cargo_used(), Game.cargo_room("seed_turnip"), Game.cargo_room("hay"), Game.cargo_room("lumber")])
	# 9. The other windows.
	Game.inventory = {"turnip": 9, "egg": 6, "wheat": 8, "lumber": 12, "milk": 4}
	Game.cargo = {"turnip": 6}
	main.open_truck()
	await _frames(12)
	await _shot("9g_truck")
	main.close_panels()
	Game.shed = {"turnip": 4, "carrot": 20}
	for w in [["shed_panel", {}], ["stall_panel", {}], ["machine_panel", {"piece": _new_piece(960, "mill", 0, 0)}], ["machine_panel", {"piece": _new_piece(961, "oven", 0, 0)}], ["granary_panel", {"piece": _new_piece(962, "granary", 0, 0)}]]:
		if w[0] == "granary_panel":
			Game.granary = {"wheat": 90, "corn": 14}
		if w[1].has("piece") and w[1].piece.kind == "oven":
			Game.inventory = {"flour": 9, "egg": 6, "butter": 3, "milk": 6, "honey": 3, "apple": 8}
		var p = load("res://scripts/%s.gd" % w[0]).new()
		for f in w[1]:
			p.set(f, w[1][f])
		main.hud.open_modal(p)
		await _frames(14)
		await _shot("9g_%s%s" % [w[0], "_" + w[1].piece.kind if w[1].has("piece") else ""])
		_log("9g %s boxes: %s" % [w[0], p.buttons.keys().filter(func(k): return str(k).begins_with("qty"))])
		main.close_panels()
		await _frames(3)
	Game.granary = {}
	var mill := _new_piece(963, "mill", 0, 0)
	Game.inventory = {"wheat": 8}
	_log("9g mill takes 3 of 8: %d in, %d left" % [Game.machine_load(mill, "wheat", 3), Game.count("wheat")])
	Game.cargo = cargo0
	Game.truck_capacity = cap0
	_log("9g save differences=%s" % [_round_trip()])
	await _stage_out(keep)


func _letters(pk: QtyPicker) -> int:
	pk.field.text = "1a2"
	pk.field.text_changed.emit("1a2")
	return pk.value


## build-9f: the modelled weather clothes, front and back, on two farmers.
func _test_9f() -> void:
	if not Game.is_blank() or main.player.chibi == null:
		return
	var keep: Dictionary = await _stage_in({})
	Game.put_away()
	var wx := Game.weather
	for w in ["rain", "snow"]:
		Game.weather = w
		main._update_wear()
		for turn in [0.6, 3.6]:
			main.player.model.rotation.y = turn
			_focus(main.player.global_position + Vector3(0, 0.45, 0), 1.7)
			await _frames(25)
			main.player.model.rotation.y = turn
			await _frames(2)
			await _shot("9f_%s_%s" % [w, "front" if turn < 1.0 else "back"])
	Game.weather = wx
	main._update_wear()
	_log("9f clothes: %s" % [["wear_rain_coat", "wear_rain_hat", "wear_cold_coat", "wear_cold_hat", "wear_scarf"].map(func(f): return ResourceLoader.exists("res://assets/art/%s.glb" % f))])
	await _stage_out(keep)


## build-9e: our own sheep and horse, walking, grazing and ridden.
func _test_9e() -> void:
	if not Game.is_blank() or main.build == null:
		return
	var barn := _new_piece(940, "barn", 3, 11, PI / 2.0)
	barn["first"] = "sheep"
	barn.level = 2
	barn.extra = 3
	var st := _new_piece(941, "stable", 12, 11, PI / 2.0)
	st.others = {"horse": 2}
	var keep: Dictionary = await _stage_in({"pieces": [barn, st], "pens": [{"id": 3, "x": 6, "z": 10, "w": 5, "h": 5}, {"id": 4, "x": 14, "z": 10, "w": 5, "h": 5}]})
	for k in ["3", "4"]:
		Game.pen(k).hay = 9
		Game.pen(k).water = 9
	main.refresh_herds()
	var kinds := {}
	var rigs := 0
	for h in main.herds:
		for id in h.critters:
			kinds[h.critters[id].kind] = int(kinds.get(h.critters[id].kind, 0)) + 1
			if h.critters[id].model is AnimalRig:
				rigs += 1
	_log("9e animals %s, with the new models %d" % [kinds, rigs])
	await get_tree().create_timer(2.0).timeout
	_focus(Game.tile_world(8, 12), 4.0)
	await _frames(20)
	await _shot("9e_sheep")
	_focus(Game.tile_world(16, 12), 4.0)
	await _frames(20)
	await _shot("9e_horses")
	var miss := []
	for s in ["baa", "neigh", "quack", "hoof0", "hoof1", "machine", "saw", "bees", "fire"]:
		if Sfx.stream_name(s) == "":
			miss.append(s)
	var tracks := []
	var d1 := Game.day
	for q in 4:
		Game.day = 1 + q * Game.season_days
		tracks.append(Sfx._day_track().get_file())
	Game.day = d1
	_log("9e sounds missing %s; day tunes %s" % [miss, tracks])
	# A walking horse swings its legs; a grazing one puts its head down.
	var hh = main.herd_by_key("4")
	var hid: String = hh.critters.keys()[0]
	var rig: AnimalRig = hh.critters[hid].model
	var swing := 0.0
	hh.critters[hid].target = Game.tile_world(18, 14)
	hh.critters[hid].wait = 0.0
	for k in 60:
		await _frames(1)
		swing = maxf(swing, absf(rig._legs[0][0].rotation.x))
	hh.set_process(false)
	rig.act = "Eating"
	await get_tree().create_timer(1.4).timeout
	_log("9e horse: leg swing up to %.2f, head down %.2f, saddle hidden %s" % [swing, rig._head.rotation.x, not (rig.find_child("Saddle", true, false) as Node3D).visible])
	_focus(rig.global_position, 2.6)
	await _frames(20)
	await _shot("9e_horse_grazing")
	hh.set_process(true)
	main.player.global_position = Game.tile_world(12, 16) + Vector3(0, 0.05, 0)
	main.ride_horse(hid)
	main.go_to(Game.tile_world(18, 17), 0.2)
	await _frames(35)
	_focus(main.player.global_position, 3.0)
	await _frames(12)
	await _shot("9e_riding")
	await _wait_walk()
	main.hop_off()
	await _stage_out(keep)


## build-9d: the production chains, apples and honey, the third level of animal buildings, the spreader.
func _test_9d() -> void:
	if not Game.is_blank() or main.build == null:
		return
	var kinds := ["churn", "oilpress", "hive", "ciderpress", "loom", "smokehouse", "oven", "sawmill"]
	var ps: Array = []
	var x := 3
	for i in 5:
		ps.append(_new_piece(920 + i, kinds[i], 4 + i * 2, 10))
	for i in 3:
		ps.append(_new_piece(925 + i, kinds[5 + i], 4 + i * 3, 13))
	ps.append(_new_piece(930, "barn", 16, 10))
	var deco := {}
	for t in [Vector2i(7, 8), Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8), Vector2i(6, 8), Vector2i(5, 8), Vector2i(7, 7), Vector2i(8, 7)]:
		deco["%d,%d" % [t.x, t.y]] = {"kind": "flowers", "rot": 0.0}
	deco["14,8"] = {"kind": "apple", "rot": 0.0}
	var day0 := Game.day
	var keep: Dictionary = await _stage_in({"pieces": ps, "decor": deco, "fields": [{"x": 3, "z": 16, "w": 6, "h": 5, "kind": "big"}], "pens": [{"id": 9, "x": 19, "z": 9, "w": 4, "h": 5}]})
	main.world.refresh_ornaments()
	Game.add_coins(9000)
	var by := {}
	for p in Game.layout.pieces:
		by[p.kind] = p
	# 1. Every recipe: put in exactly what 2 take, make them, collect the next morning.
	var made := []
	for k in Game.MACHINES:
		if not Game.MACHINES[k].has("recipes"):
			continue
		for r in Game.MACHINES[k].recipes:
			Game.inventory = {}
			for id in r.needs:
				Game.add_item(id, int(r.needs[id]) * 2)
			var n := Game.recipe_load(by[k], r)
			var left := Game._sum(Game.inventory)
			var early := Game.machine_ready(by[k])
			Game.day += 1
			var got := Game.machine_collect(by[k])
			made.append("%s:%d%s%s" % [r.out, got, "" if left == 0 else " LEFT %d" % left, " EARLY" if early else ""])
			if Game.count(r.out) != 2 or n != 2 or not ResourceLoader.exists("res://ui/icons/%s.png" % r.out):
				made.append("WRONG(%s: loaded %d, have %d)" % [r.out, n, Game.count(r.out)])
	_log("9d recipes: %s" % [made])
	for k in by:
		by[k].job = {}
	# 2. Honey and apples.
	while Game.season() != "autumn":
		Game.day += 1
	Game.inventory = {}
	_log("9d hive: %d flower tiles, %d a day; apple season %s" % [Game.hive_flowers(by.hive, main.plot), Game.hive_rate(by.hive, main.plot), Game.apple_season()])
	var m := [Game.bees_and_apples(main.plot), Game.bees_and_apples(main.plot), Game.bees_and_apples(main.plot), Game.bees_and_apples(main.plot)]
	main.world.refresh_ornaments()
	main.world.refresh_pieces()
	_log("9d four mornings: %s, tree has %d" % [m, int(Game.layout.decor["14,8"].apples)])
	var th: Dictionary = main._thing_at(Game.tile_world(14, 8))
	_log("9d tree: %s '%s'" % [th, main._thing_prompt(th)])
	_focus(Game.tile_world(8, 11), 6.5)
	await _frames(30)
	await _shot("9d_machines")
	main._do_interact(th)
	main._do_interact({"kind": "machine", "id": by.hive.id})
	_log("9d picked: apples %d honey %d, hive prompt '%s'" % [Game.count("apple"), Game.count("honey"), main._thing_prompt({"kind": "machine", "id": by.hive.id})])
	_focus(Game.tile_world(6, 14), 4.2)
	await _frames(20)
	await _shot("9d_machines_close")
	_focus(Game.tile_world(7, 10), 3.6)
	await _frames(20)
	await _shot("9d_machines_small")
	# 3. The oven's window.
	Game.inventory = {"flour": 3, "egg": 2, "butter": 1, "honey": 1, "apple": 6, "milk": 1}
	main.use_machine(by.oven)
	await _frames(20)
	await _shot("9d_oven_panel")
	_log("9d oven offers: %s" % [main.hud.modal.buttons.keys().filter(func(q): return str(q).begins_with("make:") and not main.hud.modal.buttons[q].disabled)])
	main.hud.modal.buttons["make:cake:flour"].pressed.emit()
	await _frames(5)
	_log("9d baking %s, left over %s, sign '%s'" % [by.oven.job, Game.inventory, main._thing_prompt({"kind": "machine", "id": by.oven.id})])
	# 4. Meals with the new goods.
	var had := [Game.kitchen]
	Game.kitchen = true
	Game.inventory = {"oil": 1, "potato": 3, "smoked_pike": 1, "smoked_perch": 1, "butter": 1, "flour": 1, "cheese": 1, "tomato": 2}
	_log("9d cook: potatoes %s pizza %s fish %s, left %s" % [Game.cook("fried_potatoes"), Game.cook("pizza"), Game.cook("fish_dinner"), Game.inventory])
	Game.kitchen = had[0]
	# 5. The barn's third level takes planks and cloth, from the shed too.
	by.barn.level = 2
	var cost: Dictionary = Game.ROOM_UPGRADES.barn[1]
	Game.inventory = {"planks": 60, "stone": 50, "cloth": 2}
	for id in cost:
		Game.upgrade_drop(by.barn, cost, id, int(cost[id]))
	Game.energy = 100
	await main.grow_home(by.barn)
	_log("9d barn: level %d room %d, planks left %d" % [by.barn.level, Game.piece_room(by.barn), Game.count("planks")])
	main.open_home(by.barn)
	await _frames(10)
	main.close_panels()
	# 6. The spreader: once per crop, a day sooner.
	Game.tractor = {"x": 0.0, "z": 0.0, "rot": 0.0, "fuel": 100, "att": "spreader", "atts": ["spreader"], "hopper": {}, "spread": 0}
	Game.inventory = {"fertilizer": 3}
	for t in main.plot.tiles:
		main.plot.tiles[t].tilled = true
		main.plot.tiles[t].crop = "corn"
		main.plot.tiles[t].age = 1
		main.plot._refresh(t)
	main.refresh_tractor()
	main.hop_on()
	await _frames(5)
	main.player.model.rotation.y = PI / 2.0
	for pass_n in 2:
		for k in 24:
			main.player.global_position = Game.tile_world(3, 18) + Vector3(0.6 + k * 0.22, 0.05, 0)
			main._tractor_work()
	_focus(main.player.global_position, 4.5)
	await _frames(15)
	await _shot("9d_spreader")
	var fed: Array = main.plot.tiles.keys().filter(func(t): return main.plot.tiles[t].get("fert", false))
	_log("9d spreader: fed %d (ages %s), bags left %d + %d tiles" % [fed.size(), fed.slice(0, 3).map(func(t): return main.plot.tiles[t].age), Game.count("fertilizer"), Game.tractor.spread])
	var dd: Dictionary = main.plot.to_dict()
	main.plot.from_dict(dd)
	_log("9d saved: still fed %d; save %s" % [main.plot.tiles.keys().filter(func(t): return main.plot.tiles[t].get("fert", false)).size(), _round_trip()])
	main.hop_off()
	var b = main.build
	b.enter()
	b.select_tool("oven")
	await _frames(10)
	await _shot("9d_build_machines")
	b.exit()
	Game.day = day0
	await _stage_out(keep)
	main.world.refresh_ornaments()
	main.refresh_tractor()


func _new_piece(id: int, kind: String, x: int, z: int, rot := 0.0) -> Dictionary:
	return {"id": id, "kind": kind, "x": x, "z": z, "rot": rot, "built": int(Game.PIECES[kind].sessions), "stocked": true, "repair": false, "level": 1, "extra": 0, "incoming": 0, "job": {}, "others": {}, "inc_others": {}, "paint": 0, "delivered": {}}


## build-9c: the granary, the water tower and its pipes, the plow.
func _test_9c() -> void:
	if not Game.is_blank() or main.build == null:
		return
	var b = main.build
	var keep: Dictionary = await _stage_in({"fields": [{"x": 2, "z": 9, "w": 6, "h": 5, "kind": "big"}, {"x": 11, "z": 9, "w": 5, "h": 6, "kind": "big"}, {"x": 18, "z": 9, "w": 3, "h": 3, "kind": "garden"}, {"x": 2, "z": 16, "w": 7, "h": 4, "kind": "big"}],
		"pieces": [_new_piece(910, "granary", 17, 14), _new_piece(911, "tower", 8, 10), _new_piece(912, "mill", 21, 14)]})
	Game.weather = "sunny"
	Game.granary = {}
	Game.add_coins(20000)
	# 1. Sprinklers: gardens only.
	Game.add_item("sprinkler_q", 2)
	var big_t := Vector2i(-1, -1)
	var gar_t := Vector2i(-1, -1)
	for t in main.plot.tiles:
		if main.plot.kind_at(t) == "big" and big_t.x < 0:
			big_t = t
		if main.plot.kind_at(t) == "garden" and gar_t.x < 0:
			gar_t = t
	_log("9c sprinkler: garden '%s' big field '%s' (%s)" % [main.plot.action_for(gar_t, "sprinkler_q"), main.plot.action_for(big_t, "sprinkler_q"), main.plot.plant_refusal(big_t, "sprinkler_q")])
	var old_save: Dictionary = {"%d,%d" % [big_t.x, big_t.y]: {"tilled": true, "spr": 2}, "%d,%d" % [gar_t.x, gar_t.y]: {"tilled": true, "spr": 1}}
	var q0 := Game.count("sprinkler_q")
	main.plot.from_dict(old_save)
	_log("9c old save: back in the bag %s, bag %d -> %d, garden keeps its own: %s" % [main.plot.sent_back, q0, Game.count("sprinkler_q"), main.plot.tiles[gar_t].spr])
	# 2. Pipes: tower at (8..9, 10..11); field 0 is right beside it, field 1 one tile away.
	for t in main.plot.tiles:
		main.plot.tiles[t].tilled = true
		main.plot.tiles[t].watered = false
		main.plot.tiles[t].crop = "wheat" if main.plot.kind_at(t) == "big" else ""
		main.plot.tiles[t].age = Game.crop_days("wheat") - 1
	b.enter()
	b.select_tool("pipe")
	_log("9c no pipes: waters %s" % [Game.irrigated_fields()])
	var c0 := Game.coins
	b._pipe_add = -1
	b._pipe_tile(Vector2i(7, 10)) # under field 0
	b._pipe_add = -1
	b._pipe_tile(Vector2i(10, 10))
	_log("9c two pipes (-%d coins): waters %s '%s'" % [c0 - Game.coins, Game.irrigated_fields(), b._status.text])
	b._pipe_add = -1
	for z in [12, 13, 14, 15]:
		b._pipe_tile(Vector2i(8, z))
	_log("9c a third field, level 1: waters %s" % [Game.irrigated_fields()])
	Game.layout.pieces[1].level = 2
	b._pipe_add = -1
	b._pipe_tile(Vector2i(20, 20)) # joined to nothing
	_log("9c level 2: waters %s wet pipes %d of %d" % [Game.irrigated_fields(), Game.wet_pipes().size(), Game.pipes().size()])
	main.world.refresh_irrigation()
	_focus(Game.tile_world(9, 12), 9.0)
	await _frames(20)
	await _shot("9c_pipes")
	b.exit()
	var m: Dictionary = main.plot.morning_update(false)
	var dry := 0
	var wet := 0
	for t in main.plot.tiles:
		if main.plot.kind_at(t) == "big":
			wet += 1 if main.plot.tiles[t].watered else 0
			dry += 0 if main.plot.tiles[t].watered else 1
	_log("9c morning: piped %d, big tiles wet %d dry %d" % [m.piped, wet, dry])
	Game.start_rebuild(Game.layout.pieces[1])
	_log("9c tower moved, not rebuilt: waters %s" % [Game.irrigated_fields()])
	Game.layout.pieces[1].erase("redo")
	# 3. Harvester -> granary, drive up to it; truck, hands, mill.
	Game.tractor = {"x": 0.0, "z": 0.0, "rot": 0.0, "fuel": 100, "att": "harvester", "atts": ["harvester", "plow"], "hopper": {"wheat": 40, "corn": 20}}
	main.refresh_tractor()
	main.player.global_position = Game.tile_world(12, 16) + Vector3(0, 0.05, 0)
	main._tractor_unload()
	var far := Game.granary_used()
	main.player.global_position = Game.tile_world(18, 17) + Vector3(0, 0.05, 0)
	main._tractor_unload()
	_log("9c hopper: far away %d, up close %d, hopper now %d, granary %s" % [far, Game.granary_used(), Game.hopper_used(), Game.granary])
	Game.tractor.hopper = {"wheat": 60}
	Game.granary["rice"] = 215
	_log("9c nearly full: moved %d, left in the hopper %d (%d/%d)" % [Game.hopper_to_granary(), Game.hopper_used(), Game.granary_used(), Game.granary_capacity()])
	var cg := Game.cargo_used()
	_log("9c to truck: %d, cargo %d -> %d" % [Game.granary_to_truck("rice", 25), cg, Game.cargo_used()])
	Game.cargo = {}
	_log("9c mill takes %d wheat from it, granary wheat %d" % [Game.machine_load(Game.layout.pieces[2], "wheat"), int(Game.granary.get("wheat", 0))])
	main.open_store(Game.layout.pieces[0])
	await _frames(20)
	await _shot("9c_granary_panel")
	Game.add_item("lumber", 80)
	Game.add_item("stone", 40)
	var up: Dictionary = Game.piece_upgrade_cost(Game.layout.pieces[0])
	for id in up:
		Game.upgrade_drop(Game.layout.pieces[0], up, id, int(up[id]))
	await _frames(3)
	main.hud.modal.buttons["upgrade"].pressed.emit()
	await get_tree().create_timer(2.2).timeout
	_log("9c granary upgraded: holds %d, save %s" % [Game.granary_capacity(), _round_trip()])
	main.open_store(Game.layout.pieces[1])
	await _frames(20)
	await _shot("9c_tower_panel")
	main.close_panels()
	# 4. The plow digs up dead crops and nothing else.
	var row: Array = []
	for t in main.plot.tiles:
		if main.plot.field_of(t) == 1:
			main.plot.tiles[t].crop = "withered"
			main.plot.tiles[t].age = 1
			main.plot._refresh(t)
			row.append(t)
	Game.tractor.hopper = {}
	Game.tractor.att = "plow"
	main.refresh_tractor()
	main.hop_on()
	await _frames(5)
	main.player.model.rotation.y = PI / 2.0 # facing +x
	for k in 26:
		main.player.global_position = Game.tile_world(11, 12) + Vector3(0.3 + k * 0.2, 0.05, 0)
		main._tractor_work()
		if k == 13:
			_focus(main.player.global_position, 5.0)
			await _frames(15)
			await _shot("9c_plow")
	var dug := row.filter(func(t): return main.plot.tiles[t].crop == "").size()
	_log("9c plow: dug up %d of %d, still tilled %s, fuel used %d" % [dug, row.size(), row.all(func(t): return main.plot.tiles[t].tilled), 100 - int(Game.tractor.fuel)])
	var good := row[0] as Vector2i
	main.plot.tiles[good].crop = "wheat"
	_log("9c plow on a healthy crop: '%s'" % main.plot.action_for(good, "hoe"))
	main.hop_off()
	_focus(Game.tile_world(18, 15), 5.5)
	await _frames(15)
	await _shot("9c_granary")
	Game.granary = {}
	await _stage_out(keep)
	main.refresh_tractor()


func _test_9a() -> void:
	if not Game.is_blank() or main.build == null:
		return
	main.close_panels()
	var keep: Dictionary = Game.layout
	var keep_plot: Dictionary = main.plot.to_dict()
	var keep_order: Array = Game.hotbar_order.duplicate()
	var keep_animals: Dictionary = Game.animals.duplicate(true)
	var keep_state: Dictionary = Game.pen_state.duplicate(true)
	var keep_inv: Dictionary = Game.inventory.duplicate(true)
	var keep_pos: Vector3 = main.player.global_position
	var keep_clock: bool = Game.clock_running
	var keep_min: int = Game.minutes
	var keep_tut: int = Game.tutorial_step
	Game.tutorial_step = -1
	Game.clock_running = false
	Game.minutes = 10 * 60
	Game.time_changed.emit(Game.day, Game.minutes)
	var L: Dictionary = keep.duplicate(true)
	L.house = {"x": 10, "z": 3, "rot": 0.0, "level": 1}
	L.fields = [{"x": 14, "z": 13, "w": 3, "h": 3, "kind": "garden"}]
	L.props = [{"id": 1, "kind": "well", "x": 1, "z": 1, "v": 0}]
	for k in 6:
		L.props.append({"id": 10 + k, "kind": "young_tree", "x": 13 + k, "z": 9, "v": k % 4, "age": k})
	L.props.append({"id": 30, "kind": "tree", "x": 19, "z": 9, "v": 0})
	L.decor = {}
	L.roads = {}
	L.stop = {}
	L.erase("path_rot")
	L.pieces = [{"id": 900, "kind": "coop", "x": 5, "z": 11, "rot": 0.0, "pen": 77, "built": 99, "stocked": true, "level": 1, "extra": 0, "incoming": 0, "others": {}, "inc_others": {}, "job": {}, "paint": 0, "repair": false, "delivered": {}}]
	L.pens = [{"id": 77, "x": 4, "z": 10, "w": 5, "h": 5}]
	L.owned = Game.parcels().map(func(p): return p.id)
	Game.layout = L
	# All the land is yours in here: take the crops and blockers off the fields for sale.
	for id in main.world._parcel_nodes.keys():
		main.world._parcel_nodes[id].free()
	main.world._parcel_nodes.clear()
	main.world.refresh_fence()
	var redo := func():
		main.world.refresh_field()
		main.world.refresh_roads()
		main.world.refresh_house()
		main.world.refresh_pieces()
		main.world.refresh_pen()
		main.layout_changed()
	for id in main.world._prop_nodes.keys():
		main.world._prop_nodes[id].queue_free()
	main.world._prop_nodes.clear()
	for p in L.props:
		main.world._add_prop(p)
	redo.call()
	var b = main.build
	main.player.global_position = Game.tile_world(11, 12) + Vector3(0, 0.05, 0)
	await _frames(20)

	# 1. Hay: "full" looks full, with two hens and with many.
	var h = main.herd_by_key("77")
	Game.pen("77").hay = Game.herd("77").size()
	h.refresh()
	await _frames(2)
	var zs: Array = h._feeder_hay.get_children().filter(func(n): return not n.is_queued_for_deletion()).map(func(n): return snappedf(n.position.z, 0.01))
	_log("9a hay: %d hens, hay %d, level %.2f, lumps along the manger at %s" % [Game.herd("77").size(), Game.pen("77").hay, h.hay_level(), zs])
	_focus(h.FEEDER, 2.6)
	await _frames(20)
	await _shot("9a_hay_full")
	Game.pen("77").hay = 1
	h.refresh()
	await _frames(8)
	await _shot("9a_hay_half")
	Game.pen("77").hay = Game.herd("77").size()
	h.refresh()

	# 2. Saplings: planted today up to the day before they're grown, next to a full tree.
	_focus(Game.tile_world(16, 9) + Vector3(0, 0.5, 0), 5.0)
	await _frames(25)
	await _shot("9a_saplings")

	# 3. Paths: a sideways drag lays the stones sideways; R turns them; a click re-lays one.
	b.enter()
	b.select_tool("path")
	b._mouse = Vector2(-1, -1)
	b._press(Vector2i(9, 16))
	b._drag_to(Vector2i(10, 16))
	b._drag_to(Vector2i(11, 16))
	b._drag_to(Vector2i(11, 15))
	b._release(Vector2i(11, 15))
	var r1: Dictionary = L.get("path_rot", {}).duplicate()
	b.rotate_house()
	b._press(Vector2i(9, 16))
	b._release(Vector2i(9, 16))
	b._press(Vector2i(9, 15))
	b._drag_to(Vector2i(10, 15))
	b._release(Vector2i(10, 15))
	_log("9a paths: dragged across then down %s; after R (step %d) %s rotate button=%s" % [r1, b.path_step, L.path_rot, b._rotate_btn.visible])
	b.select_tool("erase")
	b._press(Vector2i(9, 15))
	b._release(Vector2i(9, 15))
	_log("9a paths: bulldozed one: road gone=%s turn gone=%s" % [not L.roads.has("9,15"), not L.path_rot.has("9,15")])
	_focus(Game.tile_world(10, 15), 4.5)
	await _frames(25)
	await _shot("9a_paths")

	# 4. Pen shape: add two tiles east, cut two off a corner; refuse to split, to use the coop's tile.
	var pen: Dictionary = L.pens[0]
	b.select_tool("penshape")
	b._press(Vector2i(9, 13))
	b._drag_to(Vector2i(10, 13))
	b._release(Vector2i(10, 13))
	b._press(Vector2i(8, 10))
	b._drag_to(Vector2i(7, 10))
	b._release(Vector2i(7, 10))
	pen = L.pens[0]
	_log("9a shape: area %d (expect 25) box %dx%d off=%d joined=%s" % [Game.pen_area(pen), pen.w, pen.h, (pen.get("off", []) as Array).size(), Game.cells_joined(Game.pen_cells(pen))])
	b._press(Vector2i(9, 13))
	b._release(Vector2i(9, 13))
	_log("9a shape: cutting it in two: '%s'" % b._status.text)
	b._press(Vector2i(4, 11))
	b._drag_to(Vector2i(5, 11))
	b._release(Vector2i(5, 11))
	_log("9a shape: the coop's tile: '%s' area %d" % [b._status.text, Game.pen_area(L.pens[0])])
	b._press(Vector2i(6, 12))
	b._release(Vector2i(6, 12))
	_log("9a shape: middle: '%s'" % b._status.text)

	# 5. Gate, trough and feeder where you want them.
	b.select_tool("pengate")
	_focus(Game.tile_world(7, 12), 8.0)
	await _frames(20)
	await _shot("9a_gate_tool")
	b._mouse = Vector2(-1, -1)
	b._press(Vector2i(6, 15)) # just outside the south fence
	b._release(Vector2i(6, 15))
	var pp: Dictionary = main.world.pen_parts(L.pens[0])
	_log("9a gate: in=%s dir=%s '%s' marks=%s" % [pp.gate_in, pp.gate_dir, b._status.text, b._marks != null])
	b.select_tool("pentrough")
	b._press(Vector2i(10, 13))
	b._release(Vector2i(10, 13))
	b.select_tool("penfeeder")
	b._press(Vector2i(8, 12))
	b._release(Vector2i(8, 12))
	b._press(pp.gate_in)
	b._release(pp.gate_in)
	var refused: String = b._status.text
	pp = main.world.pen_parts(L.pens[0])
	_log("9a fixtures: trough=%s feeder=%s; on the gate: '%s'" % [pp.trough_tile, pp.feeder_tile, refused])
	b.exit()
	await _frames(10)
	h = main.herd_by_key("77")
	_log("9a fixtures: animals' trough matches=%s feeder matches=%s reach trough=%s feeder=%s" % [h.TROUGH.is_equal_approx(pp.trough), h.FEEDER.is_equal_approx(pp.feeder),
		main.world.reaches(main.player.global_position, pp.trough_stand), main.world.reaches(main.player.global_position, pp.feeder_stand)])
	main.camera.target = null
	_focus(Game.tile_world(7, 12), 8.0)
	await _frames(25)
	await _shot("9a_pen_shape")
	# The hens stay inside the shape.
	var outside := 0
	Engine.time_scale = 6.0
	for k in 240:
		await _frames(1)
		for id in h.critters:
			if not Game.pen_has(L.pens[0], Game.world_tile(h.critters[id].node.position)):
				outside += 1
	Engine.time_scale = 1.0
	_log("9a hens outside the pen: %d checks" % outside)

	# 6. On Auto (9g: the setting a gate starts on) it lets the farmer through and shuts again.
	var g: Dictionary = main.world.gates[77]
	main.player.global_position = g.mid + Vector3(0, 0.05, 1.6)
	Game.put_away()
	if main.pet:
		main.pet.position = g.mid + Vector3(4.0, 0, 2.0)
	await _frames(5)
	_log("9a gate: thing there=%s reach=%s" % [main._thing_at(g.mid), main.world.reaches(main.player.global_position, Game.tile_world(6, 13))])
	var shut: bool = Game.gate_mode(L.pens[0]) == "auto"
	main.player.global_position = g.mid + Vector3(0, 0.05, 2.5)
	await _frames(60)
	var a_far: float = absf(angle_difference(g.leaf.rotation.y, g.shut))
	await _shot("9a_gate_shut")
	main.go_to(Game.tile_world(6, 13), 0.15)
	var a_near := 9.0
	for k in 400:
		await _frames(1)
		if Vector2(main.player.global_position.x - g.mid.x, main.player.global_position.z - g.mid.z).length() < 0.35:
			a_near = minf(a_near, absf(angle_difference(g.leaf.rotation.y, g.open)))
		if not main.player.is_auto_walking():
			break
	await _frames(60)
	_log("9a gate: auto=%s angle off when away %.2f, off open while walking through %.2f, inside now=%s, shut behind %.2f" % [shut, a_far, a_near,
		Game.pen_has(L.pens[0], Game.world_tile(main.player.global_position)), absf(angle_difference(g.leaf.rotation.y, g.shut))])

	# 7. The dog on a field tile: the click works the field, and the dog moves off.
	if main.pet:
		var ft := Vector2i(2, 2)
		var fw: Vector3 = main.plot.tile_center(ft)
		main.player.global_position = fw + Vector3(0.9, 0.05, 0.3)
		Game.select_item("hoe")
		_focus(fw, 4.0)
		await _frames(6)
		main.pet.position = Vector3(fw.x, 0, fw.z)
		main.pet._state = "idle"
		var on_field: Dictionary = main._thing_at(fw)
		Game.put_away()
		var empty_hand: Dictionary = main._thing_at(main.pet.position)
		Game.select_item("hoe")
		main.pet.position = Vector3(fw.x, 0, fw.z)
		await _click_world(fw)
		await _wait_idle()
		await _frames(90)
		_log("9a dog: with the hoe the tile is '%s', empty-handed '%s'; tilled=%s; dog now %.2f away; pet card open=%s" % [on_field.get("kind", "field"), empty_hand.get("kind", "?"),
			main.plot.tiles[ft].tilled, Vector2(main.pet.position.x - fw.x, main.pet.position.z - fw.z).length(), main.hud.is_modal_open()])

	# 8. Hotbar: drag the first slot onto the third with the mouse; a click still picks.
	var hb0: Array = Game.hotbar().duplicate()
	Game.select_slot(1)
	await _frames(4)
	var c0: Vector2 = main.hud.slots[0].get_global_rect().get_center()
	var c2: Vector2 = main.hud.slots[2].get_global_rect().get_center()
	_motion_screen(c0)
	await _frames(2)
	_slot_mouse(c0, true)
	await _frames(2)
	for k in 6:
		_motion_screen(c0.lerp(c2, (k + 1) / 6.0))
		await _frames(2)
	await _shot("9a_hotbar_drag")
	_slot_mouse(c2, false)
	await _frames(4)
	var hb1: Array = Game.hotbar().duplicate()
	_log("9a hotbar: %s -> %s held still '%s' (was '%s')" % [hb0.slice(0, 4), hb1.slice(0, 4), Game.selected_item(), hb0[1]])
	var c3: Vector2 = main.hud.slots[3].get_global_rect().get_center()
	_slot_mouse(c3, true)
	await _frames(2)
	_slot_mouse(c3, false)
	await _frames(3)
	_log("9a hotbar: a click picks '%s' (slot 4 is '%s')" % [Game.selected_item(), hb1[3]])

	# 9. The axe.
	await _hold("axe")
	main.player.model.rotation.y = 0.5
	main.player.global_position = Game.tile_world(11, 14) + Vector3(0, 0.05, 0)
	for id in ["axe", "pickaxe"]:
		await _hold(id)
		main.player.model.rotation.y = 0.5
		_focus(main.player.global_position + Vector3(0, 0.45, 0), 2.2)
		await _frames(20)
		await _shot("9a_%s" % id)

	# 11. Everything new survives a save.
	var j1 := JSON.stringify([L.pens, L.path_rot, L.roads], "", true)
	var back: Dictionary = Game._clean_layout(JSON.parse_string(JSON.stringify(L)))
	var j2 := JSON.stringify([back.pens, back.path_rot, back.roads], "", true)
	var full: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(main.plot.to_dict())))
	_log("9a save: pens and paths identical=%s hotbar order saved=%s" % [j1 == j2, (full.get("hotbar_order", []) as Array) == Game.hotbar_order])
	if j1 != j2:
		_log("9a save: %s\n%s" % [j1, j2])
	# A moved pen takes its shape, gate, trough and feeder along; old pens (plain boxes) are as before.
	b.enter()
	b.select_tool("pen")
	b._zone_idx = 0
	b._drag_corner = 4
	var rr := Rect2i(int(L.pens[0].x), int(L.pens[0].z) - 4, int(L.pens[0].w), int(L.pens[0].h))
	var p0: Dictionary = L.pens[0].duplicate(true)
	b._apply_pen(rr, true)
	var p1: Dictionary = Game.pens()[0]
	_log("9a moved pen: '%s' shape kept=%s gate %s->%s trough %s->%s" % [b._status.text.left(40), p0.get("off") == p1.get("off"), p0.get("gate_at"), p1.get("gate_at"), p0.get("trough_at"), p1.get("trough_at")])
	b._drag_corner = -1
	b.exit()

	Game.hotbar_order = keep_order
	Game.layout = keep
	Game.animals = keep_animals
	Game.pen_state = keep_state
	Game.inventory = keep_inv
	Game.cargo_changed.emit()
	for id in main.world._prop_nodes.keys():
		main.world._prop_nodes[id].queue_free()
	main.world._prop_nodes.clear()
	for p in keep.get("props", []):
		main.world._add_prop(p)
	redo.call()
	for pc in Game.parcels():
		if not pc.id in keep.get("owned", []):
			main.world._add_parcel(pc)
	main.rebuild_herds()
	main.plot.from_dict(keep_plot)
	main.world.refresh_fence()
	Game.minutes = keep_min
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.clock_running = keep_clock
	Game.tutorial_step = keep_tut
	Game.select_slot(0)
	main.player.global_position = keep_pos
	main.camera.target = main.player
	await _frames(15)


func _test_8y() -> void:
	# Chores: each pays on its own, then the bonus.
	var saved_ch: Array = Game.chores.duplicate(true)
	var saved_rw := Game.chores_rewarded
	var c0 := Game.coins
	Game.chores = [{"kind": "till", "target": 2, "progress": 0}, {"kind": "water", "target": 1, "progress": 0}]
	Game.chores_rewarded = false
	Game.chore_event("till", 2)
	var after_one := Game.coins - c0
	Game.chore_event("water", 1)
	_log("8y chores: first +%d (expect %d), both +%d (expect %d), bonus paid=%s" % [after_one, Game.chore_reward(Game.chores[0]), Game.coins - c0, Game.chore_reward(Game.chores[0]) + Game.chore_reward(Game.chores[1]) + Game.CHORE_REWARD, Game.chores_rewarded])
	await _frames(4)
	await _shot("y_chores")
	Game.chores = saved_ch
	Game.chores_rewarded = saved_rw
	Game.coins = c0
	# Hammer.
	main.player.force_tool = "hammer"
	await _frames(3)
	_log("8y hammer: held=%s" % main.player.held_id)
	main.player.force_tool = ""
	await _frames(2)
	# House: one window, with Go inside.
	if Game.is_blank() and not Game.layout.get("house", {}).is_empty():
		var th: Dictionary = main._thing_at(main.house_door)
		_log("8y house click at door -> %s" % th.get("kind", "-"))
		main.open_house()
		await _frames(4)
		_log("8y house window open=%s" % main.hud.is_modal_open())
		await _shot("y_house_window")
		main.close_panels()
		await _frames(2)
	# Big field fences.
	var fl: Array = Game.fields()
	for f in fl:
		if Game.field_kind(f) == "big":
			f["fence"] = [false, true, false, true]
			main.world.refresh_field()
			await _frames(4)
			_focus(main.world.field_origin(f) + Vector3(f.w * 0.5, 0, f.h * 0.5), 9.0)
			await _frames(20)
			await _shot("y_bigfield_two_fences")
			f.erase("fence")
			main.world.refresh_field()
			break
	# A sample big-field bed with only two sides fenced, next to the farmer.
	var bed := FarmPieces.field_bed(6, 4, true, [false, true, false, true])
	main.world.add_child(bed)
	bed.position = main.player.global_position + Vector3(1.5, 0, -2)
	_focus(bed.position + Vector3(3, 0, 2), 8.0)
	main.player.force_tool = "hammer"
	await _frames(20)
	_log("8y hammer: held=%s" % main.player.held_id)
	await _shot("y_fence_sides_and_hammer")
	main.player.force_tool = ""
	bed.queue_free()
	# Market day in the forecast.
	var dm := Game.days_to_market()
	_log("8y market in %d days (forecast shows it when 1-3)" % dm)


## build-8w: weather clothes on the farmer.
func _test_8w() -> void:
	var wx := Game.weather
	var ch = main.player.chibi
	if ch == null:
		_log("8w: no chibi")
		return
	var rows := []
	for w in ["rain", "snow", "sunny"]:
		Game.weather = w
		main._update_wear()
		await _frames(4)
		rows.append("%s -> '%s' (%d pieces) head box %s torso box %s scale %s head scale %s" % [w, ch.wear, ch._wear_nodes.size(), ch._local_box(ch._head, ch._hat_parts), ch._local_box(ch._body, [ch._head, ch._arm_l, ch._arm_r, ch._leg_l, ch._leg_r]), ch.scale, ch._head.scale])
		if w != "sunny":
			_focus(main.player.global_position + Vector3(0, 0.5, 0), 2.2)
			await _frames(15)
			await _shot("w_%s_clothes" % w)
	# 8w1: a long tool in hand (the rod) must not size the sleeves.
	Game.weather = "sunny"
	main._update_wear()
	Game.select_item("rod")
	main.player._refresh_held()
	await _frames(4)
	Game.weather = "rain"
	main._update_wear()
	await _frames(4)
	var biggest := 0.0
	for n in ch._wear_nodes:
		if is_instance_valid(n) and n is MeshInstance3D and n.get_parent() in [ch._arm_l, ch._arm_r]:
			biggest = maxf(biggest, (n as MeshInstance3D).get_aabb().size.length())
	_log("8w1 rain clothes with the rod in hand: held '%s', biggest sleeve %.2f (ok %s)" % [main.player.held_id, biggest, biggest > 0.0 and biggest < 0.8])
	_focus(main.player.global_position + Vector3(0, 0.5, 0), 2.2)
	await _frames(15)
	await _shot("w_rain_clothes_rod")
	Game.put_away()
	Game.weather = wx
	main._update_wear()
	_log("8w weather clothes: %s; now '%s'" % [rows, ch.wear])


## build-8v: the pet card: pat, fetch, bowl, tricks, collar + tag.
func _test_8v() -> void:
	if main.pet == null:
		_log("8v pet: no pet on this farm")
		return
	var keep: Dictionary = Game.pet.duplicate(true)
	var c0 := Game.coins
	Game.pet["pts"] = 12
	Game.pet["love"] = 4
	Game.pet.erase("fetch_day")
	Game.pet.erase("bowl_day")
	Game.pet.erase("ate_day")
	Game.pet.erase("collar")
	Game.pet.erase("tag")
	Game.energy = maxi(Game.energy, 40)
	Game.add_item("carrot", 1)
	main.pet.position = main.player.global_position + Vector3(0.8, 0, 0.3)
	main.open_pet_card()
	await _frames(8)
	await _shot("v1_pet_card")
	var tricks_on := []
	for t in Game.PET_TRICKS:
		if not main.pet_buttons["trick:" + t[0]].disabled:
			tricks_on.append(t[0])
	_log("8v card: buttons=%d tricks unlocked=%s fetch on=%s bowl '%s'" % [main.pet_buttons.size(), tricks_on, not main.pet_buttons.fetch.disabled, main.pet_buttons.bowl.text])
	# Fetch.
	var p0 := Game.pet_pts()
	main.pet_buttons.fetch.pressed.emit()
	var went := false
	for i in 600:
		await _frames(1)
		if main.pet.fetch_state == "back":
			went = true
		if went and main.pet.fetch_state == "":
			break
	_log("8v fetch: went out=%s done=%s pts %d -> %d" % [went, main.pet.fetch_state == "", p0, Game.pet_pts()])
	# Bowl.
	main.open_pet_card()
	await _frames(4)
	main.pet_buttons.bowl.pressed.emit()
	var ate := false
	for i in 600:
		await _frames(1)
		if int(Game.pet.get("ate_day", -1)) == Game.day:
			ate = true
			break
	_log("8v bowl: full=%s ate=%s pts now %d hearts %d" % [Game.pet_bowl_full(), ate, Game.pet_pts(), Game.pet_love()])
	# Trick, collar and tag.
	main.pet.do_trick("roll")
	await _frames(40)
	await _shot("v2_trick_roll")
	main.open_pet_card()
	await _frames(4)
	main.pet_buttons["collar:red"].pressed.emit()
	await _frames(4)
	main.pet_buttons["tag"].pressed.emit()
	await _frames(6)
	main.close_panels()
	_focus(main.pet.position + Vector3(0, 0.3, 0), 2.0)
	await _frames(20)
	await _shot("v3_collar_tag")
	_log("8v collar: '%s' tag=%s coins -%d" % [Game.pet.get("collar", ""), Game.pet.get("tag", false), c0 - Game.coins])
	Game.pet = keep
	main.pet.refresh_collar()
	Game.coins = c0


## build-8u: inside the house (use things, decorate, wardrobe, leave).
func _test_8u() -> void:
	var keep_in: Dictionary = Game.interior.duplicate(true)
	var keep_look: Dictionary = Game.look.duplicate()
	var c0 := Game.coins
	main.enter_house()
	for i in 60:
		await _frames(1)
		if main.interior and main.interior.me:
			break
	var inn = main.interior
	if inn == null:
		_log("8u inside: did not open")
		return
	await _frames(30)
	await _shot("u1_inside")
	_log("8u inside: house level %d width %.0f uses=%s on_trip=%s player hidden=%s camera on me=%s" % [Game.house_level(), inn.width, inn.uses.keys(), main._on_trip, not main.player.visible, main.camera.target == inn.me])
	# Radio by click: walk there, then it toggles.
	var bus := AudioServer.get_bus_index("Music")
	var m0 := AudioServer.is_bus_mute(bus) if bus >= 0 else false
	inn.click_floor(inn.uses["radio"])
	for i in 240:
		await _frames(1)
		if inn._goal == Vector3.INF:
			break
	await _frames(5)
	var m1 := AudioServer.is_bus_mute(bus) if bus >= 0 else false
	if bus >= 0:
		AudioServer.set_bus_mute(bus, m0)
	_log("8u radio: walked %.2f from it, music muted %s -> %s" % [Vector2(inn.me.position.x - inn.uses.radio.x, inn.me.position.z - inn.uses.radio.z).length(), m0, m1])
	# Decorate: buy a plant, place it, pick it up, store it; buy a rug and leave it down.
	inn.decorating = true
	var bought: bool = inn.buy("plant")
	var placed: bool = inn.place_at(Vector3(1.0, 0, 0.6))
	inn.buy("rug")
	inn.place_at(Vector3(-0.5, 0, 0.8))
	await _frames(20)
	await _shot("u2_decorated")
	var picked: bool = inn.pick_up_at(Vector3(1.0, 0, 0.6))
	inn.store_held()
	_log("8u decorate: bought=%s placed=%s picked=%s interior=%s coins -%d" % [bought, placed, picked, Game.interior, c0 - Game.coins])
	inn.decorating = false
	# Wardrobe.
	inn.use("wardrobe")
	await _frames(6)
	var ok_w: bool = inn.buttons.has("outfit:b")
	if ok_w:
		inn.buttons["outfit:b"].pressed.emit()
	await _frames(10)
	_log("8u wardrobe: buttons=%s outfit now '%s'" % [ok_w, Game.look.get("outfit", "")])
	Game.set_look(str(keep_look.get("outfit", "a")), str(keep_look.get("gender", "m")))
	inn.leave("")
	for i in 60:
		await _frames(1)
		if main.interior == null and not main._on_trip:
			break
	await _frames(20)
	_log("8u outside again: on_trip=%s player visible=%s camera on player=%s" % [main._on_trip, main.player.visible, main.camera.target == main.player])
	Game.interior = keep_in
	Game.coins = c0


## build-8t: market day stall (rules, then a short sped-up market with the default picks).
func _test_8t() -> void:
	var days := []
	for d in range(1, 16):
		if Game.is_market_day(d):
			days.append(d)
	_log("8t rules: market days 1-15=%s rent=%d level=%s demand carrot=%d tomato=%d; buy chance carrot @50%%=%.2f @100%%=%.2f @200%%=%.2f" % [days, Game.market_rent(), Game.market_level().name,
		Game.market_demand("carrot"), Game.market_demand("tomato"), Game.market_buy_chance("carrot", 0.5), Game.market_buy_chance("carrot", 1.0), Game.market_buy_chance("carrot", 2.0)])
	var keep_day := Game.day
	var keep_cargo: Dictionary = Game.cargo.duplicate()
	var keep_market: Dictionary = Game.market.duplicate(true)
	Game.day += Game.days_to_market()
	Game.cargo = {"carrot": 20, "turnip": 15, "potato": 8}
	Game.cargo_changed.emit()
	Game.market.request = {"who": "Aiko", "item": "turnip", "n": 3}
	var c0 := Game.coins
	var open_ok := Game.market_open_today()
	main.open_market_day(true)
	for i in 60:
		await _frames(1)
		if main.market_day and main.market_day.state == "open":
			break
	var md = main.market_day
	if md == null:
		_log("8t market day: did not open")
	else:
		md.duration = 40.0
		md.speed = 3.0
		md.price["carrot"] = 1.5
		await _frames(200)
		await _shot("t1_market_square")
		for i in 1200:
			await _frames(1)
			if md.state == "done":
				break
		await _frames(20)
		await _shot("t2_market_summary")
		_log("8t market day: open_today=%s state=%s earned=%d coins +%d sold=%s shoppers=%d bought=%d request done=%s rep %.1f -> %.1f demand carrot=%d; truck left %s; next request %s" % [open_ok, md.state, md.earned, Game.coins - c0, md.sold, md.customers, md.buyers, md.request_done, float(keep_market.rep), float(Game.market.rep), Game.market_demand("carrot"), Game.cargo, Game.market.request])
		if md.buttons.has("summary_ok"):
			md.buttons["summary_ok"].pressed.emit()
		for i in 120:
			await _frames(1)
			if main.market_day == null and main.hud.modal != null:
				break
		await _frames(30)
		await _shot("t3_back_at_market")
		var mp = main.hud.modal
		_log("8t back at the market: panel=%s earned shown=%s stall button=%s open today now=%s camera target=%s" % [mp != null, mp.get("earned") if mp else -1, mp.buttons.has("stall") if mp and mp.get("buttons") != null else "?", Game.market_open_today(), main.camera.target.name if main.camera.target else "none"])
		main.close_panels()
	Game.day = keep_day
	Game.cargo = keep_cargo
	Game.market = keep_market
	Game.cargo_changed.emit()
	await _frames(5)


## build-8s: fish sizes, the seed packet list.
func _test_8s() -> void:
	var sz := {}
	for id in Game.FISH:
		sz[id] = Game.fish_size(id)
	var fi = main.fishing
	var rows := []
	if fi:
		for id in ["sunfish", "carp", "pike"]:
			fi.state = "bite"
			fi.fish = id
			fi._hook()
			await _frames(4)
			var lab: Label = fi._ui.find_child("SizeLabel", true, false) if fi._ui else null
			rows.append("%s zone %.2f fill %.2f drain %.2f '%s'" % [id, fi.zone_h, float(fi._sz.fill), float(fi._sz.drain), lab.text if lab else "?"])
			if id == "sunfish":
				await _shot("s1_small_fish_meter")
			fi.cancel(false)
			await _frames(2)
	_log("8s fish sizes: %s; meters: %s" % [sz, rows])
	Game.add_item("seed_tomato", 3)
	main.open_journal()
	await _frames(6)
	var jp = main.hud.modal
	if jp and jp.get("buttons") != null and jp.buttons.has("tab_calendar"):
		jp.buttons["tab_calendar"].pressed.emit()
		await _frames(8)
		await _shot("s2_seed_list")
		_log("8s seed list: '%s'" % str(jp.seed_text).replace("\n", " | "))
	main.close_panels()
	Game.remove_item("seed_tomato", 3)
	await _frames(3)


## build-8r: Journal crop calendar, requests you can't meet, the hoe clearing dead plants.
func _test_8r() -> void:
	# Calendar tab.
	main.open_journal()
	await _frames(6)
	var jp = main.hud.modal
	var tab_ok: bool = jp != null and jp.get("buttons") != null and jp.buttons.has("tab_calendar")
	if tab_ok:
		jp.buttons["tab_calendar"].pressed.emit()
		await _frames(10)
		await _shot("r1_crop_calendar")
		var cal = jp.calendar
		_log("8r calendar: size=%s status carrot='%s' corn='%s' wheat='%s' pumpkin='%s'; last plant day carrot spring=%d turnip spring=%d wheat summer=%d wheat autumn=%d corn spring=%d" % [
			cal.size, cal.status.get("carrot", "?"), cal.status.get("corn", "?"), cal.status.get("wheat", "?"), cal.status.get("pumpkin", "?"),
			cal.last_plant_day("carrot", 0), cal.last_plant_day("turnip", 0), cal.last_plant_day("wheat", 1), cal.last_plant_day("wheat", 2), cal.last_plant_day("corn", 0)])
	else:
		_log("8r calendar: no tab (modal=%s)" % [jp])
	main.close_panels()
	await _frames(3)
	# Requests: one that can't be met (corn out of season / not enough days), one that can.
	if Game.has_village():
		var ids: Array = Game.VILLAGERS.keys()
		var keep := []
		for id in ids:
			keep.append(Game.villager(id).request.duplicate())
		var bad := {"item": "corn", "n": 3, "reward": 250, "due": Game.day + 2}
		var good := {"item": "turnip", "n": 2, "reward": 90, "due": Game.day + 5}
		Game.villager(ids[0]).request = bad
		Game.villager(ids[1]).request = good
		var keep_corn := Game.count("corn")
		Game.inventory.erase("corn")
		_log("8r requests: corn in %d days possible=%s (season %s); turnip in 5 days possible=%s; crop_of(corn)='%s'" % [2, Game.request_possible(bad, main.plot), Game.season(), Game.request_possible(good, main.plot), Game.crop_of("corn")])
		main.open_village()
		await _frames(8)
		var vp = main.hud.modal
		var btxt := ""
		if vp and vp.get("buttons") != null and vp.buttons.has("deliver:" + str(ids[0])):
			btxt = vp.buttons["deliver:" + str(ids[0])].text
		await _shot("r2_village_cant_make_it")
		_log("8r village panel: %s's button '%s'" % [ids[0], btxt])
		main.close_panels()
		await _frames(3)
		for k in ids.size():
			Game.villager(ids[k]).request = keep[k]
		if keep_corn > 0:
			Game.inventory["corn"] = keep_corn
	# Hoe: clearing dead plants costs energy; an upgraded hoe clears a row / square.
	var plot = main.plot
	var row: Array[Vector2i] = []
	for t in plot.tiles:
		if plot.tiles[t].tilled and plot.tiles[t].crop == "" and not plot.in_greenhouse(t) and plot.tiles[t].get("spr", 0) == 0 \
				and plot.has_tile(t + Vector2i(1, 0)) and plot.tiles[t + Vector2i(1, 0)].tilled and plot.tiles[t + Vector2i(1, 0)].crop == "" \
				and plot.has_tile(t + Vector2i(2, 0)) and plot.tiles[t + Vector2i(2, 0)].tilled and plot.tiles[t + Vector2i(2, 0)].crop == "":
			row = [t, t + Vector2i(1, 0), t + Vector2i(2, 0)]
			break
	if row.size() == 3:
		for t in row:
			plot.tiles[t].crop = "withered"
			plot.tiles[t].age = 1
			plot._refresh(t)
		var e0 := Game.energy
		var lvl := Game.tool_level("hoe")
		var done: String = plot.use_item(row[0], "hoe")
		var e1 := Game.energy
		main._copper_row(row[0], "hoe", done, Vector2i(1, 0))
		var left := row.filter(func(t): return plot.tiles[t].crop == "withered").size()
		_log("8r hoe clear: level=%d action='%s' energy %d -> %d (tool energy %d); dead left in the row after the upgraded swing=%d" % [lvl, done, e0, e1, Game.tool_energy("hoe"), left])
		for t in row:
			plot.tiles[t].crop = ""
			plot._refresh(t)
	else:
		_log("8r hoe clear: skipped (no row of 3 free tiles)")


## build-8q: late-planting card, harvesting early, warnings that stay on screen.
func _test_8q() -> void:
	var sd := Game.season_days
	_log("8q windows (season %d days): spring day %d carrot left=%d late=%s, turnip late=%s; summer day %d wheat left=%d late=%s; carrot on spring day 2 late=%s" % [sd, sd - 2,
		Game.window_days_left("carrot", sd - 2), Game.late_for("carrot", sd - 2), Game.late_for("turnip", sd - 2), sd * 2 - 2, Game.window_days_left("wheat", sd * 2 - 2), Game.late_for("wheat", sd * 2 - 2), Game.late_for("carrot", 2)])
	var plot = main.plot
	# Harvest early: two carrots three-quarters grown.
	var ts: Array[Vector2i] = []
	for t in plot.tiles:
		if plot.tiles[t].tilled and plot.tiles[t].crop == "" and not plot.in_greenhouse(t) and plot.tiles[t].get("spr", 0) == 0 and Game.crop_fits("carrot", plot.kind_at(t)):
			ts.append(t)
			if ts.size() == 2:
				break
	if ts.size() == 2:
		for t in ts:
			plot.tiles[t].crop = "carrot"
			plot.tiles[t].age = roundi(Game.crop_days("carrot") * 0.75)
			plot._refresh(t)
		var ok: Array = [plot.early_ok(ts[0]), plot.action_for(ts[0], "sickle")]
		# Empty hands, so the basket isn't full.
		var inv_keep: Dictionary = Game.inventory.duplicate()
		for id in Game.inventory.keys():
			if Game.is_carried_item(id):
				Game.inventory.erase(id)
		var c0 := Game.count("carrot")
		main.ask_early(ts)
		await _frames(10)
		await _shot("q1_harvest_early_card")
		var card = main.ask_card
		var card_open: bool = card != null and is_instance_valid(card)
		var preview: Array = plot.early_preview(ts)
		if card_open:
			card.find_child("Yes", true, false).pressed.emit()
		for i in 900:
			await _frames(1)
			if main.job_queue.is_empty() and not main._job_early:
				break
		await _frames(20)
		var got := Game.count("carrot") - c0
		Game.inventory = inv_keep
		Game.hotbar_changed.emit(Game.selected_slot)
		_log("8q harvest early: ok=%s card=%s preview=%s got %d carrots, tiles now '%s' '%s', allow_early after=%s" % [ok, card_open, preview, got, plot.tiles[ts[0]].crop, plot.tiles[ts[1]].crop, plot.allow_early])
	else:
		_log("8q harvest early: skipped, no free tiles")
	# Late planting: jump to the last day of the season, pick a crop that can't make it.
	var keep_day := Game.day
	Game.day += sd - Game.day_of_season()
	var seed := ""
	for sid in Game.SEEDS:
		if Game.in_season(Game.ITEMS[sid].plants) and Game.late_for(Game.ITEMS[sid].plants):
			seed = sid
			break
	if seed != "" and ts.size() == 2:
		Game.add_item(seed, 2)
		var n_late: int = main.late_tiles(ts, seed)
		main.ask_late(ts, seed)
		await _frames(10)
		await _shot("q2_late_planting_card")
		var card2 = main.ask_card
		var card2_open: bool = card2 != null and is_instance_valid(card2)
		if card2_open:
			card2.find_child("No", true, false).pressed.emit()
		await _frames(3)
		_log("8q late planting: seed %s late tiles=%d card=%s; after Cancel jobs=%d crop '%s'" % [seed, n_late, card2_open, main.job_queue.size(), plot.tiles[ts[0]].crop])
	else:
		_log("8q late planting: skipped (seed '%s')" % seed)
	Game.day = keep_day
	# Warnings that stay: six cards, four shown; X closes one; one closes itself when fixed.
	var flag := [true]
	var hud = main.hud
	for i in 6:
		if i == 5:
			hud.show_warning("t%d" % i, "Test warning %d closes itself once fixed" % i, "can", func(): return flag[0])
		else:
			hud.show_warning("t%d" % i, "Test warning %d: 5 crops are wilting, water them today" % i, "can")
	hud.show_warning("t1", "Test warning 1 (updated in place)", "can")
	await _frames(20)
	await _shot("q3_warnings")
	var shown := 0
	for k in hud._warn_cards:
		shown += 1 if hud._warn_cards[k].card.visible else 0
	var more: String = hud._warn_more.text if hud._warn_more.visible else ""
	hud._warn_cards["t0"].x.pressed.emit()
	flag[0] = false
	await _frames(90)
	_log("8q warnings: cards=6 shown=%d more='%s'; after X on t0 + fixing t5: %s; journal today=%d" % [shown, more, hud.warning_keys(), Game.warn_log.filter(func(e): return int(e.day) == Game.day).size()])
	for k in hud.warning_keys():
		hud.close_warning(k)
	await _frames(3)


## build-8p: Marlon's Dec 19 playtest: rename on the pause sign (Rename row gone), the save
## folder button for testers only, autosave in its own file, why crops died, vehicles hidden
## past the ground's edge.
func _test_8p() -> void:
	# 1. Pause screen: no Rename row; the sign renames.
	main.open_settings()
	await _frames(8)
	var setp = main.hud.modal
	var keep_farm: String = Game.farm_name
	var has_row: bool = setp.buttons.has("rename")
	var sign_ok: bool = setp.buttons.has("rename_sign")
	var renamed := ""
	if sign_ok:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		setp.buttons["rename_sign"].gui_input.emit(ev)
		await _frames(4)
		var fe: LineEdit = setp.sliders["farm_name"]
		var editing := fe.visible
		await _shot("p1_sign_rename")
		fe.text = "Maple Hollow Farm"
		fe.text_submitted.emit(fe.text)
		await _frames(4)
		renamed = Game.farm_name
		_log("8p sign rename: editing=%s -> '%s', edit box hidden after=%s" % [editing, renamed, not fe.visible])
	_log("8p pause: rename row=%s sign button=%s save-folder button=%s (version '%s')" % [has_row, sign_ok, setp.buttons.has("save_folder"), Game.VERSION])
	main.close_settings()
	await _frames(3)
	# Rename twice in a row (Marlon's crash: a freed signpost label still listening).
	Game.set_farm_name("RowEll Farm")
	await _frames(2)
	var post: Label3D = main.world.find_child("FarmName", true, false) if main.world else null
	_log("8p rename again: signpost '%s'" % [post.text if post else "?"])
	Game.set_farm_name(keep_farm)
	# 2. Autosave never overwrites your own save.
	var keep_path: String = Game.save_path
	var slot: String = Game.new_slot("Autotest 8p")
	var c0 := Game.coins
	main.save_game(true)
	await _frames(2)
	Game.coins = c0 + 123
	main.save_game()
	var man_ok := FileAccess.file_exists(Game.slot_path(slot))
	var auto_ok := FileAccess.file_exists(Game.auto_path(Game.slot_path(slot)))
	var listed := Game.list_saves().filter(func(e): return e.slot == slot)
	var row: Dictionary = listed[0] if not listed.is_empty() else {}
	Game.use_slot(slot)
	Game.load_game()
	var newest := Game.coins
	Game.use_slot(slot, "manual")
	Game.load_game()
	var manual := Game.coins
	Game.drop_autosave()
	var auto_after := FileAccess.file_exists(Game.auto_path(Game.slot_path(slot)))
	_log("8p saves: manual file=%s auto file=%s listed manual=%s auto=%s; Continue loads coins %d (want %d), Load (your save) %d (want %d); quit-without-saving drops autosave=%s" % [man_ok, auto_ok, not row.get("manual", {}).is_empty(), not row.get("auto", {}).is_empty(), newest, c0 + 123, manual, c0, not auto_after])
	Game.delete_slot(slot)
	Game.save_path = keep_path
	Game.coins = c0
	# 3. Why crops died: out of season.
	var plot = main.plot
	var off := ""
	for c in Game.CROPS:
		if c != "withered" and not Game.in_season(c):
			off = c
			break
	var tt := Vector2i(-999, -999)
	for t in plot.tiles:
		if plot.tiles[t].tilled and plot.tiles[t].crop == "" and not plot.in_greenhouse(t):
			tt = t
			break
	if off != "" and tt.x != -999:
		plot.tiles[tt].crop = off
		plot.tiles[tt].age = 1
		var risk: Dictionary = plot.at_risk(Game.season())
		var m: Dictionary = plot.morning_update(true)
		var d: Dictionary = plot.tiles[tt]
		var st: String = main.crop_status(tt)
		var per: Dictionary = plot.crop_summary(plot.field_of(tt))
		_log("8p season wither: %s at risk=%s lost=%s why='%s' was='%s'; tile text '%s'; list '%s'; bubble why=%s" % [off, risk, m.get("lost", {}), d.get("why", ""), d.get("was", ""), st, plot.crop_list_text({off: 1, "carrot": 2}), per.get("withered", {}).get("why", {})])
		var saved: Dictionary = plot.to_dict()
		var key := "%d,%d" % [tt.x, tt.y]
		_log("8p why saved: %s" % [saved.get(key, {})])
		plot.tiles[tt].crop = ""
		plot.tiles[tt].age = 0
		plot._refresh(tt)
		plot._rebuild_bubbles()
	else:
		_log("8p season wither: skipped (off-season crop '%s', free tile %s)" % [off, tt])
	main.hud.show_postcard("Spring ends in 2 days", "%d of your crops (%s) can't grow in summer. Harvest what's ripe before then: anything still in the ground withers in 3 days." % [12, plot.crop_list_text({"turnip": 6, "carrot": 4, "potato": 2})], "leaf")
	await _frames(10)
	await _shot("p2_season_warning")
	# 4. Vehicles hidden once past the ground's edge.
	var cs = main.countryside
	if cs:
		cs.set_process(false)
		var edge: float = cs._ground_edge()
		if not cs._car.is_empty():
			cs._car.node.queue_free()
			cs._car = {}
		cs._send_car("delivery", 1.0)
		var n: Node3D = cs._car.node
		var at_spawn := n.visible
		n.position.x = 0.0
		cs._update_traffic(0.0)
		var mid := n.visible
		n.position.x = edge - 0.2
		cs._update_traffic(0.0)
		var at_edge := n.visible
		_log("8p car past the edge: spawn visible=%s, middle=%s, nose over the edge (x %.1f, edge %.1f)=%s" % [at_spawn, mid, n.position.x, edge, at_edge])
		n.queue_free()
		cs._car = {}
		cs._send_train("freight", 1.0)
		var shown_spawn := 0
		for c in cs._train.get_children():
			shown_spawn += 1 if c.has_meta("span") and c.visible else 0
		cs._train_x = edge + 0.3 # the engine's nose just past the edge
		cs._train.position.x = cs._train_x
		cs._clip_train()
		var names := []
		for c in cs._train.get_children():
			if c.has_meta("span"):
				names.append("%s:%s" % [c.name, c.visible])
		_focus(Vector3(edge - 3.0, 0.5, main.world.track_z), 7.0)
		await _frames(10)
		await _shot("p3_train_at_edge")
		_log("8p train at the edge: cars shown at spawn=%d; engine's nose 0.3 past the edge: %s" % [shown_spawn, names])
		cs._train.visible = false
		cs._train_smoke.emitting = false
		cs.set_process(true)
	await _frames(3)


## build-8l: fishing, planting trees, foraging, oats/barley feed, the What's new notes.
func _test_8l() -> void:
	var w = main.world
	_log("8l feed: %s; what's new for %s: %d notes" % [Game.FEED, Game.VERSION, WhatsNew.NOTES.get(Game.VERSION, []).size()])
	var inv_keep: Dictionary = Game.inventory.duplicate()
	for id in Game.inventory.keys():
		if Game.is_carried_item(id):
			Game.inventory.erase(id)
	# Fishing: buy the rod, cast into the lane pond, hook, land it with the meter.
	Game.coins += 1000
	var bought := Game.buy_rod()
	Game.select_item("rod")
	await _frames(10)
	var f = main.fishing
	var wat: Dictionary = f.water_at(w.pond_center)
	_log("8m rod slot count=%d; 8l rod bought=%s in hand=%s hotbar has rod=%s; water at pond=%s; fish here now=%s" % [Game.slot_count(Game.hotbar().find("rod")), bought, main.player.held_id, "rod" in Game.hotbar(), wat.get("where", ""), Game.fish_here("lane")])
	if not wat.is_empty():
		# build-8m: walk there for real, from the house, out of the gate and round the hedge.
		main.player.global_position = main.house_door + Vector3(0, 0.05, 0.6)
		var route: Array = w.find_path(main.player.global_position, w.pond_center + Vector3(0, 0, 1.5))
		f.start(wat)
		var g := 0
		while f.state == "walk" and g < 3600:
			g += 1
			await _frames(1)
		_log("8m walk to the lane pond: %d waypoints, frames=%d, farmer at %s (pond %s)" % [route.size(), g, main.player.global_position, w.pond_center])
		_log("8l cast: state=%s fish=%s bobber=%s" % [f.state, f.fish, f._bobber != null])
		_focus((w.pond_center + main.player.global_position) * 0.5, 3.4)
		await _frames(30)
		await _shot("m11_fishing_wait")
		if f.state == "wait":
			f._wait = 0.0
			g = 0
			while f.state == "wait" and g < 60:
				g += 1
				await _frames(1)
			var bit: bool = f.state == "bite"
			if bit:
				f.on_press(true)
				f.on_press(false)
			_log("8m bite seen=%s, hooked -> state=%s" % [bit, f.state])
			f.autoplay = true
			await _frames(40)
			await _shot("m13_fishing_meter")
			g = 0
			while f.state == "reel" and g < 1800:
				g += 1
				await _frames(1)
			_log("8l reel done: caught=%s lost=%d count=%d caught log=%s" % [f.caught, f.lost, Game.count(f.caught) if f.caught != "" else 0, Game.fish_caught])
		main.camera.target = main.player
		f.cancel(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seasons_fish := {}
	for sn in Game.SEASONS:
		seasons_fish[sn] = Game.FISH.keys().filter(func(id): return sn in Game.FISH[id].seasons).size()
	_log("8l fish kinds per season: %s; roll now: %s" % [seasons_fish, Game.roll_fish("lane", rng)])
	# Planting a sapling: it grows into a tree to chop.
	Game.add_item("sapling", 2)
	var st := Vector2i(-1, -1)
	for i in w.size:
		for j in w.size:
			if st.x < 0 and w.sapling_problem(Vector2i(i, j)) == "":
				st = Vector2i(i, j)
	if st.x >= 0:
		var ok: bool = w.plant_sapling(st)
		var p: Dictionary = w.prop_at(st)
		var ages := []
		for k in Game.TREE_GROW_DAYS:
			if Game.season() == "winter":
				break
			w.grow_trees()
			ages.append("%s/%s" % [p.kind, p.get("age", "-")])
		_log("8l sapling at %s planted=%s grows: %s problem now='%s'" % [st, ok, ages, w.sapling_problem(st)])
		_focus(Game.tile_world(st.x, st.y), 2.6)
		await _frames(15)
		await _shot("m14_planted_tree")
		main.camera.target = main.player
	# Foraging: a few wild finds near the edge of the land; pick one.
	var n: int = w.spawn_forage(Game.day + 1)
	var finds: Array = Game.layout.props.filter(func(q): return q.kind == "forage")
	_log("8l forage: spawned %d (%s)" % [n, finds.map(func(q): return Game.FORAGE_ITEMS[q.v])])
	if not finds.is_empty():
		var q: Dictionary = finds[0]
		var item: String = Game.FORAGE_ITEMS[q.v]
		_focus(Game.tile_world(q.x, q.z), 2.4)
		await _frames(15)
		await _shot("m15_forage")
		main.camera.target = main.player
		var before := Game.count(item)
		main.player.global_position = Game.tile_world(q.x, q.z) + Vector3(0.5, 0, 0)
		main._pick_forage(q)
		_log("8l picked %s: %d -> %d, prop gone=%s" % [item, before, Game.count(item), w.prop_at(Vector2i(q.x, q.z)).is_empty()])
	Game.inventory = inv_keep
	Game.inventory_changed.emit()
	Game.select_slot(0)


## build-8k: the sickle to harvest, named save slots, version.
func _test_8k() -> void:
	var plot = main.plot
	var rt := Vector2i(-1, -1)
	for t in plot.tiles:
		if plot.kind_at(t) in ["garden", "any"] and plot.tiles[t].crop == "" and plot.tiles[t].get("spr", 0) == 0 and not plot.in_greenhouse(t):
			rt = t
			break
	if rt.x >= 0:
		var d: Dictionary = plot.tiles[rt]
		d.tilled = true
		d.crop = "turnip"
		d.age = Game.crop_days("turnip")
		_log("8k ripe turnip: empty hands='%s' sickle='%s' hoe='%s' status='%s'" % [plot.action_for(rt, ""), plot.action_for(rt, "sickle"), plot.action_for(rt, "hoe"), main.crop_status(rt)])
		d.crop = ""
		d.age = 0
		plot._refresh(rt)
	# Save slots: make one, list it, load it, delete it. Never touch the player's own saves.
	var keep_path: String = Game.save_path
	var keep_name: String = Game.slot_name
	var n0: int = Game.list_saves().size()
	var slot: String = Game.new_slot("Autotest Farm")
	main.save_game()
	var listed := Game.list_saves().filter(func(e): return e.slot == slot)
	_log("8k new slot '%s' path=%s listed=%s %s" % [slot, Game.save_path, listed.size() == 1, listed[0] if not listed.is_empty() else {}])
	var day0 := Game.day
	Game.day += 3
	Game.use_slot(slot)
	Game.load_game()
	_log("8k load slot: name='%s' day back to %d (was %d)" % [Game.slot_name, Game.day, day0])
	Game.delete_slot(slot) # 8q: removes its autosave too (8p left those behind)
	Game.save_path = keep_path
	Game.slot_name = keep_name
	_log("8k deleted test slot: saves %d -> %d; version %s" % [n0, Game.list_saves().size(), Game.VERSION])
	# Farm name: on the gate sign, the lane signpost and the truck doors.
	var keep_farm: String = Game.farm_name
	Game.set_farm_name("Sunny Meadow Farm")
	await _frames(3)
	var gate: Node = main.world.find_child("GateSign", true, false)
	var gl: Array = gate.find_children("FarmName*", "Label3D", true, false) if gate else []
	var tl: Array = main.truck.find_children("FarmName*", "Label3D", true, false)
	_log("8k farm name '%s': gate labels=%d '%s', truck door labels=%d, signpost=%s" % [Game.farm_title(), gl.size(), gl[0].text if not gl.is_empty() else "", tl.size(),
		main.world.find_children("FarmName", "Label3D", true, false).filter(func(l): return l.text == "Sunny Meadow Farm").size()])
	if gate:
		_focus(gate.global_position + Vector3(0, -0.8, 0), 3.2)
		await _frames(15)
		await _shot("m08_gate_name")
	_focus(main.truck.global_position + Vector3(0, 0.3, 0), 2.6)
	await _frames(15)
	await _shot("m09_truck_name")
	main.camera.target = main.player
	Game.set_farm_name(keep_farm)
	# Pet house: one per farm; the pet naps in its doorway.
	var pt: Vector2i = Game.world_tile(main.house_door) + Vector2i(2, 1)
	var key: String = main.world.tile_key(pt)
	var had_decor: bool = Game.layout.decor.has(key)
	if not had_decor:
		Game.layout.decor[key] = {"kind": "pethouse", "rot": 0.0}
		main.world.refresh_ornaments()
		await _frames(3)
		var door: Vector3 = main.pet.pet_house_door() if main.pet else Vector3.INF
		_log("8k pet house at %s: door=%s porch=%s name board='%s'" % [pt, door, main.pet._porch() if main.pet else Vector3.INF,
			main.world.find_children("PetName", "Label3D", true, false).map(func(l): return l.text)])
		if main.pet:
			main.pet.position = door
		_focus(Game.tile_world(pt.x, pt.y), 2.4)
		await _frames(20)
		await _shot("m10_pet_house")
		main.camera.target = main.player
		Game.layout.decor.erase(key)
		main.world.refresh_ornaments()


## build-8i: Marlon's Dec 17 (22:32) stickies + planting energy.
func _test_inbox_8i(_b) -> void:
	var plot = main.plot
	var e_hold := Game.energy
	Game.energy = Game.max_energy()
	# 1. Planting costs energy: half a point a garden seed (1 every second seed).
	var gts: Array = []
	for t in plot.tiles:
		if plot.kind_at(t) in ["garden", "any"] and plot.tiles[t].crop == "" and plot.tiles[t].get("spr", 0) == 0 and not plot.in_greenhouse(t):
			gts.append(t)
		if gts.size() >= 4:
			break
	Game.add_item("seed_turnip", 4)
	Game.add_item("seed_carrot", 4)
	Game.plant_half = 0
	var e0 := Game.energy
	var acts := []
	for i in gts.size():
		var d: Dictionary = plot.tiles[gts[i]]
		d.tilled = true
		d.watered = true
		acts.append(plot.use_item(gts[i], "seed_turnip" if i < 2 else "seed_carrot"))
	_log("8i garden planting: acts=%s seeds=%d energy cost=%d plant_half=%d (big field by hand: %d a seed)" % [acts, gts.size(), e0 - Game.energy, Game.plant_half, Game.BIG_HAND_PICK])
	# 2. One bubble per crop in a field, each sized to its text.
	await _frames(4)
	var keys: Array = plot.crop_bubbles.keys().filter(func(k): return str(k).begins_with("%d:" % plot.field_of(gts[0]))) if not gts.is_empty() else []
	var txt := []
	for k in keys:
		var bb: WorldBubble = plot.crop_bubbles[k]
		txt.append("%s=%s(%s, %.2fm)" % [k, bb.icon_name, bb.text, bb.width()])
	_log("8i bubbles in that field: %d %s" % [keys.size(), txt])
	var widths := []
	for t in ["2/4", "10/12", "Ready", "\u00d710", "Dead"]:
		widths.append("%s->%d" % [t, WorldBubble.pill_width_for(t)])
	_log("8i pill widths: %s" % [widths])
	if not gts.is_empty():
		main.player.global_position = plot.tile_center(gts[0]) + Vector3(0.4, 0, 0.9)
		_focus(plot.tile_center(gts[0]), 3.0)
		await _frames(30)
		await _shot("m05_bubble_per_crop")
		main.camera.target = main.player
	for t in gts:
		var d: Dictionary = plot.tiles[t]
		d.crop = ""
		d.age = 0
		plot._refresh(t)
	# 3. Seed slot tags.
	var hud = main.hud
	var tags := []
	for i in hud.slot_tags:
		tags.append("%d:%s" % [i, hud.slot_tags[i].text])
	_log("8i seed slot tags: %s" % [tags])
	await _shot("m06_seed_tags")
	# 4. Truck beside a fence: block the spot behind it, it's used from the side.
	var tr = main.truck
	var all_n: int = tr.all_spots().size()
	var free_before: int = tr.use_spots().size()
	main.world.nav_blockers.append([tr.stand_pos, Vector2(0.5, 0.5), 0.0])
	main.world._nav_dirty = true
	var spots_after: Array = tr.use_spots()
	var spot: Vector3 = main._truck_spot()
	_log("8i truck spots: all=%d free=%d; behind blocked -> free=%d, behind free=%s, walk to %s (stand %s), near there=%s" % [all_n, free_before, spots_after.size(), main.world.walkable(tr.stand_pos), spot, tr.stand_pos, tr.near(spot)])
	main._update_truck_blocker()
	# 5. Piles: what you can't carry waits on the ground; walk over it to pick up what fits.
	# Empty hands first (the test farm carries a lot of lumber): set it aside, put it back after.
	var had := Game.count("lumber")
	var had_stone := Game.count("stone")
	Game.inventory.erase("lumber")
	Game.inventory.erase("stone")
	var lim: int = Game.carry_limit("lumber")
	var at: Vector3 = main.player.global_position + Vector3(1.2, 0, 0)
	var pile: Dictionary = Game.drop_pile(at.x, at.z, {"lumber": lim + 2})
	Game.drop_pile(at.x + 0.3, at.z, {"stone": 1}) # close by: joins the same pile
	await _frames(3)
	_log("8i pile: piles=%d items=%s node=%s thing=%s" % [Game.piles.size(), pile.get("items", {}), main.pile_nodes.has(str(pile.id)), main._thing_at(at).get("kind", "")])
	var saved: Dictionary = Game.to_dict({})
	_log("8i pile in save: %s" % [saved.get("piles", [])])
	_focus(at, 3.0)
	await _frames(10)
	await _shot("m07_pile")
	main.camera.target = main.player
	main.player.global_position = at
	await _frames(40)
	_log("8i walked over: picked up lumber %d stone %d (hand limit %d), pile left=%s" % [Game.count("lumber"), Game.count("stone"), lim, Game.pile_by_id(str(pile.id)).get("items", {})])
	for pair in [["lumber", had], ["stone", had_stone]]:
		if int(pair[1]) > 0:
			Game.inventory[pair[0]] = int(pair[1])
		else:
			Game.inventory.erase(pair[0])
	Game.inventory_changed.emit()
	Game.piles.clear()
	Game.piles_changed.emit()
	await _frames(2)
	_log("8i piles cleared: nodes=%d" % main.pile_nodes.size())
	Game.energy = e_hold



func _test_inbox_8f(_b) -> void:
	var plot = main.plot
	var e_hold := Game.energy
	# 1. Seed groups.
	for id in ["seed_turnip", "seed_carrot", "seed_wheat"]:
		Game.add_item(id, 3)
	await _frames(2)
	Game.select_item("seed_carrot")
	var sel := Game.selected_slot
	_log("8f hotbar=%s carrot slot=%d item=%s" % [Game.hotbar(), sel, Game.selected_item()])
	Game.toggle_slot(sel)
	await _frames(3)
	var hud = main.hud
	_log("8f seed picker open=%s buttons=%s" % [hud.seed_picker_panel != null, hud.seed_picker_buttons.keys()])
	await _shot("m04_seed_picker")
	if hud.seed_picker_buttons.has("seed_turnip"):
		hud.seed_picker_buttons["seed_turnip"].pressed.emit()
	await _frames(2)
	var after_pick := Game.selected_item()
	Game.toggle_slot(Game.selected_slot, true)
	await _frames(2)
	_log("8f picked=%s key again cycles to=%s picker closed=%s" % [after_pick, Game.selected_item(), hud.seed_picker_panel == null])
	Game.put_away()
	# 2. Sickle vs shovel on a garden tile.
	var gt := Vector2i(-1, -1)
	for t in plot.tiles:
		if plot.kind_at(t) == "garden" and plot.tiles[t].crop == "" and plot.tiles[t].get("spr", 0) == 0:
			gt = t
			break
	if gt != Vector2i(-1, -1):
		var d: Dictionary = plot.tiles[gt]
		var before := Game.energy
		d.tilled = false
		var hoe_act: String = plot.use_item(gt, "hoe")
		_log("8f hoe energy: act=%s cost=%d (tool_energy %d)" % [hoe_act, before - Game.energy, Game.tool_energy("hoe")])
		d.tilled = true
		d.crop = "turnip"
		d.age = 1
		plot._refresh(gt)
		var a_s: String = plot.action_for(gt, "sickle")
		var a_v: String = plot.action_for(gt, "shovel")
		d.crop = "withered"
		plot._refresh(gt)
		_log("8f growing: sickle='%s' shovel='%s'; dead: sickle='%s' shovel='%s' hoe='%s' status='%s'" % [a_s, a_v, plot.action_for(gt, "sickle"), plot.action_for(gt, "shovel"), plot.action_for(gt, "hoe"), main.crop_status(gt)])
		# 3. Field bubble shows only near the field.
		main.player.global_position = plot.tile_center(gt) + Vector3(0, 0, 0.3)
		await _frames(30)
		var k: int = plot.field_of(gt)
		var fb = plot.field_bubbles.get(k)
		var near_vis: bool = fb != null and fb.visible
		main.player.global_position = plot.tile_center(gt) + Vector3(12, 0, 12)
		await _frames(30)
		_log("8f field bubble: near=%s far=%s short='%s' tone=%s" % [near_vis, fb != null and fb.visible, fb.text if fb else "", fb.tone if fb else ""])
		d.crop = ""
		d.age = 0
		plot._refresh(gt)
	# 4. A coop / barn upgrade with only part of the materials.
	var home := {}
	for kind in ["coop", "barn"]:
		home = Game.done_piece(kind)
		if not home.is_empty() and int(home.get("level", 1)) < Game.ROOM[home.kind].size():
			break
		home = {}
	if not home.is_empty():
		var cost: Dictionary = Game.ROOM_UPGRADES[home.kind][int(home.get("level", 1)) - 1]
		var kept := {}
		for id in cost:
			kept[id] = Game.material_count(id)
			Game.spend_cost({id: kept[id]})
		var first: String = cost.keys()[0]
		Game.add_item(first, int(cost[first]) / 2)
		var lvl0 := int(home.get("level", 1))
		var put := Game.upgrade_drop(home, cost, first, int(cost[first]) / 2)
		_log("8f dropped %d %s: ready=%s text='%s'" % [put, first, Game.upgrade_ready(home, cost), Game.upgrade_cost_text(home, cost)])
		await main.grow_home(home)
		_log("8f upgrade with half: level=%d delivered=%s left=%s" % [int(home.get("level", 1)), home.get("up_site", {}).get("delivered", {}), Game.upgrade_left(home, cost)])
		for id in cost:
			Game.add_item(id, int(cost[id]))
			Game.upgrade_drop(home, cost, id, int(cost[id]))
		Game.energy = Game.max_energy()
		await main.grow_home(home)
		_log("8f after the rest: level %d -> %d site gone=%s" % [lvl0, int(home.get("level", 1)), not home.has("up_site")])
		for id in cost:
			Game.remove_item(id, mini(Game.count(id), int(cost[id])))
			Game.add_item(id, kept[id])
	else:
		# No coop/barn here yet: try the drop-off step on a stand-in building.
		var fake := {}
		var fc := {"lumber": 9999}
		var have := Game.material_count("lumber")
		var got := Game.upgrade_drop(fake, fc, "lumber", 5)
		var done: bool = main._upgrade_stock(fake, fc, "test")
		_log("8f upgrade drop-off (stand-in): had lumber=%d dropped=%d now=%d ready=%s upgrade went ahead=%s text='%s'" % [have, got, Game.material_count("lumber"), Game.upgrade_ready(fake, fc), done, Game.upgrade_cost_text(fake, fc)])
		Game.add_item("lumber", got)
		# The drop-off rows in a window.
		var mats := UpgradeMaterials.make(fake, fc)
		main.hud.add_child(mats)
		await _frames(2)
		_log("8f materials widget buttons=%s" % [mats.buttons.keys()])
		mats.queue_free()
	Game.energy = e_hold
	await _frames(3)


func _test_inbox_7i(b) -> void:
	Game.minutes = 10 * 60
	Game.clock_running = true
	# Truck panel.
	var cargo0: Dictionary = Game.cargo.duplicate()
	for id in Game.cargo.keys():
		Game.unload_cargo(id, Game.cargo_count(id))
	Game.add_item("turnip", 12)
	main.open_truck()
	await _wait_modal()
	var tp = main.hud.modal
	var want := ["minus:turnip", "plus:turnip", "all:turnip", "load:turnip", "unload:turnip"]
	_log("truck buttons (8f picker): %s" % [want.filter(func(k): return tp.buttons.has(k))])
	_type_qty(tp, "qty:turnip", 5)
	await _frames(2)
	tp.buttons["load:turnip"].pressed.emit()
	await _frames(3)
	var a := Game.cargo_count("turnip")
	_type_qty(tp, "qty:turnip", 1)
	await _frames(2)
	tp.buttons["load:turnip"].pressed.emit()
	await _frames(3)
	var c := Game.cargo_count("turnip")
	_type_qty(tp, "qty:turnip", 5)
	await _frames(2)
	tp.buttons["unload:turnip"].pressed.emit()
	await _frames(3)
	var d := Game.cargo_count("turnip")
	tp.buttons["all:turnip"].pressed.emit()
	await _frames(2)
	tp.buttons["load:turnip"].pressed.emit()
	await _frames(3)
	var e := Game.cargo_count("turnip")
	await _shot("i01_truck_panel")
	tp.buttons["unload:turnip"].pressed.emit()
	await _frames(3)
	_log("truck load5=%d +1=%d unload5=%d load all=%d unload all=%d" % [a, c, d, e, Game.cargo_count("turnip")])
	main.close_panels()
	await _frames(3)
	Game.remove_item("turnip", mini(12, Game.count("turnip")))
	for id in cargo0:
		Game.cargo[id] = cargo0[id]
	Game.cargo_changed.emit()

	# Rest at the house: +25% of max energy, an hour, once a day.
	Game.rested_day = 0
	Game.energy = 30
	var m0 := Game.minutes
	main.open_house()
	await _wait_modal()
	var hp = main.hud.modal
	_log("house buttons: %s rest enabled=%s upgrade='%s'" % [hp.buttons.keys(), not hp.buttons.rest.disabled, hp.buttons.upgrade.text])
	await _shot("i02_house_rest")
	hp.buttons["rest"].pressed.emit()
	await _frames(120)
	_log("rested: energy 30 -> %d (max %d) minutes +%d rested_day=%d again='%s'" % [Game.energy, Game.max_energy(), Game.minutes - m0, Game.rested_day, Game.rest_block()])
	# A bench works too (on a fresh day).
	var bench_t := Vector2i(-1, -1)
	var occ: Dictionary = main.world.occupancy()
	for i in range(2, Game.LAND_SIZE - 2):
		for j in range(2, Game.LAND_SIZE - 2):
			var t := Vector2i(i, j)
			if bench_t.x < 0 and Game.owned(t) and not occ.has(t) and not Game.layout.decor.has(main.world.tile_key(t)):
				bench_t = t
	if bench_t.x >= 0:
		Game.layout.decor[main.world.tile_key(bench_t)] = {"kind": "bench", "rot": 0.0}
		main.world.refresh_ornaments()
		var bt: Dictionary = main._thing_at(Game.tile_world(bench_t.x, bench_t.y))
		Game.rested_day = 0
		_log("bench click: %s prompt='%s'" % [bt, main._thing_prompt(bt) if not bt.is_empty() else ""])
		Game.layout.decor.erase(main.world.tile_key(bench_t))
		main.world.refresh_ornaments()

	# Past midnight: tools cost double; run out and you pass out, waking with 75%.
	Game.minutes = 23 * 60 + 50
	var hoe_day := Game.tool_energy("hoe")
	Game.minutes = 24 * 60 + 10
	_log("hoe energy before midnight=%d after=%d late=%s" % [hoe_day, Game.tool_energy("hoe"), Game.is_late()])
	Game.energy = 1
	Game.clock_running = true
	var d0 := Game.day
	var ok := Game.use_energy(2)
	await _frames(2)
	await _wait_sleep()
	await _frames(20)
	_log("passed out: used=%s day %d -> %d energy=%d of %d (expect %d)" % [ok, d0, Game.day, Game.energy, Game.max_energy(), roundi(Game.max_energy() * Game.PASS_OUT_ENERGY)])
	Game.energy = Game.max_energy()
	Game.minutes = 10 * 60

	# Build mode: Buy / Cancel under the land's price label.
	main.enter_build()
	await _frames(10)
	b.select_tool("land")
	await _frames(3)
	var pick := {}
	for pc in Game.parcels():
		if pick.is_empty() and not int(pc.id) in Game.layout.get("owned", []) and Game.parcel_joins(pc):
			pick = pc
	if not pick.is_empty():
		var r: Rect2i = pick.rect
		var centre := Vector3(-Game.LAND_SIZE * 0.5 + r.get_center().x, 0, -Game.LAND_SIZE * 0.5 + r.get_center().y)
		_focus(centre, 12.0)
		await _frames(10)
		b._pick_parcel(r.position)
		await _frames(5)
		var lab: Vector2 = main.camera.unproject_position(centre + Vector3(0, 0.9, 0))
		_log("land card: visible=%s at %s size %s, label on screen at %s; text '%s'" % [b._land_pop.visible, b._land_pop.position, b._land_pop.size, lab, b._land_text.text])
		await _shot("i03_land_buy_card")
		b._land_cancel_btn.pressed.emit()
		await _frames(3)
		_log("land card after Cancel: visible=%s pending=%d" % [b._land_pop.visible, b._pending_parcel])
	else:
		_log("land card: no parcel left to try")

	# Toolbar: Edit group (Move, Bulldoze, Upgrade).
	b._open_group = "edit"
	b.select_tool("move")
	await _frames(3)
	_log("edit group: sub-bar=%s move=%s erase=%s upgrade=%s" % [b._sub_bar.visible, b._tool_buttons.move.visible, b._tool_buttons.erase.visible, b._tool_buttons.upgrade.visible])
	await _shot("i04_edit_tools")

	# Move a pen with its building: a quarter of the pen price + a quarter of the building.
	var moved_pen := false
	for k in Game.pens().size():
		var q: Dictionary = Game.pens()[k]
		var homes: Array = Game.pen_homes(str(int(q.id)))
		if homes.is_empty() or moved_pen:
			continue
		var cost: Dictionary = b._pen_move_cost(q)
		b.select_tool("move")
		b._move_press(Vector2i(homes[0].x, homes[0].z))
		_log("move press on the %s: mode=%s zone=%d cost=%s" % [homes[0].kind, b._move_mode, b._zone_idx, b._cost_words(cost)])
		var old := Rect2i(q.x, q.z, q.w, q.h)
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			if moved_pen:
				break
			var r2 := Rect2i(old.position + dv, old.size)
			if b._pen_problem(r2) != "":
				continue
			Game.add_coins(500)
			for id in cost.get("items", {}):
				Game.add_item(id, int(cost.items[id]))
			var c0 := Game.coins
			var h0: Vector2i = Vector2i(homes[0].x, homes[0].z)
			b._apply_field(r2)
			await _frames(3)
			_log("move pen asks: '%s' / '%s'" % [b._confirm.title if b._confirm else "no question", b._confirm.text if b._confirm else ""])
			await _shot("i05_move_pen_ask")
			await _yes()
			var q2: Dictionary = Game.pens()[k]
			var h1: Dictionary = main._piece_by_id(homes[0].id)
			_log("pen moved: %s -> %s, its %s %s -> %s, coins -%d (pen share %d)" % [old.position, Vector2i(q2.x, q2.z), homes[0].kind, h0, Vector2i(h1.x, h1.z), c0 - Game.coins, ceili(Game.PEN_PRICE * 0.25)])
			await _shot("i05b_pen_moved")
			_log("moved: rebuild %s, animals %d, usable=%s" % [homes.map(func(hh): return hh.get("redo", {})), Game.animals.size(), Game.piece_done(homes[0])])
			_no_rebuilds()
			moved_pen = true
		b._drag_corner = -1
		b._move_mode = ""
	if not moved_pen:
		_log("move pen: no free spot next to any pen")

	# Move another building: Cancel leaves it, Yes pays and moves it.
	var mp := {}
	for p in Game.layout.pieces:
		if mp.is_empty() and Game.piece_done(p) and p.kind in ["silo", "shed", "well", "mill", "preserves", "press"]:
			mp = p
	if not mp.is_empty():
		b.select_tool("move")
		b._move_press(Vector2i(mp.x, mp.z))
		_log("move press on the %s: tool=%s moving=%d back_to_move=%s" % [mp.kind, b.tool, b._moving_id, b._back_to_move])
		var spot := Vector2i(-1, -1)
		var n: int = Game.PIECES[mp.kind].size
		var tries: Array = []
		for rr in range(1, 9):
			for dx in range(-rr, rr + 1):
				for dz in range(-rr, rr + 1):
					if maxi(absi(dx), absi(dz)) == rr:
						tries.append(Vector2i(dx, dz))
		for dv in tries:
			var at: Vector2i = Vector2i(mp.x, mp.z) + dv
			if spot.x < 0 and b._piece_problem(mp.kind, at, b.piece_rot) == "":
				spot = at + Vector2i((n - 1) / 2, (n - 1) / 2)
		if spot.x >= 0:
			var mc: Dictionary = b._piece_move_cost(mp)
			for id in mc.get("items", {}):
				Game.add_item(id, int(mc.items[id]) * 2)
			Game.add_coins(int(mc.get("coins", 0)) * 2)
			var x0 := int(mp.x)
			b._place_piece(spot)
			await _frames(3)
			_log("move %s asks: '%s' / '%s'" % [mp.kind, b._confirm.title if b._confirm else "no question", b._confirm.text if b._confirm else ""])
			b._confirm.buttons["no"].pressed.emit()
			await _frames(3)
			_log("after Cancel: x %d -> %d tool=%s" % [x0, int(mp.x), b.tool])
			b.select_tool("move")
			b._move_press(Vector2i(mp.x, mp.z))
			var inv0 := Game.material_count("lumber") + Game.material_count("stone")
			var c1 := Game.coins
			b._place_piece(spot)
			await _frames(3)
			await _yes()
			_log("after Yes: x %d -> %d, paid coins %d, materials %d (cost %s) tool=%s" % [x0, int(mp.x), c1 - Game.coins, inv0 - Game.material_count("lumber") - Game.material_count("stone"), b._cost_words(mc), b.tool])
			# Bulldoze it: asks first, then half back.
			b.select_tool("erase")
			b._press_n += 1
			b._take_down(mp)
			_log("bulldoze %s asks: '%s' / '%s'" % [mp.kind, b._confirm.title if b._confirm else "no question", b._confirm.text if b._confirm else ""])
			var c2 := Game.coins
			await _yes()
			_log("bulldozed: still there=%s coins +%d" % [not main._piece_by_id(mp.id).is_empty(), Game.coins - c2])
		else:
			_log("move %s: no free spot nearby" % mp.kind)
			b._cancel_pending()

	_no_rebuilds()
	# Moving the house keeps its level and an upgrade under way (materials dropped off too).
	var hs0: Dictionary = Game.layout.house.duplicate(true)
	Game.layout.house["up"] = 2
	Game.layout.house["paint"] = 1
	Game.layout["house_site"] = {"delivered": {"lumber": 40, "stone": 10}, "stocked": false}
	b.select_tool("move")
	b._move_press(Vector2i(hs0.x, hs0.z))
	var hspot := Vector2i(-1, -1)
	for rr in range(1, 7):
		for dx in range(-rr, rr + 1):
			for dz in range(-rr, rr + 1):
				var ht := Vector2i(hs0.x + dx, hs0.z + dz)
				if hspot.x < 0 and maxi(absi(dx), absi(dz)) == rr and b._house_problem(ht) == "":
					hspot = ht
	if hspot.x >= 0:
		for id in Game.HOUSES[Game.house_level() - 1].get("cost", {}):
			Game.add_item(id, 200)
		b._place_house(hspot)
		await _frames(3)
		_log("move house asks: '%s'" % (b._confirm.title if b._confirm else "no question"))
		await _yes()
		var hn: Dictionary = Game.layout.house
		_log("house moved %s -> %s: level %d -> %d, up=%s paint=%s site=%s tool=%s" % [Vector2i(hs0.x, hs0.z), Vector2i(hn.x, hn.z), int(hs0.get("level", 1)), Game.house_level(), hn.get("up"), hn.get("paint"), Game.layout.get("house_site", {}).get("delivered"), b.tool])
	else:
		_log("move house: no free spot nearby")
	Game.layout.house = hs0
	Game.layout.erase("house_site")
	main.world.refresh_house()
	main.layout_changed()

	# The farm's old stone well moves too (free, asks first); a built well moves for a quarter.
	var ow := {}
	for pr in Game.layout.get("props", []):
		if pr.kind == "well":
			ow = pr
	var occ2: Dictionary = main.world.occupancy()
	if ow.is_empty():
		for i in range(2, Game.LAND_SIZE - 2):
			for j in range(2, Game.LAND_SIZE - 2):
				if ow.is_empty() and Game.owned(Vector2i(i, j)) and not occ2.has(Vector2i(i, j)) and main.world.prop_at(Vector2i(i, j)).is_empty():
					main.world.add_prop({"id": 9001, "kind": "well", "x": i, "z": j, "v": 0})
					ow = main.world.prop_at(Vector2i(i, j))
	if not ow.is_empty():
		b.select_tool("move")
		b._move_press(Vector2i(ow.x, ow.z))
		var wspot := Vector2i(-1, -1)
		occ2 = main.world.occupancy()
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			var wt: Vector2i = Vector2i(ow.x, ow.z) + dv
			if wspot.x < 0 and b._start_well_problem(wt) == "" and not occ2.has(wt):
				wspot = wt
		_log("move old well press: tool=%s old_well=%s spot=%s" % [b.tool, b._moving_old_well, wspot])
		if wspot.x >= 0:
			b._place_start_well(wspot)
			await _frames(3)
			_log("move old well asks: '%s' / '%s'" % [b._confirm.title if b._confirm else "no question", b._confirm.text if b._confirm else ""])
			await _yes()
			_log("old well now at %s (wanted %s) tool=%s" % [Vector2i(ow.x, ow.z), wspot, b.tool])
		b._cancel_pending()
	var bw := {}
	for p in Game.layout.pieces:
		if bw.is_empty() and p.kind == "well" and Game.piece_done(p):
			bw = p
	if not bw.is_empty():
		b.select_tool("move")
		b._move_press(Vector2i(bw.x, bw.z))
		var bspot := Vector2i(-1, -1)
		for rr in range(1, 7):
			for dx in range(-rr, rr + 1):
				for dz in range(-rr, rr + 1):
					var bt2 := Vector2i(bw.x + dx, bw.z + dz)
					if bspot.x < 0 and maxi(absi(dx), absi(dz)) == rr and b._piece_problem("well", bt2, b.piece_rot) == "":
						bspot = bt2
		if bspot.x >= 0:
			for id in Game.PIECES.well.cost:
				Game.add_item(id, int(Game.PIECES.well.cost[id]))
			b._place_piece(bspot)
			await _frames(3)
			_log("move built well asks: '%s' / '%s'" % [b._confirm.title if b._confirm else "no question", b._confirm.text if b._confirm else ""])
			await _yes()
			_log("built well now at %s (wanted %s) tool=%s" % [Vector2i(main._piece_by_id(bw.id).x, main._piece_by_id(bw.id).z), bspot, b.tool])
		else:
			_log("move built well: no free spot nearby")
			b._cancel_pending()
	else:
		_log("move built well: none built")

	# Bulldoze a field: Cancel keeps it.
	if Game.fields().size() > 1:
		var f: Dictionary = Game.fields()[-1]
		var nf := Game.fields().size()
		b.select_tool("erase")
		b._painted.clear()
		b._press_n += 1
		b._paint(Vector2i(f.x, f.z))
		_log("bulldoze field asks: '%s'" % (b._confirm.title if b._confirm else "no question"))
		await _shot("i06_bulldoze_ask")
		b._confirm.buttons["no"].pressed.emit()
		await _frames(3)
		_log("after Cancel: fields %d -> %d" % [nf, Game.fields().size()])

	# Upgrade tool: opens the building's own window.
	b.select_tool("upgrade")
	var hs: Dictionary = Game.layout.house
	b._upgrade_press(Vector2i(hs.x, hs.z))
	await _frames(8)
	var up = main.hud.modal
	_log("upgrade tool on the house: build active=%s window=%s first button='%s'" % [b.active, up.get_script() == main.HousePanelScript if up else false, up.buttons.upgrade.text if up and up.buttons.has("upgrade") else "none"])
	await _shot("i07_upgrade_house")
	main.close_panels()
	await _frames(5)
	Game.energy = Game.max_energy()


## build-7j: two kinds of field. Gardens (vegetables, hand work) and big fields (wheat, corn;
## the tractor; by hand slow and tiring). Buying land with its crop or bare.
func _test_fields_7j(b) -> void:
	var day0 := Game.day
	Game.day = Game.season_days + 5 # summer
	Game.minutes = 9 * 60
	main.enter_build()
	await _frames(10)
	# Field group: Garden and Big field.
	b._open_group = "field"
	b.select_tool("bigfield")
	await _frames(3)
	_log("7j field group: garden=%s big=%s" % [b._tool_buttons.field.visible, b._tool_buttons.bigfield.visible])
	await _shot("j01_field_tools")
	# Limits: a garden can't be big, a big field can't be small.
	var f0 := Game.fields().size()
	b._zone_idx = -1
	_log("7j big 3x3: '%s'" % b._field_problem(Rect2i(0, 0, 3, 3)))
	_log("7j big 8x8: '%s'" % b._field_problem(Rect2i(0, 0, 8, 8)))
	b.select_tool("field")
	b._zone_idx = -1
	_log("7j garden 5x5: '%s'" % b._field_problem(Rect2i(0, 0, 5, 5)))
	# Buy land with its crop (summer).
	b.select_tool("land")
	await _frames(3)
	var pick := {}
	for pc in Game.parcels():
		if pick.is_empty() and not int(pc.id) in Game.layout.get("owned", []) and Game.parcel_joins(pc):
			pick = pc
	if pick.is_empty():
		_log("7j: no parcel left to buy")
	else:
		var r: Rect2i = pick.rect
		var cp: int = Game.parcel_crop_price(pick)
		Game.coins = cp + 500
		_focus(Vector3(-Game.LAND_SIZE * 0.5 + r.get_center().x, 0, -Game.LAND_SIZE * 0.5 + r.get_center().y), 12.0)
		await _frames(10)
		b._pick_parcel(r.position)
		await _frames(5)
		_log("7j land card: crop btn=%s '%s' / buy btn '%s'; text '%s'" % [b._land_crop_btn.visible, b._land_crop_btn.text, b._land_buy_btn.text, b._land_text.text])
		await _shot("j02_land_with_crop")
		var coins0 := Game.coins
		b._land_crop_btn.pressed.emit()
		await _frames(10)
		var last: Dictionary = Game.fields()[-1]
		var k: int = Game.fields().size() - 1
		var crop: String = Game.parcel_crop(pick)
		var n := 0
		for t in main.plot.tiles:
			if main.plot.field_of(t) == k and main.plot.tiles[t].crop == crop:
				n += 1
		_log("7j bought with crop: paid %d (land %d) fields %d -> %d last=%s %s tiles=%d '%s'" % [coins0 - Game.coins, int(pick.price), f0, Game.fields().size(), last, crop, n, b._status.text])
		b.exit()
		await _frames(10)
		_focus(Vector3(-Game.LAND_SIZE * 0.5 + r.get_center().x, 0, -Game.LAND_SIZE * 0.5 + r.get_center().y), 9.0)
		await _frames(20)
		await _shot("j03_bought_crop_field")
		# Planting rules: wheat refused in a garden, turnips refused in the big field.
		var gt := Vector2i(-1, -1)
		var bt := Vector2i(-1, -1)
		for t in main.plot.tiles:
			var d: Dictionary = main.plot.tiles[t]
			if gt.x < 0 and main.plot.kind_at(t) == "garden" and d.crop == "" and d.get("spr", 0) == 0:
				gt = t
			if bt.x < 0 and main.plot.field_of(t) == k:
				bt = t
		Game.add_item("seed_wheat", 5)
		Game.add_item("seed_turnip", 5)
		if gt.x >= 0:
			var d: Dictionary = main.plot.tiles[gt]
			d.tilled = true
			_log("7j wheat in garden: action='%s' why='%s'; corn ok in garden=%s" % [main.plot.action_for(gt, "seed_wheat"), main.plot.plant_refusal(gt, "seed_wheat"), Game.crop_fits("corn", "garden")])
		var bd: Dictionary = main.plot.tiles[bt]
		bd.crop = ""
		bd.age = 0
		_log("7j turnip in big field: action='%s' why='%s'; wheat action='%s'" % [main.plot.action_for(bt, "seed_turnip"), main.plot.plant_refusal(bt, "seed_turnip"), main.plot.action_for(bt, "seed_wheat")])
		# By hand in a big field: planting costs energy, the hoe costs double.
		Game.energy = 100
		main.plot.use_item(bt, "seed_wheat")
		var e1 := Game.energy
		bd.crop = ""
		bd.tilled = false
		main.plot.use_item(bt, "hoe")
		_log("7j by hand in big field: plant cost %d, hoe cost %d (garden hoe %d)" % [100 - e1, e1 - Game.energy, Game.tool_energy("hoe")])
		# Save / load keeps the field kinds.
		main.save_game()
		var kinds: Array = Game.fields().map(func(f): return Game.field_kind(f))
		Game.load_game()
		_log("7j save/load kinds: %s -> %s" % [kinds, Game.fields().map(func(f): return Game.field_kind(f))])
		main.apply_layout()
	# Bare land in winter: no crop option.
	Game.day = Game.season_days * 3 + 2
	main.enter_build()
	await _frames(10)
	b.select_tool("land")
	await _frames(3)
	var pick2 := {}
	for pc in Game.parcels():
		if pick2.is_empty() and not int(pc.id) in Game.layout.get("owned", []) and Game.parcel_joins(pc):
			pick2 = pc
	if not pick2.is_empty():
		b._pick_parcel((pick2.rect as Rect2i).position)
		await _frames(5)
		_log("7j winter land card: crop btn=%s buy '%s' text '%s'" % [b._land_crop_btn.visible, b._land_buy_btn.text, b._land_text.text])
		b._land_cancel_btn.pressed.emit()
	b.exit()
	await _frames(10)
	Game.day = day0
	Game.day_started.emit(Game.day)
	await _frames(5)


# ---------- build-7m: hand-held tools ----------
## Select a hotbar item ("seeds" = the first seed on the bar) and give the hand a moment.
func _hold(id: String) -> void:
	var hb: Array = Game.hotbar()
	var i := hb.find(id)
	if id == "seeds":
		for k in hb.size():
			if str(hb[k]).begins_with("seed_"):
				i = k
				break
	if i < 0:
		_log("7m: '%s' not on the hotbar %s" % [id, hb])
		return
	Game.select_slot(i)
	await _frames(8)


func _right_click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = _screen_pos(main.player.global_position)
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)


## Art review: every tool in the chibi's hand, the hoe on each outfit (and the classic farmer),
## mid-swing, and an iron hoe.
func _test_held_art(p) -> void:
	Game.set_look("a", "m")
	await _frames(6)
	p.model.rotation.y = 0.5
	_focus(p.global_position + Vector3(0, 0.45, 0), 2.4)
	for id in ["hoe", "can", "seeds", "sickle", "scythe", "axe", "pickaxe", "shovel"]:
		await _hold(id)
		await _frames(10)
		await _shot("a_held_%s" % id)
		_log("7m held %s: held_id='%s' node=%s" % [id, p.held_id, p.find_child("HeldTool", true, false) != null])
	await _hold("hoe")
	for o in ["b", "c", "d"]:
		Game.set_look(o, "f" if o in ["c", "d"] else "m")
		await _frames(14)
		p.model.rotation.y = 0.5
		await _frames(6)
		await _shot("a_held_hoe_%s" % o)
		_log("7m hoe on %s: held_id='%s'" % [o, p.held_id])
	await _hold("axe")
	await _frames(6)
	p.do_action()
	await _frames(9)
	await _shot("a_held_d_swing")
	Game.set_look("a", "m")
	await _frames(10)
	p.model.rotation.y = 0.5
	p.do_action()
	await _frames(9)
	await _shot("a_held_chibi_swing")
	await _hold("hoe")
	Game.tools_up["hoe"] = 2
	await _frames(30)
	await _shot("a_held_hoe_iron")
	_log("7m iron hoe: level=%d" % p._held_level)
	Game.tools_up.erase("hoe")
	Game.put_away()
	await _frames(10)
	_log("7m put away: held_id='%s' node=%s" % [p.held_id, p.find_child("HeldTool", true, false) != null])


## build-8j art review: each garden crop in its four growth stages, then ripe (left to right).
func _test_garden_art() -> void:
	var root := Node3D.new()
	root.name = "GardenArt"
	main.add_child(root)
	var base: Vector3 = Game.tile_world(8, 15)
	var soil := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.9, 3.4)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("6b4a32")
	sm.roughness = 1.0
	pm.material = sm
	soil.mesh = pm
	soil.position = base + Vector3(1.0, 0.02, 1.25)
	root.add_child(soil)
	var crops: Array = GardenPlants.CROPS
	for i in crops.size():
		for j in 5:
			var c: String = crops[i]
			var at: Vector3 = base + Vector3(j * 0.5, 0.03, i * 0.5)
			var m: Node3D
			if j < 4 or c in ["tomato", "potato"]:
				m = GardenPlants.plant(c, mini(j, 3), i * 10 + j)
				if j == 4:
					main.plot._add_fruit(m, Game.CROPS[c].fruit, i * 10 + j)
			else:
				m = ModelUtil.load_model(Game.CROPS[c].ripe)
				m.scale = Vector3.ONE * 0.85
			m.position = at
			root.add_child(m)
	_focus(base + Vector3(1.0, 0.2, 1.25), 3.6)
	await _frames(20)
	await _shot("a_garden_stages")
	_focus(base + Vector3(1.0, 0.15, 0.5), 2.0)
	await _frames(10)
	await _shot("a_garden_stages_close")
	_log("8j garden art: %d crops x 5 (4 stages + ripe), meshes cached=%d" % [crops.size(), GardenPlants._meshes.size()])
	root.queue_free()


## build-8a art review: every field crop growing (2 stages) and ripe, close-ups of the ripe
## ones, and a rice paddy for sale.
func _test_crops_art(p) -> void:
	var root := Node3D.new()
	root.name = "CropArt"
	main.add_child(root)
	var base: Vector3 = Game.tile_world(8, 15)
	var kinds: Array = CropFields.KINDS.keys()
	# Two rows of four crops; each crop: growing, more grown, ripe (front to back).
	var cell := func(i: int) -> Vector3: return base + Vector3((i % 4) * 1.9, 0, (i / 4) * 4.6)
	for i in kinds.size():
		for j in 3:
			for tx in 3:
				for tz in 2:
					var patch := CropFields.tile_patch(kinds[i], [0.45, 0.75, 1.0][j], j == 2, i * 100 + j * 10 + tx * 3 + tz)
					patch.position = cell.call(i) + Vector3(tx * 0.5, 0.03, j * 1.3 + tz * 0.5)
					root.add_child(patch)
	var mid: Vector3 = base + Vector3(3.6, 0.3, 4.2)
	_focus(mid, 7.5)
	await _frames(20)
	await _shot("a_crops_all")
	_log("8a crop art: %d kinds, %d patches" % [kinds.size(), root.get_child_count()])
	for i in kinds.size():
		if i % 2 == 0:
			_focus(cell.call(i) + Vector3(1.7, 0.35, 2.9), 3.2)
			await _frames(10)
			await _shot("a_crops_ripe_%s_%s" % [kinds[i], kinds[mini(i + 1, kinds.size() - 1)]])
	root.queue_free()
	for pc in Game.parcels():
		if Game.parcel_crop(pc) == "rice":
			var r: Rect2i = pc.rect
			var node: Node3D = main.world._parcels.get_node_or_null("Parcel%d" % pc.id)
			if node:
				_focus(node.global_position + Vector3(r.size.x * 0.5, 0.3, r.size.y * 0.5), 6.0)
				await _frames(20)
				await _shot("a_crops_rice_paddy")
				_log("8a rice paddy: parcel %d paddy=%s" % [pc.id, node.find_child("Paddy", true, false) != null])
			break


## build-8b art review: the dock and the Kenney rowboat on the pond, out fishing and tied up.
func _test_pond_art() -> void:
	var cs = main.countryside
	var w = main.world
	if cs == null or w.dock_pos == Vector3.INF:
		_log("8b pond: no countryside here")
		return
	var dock: Node3D = w.find_child("Dock", true, false)
	var hull: Node3D = cs._boat.find_child("Hull", true, false)
	# Clearance: closest the fishing loop comes to the dock's deck (centre line, 0.78 long).
	var turn := Basis(Vector3.UP, w.dock_yaw)
	var a: Vector3 = w.dock_pos
	var b: Vector3 = w.dock_pos + turn * Vector3(0.78, 0, 0)
	var c: Vector3 = w.pond_center
	var near := 99.0
	for k in 72:
		var t := k * TAU / 72.0
		var q := c + Vector3(0.15 + cos(t) * 0.55, 0, -0.1 + sin(t) * 0.32)
		near = minf(near, q.distance_to(Geometry3D.get_closest_point_to_segment(q, a, b)))
	_log("8b pond: dock=%s model=%s boat hull=%s loop-to-dock clearance=%.2f mooring in pond=%s" % [dock != null, dock != null and dock.find_children("*", "MeshInstance3D", true, false).size() > 0, hull != null, near, (w.boat_mooring - c).length() < 1.2])
	var wx: String = Game.weather
	Game.weather = "sun"
	cs._boat_out = 1.0
	await _frames(30)
	_focus(c + Vector3(-0.3, 0.2, 0.2), 4.0)
	await _frames(20)
	await _shot("a_pond_fishing")
	_log("8b fishing: boat out, fisher=%s, %.2f from the dock" % [cs._fisher.visible, cs._boat.position.distance_to(w.boat_mooring)])
	Game.weather = "rain"
	cs._boat_out = 0.0
	await _frames(30)
	await _shot("a_pond_moored")
	_log("8b moored: fisher=%s oars=%s, %.2f from the mooring" % [cs._fisher.visible, cs._oars != null and cs._oars.visible, Vector2(cs._boat.position.x, cs._boat.position.z).distance_to(Vector2(w.boat_mooring.x, w.boat_mooring.z))])
	Game.weather = wx
	await _frames(5)


## build-8c art review: the Kenney steam trains on the Kenney track, and the road traffic
## (pickup with hay, box truck, tractor). Then: people step onto the verge for a car, and a car
## waits for the farm truck.
func _test_train_traffic_art() -> void:
	var cs = main.countryside
	var w = main.world
	if cs == null:
		_log("8c: no countryside here")
		return
	var track: Node3D = w.find_child("Track", true, false)
	_log("8c track: kenney tiles=%s count=%d kenney train=%s" % [track != null, track.multimesh.instance_count if track else 0, cs._kenney_train])
	cs.set_process(false)
	for spec in [["freight", 1.0, "a_train_freight"], ["passenger", -1.0, "a_train_passenger"]]:
		cs._send_train(spec[0], spec[1])
		var dir: float = spec[1]
		# Middle of the train in front of the camera.
		cs._train_x = dir * cs._train_len * 0.5
		cs._train.position = Vector3(cs._train_x, 0.05, w.track_z)
		cs._clip_train() # 8p: cars only show over the ground
		cs._train_smoke.emitting = true
		_focus(Vector3(0, 0.5, w.track_z), 7.0)
		await _frames(40)
		await _shot(spec[2])
		_log("8c train %s dir=%d cars=%s length=%.2f spinning wheels=%d smoke at=%s" % [cs.train_kind, int(dir), cs.train_cars, cs._train_len, cs._train_wheels.size(), cs._train_smoke_at.position])
	cs._train.visible = false
	cs._train_smoke.emitting = false
	var lane_x := Game.tile_world(Game.LANE_X, 0).x
	for spec in [["truck-flat", 1.0], ["delivery", -1.0], ["tractor", 1.0]]:
		if not cs._car.is_empty():
			cs._car.node.queue_free()
			cs._car = {}
		cs._send_car(spec[0], spec[1])
		cs._car.node.position.x = lane_x + 2.0
		cs._car.node.visible = true # 8p: hidden until it's over the ground; processing is off here
		_focus(Vector3(lane_x + 2.0, 0.4, w.road_z_world), 4.5)
		await _frames(20)
		await _shot("a_car_%s" % spec[0])
		_log("8c car %s dir=%d wheels=%d" % [spec[0], int(spec[1]), cs._car.wheels.size()])
	cs._car.node.queue_free()
	cs._car = {}
	cs.set_process(true)
	# A walker in the middle of the road steps aside; the car slows, then passes.
	var walker: Node3D = cs._person("b", "m")
	walker.position = Vector3(lane_x + 3.0, 0, w.road_z_world)
	cs._walkers.append({"node": walker, "path": [walker.position + Vector3(0.4, 0, 0)], "speed": 0.05, "wait": 0.0})
	cs._next_car = 99.0
	cs._send_car("van", 1.0)
	cs._car.node.position.x = lane_x - 1.0
	var slowest := 9.0
	var max_dz := 0.0
	var passed := false
	for i in 240:
		await _frames(1)
		if cs._car.is_empty():
			passed = true
			break
		slowest = minf(slowest, float(cs._car.speed))
		max_dz = maxf(max_dz, absf(walker.position.z - w.road_z_world))
		if cs._car.node.position.x > walker.position.x + 1.5:
			passed = true
			break
	_log("8c verge: walker stepped %.2f off the middle, car slowest %.2f, got past=%s" % [max_dz, slowest, passed])
	if not cs._car.is_empty():
		cs._car.node.queue_free()
		cs._car = {}
	# The farm truck out on the road: no new car, and a car behind it waits.
	var tr: Node3D = main.truck
	var tpos := tr.position
	var tvis := tr.visible
	tr.visible = true
	tr.position = Vector3(lane_x + 3.0, tr.position.y, w.road_z_world + 0.15)
	cs._next_car = 0.0
	await _frames(3)
	var spawned: bool = not cs._car.is_empty()
	cs._send_car("sedan", 1.0)
	cs._car.node.position.x = lane_x - 1.0
	await _frames(150)
	var gap: float = tr.position.x - cs._car.node.position.x
	_log("8c farm truck on the road: new car sent=%s, car behind it waits %.2f back (speed %.2f)" % [spawned, gap, float(cs._car.speed)])
	cs._car.node.queue_free()
	cs._car = {}
	tr.position = tpos
	tr.visible = tvis
	cs._walkers = cs._walkers.filter(func(d): return is_instance_valid(d.node) and d.node != walker)
	if is_instance_valid(walker):
		walker.queue_free()
	cs._next_car = 40.0


## build-8b: button / hover / select play the Kenney UI Pack sounds.
func _test_ui_sounds_8b() -> void:
	var names := {}
	for n in ["click", "hover", "select", "coin"]:
		names[n] = Sfx.stream_name(n)
		Sfx.play(n)
	_log("8b ui sounds: %s" % [names])


## build-8a: the new big-field crops plant, ripen and harvest in a big field, and stay out of
## gardens; their seeds only take a hotbar slot once you have some.
func _test_crops_8a() -> void:
	var plot = main.plot
	var day0: int = Game.day
	_log("8a parcel crops: %s" % [Game.parcels().map(func(pc): return Game.parcel_crop(pc))])
	Game.day = Game.season_days + 2 # summer
	await _frames(3)
	for id in Game.EXTRA_FIELD_SEEDS:
		Game.remove_item(id, Game.count(id))
	var hb0: Array = Game.hotbar().filter(func(id): return str(id).begins_with("seed_"))
	Game.add_item("seed_rice", 3)
	var hb1: Array = Game.hotbar().filter(func(id): return str(id).begins_with("seed_"))
	_log("8a summer hotbar seeds: none owned=%s with rice seeds=%s; market=%s" % [hb0, hb1, Game.shop_items()])
	Game.remove_item("seed_rice", 3)
	var big: Array = plot.tiles.keys().filter(func(t): return plot.kind_at(t) == "big")
	_log("8a big-field tiles=%d" % big.size())
	if big.size() < 20:
		Game.day = day0
		return
	var seasons := {"rice": 1, "barley": 0, "oats": 0, "soy": 1, "sunflower": 1, "canola": 0}
	var i := 0
	var had_barrow: bool = Game.barrow.held
	Game.barrow.held = true # room for the harvest (hands fill up)
	for crop in seasons:
		var t: Vector2i = big[i * 3]
		i += 1
		Game.day = int(seasons[crop]) * Game.season_days + 2
		var sd: String = "seed_" + crop
		var d: Dictionary = plot.tiles[t]
		d.tilled = true
		d.crop = ""
		d.age = 0
		d["spr"] = 0
		Game.add_item(sd, 1)
		var a1: String = plot.use_item(t, sd, true)
		d.age = Game.crop_days(crop) / 2
		plot._refresh(t)
		var growing: bool = d.get("model") is MultiMeshInstance3D
		d.age = Game.crop_days(crop)
		plot._refresh(t)
		var patch: bool = d.get("model") is MultiMeshInstance3D
		var item: String = Game.CROPS[crop].item
		var n0 := Game.count(item)
		var a2: String = plot.use_item(t, "sickle", true)
		_log("8a %s: plant='%s' growing patch=%s ripe patch=%s harvest='%s' +%d %s; in a garden: '%s'" % [crop, a1, growing, patch, a2, Game.count(item) - n0, item, Game.crop_refusal(crop, "garden")])
	Game.barrow.held = had_barrow
	Game.day = day0
	await _frames(3)


## build-7n art review: each tool's motion, shot on the frame the tool lands (chibi, then classic).
func _test_motions_art(p) -> void:
	Game.set_look("a", "m")
	await _frames(10)
	_focus(p.global_position + Vector3(0, 0.45, 0), 2.6)
	var list := [["hoe", "hoe"], ["can", "can"], ["seeds", "seeds"], ["hoe", "harvest"], ["sickle", "sickle"],
		["scythe", "scythe"], ["shovel", "shovel"], ["axe", "axe"], ["pickaxe", "pickaxe"]]
	for look in ["a"]:
		if look == "classic":
			Game.set_look("a", "m")
			await _frames(14)
		for pair in list:
			await _hold(pair[0])
			p.model.rotation.y = 0.5
			await _frames(4)
			var at: float = p.do_action(Vector3.INF, pair[1])
			await get_tree().create_timer(at).timeout
			await _shot("a_motion_%s_%s" % [look, pair[1]])
			_log("7n motion %s on %s: playing='%s' impact=%.2fs of %.2fs held='%s'" % [pair[1], look, p.motion, at, at + p.action_left(), p.held_id])
			await get_tree().create_timer(p.action_left() + 0.1).timeout
		# Wind-up frame of the hoe (tool raised) for a look at the pose itself.
		await _hold("hoe")
		p.do_action(Vector3.INF, "hoe")
		await get_tree().create_timer(0.4 * 0.55).timeout
		await _shot("a_motion_%s_hoe_windup" % look)
		await get_tree().create_timer(p.action_left() + 0.1).timeout
		_log("7n %s after motions: playing='%s' (none)" % [look, p.motion])
	Game.set_look("a", "m")
	await _frames(10)


## build-7n: a tile changes in the game at once, but shows the change when the tool lands;
## the farmer can't walk off mid-swing; jobs wait for each motion to finish.
func _test_motions_7n() -> void:
	var p = main.player
	main.cancel_jobs()
	Game.energy = Game.max_energy()
	var t := Vector2i(-99, -99)
	for tt in main.plot.tiles:
		if t.x == -99 and main.plot.action_for(tt, "hoe") == "till":
			t = tt
	if t.x == -99:
		_log("7n: no untilled tile to try")
		return
	await _hold("hoe")
	var c: Vector3 = main.plot.tile_center(t)
	p.global_position = c + Vector3(0.5, 0, 0.5)
	await _frames(5)
	main._target = t
	main.use_pressed()
	var d: Dictionary = main.plot.tiles[t]
	_log("7n till: motion='%s' impact=%.2fs tilled=%s soil shown=%s (not yet) lock=%.2f" % [p.motion, p.last_impact, d.tilled, d.node != null, p._action_lock])
	await get_tree().create_timer(p.last_impact + 0.06).timeout
	d = main.plot.tiles[t]
	_log("7n till landed: soil shown=%s" % [d.node != null])
	await get_tree().create_timer(p.action_left() + 0.1).timeout
	# A tree: the axe's blow lands on the impact frame, and the next tool still works after it.
	await _test_swing_7n()
	# A row of jobs: each tile waits for the last motion.
	var row: Array[Vector2i] = []
	for tt in main.plot.tiles:
		if row.size() < 3 and main.plot.action_for(tt, "hoe") == "till":
			row.append(tt)
	var t0 := Time.get_ticks_msec()
	main.start_jobs(row, "hoe")
	await _wait_idle()
	var tilled := row.filter(func(x): return main.plot.tiles[x].tilled).size()
	var shown := row.filter(func(x): return main.plot.tiles[x].node != null).size()
	_log("7n job row of %d: tilled=%d shown=%d took=%.1fs" % [row.size(), tilled, shown, (Time.get_ticks_msec() - t0) / 1000.0])
	# Watering: the can tips on the impact frame.
	await _hold("can")
	Game.can_water = maxi(Game.can_water, 5)
	var wt := Vector2i(-99, -99)
	for tt in main.plot.tiles:
		if wt.x == -99 and main.plot.action_for(tt, "can") == "water":
			wt = tt
	if wt.x != -99:
		main._target = wt
		p.global_position = main.plot.tile_center(wt) + Vector3(0.5, 0, 0.5)
		await _frames(3)
		main._target = wt
		main.use_pressed()
		_log("7n water %s: motion='%s' watered=%s can=%d" % [wt, p.motion, main.plot.tiles[wt].watered, Game.can_water])
		await get_tree().create_timer(p.last_impact + 0.02).timeout
		await _shot("m02_water_impact")
		await get_tree().create_timer(p.action_left() + 0.1).timeout


func _test_swing_7n() -> void:
	var p = main.player
	var id := 960
	var spot := Vector2i(-99, -99)
	var occ: Dictionary = main.world.occupancy()
	for x in range(4, 20):
		for z in range(6, 22):
			var tw: Vector3 = Game.tile_world(x, z)
			if spot.x == -99 and main.world.prop_at(Vector2i(x, z)).is_empty() and not occ.has(Vector2i(x, z)) \
					and not main.plot.has_tile(main.plot.world_to_tile(tw)):
				spot = Vector2i(x, z)
	if spot.x == -99:
		_log("7n swing: no free tile for a test tree")
		return
	main.world.add_prop({"id": id, "kind": "tree", "x": spot.x, "z": spot.y, "v": 0})
	await _frames(5)
	var pr: Dictionary = main._prop_by_id(id)
	if pr.is_empty():
		_log("7n swing: test tree missing")
		return
	# Empty hands first (by hand you carry 5 lumber at most); put it back afterwards.
	var kept_l: int = Game.count("lumber")
	Game.remove_item("lumber", kept_l)
	Game.energy = Game.max_energy()
	await _hold("axe")
	var at0: Vector3 = Game.tile_world(pr.x, pr.z)
	p.global_position = at0 + Vector3(0.7, 0, 0.7)
	await _frames(3)
	var e0: int = Game.energy
	main._do_interact({"kind": "prop", "id": id})
	await _frames(2)
	_log("7n axe swing: motion='%s' busy=%s energy -%d" % [p.motion, not main._interact.is_empty(), e0 - Game.energy])
	var g := 0
	while g < 600 and not main._prop_by_id(id).is_empty() and main._prop_by_id(id).kind == "tree":
		g += 1
		await _frames(1)
	_log("7n tree felled after %d frames: now=%s interact empty=%s" % [g, main._prop_by_id(id).get("kind", "gone"), main._interact.is_empty()])
	await get_tree().create_timer(p.action_left() + 0.1).timeout
	await _hold("shovel")
	main._do_interact({"kind": "prop", "id": id})
	g = 0
	while g < 600 and not main._prop_by_id(id).is_empty():
		g += 1
		await _frames(1)
	_log("7n stump dug after the axe: gone=%s frames=%d" % [main._prop_by_id(id).is_empty(), g])
	Game.remove_item("lumber", Game.count("lumber"))
	Game.add_item("lumber", kept_l)


## Functional: the tool in hand follows the hotbar; right-click puts it away (or first cancels
## what you're doing); in Build mode right-click / ✕ cancel a half-done step, then deselect.
func _test_tools_7m(b) -> void:
	var p = main.player
	main.cancel_jobs()
	await _frames(5)
	for id in ["hoe", "can", "seeds", "axe"]:
		await _hold(id)
		_log("7m hold %s: held='%s' shown=%s" % [id, p.held_id, p._held != null and p._held.visible])
	_right_click()
	await _frames(20)
	_log("7m right-click: slot=%d item='%s' held='%s'" % [Game.selected_slot, Game.selected_item(), p.held_id])
	await _hold("hoe")
	main._selecting = true
	_right_click()
	await _frames(20)
	_log("7m right-click while selecting: selecting=%s held='%s' (tool kept)" % [main._selecting, p.held_id])
	# 7o: hay carried by hand (e.g. from the scythe) no longer hides the tool.
	Game.add_item("hay")
	await _frames(4)
	_log("7o hay by hand: heavy=%d tool shown=%s (shown)" % [Game.heavy_carried(), p._held != null and p._held.visible])
	Game.remove_item("hay")
	Game.barrow.held = true
	await _frames(4)
	_log("7m barrow in hand: tool shown=%s" % [p._held != null and p._held.visible])
	Game.barrow.held = false
	await _frames(4)
	_log("7m barrow down: tool shown=%s" % [p._held != null and p._held.visible])
	# Build mode.
	main.enter_build()
	await _frames(10)
	b.select_tool("road")
	await _frames(3)
	_log("7m build: tool='%s' x shown=%s" % [b.tool, b._put_away_btn.visible])
	_right_click()
	await _frames(5)
	_log("7m build right-click: tool='%s' x shown=%s sub bar=%s hint='%s'" % [b.tool, b._put_away_btn.visible, b._sub_bar.visible, b._hint.text])
	await _shot("m01_build_nothing_selected")
	var roads0: int = str(Game.layout).length()
	b._press(Vector2i(12, 12))
	b._release(Vector2i(12, 12))
	await _frames(3)
	_log("7m build click with nothing selected: layout unchanged=%s" % [str(Game.layout).length() == roads0])
	# A half-done step (land picked, waiting for Buy) is cancelled first, the tool second.
	b.select_tool("land")
	await _frames(3)
	var pick := {}
	for pc in Game.parcels():
		if pick.is_empty() and not int(pc.id) in Game.layout.get("owned", []) and Game.parcel_joins(pc):
			pick = pc
	if not pick.is_empty():
		b._pick_parcel((pick.rect as Rect2i).position)
		await _frames(3)
		var before: int = b._pending_parcel
		_right_click()
		await _frames(3)
		_log("7m build land picked=%d -> right-click: pending=%d tool='%s'" % [before, b._pending_parcel, b.tool])
	# ✕ (touch) does the same.
	b._put_away_btn.pressed.emit()
	await _frames(3)
	_log("7m build x pressed: tool='%s'" % b.tool)
	b._group_buttons[b.GROUPS[0][0]].pressed.emit()
	await _frames(3)
	_log("7m build group button after x: tool='%s'" % b.tool)
	b.exit()
	await _frames(10)


# ---------- build-8d: duck pond, calm world labels (bubbles), autumn colours ----------

## Place a piece with Build mode's own rules, as near `near` as it fits. Returns the spot or (-1,-1).
func _place_kind(b, kind: String, near: Vector2i) -> Vector2i:
	if not b.active:
		b.enter()
	b.select_tool(kind)
	b.piece_rot = 0.0
	await _frames(2)
	var spot := Vector2i(-1, -1)
	var best := 1e9
	for j in range(0, Game.LAND_SIZE):
		for i in range(0, Game.LAND_SIZE):
			var at: Vector2i = b._piece_origin(kind, Vector2i(i, j))
			if b._piece_problem(kind, at, 0.0) == "":
				var d := Vector2(i - near.x, j - near.y).length()
				if d < best:
					best = d
					spot = Vector2i(i, j)
	if spot.x >= 0:
		b._show_piece_ghost(spot)
		b._place_piece(spot)
	b.exit()
	await _frames(6)
	return spot


func _ponds() -> Array:
	var out := []
	for p in Game.layout.get("pieces", []):
		if p.kind == "pond":
			out.append(p)
	return out


func _pond_node(p: Dictionary) -> DuckPond:
	var n: Node3D = main.world._piece_nodes.get(int(p.id))
	return n as DuckPond if n is DuckPond else (n.find_child("DuckPond", true, false) as DuckPond if n else null)


## Art review: the duck pond up close, the four kinds of bubble (one with its full text, as when
## the farmer is close), and an icon "+1" pop-up.
func _test_8d_art(p) -> void:
	Game.add_coins(Game.PIECES.pond.price)
	var spot := await _place_kind(main.build, "pond", Vector2i(16, 8))
	var ponds := _ponds()
	var pn: DuckPond = _pond_node(ponds[0]) if not ponds.is_empty() else null
	_log("8d pond placed at %s: pieces=%d node=%s ducks=%d" % [spot, ponds.size(), pn != null, pn.ducks_out() if pn else -1])
	if pn:
		_focus(pn.global_position + Vector3(0, 0.2, 0), 3.2)
		await _frames(40)
		await _shot("a_duck_pond")
	# Bubbles in a row on open grass: site (stocked), site (needs materials), machine working,
	# machine ready (bobbing), upkeep. The farmer stands by the first, so its full text shows.
	var base: Vector3 = Game.tile_world(14, 14)
	var specs := [
		["build", "2/4", "plain", "Barn  2/4"],
		["crate", "0/3", "warn", "Storage shed  0/3\nNeeds 12 lumber, 5 stone"],
		["clock", "", "plain", "Working…\nready tomorrow"],
		["flour", "×10", "ready", "Ready! 10 Flour"],
		["build", "", "alert", "Needs upkeep\n10 lumber, 2 stone"],
	]
	var made := []
	for k in specs.size():
		var s: Array = specs[k]
		var bb := WorldBubble.make(s[0], s[1], s[2], s[3], s[2] == "ready")
		main.add_child(bb)
		bb.global_position = base + Vector3(k * 1.5 - 3.0, 1.0, 0)
		made.append(bb)
	p.global_position = made[0].global_position * Vector3(1, 0, 1) + Vector3(0.4, 0.05, 0.6)
	_focus(base + Vector3(0, 0.9, 0), 5.5)
	await _frames(30)
	_log("8d bubbles: %d made, near detail=%s others=%s" % [made.size(), made[0].detail_shown(), [made[1].detail_shown(), made[2].detail_shown(), made[3].detail_shown(), made[4].detail_shown()]])
	Vfx.float_item(main, base + Vector3(1.2, 0, 0.8), "turnip", 1)
	await _frames(12)
	await _shot("a_bubbles")
	for bb in made:
		bb.queue_free()


## Build run: buy a duck pond in Build mode (coins, the 2 × 2 spot is solid), the bubbles over
## the machines show their full text only when the farmer is close, and the pond freezes in winter.
func _test_8d(b) -> void:
	Game.add_coins(Game.PIECES.pond.price)
	var c0 := Game.coins
	var spot := await _place_kind(b, "pond", Vector2i(12, 12))
	var ponds := _ponds()
	if ponds.is_empty():
		_log("8d FAIL: no pond placed")
		return
	var pp: Dictionary = ponds[0]
	var pn := _pond_node(pp)
	_log("8d pond at %s coins -%d done=%s ducks=%d thing=%s" % [spot, c0 - Game.coins, Game.piece_done(pp), pn.ducks_out() if pn else -1, main._thing_at(main.world.piece_center(pp))])
	# Bubbles over the machines from _test_machines (refresh them: jobs were collected).
	var bubble: WorldBubble = null
	for q in Game.layout.pieces:
		if Game.MACHINES.has(q.kind):
			q.job = {"in": {"preserves": "turnip", "mill": "wheat", "press": "milk"}[q.kind], "n": 2, "ready": Game.day + 1}
			main.world.refresh_pieces()
			await _frames(2)
			var node: Node3D = main.world._piece_nodes.get(int(q.id))
			bubble = node.find_child("Bubble", true, false) as WorldBubble if node else null
			if bubble:
				var pc: Vector3 = main.world.piece_center(q)
				main.player.global_position = pc + Vector3(6.0, 0.05, 0.0)
				await _frames(20)
				var far := bubble.detail_shown()
				main.player.global_position = pc + Vector3(1.4, 0.05, 0.6)
				await _frames(20)
				_log("8d bubble over %s: icon=%s far detail=%s near detail=%s old Label3D signs=%d" % [q.kind, bubble.icon_name, far, bubble.detail_shown(), node.find_children("*", "Label3D", false, false).size()])
				await _shot("m03_bubble_near")
			q.job = {}
			break
	main.world.refresh_pieces()
	if bubble == null:
		_log("8d bubble: no machine bubble found")
	# Winter: the pond freezes, the ducks go.
	var d0 := Game.day
	Game.day = Game.season_days * 3 + 1
	Game.day_started.emit(Game.day)
	await _frames(5)
	pn = _pond_node(_ponds()[0])
	_log("8d winter pond: frozen=%s ducks=%d" % [pn.is_frozen() if pn else false, pn.ducks_out() if pn else -1])
	Game.day = d0
	Game.day_started.emit(Game.day)
	await _frames(5)
