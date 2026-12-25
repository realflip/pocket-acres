extends Node3D
## Builds the farm scene and runs the moment-to-moment loop.
## Mouse: hover shows the action, click a tile = walk there and do it,
## Shift+drag = select a rectangle of tiles and work through them, right-click cancels
## (and with nothing to cancel, puts the tool in your hand away).
## Keyboard/controller: E acts on the tile in front of the farmer.

const FARM_SCENE := preload("res://assets/farm/farm.glb")
const PlayerScript := preload("res://scripts/player.gd")
const CameraScript := preload("res://scripts/camera_rig.gd")
const PlotScript := preload("res://scripts/farm_plot.gd")
const CursorScript := preload("res://scripts/tile_cursor.gd")
const HudScript := preload("res://scripts/hud.gd")
const TruckScript := preload("res://scripts/truck.gd")
const ShedPanelScript := preload("res://scripts/shed_panel.gd")
const VillagePanelScript := preload("res://scripts/village_panel.gd")
const HousePanelScript := preload("res://scripts/house_panel.gd")
const TractorScript := preload("res://scripts/tractor.gd")
const TractorPanelScript := preload("res://scripts/tractor_panel.gd")
const MachinePanelScript := preload("res://scripts/machine_panel.gd")
const KitchenPanelScript := preload("res://scripts/kitchen_panel.gd")
const JournalPanelScript := preload("res://scripts/journal_panel.gd")
const ConfirmPanelScript := preload("res://scripts/confirm_panel.gd")
var tractor_node: Node3D # the parked tractor (null while you ride it, or if you have none)
var ride_kind := "" # "tractor" or "horse" while you're riding
var _ride_horse := "" # the horse's animal id
const HomePanelScript := preload("res://scripts/animal_home_panel.gd")
const GranaryPanelScript := preload("res://scripts/granary_panel.gd")
const FirstAnimalsScript := preload("res://scripts/first_animals_panel.gd")
const TruckPanelScript := preload("res://scripts/truck_panel.gd")
const MarketPanelScript := preload("res://scripts/market_panel.gd")
const AnimalsScript := preload("res://scripts/animals.gd")
const HanaScript := preload("res://scripts/npc_hana.gd")
const DialogueScript := preload("res://scripts/dialogue_panel.gd")
const TitleScript := preload("res://scripts/title_screen.gd")
const WheelbarrowScript := preload("res://scripts/wheelbarrow.gd")
const TouchScript := preload("res://scripts/touch_controls.gd")
const TutorialScript := preload("res://scripts/tutorial.gd")
const SettingsPanelScript := preload("res://scripts/settings_panel.gd")
const WorldSeasonScript := preload("res://scripts/world_season.gd")
const AmbienceScript := preload("res://scripts/ambience.gd")
const PetScript := preload("res://scripts/pet.gd")
const CountrysideScript := preload("res://scripts/countryside_life.gd")
const BlankWorldScript := preload("res://scripts/blank_world.gd")
const BuildModeScript := preload("res://scripts/build_mode.gd")
const LONG_PRESS := 0.45 # seconds to hold a finger still to start a multi-select

const BACKDROP_COLOR := Color("f4e7cb")
const AMBIENT_COLOR := Color("fff1dc")
## Blender (x, y, z) -> Godot (x, z, -y). The farmhouse front steps.
const HOUSE_DOOR := Vector3(1.7, 0.0, -4.05)
const WAKE_POS := Vector3(1.6, 0.05, -2.95)
## The hand-built farm's door/wake spots; blank-canvas farms take them from the cabin.
var house_door := HOUSE_DOOR
var wake_pos := WAKE_POS
const SLEEP_RANGE := 0.9
const DOOR_CLICK_RANGE := 1.1
const REACH := 0.5 # keyboard: distance in front of the farmer
const WORK_RANGE := 0.75 # mouse jobs: how close the farmer must be to a tile
const GROUND_Y := 0.1

var player: CharacterBody3D
var camera: Camera3D
var plot: Node3D
var cursor: Node3D
var markers: Node3D
var hud: CanvasLayer
var truck: Node3D
var animals: Node3D # the first pen's animals (see herds)
## One Animals node per pen (the starter farm has one).
var herds: Array = []
var barrow: Node3D
var touch: CanvasLayer
var tutorial: Node
var season_fx: Node3D
var farm: Node3D
var world: Node3D # blank-canvas land (null on the hand-built farm)
var build: Node # Build mode (blank-canvas farms only)
var field_move_index := -1 # which field field_move belongs to
var field_move := Vector3.ZERO # set by Build mode when the field is dragged to a new spot
var _clock_before_pause := true
## Touch: a tap acts on release; holding still starts a drag-select.
var _touch_down := false
var _touch_t := 0.0
var _touch_start := Vector2.ZERO
var _touch_moved := false
var _touch_long := false
var hana: Node3D
var title_layer: CanvasLayer
var _title_t := 0.0
var sun: DirectionalLight3D
var ambience: Node3D
var pet: Node3D = null
var countryside: Node3D = null
var env: Environment

var _target := Vector2i(-1, -1) # keyboard target (in front of farmer)
var hover_tile := Vector2i(-1, -1) # mouse target
var _mouse_pos := Vector2(-1, -1)
var _mouse_ground := Vector3.INF
var _selecting := false
var _sel_a := Vector2i.ZERO
var _sel_b := Vector2i.ZERO
var _sleeping := false

## Job queue for mouse actions.
var job_queue: Array[Vector2i] = []
var job_item := ""
var _job_walk_tile := Vector2i(-99, -99)
var _job_cooldown := 0.0
var _going_to_bed := false
var _going_to_truck := false
const FishingScript := preload("res://scripts/fishing.gd")
var fishing: Node3D # build-8l
var _plant_at := Vector2i(-999, -999) # build-8l: a sapling on its way into the ground
var _on_trip := false
## Click-to-interact target for animals / trough / eggs / Hana: {"kind": .., "id": ..}
var _interact := {}
var _interact_tries := 0
var _swing_at := 0 # msec: next swing of the axe / pickaxe / shovel / scythe

var _marker_mesh: BoxMesh
var _marker_mat: StandardMaterial3D


func _ready() -> void:
	_build_environment()
	# Load first: the save says which kind of farm to build.
	if "--new-game" in OS.get_cmdline_user_args():
		Game.delete_save()
		Game.reset_all()
	var loaded := Game.has_save()
	var saved := Game.load_game() if loaded else {}
	if Game.is_blank() and Game.layout.is_empty():
		Game.layout = Game.new_layout()
	if Game.is_blank():
		world = BlankWorldScript.new()
		world.name = "Land"
		farm = world
		add_child(world)
	else:
		farm = FARM_SCENE.instantiate()
		add_child(farm)
		FarmLook.apply(farm) # textured grass, soil, wheat, roofs, siding
		FarmLook.new_trees(farm) # build-8d: our own trees, as on the blank farm
	_build_backdrop()

	plot = PlotScript.new()
	plot.name = "FarmPlot"
	add_child(plot)
	plot.harvested.connect(_on_harvested)
	if Game.is_blank():
		_configure_plot()
	if loaded:
		plot.from_dict(saved)
		if not plot.sent_back.is_empty(): # build-9c
			_sprinklers_back.call_deferred(plot.sent_back.duplicate())

	truck = TruckScript.new()
	truck.name = "Truck"
	add_child(truck)
	fishing = FishingScript.new()
	fishing.name = "Fishing"
	fishing.main = self
	add_child(fishing)
	Game.piles_changed.connect(_refresh_piles)
	Game.time_changed.connect(_on_stall_clock)
	_refresh_piles.call_deferred()
	truck.spot_ok = func(q: Vector3) -> bool: return not Game.is_blank() or world == null or world.walkable(q)
	refresh_tractor.call_deferred()

	cursor = CursorScript.new()
	cursor.name = "TileCursor"
	cursor.visible = false
	add_child(cursor)

	markers = Node3D.new()
	markers.name = "JobMarkers"
	add_child(markers)
	_marker_mesh = BoxMesh.new()
	_marker_mesh.size = Vector3(0.4, 0.01, 0.4)
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.albedo_color = Color(1.0, 0.84, 0.35, 0.55)

	player = PlayerScript.new()
	player.name = "Player"
	player.position = wake_pos
	add_child(player)
	player.manual_move.connect(cancel_jobs)

	camera = CameraScript.new()
	camera.name = "Camera"
	camera.target = player
	add_child(camera)
	camera.make_current()

	hud = HudScript.new()
	hud.name = "HUD"
	add_child(hud)
	hud.chore_clicked.connect(do_chore)
	hud.settings_pressed.connect(open_settings)
	_make_touch()
	Settings.changed.connect(func():
		if touch.enabled != Settings.touch_enabled():
			touch.queue_free()
			_make_touch())

	Game.sleep_requested.connect(func(passed_out): sleep(passed_out))
	hud.build_pressed.connect(func(): enter_build())
	hud.journal_pressed.connect(open_journal)

	_make_animals()
	barrow = WheelbarrowScript.new()
	barrow.name = "Wheelbarrow"
	barrow.player = player
	add_child(barrow)
	hana = HanaScript.new()
	hana.name = "Hana"
	add_child(hana)
	season_fx = WorldSeasonScript.new()
	season_fx.name = "SeasonFX"
	add_child(season_fx)
	season_fx.setup(farm, camera)
	ambience = AmbienceScript.new()
	ambience.name = "Ambience"
	add_child(ambience)
	ambience.setup(self)
	_make_pet()
	Game.pet_changed.connect(_make_pet)
	if world:
		countryside = CountrysideScript.new()
		countryside.name = "CountrysideLife"
		add_child(countryside)
		countryside.setup(self)
	if world:
		world.props_added.connect(func(): season_fx.adopt(world))
	tutorial = TutorialScript.new()
	tutorial.name = "Tutorial"
	tutorial.main = self
	add_child(tutorial)
	if Game.is_blank():
		build = BuildModeScript.new()
		build.name = "BuildMode"
		build.main = self
		build.world = world
		add_child(build)
		build.finished.connect(_on_build_finished)
		apply_layout()
		player.position = wake_pos
		hud.show_build_button(true)

	if Game.skip_title:
		Game.skip_title = false
		_start_playing(loaded)
	else:
		_show_title(loaded)


# ---------- title screen ----------
func _make_touch() -> void:
	touch = TouchScript.new()
	touch.name = "TouchControls"
	touch.main = self
	add_child(touch)


func _show_title(loaded: bool) -> void:
	Game.clock_running = false
	player.input_enabled = false
	hud.visible = false
	camera.target = null
	camera.zoom = 15.0
	title_layer = CanvasLayer.new()
	title_layer.layer = 30
	add_child(title_layer)
	var t := TitleScript.new()
	t.continue_pressed.connect(func(): _start_playing(loaded))
	t.load_pressed.connect(func(slot: String, which: String):
		Game.use_slot(slot, which)
		Game.skip_title = true
		get_tree().reload_current_scene())
	t.new_game_pressed.connect(new_game)
	t.settings_pressed.connect(func():
		var p := SettingsPanelScript.new()
		p.in_game = false
		p.closed.connect(p.queue_free)
		title_layer.add_child(p))
	title_layer.add_child(t)


func _start_playing(loaded: bool) -> void:
	if title_layer:
		title_layer.queue_free()
		title_layer = null
	hud.visible = true
	camera.target = player
	camera.zoom = 7.5
	player.input_enabled = true
	Game.clock_running = true
	Sfx.sync()
	if Game.is_blank() and not Game.layout.get("setup_done", false):
		camera.zoom = 10.5
		Game.toast.emit("Welcome to your land! Lay out your farm: cabin, road and a first field.", "build")
		build.enter(true)
		return
	if Game.tutorial_step >= 0:
		tutorial.start()
		return
	if loaded:
		Game.toast.emit("Welcome back! Day %d" % Game.day, "sun")
	else:
		Game.toast.emit("Good morning! %s the field to farm." % click_word(), "sun")
	if touch.enabled:
		Game.toast.emit("Tip: long-press + drag to work many tiles at once", "hoe")


# ---------- debug (editor / debug builds only) ----------
## F9: jump to the last day of this season and sleep, so the real season change runs
## (withering, new seeds, new look).
func debug_next_season() -> void:
	if _sleeping or _on_trip or hud.is_modal_open():
		return
	Game.day += Game.season_days - Game.day_of_season()
	Game.time_changed.emit(Game.day, Game.minutes)
	Game.toast.emit("Debug: skipping to %s" % Game.SEASONS[(Game.season_index() + 1) % 4], "moon")
	sleep(false)


# ---------- build-8x: testing tools (debug builds only, F8 or the pause menu) ----------
## Marlon: coins, materials, seeds, produce, energy, time, weather, upgrades and friendship on
## demand, to playtest any part of the game without earning it first.
var debug_buttons := {}


func open_debug_tools() -> void:
	if not OS.is_debug_build() or _sleeping or _on_trip or hud.is_modal_open() or title_layer:
		return
	var parts := UiKit.modal("Testing tools", 980)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	debug_buttons.clear()
	var note := UiKit.label("Debug builds only. Each button applies right away.", 16, UiKit.MUTED)
	body.add_child(note)
	var rows := [
		["Money", [["+1,000", func(): Game.add_coins(1000)], ["+10,000", func(): Game.add_coins(10000)], ["+100,000", func(): Game.add_coins(100000)]]],
		["Materials", [["+50 of each", func(): _dbg_items(Game.MATERIALS, 50)], ["+200 of each", func(): _dbg_items(Game.MATERIALS, 200)]]],
		["Seeds", [["+20 of every seed", func(): _dbg_items(Game.SEEDS, 20)]]],
		["Produce", [["+10 crops (basket)", func(): _dbg_items(Game.CROP_ITEMS, 10)], ["+10 crops (truck)", func(): _dbg_truck(Game.CROP_ITEMS, 10)],
			["+5 eggs, milk, flour, cheese", func(): _dbg_items(["egg", "milk", "flour", "cheese", "butter", "oil", "honey", "apple"].filter(func(i): return Game.ITEMS.has(i)), 5)],
			["+3 of each fish", func(): _dbg_items(Game.FISH.keys(), 3)]]],
		["Energy / time", [["Full energy", func():
			Game.energy = Game.max_energy()
			Game.energy_changed.emit(Game.energy, Game.max_energy())], ["+2 hours", func(): Game.advance_minutes(120)],
			["Next day", func():
				close_panels()
				sleep(false)], ["Next season", func():
				close_panels()
				debug_next_season()]] + ([["Next market day", func():
				close_panels()
				var k := Game.days_to_market()
				if k == 0:
					k = Game.MARKET_EVERY
				Game.day += k - 1
				sleep(false)]] if Game.dlc else [])],
		["Weather", [["Sunny", func(): _dbg_weather("sunny")], ["Rain", func(): _dbg_weather("rain")], ["Storm", func(): _dbg_weather("storm")], ["Snow", func(): _dbg_weather("snow")]]],
		["Upgrades", [["All tools iron", func():
			for t in Game.TOOL_UPGRADES:
				Game.tools_up[t] = Game.TOOL_UPGRADES[t].size()
			Game.hotbar_changed.emit(Game.selected_slot)], ["House +1 level", func(): _dbg_house()]]
			+ ([["Best market stall", func(): Game.market.level = Game.MARKET_LEVELS.size() - 1], ["Market reputation 100", func(): Game.market.rep = 100.0]] if Game.dlc else [])],
		["Friends", [["Pet 10 hearts", func():
			Game.pet["pts"] = Game.PET_LOVE_MAX * Game.PET_PTS
			Game.pet["love"] = Game.PET_LOVE_MAX], ["Neighbours 10 hearts", func():
			for id in Game.VILLAGERS:
				Game.villager(id).pts = 10 * Game.HEART_PTS]]],
	]
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	body.add_child(UiKit.scroll_fit(list, 330))
	_dbg_picker(list)
	for r in rows:
		var h := HFlowContainer.new()
		h.add_theme_constant_override("h_separation", 8)
		h.add_theme_constant_override("v_separation", 6)
		h.custom_minimum_size.x = 920
		list.add_child(h)
		var l := UiKit.label(str(r[0]) + ":", 18, UiKit.DARK)
		l.custom_minimum_size.x = 130
		h.add_child(l)
		for b in r[1]:
			var btn := UiKit.button(str(b[0]), "tan", 16)
			var f: Callable = b[1]
			var nm: String = b[0]
			btn.pressed.connect(func():
				f.call()
				Sfx.play("select", -6.0)
				Game.toast.emit("Testing: " + nm, "check")
				save_game())
			h.add_child(btn)
			debug_buttons[str(r[0]) + ":" + nm] = btn
	var close := UiKit.button("Close", "green", 20)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(close_panels)
	body.add_child(close)
	hud.open_modal(root)
	player.input_enabled = false


## build-8z (Marlon): pick exactly what to add: choose an amount, then click the things you want.
const DBG_PICK := ["lumber", "stone", "glass", "planks", "cloth", "fertilizer", "fuel", "hay", "sapling", "sprinkler", "sprinkler_q"]
var dbg_amount := 10
func _dbg_picker(list: VBoxContainer) -> void:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 8)
	h.add_theme_constant_override("v_separation", 6)
	h.custom_minimum_size.x = 920
	list.add_child(h)
	var l := UiKit.label("Pick items:", 18, UiKit.DARK)
	l.custom_minimum_size.x = 130
	h.add_child(l)
	var amounts := {}
	var paint := func():
		for a in amounts:
			(amounts[a] as Button).modulate = Color.WHITE if a == dbg_amount else Color(1, 1, 1, 0.55)
	for a in [1, 10, 50, 200]:
		var b := UiKit.button("×%d" % a, "gold", 16)
		b.pressed.connect(func():
			dbg_amount = a
			paint.call())
		h.add_child(b)
		amounts[a] = b
		debug_buttons["amount:%d" % a] = b
	paint.call()
	for id in DBG_PICK:
		if not Game.ITEMS.has(id):
			continue
		var b := UiKit.button(Game.item_name(id), "tan", 16, id)
		b.pressed.connect(func():
			_dbg_items([id], dbg_amount)
			Game.toast.emit("Testing: +%d %s (you have %d)" % [dbg_amount, Game.item_name(id), Game.count(id)], id)
			save_game())
		h.add_child(b)
		debug_buttons["add:" + id] = b


func _dbg_items(ids: Array, n: int) -> void:
	for id in ids:
		if Game.ITEMS.has(id):
			Game.add_item(id, n)
	Game.hotbar_changed.emit(Game.selected_slot)


func _dbg_truck(ids: Array, n: int) -> void:
	for id in ids:
		if Game.ITEMS.has(id):
			Game.cargo[id] = Game.cargo_count(id) + n
	Game.cargo_changed.emit()


func _dbg_weather(w: String) -> void:
	Game.weather = w
	Game.weather_changed.emit(w)
	_update_wear()


func _dbg_house() -> void:
	if Game.layout.get("house", {}).is_empty() or world == null:
		return
	Game.layout.house["level"] = mini(3, int(Game.layout.house.get("level", 1)) + 1)
	Game.layout.house.erase("up")
	world.refresh_house()


## F10: cycle today's weather.
func debug_next_weather() -> void:
	var order := ["sunny", "cloudy", "rain", "storm", "snow"]
	Game.weather = order[(order.find(Game.weather) + 1) % order.size()]
	Game.weather_changed.emit(Game.weather)
	Game.toast.emit("Debug: weather is now %s" % Game.WEATHER_NAMES[Game.weather], Game.weather)


# ---------- blank-canvas layout ----------
func enter_build() -> void:
	if not build or build.active or title_layer or _sleeping or _on_trip or hud.is_modal_open():
		return
	build.enter(false)


func _on_build_finished() -> void:
	apply_layout()
	save_game()
	if Game.tutorial_step >= 0 and not tutorial.is_active():
		tutorial.start()


## Something in the layout changed (called by Build mode). Returns crops lost to a field resize.
func layout_changed() -> int:
	if world:
		world.purge_weeds()
		world.assign_pens()
	var lost := apply_layout()
	_sync_animals()
	save_game()
	return lost


var _animal_sig := ""


func _make_animals() -> void:
	herds = []
	if Game.is_blank():
		world.assign_pens()
		for q in Game.pens():
			var h := AnimalsScript.new()
			h.name = "Animals%d" % int(q.id)
			h.configure(world.pen_spec(q))
			h.player = player
			add_child(h)
			herds.append(h)
		_animal_sig = _pen_signature()
	if herds.is_empty():
		var h := AnimalsScript.new()
		h.name = "Animals"
		if Game.is_blank():
			h.pen_key = "none"
		h.player = player
		add_child(h)
		herds.append(h)
	animals = herds[0]


func _pen_signature() -> String:
	return JSON.stringify([Game.pens(), Game.layout.get("pieces", []), Game.layout.get("house", {})])


var _birth_rng := RandomNumberGenerator.new()


## Your dog or cat (Game.pet; "none" for no pet).
func _make_pet() -> void:
	if pet:
		pet.queue_free()
		pet = null
	var k := str(Game.pet.get("kind", "none"))
	if k == "none":
		return
	pet = PetScript.new()
	pet.name = "Pet"
	add_child(pet)
	pet.setup(self, k)


## Rebuild every pen's animals (new arrivals, babies).
func rebuild_herds() -> void:
	for old in herds:
		remove_child(old)
		old.queue_free()
	_make_animals()


## The Animals node an animal lives in (the first one if it isn't anywhere).
func herd_of(animal_id: String) -> Node3D:
	for h in herds:
		if h.critters.has(animal_id):
			return h
	return animals


## The Animals node of a pen (by Game.pen_state key).
func herd_by_key(key: String) -> Node3D:
	for h in herds:
		if h.pen_key == key:
			return h
	return animals


func refresh_herds() -> void:
	for h in herds:
		h.refresh()


func _herd_animal_at(p: Vector3) -> String:
	for h in herds:
		var a: String = h.animal_at(p)
		if a != "" and Game.animals[a].has("out") and _work_at(p):
			continue # build-9g: a horse left standing on a field: the tool's click goes to the tile
		if a != "":
			return a
	return ""


## Blank farm: after the pen, coop or barn change, update who lives here and rebuild the
## animals in their new spots (keeping their hearts and today's state).
func _sync_animals() -> void:
	if not Game.is_blank() or _pen_signature() == _animal_sig:
		return
	var before := Game.animals.size()
	Game.sync_blank_animals()
	for old in herds:
		remove_child(old)
		old.queue_free()
	_make_animals()
	if Game.animals.size() > before:
		Game.toast.emit("New arrivals! %d animal%s on the farm now." % [Game.animals.size(), "" if Game.animals.size() == 1 else "s"], "chicken")


func _configure_plot() -> int:
	# The greenhouse's beds are part of the plot too (they keep their crops if it moves).
	var gh: Dictionary = Game.raised_piece("greenhouse") if Game.is_blank() else {}
	if gh.is_empty():
		plot.set_greenhouse(Vector3.ZERO, 0, 0)
	else:
		plot.set_greenhouse(world.piece_center(gh) + Vector3(-1.5, 0.1, -1.5), 6, 6)
	var list: Array = []
	for f in Game.fields():
		list.append({"origin": world.field_origin(f), "cols": int(f.w) * 2, "rows": int(f.h) * 2, "kind": Game.field_kind(f)})
	var mv := field_move
	var mi := field_move_index
	field_move = Vector3.ZERO
	field_move_index = -1
	return plot.configure_fields(list, mv, mi)


## Land bought with its crop (build 7j): fill field k with the crop, tilled. In summer it's
## half grown, in autumn ripe. Returns how many crop tiles were planted.
func plant_bought_crop(k: int, crop: String) -> int:
	var n := 0
	var age: int = Game.crop_days(crop) if Game.season() == "autumn" else Game.crop_days(crop) / 2
	for t in plot.tiles:
		if plot.field_of(t) != k:
			continue
		var d: Dictionary = plot.tiles[t]
		d.tilled = true
		d.watered = Game.is_wet()
		d.crop = crop
		d.age = age
		d["dry"] = 0
		plot._refresh(t)
		n += 1
	save_game()
	return n


## Push Game.layout into everything that depends on it: field, door, truck, Hana, camera.
func apply_layout() -> int:
	if not Game.is_blank():
		return 0
	var lost := _configure_plot()
	house_door = world.door_point()
	wake_pos = world.wake_point()
	var entry: Vector3 = Game.layout_entry_point()
	truck.set_layout(world.truck_path(), entry + Vector3(0, 0.04, 0), Vector3(0, 0, 1))
	if world.pen_node: # the pen gate keeps clear of the parked truck
		world.refresh_pen()
	# The parked truck is in the way: walk around it.
	_update_truck_blocker()
	# Hana waits outside the gate, beside your mailbox (she doesn't come onto the farm).
	var spot: Vector3 = Game.tile_world(Game.LANE_X, Game.GATE.y + 1) + Vector3(-0.44, 0, -0.18)
	spot.y = 0.0
	hana.spot = spot
	hana.position = spot
	hana.look_toward(spot + Vector3(0.7, 0, 1.0)) # half toward the lane, half toward you
	# You talk to her over the fence, from just inside it.
	hana.talk_spot = Vector3.INF
	var occ: Dictionary = world.occupancy()
	for c in [Vector2i(Game.LANE_X - 1, Game.GATE.y), Vector2i(Game.LANE_X + 1, Game.GATE.y), Vector2i(Game.LANE_X - 1, Game.GATE.y - 1), Game.GATE]:
		if Game.owned(c) and not occ.has(c):
			hana.talk_spot = Game.tile_world(c.x, c.y) + Vector3(0, 0, 0.25)
			break
	# build-8m: the camera follows you out into the countryside (to the lane pond) too.
	var half := Game.LAND_SIZE * 0.5 + 3.0
	camera.bounds = Rect2(-half, -half, half * 2.0, half * 2.0)
	return lost


# ---------- settings / pause ----------
func _on_pause_key() -> void:
	if hud.is_modal_open():
		var m: Control = hud.modal
		if m is SettingsPanelScript or m.has_meta("replay_dialog"):
			close_settings()
		elif m.has_signal("closed"):
			m.closed.emit()
		return
	open_settings()


func open_settings() -> void:
	if title_layer or _sleeping or (_on_trip and interior == null) or hud.is_modal_open():
		return
	cancel_jobs()
	_clock_before_pause = Game.clock_running
	Game.clock_running = false
	var p := SettingsPanelScript.new()
	p.closed.connect(close_settings)
	p.replay_tutorial.connect(_ask_replay_tutorial)
	p.debug_next_season.connect(func():
		close_settings()
		debug_next_season())
	p.debug_tools.connect(func():
		close_settings()
		open_debug_tools())
	p.quit_to_title.connect(func():
		save_game(true)
		get_tree().reload_current_scene())
	p.save_requested.connect(func():
		save_game(true)
		Sfx.play("select", -4.0)
		Game.toast.emit("Game saved (%s)" % Game.date_text(), "check"))
	p.quit_no_save.connect(func():
		Game.drop_autosave()
		get_tree().reload_current_scene())
	p.save_as_requested.connect(func(nm: String):
		Game.new_slot(nm)
		save_game(true)
		Sfx.play("select", -4.0)
		Game.toast.emit("Saved as \"%s\". You're playing that save now" % Game.slot_name, "check"))
	hud.open_modal(p)
	player.input_enabled = false


## Replay on this farm (tips only), or start a brand-new farm with the tutorial.
func _ask_replay_tutorial() -> void:
	var parts := UiKit.modal("Replay tutorial", 640)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	var l := UiKit.label("Hana can walk you through the basics again on this farm (your crops and progress stay as they are), or you can start a brand-new farm from day 1 with the tutorial.", 22, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 580
	body.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var tips := UiKit.button("Tips on this farm", "green", 22)
	tips.pressed.connect(func():
		close_settings()
		tutorial.restart())
	row.add_child(tips)
	var fresh := UiKit.button("New farm", "tan", 22)
	fresh.pressed.connect(func():
		if fresh.text == "New farm":
			fresh.text = "Erase this farm?"
			return
		new_game(Game.farm_mode))
	row.add_child(fresh)
	var cancel := UiKit.button("Back", "tan", 22)
	cancel.pressed.connect(open_settings_again)
	row.add_child(cancel)
	hud.open_modal(root)
	root.set_meta("replay_dialog", true)


func open_settings_again() -> void:
	hud.close_modal()
	Game.clock_running = _clock_before_pause
	player.input_enabled = true
	open_settings()


func close_settings() -> void:
	close_panels()
	Game.clock_running = _clock_before_pause


func new_game(mode: String = "blank") -> void:
	# build-8k: a new farm gets its own save slot; your other saves stay.
	Game.new_slot(Game.next_farm_name if Game.next_farm_name != "" else Game.free_farm_name())
	Game.next_farm_name = ""
	Game.reset_all(mode)
	Game.skip_title = true
	get_tree().reload_current_scene()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _on_trip and not _sleeping:
		save_game()


## build-8p: manual = true only for Save game / Save as… / Save & quit; the rest is autosave.
func save_game(manual := false) -> void:
	Game.save_game(plot.to_dict(), manual)


func _process(delta: float) -> void:
	_fit_haze()
	_update_lighting()
	if title_layer:
		_title_t += delta
		camera._focus = Vector3(sin(_title_t * 0.15) * 2.5, 0.5, cos(_title_t * 0.15) * 2.0)
		return
	if _sleeping or _on_trip:
		return
	if Engine.get_process_frames() % 45 == 0:
		_update_wear()
	# build-8y: a hammer in hand while building or upgrading.
	var want_hammer: bool = _hammering or (build != null and build.active)
	if player and want_hammer != _hammer_shown:
		_hammer_shown = want_hammer
		player.force_tool = "hammer" if want_hammer else ""
	_check_piles(delta)
	if world:
		_update_horses(delta)
		var who: Array = [player.global_position] if player.visible else []
		for hid in _away:
			if herd_of(hid).critters.has(hid):
				who.append(herd_of(hid).position_of(hid))
		world.update_gates(who, delta)
		_horse_button()
	if build and build.active:
		cursor.visible = false
		return
	if hud.is_modal_open():
		cursor.visible = false
		hud.set_prompt("")
		return
	_update_mouse_ground()
	_process_touch_hold(delta)
	_process_jobs(delta)
	if player.ride and ride_kind == "tractor":
		_tractor_work()
	_greenhouse_see_through()
	_xray_buildings(delta)
	_update_target()


# ---------- input ----------
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		if _touch_down and not _touch_long and event.position.distance_to(_touch_start) > 24.0:
			_touch_moved = true
		if _selecting:
			_update_mouse_ground()
			if _mouse_ground != Vector3.INF:
				_sel_b = plot.world_to_tile_raw(_mouse_ground, _sel_a)
			_refresh_markers()


func _unhandled_input(event: InputEvent) -> void:
	if build and build.active and not title_layer:
		if not hud.is_modal_open():
			build.handle_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_J \
			and not title_layer and not _sleeping and not _on_trip and not hud.is_modal_open():
		open_journal()
		return
	if build and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B \
			and not title_layer and not _sleeping and not _on_trip and not hud.is_modal_open():
		enter_build()
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and not title_layer:
		if event.keycode == KEY_F9:
			debug_next_season()
			return
		if event.keycode == KEY_F8:
			open_debug_tools()
			return
		if event.keycode == KEY_F10:
			debug_next_weather()
			return
	if event.is_action_pressed("pause") and not title_layer and not _sleeping and not _on_trip:
		_on_pause_key()
		return
	if title_layer or _sleeping or _on_trip or hud.is_modal_open():
		return
	# build-8l: while a line is in the water, clicks (and the use key) go to the fishing.
	if fishing and fishing.busy() and fishing.state != "walk":
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			fishing.on_press(event.pressed)
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			fishing.cancel()
			return
		if event.is_action("use"):
			fishing.on_press(event.is_pressed())
			return
	if event is InputEventMouseButton:
		_mouse_pos = event.position
		_update_mouse_ground()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.device == -1: # a finger (mouse emulated from touch)
				_on_touch_button(event.pressed)
				return
			if event.pressed:
				_on_left_press(event.shift_pressed)
			elif _selecting:
				_on_select_release()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			# Right-click stops what you're doing; if you weren't doing anything, it puts the tool away.
			var busy: bool = _selecting or not job_queue.is_empty() or not _interact.is_empty() or _going_to_bed or _going_to_truck
			cancel_jobs()
			_selecting = false
			_refresh_markers()
			if not busy:
				Game.put_away()
			return
		if event.pressed and (event.shift_pressed or event.ctrl_pressed):
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				Game.select_slot(Game.selected_slot + 1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				Game.select_slot(Game.selected_slot - 1)
		return
	if event.is_action_pressed("use"):
		use_pressed()
	elif event.is_action_pressed("barrow"):
		if Game.barrow.held or barrow.near(player.global_position):
			_do_interact({"kind": "barrow", "id": ""})
	elif event.is_action_pressed("tool_next"):
		Game.select_slot(Game.selected_slot + 1)
	elif event.is_action_pressed("tool_prev"):
		Game.select_slot(Game.selected_slot - 1)
	else:
		for i in Game.hotbar().size():
			if InputMap.has_action("slot_%d" % (i + 1)) and event.is_action_pressed("slot_%d" % (i + 1)):
				Game.toggle_slot(i, true)


func _on_left_press(shift: bool) -> void:
	camera.release()
	if _mouse_ground == Vector3.INF:
		return
	# build-8l: the rod casts into water; a sapling goes into open ground.
	if Game.selected_item() == "rod" and not player.ride:
		var w: Dictionary = fishing.water_at(_mouse_ground)
		if not w.is_empty():
			cancel_jobs()
			fishing.start(w)
			return
	if Game.selected_item() == "sapling" and world and not player.ride and _thing_at(_mouse_ground).is_empty() \
			and not plot.has_tile(plot.world_to_tile_raw(_mouse_ground)):
		_start_planting(Game.world_tile(_mouse_ground))
		return
	var raw: Vector2i = plot.world_to_tile_raw(_mouse_ground)
	if shift:
		_selecting = true
		_sel_a = raw
		_sel_b = raw
		_refresh_markers()
		return
	if player.ride:
		cancel_jobs()
		# build-9g: a closed gate can be changed from the saddle too.
		var rg: int = world.gate_at(_mouse_ground) if world else -1
		if rg >= 0 and Game.gate_mode(Game.pen_by_id(rg)) == "closed":
			toggle_gate(rg)
			return
		go_to(_mouse_ground, 0.15)
		return
	var thing := _thing_at(_mouse_ground)
	if not thing.is_empty():
		cancel_jobs()
		_begin_interact(thing)
	elif plot.has_tile(raw):
		start_jobs([raw] as Array[Vector2i], Game.selected_item())
	elif truck.hit(_mouse_ground):
		cancel_jobs()
		if truck.near(player.global_position):
			open_truck()
		else:
			_going_to_truck = true
			go_to(_truck_spot(), 0.3)
	elif _flat(_mouse_ground - house_door) < DOOR_CLICK_RANGE:
		cancel_jobs()
		_going_to_bed = true
		go_to(house_door, SLEEP_RANGE * 0.6)
	else:
		# Plain click on the ground: walk there.
		cancel_jobs()
		go_to(_mouse_ground, 0.15)


# ---------- touch ----------
func _on_touch_button(pressed: bool) -> void:
	if pressed:
		_touch_down = true
		_touch_t = 0.0
		_touch_start = _mouse_pos
		_touch_moved = false
		_touch_long = false
		return
	if not _touch_down:
		return
	_touch_down = false
	if _touch_long and _selecting:
		_on_select_release()
	elif not _touch_moved and not _touch_long:
		_on_left_press(false) # a tap = a click
	_touch_long = false


func _process_touch_hold(delta: float) -> void:
	if not _touch_down or _touch_moved or _touch_long:
		return
	_touch_t += delta
	if _touch_t >= LONG_PRESS and _mouse_ground != Vector3.INF:
		_touch_long = true
		camera.release()
		_selecting = true
		_sel_a = plot.world_to_tile_raw(_mouse_ground)
		_sel_b = _sel_a
		_refresh_markers()
		Input.vibrate_handheld(25)


## Two fingers down (pinch): forget the pending tap / selection.
func cancel_touch() -> void:
	_touch_down = false
	_touch_long = false
	if _selecting:
		_selecting = false
		_refresh_markers()


func click_word() -> String:
	return "Tap" if touch and touch.enabled else "Click"


## build-8z (Marlon): what a drag selection does on tile t. A harvest drag leaves the sprinklers
## standing; to take one up, click it by itself with the sickle.
func _sel_action(t: Vector2i, item: String) -> String:
	var act: String = plot.action_for(t, item)
	return "" if act == "pickup" and _sel_a != _sel_b else act


func _on_select_release() -> void:
	_selecting = false
	var item := Game.selected_item()
	var tiles: Array[Vector2i] = []
	for t in plot.tiles_in_rect(_sel_a, _sel_b):
		if _sel_action(t, item) != "":
			tiles.append(t)
	if tiles.is_empty():
		var why := ""
		for t in plot.tiles_in_rect(_sel_a, _sel_b):
			why = plot.plant_refusal(t, item)
			if why != "":
				break
		# A single crop tile: say what's going on with it (dead, not ripe yet...).
		if why == "" and _sel_a == _sel_b:
			why = crop_status(_sel_a)
		# build-8q: a sickle on growing crops (none ripe) offers to harvest them early.
		if item == "sickle":
			var early: Array[Vector2i] = []
			for t in plot.tiles_in_rect(_sel_a, _sel_b):
				if plot.early_ok(t):
					early.append(t)
			if not early.is_empty():
				ask_early(early)
				return
		Game.toast.emit(why if why != "" else "Nothing to do there with the " + Game.item_name(item), item)
	# build-8q: seeds that can't ripen before their season ends: ask first (once per crop a day).
	if not tiles.is_empty() and late_tiles(tiles, item) > 0 and Game.late_ok.get(Game.ITEMS[item].plants, -1) != Game.day:
		ask_late(tiles, item)
		return
	start_jobs(tiles, item)


func use_pressed() -> void:
	if _on_trip: # build-8u: inside the house or away at the market
		return
	var here: Vector3 = player.global_position
	if player.ride:
		hop_off()
		return
	var sel := Game.selected_item()
	if Game.MEALS.has(sel):
		var got := Game.eat(sel)
		if got > 0:
			player.do_action(Vector3.INF, "reach")
			Sfx.play("pickup", -2.0)
			Vfx.float_text(self, player.global_position + Vector3(0, 1.4, 0), "+%d energy" % got)
		else:
			Game.toast.emit("You're full of energy already", sel)
		return
	if hana.near(here):
		_begin_interact({"kind": "hana", "id": ""})
		return
	var a: String = _herd_animal_at(player.facing_point(0.6))
	if a != "":
		_begin_interact({"kind": "animal", "id": a})
		return
	for h in herds:
		if h.active and _flat(here - h.TROUGH_STAND) < 0.8:
			_begin_interact({"kind": "water", "id": "", "pen": h.pen_key})
			return
		if h.active and _flat(here - h.FEEDER_STAND) < 0.8:
			_begin_interact({"kind": "feeder", "id": "", "pen": h.pen_key})
			return
		if h.active and int(Game.pen(h.pen_key).eggs) > 0 and _flat(here - h.COOP_EGGS) < 1.0:
			_begin_interact({"kind": "eggs", "id": "", "pen": h.pen_key})
			return
	if world:
		var pr: Dictionary = world.prop_at(Game.world_tile(player.facing_point(0.7)))
		if pr.is_empty():
			pr = world.prop_at(Game.world_tile(here))
		if not pr.is_empty() and Game.CLEARING.has(pr.kind) and Game.selected_item() in Game.CLEAR_TOOLS:
			_begin_interact({"kind": "prop", "id": pr.id})
			return
	if truck.near(here):
		open_truck()
		return
	if _near_door():
		enter_house() # build-8u: the door takes you inside (the bed is in there)
		return
	if not plot.has_tile(_target):
		var gk: int = world.gate_at(player.facing_point(0.5)) if world else -1
		if gk < 0 and world:
			gk = world.gate_at(here)
		if gk >= 0:
			toggle_gate(gk)
		return
	var item := Game.selected_item()
	var tgt := _target
	if plot.action_for(tgt, item) == "plant" and late_tiles([tgt], item) > 0 and Game.late_ok.get(Game.ITEMS[item].plants, -1) != Game.day:
		ask_late([tgt], item)
		return
	plot.fx_delay = player.impact_of(_tile_motion(plot.action_for(tgt, item), item))
	var done: String = plot.use_item(tgt, item)
	if done == "" and plot.plant_refusal(tgt, item) != "":
		Game.toast.emit(plot.plant_refusal(tgt, item), item)
	if done != "":
		var at: float = player.do_action(plot.tile_center(tgt), _tile_motion(done, item))
		_at_impact(at, func(): _tile_fx(tgt, done))
		_copper_row(tgt, item, done, _row_dir(tgt))
	plot.fx_delay = 0.0


# ---------- job queue ----------
func start_jobs(tiles: Array[Vector2i], item: String) -> void:
	cancel_jobs()
	job_item = item
	# build-8k: a ripe crop clicked without the sickle says how to pick it.
	if tiles.size() == 1 and item != "sickle" and plot.is_ripe(tiles[0]) and plot.action_for(tiles[0], item) == "":
		Game.toast.emit("Ripe! Pick the sickle (%s) to harvest it" % _slot_key("sickle"), "sickle")
	# Greedy nearest-first ordering from where the farmer stands.
	var pos: Vector3 = player.global_position
	var left := tiles.duplicate()
	while not left.is_empty():
		var best := 0
		var best_d := INF
		for i in left.size():
			var d := _flat(plot.tile_center(left[i]) - pos)
			if d < best_d:
				best_d = d
				best = i
		var t: Vector2i = left[best]
		left.remove_at(best)
		job_queue.append(t)
		pos = plot.tile_center(t)
	_refresh_markers()


func cancel_jobs() -> void:
	plot.allow_early = false
	_job_early = false
	if fishing and fishing.busy():
		fishing.cancel(false)
	_plant_at = Vector2i(-999, -999)
	if job_queue.is_empty() and not _going_to_bed and not _going_to_truck and _interact.is_empty():
		return
	_interact = {}
	job_queue.clear()
	_going_to_bed = false
	_going_to_truck = false
	_job_walk_tile = Vector2i(-99, -99)
	player.stop_walking()
	_refresh_markers()


func _process_jobs(delta: float) -> void:
	if _plant_at != Vector2i(-999, -999):
		_process_planting()
		return
	if not _interact.is_empty():
		_process_interact()
		return
	if _going_to_truck:
		if truck.near(player.global_position):
			_going_to_truck = false
			player.stop_walking()
			open_truck()
		elif not player.is_auto_walking():
			_going_to_truck = false
		return
	if _going_to_bed:
		if _near_door():
			_going_to_bed = false
			player.stop_walking()
			enter_house()
		elif not player.is_auto_walking():
			_going_to_bed = false
		return
	if _job_cooldown > 0.0:
		_job_cooldown -= delta
		return
	if job_queue.is_empty():
		if _job_early:
			_job_early = false
			plot.allow_early = false
		return
	var t: Vector2i = job_queue[0]
	if plot.action_for(t, job_item) == "":
		job_queue.pop_front()
		_refresh_markers()
		if Game.ITEMS.get(job_item, {}).has("plants") and Game.count(job_item) == 0:
			Game.toast.emit("Out of " + Game.item_name(job_item), job_item)
			cancel_jobs()
		return
	var c: Vector3 = plot.tile_center(t)
	if player.flat_dist(c) > WORK_RANGE:
		if _job_walk_tile != t:
			_job_walk_tile = t
			go_to(c, WORK_RANGE - 0.15)
		elif not player.is_auto_walking():
			Game.toast.emit("Can't reach that spot", "")
			cancel_jobs()
		return
	player.stop_walking()
	plot.fx_delay = player.impact_of(_tile_motion(plot.action_for(t, job_item), job_item))
	var done: String = plot.use_item(t, job_item)
	if done == "":
		plot.fx_delay = 0.0
		cancel_jobs() # e.g. out of energy
		return
	var at: float = player.do_action(c, _tile_motion(done, job_item))
	_at_impact(at, func(): _tile_fx(t, done))
	job_queue.pop_front()
	# Copper tools: along the selection if the next job is next door, else straight ahead.
	var rd := _row_dir(t)
	if not job_queue.is_empty():
		var nd: Vector2i = job_queue[0] - t
		if absi(nd.x) + absi(nd.y) == 1:
			rd = nd
	_copper_row(t, job_item, done, rd)
	plot.fx_delay = 0.0
	_job_walk_tile = Vector2i(-99, -99)
	# By hand, a big field is slow going. The next tile waits for this motion to finish.
	_job_cooldown = maxf(Game.BIG_HAND_PAUSE if plot.kind_at(t) == "big" else 0.3, player.action_left())
	_refresh_markers()


## Sound + particles for a finished tile action.
func _tile_fx(t: Vector2i, act: String) -> void:
	var c: Vector3 = plot.tile_center(t)
	match act:
		"till":
			Sfx.play("till")
			Vfx.dust(self, c, 12)
		"water":
			Sfx.play("water", -2.0)
			Vfx.splash(self, c)
		"plant":
			Sfx.play("plant")
			Vfx.leaves(self, c)
		"clear":
			Sfx.play("plant", -4.0, 0.15)
			Vfx.dust(self, c, 6, Color("8fae5a"))
		"harvest":
			Sfx.play("harvest", -2.0)
			Vfx.sparkle(self, c)
		"feed":
			Sfx.play("plant", -8.0, 0.2, 60)
			Vfx.dust(self, c, 6, Color("efe8d2"))
		"place", "pickup":
			Sfx.play("plant", -4.0, 0.15)
			Vfx.dust(self, c, 8, Color("9aa3ad"))


## build-7n: the motion a tile action plays.
func _tile_motion(act: String, item: String) -> String:
	match act:
		"till":
			return "hoe"
		"water":
			return "can"
		"plant":
			return "seeds"
		"harvest":
			return "harvest"
		"clear":
			return "shovel" if item == "shovel" else "hoe"
	return "reach"


## Run f when the tool lands (now if there's no wait).
func _at_impact(delay: float, f: Callable) -> void:
	if delay <= 0.01:
		f.call()
	else:
		get_tree().create_timer(delay).timeout.connect(f)


var _harvest_burst := 0
var _harvest_at := 0


func _on_harvested(t: Vector2i, item: String) -> void:
	var c: Vector3 = plot.tile_center(t)
	_at_impact(plot.fx_delay, func(): Vfx.float_item(self, c, item))
	# A big harvest makes the farmer happy (a little hop once the work's done).
	var now := Time.get_ticks_msec()
	_harvest_burst = (_harvest_burst + 1) if now - _harvest_at < 4000 else 1
	_harvest_at = now
	if _harvest_burst == 6 and player.chibi:
		get_tree().create_timer(0.8).timeout.connect(func():
			if player.chibi:
				player.chibi.emote("happy", true))


func _refresh_markers() -> void:
	for c in markers.get_children():
		c.queue_free()
	var tiles: Array[Vector2i] = plot.tiles_in_rect(_sel_a, _sel_b) if _selecting else job_queue
	for t in tiles:
		var m := MeshInstance3D.new()
		m.mesh = _marker_mesh
		m.material_override = _marker_mat
		m.position = plot.tile_center(t) + Vector3(0, 0.06, 0)
		markers.add_child(m)


# ---------- targeting / prompts ----------
func _update_mouse_ground() -> void:
	_mouse_ground = Vector3.INF
	if _mouse_pos.x < 0.0 or camera == null:
		return
	var from := camera.project_ray_origin(_mouse_pos)
	var dir := camera.project_ray_normal(_mouse_pos)
	var hit = Plane(Vector3.UP, GROUND_Y).intersects_ray(from, dir)
	if hit != null:
		_mouse_ground = hit


func _near_door() -> bool:
	return _flat(player.global_position - house_door) < SLEEP_RANGE


func _update_target() -> void:
	var item := Game.selected_item()
	_target = plot.world_to_tile(player.facing_point(REACH))
	if _target == Vector2i(-1, -1):
		_target = plot.world_to_tile(player.global_position)
	hover_tile = plot.world_to_tile(_mouse_ground) if _mouse_ground != Vector3.INF else Vector2i(-1, -1)

	if _selecting:
		cursor.visible = false
		var n := 0
		var act := ""
		for t in plot.tiles_in_rect(_sel_a, _sel_b):
			var a: String = _sel_action(t, item)
			if a != "":
				n += 1
				act = a
		var verb := _prompt_text(act, item) if act != "" else "Nothing to do on"
		var extra := ""
		if act == "plant":
			var sel_t: Array[Vector2i] = []
			for t in plot.tiles_in_rect(_sel_a, _sel_b):
				if plot.action_for(t, item) == "plant":
					sel_t.append(t)
			if late_tiles(sel_t, item) > 0:
				extra = "  · won't ripen before %s ends" % Game.season()
		elif act == "" and item == "sickle":
			var e := 0
			for t in plot.tiles_in_rect(_sel_a, _sel_b):
				e += 1 if plot.early_ok(t) else 0
			if e > 0:
				verb = "Harvest early"
				n = e
		hud.set_prompt("%s %d tile%s%s" % [verb, n, "" if n == 1 else "s", extra], "Lift" if touch.enabled else "Release")
		return
	if plot.has_tile(hover_tile):
		var act: String = plot.action_for(hover_tile, item)
		var late: bool = act == "plant" and late_tiles([hover_tile], item) > 0
		var early: bool = act == "" and item == "sickle" and plot.early_ok(hover_tile)
		_show_cursor(hover_tile, act != "" or early, late or early)
		var info := crop_status(hover_tile)
		var ptxt := _prompt_text(act, item)
		if late:
			var crop: String = Game.ITEMS[item].plants
			ptxt += "  · won't ripen in time (needs %d days, %d left)" % [Game.crop_days(crop), Game.window_days_left(crop)]
		if early:
			ptxt = "Harvest early (%d%% grown)" % roundi(plot.growth(hover_tile) * 100.0)
			act = "harvest"
		if act == "" and plot.tiles[hover_tile].tilled and plot.tiles[hover_tile].crop == "":
			ptxt = plot.plant_refusal(hover_tile, item)
		if info != "":
			ptxt = info if ptxt == "" else "%s  · %s" % [ptxt, info]
		hud.set_prompt(ptxt, click_word() if act != "" else "")
		return
	if _mouse_ground != Vector3.INF:
		var thing := _thing_at(_mouse_ground)
		if not thing.is_empty():
			cursor.visible = false
			hud.set_prompt(_thing_prompt(thing), click_word())
			return
	if _mouse_ground != Vector3.INF and truck.hit(_mouse_ground):
		cursor.visible = false
		hud.set_prompt("Farm truck (%d/%d)" % [Game.cargo_used(), Game.truck_capacity], click_word())
		return
	if truck.near(player.global_position):
		cursor.visible = false
		hud.set_prompt("Farm truck", "E")
		return
	if _mouse_ground != Vector3.INF and _flat(_mouse_ground - house_door) < DOOR_CLICK_RANGE:
		cursor.visible = false
		hud.set_prompt("Go inside" if Game.dlc else "Your house", click_word())
		return
	if _near_door():
		cursor.visible = false
		hud.set_prompt("Go inside" if Game.dlc else "Your house", "E")
		return
	if plot.has_tile(_target):
		var act: String = plot.action_for(_target, item)
		_show_cursor(_target, act != "")
		hud.set_prompt(_prompt_text(act, item), "E")
	else:
		cursor.visible = false
		hud.set_prompt("")


func _show_cursor(t: Vector2i, ok: bool, warn := false) -> void:
	cursor.visible = true
	cursor.global_position = plot.tile_center(t) + Vector3(0, 0.07, 0)
	cursor.set_state(ok, warn)


# ---------- build-8q: late planting and harvesting early ----------
var _job_early := false


## How many of these tiles would get a crop (from seed item) that can't ripen before its
## season ends (greenhouse beds never count).
func late_tiles(ts: Array, item: String) -> int:
	if not Game.ITEMS.get(item, {}).has("plants"):
		return 0
	var crop: String = Game.ITEMS[item].plants
	if not Game.late_for(crop):
		return 0
	var n := 0
	for t in ts:
		if not plot.in_greenhouse(t):
			n += 1
	return n


## A small yes / no card (Yes runs on_yes). Returns the card's root, for tests.
var ask_card: Control = null
func _ask_card(title: String, text: String, yes_text: String, no_text: String, on_yes: Callable, icon := "leaf") -> Control:
	var parts := UiKit.modal(title, 620)
	var root: Control = parts[0]
	var body: VBoxContainer = parts[1]
	var l := UiKit.label(text, 21, UiKit.DARK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 560
	body.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var yes := UiKit.button(yes_text, "tan", 22)
	yes.name = "Yes"
	yes.pressed.connect(func():
		close_panels()
		ask_card = null
		on_yes.call())
	row.add_child(yes)
	var no := UiKit.button(no_text, "green", 22)
	no.name = "No"
	no.pressed.connect(func():
		close_panels()
		ask_card = null)
	row.add_child(no)
	hud.open_modal(root)
	player.input_enabled = false
	ask_card = root
	return root


func ask_late(ts0: Array, item: String) -> void:
	var ts: Array[Vector2i] = []
	ts.assign(ts0)
	var crop: String = Game.ITEMS[item].plants
	var nm: String = plot.crop_list_text({crop: 2})
	var left: int = Game.window_days_left(crop)
	var ends := "this season ends" if left == Game.season_days - Game.day_of_season() else "its seasons end"
	var when := "today" if left == 0 else ("in %d day%s" % [left, "" if left == 1 else "s"])
	_ask_card("Won't ripen in time",
		"%s need %d days to ripen, but %s %s (%s can't grow in %s). Planted now, they'll wither before they're ready." % [
		nm.left(1).to_upper() + nm.substr(1), Game.crop_days(crop), ends, when, nm, Game.season(Game.day + left + 1)],
		"Plant anyway", "Cancel", func():
			Game.late_ok[crop] = Game.day
			start_jobs(ts, item), item)


func ask_early(ts: Array[Vector2i]) -> void:
	var pv: Array = plot.early_preview(ts)
	var regrow := false
	for t in ts:
		if Game.crop_regrow(plot.tiles[t].crop) > 0:
			regrow = true
	_ask_card("Harvest early?",
		"These %d crop%s aren't ripe yet. Cut now, you'll get about %d instead of %d%s." % [ts.size(), "" if ts.size() == 1 else "s", int(pv[0]), int(pv[1]),
		", and plants that regrow won't grow back" if regrow else ""],
		"Harvest early", "Wait", func():
			start_jobs(ts, "sickle")
			_job_early = true
			plot.allow_early = true
			plot.early_acc = plot.EARLY_ROUND, "sickle")


## "Turnip · ready in 2 days (needs water)" for a growing crop, "" otherwise.
func crop_status(t: Vector2i) -> String:
	var d: Dictionary = plot.tiles.get(t, {})
	if d.is_empty() or d.crop == "":
		return ""
	if d.crop == "withered":
		# build-8p: say why it died.
		var was: String = d.get("was", "")
		var wnm: String = Game.item_name(Game.CROPS[was].item) if Game.CROPS.has(was) else "plant"
		var why := ""
		match str(d.get("why", "")):
			"season": why = " (%s can't grow in %s)" % [wnm.to_lower(), Game.season()]
			"dry": why = " (dried out: %d days without water)" % plot.DRY_DAYS
		return "Dead %s%s: dig it up with the shovel (%s) or the hoe" % [wnm.to_lower(), why, _slot_key("shovel")]
	var nm: String = Game.item_name(Game.CROPS[d.crop].item)
	if plot.is_ripe(t):
		return nm + " · ready: harvest with the sickle (%s)" % _slot_key("sickle")
	var left: int = Game.crop_days(d.crop) - int(d.age)
	var txt := "%s · ready in %d day%s" % [nm, left, "" if left == 1 else "s"]
	if int(d.get("dry", 0)) > 0 and not d.watered:
		txt += " (wilting: water it!)"
	elif not d.watered:
		txt += " (needs water today)"
	return txt


func _prompt_text(act: String, item: String) -> String:
	match act:
		"harvest": return "Harvest"
		"till": return "Till soil"
		"water": return "Water"
		"plant": return "Plant " + Game.item_name(item).replace(" Seeds", "").to_lower()
		"clear": return "Dig up plant" if item == "shovel" else "Clear dead plant"
		"place": return "Place " + Game.item_name(item).to_lower()
		"pickup": return "Pick up sprinkler"
	return ""


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# ---------- walking ----------
## Walk somewhere, routing through the pen gate when needed.
func go_to(p: Vector3, stop: float) -> void:
	if Game.is_blank() and world:
		# build-9g: a closed gate in the way: walk up to it and say so.
		var shut_id: int = world.closed_gate_between(player.global_position, p)
		if shut_id >= 0:
			_closed_note(shut_id)
			p = world.gate_side_spot(shut_id, player.global_position)
			stop = 0.15
		var pts: Array[Vector3] = world.find_path(player.global_position, p)
		if pts.is_empty():
			pts.append(p)
		elif pts[-1].distance_to(p) > 0.05 and pts[-1].distance_to(p) < 0.6:
			pts[-1] = p
		elif pts[-1].distance_to(p) >= 0.6:
			# The spot itself is blocked (a building, the trough): the path ends at the nearest
			# open ground, so stop that much closer to it.
			stop = maxf(0.1, stop - _flat(pts[-1] - p))
		player.walk_path(pts, stop)
		return
	player.walk_path(_animal_route(player.global_position, p), stop)


## Path from a to b through the pen gates: out of the pen a is in, into the pen b is in.
func _animal_route(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var ha: Node3D = null
	var hb: Node3D = null
	for h in herds:
		if h.active and h.in_pen(a) and ha == null:
			ha = h
		if h.active and h.in_pen(b) and hb == null:
			hb = h
	if ha != null and ha != hb:
		out.append(ha.GATE_IN)
		out.append(ha.GATE_OUT)
	if hb != null and hb != ha:
		out.append(hb.GATE_OUT)
		out.append(hb.GATE_IN)
	out.append(b)
	return out


# ---------- animals, trough, eggs, Hana ----------
func _thing_at(p: Vector3) -> Dictionary:
	if world and world.stall_pos != Vector3.INF and _flat(p - world.stall_pos) < 0.55:
		return {"kind": "stall", "id": ""}
	var pid := _pile_at(p)
	if pid != "":
		return {"kind": "pile", "id": pid}
	if tractor_node and tractor_node.hit(p):
		return {"kind": "tractor", "id": ""}
	if barrow.hit(p):
		return {"kind": "barrow", "id": ""}
	if hana.hit(p):
		return {"kind": "hana", "id": ""}
	if countryside and countryside.visitor_hit(p) != "":
		return {"kind": "villager", "id": countryside.visitor_hit(p)}
	if world and Game.has_village() and world.mailbox_pos != Vector3.INF and (_flat(p - world.mailbox_pos) < 0.4 \
			or (world.notice_pos != Vector3.INF and _flat(p - world.notice_pos) < 0.55)):
		return {"kind": "mailbox", "id": ""}
	if pet and pet.hit(p) and not truck.hit(p) and not _work_at(p):
		return {"kind": "pet", "id": ""}
	var a: String = _herd_animal_at(p)
	if a != "":
		return {"kind": "animal", "id": a}
	# build-9b: a pen you moved: any click on it is work on putting it back up.
	if world and Game.is_blank():
		var pi: int = world.pen_index_at(Game.world_tile(p))
		if pi >= 0 and Game.pens()[pi].has("redo") and world.piece_at(Game.world_tile(p)).is_empty():
			return {"kind": "pensite", "id": int(Game.pens()[pi].id)}
	for h in herds:
		if h.water_hit(p):
			return {"kind": "water", "id": "", "pen": h.pen_key}
		if h.feeder_hit(p):
			return {"kind": "feeder", "id": "", "pen": h.pen_key}
		if h.eggs_hit(p):
			return {"kind": "eggs", "id": "", "pen": h.pen_key}
	if world and world.gate_at(p) >= 0:
		return {"kind": "gate", "id": world.gate_at(p)}
	if world:
		var pr: Dictionary = world.prop_at(Game.world_tile(p))
		if not pr.is_empty() and Game.CLEARING.has(pr.kind):
			return {"kind": "prop", "id": pr.id}
		var pc: Dictionary = world.piece_at(Game.world_tile(p))
		if not pc.is_empty() and not Game.piece_done(pc):
			return {"kind": "site", "id": pc.id}
		if not pc.is_empty() and pc.kind == "greenhouse":
			return {} # a finished greenhouse: clicks go to its beds
		if not pc.is_empty() and pc.kind == "shed":
			return {"kind": "shed", "id": pc.id}
		if not pc.is_empty() and pc.kind in ["coop", "barn", "stable"]:
			return {"kind": "home", "id": pc.id}
		if not pc.is_empty() and pc.kind == "silo":
			return {"kind": "silo", "id": pc.id}
		if not pc.is_empty() and Game.PIECE_UPGRADES.has(pc.kind):
			return {"kind": "store", "id": pc.id}
		if not pc.is_empty() and Game.MACHINES.has(pc.kind):
			return {"kind": "machine", "id": pc.id}
		if not pc.is_empty() and pc.kind == "well":
			return {"kind": "well", "id": pc.id}
		if not pc.is_empty() and pc.get("repair", false):
			return {"kind": "repair", "id": pc.id}
		var dk: String = world.tile_key(Game.world_tile(p))
		if str(Game.layout.get("decor", {}).get(dk, {}).get("kind", "")) == "bench":
			return {"kind": "bench", "id": dk}
		if int(Game.layout.get("decor", {}).get(dk, {}).get("apples", 0)) > 0:
			return {"kind": "apples", "id": dk}
		# build-8y: the house, door included: one window with everything (Go inside first).
		var hs: Dictionary = Game.layout.get("house", {})
		if Game.is_blank() and not hs.is_empty() and (Game.world_tile(p) in world.house_tiles(hs) \
				or _flat(p - house_door) < DOOR_CLICK_RANGE):
			return {"kind": "house", "id": ""}
	return {}


## build-9a (tester): is there something to do at p that comes before patting the pet: a field
## tile with a tool or seeds in your hand, a tree or rock with its tool, a trough, a feeder, eggs?
func _work_at(p: Vector3) -> bool:
	var item := Game.selected_item()
	if item != "" and item != "rod" and not Game.MEALS.has(item):
		if plot.has_tile(plot.world_to_tile_raw(p)):
			return true
		if world and item == "sapling":
			return true
		if world:
			var pr: Dictionary = world.prop_at(Game.world_tile(p))
			if not pr.is_empty() and str(Game.CLEARING.get(pr.kind, {}).get("tool", "")) == item:
				return true
	return herds.any(func(h): return h.water_hit(p) or h.feeder_hit(p) or h.eggs_hit(p))


## build-9a: the middle of the tile you're working (or pointing at with a tool) when the pet at
## `at` is on it, else INF. It steps aside.
func pet_in_way(at: Vector3) -> Vector3:
	var spots: Array[Vector3] = []
	for t in job_queue.slice(0, 2):
		spots.append(plot.tile_center(t))
	var item := Game.selected_item()
	if item != "" and plot.has_tile(hover_tile) and plot.action_for(hover_tile, item) != "":
		spots.append(plot.tile_center(hover_tile))
	for s in spots:
		if _flat(at - s) < 0.6:
			return Vector3(s.x, 0, s.z)
	return Vector3.INF


func _thing_prompt(t: Dictionary) -> String:
	match t.kind:
		"pensite":
			return "Put the pen back up  (1 hour, %d energy)" % Game.BUILD_ENERGY
		"gate":
			var gq: Dictionary = Game.pen_by_id(int(t.id))
			return "Gate %s.  Click: %s" % [Game.GATE_TEXT[Game.gate_mode(gq)].to_lower(), Game.next_gate_mode(gq).capitalize()]
		"pile":
			return "Pick up " + _pile_words(Game.pile_by_id(t.id))
		"stall":
			return "Roadside stall  (%d kind%s out%s)" % [Game.stall.size(), "" if Game.stall.size() == 1 else "s", ", sold %d today" % int(Game.stall_today.n) if int(Game.stall_today.n) > 0 else ""]
		"hana":
			return "Talk to Hana"
		"villager":
			return "Talk to %s  (%d/10 hearts)" % [Game.VILLAGERS[t.id].name, Game.villager_hearts(t.id)]
		"mailbox":
			var n := 0
			for id in Game.VILLAGERS:
				if not Game.villager(id).request.is_empty():
					n += 1
			return "Village notice board" + ("  (%d request%s)" % [n, "" if n == 1 else "s"] if n > 0 else "") + ("  · festival today!" if Game.is_festival_day() else "")
		"pet":
			return "Pat %s" % str(Game.pet.get("name", "your pet"))
		"animal":
			var a: Dictionary = Game.animals[t.id]
			var hearts := "%d/5 hearts" % Game.hearts_of(t.id)
			if a.kind == "horse":
				return "Ride %s  (%s)" % [a.name, hearts]
			if a.product_ready and Game.product_of(a.kind) != "" and not Game.pen_paused(Game.animal_pen(t.id)):
				return "%s %s  (%s)" % [{"cow": "Milk", "sheep": "Shear", "duck": "Take the egg from"}[a.kind], a.name, hearts]
			if not a.petted:
				return "Pet %s  (%s)" % [a.name, hearts]
			return "%s  (%s, %s)" % [a.name, hearts, "fed" if a.fed else "hungry"]
		"barrow":
			if Game.barrow.held:
				return "Park wheelbarrow"
			var n := Game.barrow_load_count()
			return "Grab wheelbarrow" + ("  (%d inside)" % n if n > 0 else "")
		"water":
			var pk: String = t.get("pen", "0")
			return "Refill water trough  (%d/%d)" % [int(Game.pen(pk).water), Game.herd(pk).size()]
		"feeder":
			var pk: String = t.get("pen", "0")
			return "Fill hay feeder  (hay %d/%d, one per animal)" % [int(Game.pen(pk).hay), Game.herd(pk).size()]
		"eggs":
			var ne := int(Game.pen(t.get("pen", "0")).eggs)
			return "Collect %d egg%s" % [ne, "" if ne == 1 else "s"]
		"site":
			var pc := _piece_by_id(t.id)
			if pc.is_empty():
				return ""
			var info: Dictionary = Game.PIECES[pc.kind]
			if pc.has("redo"):
				return "Rebuild %s  (%d/%d · 1 hour, %d energy)" % [str(info.name).to_lower(), pc.redo.n, pc.redo.of, Game.BUILD_ENERGY]
			var left := Game.site_missing(pc, info.cost)
			var ready := Game.site_sessions_ready(pc, info.cost, int(info.sessions))
			var txt := "Build %s  (%d/%d" % [str(info.name).to_lower(), pc.built, info.sessions]
			if not left.is_empty():
				txt += " · still needs %s" % Game.cost_text(left)
			if int(pc.built) < ready:
				txt += " · 1 hour, %d energy)" % Game.BUILD_ENERGY
			else:
				var carry_some := false
				for id in left:
					carry_some = carry_some or Game.count(id) > 0
				txt += ")" + ("  · drop off materials" if carry_some else "")
			return txt
		"well":
			return "Well  · fill the watering can (%d/%d)" % [Game.can_water, Game.can_capacity()]
		"machine":
			var pm := _piece_by_id(t.id)
			if pm.is_empty():
				return ""
			var mn: String = Game.PIECES[pm.kind].name
			var jb: Dictionary = pm.get("job", {})
			if pm.kind == "hive" and jb.is_empty():
				var hr := Game.hive_rate(pm, plot)
				return mn + ("  · %d honey a day" % hr if hr > 0 else ("  · the bees are resting till spring" if Game.season() == "winter" else "  · needs flowers close by"))
			if jb.is_empty():
				return mn + "  · put something in"
			var outn := Game.item_name(Game.job_output(pm))
			return ("%s  · take %d %s" % [mn, jb.n, outn]) if Game.machine_ready(pm) else ("%s  · %d %s ready tomorrow" % [mn, jb.n, outn])
		"tractor":
			var att: String = Game.tractor.get("att", "")
			return "Tractor%s  (fuel %d/%d)" % ["" if att == "" else " · " + str(Game.ATTACHMENTS[att].name).to_lower(), Game.tractor.fuel, Game.TRACTOR.tank]
		"house":
			var nh := Game.next_house()
			var hn: String = Game.HOUSES[Game.house_level() - 1].name
			if Game.house_work() >= 0 and not nh.is_empty():
				return "%s  · building the %s (%d/%d)" % [hn, str(nh.name).to_lower(), Game.house_work(), nh.sessions]
			return hn + ("  · grow it into a %s" % str(nh.name).to_lower() if not nh.is_empty() else "")
		"apples":
			return "Pick %d apple%s" % [int(Game.layout.decor[t.id].apples), "" if int(Game.layout.decor[t.id].apples) == 1 else "s"]
		"bench":
			var rb := Game.rest_block()
			return "Bench  · " + ("rest an hour, +%d energy" % Game.rest_gain() if rb == "" else rb.to_lower())
		"silo":
			var pcsi := _piece_by_id(t.id)
			if pcsi.get("repair", false):
				return "Repair silo: %s" % Game.cost_text(Game.REPAIR.silo)
			return "Silo  (%d/%d hay)" % [Game.silo_hay, Game.silo_capacity()] + ("  · put in your %d hay" % Game.count("hay") if Game.count("hay") > 0 else "")
		"store":
			if str(_piece_by_id(t.id).get("kind", "")) == "tower":
				var nw := Game.irrigated_fields().size()
				return "Water tower  · waters %d big field%s" % [nw, "" if nw == 1 else "s"]
			return "Granary  (%d/%d)" % [Game.granary_used(), Game.granary_capacity()]
		"home":
			var pch := _piece_by_id(t.id)
			if pch.is_empty():
				return ""
			if Game.first_waiting(pch):
				return "%s  · choose its first animals" % Game.PIECES[pch.kind].name
			return "%s  (%d/%d %s)" % [Game.PIECES[pch.kind].name, Game.piece_residents(pch), Game.piece_room(pch), "animals"] + ("  · needs upkeep" if pch.get("repair", false) else "")
		"shed":
			var pcs := _piece_by_id(t.id)
			return "Storage shed  (%d/%d)" % [Game.shed_used(), Game.shed_capacity()] + ("  · needs upkeep" if pcs.get("repair", false) else "")
		"repair":
			var pcr := _piece_by_id(t.id)
			if pcr.is_empty():
				return ""
			var cost: Dictionary = Game.REPAIR[pcr.kind]
			var miss := Game.missing_text(cost)
			return "Repair %s: %s" % [str(Game.PIECES[pcr.kind].name).to_lower(), Game.cost_text(cost)] + ("  (short %s)" % miss if miss != "" else "  (30 min, %d energy)" % Game.REPAIR_ENERGY)
		"prop":
			var pr := _prop_by_id(t.id)
			if pr.is_empty():
				return ""
			if pr.kind == "forage":
				return "Pick " + Game.item_name(Game.FORAGE_ITEMS[clampi(int(pr.v), 0, Game.FORAGE_ITEMS.size() - 1)]).to_lower()
			if pr.kind == "young_tree":
				var left := Game.TREE_GROW_DAYS - int(pr.get("age", 0))
				if Game.selected_item() != "shovel":
					return "Young tree: grown in %d day%s" % [left, "" if left == 1 else "s"]
			var c: Dictionary = Game.CLEARING[pr.kind]
			if pr.kind == "well" and Game.can_needs_water() and Game.selected_item() != c.tool:
				return "Well  · fill the watering can (%d/%d)" % [Game.can_water, Game.can_capacity()]
			if Game.selected_item() == c.tool:
				return "%s %s" % [c.verb, c.name]
			return "%s: use the %s (%s)" % [str(c.name).capitalize(), Game.item_name(c.tool), _slot_key(c.tool)]
	return ""


func _piece_by_id(id) -> Dictionary:
	for p in Game.layout.get("pieces", []):
		if p.id == id:
			return p
	return {}


func _prop_by_id(id) -> Dictionary:
	for p in Game.layout.get("props", []):
		if p.id == id:
			return p
	return {}


## The key that selects a hotbar item ("7", or "0" for the tenth slot).
func _slot_key(item: String) -> String:
	var i := Game.hotbar().find(item)
	if i < 0:
		return "-"
	return "0" if i == 9 else str(i + 1) if i < 9 else "Tab"


func _interact_pos(t: Dictionary) -> Vector3:
	match t.kind:
		"gate", "pensite":
			return world.gates[int(t.id)].mid if world and world.gates.has(int(t.id)) else player.global_position
		"hana": return hana.talk_spot if hana.talk_spot != Vector3.INF else hana.position
		"mailbox":
			if world and world.notice_pos != Vector3.INF:
				return world.notice_pos + Vector3(0.5, 0, 0) # right in front of the board (it faces +x)
			return hana.talk_spot if hana.talk_spot != Vector3.INF else player.global_position
		"villager": return hana.talk_spot if hana.talk_spot != Vector3.INF else player.global_position
		"pet": return pet.position if pet else player.global_position
		"animal": return herd_of(t.id).position_of(t.id)
		"barrow": return barrow.position
		"stall":
			for dz in [0.6, -0.62, 0.8]:
				var q: Vector3 = world.stall_pos + Vector3(0, 0, dz)
				if world.walkable(q):
					return q
			return world.stall_pos + Vector3(0, 0, 0.6)
		"pile":
			var q := Game.pile_by_id(t.id)
			return player.global_position if q.is_empty() else Vector3(float(q.x), 0, float(q.z))
		"water": return herd_by_key(t.get("pen", "0")).TROUGH_STAND
		"feeder": return herd_by_key(t.get("pen", "0")).FEEDER_STAND
		"eggs": return herd_by_key(t.get("pen", "0")).COOP_EGGS
		"prop":
			var pr := _prop_by_id(t.id)
			return player.global_position if pr.is_empty() else Game.tile_world(pr.x, pr.z)
		"house":
			return house_door
		"bench", "apples":
			var bt: PackedStringArray = str(t.id).split(",")
			return Game.tile_world(int(bt[0]), int(bt[1])) if bt.size() == 2 else player.global_position
		"tractor":
			return tractor_node.position if tractor_node else player.global_position
		"site", "shed", "repair", "home", "silo", "machine", "well", "store":
			var pc := _piece_by_id(t.id)
			return player.global_position if pc.is_empty() else world.piece_center(pc)
	return player.global_position


func _interact_range(t: Dictionary) -> float:
	match t.kind:
		"gate", "pensite": return 0.95
		"hana": return 0.45 if hana.talk_spot != Vector3.INF else hana.TALK_RANGE
		"villager": return 0.45
		"mailbox": return 0.35
		"pet": return 0.7
		"animal": return {"cow": 0.85, "sheep": 0.75, "horse": 0.9}.get(Game.animals[t.id].kind, 0.6)
		"barrow": return 0.85
		"water": return 0.7
		"feeder": return 0.75
		"eggs": return 0.75
		"prop": return 0.95
		"pile": return 0.6
		"stall": return 0.7
		"house":
			return SLEEP_RANGE
		"bench", "apples":
			return 0.95
		"tractor":
			return 1.05
		"site", "shed", "repair", "home", "silo", "machine", "well", "store":
			var pc := _piece_by_id(t.id)
			return 1.2 if pc.is_empty() else Game.PIECES[pc.kind].size * 0.5 + 0.7
	return 0.8


func _begin_interact(t: Dictionary) -> void:
	if player.ride:
		Game.toast.emit("Hop off first (E)", ride_kind)
		return
	# build-9g: a gate changes from wherever you are, so a closed one can never trap you.
	if t.kind == "gate":
		toggle_gate(int(t.id))
		return
	_interact = t
	_interact_tries = 0
	if _flat(player.global_position - _interact_pos(t)) > _interact_range(t):
		go_to(_interact_pos(t), _interact_range(t) * 0.6)


func _process_interact() -> void:
	var t := _interact
	if t.kind == "prop" and Time.get_ticks_msec() < _swing_at:
		return # between swings
	var pos := _interact_pos(t)
	var d := _flat(player.global_position - pos)
	if t.kind == "animal" and d < 2.5:
		herd_of(t.id).hold(t.id, player.global_position, 1.0)
	if d <= _interact_range(t):
		player.stop_walking()
		_interact = {}
		_do_interact(t)
		return
	if not player.is_auto_walking():
		_interact_tries += 1
		if world and world.closed_gate_between(player.global_position, pos) >= 0:
			_interact = {} # (go_to has already said why)
			return
		if _interact_tries > 3:
			Game.toast.emit("Can't reach that spot", "")
			_interact = {}
		else:
			go_to(pos, _interact_range(t) * 0.6)


## build-9g (Marlon): each click steps a pen's gate on: Auto, Open, Closed.
func toggle_gate(id: int) -> void:
	var q: Dictionary = Game.pen_by_id(id)
	if q.is_empty():
		return
	if world.gates.has(id) and _flat(player.global_position - world.gates[id].mid) < 1.2 and not player.ride:
		player.do_action(world.gates[id].mid, "reach")
	var mode: String = Game.next_gate_mode(q)
	if mode == "auto":
		q.erase("gate_mode")
	else:
		q["gate_mode"] = mode
	_animal_sig = _pen_signature() # (nothing moved: the animals stay as they are)
	world._nav_dirty = true
	world.show_gate_mode(id)
	Sfx.play("door", -6.0)
	_closed_at = -100000


var _closed_at := -100000


## "The gate is closed", at most every 3 seconds.
func _closed_note(id: int) -> void:
	if Time.get_ticks_msec() - _closed_at < 3000:
		return
	_closed_at = Time.get_ticks_msec()
	world.show_gate_mode(id)
	Sfx.play("error", -8.0)
	Game.toast.emit("The gate is closed. Click it to set it to Auto", "pen")


## What the farmer should turn to face when they get there (the person, not the spot).
func _look_pos(t: Dictionary) -> Vector3:
	match t.kind:
		"hana":
			return hana.global_position
		"villager":
			if countryside:
				var vp: Vector3 = countryside.visitor_pos(t.id)
				if vp != Vector3.INF:
					return vp
		"mailbox":
			if world and world.notice_pos != Vector3.INF:
				return world.notice_pos
	return _interact_pos(t)


func _do_interact(t: Dictionary) -> void:
	player.face_toward(_look_pos(t))
	if t.kind == "prop":
		_swing_at_prop(t)
		return
	if t.kind == "pile":
		_pick_up_pile(t.id, true)
		return
	if t.kind == "gate":
		toggle_gate(int(t.id))
		return
	if t.kind == "stall":
		open_stall()
		return
	if t.kind == "site":
		_build_session(t)
		return
	if t.kind == "pensite":
		_rebuild_session({}, Game.pen_by_id(int(t.id)))
		return
	if t.kind == "shed":
		open_shed()
		return
	if t.kind == "house":
		open_house()
		return
	if t.kind == "store":
		open_store(_piece_by_id(t.id))
		return
	if t.kind == "bench":
		rest_at(_interact_pos(t))
		return
	if t.kind == "apples":
		var na := Game.pick_apples(str(t.id))
		if na > 0:
			player.do_action(_interact_pos(t), "reach")
			Sfx.play("harvest", -2.0)
			Vfx.leaves(self, _interact_pos(t) + Vector3(0, 0.8, 0))
			Vfx.float_item(self, _interact_pos(t) + Vector3(0, 0.6, 0), "apple", na)
			world.refresh_ornaments()
			main_season_adopt()
			save_game()
		else:
			Game.toast.emit(Game.can_carry("apple", 1), "wheelbarrow")
		return
	if t.kind == "tractor":
		open_tractor()
		return
	if t.kind == "machine":
		use_machine(_piece_by_id(t.id))
		return
	if t.kind == "well":
		fill_can_at(world.piece_center(_piece_by_id(t.id)))
		return
	if t.kind == "home":
		open_home(_piece_by_id(t.id))
		return
	if t.kind == "silo":
		var ps := _piece_by_id(t.id)
		if ps.get("repair", false):
			repair_piece(ps)
			return
		var n := Game.fill_silo()
		if n > 0:
			player.do_action(world.piece_center(ps), "reach")
			Sfx.play("hay", -2.0)
			Vfx.dust(self, world.piece_center(ps) + Vector3(0, 0.6, 0), 10, Color("e8c45a"))
			Game.toast.emit("Put %d hay in the silo (%d/%d)" % [n, Game.silo_hay, Game.silo_capacity()], "hay")
		elif Game.count("hay") == 0:
			Game.toast.emit("Silo: %d/%d hay. Bring hay (the scythe finds some, or buy it at the market)" % [Game.silo_hay, Game.silo_capacity()], "hay")
		else:
			Game.toast.emit("The silo is full", "hay")
		return
	if t.kind == "repair":
		repair_piece(_piece_by_id(t.id))
		return
	match t.kind:
		"pet":
			if pet:
				open_pet_card()
			return
		"hana":
			open_dialogue()
			return
		"villager":
			talk_to_villager(t.id)
			return
		"mailbox":
			open_village()
			return
		"animal":
			var a: Dictionary = Game.animals[t.id]
			var apos: Vector3 = herd_of(t.id).position_of(t.id)
			if a.kind == "horse":
				if Game.pet_animal(t.id):
					herd_of(t.id).heart_pop(t.id)
				if Game.pen_paused(Game.animal_pen(t.id)):
					Game.toast.emit(Game.rebuild_first_text(Game.animal_pen(t.id)), "build")
					return
				ride_horse(t.id)
				return
			player.do_action(apos, "reach")
			Sfx.play(AnimalsScript.voice_of(a.kind), -4.0, 0.1)
			var did := false
			var prod := Game.product_of(a.kind)
			if Game.milk_cow(t.id):
				Game.toast.emit("+1 %s from %s" % [Game.item_name(prod), a.name], prod)
				Sfx.play("milk" if prod == "milk" else "harvest")
				Vfx.float_item(self, apos, prod)
				did = true
			if Game.pet_animal(t.id):
				Sfx.play("pet", -3.0)
				Vfx.sparkle(self, apos, Color("ff9db5"), 10)
				herd_of(t.id).heart_pop(t.id)
				Game.toast.emit("%s loves the attention!" % a.name, "heart")
				did = true
			if not did:
				Game.toast.emit("%s: %d/5 hearts, %s" % [a.name, Game.hearts_of(t.id), "fed" if a.fed else "hungry"], "heart")
		"barrow":
			Sfx.play("barrow")
			if Game.barrow.held:
				var n: int = barrow.park()
				Game.toast.emit("Parked the wheelbarrow" + (". Your %d thing%s stay in it" % [n, "" if n == 1 else "s"] if n > 0 else ""), "wheelbarrow")
			else:
				var n := Game.barrow_load_count()
				barrow.grab()
				Game.toast.emit(("Pushing the wheelbarrow with %d thing%s in it" % [n, "" if n == 1 else "s"]) if n > 0 else ("Pushing the wheelbarrow: carry up to %d, and heavy things" % Game.barrow_capacity()), "wheelbarrow")
			return
		"water":
			var pk: String = t.get("pen", "0")
			var hd := herd_by_key(pk)
			player.do_action(hd.TROUGH, "reach")
			if int(Game.pen(pk).water) >= Game.herd(pk).size():
				Game.toast.emit("The water trough is already full", "water")
			elif Game.refill_water(pk):
				Sfx.play("trough")
				Vfx.splash(self, hd.TROUGH)
				Game.toast.emit("Refilled the water trough", "water")
		"feeder":
			var pk: String = t.get("pen", "0")
			var hd := herd_by_key(pk)
			player.do_action(hd.FEEDER, "reach")
			if int(Game.pen(pk).hay) >= Game.herd(pk).size():
				Game.toast.emit("The hay feeder is already full", "feeder")
			else:
				var added := Game.fill_feeder(pk)
				if added > 0:
					Sfx.play("hay")
					Vfx.dust(self, hd.FEEDER + Vector3(0, 0.3, 0), 10, Color("e8c45a"))
					Game.toast.emit("Added %d feed  (%d/%d)" % [added, int(Game.pen(pk).hay), Game.herd(pk).size()], "hay")
				elif int(Game.barrow.get("load", {}).get("hay", 0)) > 0:
					Game.toast.emit("Your hay is in the parked wheelbarrow. Grab it (Q) and come back", "wheelbarrow")
				elif Game.cargo_count("hay") > 0:
					Game.toast.emit("Your hay is in the truck. Unload it into the wheelbarrow", "wheelbarrow")
				else:
					Game.toast.emit("No feed! Buy hay at the market, or use oats, barley or wheat", "hay")
		"eggs":
			var pk: String = t.get("pen", "0")
			var hd := herd_by_key(pk)
			player.do_action(hd.COOP_EGGS, "reach")
			var n := Game.collect_eggs(pk)
			if n > 0:
				Sfx.play("eggs")
				Vfx.sparkle(self, hd.COOP_EGGS, Color("fff3d6"), 8)
				Vfx.float_item(self, hd.COOP_EGGS, "egg", n)
				Game.toast.emit("+%d Egg%s" % [n, "" if n == 1 else "s"], "egg")
	refresh_herds()


## The pen most in need of hay / water (or with eggs waiting); the first pen otherwise.
func _needy_herd(f: String) -> Node3D:
	for h in herds:
		if not h.active:
			continue
		var st: Dictionary = Game.pen(h.pen_key)
		if (f == "eggs" and int(st.eggs) > 0) or (f != "eggs" and int(st[f]) < h.critters.size()):
			return h
	return animals


## Clicking a chore in the HUD: the camera shows where it's done (the farmer stays put).
func do_chore(kind: String) -> void:
	if title_layer or _sleeping or _on_trip or hud.is_modal_open():
		return
	var spot := Vector3.INF
	var hint := ""
	var icon := ""
	match kind:
		"feed":
			spot = _needy_herd("hay").FEEDER
			hint = "The hay feeder: bring hay in the wheelbarrow, then click it"
			icon = "feeder"
		"water_trough":
			spot = _needy_herd("water").TROUGH
			hint = "The water trough: click it to refill"
			icon = "water"
		"eggs":
			spot = _needy_herd("eggs").COOP_EGGS
			hint = "Eggs are laid here by the coop. Click them to collect" if Game.eggs_waiting > 0 else "Fed hens lay eggs here overnight"
			icon = "egg"
		"milk", "pet":
			var best := ""
			for id in Game.animals:
				var a: Dictionary = Game.animals[id]
				var wanted: bool = (a.kind == "cow" and a.product_ready) if kind == "milk" else not a.petted
				if wanted:
					best = id
					break
			if best != "":
				spot = herd_of(best).position_of(best)
			else:
				var c: Vector2 = animals.PEN.get_center()
				spot = Vector3(c.x, 0, c.y)
			hint = ("Click %s to %s" % [Game.animals[best].name, kind]) if best != "" else ("No cow is ready yet" if kind == "milk" else "Everyone's been petted today")
			icon = "milk" if kind == "milk" else "heart"
		"till", "plant", "water", "harvest":
			spot = plot.tile_center(Vector2i(2, 6))
			hint = "Your field. %s to %s lots of tiles at once" % ["Long-press + drag" if touch.enabled else "Shift + drag", kind]
			icon = {"till": "hoe", "plant": "seed_turnip", "water": "can", "harvest": "sickle"}[kind]
		"load", "market":
			spot = truck.position
			hint = "Your farm truck: click it to load up and drive to market"
			icon = "truck"
	if spot != Vector3.INF:
		camera.focus_on(spot, 4.0)
		Game.toast.emit(hint, icon)


func open_dialogue() -> void:
	Game.action_done.emit("talk", 1)
	var conv: Dictionary = hana.conversation()
	hana.look_toward(player.global_position)
	hana.wave()
	var d := DialogueScript.new()
	d.portrait = hana.portrait_name()
	d.lines.assign(conv.lines)
	d.hearts = int(Game.hana.hearts) / 10
	d.finished.connect(func(): _end_dialogue(conv))
	hud.open_modal(d)
	player.input_enabled = false


## A neighbour dropped by your mailbox: a few words over the fence (a little friendship, once a day).
func talk_to_villager(id: String) -> void:
	var info: Dictionary = Game.VILLAGERS[id]
	var v := Game.villager(id)
	if countryside:
		countryside.visitor_greet(player.global_position)
	var lines: Array[String] = []
	var pool: Array = info.lines
	lines.append(str(pool[(Game.day + Game.villager_hearts(id)) % pool.size()]))
	var r: Dictionary = v.request
	if not r.is_empty():
		if Game.count(r.item) >= int(r.n):
			lines.append("Oh! Is that %s? Could I have it? I'll pay %d coins." % [Game.count_text(r.item, int(r.n)), int(r.reward)])
		else:
			lines.append("If you have %s to spare, I pinned a note on your mailbox." % Game.count_text(r.item, int(r.n)))
	if Game.has_village() and Game.days_to_festival() >= 0 and Game.days_to_festival() <= 5:
		lines.append("Are you coming to %s %s? Bring your best basket!" % [Game.festival().name, "today" if Game.days_to_festival() == 0 else "in %d day%s" % [Game.days_to_festival(), "" if Game.days_to_festival() == 1 else "s"]])
	var d := DialogueScript.new()
	d.speaker = info.name
	d.portrait = "portrait_" + id
	d.lines.assign(lines)
	d.hearts = Game.villager_hearts(id) / 2
	d.finished.connect(func():
		close_panels()
		if not r.is_empty() and Game.count(r.item) >= int(r.n):
			var pay := Game.deliver_village(id)
			if pay > 0:
				Sfx.play("coin", -2.0)
				Game.toast.emit("%s paid you %d coins" % [info.name, pay], "coin")
		if Game.greet_villager(id):
			Game.toast.emit("%s enjoyed your chat" % info.name, "heart")
		save_game())
	hud.open_modal(d)
	player.input_enabled = false
	Game.action_done.emit("talk", 1)


func open_village() -> void:
	var p := VillagePanelScript.new()
	p.closed.connect(func():
		close_panels()
		save_game())
	hud.open_modal(p)
	player.input_enabled = false


func _end_dialogue(conv: Dictionary) -> void:
	close_panels()
	var h: Dictionary = Game.hana
	if not h.met:
		h.met = true
	var gift: Dictionary = conv.gift
	if not gift.is_empty() and not h.gift_given:
		h.gift_given = true
		for id in gift:
			Game.cargo[id] = Game.cargo_count(id) + gift[id]
			Game.cargo_changed.emit()
			Game.toast.emit("Hana put %d %s in your truck" % [gift[id], Game.item_name(id)], id)
	if conv.get("expire", false):
		h.request = {}
	if conv.has("request"):
		h.request = conv.request
		Game.toast.emit("Hana's request: %s by day %d (Journal: J)" % [Game.count_text(conv.request.item, int(conv.request.n)), Game.day_of_season(int(conv.request.due))], conv.request.item)
	if conv.get("deliver", false):
		var item: String = h.request.item
		var pay := Game.deliver_request()
		if pay > 0:
			Sfx.play("coin", -2.0)
			Game.toast.emit("Hana paid you %d coins for the %s" % [pay, Game.item_name(item).to_lower()], "coin")
			Game.toast.emit("Hana's hearts went up", "heart")
	if not h.talked:
		h.talked = true
		h.hearts = mini(50, h.hearts + 5)
		Game.toast.emit("Hana enjoyed your chat", "heart")


# ---------- truck & market ----------
func open_truck() -> void:
	player.face_toward(truck.position)
	Game.action_done.emit("open_truck", 1)
	var p := TruckPanelScript.new()
	p.drive_requested.connect(drive_to_market)
	p.closed.connect(close_panels)
	hud.open_modal(p)
	player.input_enabled = false


func close_panels() -> void:
	hud.close_modal()
	player.input_enabled = true


func drive_to_market() -> void:
	if Game.market_open_reason() != "" or _on_trip:
		return
	if Game.is_blank() and world.truck_path().size() < 2:
		Game.toast.emit("The truck stop isn't connected to the edge by road. Fix it in Build mode", "build")
		return
	_on_trip = true
	hud.close_modal()
	cancel_jobs()
	Game.clock_running = false
	player.visible = false
	player.input_enabled = false
	camera.target = truck
	Sfx.play("truck", 0.0, 0.03)
	truck.drive_away(1.6)
	await get_tree().create_timer(0.8).timeout
	await hud.fade_to(1.0, "Driving to the village...", 0.6)
	Game.advance_minutes(Game.travel_minutes())
	await get_tree().create_timer(0.6).timeout
	_open_market_panel(0)
	await hud.fade_to(0.0, "", 0.5)
	Game.chore_event("market")


func _open_market_panel(earned := 0) -> void:
	var m := MarketPanelScript.new()
	m.earned = earned
	m.home_requested.connect(drive_home)
	m.stall_requested.connect(open_market_day)
	hud.open_modal(m)


# ---------- build-8w: weather clothes ----------
## Rain or a storm: slicker and sou'wester. Winter or snow: sweater, scarf, bobble hat.
func wear_for_weather() -> String:
	if Game.weather in ["rain", "storm"]:
		return "rain"
	if Game.season() == "winter" or Game.weather == "snow":
		return "cold"
	return ""


func _update_wear() -> void:
	if player and player.chibi and player.chibi.has_method("set_wear"):
		player.chibi.set_wear(wear_for_weather())


# ---------- build-8v: the pet card ----------
var pet_card: Control = null
var pet_buttons := {}


func pat_pet() -> void:
	player.do_action(pet.position, "reach")
	pet.pat()
	Sfx.play("pet", -3.0)
	Game.toast.emit("%s %s" % [str(Game.pet.get("name", "")), "wags happily" if Game.pet.get("kind") == "dog" else "purrs"], "heart")


func open_pet_card() -> void:
	if pet == null or hud.is_modal_open():
		return
	var nm := str(Game.pet.get("name", "Your pet"))
	var dog: bool = Game.pet.get("kind") == "dog"
	var parts := UiKit.modal(nm, 700)
	pet_card = parts[0]
	var body: VBoxContainer = parts[1]
	pet_buttons.clear()
	var love := Game.pet_love()
	var nxt := ""
	for t in Game.PET_TRICKS:
		if love < int(t[1]):
			nxt = "  ·  Learns \"%s\" at %d hearts" % [t[2], int(t[1])]
			break
	body.add_child(UiKit.label("%s%s  (%d/%d)%s" % ["♥".repeat(love), "♡".repeat(Game.PET_LOVE_MAX - love), Game.pet_pts() % Game.PET_PTS, Game.PET_PTS, nxt], 20, Color("e0607a")))
	var l := UiKit.label("A pat, a game of %s and a full bowl each make %s happier once a day." % ["fetch" if dog else "chase-the-string", nm], 17, UiKit.MUTED, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 640
	body.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var pb := UiKit.button("Pat", "green", 20)
	pb.pressed.connect(func():
		close_panels()
		pat_pet())
	row.add_child(pb)
	pet_buttons["pat"] = pb
	var fb := UiKit.button(("Play fetch" if dog else "Play with string") + " (%d energy)" % Game.FETCH_ENERGY if Game.pet_can_fetch() else "Played today", "green", 20)
	fb.disabled = not Game.pet_can_fetch()
	fb.pressed.connect(func():
		close_panels()
		if Game.pet_fetch():
			var fwd: Vector3 = player.facing_point(2.6)
			player.do_action(fwd, "reach")
			pet.fetch(Vector3(fwd.x, 0, fwd.z)))
	row.add_child(fb)
	pet_buttons["fetch"] = fb
	var food := Game.pet_food()
	var bb := UiKit.button("Bowl is full" if Game.pet_bowl_full() else ("Fill the bowl (1 %s)" % Game.item_name(food).to_lower() if food != "" else "Nothing for the bowl"), "green", 20)
	bb.disabled = Game.pet_bowl_full() or food == ""
	bb.tooltip_text = "Fish, eggs, milk or any crop from your basket"
	bb.pressed.connect(func():
		close_panels()
		var f := Game.pet_feed()
		if f != "":
			Sfx.play("pickup", -4.0)
			pet.refresh_bowl()
			Game.toast.emit("You filled %s's bowl with %s" % [nm, Game.item_name(f).to_lower()], "heart"))
	row.add_child(bb)
	pet_buttons["bowl"] = bb
	# Tricks.
	var tr := HBoxContainer.new()
	tr.alignment = BoxContainer.ALIGNMENT_CENTER
	tr.add_theme_constant_override("separation", 8)
	body.add_child(tr)
	tr.add_child(UiKit.label("Tricks:", 18, UiKit.DARK))
	for t in Game.PET_TRICKS:
		var ok := love >= int(t[1])
		var b := UiKit.button(str(t[2]) if ok else "%s (%d♥)" % [t[2], int(t[1])], "tan", 16)
		b.disabled = not ok
		var tid: String = t[0]
		b.pressed.connect(func():
			close_panels()
			pet.do_trick(tid)
			Sfx.play("pet", -4.0))
		tr.add_child(b)
		pet_buttons["trick:" + tid] = b
	# Collar and name tag.
	var cr := HBoxContainer.new()
	cr.alignment = BoxContainer.ALIGNMENT_CENTER
	cr.add_theme_constant_override("separation", 8)
	body.add_child(cr)
	cr.add_child(UiKit.label("Collar (%d):" % Game.COLLAR_PRICE, 18, UiKit.DARK))
	for c in Game.PET_COLLARS:
		var on: bool = str(Game.pet.get("collar", "")) == c
		var b := UiKit.button(str(c).capitalize() + (" ✓" if on else ""), "gold" if on else "tan", 16)
		b.disabled = on or Game.coins < Game.COLLAR_PRICE
		var cc: String = c
		b.pressed.connect(func():
			if Game.buy_collar(cc):
				Sfx.play("coin", -4.0)
				pet.refresh_collar()
				close_panels()
				open_pet_card())
		cr.add_child(b)
		pet_buttons["collar:" + c] = b
	var tb := UiKit.button("Name tag ✓" if Game.pet.get("tag", false) else "Name tag (%d)" % Game.TAG_PRICE, "tan", 16)
	tb.disabled = bool(Game.pet.get("tag", false)) or str(Game.pet.get("collar", "")) == "" or Game.coins < Game.TAG_PRICE
	tb.tooltip_text = "Needs a collar first"
	tb.pressed.connect(func():
		if Game.buy_tag():
			Sfx.play("coin", -4.0)
			pet.refresh_collar()
			close_panels()
			open_pet_card())
	cr.add_child(tb)
	pet_buttons["tag"] = tb
	var close := UiKit.button("Close", "tan", 20)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(close_panels)
	body.add_child(close)
	hud.open_modal(pet_card)
	player.input_enabled = false


# ---------- build-8u: inside the house ----------
const HouseInteriorScript := preload("res://scripts/house_interior.gd")
var interior: Node3D = null


func enter_house() -> void:
	if interior or _on_trip or _sleeping or hud.is_modal_open():
		return
	if not Game.dlc: # build-8z: the interior is part of the DLC; the door opens the house window
		open_house()
		return
	cancel_jobs()
	_on_trip = true
	player.input_enabled = false
	Sfx.play("door", -4.0)
	await hud.fade_to(1.0, "", 0.35)
	player.visible = false
	interior = HouseInteriorScript.new()
	interior.main = self
	add_child(interior)
	interior.left_house.connect(_left_house)
	interior.begin()
	await hud.fade_to(0.0, "", 0.35)


func _left_house(action: String) -> void:
	var inn := interior
	Sfx.play("door", -4.0)
	await hud.fade_to(1.0, "", 0.3)
	if is_instance_valid(inn):
		inn.queue_free()
	interior = null
	player.global_position = house_door + Vector3(0, 0.05, 0)
	player.visible = true
	player.input_enabled = true
	camera.target = player
	camera._focus = player.global_position
	_on_trip = false
	if action == "sleep":
		sleep(false)
	else:
		hud.fade_to(0.0, "", 0.3)


# ---------- build-8t: market day ----------
const MarketDayScript := preload("res://scripts/market_day.gd")
var market_day: Node3D = null


func open_market_day(auto := false) -> void:
	var m = hud.modal
	var before: int = m.earned if m and m.get("earned") != null else 0
	await hud.fade_to(1.0, "Setting up your stall...", 0.4)
	hud.close_modal()
	market_day = MarketDayScript.new()
	market_day.main = self
	market_day.autoplay = auto
	add_child(market_day)
	market_day.finished.connect(func(got: int):
		var md := market_day
		market_day = null
		await hud.fade_to(1.0, "", 0.3)
		if is_instance_valid(md):
			md.queue_free()
		if got > 0:
			Game.advance_minutes(180)
		_open_market_panel(before + got)
		hud.fade_to(0.0, "", 0.4))
	market_day.begin()
	await hud.fade_to(0.0, "", 0.4)


func drive_home() -> void:
	var m = hud.modal
	var earned: int = m.earned if m else 0
	await hud.fade_to(1.0, "Heading home...", 0.5)
	hud.close_modal()
	Game.advance_minutes(Game.travel_minutes())
	await get_tree().create_timer(0.5).timeout
	hud.fade_to(0.0, "", 0.6)
	Sfx.play("truck", -2.0, 0.03)
	await truck.drive_back(1.6)
	player.global_position = _truck_spot() + Vector3(0, 0.05, 0)
	player.visible = true
	player.input_enabled = true
	camera.target = player
	if world:
		_update_truck_blocker()
		if Game.has_tractor() and tractor_node == null and not player.ride:
			refresh_tractor()
	var moved := Game.unload_purchases()
	for id in moved:
		Game.toast.emit("Unloaded %d %s" % [moved[id], Game.item_name(id)], id)
	for id in Game.HEAVY:
		if Game.cargo_count(id) > 0 and not id in Game.PRODUCE:
			Game.toast.emit("%d %s is waiting in the truck: carry it one at a time, or bring the wheelbarrow" % [Game.cargo_count(id), Game.item_name(id)], "wheelbarrow")
	if earned > 0:
		Game.toast.emit("Market trip: earned %d coins" % earned, "coin")
	Game.clock_running = true
	_on_trip = false


# ---------- day cycle ----------
func sleep(passed_out: bool) -> void:
	if _sleeping:
		return
	if player.ride:
		hop_off()
	_sleeping = true
	cancel_jobs()
	_selecting = false
	_refresh_markers()
	Game.clock_running = false
	player.input_enabled = false
	hud.set_prompt("")
	cursor.visible = false
	Sfx.play("door", -2.0)
	Sfx.play("sleep")
	await hud.fade_to(1.0, "", 0.8)
	var dried: int = plot.grow_day()
	var report := Game.animals_overnight()
	var births: Array = Game.animal_births(_birth_rng)
	Game.start_next_day(Game.PASS_OUT_ENERGY if passed_out else 1.0)
	Game.clock_running = false
	# build-8t: demand drifts back each day; a reminder on market day and the day before.
	Game.market_new_day()
	if Game.is_market_day():
		Game.toast.emit("Market day today! Load the truck and rent a stall at the village square", "market")
	elif Game.days_to_market() == 1:
		Game.toast.emit("Market day tomorrow: load the truck with your best produce", "market")
	# build-8r: requests nobody can meet any more (not enough time to grow it) are dropped.
	if Game.has_village():
		for vid in Game.VILLAGERS:
			var vr: Dictionary = Game.villager(vid).request
			if not vr.is_empty() and not Game.request_possible(vr, plot):
				Game.villager(vid).request = {}
				Game.toast.emit("%s found %s somewhere else. No hard feelings!" % [Game.VILLAGERS[vid].name, Game.item_name(str(vr.item)).to_lower()], "heart")
	var posted: Array = Game.village_morning(_birth_rng)
	var new_season := Game.day_of_season() == 1
	var morning: Dictionary = plot.morning_update(new_season)
	if not births.is_empty():
		rebuild_herds()
	refresh_herds()
	var repairs := 0
	var arrived := 0
	if world:
		arrived = Game.deliver_animals()
		if arrived > 0:
			_sync_animals()
		world.grow_weeds(Game.day)
		var grown: int = world.grow_trees()
		if grown > 0:
			Game.toast.emit("%d tree%s you planted %s grown: chop for lumber with the axe" % [grown, "" if grown == 1 else "s", "has" if grown == 1 else "have"], "axe")
		world.spawn_forage(Game.day)
		var made := Game.bees_and_apples(plot)
		if int(made.honey) > 0:
			Game.toast.emit("Your bees made %d honey" % made.honey, "honey")
		if int(made.apples) > 0:
			world.refresh_ornaments()
		var sy: Dictionary = Game.stall_new_day()
		if int(sy.n) > 0:
			Game.toast.emit("Yesterday your roadside stall sold %d thing%s for %d coins" % [int(sy.n), "" if int(sy.n) == 1 else "s", int(sy.coins)], "coin")
		world.refresh_pieces() # machine signs: "Ready!"
		main_season_adopt()
		if new_season:
			repairs = Game.mark_repairs()
			world.refresh_pieces()
	save_game()
	player.global_position = wake_pos
	player.velocity = Vector3.ZERO
	var title := "%s %d" % [Game.season().capitalize(), Game.day_of_season()]
	if new_season:
		title = "%s\nYear %d" % [Game.season().capitalize(), Game.year()]
	await hud.fade_to(1.0, title, 0.2)
	await get_tree().create_timer(1.6 if new_season else 0.9).timeout
	Sfx.play("morning")
	await hud.fade_to(0.0, title, 0.8)
	for b in births:
		Game.toast.emit("%s had a %s! Say hello to %s" % [b.parent, Game.BABY_WORD.get(b.kind, "baby"), b.name], "heart")
	for nm in report.get("grown", []):
		Game.toast.emit("%s is all grown up!" % nm, "heart")
	if report.get("silo", 0) > 0:
		Game.toast.emit("The silo topped up the feeder with %d hay (%d left)" % [report.silo, Game.silo_hay], "hay")
	if morning.get("piped", 0) > 0:
		Game.toast.emit("The water tower watered %d big-field tiles" % morning.piped, "watertower")
	if morning.get("sprinkled", 0) > 0:
		Game.toast.emit("Sprinklers watered %d tiles" % morning.sprinkled, "can")
	if arrived > 0:
		Game.toast.emit("%s arrived from the ranch!" % ("A new animal" if arrived == 1 else "%d new animals" % arrived), "chicken")
	if repairs > 0:
		hud.show_warning("upkeep", "A new season: your buildings could use some upkeep (click them)", "build")
	if new_season:
		match Game.season():
			"winter":
				Game.toast.emit("Winter is here. Nothing grows outside until spring. Keep your animals fed!", "snowflake")
			"spring":
				Game.toast.emit("Spring is here! New seeds at the market", "flower")
			"summer":
				Game.toast.emit("Summer is here! Tomatoes, corn and melons at the market", "sunny")
			"autumn":
				Game.toast.emit("Autumn is here! Pumpkin season at the market", "leaf")
				if Game.is_blank() and Game.year() == 1 and Game.done_piece("greenhouse").is_empty():
					Game.toast.emit("New in Build mode: the greenhouse. Anything grows inside, even in winter", "greenhouse")
		if morning.withered > 0:
			if player.chibi:
				player.chibi.emote("sigh", true)
			# build-8p: a postcard (stays longer than a toast) that names the crops and says why.
			var lost: Dictionary = morning.get("lost", {})
			# build-8q: a card that stays until you close it or dig them all up.
			hud.show_warning("withered", "%d crop%s withered overnight: %s can't grow in %s. Dig them up with the shovel or the hoe. (A greenhouse keeps crops alive all year.)" % [
				morning.withered, "" if morning.withered == 1 else "s", plot.crop_list_text(lost), Game.season()], "shovel",
				func(): return plot.withered_count() > 0)
			Game.lost_to_season = morning.withered
	for id in posted:
		var rq: Dictionary = Game.villager(id).request
		hud.show_postcard("A note from %s" % Game.VILLAGERS[id].name, "Could you bring me %s? It's pinned on your mailbox." % Game.count_text(rq.item, int(rq.n)), rq.item)
	if Game.has_village():
		var dt := Game.days_to_festival()
		if dt == 0:
			hud.show_postcard("It's %s!" % Game.festival().name, "Bring a basket of your best to the mailbox before 6 pm.", "heart")
		elif dt == 3 or dt == 1:
			hud.show_postcard("%s in %d day%s" % [Game.festival().name, dt, "" if dt == 1 else "s"], "Start saving your best produce for the basket contest.", "heart")
	if dried > 0:
		hud.show_warning("dried", "%d crop%s dried out after %d days without water. Dig them up with the shovel or the hoe" % [dried, "" if dried == 1 else "s", plot.DRY_DAYS], "sickle",
			func(): return plot.withered_count() > 0)
	var thirsty: int = plot.wilting_count()
	if thirsty > 0 and not Game.is_wet():
		hud.show_warning("thirsty", "%d crop%s wilting: water them today, or they die after %d dry days" % [thirsty, " is" if thirsty == 1 else "s are", plot.DRY_DAYS], "can",
			func(): return plot.wilting_count() > 0)
	if Game.is_wet() and morning.watered > 0:
		Game.toast.emit("It's raining: your crops are watered today", "rain")
	elif Game.weather == "snow":
		Game.toast.emit("It snowed overnight", "snow")
	# build-8p: warn 2 days ahead and on the last day, naming the crops that won't survive.
	var left_days: int = Game.season_days - Game.day_of_season()
	if left_days <= 2 and Game.season_days > 3:
		var next_s: String = Game.season(Game.day + left_days + 1)
		var risk: Dictionary = plot.at_risk(next_s)
		var n_risk := 0
		for c in risk:
			n_risk += int(risk[c])
		if n_risk > 0:
			var when := "tomorrow" if left_days == 0 else "in %d days" % (left_days + 1)
			hud.show_warning("season", "%s ends %s: %d of your crops (%s) can't grow in %s and wither %s. Harvest what's ripe, or harvest early with the sickle." % [
				Game.season().capitalize(), "today" if left_days == 0 else "in %d days" % left_days, n_risk, plot.crop_list_text(risk), next_s, when], "leaf",
				func(): return not plot.at_risk(next_s).is_empty())
		elif left_days == 0:
			Game.toast.emit("Last day of %s! Out-of-season crops wither tomorrow" % Game.season(), "leaf")
	if passed_out:
		hud.show_warning("passed_out", "You passed out and woke up at home with only %d%% energy. Get to bed before you run out!" % roundi(Game.PASS_OUT_ENERGY * 100), "moon")
	# One message per pen that went short, naming it ("the barn pen: 2 went hungry").
	var per: Dictionary = report.get("pens", {})
	var short := false
	for pk in per:
		var th: int = per[pk].thirsty
		var hu: int = per[pk].hungry
		if th == 0 and hu == 0:
			continue
		var where := Game.pen_name(pk)
		var parts := PackedStringArray()
		if hu > 0:
			parts.append("%d went hungry" % hu)
		if th > 0:
			parts.append("%d had no water" % th)
		var fix := "fill its hay feeder" if th == 0 else ("refill its trough" if hu == 0 else "fill its feeder and trough")
		var pkey: String = pk
		hud.show_warning("pen:" + pkey, "%s: %s. %s!" % [where[0].to_upper() + where.substr(1), " and ".join(parts), fix[0].to_upper() + fix.substr(1)], "hay" if hu > 0 else "water",
			func(): return int(Game.pen(pkey).hay) <= 0 or int(Game.pen(pkey).water) <= 0)
		short = true
	if not short and report.fed > 0:
		Game.toast.emit("Your animals ate well last night", "heart")
	Game.clock_running = true
	player.input_enabled = true
	_sleeping = false


# ---------- world ----------
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKDROP_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOR
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.25
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	_apply_graphics()
	Settings.changed.connect(_apply_graphics)
	_update_lighting()


## The depth pass (PC): soft ambient occlusion where things meet, light bouncing between
## surfaces, soft shadows that widen with distance, a light haze over the far land and a
## gentle colour grade. Phones (Mobile renderer) and the Low setting keep the plain look.
var _hi_look := false


## The haze starts beyond what's in view: further out when the camera zooms out, so a
## wide view isn't washed out. (The camera sits 40 units from what it looks at.)
func _fit_haze() -> void:
	if not _hi_look or env == null or camera == null:
		return
	var z: float = camera.size
	env.fog_depth_begin = 34.0 + z * 0.75
	env.fog_depth_end = env.fog_depth_begin + 30.0 + z * 2.6
	env.fog_density = clampf(0.55 - (z - 7.5) * 0.025, 0.3, 0.55)


func _apply_graphics() -> void:
	var hi := Settings.high_graphics()
	env.ssao_enabled = hi
	env.ssao_radius = 1.6
	env.ssao_intensity = 3.6
	env.ssao_power = 1.8
	env.ssao_detail = 0.8
	env.ssao_horizon = 0.04
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.45
	env.ssao_ao_channel_affect = 0.0
	env.ssil_enabled = hi
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.9
	env.ssil_sharpness = 0.98
	env.ssil_normal_rejection = 1.0
	# A warm haze over the far side of the land (the camera sits 40 units away).
	env.fog_enabled = hi
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("f1e2c6")
	env.fog_light_energy = 1.0
	env.fog_density = 0.5
	env.fog_depth_begin = 38.0
	env.fog_depth_end = 80.0
	env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.1 if hi else 1.03
	env.adjustment_saturation = 1.12 if hi else 1.05
	env.glow_intensity = 0.35 if hi else 0.25
	env.glow_bloom = 0.04 if hi else 0.0
	# Soft shadows: a wider sun disc blurs shadow edges further from what casts them.
	sun.light_angular_distance = 1.8 if hi else 0.0
	_hi_look = hi
	if sun:
		_update_lighting()
	sun.shadow_blur = 1.0 if hi else 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if hi else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_normal_bias = 1.2
	sun.shadow_bias = 0.03


## Sun colour/height/brightness follow the clock: morning -> noon -> golden hour -> night.
const LIGHT_KEYS := [
	# hour, sun color, sun energy, ambient color, ambient energy, sun elevation
	[5.0, Color("ffa06a"), 0.6, Color("b9b3e0"), 0.45, 0.25],
	[6.5, Color("ffc58a"), 1.15, Color("ffe0c4"), 0.5, 0.5], # golden morning
	[9.0, Color("fff0d6"), 1.5, Color("fff1dc"), 0.55, 0.9],
	[16.0, Color("fff0d6"), 1.5, Color("fff1dc"), 0.55, 0.9],
	[17.5, Color("ffd08a"), 1.4, Color("ffe6c8"), 0.55, 0.6], # golden hour
	[18.7, Color("ff9a5a"), 1.05, Color("efc0a8"), 0.5, 0.35],
	[20.0, Color("8f86d0"), 0.35, Color("7f7ab8"), 0.4, 0.3],
	[26.0, Color("6d68b0"), 0.25, Color("5d5a96"), 0.35, 0.3],
]


func _update_lighting() -> void:
	if sun == null:
		return
	var h := Game.hour()
	var a: Array = LIGHT_KEYS[0]
	var b: Array = LIGHT_KEYS[LIGHT_KEYS.size() - 1]
	for i in LIGHT_KEYS.size() - 1:
		if h >= LIGHT_KEYS[i][0] and h <= LIGHT_KEYS[i + 1][0]:
			a = LIGHT_KEYS[i]
			b = LIGHT_KEYS[i + 1]
			break
	var t := 0.0 if b[0] == a[0] else clampf((h - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var lf: float = season_fx.light_factor if season_fx else 1.0
	var grey: float = season_fx.grey_mix if season_fx else 0.0
	var fl: float = season_fx.flash if season_fx else 0.0
	sun.light_color = (a[1] as Color).lerp(b[1], t).lerp(Color("c9d2de"), grey)
	sun.light_energy = lerpf(a[2], b[2], t) * lf + fl * 2.5
	env.ambient_light_color = (a[3] as Color).lerp(b[3], t).lerp(Color("aab4c2"), grey)
	if _hi_look:
		# Cooler light in the shade, so the warm sun and the shadows separate shapes.
		env.ambient_light_color = env.ambient_light_color.lerp(Color("bcd0f0"), 0.35)
	env.ambient_light_energy = lerpf(a[4], b[4], t) * lerpf(1.0, 0.9, grey) + fl * 0.8
	var elev := lerpf(a[5], b[5], t) * (0.78 if _hi_look else 1.0)
	var dir := Vector3(1.0, -1.0, -0.35).normalized()
	dir.y = -elev * 1.6
	sun.look_at_from_position(Vector3.ZERO, dir.normalized(), Vector3.UP)
	var bg := BACKDROP_COLOR.lerp(Color("c7ccd3"), (season_fx.grey_mix if season_fx else 0.0))
	env.background_color = bg.lerp(Color("3b3560"), clampf((h - 19.0) / 2.0, 0.0, 0.85))


func _build_backdrop() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BACKDROP_COLOR
	mat.roughness = 1.0
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = -1.7
	add_child(mi)


# ---------- clearing land: axe, pickaxe, shovel, scythe ----------
func _swing_at_prop(t: Dictionary) -> void:
	var p := _prop_by_id(t.id)
	if p.is_empty():
		return
	if p.kind == "forage":
		_pick_forage(p)
		return
	var c: Dictionary = Game.CLEARING[p.kind]
	var tool: String = c.tool
	if p.kind == "well" and Game.selected_item() != tool:
		fill_can_at(Game.tile_world(p.x, p.z))
		return
	if p.kind == "well" and Game.built_wells() == 0:
		Game.toast.emit("That's your only well: build another one (Build mode → Buildings) before you break this up", "can")
		return
	if Game.selected_item() != tool:
		Sfx.play("error", -6.0)
		Game.toast.emit("That needs the %s (%s)" % [Game.item_name(tool).to_lower(), _slot_key(tool)], tool)
		return
	# build-8i: lumber and stone you can't carry drop on the ground in a pile (no refusal).
	if not Game.use_energy(Game.tool_energy(tool)):
		Game.toast.emit("Too tired. Time for bed?", "bed")
		return
	var pos := Game.tile_world(p.x, p.z)
	var at: float = player.do_action(pos, tool)
	if at > 0.01:
		# The swing is under way: it lands on the impact frame (stay "busy" with it till then).
		_interact = t
		_swing_at = Time.get_ticks_msec() + 600000
		await get_tree().create_timer(at).timeout
		_swing_at = 0
		var still := _interact == t
		if still:
			_interact = {}
		p = _prop_by_id(t.id)
		if p.is_empty():
			return
		if not still:
			t = {} # cancelled mid-swing: this blow lands, then stop
	match p.kind:
		"tree", "stump":
			Sfx.play("till", -2.0, 0.25)
			Vfx.dust(self, pos + Vector3(0, 0.3, 0), 6, Color("c49a66"))
		"rock", "well":
			Sfx.play("till", 0.0, 0.3)
			Vfx.dust(self, pos + Vector3(0, 0.2, 0), 8, Color("a9a39a"))
		"weed":
			Sfx.play("harvest", -6.0, 0.2)
			Vfx.leaves(self, pos)
	if not world.hit_prop(p):
		if not t.is_empty() and _interact.is_empty():
			_interact = t # keep swinging (once the swing has finished)
			_swing_at = Time.get_ticks_msec() + int(player.action_left() * 1000.0) + 60
		return
	var what: String = p.kind
	world.finish_prop(p)
	var got := PackedStringArray()
	var gives: Dictionary = c.gives
	var dropped := {}
	for id in gives:
		# build-8i (Marlon's idea): what you can't carry drops on the ground beside you, in a
		# pile to fetch later (walk over it or click it), or leave it.
		var hand := mini(int(gives[id]), Game.carry_limit(id))
		Game.add_item(id, hand)
		var rest := int(gives[id]) - hand
		if rest > 0:
			dropped[id] = rest
		got.append("+%d %s" % [gives[id], Game.item_name(id)] + (" (%d on the ground)" % rest if rest > 0 else ""))
	if not dropped.is_empty():
		var spot := _pile_spot(pos)
		Game.drop_pile(spot.x, spot.z, dropped)
		_pile_quiet = 1.5
		Game.toast.emit("Your hands are full: the rest is in a pile on the ground. Pick it up any time", dropped.keys()[0])
	match what:
		"tree":
			Sfx.play("hay", 0.0)
			Vfx.leaves(self, pos + Vector3(0, 0.8, 0))
			Game.toast.emit("Timber! Leave the stump and it grows back, or dig it out with the shovel (%s)" % _slot_key("shovel"), "shovel")
		"rock", "well":
			Vfx.dust(self, pos, 18, Color("a9a39a"))
		"weed":
			# Every cut gives something: hay (to the silo if it has room), or a bundle of fibre.
			var hay := randf() < 0.6
			if hay and Game.silo_hay < Game.silo_capacity():
				Game.silo_hay += 1
				got.append("+1 Hay (to the silo)")
			elif hay and Game.can_carry("hay") == "":
				Game.add_item("hay")
				got.append("+1 Hay")
			elif Game.can_carry("fibre") == "":
				Game.add_item("fibre")
				got.append("+1 Fibre")
	if not got.is_empty():
		Vfx.float_text(self, pos, "  ".join(got))
	save_game()


# ---------- build-8o: the roadside stall ----------
const StallPanelScript := preload("res://scripts/stall_panel.gd")
var _stall_rng := RandomNumberGenerator.new()
var _stall_hour := -1


func open_stall() -> void:
	player.face_toward(world.stall_pos)
	var p := StallPanelScript.new()
	p.closed.connect(close_panels)
	hud.open_modal(p)
	player.input_enabled = false


func _on_stall_clock(_d: int, m: int) -> void:
	var h := int(m / 60)
	if m % 60 != 0 or h == _stall_hour or Game.stall.is_empty():
		return
	_stall_hour = h
	var r: Dictionary = Game.stall_hour(h, _stall_rng)
	if int(r.n) > 0:
		var parts := PackedStringArray()
		for id in r.items:
			parts.append("%d %s" % [int(r.items[id]), Game.item_name(id).to_lower()])
		Game.toast.emit("Roadside stall: sold %s (+%d)" % [", ".join(parts), int(r.coins)], "coin")
		Sfx.play("coin", -10.0)


# ---------- build-8l: planting trees, wild finds ----------
func _start_planting(t: Vector2i) -> void:
	var why: String = world.sapling_problem(t)
	if why != "":
		Sfx.play("error", -6.0)
		Game.toast.emit(why, "sapling")
		return
	cancel_jobs()
	_plant_at = t
	go_to(Game.tile_world(t.x, t.y), 0.7)


func _process_planting() -> void:
	var pos := Game.tile_world(_plant_at.x, _plant_at.y)
	if _flat(player.global_position - pos) < 0.95:
		player.stop_walking()
		var t := _plant_at
		_plant_at = Vector2i(-999, -999)
		if world.sapling_problem(t) != "" or Game.count("sapling") <= 0:
			return
		player.do_action(pos, "seeds")
		Game.remove_item("sapling")
		world.plant_sapling(t)
		Sfx.play("plant", -2.0)
		Vfx.dust(self, pos, 8, Color("8a6a44"))
		Game.toast.emit("Planted! It grows into a tree in %d days (not in winter)" % Game.TREE_GROW_DAYS, "sapling")
		if Game.count("sapling") <= 0:
			Game.select_slot(0)
		Game.hotbar_changed.emit(Game.selected_slot)
		save_game()
	elif not player.is_auto_walking():
		_plant_at = Vector2i(-999, -999)


func _pick_forage(p: Dictionary) -> void:
	var item: String = Game.FORAGE_ITEMS[clampi(int(p.v), 0, Game.FORAGE_ITEMS.size() - 1)]
	var why := Game.can_carry(item, 1)
	if why != "":
		Sfx.play("error", -6.0)
		Game.toast.emit(why, item)
		return
	var pos := Game.tile_world(p.x, p.z)
	player.do_action(pos, "reach")
	Game.add_item(item)
	world.remove_prop(p.id)
	Sfx.play("harvest", -4.0, 0.2)
	Vfx.float_item(self, pos + Vector3(0, 0.3, 0), item, 1)
	save_game()


# ---------- build-8i: piles on the ground ----------
var _piles_node: Node3D
var pile_nodes := {} # pile id -> Node3D, for tests
var _pile_check := 0.0
var _pile_quiet := 0.0 # don't pick a pile straight back up the moment it drops
const PILE_PICK_RANGE := 0.4 # walk this close to a pile and you pick up what fits


## Where a pile goes: at the farmer's feet, beside what was cleared.
func _pile_spot(cleared_at: Vector3) -> Vector3:
	var p := player.global_position
	if _flat(p - cleared_at) < 0.3:
		p = cleared_at + Vector3(0.5, 0, 0)
	return p


func _pile_at(p: Vector3) -> String:
	for q in Game.piles:
		if Vector2(p.x - float(q.x), p.z - float(q.z)).length() < 0.4:
			return str(q.id)
	return ""


func _pile_words(q: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in q.get("items", {}):
		parts.append("%d %s" % [int(q.items[id]), Game.item_name(id).to_lower()])
	return ", ".join(parts)


func _refresh_piles() -> void:
	if _piles_node == null:
		_piles_node = Node3D.new()
		_piles_node.name = "Piles"
		add_child(_piles_node)
	for c in _piles_node.get_children():
		c.queue_free()
	pile_nodes.clear()
	for q in Game.piles:
		var n := _make_pile(q)
		n.position = Vector3(float(q.x), 0.0, float(q.z))
		_piles_node.add_child(n)
		pile_nodes[str(q.id)] = n


static var _pile_mats := {}


func _pile_mat(hex: String) -> StandardMaterial3D:
	if not _pile_mats.has(hex):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = 0.9
		_pile_mats[hex] = m
	return _pile_mats[hex]


## A little heap: logs for lumber, round stones for stone, a box for anything else; plus a
## bubble with the main item and how many.
func _make_pile(q: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = str(q.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(q.id))
	var total := 0
	var main_id := ""
	var i := 0
	for id in q.items:
		var n := int(q.items[id])
		total += n
		if main_id == "" or n > int(q.items[main_id]):
			main_id = id
		for k in mini(n, 6):
			var mi := MeshInstance3D.new()
			if id == "lumber":
				var cy := CylinderMesh.new()
				cy.top_radius = 0.045
				cy.bottom_radius = 0.045
				cy.height = 0.4
				cy.radial_segments = 8
				cy.material = _pile_mat("9a6a3c")
				mi.mesh = cy
				mi.rotation = Vector3(0, rng.randf_range(-0.2, 0.2), PI / 2.0)
				mi.position = Vector3(0, 0.045 + floori(k / 3.0) * 0.08, (k % 3 - 1) * 0.095 + (0.04 if k >= 3 else 0.0))
			elif id == "stone":
				var sp := SphereMesh.new()
				sp.radius = 0.065
				sp.height = 0.09
				sp.radial_segments = 10
				sp.rings = 5
				sp.material = _pile_mat("a39b90")
				mi.mesh = sp
				mi.position = Vector3(rng.randf_range(-0.12, 0.12), 0.04 + floori(k / 4.0) * 0.06, rng.randf_range(-0.12, 0.12)) + Vector3(0.18 * i, 0, 0)
			else:
				var bx := BoxMesh.new()
				bx.size = Vector3(0.12, 0.1, 0.12)
				bx.material = _pile_mat("c99560")
				mi.mesh = bx
				mi.position = Vector3(rng.randf_range(-0.1, 0.1), 0.05 + floori(k / 3.0) * 0.1, rng.randf_range(-0.1, 0.1))
			root.add_child(mi)
		i += 1
	var b := WorldBubble.make(main_id, "\u00d7%d" % total, "plain", _pile_words(q).capitalize() + "\nClick or walk over it to pick it up")
	b.position = Vector3(0, 0.35, 0)
	root.add_child(b)
	return root


## Pick up what fits. clicked: say so even when nothing fits.
func _pick_up_pile(id: String, clicked: bool) -> void:
	var q := Game.pile_by_id(id)
	if q.is_empty():
		return
	var pos := Vector3(float(q.x), 0, float(q.z))
	var got := Game.take_pile(id)
	if got.is_empty():
		if clicked:
			Sfx.play("error", -6.0)
			var first: String = q.items.keys()[0]
			var why := Game.can_carry(first, 1)
			Game.toast.emit(why if why != "" else "Your hands are full", first)
		return
	Sfx.play("harvest", -4.0, 0.15)
	for it in got:
		Vfx.float_item(self, pos + Vector3(0, 0.3, 0), it, int(got[it]))
	var left := Game.pile_by_id(id)
	if not left.is_empty():
		Game.toast.emit("Picked up what fits. %s still on the ground" % _pile_words(left).capitalize(), got.keys()[0])
	save_game()


## Walk over a pile and you pick up what fits.
func _check_piles(delta: float) -> void:
	if _pile_quiet > 0.0:
		_pile_quiet -= delta
		return
	_pile_check -= delta
	if _pile_check > 0.0 or Game.piles.is_empty() or player == null or player.ride:
		return
	_pile_check = 0.3
	var here := player.global_position
	for q in Game.piles.duplicate():
		if Vector2(here.x - float(q.x), here.z - float(q.z)).length() < PILE_PICK_RANGE:
			var can := false
			for it in q.items:
				if Game.carry_limit(it) > 0:
					can = true
			if can:
				_pick_up_pile(str(q.id), false)


# ---------- building it yourself ----------
## Click a blueprint: the first time, lay out the materials (they come out of your
## inventory); then each click is one building session: an hour of work and 10 energy.
func _build_session(t: Dictionary) -> void:
	var p := _piece_by_id(t.id)
	if p.is_empty() or Game.piece_done(p):
		return
	if p.has("redo"):
		_rebuild_session(p, {})
		return
	var info: Dictionary = Game.PIECES[p.kind]
	var nm := str(info.name).to_lower()
	# Drop off what you have; build as far as the materials brought so far go.
	var dropped := {}
	if not p.get("stocked", false):
		dropped = Game.site_drop_off(p, info.cost)
		if not dropped.is_empty():
			var left := Game.site_missing(p, info.cost)
			Game.toast.emit("Dropped off %s for the %s" % [Game.cost_text(dropped), nm] + (": all there!" if left.is_empty() else ". Still needs %s" % Game.cost_text(left)), "lumber")
			world.refresh_pieces()
			main_season_adopt()
	if int(p.built) >= Game.site_sessions_ready(p, info.cost, int(info.sessions)):
		Sfx.play("error", -6.0)
		if not dropped.is_empty():
			save_game()
			return # the drop-off toast already says what's still needed
		Game.toast.emit("The %s needs %s more before the next session. Chop and break things on your land, or buy at the hardware store" % [nm, Game.cost_text(Game.site_missing(p, info.cost))], "lumber")
		save_game()
		return
	if Game.hour() >= 22.0:
		Game.toast.emit("Too late to start building. It'll keep till morning", "moon")
		world.refresh_pieces()
		save_game()
		return
	if not Game.use_energy(Game.BUILD_ENERGY):
		Game.toast.emit("Too tired to build. Time for bed?", "bed")
		world.refresh_pieces()
		save_game()
		return
	var c: Vector3 = world.piece_center(p)
	player.input_enabled = false
	for k in 3:
		player.do_action(c, "hammer")
		Sfx.play("till", -2.0, 0.3)
		Vfx.dust(self, c + Vector3(randf_range(-0.6, 0.6), 0.4, randf_range(-0.6, 0.6)), 8, Color("c49a66"))
		await get_tree().create_timer(0.45).timeout
	player.input_enabled = true
	Game.advance_minutes(Game.BUILD_MINUTES)
	p.built = int(p.built) + 1
	world.refresh_pieces()
	main_season_adopt()
	if Game.piece_done(p):
		Vfx.sparkle(self, c + Vector3(0, 0.8, 0), Color("ffe27a"), 28)
		Sfx.play("chores_done", -2.0)
		# build-9b: the pen's own animals move in, and you choose who comes with a coop or barn.
		if Game.FIRST_CHOICE.has(p.kind) and not p.has("first"):
			p["first"] = ""
		var moved_in := Game.settle_loose(p)
		layout_changed()
		var arrivals: String = {"stable": "Buy horses at the animal ranch, then click one to ride it.", "shed": "Click it to store crops, eggs, milk and hay."}.get(p.kind, "")
		if moved_in > 0:
			arrivals = "%d animal%s moved in from the pen." % [moved_in, "" if moved_in == 1 else "s"]
		Game.toast.emit("The %s is finished! %s" % [nm, arrivals], {"coop": "coop", "barn": "barn", "stable": "horse"}.get(p.kind, "shed"))
		if Game.first_waiting(p):
			open_first_animals(p)
	else:
		Game.toast.emit("Building the %s: %d of %d done" % [nm, p.built, info.sessions], "build")
		save_game()


## build-9b (Marlon): one session of putting a moved building (or a moved pen) back together:
## an hour and 10 energy, no materials. It can be used again after the last one.
func _rebuild_session(p: Dictionary, q: Dictionary) -> void:
	var owner := p if not p.is_empty() else q
	if owner.is_empty() or not owner.has("redo"):
		return
	var nm := str(Game.PIECES[p.kind].name).to_lower() if not p.is_empty() else "pen"
	if Game.hour() >= 22.0:
		Game.toast.emit("Too late to start building. It'll keep till morning", "moon")
		return
	if not Game.use_energy(Game.BUILD_ENERGY):
		Game.toast.emit("Too tired to build. Time for bed?", "bed")
		return
	var c: Vector3 = world.piece_center(p) if not p.is_empty() else _interact_pos({"kind": "pensite", "id": q.id})
	await _hammer_at(c, 3)
	Game.advance_minutes(Game.BUILD_MINUTES)
	owner.redo.n = int(owner.redo.n) + 1
	var done: bool = int(owner.redo.n) >= int(owner.redo.of)
	if done:
		owner.erase("redo")
	world.refresh_pieces()
	if p.is_empty():
		world.refresh_pen()
	main_season_adopt()
	if done:
		Vfx.sparkle(self, c + Vector3(0, 0.8, 0), Color("ffe27a"), 28)
		Sfx.play("chores_done", -2.0)
		if not p.is_empty() and p.kind in Game.HOMES:
			Game.settle_loose(p)
		layout_changed()
		Game.toast.emit("The %s is back up and ready to use" % nm, "build")
	else:
		Game.toast.emit("Rebuilding the %s: %d of %d done" % [nm, owner.redo.n, owner.redo.of], "build")
		save_game()


## build-9b: a new coop or barn asks who moves in first.
func open_first_animals(p: Dictionary) -> void:
	var panel := FirstAnimalsScript.new()
	panel.piece = p
	panel.closed.connect(close_panels)
	panel.chosen.connect(func(kind: String):
		close_panels()
		if Game.choose_first(p, kind):
			layout_changed()
			Sfx.play(AnimalsScript.voice_of(kind), -4.0)
			Vfx.sparkle(self, world.piece_center(p) + Vector3(0, 0.8, 0), Color("ffe27a"), 20)
			Game.toast.emit({"chicken": "Two hens have moved in!", "duck": "Two ducks have moved in!", "cow": "A cow has moved in!", "sheep": "A sheep has moved in!"}[kind], kind))
	hud.open_modal(panel)
	player.input_enabled = false


func main_season_adopt() -> void:
	if world:
		season_fx.adopt(world)


# ---------- storage shed & upkeep ----------
## Fill the watering can at a well.
func fill_can_at(pos: Vector3) -> void:
	if not Game.can_needs_water():
		return
	if Game.can_water >= Game.can_capacity():
		Game.toast.emit("Your watering can is full (%d)" % Game.can_water, "can")
		return
	player.do_action(pos, "reach")
	Sfx.play("water", 0.0)
	Vfx.splash(self, pos + Vector3(0, 0.3, 0))
	Game.refill_can()
	Game.advance_minutes(5)
	Game.toast.emit("Filled the watering can: %d waterings" % Game.can_water, "can")


## While you're inside the greenhouse its walls and roof go away, so you can see the beds.
## Buildings fade out when they hide you, or the feeder / trough / eggs near you, or what's
## under the pointer, so you can always see what you're doing.
func _xray_buildings(delta: float) -> void:
	if world == null or camera == null or player == null:
		return
	var cam_pos := camera.global_position
	var fwd := -camera.global_transform.basis.z
	var targets: Array[Vector3] = [player.global_position + Vector3(0, 0.45, 0)]
	for h in herds:
		if h.active:
			for p in [h.FEEDER, h.TROUGH, h.COOP_EGGS]:
				if p != Vector3.INF and p.distance_to(player.global_position) < 2.5:
					targets.append(p + Vector3(0, 0.25, 0))
	# What's under the pointer only counts in Build mode (when you're playing, pointing at a
	# building means you want the building).
	if _mouse_ground != Vector3.INF and build and build.active:
		targets.append(_mouse_ground + Vector3(0, 0.15, 0))
	var nodes: Array = world._piece_nodes.values()
	if world.house_node:
		nodes.append(world.house_node)
	var gh: Dictionary = Game.done_piece("greenhouse")
	var foot := {} # node -> footprint tiles (standing on it isn't being behind it)
	for p in Game.layout.get("pieces", []):
		var pn = world._piece_nodes.get(int(p.id))
		if pn:
			foot[pn] = world.piece_tiles(p)
	for n in nodes:
		if n == null or not is_instance_valid(n) or not n.is_inside_tree():
			continue
		if not gh.is_empty() and world._piece_nodes.get(int(gh.id)) == n:
			continue # the greenhouse opens its roof instead
		if not n.has_meta("xr_aabb"):
			var box := AABB()
			var first := true
			var geo: Array = []
			for mi in n.find_children("*", "GeometryInstance3D", true, false):
				geo.append(mi)
				if mi is VisualInstance3D:
					var b: AABB = (mi as VisualInstance3D).global_transform * (mi as VisualInstance3D).get_aabb()
					box = b if first else box.merge(b)
					first = false
			n.set_meta("xr_aabb", box)
			n.set_meta("xr_geo", geo)
			n.set_meta("xr_a", 0.0)
		var aabb: AABB = n.get_meta("xr_aabb")
		if aabb.size == Vector3.ZERO:
			continue
		# Slightly smaller than the model's box, so the empty corners around a roof don't count.
		var inner := aabb.grow(-0.12)
		var hides := false
		var tiles: Array = foot.get(n, [])
		for t in targets:
			if not tiles.is_empty() and Game.world_tile(t) in tiles:
				continue
			if tiles.is_empty() and Rect2(aabb.position.x + 0.3, aabb.position.z + 0.3, aabb.size.x - 0.6, aabb.size.z - 0.6).has_point(Vector2(t.x, t.z)):
				continue
			# Does the line of sight from the camera to the target pass through the building?
			var from := t - fwd * ((t - cam_pos).dot(fwd))
			if inner.intersects_segment(from, t) != null:
				hides = true
				break
		var a: float = move_toward(float(n.get_meta("xr_a")), 0.7 if hides else 0.0, delta * 3.0)
		if a != float(n.get_meta("xr_a")):
			n.set_meta("xr_a", a)
			_xray_set(n, a)


## Fade a building: its materials swap for see-through copies while it's faded, and go
## back to the originals when it's solid again.
func _xray_set(n: Node3D, a: float) -> void:
	if a > 0.0 and not n.has_meta("xr_mats"):
		var saved: Array = [] # [mesh instance, surface, original override]
		var fades: Array = []
		for g in n.get_meta("xr_geo"):
			var mi := g as MeshInstance3D
			if mi == null or not is_instance_valid(mi) or mi.mesh == null:
				continue
			if mi.material_override != null:
				# One material for the whole mesh (most farm pieces): swap that.
				var bo := mi.material_override as BaseMaterial3D
				if bo == null:
					continue
				saved.append([mi, -1, bo])
				var mo := bo.duplicate() as BaseMaterial3D
				mo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.material_override = mo
				fades.append(mo)
				continue
			for si in mi.mesh.get_surface_count():
				var base := mi.get_active_material(si) as BaseMaterial3D
				if base == null:
					continue
				saved.append([mi, si, mi.get_surface_override_material(si)])
				var m := base.duplicate() as BaseMaterial3D
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.set_surface_override_material(si, m)
				fades.append(m)
		n.set_meta("xr_mats", saved)
		n.set_meta("xr_fades", fades)
	if n.has_meta("xr_fades"):
		for m in n.get_meta("xr_fades"):
			var c: Color = m.albedo_color
			c.a = 1.0 - a
			m.albedo_color = c
	if a <= 0.0 and n.has_meta("xr_mats"):
		for e in n.get_meta("xr_mats"):
			if is_instance_valid(e[0]):
				if int(e[1]) < 0:
					(e[0] as MeshInstance3D).material_override = e[2]
				else:
					(e[0] as MeshInstance3D).set_surface_override_material(e[1], e[2])
		n.remove_meta("xr_mats")
		n.remove_meta("xr_fades")


func _greenhouse_see_through() -> void:
	if world == null:
		return
	var gh: Dictionary = Game.done_piece("greenhouse")
	if gh.is_empty() or not world._piece_nodes.has(int(gh.id)):
		return
	var up: Node3D = world._piece_nodes[int(gh.id)].get_node_or_null("Upper")
	if up == null:
		return
	var d: Vector3 = (player.global_position - world.piece_center(gh)).rotated(Vector3.UP, -float(gh.rot))
	up.visible = not (absf(d.x) < 1.95 and absf(d.z) < 2.1)


# ---------- machines ----------
func use_machine(p: Dictionary) -> void:
	if p.is_empty():
		return
	if Game.machine_ready(p):
		var out := Game.job_output(p)
		var n := Game.machine_collect(p)
		if n > 0:
			player.do_action(world.piece_center(p), "reach")
			Sfx.play("harvest", -2.0)
			if p.kind == "hive":
				Sfx.play("bees", -4.0)
			Vfx.float_item(self, world.piece_center(p) + Vector3(0, 0.8, 0), out, n)
			world.refresh_pieces()
			main_season_adopt()
			save_game()
		return
	var panel := MachinePanelScript.new()
	panel.piece = p
	panel.closed.connect(func():
		close_panels()
		world.refresh_pieces()
		main_season_adopt())
	hud.open_modal(panel)
	player.input_enabled = false


# ---------- tractor ----------
## Put the parked tractor where Game.tractor says (placing a new one by the truck stop).
func refresh_tractor() -> void:
	if world == null:
		return
	if tractor_node:
		tractor_node.queue_free()
		tractor_node = null
	if not Game.has_tractor() or not Game.is_blank() or ride_kind == "tractor":
		_update_truck_blocker()
		return
	if float(Game.tractor.x) == INF:
		var fwd := Vector3(cos(truck.rotation.y), 0, -sin(truck.rotation.y))
		var side := Vector3(-fwd.z, 0, fwd.x)
		var spot := Vector3.INF
		for cand in [truck.park_pos - side * 1.6 - fwd * 1.2, truck.park_pos + side * 1.6 - fwd * 1.2, truck.park_pos - fwd * 3.2, truck.stand_pos - side * 1.5]:
			if Game.owned(Game.world_tile(cand)) and world.find_path(player.global_position, cand).size() > 0:
				spot = cand
				break
		if spot == Vector3.INF:
			spot = truck.stand_pos
		Game.tractor.x = spot.x
		Game.tractor.z = spot.z
		Game.tractor.rot = truck.rotation.y
	tractor_node = TractorScript.new()
	tractor_node.name = "Tractor"
	add_child(tractor_node)
	tractor_node.position = Vector3(float(Game.tractor.x), 0.02, float(Game.tractor.z))
	tractor_node.rotation.y = float(Game.tractor.rot)
	_update_truck_blocker()


func open_tractor() -> void:
	var p := TractorPanelScript.new()
	p.closed.connect(func():
		close_panels()
		if tractor_node:
			tractor_node.refresh())
	p.ride_requested.connect(func():
		close_panels()
		hop_on())
	hud.open_modal(p)
	player.input_enabled = false


## build-9g (Marlon): a horse waits where you get off. `out` in Game.animals (saved) is the spot;
## _away is what it's doing about it: {"go": walking home, "pts": its path, "t": next look, "told"}.
var _away := {}
const HORSE_TROT := 2.4
const HORSE_HOME_HOUR := 19.0 # in the evening it goes home by itself


## Leave the horse here, beside the farmer (or in its pen, if that's where you are).
func _leave_horse(id: String) -> void:
	var h := herd_of(id)
	if not h.critters.has(id):
		return
	var c = h.critters[id]
	var at: Vector3 = player.global_position
	var yaw: float = player.model.rotation.y
	var spot := at
	for turn in [PI / 2.0, -PI / 2.0, PI, 0.0]:
		var q := at + Vector3(sin(yaw + turn), 0, cos(yaw + turn)) * 0.7
		if world.reaches(at, q):
			spot = q
			break
	c.node.visible = true
	c.node.position = Vector3(spot.x, 0, spot.z)
	c.node.rotation.y = yaw
	c.target = Vector3.INF
	c.wait = 3.0
	if h.in_pen(spot):
		return
	Game.animals[id]["out"] = {"x": spot.x, "z": spot.z, "rot": yaw}
	_away[id] = {"go": false, "pts": [], "t": 0.0, "told": false}
	h._play(c, "Eating")
	if not _horse_bedtime():
		Game.toast.emit("%s waits here. Click %s to ride again" % [Game.animals[id].name, Game.animals[id].name], "horse")


func _horse_bedtime() -> bool:
	return Game.hour() >= HORSE_HOME_HOUR or Game.hour() < 5.5


func send_horse_home(id: String) -> void:
	if not _away.has(id) or _away[id].go:
		return
	_away[id].go = true
	_away[id].t = 0.0
	Sfx.play("neigh", -8.0)
	Game.toast.emit("%s trots home" % Game.animals[id].name, "horse")


## Horses outside their pen: graze where they were left, or walk home (evening, or sent).
func _update_horses(delta: float) -> void:
	for h in herds:
		for id in h.critters:
			if Game.animals.has(id) and Game.animals[id].has("out") and not _away.has(id):
				_away[id] = {"go": false, "pts": [], "t": 0.0, "told": false} # (a loaded save)
	for id in _away.keys():
		var h := herd_of(id)
		if not Game.animals.has(id) or not h.critters.has(id):
			_away.erase(id)
			continue
		var c = h.critters[id]
		if not Game.animals[id].has("out"): # a new morning: it's home
			c.node.position = h._random_spot()
			c.target = Vector3.INF
			c.wait = 1.0
			_away.erase(id)
			continue
		var st: Dictionary = _away[id]
		if _horse_bedtime() and not st.go:
			st.go = true
			Game.toast.emit("%s is heading home for the night" % Game.animals[id].name, "horse")
		var called: bool = _interact.get("kind", "") == "animal" and _interact.get("id", "") == id
		if not st.go or called:
			continue
		st.t -= delta
		var pos: Vector3 = c.node.position
		if h.in_pen(pos):
			Game.animals[id].erase("out")
			c.target = h._random_spot()
			c.wait = 0.0
			h._play(c, "Walk")
			_away.erase(id)
			continue
		if (st.pts as Array).is_empty():
			if st.t > 0.0:
				continue
			st.t = 1.0
			var goal: Vector3 = h.GATE_IN
			var shut_id: int = world.closed_gate_between(pos, goal)
			if shut_id >= 0:
				goal = world.gate_side_spot(shut_id, pos)
				if _flat(goal - pos) < 0.4:
					h._play(c, "Eating")
					if not st.told:
						st.told = true
						Game.toast.emit("%s is waiting at a closed gate" % Game.animals[id].name, "horse")
					continue
			st.pts = world.find_path(pos, goal)
			if (st.pts as Array).is_empty():
				continue # (no way through right now; it's home in the morning anyway)
		var to: Vector3 = st.pts[0] - pos
		to.y = 0.0
		if to.length() < 0.12:
			st.pts.remove_at(0)
			# Look again at every turn: a gate may have been closed or a fence moved.
			if not (st.pts as Array).is_empty() and world.closed_gate_between(pos, st.pts[-1]) >= 0:
				st.pts = []
			continue
		var step := to.normalized() * minf(to.length(), HORSE_TROT * delta)
		c.node.position = Vector3(pos.x + step.x, 0, pos.z + step.z)
		c.node.rotation.y = lerp_angle(c.node.rotation.y, atan2(to.x, to.z), minf(1.0, 8.0 * delta))
		h._play(c, "Walk")
		Game.animals[id].out = {"x": c.node.position.x, "z": c.node.position.z, "rot": c.node.rotation.y}


## The horse waiting within reach of the farmer ("" for none), for the Send home button.
func horse_near() -> String:
	if player.ride or not player.visible or hud.is_modal_open() or _sleeping or _on_trip or (build and build.active) or (fishing and fishing.busy()):
		return ""
	for id in _away:
		if not _away[id].go and herd_of(id).critters.has(id) and _flat(player.global_position - herd_of(id).position_of(id)) < 2.2:
			return id
	return ""


func _horse_button() -> void:
	var id := horse_near()
	hud.set_horse_button("" if id == "" else "Send %s home" % Game.animals[id].name, func(): send_horse_home(id))


## Ride a horse, from its pen or from where it waits: much faster than walking. E hops off.
func ride_horse(id: String) -> void:
	if player.ride or not herd_of(id).critters.has(id):
		return
	var c = herd_of(id).critters[id]
	cancel_jobs()
	player.stop_walking()
	# Swing up from where you stand (a spot you could walk to), facing the way the horse was.
	player.model.rotation.y = c.node.rotation.y
	c.node.visible = false
	Game.animals[id].erase("out")
	_away.erase(id)
	var ride := Node3D.new()
	var h: Node3D = animals.build_horse(id.hash() % 2 == 0)
	h.rotation.y = PI / 2.0 # the ride faces +X
	if h is AnimalRig:
		(h as AnimalRig).part("Saddle", true)
	ride.add_child(h)
	player.mount(ride, Game.HORSE_SPEED, Vector3(0.0, 0.5, 0.0), 0.22)
	ride_kind = "horse"
	_ride_horse = id
	Sfx.play("neigh", -6.0)
	Game.toast.emit("Riding %s. Press E to hop off" % Game.animals[id].name, "horse")


func hop_on() -> void:
	if not Game.has_tractor() or player.ride:
		return
	var rot: float = tractor_node.rotation.y if tractor_node else 0.0
	var at: Vector3 = tractor_node.position if tractor_node else player.global_position
	if tractor_node:
		tractor_node.queue_free()
		tractor_node = null
	_update_truck_blocker()
	cancel_jobs()
	player.stop_walking()
	player.global_position = Vector3(at.x, player.global_position.y, at.z)
	player.model.rotation.y = rot + PI / 2.0
	var ride := TractorScript.new()
	player.mount(ride)
	ride_kind = "tractor"
	Sfx.play("truck", -6.0)
	Game.toast.emit("Driving the tractor. Press E to hop off", "tractor")


## Park the tractor where you are and step off beside it.
func hop_off() -> void:
	if not player.ride:
		return
	if ride_kind == "horse":
		player.mount(null)
		ride_kind = ""
		_leave_horse(_ride_horse)
		_ride_horse = ""
		Sfx.play("pet", -4.0)
		return
	ride_kind = ""
	var th: float = player.model.rotation.y - PI / 2.0
	Game.tractor.x = player.global_position.x
	Game.tractor.z = player.global_position.z
	Game.tractor.rot = th
	player.mount(null)
	refresh_tractor()
	# Step off to the side that's free.
	var side := Vector3(-sin(th), 0, -cos(th))
	for s in [side, -side]:
		var p2: Vector3 = player.global_position + s * 0.85
		if world.find_path(p2, p2).size() > 0 and Game.owned(Game.world_tile(p2)):
			player.global_position = Vector3(p2.x, player.global_position.y, p2.z)
			break
	Sfx.play("door", -6.0)
	save_game()


var _garden_note_at := -100000
var _tractor_note_at := -100000
var tractor_note := "" # the last one, for tests


## A tractor message, at most one every 5 seconds.
func _tractor_note(text: String, icon: String) -> void:
	tractor_note = text
	if Time.get_ticks_msec() - _tractor_note_at < 5000:
		return
	_tractor_note_at = Time.get_ticks_msec()
	Sfx.play("error", -8.0)
	Game.toast.emit(text, icon)


## build-9c: driving up to the granary tips the hopper into it.
func _tractor_unload() -> void:
	if Game.hopper_used() == 0 or world == null:
		return
	var g := Game.done_piece("granary")
	if g.is_empty() or _flat(player.global_position - world.piece_center(g)) > GRANARY_REACH:
		return
	var n := Game.hopper_to_granary()
	if n > 0:
		var c: Vector3 = world.piece_center(g)
		Sfx.play("hay", 0.0)
		Vfx.dust(self, c.lerp(player.global_position, 0.6) + Vector3(0, 0.7, 0), 18, Color("e8c45a"))
		Game.toast.emit("Tipped %d into the granary (%d/%d)" % [n, Game.granary_used(), Game.granary_capacity()], "granary")
		save_game()
	elif Time.get_ticks_msec() - _garden_note_at > 8000:
		_garden_note_at = Time.get_ticks_msec()
		Game.toast.emit("The granary is full: upgrade it, or load the truck from it", "granary")


const GRANARY_REACH := 2.9


## While you drive: the attachment works the 3 crop tiles under its bar (behind the tractor).
## Big fields only (build 7j): gardens are hand work.
func _tractor_work() -> void:
	_tractor_unload()
	var att: String = Game.tractor.get("att", "")
	if att == "":
		return
	var th: float = player.model.rotation.y - PI / 2.0
	var fwd := Vector3(cos(th), 0, -sin(th))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var bar: Vector3 = player.global_position - fwd * 0.85
	var item := ""
	match att:
		"tiller": item = "hoe"
		"harvester": item = "harvester"
		"plow": item = "hoe" # (it only digs up dead plants)
		"spreader":
			item = "spreader"
			if Game.fertilizer_left() <= 0:
				_tractor_note("Out of fertilizer: buy bags at the machine depot", "fertilizer")
				return
		"seeder":
			var sel := Game.selected_item()
			item = sel if Game.ITEMS.get(sel, {}).has("plants") and Game.count(sel) > 0 else ""
			if item == "":
				for id in Game.hotbar_seeds():
					if Game.count(id) > 0:
						item = id
						break
	if item == "":
		return
	# build-8z: say why it isn't working, instead of driving over the crop in silence.
	var over: Array = [-1, 0, 1].map(func(k): return plot.world_to_tile(bar + side * (k * 0.5))).filter(func(t): return t.x >= 0 and plot.kind_at(t) == "big")
	var ripe_under := over.any(func(t): return plot.is_ripe(t))
	if int(Game.tractor.fuel) <= 0:
		if not over.is_empty():
			_tractor_note("Out of fuel! Hop off (E) and fill the tank with fuel cans", "fuel")
		return
	if ripe_under and att == "harvester" and Game.hopper_used() >= Game.HOPPER_CAP:
		_tractor_note(("The hopper is full (%d). Drive up to the granary to empty it" if Game.granary_capacity() > Game.granary_used() else "The hopper is full (%d). Hop off (E), click the tractor and tip it into the truck") % Game.HOPPER_CAP, "harvester")
		return
	if ripe_under and att == "spreader":
		return
	if att != "plow" and over.any(func(t): return plot.tiles[t].crop == "withered"):
		_tractor_note("These crops are dead: hitch the plow to dig them up" if "plow" in Game.tractor.atts else "These crops are dead. A plow for the tractor digs them up (machine depot)", "plow")
	if ripe_under and att != "harvester":
		_tractor_note("These are ripe: hitch the harvester (hop off, then click the tractor)", "harvester")
	var worked := 0
	for k in [-1, 0, 1]:
		var t: Vector2i = plot.world_to_tile(bar + side * (k * 0.5))
		if t.x < 0:
			continue
		if plot.kind_at(t) == "garden":
			# Gardens are hand work: the tractor only works big fields (and the greenhouse never).
			if Time.get_ticks_msec() - _garden_note_at > 8000:
				_garden_note_at = Time.get_ticks_msec()
				Game.toast.emit("Gardens are hand work: the tractor works big fields", "tractor")
			continue
		if plot.kind_at(t) == "greenhouse":
			continue
		var act: String = plot.action_for(t, item)
		if act == "" or (att == "tiller" and act != "till") or (att == "seeder" and act != "plant") or (att == "plow" and act != "clear") or (att == "spreader" and act != "feed") or (att == "harvester" and act != "harvest"):
			continue
		if plot.use_item(t, item, true) != "":
			worked += 1
			_tile_fx(t, act)
			Game.tractor.fuel = int(Game.tractor.fuel) - 1
			if int(Game.tractor.fuel) <= 0:
				Game.toast.emit("Out of fuel! Hop off (E) and fill it up with fuel cans", "fuel")
				break
	if worked > 0:
		_refresh_markers()


func open_journal() -> void:
	if title_layer or _sleeping or _on_trip or hud.is_modal_open() or (build and build.active):
		return
	var p := JournalPanelScript.new()
	p.closed.connect(close_panels)
	hud.open_modal(p)
	player.input_enabled = false


## Rest at the house or on a bench: an hour, a quarter of your max energy, once a day.
func rest_at(pos: Vector3) -> void:
	var why := Game.rest_block()
	if why != "":
		Sfx.play("error", -6.0)
		Game.toast.emit(why, "bench")
		return
	player.face_toward(pos)
	await hud.fade_to(0.6, "Resting...", 0.4)
	var got := Game.rest()
	await get_tree().create_timer(0.5).timeout
	await hud.fade_to(0.0, "", 0.4)
	Vfx.float_text(self, player.global_position + Vector3(0, 1.4, 0), "+%d energy" % got)
	Game.toast.emit("A good rest: +%d energy (it's %s)" % [got, Game.time_text()], "bench")


## "Go to bed?" before the day ends (a stray click on the door shouldn't skip the evening).
func ask_bed() -> void:
	if hud.is_modal_open() or _sleeping:
		return
	var p := ConfirmPanelScript.new()
	p.title = "Go to bed?"
	p.text = ("It's only %s. " if Game.hour() < 18.0 else "It's %s. ") % Game.time_text(Game.minutes) \
		+ "Sleeping ends the day; you'll wake up at 6 AM with full energy."
	p.yes_text = "Sleep"
	p.yes_icon = "bed"
	p.confirmed.connect(func():
		close_panels()
		sleep(false))
	p.closed.connect(close_panels)
	hud.open_modal(p)
	player.input_enabled = false


func open_kitchen() -> void:
	var p := KitchenPanelScript.new()
	p.closed.connect(func():
		close_panels()
		save_game())
	hud.open_modal(p)
	player.input_enabled = false


func open_house() -> void:
	var p := HousePanelScript.new()
	p.closed.connect(close_panels)
	p.sleep_requested.connect(func():
		close_panels()
		sleep(false))
	p.work_requested.connect(func():
		close_panels()
		house_session())
	p.rest_requested.connect(func():
		close_panels()
		rest_at(house_door))
	p.cook_requested.connect(func():
		close_panels()
		open_kitchen())
	p.inside_requested.connect(func():
		close_panels()
		enter_house())
	hud.open_modal(p)
	player.input_enabled = false


## One session on the house upgrade (the first one lays out the materials).
func house_session() -> void:
	var nxt := Game.next_house()
	if nxt.is_empty():
		return
	var h: Dictionary = Game.layout.house
	var nm := str(nxt.name).to_lower()
	# Materials go in as you have them; each session needs its share.
	if not Game.layout.has("house_site"):
		Game.layout["house_site"] = {"delivered": {}, "stocked": false}
	var site: Dictionary = Game.layout.house_site
	if Game.house_work() < 0:
		h["up"] = 0
		world.refresh_house()
	var dropped := {}
	if not site.get("stocked", false):
		dropped = Game.site_drop_off(site, nxt.cost)
		if not dropped.is_empty():
			var left := Game.site_missing(site, nxt.cost)
			Game.toast.emit("Dropped off %s for the %s" % [Game.cost_text(dropped), nm] + (": all there!" if left.is_empty() else ". Still needs %s" % Game.cost_text(left)), "lumber")
	if int(h.up) >= Game.site_sessions_ready(site, nxt.cost, int(nxt.sessions)):
		Sfx.play("error", -6.0)
		if not dropped.is_empty():
			save_game()
			return
		Game.toast.emit("The %s needs %s more before the next session" % [nm, Game.cost_text(Game.site_missing(site, nxt.cost))], "lumber")
		save_game()
		return
	if Game.hour() >= 22.0:
		Game.toast.emit("Too late to start building. It'll keep till morning", "moon")
		save_game()
		return
	if not Game.use_energy(Game.BUILD_ENERGY):
		Game.toast.emit("Too tired to build. Time for bed?", "bed")
		save_game()
		return
	var c: Vector3 = Game.tile_world(h.x, h.z)
	await _hammer_at(c, 3)
	Game.advance_minutes(Game.BUILD_MINUTES)
	h["up"] = int(h.up) + 1
	if int(h.up) >= int(nxt.sessions):
		h["level"] = Game.house_level() + 1
		Game.layout.erase("house_site")
		h.erase("up")
		world.refresh_house()
		main_season_adopt()
		Vfx.sparkle(self, c + Vector3(0, 1.2, 0), Color("ffe27a"), 34)
		Sfx.play("chores_done", -2.0)
		var extra: String = "The hardware store has a bigger bed for it now." if Game.house_level() == 2 else "Your new bedroom: +%d max energy." % Game.FARMHOUSE_ENERGY
		Game.toast.emit("Your %s is finished! %s" % [nm, extra], "cabin")
		Game.energy_changed.emit(Game.energy, Game.max_energy())
	else:
		world.refresh_house()
		main_season_adopt()
		Game.toast.emit("Building the %s: %d of %d done" % [nm, h.up, nxt.sessions], "build")
	save_game()


func open_shed() -> void:
	var p := ShedPanelScript.new()
	p.closed.connect(close_panels)
	p.upgrade_requested.connect(func():
		close_panels()
		upgrade_shed())
	p.repair_requested.connect(func():
		close_panels()
		repair_piece(Game.done_piece("shed")))
	hud.open_modal(p)
	player.input_enabled = false


## A bit of hammering by a building (the farmer can't move meanwhile).
var _hammering := false
var _hammer_shown := false
func _hammer_at(c: Vector3, times: int) -> void:
	_hammering = true
	player.force_tool = "hammer"
	player.input_enabled = false
	for k in times:
		player.do_action(c, "hammer")
		Sfx.play("till", -2.0, 0.3)
		Vfx.dust(self, c + Vector3(randf_range(-0.5, 0.5), 0.4, randf_range(-0.5, 0.5)), 8, Color("c49a66"))
		await get_tree().create_timer(0.45).timeout
	_hammering = false
	player.input_enabled = true


func upgrade_shed() -> void:
	var lvl := Game.shed_level
	if lvl - 1 >= Game.SHED_UPGRADES.size():
		return
	var cost: Dictionary = Game.SHED_UPGRADES[lvl - 1]
	var p := Game.done_piece("shed")
	if not _upgrade_stock(p, cost, "shed"):
		return
	if not Game.use_energy(Game.BUILD_ENERGY):
		Game.toast.emit("Too tired to build. Time for bed?", "bed")
		return
	await _hammer_at(world.piece_center(p), 3)
	Game.advance_minutes(Game.BUILD_MINUTES)
	p.erase("up_site")
	Game.shed_level += 1
	Vfx.sparkle(self, world.piece_center(p) + Vector3(0, 0.8, 0), Color("ffe27a"), 22)
	Sfx.play("chores_done", -2.0)
	Game.toast.emit("Shed upgraded: it holds %d now" % Game.shed_capacity(), "shed")
	save_game()


## build-8f: drop off what you have toward an upgrade. True once it's all there.
func _upgrade_stock(owner: Dictionary, cost: Dictionary, nm: String) -> bool:
	if not owner.has("up_site"):
		owner["up_site"] = {"delivered": {}, "stocked": false}
	# build-8f+: nothing is taken automatically any more: you drop materials off in the
	# building's window (UpgradeMaterials), and Upgrade works once it's all there.
	var left := Game.site_missing(owner.up_site, cost)
	if left.is_empty():
		return true
	Sfx.play("error", -6.0)
	Game.toast.emit("The %s upgrade still needs %s: drop them off in its window" % [nm, Game.cost_text(left)], "lumber")
	return false


func repair_piece(p: Dictionary) -> void:
	if p.is_empty() or not p.get("repair", false):
		return
	var cost: Dictionary = Game.REPAIR[p.kind]
	var nm := str(Game.PIECES[p.kind].name).to_lower()
	var miss := Game.missing_text(cost)
	if miss != "":
		Sfx.play("error", -6.0)
		Game.toast.emit("Repairing the %s needs %s more" % [nm, miss], "lumber")
		return
	if not Game.use_energy(Game.REPAIR_ENERGY):
		Game.toast.emit("Too tired. Time for bed?", "bed")
		return
	Game.spend_cost(cost)
	await _hammer_at(world.piece_center(p), 2)
	Game.advance_minutes(Game.REPAIR_MINUTES)
	p.repair = false
	world.refresh_pieces()
	main_season_adopt()
	Vfx.sparkle(self, world.piece_center(p) + Vector3(0, 0.8, 0), Color("ffe27a"), 16)
	Sfx.play("chores_done", -4.0)
	Game.toast.emit("The %s is good as new" % nm, "build")
	save_game()


# ---------- copper tools ----------
## The grid step pointing away from the farmer through tile t (snapped to an axis).
func _row_dir(t: Vector2i) -> Vector2i:
	var v: Vector3 = plot.tile_center(t) - player.global_position
	if absf(v.x) < 0.05 and absf(v.z) < 0.05:
		v = player.facing_point(1.0) - player.global_position
	return Vector2i(signi(roundi(signf(v.x))), 0) if absf(v.x) > absf(v.z) else Vector2i(0, signi(roundi(signf(v.z))))


## A copper hoe, can or sickle (build-8n) also works the next tiles in a line (same action, no extra energy).
func _copper_row(t: Vector2i, item: String, done: String, d: Vector2i) -> void:
	# build-8r: an upgraded hoe also clears dead plants in a row (copper) or a 3 × 3 square (iron).
	if not item in ["hoe", "can", "sickle"] or Game.tool_level(item) == 0 or not done in ["till", "water", "harvest", "clear"] or d == Vector2i.ZERO:
		return
	# If there's nothing to work ahead (the edge of the field), work the other way instead.
	var ahead := 0
	var behind := 0
	for k in range(1, Game.COPPER_REACH + 1):
		if plot.has_tile(t + d * k) and plot.action_for(t + d * k, item) == done:
			ahead += 1
		if plot.has_tile(t - d * k) and plot.action_for(t - d * k, item) == done:
			behind += 1
	if behind > ahead:
		d = -d
	var extra: Array[Vector2i] = []
	if Game.tool_level(item) >= 2: # iron: the 3 x 3 square
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if dx != 0 or dy != 0:
					extra.append(t + Vector2i(dx, dy))
	else:
		for k in range(1, Game.COPPER_REACH + 1):
			extra.append(t + d * k)
	for t2 in extra:
		if not plot.has_tile(t2) or plot.action_for(t2, item) != done:
			continue
		if plot.use_item(t2, item, true) == done:
			var tt: Vector2i = t2
			_at_impact(plot.fx_delay, func(): _tile_fx(tt, done))
			job_queue.erase(t2)
	_refresh_markers()


## build-8i: the nearest spot beside the truck the farmer can walk to (behind it, either side,
## in front), so a truck parked along a fence can still be used.
func _truck_spot() -> Vector3:
	if not Game.is_blank() or world == null:
		return truck.stand_pos
	var here := player.global_position
	var spots: Array = truck.use_spots()
	spots.sort_custom(func(a, b): return _flat(a - here) < _flat(b - here))
	for s in spots:
		if world.reaches(here, s):
			return s
	return spots[0]


## The parked truck (and trailer) is in the way: walk around it, with room for the farmer.
func _update_truck_blocker() -> void:
	var fwd := Vector3(cos(truck.rotation.y), 0, -sin(truck.rotation.y))
	var trailer := Game.has_trailer()
	var c: Vector3 = truck.park_pos - fwd * (0.8 if trailer else 0.0)
	world.nav_blockers = [[c, Vector2(2.05 if trailer else 1.25, 0.65), truck.rotation.y]]
	if tractor_node:
		world.nav_blockers.append([tractor_node.position, Vector2(0.75, 0.5), tractor_node.rotation.y])
	world._nav_dirty = true


# ---------- coop & barn ----------
## Build mode's Upgrade tool: open the building's own window (Upgrade is its first button).
func open_upgrade(target: Dictionary) -> void:
	if hud.is_modal_open() or _sleeping:
		return
	match str(target.get("kind", "")):
		"house":
			open_house()
		"shed":
			open_shed()
		"coop", "barn", "stable":
			open_home(_piece_by_id(target.get("id", -1)))
		"granary", "tower":
			open_store(_piece_by_id(target.get("id", -1)))


## build-9c: a save from before the water tower: the sprinklers in its big fields are in your bag.
func _sprinklers_back(back: Dictionary) -> void:
	var words := PackedStringArray()
	for id in back:
		words.append("%d %s%s" % [back[id], Game.item_name(id).to_lower(), "" if int(back[id]) == 1 else "s"])
	hud.show_warning("sprinklers", "Sprinklers are for gardens and the greenhouse now, so the %s from your big fields went back in your bag. For big fields: build a water tower, then lay pipes to them (Build → Field → Pipe). The machine depot buys sprinklers back too." % " and ".join(words), "sprinkler_q")


## build-9c: the granary's or water tower's window.
func open_store(p: Dictionary) -> void:
	if p.is_empty():
		return
	var panel := GranaryPanelScript.new()
	panel.piece = p
	panel.closed.connect(func():
		close_panels()
		save_game())
	panel.upgrade_requested.connect(func():
		close_panels()
		upgrade_store(p))
	hud.open_modal(panel)
	player.input_enabled = false


func upgrade_store(p: Dictionary) -> void:
	var cost := Game.piece_upgrade_cost(p)
	var nm := str(Game.PIECES[p.kind].name).to_lower()
	if cost.is_empty() or not _upgrade_stock(p, cost, nm):
		return
	if not Game.use_energy(Game.BUILD_ENERGY):
		Game.toast.emit("Too tired to build. Time for bed?", "bed")
		return
	await _hammer_at(world.piece_center(p), 3)
	Game.advance_minutes(Game.BUILD_MINUTES)
	p.erase("up_site")
	p.level = int(p.get("level", 1)) + 1
	Vfx.sparkle(self, world.piece_center(p) + Vector3(0, 0.8, 0), Color("ffe27a"), 22)
	Sfx.play("chores_done", -2.0)
	world.refresh_irrigation()
	Game.toast.emit("The granary holds %d now" % Game.granary_capacity() if p.kind == "granary" else "The water tower can water %d big fields now" % Game.TOWER_FIELDS[int(p.level) - 1], "build")
	save_game()


func open_home(p: Dictionary) -> void:
	if p.is_empty():
		return
	if Game.first_waiting(p):
		open_first_animals(p)
		return
	var panel := HomePanelScript.new()
	panel.piece = p
	panel.closed.connect(close_panels)
	panel.upgrade_requested.connect(func():
		close_panels()
		grow_home(p))
	panel.repair_requested.connect(func():
		close_panels()
		repair_piece(p))
	hud.open_modal(panel)
	player.input_enabled = false


## Make a coop or barn bigger: more room for animals from the ranch.
func grow_home(p: Dictionary) -> void:
	var levels: Array = Game.ROOM[p.kind]
	if int(p.get("level", 1)) >= levels.size():
		return
	var cost: Dictionary = Game.ROOM_UPGRADES[p.kind][int(p.get("level", 1)) - 1]
	if not _upgrade_stock(p, cost, str(Game.PIECES[p.kind].name).to_lower()):
		return
	if not Game.use_energy(Game.BUILD_ENERGY):
		Game.toast.emit("Too tired to build. Time for bed?", "bed")
		return
	await _hammer_at(world.piece_center(p), 3)
	Game.advance_minutes(Game.BUILD_MINUTES)
	p.erase("up_site")
	p.level = int(p.get("level", 1)) + 1
	if Game.settle_loose(p) > 0:
		layout_changed()
	Vfx.sparkle(self, world.piece_center(p) + Vector3(0, 0.8, 0), Color("ffe27a"), 22)
	Sfx.play("chores_done", -2.0)
	Game.toast.emit("The %s has room for %d now. More at the animal ranch" % [str(Game.PIECES[p.kind].name).to_lower(), Game.piece_room(p)], "chicken" if p.kind == "coop" else "cow")
	save_game()
