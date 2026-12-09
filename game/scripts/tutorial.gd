extends Node
## First-day tutorial: Hana walks the player through farming one step at a time.
## A card at the top of the screen, a bouncing arrow over the thing to click,
## and an arrow over the hotbar slot to pick. Progress is saved in Game.tutorial_step.

signal finished

const STEP_PAD := 28

var main: Node # main.gd
var _layer: CanvasLayer
var _card: PanelContainer
var _title: Label
var _text: Label
var _count: Label
var _next_btn: Button
var _skip_btn: Button
var _slot_arrow: TextureRect
var _pointer: Sprite3D
var _steps: Array[Dictionary] = []
var _progress := 0
var _start_pos := Vector3.ZERO
var _t := 0.0
var _active := false
var _base_tilled := 0 # tilled tiles when the current step began
var _focused := false # camera has shown this step's target
var _wait := 0.0 # seconds to stay hidden (e.g. the morning fade)


func _ready() -> void:
	_build_steps()
	_build_ui()
	Game.action_done.connect(_on_action)
	Game.day_started.connect(func(_d): _on_action("new_day", 1))


func _build_steps() -> void:
	var touch: bool = main.touch.enabled
	var field := func() -> Vector3: return main.plot.tile_center(_field_tile())
	_steps = [
		{"title": "Welcome to Pocket Acres!",
			"text": "Hi, I'm Hana from next door! Let's get your farm going. " +
				("Drag the joystick to walk around." if touch else "Walk around with W A S D. Hold Shift to run."),
			"done": "moved"},
		{"title": "Till the soil",
			"text": "Pick the hoe (1), then %s a patch of your field to dig it up." % main.click_word().to_lower(),
			"slot": 0, "target": field, "focus": true, "done": "till", "n": 1, "state": "till1"},
		{"title": "Work faster",
			"text": ("Long-press the field, then drag" if touch else "Hold Shift and drag across the field") +
				" to till lots of tiles at once. Till 4 more!",
			"slot": 0, "target": field, "done": "till", "n": 4, "state": "till4"},
		{"title": "Plant some seeds",
			"text": "Pick a seed packet (4) and plant seeds on the dug-up soil. Plant 4. Each season has its own seeds.",
			"slot": 3, "target": field, "done": "plant", "n": 4, "state": "plant"},
		{"title": "Water them",
			"text": "Seeds only grow on days they're watered. Pick the watering can (2) and water your seeds.",
			"slot": 1, "target": field, "done": "water", "n": 4, "state": "water"},
		{"title": "Meet the animals",
			"text": "Your cows and hens live in the pen. %s one to say hi! Every day they need hay in the feeder and water in the trough." % main.click_word(),
			"target": func() -> Vector3: return main.animals.position_of(main.animals.critters.keys()[0]) if not main.animals.critters.is_empty() else main.player.global_position,
			"focus": true, "done": "pet", "n": 1},
		{"title": "Your farm truck",
			"text": "When your crops are ripe, you'll load them into the truck and drive to the village market (8 AM - 5 PM) to sell them and buy seeds. For now, %s the truck to have a look inside." % main.click_word().to_lower(),
			"target": func() -> Vector3: return main.truck.position, "focus": true, "done": "open_truck", "n": 1},
		{"title": "Visiting hours", "hana": true,
			"text": _hana_text,
			"target": func() -> Vector3: return main.hana.position if main.hana.is_here() else main.hana.spot,
			"focus": true, "done": "info"},
		{"title": "Time for bed",
			"text": "Your watered seeds grow overnight. When you're done for the day, %s your front door to sleep. Be in bed before 2 AM!" % main.click_word().to_lower(),
			"target": func() -> Vector3: return main.house_door, "focus": true, "done": "new_day", "n": 1},
		{"title": "Good morning!",
			"text": "Turnips are ready in about 3 days. Check Today's chores (top-left) for daily goals, and %s one to see where it's done. Happy farming!" % main.click_word().to_lower(),
			"done": "info", "button": "Thanks, Hana!"},
	]
	for s in _steps:
		s.n = s.get("n", 1)


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 11
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)

	_card = UiKit.panel(24, 22)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.offset_left = -400
	_card.offset_right = 400
	_card.offset_top = 24
	_card.grow_vertical = Control.GROW_DIRECTION_END
	root.add_child(_card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	_card.add_child(h)
	var face := UiKit.icon("portrait_hana", 96)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(face)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_title = UiKit.label("", 28)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_count = UiKit.label("", 17, UiKit.MUTED)
	top.add_child(_count)
	_text = UiKit.label("", 22, UiKit.DARK, false)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(620, 0)
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_skip_btn = UiKit.button("Skip tutorial", "tan", 18)
	_skip_btn.pressed.connect(skip)
	row.add_child(_skip_btn)
	_next_btn = UiKit.button("Next", "green", 20)
	_next_btn.custom_minimum_size.x = 120
	_next_btn.pressed.connect(func(): _advance())
	row.add_child(_next_btn)

	_slot_arrow = UiKit.icon("pointer", 64)
	_slot_arrow.visible = false
	root.add_child(_slot_arrow)

	_pointer = Sprite3D.new()
	_pointer.texture = load("res://ui/icons/pointer.png")
	_pointer.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pointer.no_depth_test = true
	_pointer.pixel_size = 0.0045
	_pointer.render_priority = 20
	_pointer.visible = false
	main.add_child.call_deferred(_pointer)
	_layer.visible = false


## Begin (or resume) at Game.tutorial_step.
func start() -> void:
	if Game.tutorial_step < 0 or Game.tutorial_step >= _steps.size():
		return
	_active = true
	_layer.visible = true
	_show_step()


func restart() -> void:
	Game.tutorial_step = 0
	start()


func is_active() -> bool:
	return _active


func skip() -> void:
	_finish()


func _finish() -> void:
	_active = false
	Game.tutorial_step = -1
	_layer.visible = false
	_pointer.visible = false
	_slot_arrow.visible = false
	main.save_game()
	finished.emit()


func _show_step() -> void:
	var s: Dictionary = _steps[Game.tutorial_step]
	if s.done == "pet" and Game.animals.is_empty():
		_advance.call_deferred() # no animals yet on a blank-canvas farm
		return
	_progress = 0
	_base_tilled = _field_counts().tilled
	_start_pos = main.player.global_position
	_title.text = s.title
	if s.get("hana", false):
		s.done = "talk" if main.hana.is_here() else "info"
	_text.text = s.text.call() if s.text is Callable else s.text
	_count.text = "%d / %d" % [Game.tutorial_step + 1, _steps.size()]
	var info: bool = s.done == "info"
	_next_btn.text = s.get("button", "Next" if info else "Skip step")
	_next_btn.add_theme_font_size_override("font_size", 20 if info else 16)
	_skip_btn.visible = Game.tutorial_step < _steps.size() - 1
	_pointer.visible = s.has("target")
	_focused = false
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.96, 0.96)
	_card.pivot_offset = Vector2(400, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "modulate:a", 1.0, 0.25)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("tutorial", -4.0)


func _advance() -> void:
	if not _active:
		return
	Game.tutorial_step += 1
	if Game.tutorial_step >= _steps.size():
		_finish()
		return
	main.save_game()
	var s: Dictionary = _steps[Game.tutorial_step]
	if Game.tutorial_step == _steps.size() - 1:
		# The last card waits for the morning fade to finish.
		_wait = 2.6
	_show_step()


func _on_action(kind: String, n: int) -> void:
	if not _active:
		return
	var s: Dictionary = _steps[Game.tutorial_step]
	if s.done != kind:
		return
	_progress += n
	if _progress >= s.n:
		Vfx.sparkle(main, main.player.global_position, Color("ffe27a"), 14)
		_advance()
	else:
		_count.text = "%d / %d  ·  %d left" % [Game.tutorial_step + 1, _steps.size(), s.n - _progress]


## What's on the field right now.
func _field_counts() -> Dictionary:
	var c := {"tilled": 0, "untilled": 0, "empty_tilled": 0, "crops": 0, "dry_crops": 0}
	for t in main.plot.tiles:
		var d: Dictionary = main.plot.tiles[t]
		if not d.tilled:
			c.untilled += 1
		elif d.crop == "":
			c.empty_tilled += 1
		else:
			c.crops += 1
			if not d.watered:
				c.dry_crops += 1
		if d.tilled:
			c.tilled += 1
	return c


## Farming steps also finish when the field already looks done, whatever order the player
## did things in (e.g. watering the soil before planting), so the tutorial can't get stuck.
func _state_done(s: Dictionary) -> bool:
	var c := _field_counts()
	match s.get("state", ""):
		"till1":
			return c.tilled >= 1
		"till4":
			return c.tilled >= _base_tilled + 4 or c.tilled >= 5 or c.untilled == 0
		"plant":
			var seeds := 0
			for id in Game.season_seeds():
				seeds += Game.count(id)
			return c.crops >= 4 or (c.crops > 0 and (c.empty_tilled == 0 or seeds == 0))
		"water":
			return c.crops > 0 and c.dry_crops == 0
	return false


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	var s: Dictionary = _steps[Game.tutorial_step]
	if _wait <= 0.0 and s.has("state") and _state_done(s):
		Vfx.sparkle(main, main.player.global_position, Color("ffe27a"), 14)
		_advance()
		return
	if s.done == "moved" and _flat(main.player.global_position - _start_pos) > 1.5:
		_on_action("moved", 1)
		return
	# Show the target once the farmer is standing still (walking would cancel the camera move).
	if not _focused and s.get("focus", false) and s.has("target") and _wait <= 0.0 			and Input.get_vector("move_left", "move_right", "move_up", "move_down").length() < 0.1 			and not main.player.is_auto_walking() and not main.hud.is_modal_open():
		_focused = true
		main.camera.focus_on(s.target.call(), 3.5)
	if _pointer.visible and s.has("target"):
		var p: Vector3 = s.target.call()
		_pointer.global_position = p + Vector3(0, 1.3 + sin(_t * 4.0) * 0.12, 0)
	# Arrow over the hotbar slot to pick, until it's picked.
	var slot: int = s.get("slot", -1)
	var hud = main.hud
	_slot_arrow.visible = slot >= 0 and slot < hud.slots.size() and Game.selected_slot != slot and hud.visible and not hud.is_modal_open()
	_slot_arrow.visible = _slot_arrow.visible and _wait <= 0.0
	if _slot_arrow.visible:
		var r: Rect2 = hud.slots[slot].get_global_rect()
		_slot_arrow.position = Vector2(r.get_center().x - 32, r.position.y - 74 + sin(_t * 5.0) * 6.0)
	_wait = maxf(0.0, _wait - delta)
	var show: bool = _wait <= 0.0 and hud.visible and not hud.is_modal_open() and not main._sleeping and not main._on_trip
	_layer.visible = show
	_pointer.visible = show and s.has("target")


func _hana_text() -> String:
	if main.hana.is_here():
		return "There I am, by the pen gate! %s me to say hello. I come by every day from 9 AM to 5 PM, and I might even bring you something." % main.click_word()
	return "This is my spot by the pen gate, but I'm not here yet. I come by every day from 9 AM to 5 PM. Stop and chat when you see me!"


## The tile the arrow should point at for the current farming step:
## somewhere that step can actually be done, nearest the farmer.
func _field_tile() -> Vector2i:
	var kind: String = _steps[maxi(Game.tutorial_step, 0)].done if _active else ""
	var best := Vector2i(1, 5)
	var best_d := INF
	for t in main.plot.tiles:
		var d: Dictionary = main.plot.tiles[t]
		var ok := false
		match kind:
			"till": ok = not d.tilled
			"plant": ok = d.tilled and d.crop == ""
			"water": ok = d.crop != "" and not d.watered
		if ok:
			var dist := _flat(main.plot.tile_center(t) - main.player.global_position)
			if dist < best_d:
				best_d = dist
				best = t
	return best


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
