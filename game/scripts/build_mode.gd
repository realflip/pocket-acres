extends Node
## Build mode for blank-canvas farms: lay out the cabin, road, paths, truck stop and field on a grid.
## Same controls with a mouse or a finger: tap/click to place, drag to paint or resize,
## on-screen Rotate / OK / Cancel. The clock stops while you build.

signal finished

const FIELDS_MAX := Game.GARDENS_MAX
const CLEAR_ENERGY := 4
var TOOLS: Array = [
	["house", "cabin", "Cabin", "Your home (you have one): click somewhere else to move it there. Its door faces the arrow; R or Rotate turns it. Grow it into a cottage by clicking it outside Build mode."],
	["road", "road", "Road", "Paint a dirt road. The truck needs a road from your gate (where the lane comes in, south side) to its stop."],
	["path", "path", "Path", "Paint stepping-stone paths (just for looks and walking). Drag and the stones follow your drag; R or Rotate turns them: up-down, across or slantwise. Click a path you've laid to turn it the way shown."],
	["erase", "bulldoze", "Bulldoze", "Bulldoze roads, paths and decorations (click or drag; decorations give half back). Click a field, pen or building to take it down: it asks first. A building gives back half its materials."],
	["move", "move", "Move", "Click a building, pen or field, then drag it (or click where it goes). A coop, barn or stable brings its whole pen along. Moving a building costs a quarter of its materials, a pen a quarter of its price; fields are free. It asks first, and what you move has to be rebuilt (work only, no new materials) before you can use it again. (To shift a coop inside its own pen, use the Coop tool: that's free.)"],
	["upgrade", "upgrade", "Upgrade", "Click your house, shed, coop, barn or stable to open its window: Upgrade is the first button there."],
	["field", "carrot", "Garden", "Drag on open ground to draw a vegetable garden (2 × 2 up to 3 × 3 squares, which is 6 × 6 crop tiles: four quality sprinklers water all of it; up to %d gardens): turnips, carrots, potatoes, tomatoes, pumpkins, melons. Hand work only. Drag a corner to resize one, or its middle to move it (crops come along). Bulldoze: click a field to take it up." % FIELDS_MAX],
	["bigfield", "wheat", "Big field", "Drag out a big field for wheat, corn, rice and other field crops (%d to %d tiles, each side at least %d; up to %d). The tractor plants and harvests it; by hand it's slow and tiring. Buying land with its crop gives you one too. Drag a corner to resize, the middle to move." % [Game.BIG_FIELD_MIN, Game.BIG_FIELD_MAX, Game.BIG_FIELD_SIDE, Game.BIG_FIELDS_MAX]],
	["fieldfence", "pen", "Field fence", "Click near a side of a big field to put a fence along it, or take it away again (free). Big fields start open so the tractor can drive in: fence only the sides you want."],
	["pipe", "pipe", "Pipe", "Underground pipe (%d coins a tile): click or drag from your water tower to a big field. It runs under anything on your land. Start on a pipe you've laid to take it up again (half back). Blue has water, grey isn't joined to a finished water tower." % Game.PIPE_PRICE],
	["pen", "pen", "Pen", "Drag on open ground to draw a pen (at least %d × %d, up to %d tiles): %d coins, with its own gate, trough and feeder. On its own a pen keeps 2 animals of any kind; for more, give it a building. Each pen takes one building: a coop (hens, ducks), barn (cows, sheep) or stable (horses). Animals need room: 1 tile per hen or duck, 2 per sheep, 3 per cow, 4 per horse. Drag a corner to resize, the middle to move (its building comes along). The buttons beside this one change a pen you've built: its Shape, Gate, Trough and Feeder." % [Game.PEN_MIN, Game.PEN_MIN, Game.PEN_MAX, Game.PEN_PRICE]],
	["penshape", "pen_shape", "Shape", "Give a pen any shape (free). Click or drag on grass right next to a pen to add tiles to it; click or drag on tiles along its fence to take them away. Up to %d tiles in all." % Game.PEN_MAX],
	["pengate", "gate", "Gate", "Move a pen's gate (free): click any green strip along the fence and the gate goes there. Green shows every place it can go. (To set a gate to Auto, Open or Closed, click it when you're not in Build mode.)"],
	["pentrough", "trough", "Trough", "Move a pen's water trough (free): click a tile inside the pen. It stands against the nearest fence; R or Rotate turns it."],
	["penfeeder", "feeder", "Feeder", "Move a pen's hay feeder (free): click a tile inside the pen. It stands against the nearest fence; R or Rotate turns it."],
	["coop", "coop", "Coop", "Chicken coop blueprint (needs a pen): place it inside the pen, then build it yourself (%s, %d sessions). Then choose who moves in: 2 hens or 2 ducks. R or Rotate turns it; click it to pick it up and move it." % [Game.cost_text(Game.PIECES.coop.cost), Game.PIECES.coop.sessions]],
	["shed", "shed", "Shed", "Storage shed blueprint: anywhere on your land. Build it yourself (%s, %d sessions), then keep crops, eggs, milk, hay, lumber and stone in it (building sites use the lumber and stone in it for you). R or Rotate turns it; click it to pick it up and move it." % [Game.cost_text(Game.PIECES.shed.cost), Game.PIECES.shed.sessions]],
	["greenhouse", "greenhouse", "Greenhouse", "Greenhouse blueprint (4 × 4): anywhere on your land. Build it yourself (%s, %d sessions); any crop grows inside in any season. Unlocks in autumn of your first year. Glass is at the hardware store." % [Game.cost_text(Game.PIECES.greenhouse.cost), Game.PIECES.greenhouse.sessions]],
	["stable", "stable", "Stable", "Stable blueprint (needs a pen): against the pen's fence or inside it, door opening into the pen (R turns it). Build it yourself (%s, %d sessions); then buy horses at the animal ranch. Click one to ride it." % [Game.cost_text(Game.PIECES.stable.cost), Game.PIECES.stable.sessions]],
	["well", "well", "Well", "Well: anywhere on your land (%s, 1 session). Fill your watering can at it, so build one near your fields." % Game.cost_text(Game.PIECES.well.cost)],
	["silo", "silo", "Silo", "Silo blueprint: anywhere on your land. Build it yourself (%s, %d sessions). Holds %d hay and tops up the hay feeder every night." % [Game.cost_text(Game.PIECES.silo.cost), Game.PIECES.silo.sessions, Game.SILO_CAP]],
	["granary", "granary", "Granary", "Granary blueprint (3 × 3): anywhere on your land. Build it yourself (%s, %d sessions). It holds %d big-field crops, more with upgrades. Drive the tractor up to it to empty the hopper; load the truck from it; the mill takes its wheat from it." % [Game.cost_text(Game.PIECES.granary.cost), Game.PIECES.granary.sessions, Game.GRANARY_CAPS[0]]],
	["tower", "watertower", "Water tower", "Water tower blueprint (2 × 2): anywhere on your land. Build it yourself (%s, %d sessions), then lay pipes from it (Field → Pipe). It waters %d big fields every morning, more with upgrades." % [Game.cost_text(Game.PIECES.tower.cost), Game.PIECES.tower.sessions, Game.TOWER_FIELDS[0]]],
	["preserves", "preserves", "Preserves jar", "Preserves jar (%d coins, paid when you place it): %s" % [Game.PIECES.preserves.price, Game.PIECES.preserves.rule]],
	["mill", "mill", "Mill", "Mill (%d coins, paid when you place it): %s" % [Game.PIECES.mill.price, Game.PIECES.mill.rule]],
	["press", "press", "Cheese press", "Cheese press (%d coins, paid when you place it): %s" % [Game.PIECES.press.price, Game.PIECES.press.rule]],
	["oven", "oven", "Bakery oven", "Bakery oven (%d coins, paid when you place it): %s" % [Game.PIECES.oven.price, Game.PIECES.oven.rule]],
	["churn", "churn", "Butter churn", "Butter churn (%d coins, paid when you place it): %s" % [Game.PIECES.churn.price, Game.PIECES.churn.rule]],
	["oilpress", "oilpress", "Oil press", "Oil press (%d coins, paid when you place it): %s" % [Game.PIECES.oilpress.price, Game.PIECES.oilpress.rule]],
	["hive", "hive", "Beehive", "Beehive (%d coins, paid when you place it): %s" % [Game.PIECES.hive.price, Game.PIECES.hive.rule]],
	["ciderpress", "ciderpress", "Cider press", "Cider press (%d coins, paid when you place it): %s" % [Game.PIECES.ciderpress.price, Game.PIECES.ciderpress.rule]],
	["smokehouse", "smokehouse", "Smokehouse", "Smokehouse (%d coins, paid when you place it): %s" % [Game.PIECES.smokehouse.price, Game.PIECES.smokehouse.rule]],
	["sawmill", "sawmill", "Sawmill", "Sawmill (%d coins, paid when you place it): %s" % [Game.PIECES.sawmill.price, Game.PIECES.sawmill.rule]],
	["loom", "loom", "Loom", "Loom (%d coins, paid when you place it): %s" % [Game.PIECES.loom.price, Game.PIECES.loom.rule]],
	["barn", "barn", "Barn", "Barn blueprint (needs a pen): against the pen's fence or inside it, door opening into the pen, then build it yourself (%s, %d sessions). Then choose who moves in: a cow or a sheep. R or Rotate turns it." % [Game.cost_text(Game.PIECES.barn.cost), Game.PIECES.barn.sessions]],
	["deco_flowers", "flowers", "Flowers", "Flower bed: %d coins a tile. Click or drag to plant; Bulldoze takes it up (half back)." % Game.DECOR.flowers.price],
	["deco_hedge", "hedge", "Hedge", "A little clipped hedge: %d coins a tile. Click or drag." % Game.DECOR.hedge.price],
	["deco_bench", "bench", "Bench", "A garden bench: %d coins. R or Rotate turns it." % Game.DECOR.bench.price],
	["deco_lamp", "lamp", "Lamp post", "A lamp post that lights up at night: %d coins." % Game.DECOR.lamp.price],
	["deco_scarecrow", "scarecrow", "Scarecrow", "A friendly scarecrow: %d coins." % Game.DECOR.scarecrow.price],
	["deco_birdbath", "birdbath", "Birdbath", "A stone birdbath: %d coins." % Game.DECOR.birdbath.price],
	["deco_sapling", "sapling", "Tree", "An ornamental cherry tree: %d coins." % Game.DECOR.sapling.price],
	["deco_apple", "apple", "Apple tree", "An apple tree: %d coins. Apples to pick (click it) in late summer and autumn; the cider press and the bakery oven use them." % Game.DECOR.apple.price],
	["deco_windpump", "windpump", "Windpump", "A tall farm windpump, its wheel turning in the breeze: %d coins." % Game.DECOR.windpump.price],
	["deco_watertower", "watertower", "Toy tower", "A little water tower, just for looks: %d coins. (The one that waters big fields is in Buildings.)" % Game.DECOR.watertower.price],
	["deco_pethouse", "pethouse", "Pet house", "A little house for your pet, with its name over the door: %d coins, one per farm. It naps there at night and when it rains." % Game.DECOR.pethouse.price],
	["pond", "pond", "Duck pond", "Duck pond (2 × 2, %d coins, paid when you place it): %s" % [Game.PIECES.pond.price, Game.PIECES.pond.rule]],
	["paint", "paint", "Paint", "Click your house, barn, coop, shed or stable, pick a colour (you see it on the building as you pick), then Paint: %d coins a coat." % Game.PAINT_PRICE],
	["stop", "truck_stop", "Truck stop", "Click a road tile that connects to your gate."],
	["land", "land", "Land", "Buy more land: click a field for sale, then Buy (just under its price). In summer and autumn you can buy it with its crop standing: it costs more, and the land becomes a big field with the crop on it."],
]

## The toolbar shows these groups; a group with several tools opens a row of them above it.
const GROUPS := [
	["house", "Cabin", "cabin", ["house"]],
	["roads", "Roads", "road", ["road", "path", "erase"]],
	["field", "Field", "field", ["field", "bigfield", "fieldfence", "pipe"]],
	["pen", "Pen", "pen", ["pen", "penshape", "pengate", "pentrough", "penfeeder"]],
	["buildings", "Buildings", "barn", ["coop", "barn", "shed", "silo", "granary", "greenhouse", "stable", "well", "tower"]],
	["machines", "Machines", "mill", ["preserves", "mill", "press", "churn", "oilpress", "oven", "hive", "ciderpress", "smokehouse", "sawmill", "loom"]],
	["decor", "Decor", "flowers", ["deco_flowers", "deco_hedge", "deco_bench", "deco_lamp", "deco_scarecrow", "deco_birdbath", "deco_sapling", "deco_apple", "deco_windpump", "deco_watertower", "deco_pethouse", "pond", "paint", "erase"]],
	["stop", "Truck stop", "truck_stop", ["stop"]],
	["land", "Land", "land", ["land"]],
	["edit", "Edit", "move", ["move", "erase", "upgrade"]],
]

var main: Node
var world: Node3D
var _group_buttons := {}
var _sub_bar: PanelContainer
var _sub_row: HBoxContainer
var active := false
var first_setup := false
var tool := "house"
var house_rot := 0.0
var piece_rot := 0.0
var _moving_id := -1 # a placed building picked up to move
var _remove_id := -1 # a building Erase will take down on the next click
var _remove_press := -1
var _press_n := 0
## build-9a: the pen tools: which way paths and the trough / feeder face, and what's being drawn.
const FIXTURES := {"pentrough": "trough", "penfeeder": "feeder"}
var path_step := 0 # world.path_angle
var _path_turned := false # you pressed R: drags keep that way
var _last_path := Vector2i(-99, -99)
var _side_turn := 0 # R presses for the trough / feeder
var _shape_pen := -1 # the pen being reshaped by this drag, and whether it's adding tiles
var _shape_add := true
var _marks: Node3D # green strips where the gate can go
const PIECE_MAX := {"coop": 4, "barn": 3, "shed": 1, "silo": 1, "greenhouse": 1, "stable": 2, "preserves": 4, "mill": 1, "pond": 2, "press": 2, "well": 4, "granary": 1, "tower": 1, "churn": 2, "oilpress": 2, "hive": 6, "ciderpress": 2, "smokehouse": 2, "oven": 2, "sawmill": 1, "loom": 2}

var _layer: CanvasLayer
var _title: Label
var _hint: Label
var _status: Label
var _goals: Label
var _tool_buttons := {}
var _done_btn: Button
var _actions: HBoxContainer
var _ok_btn: Button
var _rotate_btn: Button
var _cancel_btn: Button
var _put_away_btn: Button # ✕: put the selected tool away (touch has no right-click)
## Buying land: a little Buy / Cancel card that sits just under the parcel's price label.
var _land_pop: PanelContainer
var _land_text: Label
var _land_buy_btn: Button
## Buy the parcel with its crop standing (summer, autumn): it becomes a big field.
var _land_crop_btn: Button
var _land_cancel_btn: Button
var _grid: MeshInstance3D
var _cursor: MeshInstance3D
var _cursor_mat: StandardMaterial3D
var _ghost: Node3D
var _ghost_ok := true
var _pending := Vector2i(-1, -1) # touch: tile chosen, waiting for OK
var _field_preview: MeshInstance3D
var _handles: Array[MeshInstance3D] = [] # 4 per zone: handle i is corner i % 4 of zone i / 4
var _handle_mat: Material
var _mouse := Vector2(-1, -1)
var _hover := Vector2i(-99, -99)
var _down := false
var _drag_start := Vector2i(-1, -1)
var _drag_corner := -1
## Which zone (field or pen, index in its list) is being edited; -1 = drawing a new one.
var _zone_idx := -1
var _painted := {}
var _clock_was := true
var _move_from := Vector2i.ZERO
var _pending_parcel := -1
var _parcel_preview: MeshInstance3D
## Which toolbar group is open (a tool can be in several, like Bulldoze).
var _open_group := ""
## Move tool: "pen" / "field" while dragging one; set when a building was picked up with it.
var _move_mode := ""
var _back_to_move := false
## Move tool picked up the farm's old stone well (a prop, not a built well).
var _moving_old_well := false
## The yes / no question on screen (Bulldoze, Move), or null.
var _confirm: Control = null
const ConfirmPanelScript := preload("res://scripts/confirm_panel.gd")
## Moving a building or pen to a new spot costs this share of its materials / price.
const MOVE_SHARE := 0.25


func _ready() -> void:
	_build_ui()
	Game.coins_changed.connect(func(_c): _refresh_res())
	Game.inventory_changed.connect(_refresh_res)
	_grid = FarmPieces.grid(Game.LAND_SIZE)
	_grid.visible = false
	world.add_child(_grid)
	_cursor = MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.96, 0.05, 0.96)
	_cursor.mesh = cb
	_cursor_mat = StandardMaterial3D.new()
	_cursor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cursor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cursor.material_override = _cursor_mat
	_cursor.visible = false
	world.add_child(_cursor)
	_field_preview = MeshInstance3D.new()
	_field_preview.mesh = BoxMesh.new()
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_preview.material_override = fm
	_field_preview.visible = false
	world.add_child(_field_preview)
	_parcel_preview = MeshInstance3D.new()
	_parcel_preview.mesh = BoxMesh.new()
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1.0, 0.85, 0.35, 0.45)
	_parcel_preview.material_override = pm
	_parcel_preview.visible = false
	world.add_child(_parcel_preview)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color("ffd65a")
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_handle_mat = hm
	_ensure_handles(4)


# ---------- enter / exit ----------
func enter(setup := false) -> void:
	if active:
		return
	active = true
	first_setup = setup
	_clock_was = Game.clock_running
	Game.clock_running = false
	main.player.input_enabled = false
	main.cancel_jobs()
	main.camera.target = null
	main.camera.release()
	main.hud.visible = false
	_layer.visible = true
	_grid.visible = true
	select_tool("house" if Game.layout.house.is_empty() else ("well" if _needs_start_well() else ("road" if not _stop_ok() else "field")))
	_refresh_ui()
	Sfx.play("open", -4.0)


func exit() -> void:
	if not active:
		return
	if not _can_finish():
		Sfx.play("error", -4.0)
		_say(_missing_text())
		return
	_close_ask()
	active = false
	_down = false
	_layer.visible = false
	_grid.visible = false
	_cursor.visible = false
	_field_preview.visible = false
	_parcel_preview.visible = false
	world.show_parcel_labels(false)
	world.show_pipes(false)
	_clear_ghost()
	_refresh_marks()
	for h in _handles:
		h.visible = false
	main.hud.visible = true
	main.player.input_enabled = true
	main.camera.target = main.player
	if first_setup:
		Game.layout.setup_done = true
		first_setup = false
		Game.clock_running = true
	else:
		Game.clock_running = _clock_was
	Sfx.play("close", -4.0)
	finished.emit()


func _can_finish() -> bool:
	if not first_setup:
		return true
	return not Game.layout.house.is_empty() and not _needs_start_well() and _stop_ok() and not Game.fields().is_empty()


## Setup: the farm's old well hasn't been put down yet.
func _needs_start_well() -> bool:
	return first_setup and _start_well().is_empty() and Game.built_wells() == 0


## The old stone well (a prop), or {}.
func _start_well() -> Dictionary:
	for p in Game.layout.get("props", []):
		if p.kind == "well":
			return p
	return {}


## In setup the Well tool puts down (or moves) the old well, free: your water until you build more.
func _start_well_mode() -> bool:
	return (first_setup and Game.built_wells() == 0) or _moving_old_well


func _start_well_problem(t: Vector2i) -> String:
	if not Game.owned(t):
		return "Put the well on your own land."
	if absi(t.x - Game.GATE.x) <= 1 and t.y >= Game.GATE.y - 1:
		return "Keep the gate clear."
	var occ: Dictionary = world.occupancy("", false)
	if occ.has(t) and not _clearable(str(occ[t])) and occ[t] != "well":
		return "Something's in the way (%s)." % occ[t]
	return ""


func _place_start_well(t: Vector2i, asked := false) -> void:
	var why := _start_well_problem(t)
	if why != "":
		_say(why)
		Sfx.play("error", -6.0)
		return
	if _moving_old_well and not asked and not first_setup:
		var go := func():
			tool = "well"
			_moving_old_well = true
			_place_start_well(t, true)
		_ask("Move the old well here?", _cost_sentence({}, ""), "Move", go, "move")
		return
	var was_move := _moving_old_well
	var wp := _start_well()
	var pr: Dictionary = world.prop_at(t)
	if not pr.is_empty() and pr.kind != "well":
		_clear_tiles([t], true)
	if wp.is_empty():
		var next_id := 1
		for q in Game.layout.get("props", []):
			next_id = maxi(next_id, int(q.id) + 1)
		world.add_prop({"id": next_id, "kind": "well", "x": t.x, "z": t.y, "v": 0})
	else:
		world.move_prop(int(wp.id), t)
	_clear_ghost()
	_pending = Vector2i(-1, -1)
	Vfx.dust(world, Game.tile_world(t.x, t.y), 14)
	Sfx.play("door", -2.0)
	main.layout_changed()
	if was_move:
		_moving_old_well = false
		_back_to_move = false
		select_tool("move")
		_say("Moved the old well.")
		return
	if not _stop_ok():
		select_tool("road")
		_say("Your well is in. (Pick the Well tool again to move it.) Now paint a road from the gate, then put a truck stop on it.")
	else:
		_say("Well moved.")
	_refresh_ui()


func _stop_ok() -> bool:
	if world == null:
		return false
	var s: Dictionary = Game.layout.stop
	return not s.is_empty() and world.road_route(Vector2i(s.x, s.z)).size() > 0


func _missing_text() -> String:
	if Game.layout.house.is_empty():
		return "Place your cabin first."
	if _needs_start_well():
		return "Put down your well: it's where you fill the watering can, so near your fields is best."
	if Game.layout.stop.is_empty():
		return "Place a truck stop on a road that reaches your gate."
	if not _stop_ok():
		return "The truck stop isn't connected to your gate by road."
	return "Draw your first field."


# ---------- UI ----------
func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 11
	_layer.visible = false
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)

	var card := UiKit.panel(24, 22)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.position = Vector2(28, 24)
	card.custom_minimum_size = Vector2(520, 0)
	root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(UiKit.icon("build", 40))
	_title = UiKit.label("Build mode", 30)
	top.add_child(_title)
	_hint = UiKit.label("", 20, UiKit.DARK, false)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 480
	v.add_child(_hint)
	_goals = UiKit.label("", 19, UiKit.BROWN, false)
	v.add_child(_goals)
	_status = UiKit.label("", 19, Color("b5571a"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 480
	v.add_child(_status)
	var res := UiKit.label("", 19, UiKit.MUTED, false)
	res.name = "Resources"
	v.add_child(res)

	var bar := UiKit.panel(26, 14)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = -28
	bar.offset_bottom = -28
	root.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	bar.add_child(h)
	for g in GROUPS:
		var gid: String = g[0]
		var tools_in: Array = g[3]
		var b := _tool_button(g[2], g[1])
		b.pressed.connect(func():
			_open_group = gid
			select_tool(tool if tool in tools_in else tools_in[0])
			Sfx.play("select", -4.0))
		h.add_child(b)
		_group_buttons[gid] = b
	# The row of tools for the open group (Roads, Buildings, Machines, Decor).
	_sub_bar = UiKit.panel(20, 10)
	_sub_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_sub_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sub_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub_bar.offset_top = -168
	_sub_bar.offset_bottom = -168
	root.add_child(_sub_bar)
	_sub_row = HBoxContainer.new()
	_sub_row.add_theme_constant_override("separation", 8)
	_sub_bar.add_child(_sub_row)
	for t in TOOLS:
		var id: String = t[0]
		var b := _tool_button(t[1], t[2])
		b.custom_minimum_size = Vector2(88, 92)
		if _size_text(id) != "":
			b.tooltip_text = "%s · %s" % [t[2], _size_text(id).trim_suffix(". ").replace("Size: ", "")]
		b.pressed.connect(func():
			select_tool(id)
			Sfx.play("select", -4.0))
		_sub_row.add_child(b)
		_tool_buttons[id] = b
	var sep := Control.new()
	sep.custom_minimum_size.x = 10
	h.add_child(sep)
	_put_away_btn = UiKit.button("", "tan", 22, "cancel")
	_put_away_btn.custom_minimum_size = Vector2(76, 98)
	_put_away_btn.tooltip_text = "Put the tool away (right-click)"
	_put_away_btn.pressed.connect(put_away)
	h.add_child(_put_away_btn)
	_done_btn = UiKit.button("Done", "green", 26, "check")
	_done_btn.custom_minimum_size = Vector2(150, 98)
	_done_btn.pressed.connect(exit)
	h.add_child(_done_btn)

	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_actions.offset_right = -36
	_actions.offset_bottom = -290
	root.add_child(_actions)
	_rotate_btn = UiKit.button("Rotate", "tan", 22, "rotate")
	_rotate_btn.pressed.connect(rotate_house)
	_actions.add_child(_rotate_btn)
	_cancel_btn = UiKit.button("Cancel", "tan", 22, "cancel")
	_cancel_btn.pressed.connect(_cancel_pending)
	_actions.add_child(_cancel_btn)
	_ok_btn = UiKit.button("Place", "green", 24, "check")
	_ok_btn.pressed.connect(_confirm_pending)
	_actions.add_child(_ok_btn)

	_land_pop = UiKit.panel(18, 12)
	_land_pop.mouse_filter = Control.MOUSE_FILTER_STOP
	_land_pop.visible = false
	root.add_child(_land_pop)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	_land_pop.add_child(lv)
	_land_text = UiKit.label("", 19, UiKit.DARK)
	_land_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_land_text)
	var lh := HBoxContainer.new()
	lh.alignment = BoxContainer.ALIGNMENT_CENTER
	lh.add_theme_constant_override("separation", 12)
	lv.add_child(lh)
	_land_crop_btn = UiKit.button("With crop", "green", 22, "wheat")
	_land_crop_btn.pressed.connect(func(): _buy_pending_parcel(true))
	lh.add_child(_land_crop_btn)
	_land_buy_btn = UiKit.button("Buy", "green", 22, "check")
	_land_buy_btn.pressed.connect(_confirm_pending)
	lh.add_child(_land_buy_btn)
	_land_cancel_btn = UiKit.button("Cancel", "tan", 22, "cancel")
	_land_cancel_btn.pressed.connect(func():
		_cancel_pending()
		_refresh_ui())
	lh.add_child(_land_cancel_btn)


func _tool_button(icon: String, text: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(92, 98)
	b.icon = load("res://ui/icons/%s.png" % icon) if ResourceLoader.exists("res://ui/icons/%s.png" % icon) else null
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.text = text
	b.add_theme_font_override("font", UiKit.font(true))
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_constant_override("icon_max_width", 54)
	return b


func _group_of(id: String) -> Array:
	for g in GROUPS:
		if id in g[3]:
			return g
	return GROUPS[0]


func _style_tool_button(b: Button, sel: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var s := UiKit.box(Color("ffe9a8") if sel else Color("f3e3c8"), Color("f0a529") if sel else Color("d8bd95"), 16, 4 if sel else 3, false, 6)
		if state == "hover" and not sel:
			s.bg_color = Color("faeedb")
		b.add_theme_stylebox_override(state, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, UiKit.DARK)


## "Size: 3 × 3 tiles. " for buildings, so you can plan the space.
func _size_text(id: String) -> String:
	if Game.PIECES.has(id):
		var n := int(Game.PIECES[id].size)
		return "Size: %d × %d tile%s. " % [n, n, "" if n == 1 else "s"]
	if id == "house":
		return "Size: 3 × 3 tiles. "
	if id.begins_with("deco_"):
		return "Size: 1 tile. "
	return ""


func select_tool(id: String) -> void:
	tool = id
	_cancel_pending()
	_drag_corner = -1
	_path_turned = false
	_side_turn = 0
	_shape_pen = -1
	_refresh_marks()
	if id in ["path", "penshape", "pengate", "pentrough", "penfeeder"]:
		_say("")
	_zone_idx = 0 if id == "pen" and not _zone_list().is_empty() else -1
	world.show_parcel_labels(id == "land")
	_pipe_add = -1
	world.show_pipes(id in ["pipe", "tower"])
	if id == "pipe":
		_say("" if not Game.done_piece("tower").is_empty() else "Pipes need a water tower at one end (Buildings → Water tower).")
	if id == "land":
		_say("You have %s coins." % world._fmt(Game.coins))
	elif id in Game.HOMES and Game.pens().is_empty():
		_say("Build a pen first (Pen tool): the %s goes inside it%s." % [str(Game.PIECES[id].name).to_lower(), "" if id == "coop" else " or against its fence, door opening into it"])
	elif id in ["penshape", "pengate", "pentrough", "penfeeder"] and Game.pens().is_empty():
		_say("Draw a pen first (the Pen button beside this one).")
	_refresh_ui()


## What you have to build with: coins and materials (kept current while you build).
func _refresh_res() -> void:
	if _layer == null:
		return
	var res: Label = _layer.find_child("Resources", true, false)
	if res:
		res.text = "Coins %s  ·  Lumber %d  ·  Stone %d  ·  Glass %d  ·  Energy %d" % [world._fmt(Game.coins), Game.count("lumber"), Game.count("stone"), Game.count("glass"), Game.energy]


func _refresh_ui() -> void:
	if tool == "":
		# Nothing in hand (right-click or ✕): no group lit, no sub-bar.
		for gid in _group_buttons:
			_style_tool_button(_group_buttons[gid], false)
		_sub_bar.visible = false
		_hint.text = "Nothing selected: pick something from the bar below."
	else:
		# A tool can be in several groups (Bulldoze): keep whichever one is open.
		var grp := _group_of(tool)
		for g in GROUPS:
			if g[0] == _open_group and tool in g[3]:
				grp = g
		_open_group = grp[0]
		for gid in _group_buttons:
			_style_tool_button(_group_buttons[gid], gid == grp[0])
		var tools_in: Array = grp[3]
		_sub_bar.visible = tools_in.size() > 1
		_sub_row.set_meta("group", grp[0])
		for id in _tool_buttons:
			_tool_buttons[id].visible = id in tools_in
			_style_tool_button(_tool_buttons[id], id == tool)
	_put_away_btn.visible = tool != ""
	for t in TOOLS:
		if t[0] == tool:
			_hint.text = _size_text(tool) + t[3]
	if tool == "well" and _start_well_mode():
		_hint.text = "Your farm's old stone well (free): click where it should go, then OK. You fill the watering can here, so put it near where your fields will be. You can move it until you finish laying out."
	if first_setup:
		_title.text = "Lay out your farm"
		var g := [
			["Place your cabin", not Game.layout.house.is_empty()],
			["Place your well", not _needs_start_well()],
			["Road from the gate + truck stop", _stop_ok()],
			["Draw your first field", not Game.fields().is_empty()],
		]
		var lines := PackedStringArray()
		for x in g:
			lines.append(("✔  " if x[1] else "○  ") + x[0])
		_goals.text = "\n".join(lines)
		_goals.visible = true
	else:
		_title.text = "Build mode"
		_goals.visible = false
	_done_btn.disabled = not _can_finish()
	_refresh_res()
	_ok_btn.visible = tool in ["house", "coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"] and _pending != Vector2i(-1, -1)
	_cancel_btn.visible = _ok_btn.visible
	_ok_btn.text = "Place"
	_ok_btn.disabled = false
	_land_pop.visible = tool == "land" and _pending_parcel >= 0
	if _land_pop.visible:
		var pc: Dictionary = Game.parcels()[_pending_parcel]
		var crop_ok: bool = Game.parcel_crop_on_sale()
		_land_crop_btn.visible = crop_ok
		if crop_ok:
			var cp: int = Game.parcel_crop_price(pc)
			# build-8g+: say what the crop is worth, so you can tell if it pays (Marlon's sticky).
			var crop_nm: String = Game.item_name(Game.CROPS[Game.parcel_crop(pc)].item).to_lower()
			_land_text.text = "%d × %d  ·  with its %s: %s coins\n%d %s to harvest%s, sells for about %s\nor bare land (the crop is lost): %s coins" % [pc.rect.size.x, pc.rect.size.y, Game.parcel_crop(pc), world._fmt(cp), Game.parcel_crop_count(pc), crop_nm, " (ripe now)" if Game.season() == "autumn" else " (half grown)", world._fmt(Game.parcel_crop_value(pc)), world._fmt(pc.price)]
			_land_crop_btn.text = "With crop"
			_land_crop_btn.disabled = Game.coins < cp
			_land_buy_btn.text = "Bare land"
		else:
			_land_text.text = "%d × %d  ·  %s coins" % [pc.rect.size.x, pc.rect.size.y, world._fmt(pc.price)]
			_land_buy_btn.text = "Buy"
		_land_buy_btn.disabled = Game.coins < pc.price
		_place_land_pop()
	_rotate_btn.visible = tool in ["house", "coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"] or tool.begins_with("deco_") or tool == "path" or FIXTURES.has(tool) \
		or (tool == "pen" and not Game.pens().is_empty())
	_update_field_handles()


func _say(text: String) -> void:
	_status.text = text


# ---------- input ----------
func handle_input(event: InputEvent) -> void:
	if _confirm != null:
		if event is InputEventMouseButton and not event.pressed:
			_down = false
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		if _down:
			_drag_to(_tile_under_mouse())
		return
	if event is InputEventMouseButton:
		_mouse = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down = true
				_press(_tile_under_mouse())
			elif _down:
				_down = false
				_release(_tile_under_mouse())
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			put_away()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				rotate_house()
			KEY_ENTER, KEY_KP_ENTER:
				if _pending != Vector2i(-1, -1):
					_confirm_pending()
				else:
					exit()
			KEY_ESCAPE:
				if _pending != Vector2i(-1, -1):
					_cancel_pending()
				else:
					exit()
			KEY_B:
				exit()
		# Number keys pick a toolbar group (letters are for panning the camera).
		var gi: int = 9 if event.keycode == KEY_0 else event.keycode - KEY_1
		if gi >= 0 and gi < GROUPS.size() and gi < 10:
			_open_group = GROUPS[gi][0]
			var tools_in: Array = GROUPS[gi][3]
			select_tool(tool if tool in tools_in else tools_in[0])


func _tile_under_mouse() -> Vector2i:
	if _mouse.x < 0:
		return Vector2i(-99, -99)
	var cam: Camera3D = main.camera
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(_mouse), cam.project_ray_normal(_mouse))
	if hit == null:
		return Vector2i(-99, -99)
	return Game.world_tile(hit)


func _process(delta: float) -> void:
	if not active:
		return
	# Pan the camera with WASD / the joystick while building.
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v.length() > 0.05:
		var cam = main.camera
		var right := Vector3(0.7071, 0, -0.7071)
		var up := Vector3(-0.7071, 0, -0.7071)
		var f: Vector3 = cam._focus + (right * v.x - up * v.y) * delta * cam.zoom * 0.9
		var half := Game.LAND_SIZE * 0.5
		f.x = clampf(f.x, -half, half)
		f.z = clampf(f.z, -half, half)
		cam._focus = f
	var t := _tile_under_mouse()
	if t != _hover:
		_hover = t
		_update_hover()
	if _land_pop.visible:
		_place_land_pop()


## Keep the Buy / Cancel card just under the parcel's "For sale" label as the camera moves.
func _place_land_pop() -> void:
	if _pending_parcel < 0:
		return
	var r: Rect2i = Game.parcels()[_pending_parcel].rect
	var label_at := Vector3(-Game.LAND_SIZE * 0.5 + r.position.x + r.size.x * 0.5, 0.9, -Game.LAND_SIZE * 0.5 + r.position.y + r.size.y * 0.5)
	var cam: Camera3D = main.camera
	if cam.is_position_behind(label_at):
		return
	var sp := cam.unproject_position(label_at)
	var sz := _land_pop.get_combined_minimum_size()
	var vp := _land_pop.get_viewport_rect().size
	# The label is two lines tall (about 90 px at the usual zoom): sit just below it.
	var at := Vector2(sp.x - sz.x * 0.5, sp.y + (85.0 if Game.parcel_crop_on_sale() else 60.0)) # 3 lines with the crop price
	at.x = clampf(at.x, 8.0, vp.x - sz.x - 8.0)
	at.y = clampf(at.y, 8.0, vp.y - sz.y - 140.0)
	_land_pop.position = at


func _update_hover() -> void:
	var t := _hover
	var on := Game.on_land(t)
	_cursor.visible = on and tool in ["road", "path", "erase", "stop", "clear", "penshape"] and _drag_corner < 0
	if _cursor.visible:
		_cursor.position = Game.tile_world(t.x, t.y) + Vector3(0, 0.04, 0)
		var ok := _tile_action_ok(t)
		_cursor_mat.albedo_color = Color(0.5, 0.95, 0.5, 0.45) if ok else Color(1.0, 0.4, 0.35, 0.45)
	if tool == "house" and _pending == Vector2i(-1, -1):
		_show_house_ghost(t)
	if tool in ["coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"] and _pending == Vector2i(-1, -1):
		_show_piece_ghost(t)
	if tool.begins_with("deco_") or tool == "paint":
		_show_decor_ghost(t)
	if tool == "path":
		_show_path_ghost(t)
	if FIXTURES.has(tool):
		_show_fixture_ghost(t)


## Decor: a see-through copy of what you'd place, green where it fits, red where it doesn't.
## Paint: the tile cursor, green over something you can paint.
func _show_decor_ghost(t: Vector2i) -> void:
	_clear_ghost()
	if not Game.on_land(t):
		return
	if tool == "paint":
		var what: String = world.occupancy().get(t, "")
		_cursor.visible = true
		_cursor.position = Game.tile_world(t.x, t.y) + Vector3(0, 0.04, 0)
		_cursor_mat.albedo_color = Color(0.5, 0.95, 0.5, 0.45) if what in ["house", "barn", "coop", "shed", "stable"] else Color(1.0, 0.4, 0.35, 0.45)
		return
	var kind := tool.substr(5)
	var ok: bool = _tile_action_ok(t) and not Game.layout.get("decor", {}).has("%d,%d" % [t.x, t.y]) and Game.coins >= int(Game.DECOR[kind].price)
	_ghost_ok = ok
	_ghost = FarmPieces.ornament(kind, t.x * 97 + t.y * 13)
	FarmPieces.ghostify(_ghost, ok)
	_ghost.position = Game.tile_world(t.x, t.y)
	_ghost.rotation.y = piece_rot
	world.add_child(_ghost)


# ---------- press / drag / release ----------
func _press(t: Vector2i) -> void:
	_painted.clear()
	_press_n += 1
	_drag_start = t
	if tool.begins_with("deco_"):
		_paint(t)
		return
	if tool == "paint":
		_repaint(t)
		return
	match tool:
		"house":
			if not Game.on_land(t):
				return
			_show_house_ghost(t)
			if main.touch.enabled:
				_pending = t # wait for OK
				_refresh_ui()
			elif _ghost_ok:
				_place_house(t)
			else:
				_say(_house_problem(t))
				Sfx.play("error", -6.0)
		"road", "path", "erase":
			_last_path = Vector2i(-99, -99)
			_paint(t)
		"penshape":
			_shape_press(t)
		"pengate":
			_gate_press(t)
		"pentrough", "penfeeder":
			_fixture_press(t)
		"stop":
			_place_stop(t)
		"clear":
			_clear(t)
		"land":
			_pick_parcel(t)
		"move":
			_move_press(t)
		"upgrade":
			_upgrade_press(t)
		"fieldfence":
			_fence_press(t)
		"pipe":
			_pipe_add = -1
			_pipe_tile(t)
		"field", "bigfield", "pen":
			var cn := _corner_near()
			_drag_corner = cn.y
			if cn.x >= 0:
				_zone_idx = cn.x
			else:
				var zi := _zone_at(t)
				if zi >= 0:
					_zone_idx = zi
					_drag_corner = 4 # move the whole zone
					_move_from = t
				else:
					_zone_idx = -1 # draw a new one
			_update_field_handles()
		"coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom":
			if not Game.on_land(t):
				return
			if _moving_id < 0:
				var hit: Dictionary = world.piece_at(t)
				if not hit.is_empty() and hit.kind == tool:
					_moving_id = int(hit.id)
					piece_rot = float(hit.rot)
					_say("Moving your %s: click where it should go (right-click to cancel)." % str(Game.PIECES[tool].name).to_lower())
					Sfx.play("select", -4.0)
					return
			_show_piece_ghost(t)
			if main.touch.enabled:
				_pending = t
				_refresh_ui()
			elif tool == "well" and _start_well_mode():
				_place_start_well(t)
			elif _ghost_ok:
				_place_piece(t)
			else:
				_say(_piece_problem(tool, _piece_origin(tool, t), piece_rot))
				Sfx.play("error", -6.0)


func _drag_to(t: Vector2i) -> void:
	if tool.begins_with("deco_"):
		_paint(t)
		return
	match tool:
		"road", "path", "erase":
			_paint(t)
		"penshape":
			_shape_tile(t)
		"pipe":
			_pipe_tile(t)
		"house":
			if main.touch.enabled and Game.on_land(t):
				_pending = t
				_show_house_ghost(t)
		"field", "bigfield", "pen":
			_show_field_preview(_field_rect_for_drag(t))
		"move":
			if _move_mode != "":
				_show_field_preview(_field_rect_for_drag(t))
		"coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom":
			if main.touch.enabled and Game.on_land(t):
				_pending = t
				_show_piece_ghost(t)


func _release(t: Vector2i) -> void:
	if tool == "penshape":
		_shape_pen = -1
	if tool == "pen" and _drag_corner == 4 and t == _move_from and _zone_idx >= 0 and _zone_idx < Game.pens().size():
		# A click (no drag) on the pen's fence: put the gate there.
		var pen: Dictionary = Game.pens()[_zone_idx]
		var cells := Game.pen_cells(pen)
		var edge: bool = world.DIRS.any(func(d): return not cells.has(t + d))
		_field_preview.visible = false
		_drag_corner = -1
		if edge:
			_set_gate(_zone_idx, t)
		else:
			_say("Drag the middle to move the pen. To move its gate, trough or feeder, or change its shape, use the buttons beside Pen.")
		_update_field_handles()
		_painted.clear()
		_refresh_ui()
		return
	if tool in ["field", "bigfield", "pen"] or (tool == "move" and _move_mode != ""):
		var r := _field_rect_for_drag(t)
		_field_preview.visible = false
		if tool == "move" and (r.size == Vector2i.ZERO or r == _field_rect()):
			_say("Drag it to where it should go.")
		elif r.size != Vector2i.ZERO:
			_apply_field(r)
		_drag_corner = -1
		_move_mode = ""
		_update_field_handles()
	_painted.clear()
	_refresh_ui()


## The side of tile t nearest the pointer (index in world.DIRS), among those in `sides`.
func _side_near(t: Vector2i, sides: Array) -> int:
	var hit = null
	if _mouse.x >= 0:
		var cam: Camera3D = main.camera
		hit = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(_mouse), cam.project_ray_normal(_mouse))
	if hit == null or sides.is_empty():
		return sides[0] if not sides.is_empty() else 0
	var off: Vector3 = hit - Game.tile_world(t.x, t.y)
	var best: int = sides[0]
	for s in sides:
		if off.x * world.DIRS[s].x + off.z * world.DIRS[s].y > off.x * world.DIRS[best].x + off.z * world.DIRS[best].y:
			best = s
	return best


## The places pen k's gate can go: [[tile, side], ...].
func _gate_spots(k: int) -> Array:
	var pen: Dictionary = Game.pens()[k]
	var pp: Dictionary = world.pen_parts(pen)
	var occ: Dictionary = world.occupancy("pen:%d" % int(pen.id))
	var under := {}
	for p in Game.layout.get("pieces", []):
		for t in world.piece_tiles(p):
			under[t] = true
	var out := []
	for t in pp.cells:
		for s in 4:
			if not pp.cells.has(t + world.DIRS[s]) and world.gate_spot_ok(pen, t, world.DIRS[s], occ, pp.doors, under) \
					and not (t == pp.trough_tile and pen.has("trough_at")) and not (t == pp.feeder_tile and pen.has("feeder_at")):
				out.append([t, s])
	return out


## Gate tool: light up every place a gate can go.
func _refresh_marks() -> void:
	if _marks:
		_marks.queue_free()
		_marks = null
	if not active or tool != "pengate":
		return
	_marks = Node3D.new()
	_marks.name = "GateMarks"
	world.add_child(_marks)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.35, 0.95, 0.4, 0.75)
	for k in Game.pens().size():
		var pp: Dictionary = world.pen_parts(Game.pens()[k])
		for g in _gate_spots(k):
			if g[0] == pp.gate_in and world.DIRS[g[1]] == pp.gate_dir:
				continue # it's there now
			var d: Vector2i = world.DIRS[g[1]]
			FarmPieces._box(_marks, Vector3(0.8, 0.05, 0.3) if d.x == 0 else Vector3(0.3, 0.05, 0.8), Game.tile_world(g[0].x, g[0].y) + Vector3(d.x, 0, d.y) * 0.5 + Vector3(0, 0.05, 0), m)


## Gate tool: a click on (or just outside) a pen's fence puts its gate there.
func _gate_press(t: Vector2i) -> void:
	var k: int = world.pen_index_at(t)
	var sides := []
	if k >= 0:
		var cells := Game.pen_cells(Game.pens()[k])
		sides = range(4).filter(func(s): return not cells.has(t + world.DIRS[s]))
	else:
		# Just outside the fence: the pen tile next to it.
		var near := range(4).filter(func(s): return world.pen_index_at(t + world.DIRS[s]) >= 0)
		if near.is_empty():
			_say("Click a green strip along a pen's fence." if not Game.pens().is_empty() else "Draw a pen first (the Pen button beside this one).")
			Sfx.play("error", -6.0)
			return
		var s: int = _side_near(t, near)
		t += world.DIRS[s]
		k = world.pen_index_at(t)
		sides = [[1, 0, 3, 2][s]]
	if sides.is_empty():
		_say("That's the middle of the pen. Click a green strip along its fence.")
		Sfx.play("error", -6.0)
		return
	var ok: Array = _gate_spots(k).filter(func(g): return g[0] == t).map(func(g): return g[1])
	var want: Array = sides.filter(func(s): return s in ok)
	_zone_idx = k
	_set_gate(k, t, _side_near(t, want if not want.is_empty() else sides))
	_refresh_marks()


# ---------- build-9a: pen shapes, trough and feeder ----------
## Shape tool: the first tile decides: next to a pen = add tiles, along its fence = take away.
func _shape_press(t: Vector2i) -> void:
	_shape_pen = world.pen_index_at(t)
	_shape_add = _shape_pen < 0
	if _shape_add:
		for d in world.DIRS:
			if _shape_pen < 0:
				_shape_pen = world.pen_index_at(t + d)
	if _shape_pen < 0:
		_say("Click right next to a pen to add to it, or a tile along its fence to take it away." if not Game.pens().is_empty() else "Draw a pen first (the Pen button beside this one).")
		Sfx.play("error", -6.0)
		return
	_shape_tile(t)


func _shape_tile(t: Vector2i) -> void:
	if _shape_pen < 0 or _shape_pen >= Game.pens().size() or _painted.has(t):
		return
	var pen: Dictionary = Game.pens()[_shape_pen]
	if Game.pen_has(pen, t) == _shape_add:
		return # nothing to change here
	_painted[t] = true
	var np := _reshaped(pen, t, _shape_add)
	var why := _shape_problem(pen, np, t, _shape_add)
	if why != "":
		_say(why)
		if _painted.size() == 1:
			Sfx.play("error", -6.0)
		_painted.erase(t) # (it may fit later in the same drag)
		return
	if _shape_add:
		_clear_tiles([t], true)
	var was_ok: bool = world.pen_usable(pen)
	Game.layout.pens[_shape_pen] = np
	world.refresh_pen()
	if was_ok and not world.pen_usable(np):
		Game.layout.pens[_shape_pen] = pen
		world.refresh_pen()
		_say("That would block the way from the gate to the trough or feeder.")
		Sfx.play("error", -6.0)
		return
	world.refresh_pieces()
	main.layout_changed()
	Sfx.play("hay" if _shape_add else "plant", -8.0, 0.1, 30)
	_say("Pen: %d of %d tiles." % [Game.pen_area(np), Game.PEN_MAX])


func _reshaped(pen: Dictionary, t: Vector2i, add: bool) -> Dictionary:
	var cells := Game.pen_cells(pen)
	if add:
		cells[t] = true
	else:
		cells.erase(t)
	return Game.pen_with_cells(pen, cells) if not cells.is_empty() else pen


## Why tile t can't be added to / taken from the pen ("" = it can).
func _shape_problem(pen: Dictionary, np: Dictionary, t: Vector2i, add: bool) -> String:
	var cells := Game.pen_cells(np)
	if add:
		if not Game.owned(t):
			return "That's not your land (yet)."
		if not world.DIRS.any(func(d): return Game.pen_has(pen, t + d)):
			return "Add tiles right next to the pen."
		if Game.pen_area(np) > Game.PEN_MAX:
			return "Each pen can be up to %d tiles. Draw another pen for more room." % Game.PEN_MAX
		var occ: Dictionary = world.occupancy("pen:%d" % int(pen.id), false)
		if occ.has(t):
			return "Something's in the way (%s)." % occ[t]
		var stuck := _stuck_prop([t])
		if stuck != "":
			return stuck
	else:
		if not world.DIRS.any(func(d): return not Game.pen_has(pen, t + d)):
			return "Take tiles away from the edge of the pen, not the middle."
		if Game.pen_area(np) < Game.PEN_MIN * Game.PEN_MIN:
			return "A pen needs at least %d tiles." % (Game.PEN_MIN * Game.PEN_MIN)
		var used: int = Game.pen_used(str(int(pen.id)))
		if Game.pen_area(np) < used:
			return "Too small for the animals living here: they need %d tiles." % used
		if not Game.cells_joined(cells):
			return "That would cut the pen in two."
		for f in ["trough_at", "feeder_at"]:
			var at: Array = pen.get(f, [])
			if at.size() == 3 and Vector2i(int(at[0]), int(at[1])) == t:
				return "The %s stands there: move it first." % f.get_slice("_", 0)
		for p in Game.layout.get("pieces", []):
			if t in world.piece_tiles(p):
				return "The %s stands there: move it first." % str(Game.PIECES[p.kind].name).to_lower()
			if p.kind in Game.HOMES and int(p.get("pen", -1)) == int(pen.id) and t == world.piece_door_tile(p):
				return "Leave room in front of the %s door." % str(Game.PIECES[p.kind].name).to_lower()
	# Its building still has to work with the trough, feeder and gate where they'd end up.
	var mine := {}
	for p in Game.layout.get("pieces", []):
		if p.kind in Game.HOMES and int(p.get("pen", -1)) == int(pen.id):
			for pt in world.piece_tiles(p):
				mine[pt] = true
	for p in Game.layout.get("pieces", []):
		if p.kind in Game.HOMES and int(p.get("pen", -1)) == int(pen.id):
			var why := _piece_fits(p, np, Game.layout.pieces, mine)
			if why != "":
				return why
	return ""


## Which side the trough / feeder would stand against on tile t: the fence nearest the pointer,
## turned by however often you pressed R.
func _fixture_side(k: int, t: Vector2i) -> int:
	var cells := Game.pen_cells(Game.pens()[k])
	var sides: Array = range(4).filter(func(s): return not cells.has(t + world.DIRS[s]))
	var s: int = _side_near(t, sides if not sides.is_empty() else range(4))
	var ring := [0, 3, 1, 2] # north, east, south, west: the way R goes round
	return ring[(ring.find(s) + _side_turn) % 4]


func _fixture_problem(what: String, t: Vector2i) -> String:
	var k: int = world.pen_index_at(t)
	if k < 0:
		return "The %s goes inside a pen." % what
	var pen: Dictionary = Game.pens()[k]
	var pp: Dictionary = world.pen_parts(pen)
	if t == pp.gate_in:
		return "Keep the gate clear."
	if pp.doors.any(func(dd): return dd[0] == t):
		return "That's in front of the building's door."
	if t == (pp.feeder_tile if what == "trough" else pp.trough_tile):
		return "The %s is there." % ("feeder" if what == "trough" else "trough")
	for p in Game.layout.get("pieces", []):
		if t in world.piece_tiles(p):
			return "Something's in the way (%s)." % str(Game.PIECES[p.kind].name).to_lower()
		if p.kind == "coop" and t == world.piece_door_tile(p):
			return "Leave room in front of the coop: that's where the eggs are."
	return ""


func _show_fixture_ghost(t: Vector2i) -> void:
	_clear_ghost()
	if world.pen_index_at(t) < 0:
		return
	var what: String = FIXTURES[tool]
	var why := _fixture_problem(what, t)
	_ghost_ok = why == ""
	_ghost = FarmPieces.trough_base() if what == "trough" else FarmPieces.feeder()
	FarmPieces.ghostify(_ghost, _ghost_ok)
	var spot: Dictionary = world.fixture_spot(what, t, _fixture_side(world.pen_index_at(t), t), Game.pen_cells(Game.pens()[world.pen_index_at(t)]))
	_ghost.position = spot.pos + Vector3(0, 0.02, 0)
	_ghost.rotation.y = spot.rot
	world.add_child(_ghost)
	_say(why)


func _fixture_press(t: Vector2i) -> void:
	var what: String = FIXTURES[tool]
	var why := _fixture_problem(what, t)
	if why != "":
		_say(why)
		Sfx.play("error", -6.0)
		return
	var k: int = world.pen_index_at(t)
	var pen: Dictionary = Game.pens()[k]
	# The other one stays exactly where it is (it would otherwise pick a corner again).
	var pp: Dictionary = world.pen_parts(pen)
	var before := pen.duplicate(true)
	var was_ok: bool = world.pen_usable(pen)
	pen["trough_at"] = [pp.trough_tile.x, pp.trough_tile.y, pp.trough_side]
	pen["feeder_at"] = [pp.feeder_tile.x, pp.feeder_tile.y, pp.feeder_side]
	pen[what + "_at"] = [t.x, t.y, _fixture_side(k, t)]
	_clear_ghost()
	world.refresh_pen()
	if was_ok and not world.pen_usable(pen):
		Game.layout.pens[k] = before
		world.refresh_pen()
		_say("You couldn't get to it there. Turn it (R or Rotate) or try another tile.")
		Sfx.play("error", -6.0)
		return
	main.layout_changed()
	Sfx.play("door", -6.0)
	Vfx.dust(world, Game.tile_world(t.x, t.y), 8)
	_say("%s moved. (Click another tile to move it again.)" % what.capitalize())


## Path tool: the stones as they'd lie here.
func _show_path_ghost(t: Vector2i) -> void:
	_clear_ghost()
	if not Game.on_land(t) or _down:
		return
	_ghost_ok = _tile_action_ok(t)
	_ghost = FarmPieces.road_tile("path", t.x * 131 + t.y)
	FarmPieces.ghostify(_ghost, _ghost_ok)
	_ghost.position = Game.tile_world(t.x, t.y) + Vector3(0, 0.05, 0)
	_ghost.rotation.y = world.path_angle(path_step)
	world.add_child(_ghost)


## Remember which way the stones on this tile run (0 isn't written down).
func _turn_path(key: String, step: int) -> void:
	if not Game.layout.has("path_rot"):
		Game.layout["path_rot"] = {}
	if step == 0:
		Game.layout.path_rot.erase(key)
	else:
		Game.layout.path_rot[key] = step


func _set_gate(k: int, t: Vector2i, side := -1) -> void:
	var pen: Dictionary = Game.pens()[k]
	var old: Array = pen.get("gate_at", [])
	for f in ["trough_at", "feeder_at"]:
		var at: Array = pen.get(f, [])
		if at.size() == 3 and Vector2i(int(at[0]), int(at[1])) == t:
			_say("The %s stands there: move it first." % f.get_slice("_", 0))
			Sfx.play("error", -6.0)
			return
	pen["gate_at"] = [t.x, t.y] if side < 0 else [t.x, t.y, side]
	var pp: Dictionary = world.pen_parts(pen)
	if pp.get("gate_in", Vector2i(-99, -99)) != t:
		if old.is_empty():
			pen.erase("gate_at")
		else:
			pen["gate_at"] = old
		_say("The gate can't go there: something's outside that bit of fence, or it's where a door, the trough or the feeder is.")
		Sfx.play("error", -6.0)
		return
	world.refresh_pen()
	main.layout_changed()
	_say("Gate moved. (Click another fence tile to move it again.)")
	Sfx.play("select", -6.0)


# ---------- cabin ----------
func rotate_house() -> void:
	if tool == "pen" and not Game.pens().is_empty():
		if _zone_idx < 0 or _zone_idx >= Game.pens().size():
			_zone_idx = 0
		var pp: Dictionary = world.pen_parts(Game.pens()[_zone_idx])
		var valid: Array = pp.get("gate_sides", [])
		if valid.size() < 2:
			_say("The pen gate can't go on any other side here (fences, buildings or the edge of your land are in the way).")
			Sfx.play("error", -6.0)
			return
		var nxt: int = valid[(valid.find(int(pp.gate_side)) + 1) % valid.size()]
		Game.pens()[_zone_idx]["gate"] = nxt
		Game.pens()[_zone_idx].erase("gate_at")
		world.refresh_pen()
		main.layout_changed()
		_say("The pen gate now faces %s." % ["north", "south", "west", "east"][nxt])
		Sfx.play("select", -6.0)
		return
	if tool == "path":
		path_step = (path_step + 1) % 4
		_path_turned = true
		_show_path_ghost(_hover)
		_say("Stones run %s. Click or drag to lay them; click a path to turn it this way." % ["up and down", "slantwise", "across", "slantwise the other way"][path_step])
		Sfx.play("select", -6.0)
		return
	if FIXTURES.has(tool):
		_side_turn = (_side_turn + 1) % 4
		_show_fixture_ghost(_hover)
		Sfx.play("select", -6.0)
		return
	if tool.begins_with("deco_"):
		piece_rot = wrapf(piece_rot + PI / 2.0, -PI, PI)
		_say("Decorations now face %s." % ["south", "east", "north", "west"][posmod(roundi(piece_rot / (PI / 2.0)), 4)])
		_update_hover()
		Sfx.play("select", -6.0)
		return
	if tool in ["coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"]:
		piece_rot = wrapf(piece_rot + PI / 2.0, -PI, PI)
		_show_piece_ghost(_pending if _pending != Vector2i(-1, -1) else _hover)
		Sfx.play("select", -6.0)
		return
	if tool != "house":
		return
	house_rot = wrapf(house_rot + PI / 2.0, -PI, PI)
	var t := _pending if _pending != Vector2i(-1, -1) else _hover
	_show_house_ghost(t)
	Sfx.play("select", -6.0)


func _show_house_ghost(t: Vector2i) -> void:
	_clear_ghost()
	if not Game.on_land(t):
		return
	_ghost_ok = _house_problem(t) == ""
	if _ghost_ok:
		_say(_clear_tiles(_house_clear_tiles(t), false))
	_ghost = FarmPieces.cabin()
	FarmPieces.ghostify(_ghost, _ghost_ok)
	_ghost.position = Game.tile_world(t.x, t.y)
	_ghost.rotation.y = house_rot
	world.add_child(_ghost)
	# A little arrow showing which way the door faces.
	var arrow := Sprite3D.new()
	arrow.texture = load("res://ui/icons/pointer.png")
	arrow.pixel_size = 0.004
	arrow.rotation = Vector3(-PI / 2.0, 0, 0)
	arrow.position = Vector3(0, 0.08, 2.0)
	arrow.modulate = Color(1, 1, 1, 0.9)
	_ghost.add_child(arrow)


## The cabin's footprint plus the tile in front of its door.
func _house_clear_tiles(t: Vector2i) -> Array:
	var h := {"x": t.x, "z": t.y, "rot": house_rot}
	var out: Array = world.house_tiles(h)
	out.append(Game.world_tile(Game.tile_world(t.x, t.y) + world.house_front(h) * 2.0))
	return out


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null


func _house_problem(t: Vector2i) -> String:
	var h := {"x": t.x, "z": t.y, "rot": house_rot}
	var occ: Dictionary = world.occupancy("house", false)
	var reserved := _truck_spot_tiles()
	var stuck := _stuck_prop(world.house_tiles(h))
	if stuck != "":
		return stuck
	for c in world.house_tiles(h):
		if not Game.owned(c):
			return "That's not your land (yet)."
		if occ.has(c):
			return "Something's in the way (%s)." % occ[c]
		if c in reserved:
			return "That's where the truck is parked."
	var door: Vector3 = Game.tile_world(t.x, t.y) + world.house_front(h) * 2.0
	var dt := Game.world_tile(door)
	if not Game.owned(dt) or occ.get(dt, "road") in ["field", "tree", "rock", "well", "stump", "pen", "coop", "barn"]:
		return "Leave room in front of the door."
	# build-8x: nothing built on the front yard (2 rows of 3 in front; paths are fine). It may
	# reach land you don't own yet (the first cabin): the yard shows once it's all yours.
	for c in world.yard_tiles(h):
		if occ.has(c) and not str(occ[c]) in ["road", "path", "yard"]:
			return "Leave room for the front yard (%s in the way)." % occ[c]
	return ""


func _place_house(t: Vector2i, paid := false) -> void:
	var hs: Dictionary = Game.layout.house
	if not hs.is_empty() and not paid and not first_setup:
		var rot := house_rot
		var mc := _house_move_cost()
		var miss := _cost_missing(mc)
		if miss != "":
			_say("Moving the house costs %s: you're short %s." % [_cost_words(mc), miss])
			Sfx.play("error", -6.0)
			return
		var go := func():
			_pay(mc)
			tool = "house"
			house_rot = rot
			_place_house(t, true)
		_ask("Move your house here?", _cost_sentence(mc, "Everything inside comes along."), "Move", go, "move")
		return
	var moved := not hs.is_empty()
	var cleared := _clear_tiles(_house_clear_tiles(t), true)
	# Keep everything else about the house (its level, an upgrade under way, its paint).
	var nh: Dictionary = hs.duplicate(true)
	nh["x"] = t.x
	nh["z"] = t.y
	nh["rot"] = house_rot
	Game.layout.house = nh
	world.refresh_house()
	_clear_ghost()
	_pending = Vector2i(-1, -1)
	Sfx.play("door", -2.0)
	Vfx.dust(world, Game.tile_world(t.x, t.y), 16)
	_say(cleared)
	if _needs_start_well():
		select_tool("well")
		_say(("%s\n" % cleared if cleared != "" else "") + "Now put down your well (free): it's where you fill the watering can, so near where your fields will go is best.")
	elif first_setup and not _stop_ok():
		select_tool("road")
		_say(("%s\n" % cleared if cleared != "" else "") + "Now paint a road from the edge of your land, then put a truck stop on it.")
	main.layout_changed()
	_refresh_ui()
	if moved and _back_to_move:
		_back_to_move = false
		select_tool("move")
		_say("Moved your house.")


func _confirm_pending() -> void:
	if tool == "land":
		_buy_pending_parcel()
		return
	if _pending == Vector2i(-1, -1):
		return
	if tool == "well" and _start_well_mode():
		_place_start_well(_pending)
		return
	if tool in ["coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"]:
		var why := _piece_problem(tool, _piece_origin(tool, _pending), piece_rot)
		if why != "":
			_say(why)
			Sfx.play("error", -6.0)
			return
		_place_piece(_pending)
		return
	var p := _house_problem(_pending)
	if p != "":
		_say(p)
		Sfx.play("error", -6.0)
		return
	_place_house(_pending)


## Right-click or ✕: first cancel whatever is half done (a spot waiting for OK, a move, a
## Bulldoze); with nothing half done, put the selected tool away (clicks then do nothing).
func put_away() -> void:
	if _busy():
		_down = false
		_drag_corner = -1
		_move_mode = ""
		_field_preview.visible = false
		_cancel_pending()
		_update_field_handles()
		_refresh_ui()
		return
	if tool == "":
		return
	tool = ""
	_down = false
	_zone_idx = -1
	_drag_corner = -1
	world.show_parcel_labels(false)
	_clear_ghost()
	_refresh_marks()
	_cursor.visible = false
	_field_preview.visible = false
	_say("")
	_update_field_handles()
	_refresh_ui()
	Sfx.play("close", -8.0)


func _busy() -> bool:
	return _pending != Vector2i(-1, -1) or _pending_parcel >= 0 or _moving_id >= 0 or _remove_id >= 0 \
		or _moving_old_well or _move_mode != "" or _back_to_move or (_down and _drag_corner >= 0)


func _cancel_pending() -> void:
	_pending = Vector2i(-1, -1)
	_pending_parcel = -1
	_moving_id = -1
	_remove_id = -1
	if _parcel_preview:
		_parcel_preview.visible = false
	_clear_ghost()
	if _ok_btn:
		_ok_btn.visible = false
		_cancel_btn.visible = false
	if _land_pop:
		_land_pop.visible = false
	_moving_old_well = false
	if _back_to_move and tool != "move":
		_back_to_move = false
		tool = "move"
		_refresh_ui()


# ---------- roads & paths ----------
func _truck_spot_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = [] # the truck waits out on the lane until there's a stop
	return out


func _tile_action_ok(t: Vector2i) -> bool:
	if not Game.owned(t):
		return false
	var occ: Dictionary = world.occupancy()
	var what: String = occ.get(t, "")
	match tool:
		"road", "path":
			return what in ["", "road", "path"] or (what == "stop" and tool == "road") or _clearable(what)
		"erase":
			return what in ["road", "path", "decor", "coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"] or _clearable(what)
		"stop":
			return what == "road" and world.road_route(t).size() > 0
		"clear":
			return what in ["tree", "rock", "well"]
	if tool.begins_with("deco_"):
		return what == ""
	return true


func _paint(t: Vector2i) -> void:
	if _painted.has(t) or not Game.on_land(t):
		return
	if not Game.owned(t):
		_painted[t] = true
		_say("That's not your land (yet). Buy it with the Land tool.")
		return
	_painted[t] = true
	var key: String = world.tile_key(t)
	var roads: Dictionary = Game.layout.roads
	var occ: Dictionary = world.occupancy()
	var what: String = occ.get(t, "")
	var decor: Dictionary = Game.layout.decor
	if tool == "erase" and decor.has(key):
		var dk: String = decor[key].kind
		var back: int = int(Game.DECOR[dk].price) / 2
		decor.erase(key)
		Game.add_coins(back)
		world.refresh_ornaments()
		_say("Took up the %s: +%d coins." % [str(Game.DECOR[dk].name).to_lower(), back])
		Sfx.play("plant", -8.0, 0.1, 30)
		main.layout_changed()
		return
	if tool.begins_with("deco_"):
		var kind := tool.substr(5)
		var price: int = Game.DECOR[kind].price
		if what != "" or decor.has(key):
			if what != "decor":
				_say("Decorations go on open ground (not on roads, fields or buildings).")
			return
		var keep_clear: Array = [Game.world_tile(main.house_door), Game.world_tile(main.truck.stand_pos), Game.GATE]
		for q in Game.pens():
			keep_clear.append(world.pen_parts(q).gate_out)
		if t in keep_clear:
			_say("Keep that spot clear: it's the way in (a door, a gate or the truck).")
			Sfx.play("error", -6.0)
			return
		var cap := int(Game.DECOR[kind].get("max", 0))
		if cap > 0 and decor.values().filter(func(d): return str(d.kind) == kind).size() >= cap:
			_say("You already have a %s (one per farm). Bulldoze it first to move it." % str(Game.DECOR[kind].name).to_lower())
			Sfx.play("error", -6.0)
			return
		if Game.coins < price:
			_say("A %s costs %d coins." % [str(Game.DECOR[kind].name).to_lower(), price])
			Sfx.play("error", -6.0)
			return
		Game.add_coins(-price)
		decor[key] = {"kind": kind, "rot": piece_rot}
		world.refresh_ornaments()
		Sfx.play("plant", -6.0, 0.15, 30)
		main.layout_changed()
		return
	if tool == "erase":
		if what == "stop":
			_say("Move the truck stop before removing its road.")
			return
		if what in Game.PIECES and not world.piece_at(t).is_empty():
			_take_down(world.piece_at(t))
			return
		if what == "field":
			if _painted.size() == 1: # a click, not a drag across it
				_remove_field(t)
			return
		if what == "pen":
			if _painted.size() == 1:
				_remove_pen(t)
			return
		if what == "well" and Game.built_wells() == 0:
			_say("That's your only well: build another one first (Buildings → Well).")
			Sfx.play("error", -6.0)
			return
		if _clearable(what):
			_say(_clear_tiles([t], true))
			main.layout_changed()
			_refresh_ui()
			return
		if what in ["coop", "barn", "shed", "silo", "greenhouse", "stable", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"]:
			_take_down(world.piece_at(t))
			return
		if roads.has(key):
			roads.erase(key)
			Game.layout.get("path_rot", {}).erase(key)
			world.refresh_roads()
			Sfx.play("plant", -8.0, 0.1, 30)
		return
	if _clearable(what):
		_say(_clear_tiles([t], true))
		what = ""
	if what in ["house", "field", "pen", "coop", "barn"]:
		return
	if what == "stop":
		return
	# build-9a (tester): which way a path's stones run. A drag lays them along the way you drag,
	# unless you chose a way with R.
	var step := path_step
	if tool == "path":
		if not _path_turned and Vector2i(absi(t.x - _last_path.x), absi(t.y - _last_path.y)) in [Vector2i(1, 0), Vector2i(0, 1)]:
			step = 2 if t.x != _last_path.x else 0
			var lk: String = world.tile_key(_last_path)
			if _painted.size() == 2 and roads.get(lk, "") == "path": # the first tile follows too
				_turn_path(lk, step)
			path_step = step
		_last_path = t
	if roads.get(key, "") == tool and (tool != "path" or int(Game.layout.get("path_rot", {}).get(key, 0)) == step):
		return
	roads[key] = tool
	_turn_path(key, step if tool == "path" else 0)
	world.refresh_roads()
	Sfx.play("till", -10.0, 0.15, 30)
	if _stop_ok() and first_setup:
		_say("")
	main.layout_changed()


# ---------- paint ----------
func _repaint(t: Vector2i) -> void:
	var occ: Dictionary = world.occupancy()
	var what: String = occ.get(t, "")
	var target: Dictionary = {}
	var nm := ""
	if what == "house":
		target = Game.layout.house
		nm = str(Game.HOUSES[Game.house_level() - 1].name).to_lower()
	elif what in ["barn", "coop", "shed", "stable"]:
		target = world.piece_at(t)
		nm = str(Game.PIECES[target.kind].name).to_lower()
	if target.is_empty():
		_say("Click your house, barn, coop, shed or stable to paint it.")
		return
	_open_palette(target, what, nm)


# build-8n (Marlon): pick the colour first (it shows on the building as you pick), pay once.
var palette: Control = null
var palette_buttons := {} # paint index (or "ok"/"cancel") -> Button, for tests


func _refresh_painted(what: String) -> void:
	if what == "house":
		world.refresh_house()
	else:
		world.refresh_pieces()
	main.main_season_adopt()


func _close_palette() -> void:
	if palette and is_instance_valid(palette):
		palette.queue_free()
	palette = null
	palette_buttons.clear()


func _open_palette(target: Dictionary, what: String, nm: String) -> void:
	_close_palette()
	var was := int(target.get("paint", 0))
	var pick := [was]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(Color("fff7e8"), Color("8a5a36"), 16, 4, true, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var title := UiKit.label("Paint your %s" % nm, 22)
	v.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var cost := UiKit.label("", 18, UiKit.MUTED, false)
	var ok := UiKit.button("Paint  ·  %d" % Game.PAINT_PRICE, "green", 20)
	var update := func():
		cost.text = "%s%s" % [Game.PAINTS[pick[0]][0], "  (as it is now)" if pick[0] == was else ""]
		ok.disabled = pick[0] == was or Game.coins < Game.PAINT_PRICE
		for i in Game.PAINTS.size():
			var b: Button = palette_buttons.get(i)
			if b:
				b.modulate = Color(1, 1, 1, 1) if i == pick[0] else Color(1, 1, 1, 0.75)
				b.scale = Vector2.ONE * (1.12 if i == pick[0] else 1.0)
	for i in Game.PAINTS.size():
		var hx: String = Game.PAINTS[i][1]
		if hx == "":
			hx = Game.WALL_HEX.get(target.get("kind", ""), "c9a27a") if what != "house" else "e8dcc8"
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 54)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(Game.PAINTS[i][0])
		b.pivot_offset = Vector2(27, 27)
		var sb := UiKit.box(Color(hx), Color("5a3a22"), 27, 3, false, 0)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		var idx := i
		b.pressed.connect(func():
			pick[0] = idx
			target["paint"] = idx
			_refresh_painted(what)
			Sfx.play("click", -8.0)
			update.call())
		row.add_child(b)
		palette_buttons[i] = b
	v.add_child(cost)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 12)
	v.add_child(brow)
	var cancel := UiKit.button("Cancel", "tan", 20)
	cancel.pressed.connect(func():
		target["paint"] = was
		_refresh_painted(what)
		_close_palette())
	ok.pressed.connect(func():
		if Game.coins < Game.PAINT_PRICE:
			return
		Game.add_coins(-Game.PAINT_PRICE)
		target["paint"] = pick[0]
		_refresh_painted(what)
		Sfx.play("water", -6.0)
		_say("Your %s is %s now." % [nm, str(Game.PAINTS[pick[0]][0]).to_lower()])
		main.layout_changed()
		_close_palette())
	brow.add_child(cancel)
	brow.add_child(ok)
	palette_buttons["ok"] = ok
	palette_buttons["cancel"] = cancel
	_layer.add_child(p)
	palette = p
	update.call()
	# Bottom centre, above the build bar.
	await get_tree().process_frame
	if is_instance_valid(p):
		var vs := get_viewport().get_visible_rect().size
		p.position = Vector2(vs.x * 0.5 - p.size.x * 0.5, vs.y - p.size.y - 230)


# ---------- truck stop ----------
func _place_stop(t: Vector2i) -> void:
	if not Game.on_land(t):
		return
	var roads: Dictionary = Game.layout.roads
	if roads.get(world.tile_key(t), "") != "road":
		_say("Put the truck stop on a road tile.")
		Sfx.play("error", -6.0)
		return
	if world.road_route(t).is_empty():
		_say("This road doesn't reach your gate yet (where the lane comes in, south side).")
		Sfx.play("error", -6.0)
		return
	var route: Array[Vector2i] = world.road_route(t)
	if route.size() < 2:
		_say("Leave at least one road tile between the stop and the gate, so the truck can turn in.")
		Sfx.play("error", -6.0)
		return
	Game.layout.stop = {"x": t.x, "z": t.y}
	world.refresh_stop()
	Sfx.play("truck", -10.0)
	_say("")
	main.layout_changed()
	if first_setup and Game.fields().is_empty():
		select_tool("field")
	_refresh_ui()


# ---------- clearing ----------
func _clear(t: Vector2i) -> void:
	var p: Dictionary = world.prop_at(t)
	if p.is_empty():
		return
	if not Game.use_energy(CLEAR_ENERGY):
		_say("Too tired to clear that today.")
		return
	var pos := Game.tile_world(t.x, t.y)
	world.remove_prop(p.id)
	if p.kind == "tree":
		Game.add_item("lumber", 5)
		Vfx.float_item(world, pos, "lumber", 5)
		Vfx.leaves(world, pos)
		Sfx.play("hay", -2.0)
	else:
		Game.add_item("stone", 4)
		Vfx.float_item(world, pos, "stone", 4)
		Vfx.dust(world, pos, 16, Color("a9a39a"))
		Sfx.play("till", 0.0, 0.2)
	_update_hover()
	_refresh_ui()


# ---------- field ----------
## The zones the current tool draws: your fields, or your animal pens.
func _zone_list() -> Array:
	return Game.pens() if _zone_kind() == "pen" else Game.fields()


## "pen" or "field": what the zone tools (and the Move tool, while dragging one) work on.
func _zone_kind() -> String:
	if tool == "move":
		return _move_mode
	return "pen" if tool == "pen" else "field"


## The zone being edited ({} while drawing a new one).
func _zone() -> Dictionary:
	var l := _zone_list()
	return l[_zone_idx] if _zone_idx >= 0 and _zone_idx < l.size() else {}


## Which zone covers build tile t (-1 = none).
func _zone_at(t: Vector2i) -> int:
	var l := _zone_list()
	for k in l.size():
		if Rect2i(l[k].x, l[k].z, l[k].w, l[k].h).has_point(t) and (_zone_kind() != "pen" or Game.pen_has(l[k], t)):
			return k
	return -1


func _field_rect() -> Rect2i:
	var f: Dictionary = _zone()
	return Rect2i() if f.is_empty() else Rect2i(f.x, f.z, f.w, f.h)


func _corners(r: Rect2i) -> Array[Vector2i]:
	return [r.position, Vector2i(r.end.x, r.position.y), r.end, Vector2i(r.position.x, r.end.y)]


func _corner_world(c: Vector2i) -> Vector3:
	return Vector3(-Game.LAND_SIZE * 0.5 + c.x, 0.2, -Game.LAND_SIZE * 0.5 + c.y)


## Which corner the pointer is on: (zone, corner), or (-1, -1).
func _corner_near() -> Vector2i:
	var cam: Camera3D = main.camera
	var best := Vector2i(-1, -1)
	var best_d := 60.0 # pixels: generous for fingers
	var l := _zone_list()
	for k in l.size():
		var cs := _corners(Rect2i(l[k].x, l[k].z, l[k].w, l[k].h))
		for i in 4:
			var sp := cam.unproject_position(_corner_world(cs[i]))
			var d := sp.distance_to(_mouse)
			if d < best_d:
				best_d = d
				best = Vector2i(k, i)
	return best


func _field_rect_for_drag(t: Vector2i) -> Rect2i:
	if not Game.on_land(t) and not Game.on_land(_drag_start):
		return Rect2i()
	var cur := _field_rect()
	if cur.size == Vector2i.ZERO:
		if not Game.on_land(_drag_start):
			return Rect2i()
		var a := _drag_start
		var b := Vector2i(clampi(t.x, 0, Game.LAND_SIZE - 1), clampi(t.y, 0, Game.LAND_SIZE - 1))
		return Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), Vector2i(absi(a.x - b.x) + 1, absi(a.y - b.y) + 1))
	if _drag_corner == 4:
		return Rect2i(cur.position + (t - _move_from), cur.size) if Game.on_land(t) else Rect2i()
	if _drag_corner < 0:
		return Rect2i()
	# Resize: the opposite corner stays put; this corner follows the pointer (grid lines).
	var cs := _corners(cur)
	var fixed: Vector2i = cs[(_drag_corner + 2) % 4]
	var cam: Camera3D = main.camera
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(_mouse), cam.project_ray_normal(_mouse))
	if hit == null:
		return Rect2i()
	var g := Vector2i(roundi(hit.x + Game.LAND_SIZE * 0.5), roundi(hit.z + Game.LAND_SIZE * 0.5))
	g = Vector2i(clampi(g.x, 0, Game.LAND_SIZE), clampi(g.y, 0, Game.LAND_SIZE))
	var p := Vector2i(mini(fixed.x, g.x), mini(fixed.y, g.y))
	var q := Vector2i(maxi(fixed.x, g.x), maxi(fixed.y, g.y))
	return Rect2i(p, q - p)


## "garden" or "big": the kind of the field being edited, or of a new one (by the tool).
func _field_kind() -> String:
	var f := _zone()
	if not f.is_empty():
		return Game.field_kind(f)
	return "big" if tool == "bigfield" else "garden"


func _count_fields(kind: String) -> int:
	return Game.fields().filter(func(f): return Game.field_kind(f) == kind).size()


func _field_problem(r: Rect2i) -> String:
	if _zone_kind() == "pen":
		return _pen_problem(r)
	if _field_kind() == "big":
		if r.size.x < Game.BIG_FIELD_SIDE or r.size.y < Game.BIG_FIELD_SIDE or r.get_area() < Game.BIG_FIELD_MIN:
			return "A big field needs at least %d tiles (like the smallest land parcel), each side at least %d. Smaller is a garden." % [Game.BIG_FIELD_MIN, Game.BIG_FIELD_SIDE]
		if r.get_area() > Game.BIG_FIELD_MAX:
			return "A big field can be up to %d tiles. Draw another for more room." % Game.BIG_FIELD_MAX
		if _zone_idx < 0 and _count_fields("big") >= Game.BIG_FIELDS_MAX:
			return "That's %d big fields: the most you can have." % Game.BIG_FIELDS_MAX
	else:
		if r.size.x < 2 or r.size.y < 2:
			return "A garden needs to be at least 2 × 2."
		# (A bigger garden from an older save can still be moved, or made smaller.)
		var gs: int = Game.garden_side
		var was := _field_rect().size
		if (r.size.x > gs and r.size.x > was.x) or (r.size.y > gs and r.size.y > was.y) or ((r.size.x > gs or r.size.y > gs) and r.get_area() > was.x * was.y):
			return "A garden can be up to %d × %d (%d × %d crop tiles). For wheat, corn and other field crops, draw a big field (Field → Big field)." % [gs, gs, gs * 2, gs * 2]
		if _zone_idx < 0 and _count_fields("garden") >= FIELDS_MAX:
			return "That's %d gardens: the most you can have for now. Bulldoze one to draw it somewhere else." % FIELDS_MAX
	var occ: Dictionary = world.occupancy("field:%d" % _zone_idx, false)
	var reserved := _truck_spot_tiles()
	var stuck := _stuck_prop(_rect_tiles(r))
	if stuck != "":
		return stuck
	for i in r.size.x:
		for j in r.size.y:
			var t := r.position + Vector2i(i, j)
			if not Game.owned(t):
				return "That's not your land (yet)."
			if occ.has(t):
				return "Something's in the way (%s)." % occ[t]
			if t in reserved:
				return "That's where the truck is parked."
	return ""


func _show_field_preview(r: Rect2i) -> void:
	if r.size == Vector2i.ZERO:
		_field_preview.visible = false
		return
	var ok := _field_problem(r) == ""
	(_field_preview.mesh as BoxMesh).size = Vector3(r.size.x, 0.16, r.size.y)
	_field_preview.position = Vector3(-Game.LAND_SIZE * 0.5 + r.position.x + r.size.x * 0.5, 0.08, -Game.LAND_SIZE * 0.5 + r.position.y + r.size.y * 0.5)
	(_field_preview.material_override as StandardMaterial3D).albedo_color = Color(0.5, 0.95, 0.5, 0.4) if ok else Color(1.0, 0.4, 0.35, 0.4)
	_field_preview.visible = true
	_say("" if ok else _field_problem(r))
	if ok:
		var cl := _clear_tiles(_rect_tiles(r), false)
		var cap: int = Game.PEN_MAX if _zone_kind() == "pen" else (Game.BIG_FIELD_MAX if _field_kind() == "big" else Game.garden_side * Game.garden_side)
		var n_tiles: int = Game.pen_area(_pen_in(r, _drag_corner == 4)) if _zone_kind() == "pen" else r.get_area()
		_say("%d × %d  (%d of %d tiles)" % [r.size.x, r.size.y, n_tiles, cap] + ("   " + cl if cl != "" else ""))


func _apply_field(r: Rect2i, paid := false) -> void:
	if _zone_kind() == "pen":
		_apply_pen(r, paid)
		return
	var p := _field_problem(r)
	if p != "":
		_say(p)
		Sfx.play("error", -6.0)
		return
	var old := _field_rect()
	if r == old:
		return
	if tool == "move" and not paid and _drag_corner == 4 and _zone_idx >= 0 and not first_setup:
		_ask_move("Move this field here?", {}, "Your crops come along.", r, _zone_idx, "field")
		return
	if _drag_corner == 4 and _zone_idx >= 0:
		main.field_move = Vector3(r.position.x - old.position.x, 0, r.position.y - old.position.y)
		main.field_move_index = _zone_idx
	var cleared := _clear_tiles(_rect_tiles(r), true)
	var kind := _field_kind()
	var nf := {"x": r.position.x, "z": r.position.y, "w": r.size.x, "h": r.size.y, "kind": kind}
	var is_new := _zone_idx < 0
	if is_new:
		Game.layout.fields.append(nf)
		_zone_idx = Game.fields().size() - 1
	else:
		Game.layout.fields[_zone_idx] = nf
	world.refresh_field()
	var lost: int = main.layout_changed()
	Sfx.play("till")
	Vfx.dust(world, Vector3(-Game.LAND_SIZE * 0.5 + r.get_center().x, 0.1, -Game.LAND_SIZE * 0.5 + r.get_center().y), 20)
	var noun := "big field" if kind == "big" else "garden"
	_say(("New " + noun if is_new else noun.capitalize()) + ": %d × %d build tiles (%d crop tiles)." % [r.size.x, r.size.y, r.size.x * r.size.y * 4] + ("  %d crops didn't fit and were lost." % lost if lost > 0 else "") + ("  " + cleared if cleared != "" else ""))


func _update_field_handles() -> void:
	var l: Array = _zone_list() if active and tool in ["field", "bigfield", "pen"] else []
	_ensure_handles(l.size() * 4)
	for i in _handles.size():
		var k := i / 4
		var show := k < l.size()
		_handles[i].visible = show
		if show:
			var cs := _corners(Rect2i(l[k].x, l[k].z, l[k].w, l[k].h))
			_handles[i].position = _corner_world(cs[i % 4])
			_handles[i].scale = Vector3.ONE * (1.0 if k == _zone_idx or l.size() == 1 else 0.7)


func _ensure_handles(n: int) -> void:
	while _handles.size() < n:
		var h := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		h.mesh = sm
		h.material_override = _handle_mat
		h.visible = false
		world.add_child(h)
		_handles.append(h)


## Erase tool on a field: take it up (crops on it are lost). You keep at least one.
func _remove_field(t: Vector2i) -> void:
	var k: int = world.field_index_at(t)
	if k < 0:
		return
	if Game.fields().size() <= 1:
		_say("That's your only field. Move or resize it with the Field tool instead.")
		Sfx.play("error", -6.0)
		return
	var f: Dictionary = Game.fields()[k]
	var go := func():
		var kk: int = Game.fields().find(f)
		if kk >= 0:
			_do_remove_field(kk)
	var what := "big field" if Game.field_kind(f) == "big" else "garden"
	_ask("Bulldoze this field?", "The %d × %d %s goes back to grass. Anything growing on it is lost." % [int(f.w), int(f.h), what], "Bulldoze", go, "bulldoze")


func _do_remove_field(k: int) -> void:
	Game.layout.fields.remove_at(k)
	world.refresh_field()
	var lost: int = main.layout_changed()
	Sfx.play("till", -4.0)
	_say("Field taken up." + ("  %d crop%s lost." % [lost, "" if lost == 1 else "s"] if lost > 0 else ""))
	_refresh_ui()


# ---------- buying land ----------
func _pick_parcel(t: Vector2i) -> void:
	if Game.owned(t):
		_say("That's already yours.")
		return
	var pc := Game.parcel_at(t)
	if pc.is_empty():
		_say("That's the lane to the village: it isn't for sale.")
		return
	if not Game.parcel_joins(pc):
		_pending_parcel = -1
		_parcel_preview.visible = false
		_say("Buy a field next to your land first: you couldn't get to this one yet.")
		_refresh_ui()
		return
	_pending_parcel = pc.id
	var r: Rect2i = pc.rect
	(_parcel_preview.mesh as BoxMesh).size = Vector3(r.size.x, 0.5, r.size.y)
	_parcel_preview.position = Vector3(-Game.LAND_SIZE * 0.5 + r.position.x + r.size.x * 0.5, 0.25, -Game.LAND_SIZE * 0.5 + r.position.y + r.size.y * 0.5)
	_parcel_preview.visible = true
	if Game.parcel_crop_on_sale():
		_say("%s field, %d × %d: %s coins with its crop (it becomes a big field), or %s bare. You have %s." % [Game.parcel_crop(pc).capitalize(), r.size.x, r.size.y, world._fmt(Game.parcel_crop_price(pc)), world._fmt(pc.price), world._fmt(Game.coins)])
	else:
		_say("%s field, %d × %d: %s coins. You have %s." % [Game.parcel_crop(pc).capitalize(), r.size.x, r.size.y, world._fmt(pc.price), world._fmt(Game.coins)])
	_refresh_ui()


## with_crop: the crop stays (summer, autumn) and the parcel becomes a big field; else bare land.
func _buy_pending_parcel(with_crop := false) -> void:
	if _pending_parcel < 0:
		return
	var pc: Dictionary = Game.parcels()[_pending_parcel]
	with_crop = with_crop and Game.parcel_crop_on_sale()
	var price: int = Game.parcel_crop_price(pc) if with_crop else int(pc.price)
	if Game.coins < price:
		_say("Not enough coins yet: %s needed." % world._fmt(price))
		Sfx.play("error", -6.0)
		return
	Game.add_coins(-price)
	world.buy_parcel(pc.id, with_crop)
	main.season_fx.adopt(world)
	var r: Rect2i = pc.rect
	Vfx.sparkle(world, Vector3(-Game.LAND_SIZE * 0.5 + r.get_center().x, 0.2, -Game.LAND_SIZE * 0.5 + r.get_center().y), Color("ffe27a"), 24)
	Sfx.play("chores_done", -2.0)
	_cancel_pending()
	main.layout_changed()
	if with_crop:
		var n: int = main.plant_bought_crop(Game.fields().size() - 1, Game.parcel_crop(pc))
		_say("It's yours, %s and all! A %d × %d big field (%d crop tiles). The tractor works it; by hand it's slow going." % [Game.parcel_crop(pc), r.size.x, r.size.y, n])
	else:
		_say("It's yours! %d × %d more land." % [r.size.x, r.size.y])
	_refresh_ui()


# ---------- animal pen ----------
## Pieces shifted by how far the pen moves (the coop and barn come along).
## The pieces with the edited pen's coop / barn / stable shifted by delta (the rest stay put).
func _moved_pieces(delta: Vector2i) -> Array:
	var out := []
	var pid := int(_zone().get("id", -99))
	for p in Game.layout.get("pieces", []):
		var q: Dictionary = p.duplicate()
		if q.kind in Game.HOMES and int(q.get("pen", -1)) == pid:
			q.x += delta.x
			q.z += delta.y
		out.append(q)
	return out


## build-9a: the pen being edited, moved to or resized to box r. A move keeps everything as it is;
## a resize keeps the bits cut out of its shape (but not as holes in the middle).
func _pen_in(r: Rect2i, moving: bool) -> Dictionary:
	var cur := _zone()
	var old := _field_rect()
	if cur.is_empty():
		return {"id": -1, "x": r.position.x, "z": r.position.y, "w": r.size.x, "h": r.size.y}
	var np: Dictionary = cur.duplicate(true)
	if moving:
		var mv := r.position - old.position
		np["x"] = r.position.x
		np["z"] = r.position.y
		for f in ["gate_at", "trough_at", "feeder_at"]:
			if (np.get(f, []) as Array).size() >= 2:
				np[f][0] = int(np[f][0]) + mv.x
				np[f][1] = int(np[f][1]) + mv.y
		return np
	var cells := {}
	for t in _rect_tiles(r):
		if not old.has_point(t) or Game.pen_has(cur, t):
			cells[t] = true
	if cells.size() < r.get_area():
		# Cut-outs that can no longer be reached from outside the box fill in.
		var open := {}
		var queue: Array = _rect_tiles(r).filter(func(t): return not cells.has(t) and (t.x == r.position.x or t.y == r.position.y or t.x == r.end.x - 1 or t.y == r.end.y - 1))
		while not queue.is_empty():
			var t: Vector2i = queue.pop_back()
			if open.has(t) or cells.has(t) or not r.has_point(t):
				continue
			open[t] = true
			for d in world.DIRS:
				queue.append(t + d)
		for t in _rect_tiles(r):
			if not open.has(t):
				cells[t] = true
	return Game.pen_with_cells(np, cells) if not cells.is_empty() else np


func _pen_problem(r: Rect2i) -> String:
	if r.size.x < Game.PEN_MIN or r.size.y < Game.PEN_MIN:
		return "A pen needs to be at least %d × %d." % [Game.PEN_MIN, Game.PEN_MIN]
	var moving := _drag_corner == 4 and _field_rect().size != Vector2i.ZERO
	var pen := _pen_in(r, moving)
	var area := Game.pen_area(pen)
	var cells := Game.pen_cells(pen)
	if area > Game.PEN_MAX:
		return "Each pen can be up to %d tiles. Draw another pen for more room." % Game.PEN_MAX
	var old := _field_rect()
	var cur := _zone()
	if old.size == Vector2i.ZERO:
		if Game.pens().size() >= Game.PENS_MAX:
			return "That's %d pens: the most you can have for now." % Game.PENS_MAX
		if Game.coins < Game.PEN_PRICE:
			return "A pen costs %d coins (you have %d)." % [Game.PEN_PRICE, Game.coins]
	var pid := int(cur.get("id", -1))
	# Its animals need the room: chickens and ducks 1 tile each, sheep 2, cows 3, horses 4.
	if pid >= 0:
		var used: int = Game.pen_used(str(pid))
		if area < used:
			return "Too small for the animals living here: they need %d tiles." % used
	if area < Game.PEN_MIN * Game.PEN_MIN or not Game.cells_joined(cells):
		return "That's too small for this pen's shape."
	var delta := r.position - old.position if moving else Vector2i.ZERO
	var pieces: Array = _moved_pieces(delta) if moving else Game.layout.get("pieces", [])
	# What's in the way: everything except the pen itself and (when moving) its buildings.
	var occ: Dictionary = world.occupancy("pen:%d" % pid, false)
	var mine := {}
	var own: Array = []
	for p in Game.layout.get("pieces", []):
		if pid >= 0 and p.kind in Game.HOMES and int(p.get("pen", -1)) == pid:
			for t in world.piece_tiles(p):
				mine[t] = true
	for p in pieces:
		if pid >= 0 and p.kind in Game.HOMES and int(p.get("pen", -1)) == pid:
			own.append(p)
	for t in cells:
		if not Game.owned(t):
			return "That's not your land (yet)."
		if occ.has(t) and not mine.has(t): # (build-8z: its own barn or stable too, not only a coop)
			return "Something's in the way (%s)." % occ[t]
	var stuck := _stuck_prop(cells.keys())
	if stuck != "":
		return stuck
	for p in own:
		var why := _piece_fits(p, pen, pieces, mine)
		if why != "":
			return why
	return ""


func _apply_pen(r: Rect2i, paid := false) -> void:
	var why := _pen_problem(r)
	if why != "":
		_say(why)
		Sfx.play("error", -6.0)
		return
	var old := _field_rect()
	if r == old:
		return
	var is_new := old.size == Vector2i.ZERO
	if _drag_corner == 4 and not is_new and not paid and not first_setup:
		var homes: Array = Game.pen_homes(str(int(_zone().id)))
		var what := "this pen" if homes.is_empty() else "the %s and its pen" % str(Game.PIECES[homes[0].kind].name).to_lower()
		_ask_move("Move %s here?" % what, _pen_move_cost(_zone()), "The fences, trough, feeder and animals all come along. " + _rebuild_note(homes, true), r, _zone_idx, "pen")
		return
	if _drag_corner == 4 and not is_new:
		Game.layout.pieces = _moved_pieces(r.position - old.position)
	var np := _pen_in(r, _drag_corner == 4 and not is_new)
	var clear_list: Array = Game.pen_cells(np).keys()
	for p in Game.layout.pieces:
		clear_list.append_array(world.piece_tiles(p))
	var cleared := _clear_tiles(clear_list, true)
	if is_new:
		var next_id := 0
		for q in Game.pens():
			next_id = maxi(next_id, int(q.id) + 1)
		np["id"] = next_id
		if not Game.layout.has("pens"):
			Game.layout["pens"] = []
		Game.layout.pens.append(np)
		_zone_idx = Game.pens().size() - 1
		Game.add_coins(-Game.PEN_PRICE)
	else:
		if paid and _drag_corner == 4: # build-9b: its building needs rebuilding, or the pen itself if it has none
			var raised: Array = Game.pen_homes(str(int(np.id))).filter(func(h): return Game.piece_raised(h))
			for h in raised:
				Game.start_rebuild(h)
			if raised.is_empty():
				np["redo"] = {"n": 0, "of": 1}
		Game.layout.pens[_zone_idx] = np
	world.refresh_pen()
	world.refresh_pieces()
	main.layout_changed()
	Sfx.play("hay")
	Vfx.dust(world, Vector3(-Game.LAND_SIZE * 0.5 + r.get_center().x, 0.1, -Game.LAND_SIZE * 0.5 + r.get_center().y), 20)
	var room := "Holds %d tiles' worth of animals: hens and ducks 1 each, sheep 2, cows 3, horses 4." % Game.pen_area(np)
	if is_new:
		_say("Pen ready (-%d coins). Give it one building: a coop (hens, ducks), a barn (cows, sheep) or a stable (horses). To move its gate, trough or feeder, or change its shape, use the buttons beside Pen. %s" % [Game.PEN_PRICE, room] + ("  " + cleared if cleared != "" else ""))
	else:
		_say("Pen: %d × %d. %s" % [r.size.x, r.size.y, room] + ("  " + cleared if cleared != "" else ""))


## Erase tool on an empty pen: take it up (half the price back). A pen with a building
## in it keeps standing: take the building down first.
func _remove_pen(t: Vector2i) -> void:
	var k: int = world.pen_index_at(t)
	if k < 0:
		return
	var q: Dictionary = Game.pens()[k]
	var loose := Game._sum(Game.pen_loose(q))
	if not Game.pen_homes(str(int(q.id))).is_empty():
		_say("Its animals live here: take down (or move) its building first.")
		Sfx.play("error", -6.0)
		return
	var go := func():
		var kk: int = Game.pens().find(q)
		if kk >= 0:
			_do_remove_pen(kk)
	_ask("Bulldoze this pen?", "Its fences, trough and feeder come down; you get %d coins back.%s" % [Game.PEN_PRICE / 2, " Its animals go back to the ranch." if loose > 0 else ""], "Bulldoze", go, "bulldoze")


func _do_remove_pen(k: int) -> void:
	Game.layout.pens.remove_at(k)
	Game.add_coins(Game.PEN_PRICE / 2)
	world.refresh_pen()
	main.layout_changed()
	Sfx.play("plant", -6.0)
	_say("Took the pen down: +%d coins." % (Game.PEN_PRICE / 2))
	_refresh_ui()


# ---------- coop & barn ----------
## Top-left tile of a piece centred (as near as the grid allows) on tile t.
func _piece_origin(kind: String, t: Vector2i) -> Vector2i:
	var n: int = Game.PIECES[kind].size
	return t - Vector2i((n - 1) / 2, (n - 1) / 2)


## The coop / barn / shed you've picked up to move (or {} when placing a new one).
func _existing_piece(kind: String) -> Dictionary:
	for p in Game.layout.get("pieces", []):
		if int(p.id) == _moving_id and p.kind == kind:
			return p
	return {}


func _count_kind(kind: String) -> int:
	return Game.layout.get("pieces", []).filter(func(q): return q.kind == kind).size()


## Is piece p OK with this pen and these pieces? `ignore` = tiles we don't count as in the way.
func _piece_fits(p: Dictionary, pen: Dictionary, pieces: Array, ignore := {}) -> String:
	# Things on the land that building can't just clear away (the old well, while it's your
	# only water) are in the way.
	var stuck := _stuck_prop(world.piece_tiles(p))
	if stuck != "":
		return stuck
	if p.kind in ["shed", "silo", "greenhouse", "preserves", "mill", "press", "well", "pond", "granary", "tower", "churn", "oilpress", "hive", "ciderpress", "smokehouse", "oven", "sawmill", "loom"]:
		var socc: Dictionary = world.occupancy("piece:%d" % int(p.get("id", -1)), false)
		for t in world.piece_tiles(p):
			if not Game.owned(t):
				return "That's not your land (yet)."
			if socc.has(t) and not ignore.has(t):
				return "Something's in the way (%s)." % socc[t]
		var front: Vector2i = world.piece_door_tile(p)
		if p.kind == "greenhouse" and not Game.owned(front):
			return "The greenhouse door would open onto land you don't own. Turn it around (R)."
		if socc.get(front, "") in ["house", "field", "pen", "coop", "barn", "stable"]:
			return "Leave room in front of the %s door." % p.kind
		return ""
	var nm := str(Game.PIECES[p.kind].name).to_lower()
	if pen.is_empty():
		# Which pen it's for: the one a coop sits in, or a barn's / stable's door opens into.
		var probe: Vector2i = Vector2i(p.x, p.z) if p.kind == "coop" else world.piece_door_tile(p)
		var k: int = world.pen_index_at(probe)
		if k < 0 and p.kind == "coop":
			for t in world.piece_tiles(p):
				k = maxi(k, world.pen_index_at(t))
		if k >= 0:
			pen = Game.pens()[k]
	if pen.is_empty():
		if Game.pens().is_empty():
			return "Build a pen first (Pen tool): the animals need somewhere to live."
		return "The coop goes inside a pen." if p.kind == "coop" else "Turn the %s so its door opens into a pen (R or Rotate)." % nm
	var r := Game.pen_cells(pen)
	# One animal building per pen (hens and ducks; cows and sheep; horses).
	for q in pieces:
		if int(q.get("id", -1)) == int(p.get("id", -2)) or not q.kind in Game.HOMES:
			continue
		var qprobe: Vector2i = Vector2i(q.x, q.z) if q.kind == "coop" else world.piece_door_tile(q)
		if r.has(qprobe) and (q.kind == "coop" or not r.has(Vector2i(q.x, q.z))):
			return "This pen has a %s already: one animal building per pen. Draw another pen for it." % str(Game.PIECES[q.kind].name).to_lower()
	# Moving a building with animals: they need the room in the new pen.
	var old: Dictionary = {}
	for q in Game.layout.get("pieces", []):
		if int(q.id) == int(p.get("id", -2)):
			old = q
	if not old.is_empty():
		var need := 0
		var h: Dictionary = Game.piece_herd(old)
		var lo := Game.pen_loose(pen) # (animals already living in that pen)
		for kind in lo:
			h[kind] = int(h.get(kind, 0)) + int(lo[kind])
		for kind in h:
			need += int(Game.SPACE.get(kind, 1)) * int(h[kind])
		if need > Game.pen_area(pen):
			return "Too small for its %d animal%s: they need %d tiles of pen." % [h.values().reduce(func(a, b): return a + b, 0), "" if h.values().reduce(func(a, b): return a + b, 0) == 1 else "s", need]
	var occ: Dictionary = world.occupancy("piece:%d" % int(p.get("id", -1)), false)
	var tiles: Array[Vector2i] = world.piece_tiles(p)
	var parts: Dictionary = world.pen_parts(pen, pieces)
	for t in tiles:
		if not Game.owned(t):
			return "That's not your land (yet)."
	if p.kind == "coop":
		for t in tiles:
			if not r.has(t):
				return "The coop goes inside the pen."
			if t in [parts.trough_tile, parts.feeder_tile, parts.gate_in, parts.barn_door]:
				return "Leave room for the trough, the feeder and the gate."
			for q in pieces:
				if q.get("id", -1) != p.get("id", -2) and t in world.piece_tiles(q):
					return "Something's in the way (%s)." % q.kind
		return ""
	# Barn or stable: against the pen's fence (outside), or inside the pen; either way the door
	# opens into the pen.
	var n_in := 0
	for t in tiles:
		if r.has(t):
			n_in += 1
	if n_in > 0 and n_in < tiles.size():
		return "The %s goes either inside the pen or outside against its fence, not across it." % nm
	if n_in == tiles.size():
		for t in tiles:
			if t in [parts.feeder_tile, parts.trough_tile, parts.gate_in] and not ignore.has(t):
				return "Leave room for the trough, the feeder and the gate."
			for q in pieces:
				if q.get("id", -1) != p.get("id", -2) and t in world.piece_tiles(q):
					return "Something's in the way (%s)." % q.kind
		if Game.pen_area(pen) - tiles.size() < 4:
			return "The pen is too small to fit the %s inside: make it bigger, or put the %s against the fence." % [nm, nm]
	else:
		for t in tiles:
			if occ.has(t) and not ignore.has(t) and (occ[t] != "pen" or _other_pen_has(t, int(pen.get("id", -1)))):
				return "Something's in the way (%s)." % occ[t]
	var door: Vector2i = world.piece_door_tile(p)
	if not r.has(door):
		return "Turn the %s so its door opens into the pen (R or Rotate)." % nm
	if door in [parts.trough_tile, parts.feeder_tile, parts.gate_in]:
		return "The trough, feeder or gate is in front of the %s door." % nm
	for q in pieces:
		if q.kind == "coop" and door in world.piece_tiles(q):
			return "The coop is in front of the %s door." % nm
	return ""


## Is tile t in a pen other than the one with this id?
func _other_pen_has(t: Vector2i, id: int) -> bool:
	for q in Game.pens():
		if int(q.id) != id and Game.pen_has(q, t):
			return true
	return false


func _piece_problem(kind: String, at: Vector2i, rot: float) -> String:
	var old := _existing_piece(kind)
	if old.is_empty() and kind == "greenhouse" and not Game.greenhouse_unlocked():
		return "The greenhouse unlocks in autumn of your first year."
	if old.is_empty() and kind == "press" and Game.done_piece("barn").is_empty():
		return "The cheese press needs milk: build a barn first."
	if old.is_empty() and Game.PIECES[kind].has("price") and Game.coins < int(Game.PIECES[kind].price):
		return "The %s costs %d coins." % [str(Game.PIECES[kind].name).to_lower(), Game.PIECES[kind].price]
	if old.is_empty() and _count_kind(kind) >= int(PIECE_MAX.get(kind, 1)):
		var nm := str(Game.PIECES[kind].name).to_lower()
		return ("You have %d %ss, the most for now." % [PIECE_MAX[kind], nm] if PIECE_MAX[kind] > 1 else "You have a %s already." % nm) + " Click one to pick it up and move it."
	var p := {"id": old.get("id", -1), "kind": kind, "x": at.x, "z": at.y, "rot": rot}
	var pieces: Array = []
	for q in Game.layout.get("pieces", []):
		if int(q.id) != int(old.get("id", -1)):
			pieces.append(q)
	pieces.append(p)
	return _piece_fits(p, {}, pieces)


func _show_piece_ghost(t: Vector2i) -> void:
	_clear_ghost()
	if not Game.on_land(t):
		return
	var at := _piece_origin(tool, t)
	var why := _start_well_problem(t) if tool == "well" and _start_well_mode() else _piece_problem(tool, at, piece_rot)
	_ghost_ok = why == ""
	_ghost = FarmPieces.well() if tool == "well" and _start_well_mode() else world._piece_model(tool)
	FarmPieces.ghostify(_ghost, _ghost_ok)
	_ghost.position = world.piece_center({"kind": tool, "x": at.x, "z": at.y})
	_ghost.rotation.y = piece_rot
	world.add_child(_ghost)
	var arrow := Sprite3D.new()
	arrow.texture = load("res://ui/icons/pointer.png")
	arrow.pixel_size = 0.004
	arrow.rotation = Vector3(-PI / 2.0, 0, 0)
	arrow.position = Vector3(0, 0.08, Game.PIECES[tool].size * 0.5 + 0.5)
	arrow.modulate = Color(1, 1, 1, 0.9)
	_ghost.add_child(arrow)
	if not _ghost_ok:
		_say(why)
	elif _existing_piece(tool).is_empty():
		var cl := _clear_tiles(world.piece_tiles({"kind": tool, "x": at.x, "z": at.y}), false)
		if Game.PIECES[tool].has("price"):
			_say("%s: %d coins." % [Game.PIECES[tool].name, Game.PIECES[tool].price] + ("  " + cl if cl != "" else ""))
		else:
			_say("%s blueprint: needs %s and %d building sessions." % [Game.PIECES[tool].name, Game.cost_text(Game.PIECES[tool].cost), Game.PIECES[tool].sessions] + ("  " + cl if cl != "" else ""))
	else:
		_say("Move your %s here." % Game.PIECES[tool].name.to_lower())


func _place_piece(t: Vector2i, paid := false) -> void:
	var kind := tool
	var at := _piece_origin(kind, t)
	var old := _existing_piece(kind)
	if not old.is_empty() and not paid and not first_setup:
		var np := old.duplicate()
		np.x = at.x
		np.z = at.y
		np.rot = piece_rot
		if not (kind in Game.HOMES and _pen_for(np) >= 0 and _pen_for(np) == int(old.get("pen", -1))):
			var mid := _moving_id
			var rot := piece_rot
			var nm := str(Game.PIECES[kind].name).to_lower()
			var mc := _piece_move_cost(old)
			var miss := _cost_missing(mc)
			if miss != "":
				_say("Moving the %s costs %s: you're short %s." % [nm, _cost_words(mc), miss])
				Sfx.play("error", -6.0)
				return
			var go := func():
				_pay(mc)
				tool = kind
				_moving_id = mid
				piece_rot = rot
				_place_piece(t, true)
			_ask("Move the %s here?" % nm, _cost_sentence(mc, _rebuild_note([old])), "Move", go, "move")
			return
	_clear_tiles(world.piece_tiles({"kind": kind, "x": at.x, "z": at.y}), true)
	var pieces: Array = Game.layout.get("pieces", [])
	if old.is_empty():
		var next_id := 1
		for q in pieces:
			next_id = maxi(next_id, int(q.id) + 1)
		pieces.append({"id": next_id, "kind": kind, "x": at.x, "z": at.y, "rot": piece_rot, "built": 0, "stocked": false,
			"repair": false, "level": 1, "extra": 0, "incoming": 0, "job": {}, "others": {}, "inc_others": {}, "paint": 0, "delivered": {}})
		if Game.PIECES[kind].has("price"):
			Game.add_coins(-int(Game.PIECES[kind].price))
	else:
		old.x = at.x
		old.z = at.y
		old.rot = piece_rot
		if paid:
			Game.start_rebuild(old)
	Game.layout.pieces = pieces
	world.refresh_pieces()
	world.refresh_pen()
	_clear_ghost()
	_pending = Vector2i(-1, -1)
	_moving_id = -1
	var c: Vector3 = world.piece_center({"kind": kind, "x": at.x, "z": at.y})
	Vfx.dust(world, c, 20)
	Sfx.play("door", -2.0)
	main.layout_changed()
	if old.is_empty() and Game.PIECES[kind].has("price"):
		_say("Your %s is ready to use: click it to put things in." % str(Game.PIECES[kind].name).to_lower())
	elif old.is_empty():
		_say("Blueprint placed! Bring %s, then click the site to start building (%d sessions)." % [Game.cost_text(Game.PIECES[kind].cost), Game.PIECES[kind].sessions])
	else:
		_say(_moved_text(old))
	_refresh_ui()
	if not old.is_empty() and _back_to_move:
		_back_to_move = false
		select_tool("move")
		_say(_moved_text(old))


# ---------- clearing what's in the way ----------
## Something on these tiles that building can't clear away (the old well while it's your only
## water): the reason, or "".
func _stuck_prop(tiles: Array) -> String:
	for t in tiles:
		var pk := _prop_at(t)
		if pk != "" and pk != "weed" and not _clearable(pk):
			var nm: String = Game.CLEARING[pk].name if Game.CLEARING.has(pk) else pk
			return "The %s is in the way%s." % [nm, " (it's your only water until you build a new well)" if pk == "well" else ""]
	return ""


func _prop_at(t: Vector2i) -> String:
	for q in Game.layout.get("props", []):
		if int(q.x) == t.x and int(q.z) == t.y:
			return str(q.kind)
	return ""


static func _clearable(kind: String) -> bool:
	# The old well stays until you've built another (it's where your water comes from).
	return Game.CLEARING.has(kind) and kind != "weed" and (kind != "well" or Game.built_wells() > 0 or not Game.can_needs_water())


func _rect_tiles(r: Rect2i) -> Array:
	var out: Array = []
	for i in r.size.x:
		for j in r.size.y:
			out.append(r.position + Vector2i(i, j))
	return out


## Trees, stumps, rocks or the old well on these tiles. Placing something in Build mode clears
## them for half the materials you'd get with the axe / pickaxe / shovel (a tree counts its
## stump). apply = false just describes it. Returns e.g. "Clears 2 trees: +6 lumber" ("" = none).
func _clear_tiles(tiles: Array, apply: bool) -> String:
	var names := {}
	var got := {}
	var seen := {}
	for t in tiles:
		if seen.has(t):
			continue
		seen[t] = true
		var p: Dictionary = world.prop_at(t)
		if p.is_empty() or not _clearable(p.kind):
			continue
		var full: Dictionary = (Game.CLEARING[p.kind].gives as Dictionary).duplicate()
		if p.kind == "tree":
			for id in Game.CLEARING.stump.gives:
				full[id] = int(full.get(id, 0)) + int(Game.CLEARING.stump.gives[id])
		for id in full:
			got[id] = int(got.get(id, 0)) + ceili(int(full[id]) / 2.0)
		var nm: String = Game.CLEARING[p.kind].name
		names[nm] = int(names.get(nm, 0)) + 1
		if apply:
			var pos := Game.tile_world(t.x, t.y)
			if p.kind == "tree":
				Vfx.leaves(world, pos + Vector3(0, 0.6, 0))
			Vfx.dust(world, pos, 10, Color("a9a39a") if p.kind in ["rock", "well"] else Color("c49a66"))
			world.remove_prop(p.id)
	if names.is_empty():
		return ""
	var what := PackedStringArray()
	for nm in names:
		var n: int = names[nm]
		what.append("%d %s" % [n, nm + ("s" if n > 1 and not nm.ends_with("s") else "")])
	var gains := PackedStringArray()
	for id in got:
		gains.append("+%d %s" % [got[id], Game.item_name(id).to_lower()])
		if apply:
			Game.gain_material(id, got[id])
	if apply:
		Sfx.play("hay", -4.0)
	return "%s %s: %s (half what the axe or pickaxe would give)." % ["Cleared" if apply else "Clears", ", ".join(what), ", ".join(gains)]


## Erase on a coop, barn or shed: the first click says what you'd get back, the second takes it
## down. A finished building gives back half its materials; a stocked site gives back all.
func _take_down(p: Dictionary) -> void:
	if p.is_empty():
		return
	var info: Dictionary = Game.PIECES[p.kind]
	var nm := str(info.name).to_lower()
	if p.kind == "silo" and Game.silo_hay > 0 and Game.piece_raised(p):
		_say("The silo still holds %d hay. Let your animals eat it down first." % Game.silo_hay)
		Sfx.play("error", -6.0)
		return
	if p.kind == "granary" and Game.granary_used() > 0 and Game.piece_raised(p):
		_say("Empty the granary first (%d things inside)." % Game.granary_used())
		Sfx.play("error", -6.0)
		return
	if p.kind == "shed" and Game.shed_used() > 0 and Game.piece_raised(p):
		_say("Empty the shed first (%d things inside)." % Game.shed_used())
		Sfx.play("error", -6.0)
		return
	if not p.get("job", {}).is_empty():
		_say("Take what's in the %s out first." % nm)
		Sfx.play("error", -6.0)
		return
	var back := {}
	var back_coins: int = int(info.get("price", 0)) / 2
	if Game.piece_raised(p):
		for id in info.cost:
			back[id] = ceili(int(info.cost[id]) / 2.0)
	else:
		# A site: you get back whatever you brought and haven't built with yet.
		var have: Dictionary = Game.site_have(p, info.cost)
		var used := float(p.built) / maxf(1.0, float(info.sessions))
		for id in have:
			var n: int = int(have[id]) - ceili(int(info.cost.get(id, 0)) * used)
			if n > 0:
				back[id] = n
	var back_text := Game.cost_text(back) if not back.is_empty() else ("%d coins" % back_coins if back_coins > 0 else "nothing back")
	var animals := ""
	if not Game.piece_herd(p).is_empty():
		animals = " Its animals go back to the ranch."
	if _remove_press == _press_n:
		return # same click, dragged onto another tile of it
	_remove_press = _press_n
	_ask("Bulldoze the %s?" % nm, "You get %s back.%s" % [back_text, animals], "Bulldoze", func(): _do_take_down(p, back, back_coins, nm, back_text), "bulldoze")


func _do_take_down(p: Dictionary, back: Dictionary, back_coins: int, nm: String, back_text: String) -> void:
	for id in back:
		Game.add_item(id, int(back[id]))
	if back_coins > 0:
		Game.add_coins(back_coins)
	if p.kind == "shed":
		Game.shed_level = 1
	Game.layout.pieces = Game.layout.pieces.filter(func(q): return int(q.id) != int(p.id))
	Vfx.dust(world, world.piece_center(p), 24)
	Sfx.play("till", 0.0, 0.2)
	world.refresh_pieces()
	world.refresh_pen()
	main.layout_changed()
	_say("Took down the %s: %s." % [nm, "+" + back_text if not back.is_empty() else "nothing to salvage"])
	_refresh_ui()


# ---------- Move / Bulldoze / Upgrade ----------
## A yes / no question over Build mode. on_yes runs on Yes; No cancels whatever was pending.
func _ask(title: String, text: String, yes_text: String, on_yes: Callable, icon := "check") -> void:
	_close_ask()
	var p := ConfirmPanelScript.new()
	p.title = title
	p.text = text
	p.yes_text = yes_text
	p.no_text = "Cancel"
	p.yes_icon = icon
	p.confirmed.connect(func():
		_close_ask()
		on_yes.call()
		_refresh_ui())
	p.closed.connect(func():
		_close_ask()
		_cancel_pending()
		_say("")
		_refresh_ui())
	_layer.add_child(p)
	_confirm = p
	_down = false
	Sfx.play("open", -6.0)


func _close_ask() -> void:
	if _confirm != null:
		_confirm.queue_free()
		_confirm = null
	if _field_preview:
		_field_preview.visible = false


## Move tool: what did you click? A coop / barn / stable brings its whole pen.
func _move_press(t: Vector2i) -> void:
	if not Game.on_land(t):
		return
	var hs: Dictionary = Game.layout.house
	if not hs.is_empty() and t in world.house_tiles(hs):
		select_tool("house")
		_back_to_move = true
		house_rot = float(hs.get("rot", 0.0))
		_say("Moving your house: click where it should go (Cancel or right-click to stop).")
		Sfx.play("select", -4.0)
		return
	var pc: Dictionary = world.piece_at(t)
	if not pc.is_empty() and pc.kind in Game.HOMES and Game.piece_pen_key(pc) != "":
		var pk := Game.pens().find(Game.pen_by_id(int(pc.pen)))
		if pk >= 0:
			_start_zone_move("pen", pk, t)
			return
	if not pc.is_empty():
		var kind: String = pc.kind
		select_tool(kind)
		_back_to_move = true
		_moving_id = int(pc.id)
		piece_rot = float(pc.rot)
		_say("Moving your %s: click where it should go (Cancel or right-click to stop)." % str(Game.PIECES[kind].name).to_lower())
		Sfx.play("select", -4.0)
		return
	var pr: Dictionary = world.prop_at(t)
	if not pr.is_empty() and pr.kind == "well":
		select_tool("well")
		_back_to_move = true
		_moving_old_well = true
		_refresh_ui()
		_say("Moving the old well: click where it should go (Cancel or right-click to stop).")
		Sfx.play("select", -4.0)
		return
	var pk2: int = world.pen_index_at(t)
	if pk2 >= 0:
		_start_zone_move("pen", pk2, t)
		return
	var fk: int = world.field_index_at(t)
	if fk >= 0:
		_start_zone_move("field", fk, t)
		return
	_say("Click a building, pen or field to move it.")


func _start_zone_move(kind: String, idx: int, t: Vector2i) -> void:
	_move_mode = kind
	_zone_idx = idx
	_drag_corner = 4
	_move_from = t
	_say("Drag the %s to its new spot." % kind)
	Sfx.play("select", -4.0)


## Ask before a pen or field moves (with its price); Yes pays and moves it.
func _ask_move(title: String, cost: Dictionary, note: String, r: Rect2i, idx: int, kind: String) -> void:
	var miss := _cost_missing(cost)
	if miss != "":
		_say("Moving it costs %s: you're short %s." % [_cost_words(cost), miss])
		Sfx.play("error", -6.0)
		return
	var was_tool := tool
	_show_field_preview(r)
	var go := func():
		_pay(cost)
		tool = was_tool
		_move_mode = kind if was_tool == "move" else ""
		_zone_idx = idx
		_drag_corner = 4
		_apply_field(r, true)
		_drag_corner = -1
		_move_mode = ""
		_update_field_handles()
	_ask(title, _cost_sentence(cost, note), "Move", go, "move")
	_field_preview.visible = true


## Which pen a coop / barn / stable would belong to where it stands (pen id, or -1).
func _pen_for(p: Dictionary) -> int:
	var probe: Vector2i = Vector2i(p.x, p.z) if p.kind == "coop" else world.piece_door_tile(p)
	var k: int = world.pen_index_at(probe)
	if k < 0 and p.kind == "coop":
		for t in world.piece_tiles(p):
			k = maxi(k, world.pen_index_at(t))
	return int(Game.pens()[k].id) if k >= 0 else -1


## A quarter of a cost, rounded up: {"items": {...}, "coins": n}.
static func _share(cost: Dictionary, coins: int) -> Dictionary:
	var items := {}
	for id in cost:
		items[id] = ceili(int(cost[id]) * MOVE_SHARE)
	return {"items": items, "coins": ceili(coins * MOVE_SHARE)}


static func _add_cost(a: Dictionary, b: Dictionary) -> Dictionary:
	var items: Dictionary = (a.get("items", {}) as Dictionary).duplicate()
	for id in b.get("items", {}):
		items[id] = int(items.get(id, 0)) + int(b.items[id])
	return {"items": items, "coins": int(a.get("coins", 0)) + int(b.get("coins", 0))}


static func _moved_text(p: Dictionary) -> String:
	return "Moved. Click it when you're out of Build mode to rebuild it (%d session%s)." % [int(p.redo.of), "" if int(p.redo.of) == 1 else "s"] if p.has("redo") else "Moved."


## build-9b: what moving these means: they can't be used until they're rebuilt.
func _rebuild_note(list: Array, is_pen := false) -> String:
	var n := 0
	for p in list:
		n += Game.rebuild_sessions(p)
	if n == 0 and is_pen:
		n = 1
	if n == 0:
		return ""
	return "You can't use %s until you rebuild it: %d work session%s, no new materials." % ["the pen" if is_pen and list.is_empty() else "it", n, "" if n == 1 else "s"]


## Moving a building: a quarter of its materials (and of its price, for machines). A blueprint
## you haven't finished moves for free.
func _piece_move_cost(p: Dictionary) -> Dictionary:
	if not Game.piece_raised(p):
		return {}
	var info: Dictionary = Game.PIECES[p.kind]
	return _share(info.get("cost", {}), int(info.get("price", 0)))


## Moving a pen: a quarter of the pen's price, plus a quarter of its building's materials.
func _pen_move_cost(pen: Dictionary) -> Dictionary:
	var c := _share({}, Game.PEN_PRICE)
	for h in Game.pen_homes(str(int(pen.id))):
		c = _add_cost(c, _piece_move_cost(h))
	return c


## Moving the house: a quarter of what its last upgrade took (the cabin moves for free).
func _house_move_cost() -> Dictionary:
	var hv: Dictionary = Game.HOUSES[Game.house_level() - 1]
	return _share(hv.get("cost", {}), 0)


func _cost_words(c: Dictionary) -> String:
	var parts := PackedStringArray()
	if int(c.get("coins", 0)) > 0:
		parts.append("%d coins" % int(c.coins))
	if not (c.get("items", {}) as Dictionary).is_empty():
		parts.append(Game.cost_text(c.items))
	return ", ".join(parts)


func _cost_sentence(c: Dictionary, note: String) -> String:
	var w := _cost_words(c)
	return ("Moving it costs %s." % w if w != "" else "Moving it is free.") + ("  " + note if note != "" else "")


func _cost_missing(c: Dictionary) -> String:
	var parts := PackedStringArray()
	var short := int(c.get("coins", 0)) - Game.coins
	if short > 0:
		parts.append("%d coins" % short)
	var m := Game.missing_text(c.get("items", {}))
	if m != "":
		parts.append(m)
	return ", ".join(parts)


func _pay(c: Dictionary) -> void:
	if int(c.get("coins", 0)) > 0:
		Game.add_coins(-int(c.coins))
	if not (c.get("items", {}) as Dictionary).is_empty():
		Game.spend_cost(c.items)


## build-8y: Field fence tool: toggle the fence on the big-field side nearest the click.
func _fence_press(t: Vector2i) -> void:
	var k: int = world.field_index_at(t)
	if k < 0 or Game.field_kind(Game.fields()[k]) != "big":
		_say("Click near a side of a big field.")
		Sfx.play("error", -6.0)
		return
	var f: Dictionary = Game.fields()[k]
	var d := [t.y - int(f.z), int(f.z) + int(f.h) - 1 - t.y, t.x - int(f.x), int(f.x) + int(f.w) - 1 - t.x]
	var side := 0
	for i in 4:
		if d[i] < d[side]:
			side = i
	var fence: Array = (f.get("fence", []) as Array).duplicate()
	if fence.size() != 4:
		fence = [false, false, false, false]
	fence[side] = not fence[side]
	f["fence"] = fence
	world.refresh_field()
	main.layout_changed()
	Sfx.play("till", -4.0)
	_say("%s fence %s." % [["Back", "Front", "Left", "Right"][side], "up" if fence[side] else "taken down"])


## build-9c: lay pipe under a tile, or take it up: the first tile of the drag decides which.
var _pipe_add := -1


func _pipe_tile(t: Vector2i) -> void:
	if not Game.on_land(t):
		return
	if not Game.owned(t):
		_say("That's not your land (yet).")
		return
	var key: String = world.tile_key(t)
	if not Game.layout.has("pipes"):
		Game.layout["pipes"] = {}
	var pp: Dictionary = Game.layout.pipes
	if _pipe_add < 0:
		_pipe_add = 0 if pp.has(key) else 1
	if (_pipe_add == 1) == pp.has(key):
		return
	if _pipe_add == 1:
		if Game.coins < Game.PIPE_PRICE:
			_say("A tile of pipe costs %d coins." % Game.PIPE_PRICE)
			Sfx.play("error", -6.0)
			return
		Game.add_coins(-Game.PIPE_PRICE)
		pp[key] = 1
	else:
		Game.add_coins(Game.PIPE_PRICE / 2)
		pp.erase(key)
	Sfx.play("till", -10.0, 0.15, 30)
	world.show_pipes(true)
	world.refresh_irrigation()
	var n := Game.irrigated_fields().size()
	var tw := Game.done_piece("tower")
	if tw.is_empty():
		_say("%d tile%s of pipe. They need a finished water tower at one end." % [pp.size(), "" if pp.size() == 1 else "s"])
	else:
		_say("%d tile%s of pipe: the tower waters %d of the %d big fields it can manage." % [pp.size(), "" if pp.size() == 1 else "s", n, Game.TOWER_FIELDS[int(tw.level) - 1]])
	main.save_game()


## Upgrade tool: open the building's own window (Upgrade is its first button).
func _upgrade_press(t: Vector2i) -> void:
	if not Game.on_land(t):
		return
	var target := {}
	var hs: Dictionary = Game.layout.house
	if not hs.is_empty() and t in world.house_tiles(hs):
		target = {"kind": "house"}
	else:
		var pc: Dictionary = world.piece_at(t)
		if pc.is_empty():
			_say("Click your house, shed, coop, barn or stable.")
			return
		var nm := str(Game.PIECES[pc.kind].name).to_lower()
		if pc.has("redo"):
			_say("Finish rebuilding the %s first." % nm)
			return
		if not Game.piece_done(pc):
			_say("Finish building the %s first." % nm)
			return
		if not pc.kind in ["shed", "coop", "barn", "stable", "granary", "tower"]:
			_say("The %s has no upgrades." % nm)
			return
		target = {"kind": pc.kind, "id": int(pc.id)}
	if first_setup:
		_say("Finish laying out your farm first (Done).")
		return
	exit()
	main.open_upgrade.call_deferred(target)
