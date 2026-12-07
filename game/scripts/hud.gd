extends CanvasLayer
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
var time_label: Label
var time_icon: TextureRect
var coin_label: Label
var energy_bar: ProgressBar
var energy_label: Label
var slots: Array[PanelContainer] = []
var slot_counts: Array[Label] = []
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
	_build_chores(root)
	_build_hotbar(root)
	_build_prompt(root)
	_build_toasts(root)
	_build_fade(root)

	Game.time_changed.connect(func(_d, _m): _update_clock())
	Game.day_started.connect(func(_d): _update_clock())
	Game.energy_changed.connect(func(_v, _mx): _update_energy())
	Game.coins_changed.connect(func(_v): _update_coins())
	Game.inventory_changed.connect(_update_hotbar)
	Game.hotbar_changed.connect(func(_s): _update_hotbar())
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


func _panel(radius: int = 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(CREAM, BROWN, radius))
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
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	time_icon = _icon("sun", 64)
	h.add_child(time_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	h.add_child(v)
	v.add_child(_label("SPRING", 17, Color("a0714a")))
	day_label = _label("Day 1", 34)
	v.add_child(day_label)
	time_label = _label("6:00 AM", 22, BROWN, false)
	v.add_child(time_label)


func _build_status(root: Control) -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	col.offset_left = -310
	col.offset_right = -28
	col.offset_top = 28
	col.custom_minimum_size = Vector2(282, 0)
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)

	var cp := _panel(40)
	cp.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(cp)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	cp.add_child(ch)
	ch.add_child(_icon("coin", 44))
	coin_label = _label("500", 30)
	ch.add_child(coin_label)

	var ep := _panel(32)
	col.add_child(ep)
	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 10)
	ep.add_child(eh)
	eh.add_child(_icon("bolt", 36))
	energy_bar = ProgressBar.new()
	energy_bar.show_percentage = false
	energy_bar.custom_minimum_size = Vector2(150, 20)
	energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := _box(Color("ecdcc4"), BROWN, 10, 3, false)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	var fill := _box(Color("6cc24a"), Color("6cc24a"), 8, 0, false)
	energy_bar.add_theme_stylebox_override("background", bg)
	energy_bar.add_theme_stylebox_override("fill", fill)
	eh.add_child(energy_bar)
	energy_label = _label("100", 22)
	eh.add_child(energy_label)

	var bp := _panel(22)
	col.add_child(bp)
	basket_box = VBoxContainer.new()
	basket_box.add_theme_constant_override("separation", 4)
	bp.add_child(basket_box)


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

	var p := _panel(26)
	wrap.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	for i in Game.HOTBAR.size():
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(84, 84)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var idx := i
		slot.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				Game.select_slot(idx))
		h.add_child(slot)
		var inner := Control.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(inner)
		var ic := _icon(Game.HOTBAR[i], 58)
		ic.position = Vector2(13, 11)
		ic.size = Vector2(58, 58)
		inner.add_child(ic)
		var key := _label(str(i + 1), 15, Color("b38a63"))
		key.position = Vector2(7, 1)
		inner.add_child(key)
		var cnt := _label("", 20)
		cnt.add_theme_color_override("font_outline_color", CREAM)
		cnt.add_theme_constant_override("outline_size", 6)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.position = Vector2(34, 52)
		cnt.size = Vector2(44, 28)
		inner.add_child(cnt)
		slots.append(slot)
		slot_counts.append(cnt)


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


func _build_toasts(root: Control) -> void:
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
func _update_clock() -> void:
	day_label.text = "Day %d" % Game.day
	time_label.text = Game.time_text()
	var h := Game.hour()
	var icon := "sun" if h >= 6.0 and h < 19.0 else "moon"
	time_icon.texture = load("res://ui/icons/%s.png" % icon)


func _update_energy() -> void:
	energy_bar.max_value = Game.MAX_ENERGY
	energy_bar.value = Game.energy
	energy_label.text = str(Game.energy)
	var fill := energy_bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = Color("6cc24a") if Game.energy > 25 else Color("f0a529")


func _update_coins() -> void:
	coin_label.text = _fmt(Game.coins)


func _update_hotbar() -> void:
	for i in slots.size():
		var sel := i == Game.selected_slot
		var st := _box(SEL_BG if sel else SLOT_BG, SEL_BORDER if sel else SLOT_BORDER, 16, 4 if sel else 3, false)
		st.set_content_margin_all(0)
		slots[i].add_theme_stylebox_override("panel", st)
		var n := Game.slot_count(i)
		slot_counts[i].text = "" if n < 0 else str(n)
		slots[i].modulate.a = 0.45 if n == 0 else 1.0
	item_name_label.text = Game.item_name(Game.selected_item())


func set_prompt(text: String, key: String = "E") -> void:
	prompt.visible = text != ""
	prompt_label.text = text
	prompt_key.text = key


func show_toast(text: String, icon: String) -> void:
	var p := _panel(30)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	if ResourceLoader.exists("res://ui/icons/%s.png" % icon):
		h.add_child(_icon(icon, 34))
	h.add_child(_label(text, 24))
	toast_box.add_child(p)
	p.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)
	while toast_box.get_child_count() > 4:
		toast_box.get_child(0).free()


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


# ---------- basket + chores ----------
func _build_chores(root: Control) -> void:
	var p := _panel(22)
	p.position = Vector2(28, 166)
	p.custom_minimum_size = Vector2(360, 0)
	root.add_child(p)
	chores_box = VBoxContainer.new()
	chores_box.add_theme_constant_override("separation", 2)
	p.add_child(chores_box)


func _update_chores() -> void:
	for c in chores_box.get_children():
		c.queue_free()
	chores_box.add_child(_label("TODAY'S CHORES", 17, Color("a0714a")))
	for c in Game.chores:
		var done: bool = c.progress >= c.target
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_icon("check" if done else Game.CHORE_POOL[c.kind].icon, 28))
		var l := _label(Game.chore_text(c), 21, Color("9b8a78") if done else DARK, not done)
		l.custom_minimum_size.x = 240
		row.add_child(l)
		row.add_child(_label("%d/%d" % [c.progress, c.target], 18, Color("a0714a")))
		chores_box.add_child(row)


func _update_basket() -> void:
	for c in basket_box.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_icon("truck", 32))
	row.add_child(_label("%d / %d" % [Game.cargo_used(), Game.truck_capacity], 21))
	basket_box.add_child(row)
	var items := HFlowContainer.new()
	items.add_theme_constant_override("h_separation", 10)
	var any := false
	for id in Game.PRODUCE:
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


# ---------- modal windows ----------
func open_modal(c: Control) -> void:
	close_modal()
	modal = c
	_root.add_child(c)
	_root.move_child(fade, -1)


func close_modal() -> void:
	if modal and is_instance_valid(modal):
		modal.queue_free()
	modal = null


func is_modal_open() -> bool:
	return modal != null and is_instance_valid(modal)
