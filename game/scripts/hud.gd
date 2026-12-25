extends CanvasLayer

signal chore_clicked(kind: String)
signal settings_pressed
signal build_pressed
signal journal_pressed
var _build_btn: TextureButton
var _journal_btn: TextureButton
## On-screen display: day/time, energy, coins, hotbar, action prompt, toasts, sleep fade.

const CREAM := Color("fff7e8")
const BROWN := Color("8a5a36")
const DARK := Color("5a3a22")
const SHADOW := Color("6b4326")
const SLOT_BG := Color("f3e3c8")
const SLOT_BORDER := Color("d8bd95")
const SEL_BG := Color("ffe9a8")
const SEL_BORDER := Color("f0a529")

var font_semi: Font
var font_bold: Font
var day_label: Label
var season_label: Label
var _hotbar_row: HBoxContainer
var _slot_ids: Array = []
var time_label: Label
var time_icon: TextureRect
var coin_label: Label
var energy_bar: ProgressBar
var energy_label: Label
var slots: Array[PanelContainer] = []
var slot_counts: Array[Label] = []
var slot_tags := {} # build-8i: slot index -> "Garden" / "Field" tag Label on seed slots, for tests
var _slot_faders: Array = [] # what dims on an empty slot (icon + count; the tag stays readable)
var prompt: PanelContainer
var prompt_label: Label
var prompt_key: Label
var toast_box: VBoxContainer
var fade: ColorRect
var fade_label: Label
var item_name_label: Label
var basket_box: VBoxContainer
var chores_box: VBoxContainer
var modal: Control = null
var tip: PanelContainer
var tip_title: Label
var tip_desc: Label
var tip_detail: Label
var _tip_owner: Control = null
var _tip_source: Callable
var _root: Control


func _ready() -> void:
	layer = 10
	font_semi = load("res://ui/fonts/Fredoka-SemiBold.woff2")
	font_bold = load("res://ui/fonts/Fredoka-Bold.woff2")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root
	_build_clock(root)
	_build_status(root)
	_build_gear(root)
	_build_chores(root)
	_build_hotbar(root)
	_build_prompt(root)
	_build_toasts(root)
	_build_tooltip(root)
	_build_fade(root)

	Game.time_changed.connect(func(_d, _m): _update_clock())
	Game.weather_changed.connect(func(_w): _update_clock())
	Game.day_started.connect(func(_d): _update_hotbar())
	Game.day_started.connect(func(_d): _update_clock())
	Game.energy_changed.connect(func(_v, _mx): _update_energy())
	Game.coins_changed.connect(func(_v): _update_coins())
	Game.inventory_changed.connect(_update_hotbar)
	Game.hotbar_changed.connect(func(_s): _update_hotbar())
	Game.hotbar_changed.connect(func(_s): close_seed_picker())
	Game.seed_picker.connect(open_seed_picker)
	Game.toast.connect(show_toast)
	Game.cargo_changed.connect(_update_basket)
	Game.inventory_changed.connect(_update_basket)
	Game.chores_changed.connect(_update_chores)
	_update_basket()
	_update_chores()
	_update_clock()
	_update_energy()
	_update_coins()
	_update_hotbar()


# ---------- style helpers ----------
func _box(bg: Color, border: Color, radius: int, bw: int = 4, shadow: bool = true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if shadow:
		s.shadow_color = Color(SHADOW, 0.9)
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 5)
	return s


func _panel(_radius: int = 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.wood_small())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(text: String, size: int, color: Color = DARK, bold: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_bold if bold else font_semi)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _icon(name: String, size: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://ui/icons/%s.png" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# ---------- builders ----------
func _build_clock(root: Control) -> void:
	var p := _panel()
	p.position = Vector2(28, 24)
	root.add_child(p)
	attach_tip(p, _clock_tip)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	time_icon = _icon("sun", 64)
	h.add_child(time_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	h.add_child(v)
	season_label = _label("SPRING", 17, Color("a0714a"))
	v.add_child(season_label)
	day_label = _label("Day 1", 34)
	v.add_child(day_label)
	time_label = _label("6:00 AM", 22, BROWN, false)
	v.add_child(time_label)
	# 3-day forecast, beside the clock.
	var fp := _panel(16)
	fp.position = Vector2(250, 30)
	root.add_child(fp)
	# Sit just right of the clock, whatever its width.
	p.resized.connect(func(): fp.position = Vector2(p.position.x + p.size.x + 8, p.position.y + 4))
	attach_tip(fp, func():
		var names: Array[String] = []
		for w in Game.forecast():
			names.append(Game.WEATHER_NAMES.get(w, w))
		var extra := ""
		if Game.has_village() and Game.days_to_festival() >= 0:
			extra = "  %s: %s." % [Game.festival().name, "today" if Game.days_to_festival() == 0 else "in %d day%s" % [Game.days_to_festival(), "" if Game.days_to_festival() == 1 else "s"]]
		return ["Forecast", "Tomorrow: %s. Then %s, then %s." % names, "Rain waters your crops for you (not in the greenhouse)." + extra])
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 0)
	fp.add_child(fv)
	fv.add_child(_label("NEXT 3 DAYS", 13, Color("a0714a")))
	_forecast_row = HBoxContainer.new()
	_forecast_row.add_theme_constant_override("separation", 6)
	fv.add_child(_forecast_row)


var _strip: HBoxContainer
var _bag_panel: PanelContainer
var _bag_until := 0.0
var _strip_hover := false
var _coins_shown := -1.0


## Top right: one slim strip with coins and energy. What you carry shows just below it for a
## few seconds when it changes, or while you hover the strip.
func _build_status(root: Control) -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.offset_left = -28
	col.offset_right = -28
	col.offset_top = 24
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)

	var sp := _panel()
	sp.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(sp)
	sp.mouse_filter = Control.MOUSE_FILTER_PASS
	sp.mouse_entered.connect(func():
		_strip_hover = true
		_show_bag(0.0))
	sp.mouse_exited.connect(func():
		_strip_hover = false
		_show_bag(0.6))
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 10)
	sp.add_child(_strip)
	var coins := HBoxContainer.new()
	coins.add_theme_constant_override("separation", 6)
	coins.add_child(_icon("coin", 38))
	coin_label = _label("500", 28)
	coin_label.custom_minimum_size.x = 96
	coins.add_child(coin_label)
	_strip.add_child(coins)
	attach_tip(coins, func(): return ["Coins", "Earn coins by driving your harvest to the village market.", "You have %s" % _fmt(Game.coins)])
	var sep := ColorRect.new()
	sep.color = Color("d8bd95")
	sep.custom_minimum_size = Vector2(2, 34)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(sep)
	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 6)
	_strip.add_child(eh)
	attach_tip(eh, func(): return ["Energy", "Tools use energy. Sleep to fill it back up, or eat a meal.", "Hoe 2 · Watering can 1 · Harvesting is free"])
	eh.add_child(_icon("bolt", 32))
	energy_bar = ProgressBar.new()
	energy_bar.show_percentage = false
	energy_bar.custom_minimum_size = Vector2(120, 18)
	energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := _box(Color("ecdcc4"), BROWN, 10, 3, false)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	var fill := _box(Color("6cc24a"), Color("6cc24a"), 8, 0, false)
	energy_bar.add_theme_stylebox_override("background", bg)
	energy_bar.add_theme_stylebox_override("fill", fill)
	eh.add_child(energy_bar)
	energy_label = _label("100", 21)
	energy_label.custom_minimum_size.x = 40
	eh.add_child(energy_label)

	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UiKit.kraft(true, 16, 10))
	bp.size_flags_horizontal = Control.SIZE_SHRINK_END
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bp)
	_bag_panel = bp
	basket_box = VBoxContainer.new()
	basket_box.add_theme_constant_override("separation", 4)
	bp.add_child(basket_box)


## Show what you carry for a moment (secs = 0: while hovering).
func _show_bag(secs: float) -> void:
	if _bag_panel == null:
		return
	_bag_until = maxf(_bag_until, Time.get_ticks_msec() / 1000.0 + secs)


func _tick_bag() -> void:
	if _bag_panel == null:
		return
	# Always shown (hiding it until something changed was confusing in playtests).
	var want := 1.0
	_bag_panel.modulate.a = move_toward(_bag_panel.modulate.a, want, get_process_delta_time() * 5.0)


func _build_gear(root: Control) -> void:
	var g := TextureButton.new()
	g.texture_normal = load("res://ui/icons/gear.png")
	g.ignore_texture_size = true
	g.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	g.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	g.offset_left = -300
	g.offset_right = -232
	g.offset_top = 30
	g.offset_bottom = 98
	g.pivot_offset = Vector2(34, 34)
	g.focus_mode = Control.FOCUS_NONE
	g.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	g.pressed.connect(func():
		Sfx.play("click", -3.0)
		settings_pressed.emit())
	g.mouse_entered.connect(func(): create_tween().tween_property(g, "scale", Vector2(1.08, 1.08), 0.08))
	g.mouse_exited.connect(func(): create_tween().tween_property(g, "scale", Vector2.ONE, 0.08))
	attach_tip(g, func(): return ["Settings", "Volume, fullscreen, touch controls, and save & quit.", "Esc"])
	if _strip:
		g.set_anchors_preset(Control.PRESET_TOP_LEFT)
		g.offset_left = 0
		g.offset_right = 0
		g.offset_top = 0
		g.offset_bottom = 0
		g.custom_minimum_size = Vector2(44, 44)
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.pivot_offset = Vector2(22, 22)
		_strip.add_child(g)
		_strip.move_child(g, 0)
	else:
		root.add_child(g)
	var b := TextureButton.new()
	b.texture_normal = load("res://ui/icons/build_button.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -384
	b.offset_right = -316
	b.offset_top = 30
	b.offset_bottom = 98
	b.pivot_offset = Vector2(34, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.visible = false
	b.pressed.connect(func():
		Sfx.play("click", -3.0)
		build_pressed.emit())
	b.mouse_entered.connect(func(): create_tween().tween_property(b, "scale", Vector2(1.08, 1.08), 0.08))
	b.mouse_exited.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.08))
	attach_tip(b, func(): return ["Build mode", "Lay out your farm: move the cabin, paint roads and paths, draw and resize your field, clear trees and rocks. Time stops while you build.", "B"])
	root.add_child(b)
	_build_btn = b
	var j := TextureButton.new()
	j.texture_normal = load("res://ui/icons/journal_button.png")
	j.ignore_texture_size = true
	j.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	j.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	j.offset_left = -468
	j.offset_right = -400
	j.offset_top = 30
	j.offset_bottom = 98
	j.pivot_offset = Vector2(34, 34)
	j.focus_mode = Control.FOCUS_NONE
	j.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	j.pressed.connect(func():
		Sfx.play("click", -3.0)
		journal_pressed.emit())
	j.mouse_entered.connect(func(): create_tween().tween_property(j, "scale", Vector2(1.08, 1.08), 0.08))
	j.mouse_exited.connect(func(): create_tween().tween_property(j, "scale", Vector2.ONE, 0.08))
	attach_tip(j, func(): return ["Journal", "Hana's request, and your shipping log: everything you've sold, and milestones that pay a bonus.", "J"])
	root.add_child(j)
	_journal_btn = j


var _tool_group: Control


func show_build_button(on: bool) -> void:
	_build_btn.visible = on


func _build_hotbar(root: Control) -> void:
	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wrap.offset_top = -28
	wrap.offset_bottom = -28
	wrap.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_theme_constant_override("separation", 8)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)
	item_name_label = _label("", 24, CREAM)
	item_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_name_label.add_theme_color_override("font_outline_color", BROWN)
	item_name_label.add_theme_constant_override("outline_size", 10)
	wrap.add_child(item_name_label)

	# The hotbar row: journal and build buttons grouped at its left, then the slots.
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bar)
	var side := _panel(26)
	side.mouse_filter = Control.MOUSE_FILTER_STOP
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	side.add_child(sh)
	for btn in [_journal_btn, _build_btn]:
		if btn == null:
			continue
		btn.get_parent().remove_child(btn)
		btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
		btn.offset_left = 0
		btn.offset_right = 0
		btn.offset_top = 0
		btn.offset_bottom = 0
		btn.custom_minimum_size = Vector2(68, 68)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sh.add_child(btn)
	_tool_group = side
	bar.add_child(side)
	var p := _panel(26)
	p.mouse_filter = Control.MOUSE_FILTER_STOP # gaps between slots don't click through either
	bar.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	_hotbar_row = h
	_rebuild_slots()


## The hotbar holds the tools plus this season's seeds, so it's rebuilt when the season changes.
func _rebuild_slots() -> void:
	_end_slot_drag() # (the bar changed under a drag: let go)
	var h := _hotbar_row
	for c in h.get_children():
		c.queue_free()
	slots.clear()
	slot_counts.clear()
	slot_tags.clear()
	_slot_faders.clear()
	_slot_ids = Game.hotbar()
	for i in _slot_ids.size():
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(84, 84)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var idx := i
		slot.gui_input.connect(func(e: InputEvent):
			_slot_input(idx, e))
		attach_tip(slot, func():
			var td := item_tip(Game.hotbar()[mini(idx, Game.hotbar().size() - 1)]).duplicate()
			td[2] = (str(td[2]) + "\n" if td.size() > 2 and str(td[2]) != "" else "") + "Drag to move it along the hotbar"
			return td)
		h.add_child(slot)
		var inner := Control.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(inner)
		# build-8o (Marlon picked set B): a soft coloured disc behind each icon, by kind.
		var disc := Panel.new()
		disc.name = "Badge"
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = badge_color(_slot_ids[i])
		dsb.set_corner_radius_all(33)
		disc.add_theme_stylebox_override("panel", dsb)
		disc.position = Vector2(9, 8)
		disc.size = Vector2(66, 66)
		inner.add_child(disc)
		var ic := _icon(Game.item_icon(_slot_ids[i]), 58)
		ic.position = Vector2(13, 11)
		ic.size = Vector2(58, 58)
		inner.add_child(ic)
		var key := _label(str(i + 1), 15, Color("b38a63"))
		key.position = Vector2(7, 1)
		inner.add_child(key)
		# build-8f: a seed group slot with more seeds in it: a little "more" mark.
		if Game.ITEMS.get(_slot_ids[i], {}).has("plants") and Game.seed_group_items(Game.seed_group(_slot_ids[i])).size() > 1:
			var more := _label("\u25b4", 18, BROWN)
			more.position = Vector2(64, -2)
			inner.add_child(more)
		var cnt := _label("", 20)
		cnt.add_theme_color_override("font_outline_color", CREAM)
		cnt.add_theme_constant_override("outline_size", 6)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.position = Vector2(34, 52)
		cnt.size = Vector2(44, 28)
		inner.add_child(cnt)
		# build-8i (Marlon's sticky): seed slots say which seeds they hold, on a little tab on top.
		if Game.ITEMS.get(_slot_ids[i], {}).has("plants"):
			var tag := _label("Garden" if Game.seed_group(_slot_ids[i]) == "garden" else "Field", 14, CREAM)
			tag.name = "SeedTag"
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.add_theme_stylebox_override("normal", UiKit.box(Color("6b8f3a") if Game.seed_group(_slot_ids[i]) == "garden" else Color("b0832e"), Color("5a3a22"), 8, 2, false, 0))
			tag.position = Vector2(8, -22)
			tag.size = Vector2(68, 22)
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(tag)
			slot_tags[i] = tag
		_slot_faders.append([ic, cnt, key, disc])
		slots.append(slot)
		slot_counts.append(cnt)


## build-9a (tester): drag a slot along the bar to change the order (mouse or finger). A click or
## tap without dragging picks the item, as before (when you let go).
const SLOT_DRAG := 16.0 # pixels before it counts as a drag
var _drag_slot := -1
var _drag_from := Vector2.ZERO
var _drag_ghost: Control = null
var _drag_mark: Panel = null


func _slot_input(i: int, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_drag_slot = i
			_drag_from = e.global_position
		elif _drag_slot >= 0:
			var from := _drag_slot
			var dragged := _drag_ghost != null
			var to := slot_at_x(e.global_position.x)
			_end_slot_drag()
			if dragged:
				if to != from:
					Sfx.play("select", -4.0)
				Game.move_slot(from, to)
			else:
				Game.toggle_slot(from)
	elif e is InputEventMouseMotion and _drag_slot >= 0:
		if _drag_ghost == null:
			if e.global_position.distance_to(_drag_from) < SLOT_DRAG or _drag_slot >= slots.size():
				return
			_drag_ghost = _icon(Game.item_icon(_slot_ids[_drag_slot]), 72)
			_drag_ghost.size = Vector2(72, 72)
			_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_root.add_child(_drag_ghost)
			_drag_mark = Panel.new()
			_drag_mark.add_theme_stylebox_override("panel", UiKit.box(Color(1.0, 0.85, 0.35, 0.35), Color("f0a529"), 16, 4, false, 0))
			_drag_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_root.add_child(_drag_mark)
			slots[_drag_slot].modulate.a = 0.4
			tip.visible = false
			close_seed_picker()
		_drag_ghost.global_position = e.global_position - Vector2(36, 60)
		var s: Control = slots[slot_at_x(e.global_position.x)]
		_drag_mark.global_position = s.global_position
		_drag_mark.size = s.size


## The slot nearest to screen x.
func slot_at_x(x: float) -> int:
	var best := 0
	for i in slots.size():
		if absf(slots[i].get_global_rect().get_center().x - x) < absf(slots[best].get_global_rect().get_center().x - x):
			best = i
	return best


func _end_slot_drag() -> void:
	if _drag_slot >= 0 and _drag_slot < slots.size():
		slots[_drag_slot].modulate.a = 1.0
	_drag_slot = -1
	for n in [_drag_ghost, _drag_mark]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_drag_ghost = null
	_drag_mark = null


## build-8o: the hotbar badge colour for an item, by kind (Marlon's set B).
const BADGES := {"tool": "cfe6b8", "water": "cde4f4", "seed": "f2e1b8", "food": "f8d9b8", "clear": "e5d6c2", "fish": "cfe8ec"}
static func badge_color(id: String) -> Color:
	var kind := "tool"
	if id == "can" or id in Game.PLACEABLES:
		kind = "water"
	elif id.begins_with("seed_") or id == "sapling":
		kind = "seed"
	elif Game.MEALS.has(id):
		kind = "food"
	elif id in Game.CLEAR_TOOLS:
		kind = "clear"
	elif id == "rod":
		kind = "fish"
	return Color(BADGES[kind])


# ---------- build-8f: seed picker ----------
var seed_picker_panel: Control = null
var seed_picker_buttons := {} # seed id (or "put_away") -> Button, for tests


## Click the selected seed slot again: the seeds of its group in a row above it.
func open_seed_picker(i: int) -> void:
	close_seed_picker()
	if i < 0 or i >= slots.size():
		return
	var cur: String = Game.hotbar()[i]
	var p := _panel(16)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var title := _label("Garden seeds" if Game.seed_group(cur) == "garden" else "Big field seeds", 18, BROWN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for id in Game.seed_group_items(Game.seed_group(cur)):
		var b := UiKit.button("%d" % Game.count(id), "green" if id == cur else "tan", 18, Game.item_icon(id))
		b.tooltip_text = Game.item_name(id)
		b.custom_minimum_size = Vector2(88, 56)
		var sid: String = id
		b.pressed.connect(func():
			Sfx.play("select", -4.0)
			Game.pick_seed(sid))
		h.add_child(b)
		seed_picker_buttons[id] = b
	var x := UiKit.button("\u2715", "tan", 18)
	x.tooltip_text = "Put away"
	x.custom_minimum_size = Vector2(56, 56)
	x.pressed.connect(func(): Game.put_away())
	h.add_child(x)
	seed_picker_buttons["put_away"] = x
	_root.add_child(p)
	seed_picker_panel = p
	await get_tree().process_frame
	if seed_picker_panel != p or not is_instance_valid(p):
		return
	var slot: Control = slots[i]
	p.global_position = Vector2(slot.global_position.x + slot.size.x * 0.5 - p.size.x * 0.5, slot.global_position.y - p.size.y - 18)
	p.global_position.x = clampf(p.global_position.x, 8.0, get_viewport().get_visible_rect().size.x - p.size.x - 8.0)


func close_seed_picker() -> void:
	if seed_picker_panel and is_instance_valid(seed_picker_panel):
		seed_picker_panel.queue_free()
	seed_picker_panel = null
	seed_picker_buttons.clear()


func _build_prompt(root: Control) -> void:
	prompt = _panel(18)
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt.offset_top = -200
	prompt.offset_bottom = -200
	prompt.visible = false
	root.add_child(prompt)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	prompt.add_child(h)
	var key := PanelContainer.new()
	var ks := _box(DARK, DARK, 10, 0, false)
	ks.content_margin_left = 10
	ks.content_margin_right = 10
	ks.content_margin_top = 0
	ks.content_margin_bottom = 0
	key.add_theme_stylebox_override("panel", ks)
	prompt_key = _label("E", 22, CREAM)
	key.add_child(prompt_key)
	h.add_child(key)
	prompt_label = _label("", 24)
	h.add_child(prompt_label)


var _postcards: VBoxContainer


## Bigger news (a neighbour's request, a festival) arrives as a postcard, top centre.
func show_postcard(title: String, text: String, icon: String = "heart") -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.skin("postcard", 44, 30, 22, false))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = 480
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	if ResourceLoader.exists("res://ui/icons/%s.png" % icon):
		var ic := _icon(icon, 52)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(_label(title, 24, Color("b5571a")))
	var tl := _label(text, 19, DARK, false)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 360
	v.add_child(tl)
	_postcards.add_child(p)
	Sfx.play("pickup", -6.0)
	UiKit.pop_in(p, 0.8, 0.25)
	var tw := create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)
	while _postcards.get_child_count() > 2:
		_postcards.get_child(0).free()


func _build_toasts(root: Control) -> void:
	_postcards = VBoxContainer.new()
	_postcards.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_postcards.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_postcards.offset_top = 120
	_postcards.add_theme_constant_override("separation", 10)
	_postcards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_postcards)
	# build-8q: warnings that stay until closed (or fixed), top right under the basket.
	_warnings = VBoxContainer.new()
	_warnings.name = "Warnings"
	_warnings.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_warnings.offset_left = -470
	_warnings.offset_right = -24
	_warnings.offset_top = 245 # under the basket panel
	_warnings.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_warnings.add_theme_constant_override("separation", 8)
	_warnings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_warnings)
	_warn_more = UiKit.label("", 17, Color("fff7e8"))
	_warn_more.add_theme_color_override("font_outline_color", UiKit.BROWN)
	_warn_more.add_theme_constant_override("outline_size", 6)
	_warn_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_warn_more.visible = false
	_warnings.add_child(_warn_more)
	var wt := Timer.new()
	wt.wait_time = 1.0
	wt.autostart = true
	wt.timeout.connect(_check_warnings)
	add_child(wt)
	toast_box = VBoxContainer.new()
	toast_box.position = Vector2(28, 430)
	toast_box.add_theme_constant_override("separation", 8)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)


func _build_fade(root: Control) -> void:
	fade = ColorRect.new()
	fade.color = Color("1d1530")
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	fade_label = _label("", 64, CREAM)
	fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fade.add_child(fade_label)


# ---------- updates ----------
var _forecast_row: HBoxContainer
var _forecast_key := ""


func _update_forecast() -> void:
	if _forecast_row == null:
		return
	var f: Array = Game.forecast()
	var key := "%d%s" % [Game.day, f]
	if key == _forecast_key:
		return
	_forecast_key = key
	for c in _forecast_row.get_children():
		c.queue_free()
	for k in f.size():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -2)
		var ic := _icon({"sunny": "sun", "cloudy": "cloudy", "rain": "rain", "storm": "storm", "snow": "snow"}.get(f[k], "sun"), 34)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(ic)
		var fest := Game.has_village() and Game.day_of_season(Game.day + 1 + k) == Game.festival_day()
		if fest:
			var star := _icon("heart", 16)
			star.position = Vector2(22, -4)
			ic.add_child(star)
		# build-8y: market day (rent a stall) shows in the forecast too.
		var mkt := Game.is_market_day(Game.day + 1 + k)
		if mkt and not fest:
			var mi := _icon("market", 18)
			mi.position = Vector2(20, -4)
			ic.add_child(mi)
		var l := _label("Festival" if fest else ("Market" if mkt else ["Tmrw", "Day %d" % Game.day_of_season(Game.day + 2), "Day %d" % Game.day_of_season(Game.day + 3)][k]), 13, Color("c0392b") if fest else (UiKit.GREEN_DARK if mkt else BROWN), fest or mkt)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)
		_forecast_row.add_child(cell)


func _update_clock() -> void:
	_update_forecast()
	day_label.text = "Day %d" % Game.day_of_season()
	season_label.text = "%s · YEAR %d" % [Game.season().to_upper(), Game.year()]
	time_label.text = Game.time_text()
	var h := Game.hour()
	var icon := "moon"
	if h >= 6.0 and h < 19.0:
		icon = {"sunny": "sun", "cloudy": "cloudy", "rain": "rain", "storm": "storm", "snow": "snow"}.get(Game.weather, "sun")
	time_icon.texture = load("res://ui/icons/%s.png" % icon)


func _update_energy() -> void:
	energy_bar.max_value = Game.max_energy()
	energy_bar.value = Game.energy
	energy_label.text = str(Game.energy)
	var fill := energy_bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = Color("6cc24a") if Game.energy > 25 else Color("f0a529")


func _update_coins() -> void:
	if _coins_shown < 0.0 or absf(Game.coins - _coins_shown) > 100000:
		_coins_shown = Game.coins
		coin_label.text = _fmt(Game.coins)
		return
	var tw := create_tween()
	tw.tween_method(func(v: float):
		_coins_shown = v
		coin_label.text = _fmt(int(round(v))), _coins_shown, float(Game.coins), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	coin_label.pivot_offset = coin_label.size * 0.5
	var bump := create_tween()
	bump.tween_property(coin_label, "scale", Vector2(1.15, 1.15), 0.08)
	bump.tween_property(coin_label, "scale", Vector2.ONE, 0.2)


var _slot_icons := []


func _update_hotbar() -> void:
	var icons: Array = Game.hotbar().map(func(id): return Game.item_icon(id))
	if _slot_ids != Game.hotbar() or _slot_icons != icons:
		_slot_icons = icons
		_rebuild_slots()
	for i in slots.size():
		var sel := i == Game.selected_slot
		var st := _box(SEL_BG if sel else SLOT_BG, SEL_BORDER if sel else SLOT_BORDER, 16, 4 if sel else 3, false)
		st.set_content_margin_all(0)
		slots[i].add_theme_stylebox_override("panel", st)
		var n := Game.slot_count(i)
		slot_counts[i].text = "" if n < 0 else str(n)
		# Empty slot: dim the icon and number, not the seed tag (build-8i).
		for c in _slot_faders[i]:
			(c as CanvasItem).modulate.a = 0.45 if n == 0 else 1.0
	item_name_label.text = Game.item_name(Game.selected_item())


## build-9g: a button over the hotbar while a waiting horse is near ("" hides it).
var horse_btn: Button
var _horse_go := Callable()


func set_horse_button(text: String, go := Callable()) -> void:
	_horse_go = go
	if horse_btn == null:
		if text == "":
			return
		horse_btn = UiKit.button("", "tan", 20, "horse")
		horse_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		horse_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
		horse_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
		horse_btn.offset_top = -280
		horse_btn.offset_bottom = -280
		horse_btn.pressed.connect(func(): _horse_go.call())
		_root.add_child(horse_btn)
		_root.move_child(horse_btn, prompt.get_index())
	horse_btn.visible = text != ""
	if text != "" and horse_btn.text != text:
		horse_btn.text = text


func set_prompt(text: String, key: String = "E") -> void:
	prompt.visible = text != ""
	prompt_label.text = text
	prompt_key.text = key
	prompt_key.get_parent().visible = key != ""


# ---------- build-8q: warnings that stay on screen ----------
const WARN_SHOWN := 4
var _warnings: VBoxContainer
var _warn_more: Label
var _warn_cards := {} # key -> {"card", "label", "still"}


## A warning card that stays until you press its X, or until still.call() says the problem is
## gone (checked every second). The same key updates its card instead of adding another.
func show_warning(key: String, text: String, icon := "leaf", still := Callable()) -> void:
	Game.log_warning(text)
	if _warn_cards.has(key) and is_instance_valid(_warn_cards[key].card):
		_warn_cards[key].label.text = text
		_warn_cards[key].still = still
		UiKit.pop_in(_warn_cards[key].card, 0.9, 0.2)
		return
	var p := PanelContainer.new()
	p.name = "Warn_" + key.replace(":", "_")
	p.add_theme_stylebox_override("panel", UiKit.kraft(true, 14, 10))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if ResourceLoader.exists("res://ui/icons/%s.png" % icon):
		var ic := _icon(icon, 36)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var tl := _label(text, 18, Color("8a3a1c"), false)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 320
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tl)
	var x := UiKit.button("X", "tan", 18)
	x.custom_minimum_size = Vector2(44, 44) # finger-sized
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.tooltip_text = "Close"
	x.pressed.connect(func(): close_warning(key))
	h.add_child(x)
	_warnings.add_child(p)
	_warnings.move_child(_warn_more, -1)
	_warn_cards[key] = {"card": p, "label": tl, "still": still, "x": x}
	Sfx.play("pickup", -6.0)
	UiKit.pop_in(p, 0.8, 0.25)
	_relayout_warnings()


func close_warning(key: String) -> void:
	if _warn_cards.has(key):
		if is_instance_valid(_warn_cards[key].card):
			_warn_cards[key].card.queue_free()
		_warn_cards.erase(key)
	_relayout_warnings.call_deferred()


func warning_keys() -> Array:
	return _warn_cards.keys()


func _relayout_warnings() -> void:
	var n := 0
	for k in _warn_cards:
		var c: Control = _warn_cards[k].card
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			c.visible = n < WARN_SHOWN
			n += 1
	_warn_more.visible = n > WARN_SHOWN
	_warn_more.text = "+%d more (close one to see it)" % (n - WARN_SHOWN)


func _check_warnings() -> void:
	for k in _warn_cards.keys():
		var st: Callable = _warn_cards[k].still
		if st.is_valid() and not bool(st.call()):
			close_warning(k)


func show_toast(text: String, icon: String) -> void:
	if _is_problem(text):
		Sfx.play("error", -6.0, 0.02, 300)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.kraft(true, 14, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	if ResourceLoader.exists("res://ui/icons/%s.png" % icon):
		h.add_child(_icon(icon, 30))
	var tl := _label(text, 20, Color("c0392b") if _is_problem(text) else DARK)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = mini(520, 12 * text.length())
	h.add_child(tl)
	toast_box.add_child(p)
	p.modulate.a = 0.0
	p.position.x = -30
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.6 + minf(1.6, text.length() / 40.0))
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)
	while toast_box.get_child_count() > 4:
		toast_box.get_child(0).free()


static func _is_problem(text: String) -> bool:
	for w in ["Can't", "Nothing", "Out of", "No ", "Too ", "Not ", "Only "]:
		if text.begins_with(w):
			return true
	return "too heavy" in text or "is full" in text or "are full" in text or "already full" in text or text.begins_with("Unload the")


func fade_to(alpha: float, text: String = "", time: float = 0.6) -> void:
	fade_label.text = text
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", alpha, time)
	await tw.finished


static func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _clock_tip() -> Array:
	var left := Game.season_days - Game.day_of_season()
	var desc := "%s. Today: %s%s. Tomorrow: %s." % [Game.date_text(), Game.WEATHER_NAMES.get(Game.weather, ""),
		" (your crops are watered)" if Game.is_wet() and Game.season() != "winter" else "", Game.WEATHER_NAMES.get(Game.weather_tomorrow, "")]
	var next_s: String = Game.SEASONS[(Game.season_index() + 1) % 4]
	var detail := ("Last day of %s! " % Game.season() if left == 0 else "%d day%s left in %s. " % [left, "" if left == 1 else "s", Game.season()])
	detail += "Out-of-season crops wither when %s starts. Bed before 2 AM." % next_s
	return ["%s, Day %d" % [Game.season().capitalize(), Game.day_of_season()], desc, detail]


# ---------- basket + chores ----------
func _build_chores(root: Control) -> void:
	var p := _panel(22)
	p.position = Vector2(28, 166)
	p.custom_minimum_size = Vector2(360, 0)
	root.add_child(p)
	attach_tip(p, func(): return ["Today's chores", "Small goals for the day. New ones every morning. Each pays when it's done; all three pay a bonus. Click a chore and the farmer heads off to do it.", ""])
	chores_box = VBoxContainer.new()
	chores_box.add_theme_constant_override("separation", 2)
	p.add_child(chores_box)


var chores_open := true


func _update_chores() -> void:
	for c in chores_box.get_children():
		c.queue_free()
	var done_n := 0
	for c in Game.chores:
		if c.progress >= c.target:
			done_n += 1
	# Click the header to fold the card away.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	head.add_child(_label(("▾ " if chores_open else "▸ ") + "TODAY'S CHORES", 17, Color("a0714a")))
	head.add_child(_label("%d/%d" % [done_n, Game.chores.size()], 17, UiKit.GREEN_DARK if done_n == Game.chores.size() else Color("a0714a")))
	head.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			chores_open = not chores_open
			Sfx.play("click", -6.0)
			_update_chores.call_deferred())
	chores_box.add_child(head)
	(chores_box.get_parent() as Control).custom_minimum_size.x = 360 if chores_open else 0
	if not chores_open:
		return
	for c in Game.chores:
		var done: bool = c.progress >= c.target
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if not done:
			# Click a chore and the farmer heads off to do it.
			var kind: String = c.kind
			row.mouse_filter = Control.MOUSE_FILTER_STOP
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row.gui_input.connect(func(e: InputEvent):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					chore_clicked.emit(kind))
			row.mouse_entered.connect(func(): row.modulate = Color(1.0, 0.85, 0.55))
			row.mouse_exited.connect(func(): row.modulate = Color.WHITE)
		row.add_child(_icon("check" if done else Game.CHORE_POOL[c.kind].icon, 28))
		var l := _label(Game.chore_text(c), 21, Color("9b8a78") if done else DARK, not done)
		l.custom_minimum_size.x = 240
		row.add_child(l)
		row.add_child(_label("%d/%d" % [c.progress, c.target], 18, Color("a0714a")))
		# build-8y: what it pays, always shown.
		var rw := _label("+%d" % Game.chore_reward(c), 16, Color("9b8a78") if done else UiKit.GREEN_DARK)
		rw.custom_minimum_size.x = 44
		rw.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(rw)
		chores_box.add_child(row)
	var bonus := HBoxContainer.new()
	bonus.add_theme_constant_override("separation", 8)
	bonus.add_child(_icon("coin", 22))
	bonus.add_child(_label("All three: bonus +%d" % Game.CHORE_REWARD + ("  ✓" if Game.chores_rewarded else ""), 16, UiKit.GREEN_DARK if Game.chores_rewarded else Color("a0714a")))
	chores_box.add_child(bonus)


func _update_basket() -> void:
	_show_bag(3.0)
	for c in basket_box.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_icon("wheelbarrow" if Game.barrow.held else "bag", 30))
	row.add_child(_label("%d / %d" % [Game.carried_count(), Game.carry_capacity()], 21))
	var gap := Control.new()
	gap.custom_minimum_size.x = 8
	row.add_child(gap)
	row.add_child(_icon("truck", 30))
	row.add_child(_label("%d / %d" % [Game.cargo_used(), Game.truck_capacity], 21))
	basket_box.add_child(row)
	var items := HFlowContainer.new()
	items.add_theme_constant_override("h_separation", 10)
	var any := false
	for id in Game.PRODUCE + ["hay"] + Game.MATERIALS:
		var n := Game.count(id)
		if n <= 0:
			continue
		any = true
		var it := HBoxContainer.new()
		it.add_theme_constant_override("separation", 2)
		it.add_child(_icon(id, 30))
		it.add_child(_label(str(n), 20))
		items.add_child(it)
	if not any:
		items.add_child(_label("Basket empty", 18, Color("a0714a"), false))
	basket_box.add_child(items)
	var parked := Game.barrow_load_count()
	if not Game.barrow.held and parked > 0:
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 4)
		pr.add_child(_icon("wheelbarrow", 26))
		pr.add_child(_label("%d in the parked barrow" % parked, 18, Color("a0714a"), false))
		basket_box.add_child(pr)


# ---------- modal windows ----------
func open_modal(c: Control) -> void:
	if not is_modal_open():
		Sfx.play("open", -4.0)
	close_modal()
	modal = c
	_root.add_child(c)
	_root.move_child(fade, -1)


func close_modal() -> void:
	if modal and is_instance_valid(modal):
		Sfx.play("close", -6.0)
		modal.queue_free()
	modal = null


func is_modal_open() -> bool:
	return modal != null and is_instance_valid(modal)


# ---------- tooltips ----------
func _build_tooltip(root: Control) -> void:
	tip = PanelContainer.new()
	tip.add_theme_stylebox_override("panel", UiKit.kraft(true, 18, 12))
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	tip.add_child(v)
	tip_title = _label("", 24)
	v.add_child(tip_title)
	tip_desc = _label("", 18, DARK, false)
	tip_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_desc.custom_minimum_size.x = 300
	v.add_child(tip_desc)
	tip_detail = _label("", 17, Color("a0714a"))
	tip_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_detail.custom_minimum_size.x = 300
	v.add_child(tip_detail)
	root.add_child(tip)


## source returns [title, description, detail]
func attach_tip(c: Control, source: Callable) -> void:
	# STOP: clicking a HUD card must never reach the farm behind it (no walking off by accident).
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_entered.connect(func(): show_tip(c, source))
	c.mouse_exited.connect(func(): hide_tip(c))


func show_tip(c: Control, source: Callable) -> void:
	if _drag_ghost != null: # (not over a hotbar slot being dragged)
		return
	_tip_owner = c
	_tip_source = source
	_fill_tip()
	tip.visible = true
	_place_tip.call_deferred()


func hide_tip(c: Control) -> void:
	if _tip_owner == c:
		_tip_owner = null
		tip.visible = false


func _fill_tip() -> void:
	var data: Array = _tip_source.call()
	tip_title.text = data[0]
	tip_desc.text = data[1]
	tip_detail.text = data[2] if data.size() > 2 else ""
	tip_detail.visible = tip_detail.text != ""
	tip.reset_size()


func _place_tip() -> void:
	if _tip_owner == null or not is_instance_valid(_tip_owner):
		return
	var r := _tip_owner.get_global_rect()
	var vp := _root.get_viewport_rect().size
	var pos := Vector2(r.position.x + r.size.x * 0.5 - tip.size.x * 0.5, r.position.y - tip.size.y - 14)
	if pos.y < 8: # no room above: show below
		pos.y = r.end.y + 14
	pos.x = clampf(pos.x, 8, vp.x - tip.size.x - 8)
	if pos.y + tip.size.y > vp.y - 8:
		pos.y = vp.y - tip.size.y - 8
	tip.position = pos


func _process(_delta: float) -> void:
	_tick_bag()
	# Keep live numbers (counts, coins) fresh while hovering.
	if tip and tip.visible and _tip_owner and is_instance_valid(_tip_owner):
		_fill_tip()
		_place_tip()


static func _season_list(list: Array) -> String:
	var parts := PackedStringArray()
	for x in list:
		parts.append(str(x).capitalize())
	return " & ".join(parts)


## Tooltip text for any item id.
func item_tip(id: String) -> Array:
	var info: Dictionary = Game.ITEMS.get(id, {})
	var title: String = info.get("name", id)
	if info.has("plants"):
		var crop: Dictionary = Game.CROPS[info.plants]
		var produce: String = crop.item
		var desc := "Grows in %s. Plant on tilled soil and water daily. Ripe in %d day%s." % [_season_list(crop.seasons), Game.crop_days(info.plants), "" if Game.crop_days(info.plants) == 1 else "s"]
		if crop.regrow > 0:
			desc += " Grows back %d day%s after each harvest." % [Game.crop_regrow(info.plants), "" if Game.crop_regrow(info.plants) == 1 else "s"]
		var detail := "You have %d  ·  %s sells for %d  ·  Seeds %d at the market" % [Game.count(id), Game.item_name(produce), Game.ITEMS[produce].sell, info.buy]
		return [title, desc, detail]
	if Game.is_tool(id):
		var e: int = info.get("energy", 0)
		var per := "swing" if id in Game.CLEAR_TOOLS else "tile"
		return [title, info.get("desc", ""), "Uses %d energy per %s" % [e, per] if e > 0 else "Uses no energy"]
	var d: String = info.get("desc", "")
	var parts: Array[String] = ["You have %d" % Game.count(id)]
	if info.has("sell"):
		parts.append("Sells for %d" % info.sell)
	if info.has("buy"):
		parts.append("Costs %d at the market" % info.buy)
	return [title, d, "  ·  ".join(PackedStringArray(parts))]
