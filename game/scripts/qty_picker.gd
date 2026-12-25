class_name QtyPicker
extends HBoxContainer
## build-9g (Marlon's playtest): one way to say how many, for every window that moves or buys
## things: minus, a box to type in, plus, and (optional) All. Hold minus or plus to count faster.
## It never goes over limit.call(), so 500 typed with room for 120 becomes 120.
##   var q := QtyPicker.make(5, 0, func(): return most, func(n): amounts[id] = n)

const HOLD_AFTER := 0.4 # seconds before a held button starts counting
var value := 0
var _k := 1.0 # bigger buttons (the market, phones)
var lo := 0
var limit: Callable
var changed: Callable
var minus: Button
var plus: Button
var all: Button
var field: LineEdit
var _held := 0 # -1 / +1 while a button is held down
var _held_t := 0.0
var _next := 0.0
var _counted := false # the hold already changed the number: the release isn't a click


static func make(n: int, least: int, most: Callable, on_change: Callable, with_all := true, scale_by := 1.0) -> QtyPicker:
	var q := QtyPicker.new()
	q._k = scale_by
	q.lo = least
	q.limit = most
	q._build(with_all)
	q.set_value(n)
	q.changed = on_change
	return q


func _build(with_all: bool) -> void:
	add_theme_constant_override("separation", 5)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minus = _step_button("\u2212", -1)
	add_child(minus)
	field = LineEdit.new()
	field.custom_minimum_size = Vector2(66 * _k, 40 * _k)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.max_length = 5
	field.select_all_on_focus = true
	field.context_menu_enabled = false
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.add_theme_font_override("font", UiKit.font(true))
	field.add_theme_font_size_override("font_size", roundi(21 * _k))
	field.add_theme_constant_override("minimum_character_width", 0)
	for c in ["font_color", "font_selected_color", "caret_color"]:
		field.add_theme_color_override(c, UiKit.DARK)
	field.add_theme_color_override("selection_color", Color("f6c443"))
	field.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, UiKit.TAN_DARK, 10, 3, false, 6))
	field.add_theme_stylebox_override("focus", UiKit.box(Color.WHITE, UiKit.GREEN_DARK, 10, 3, false, 6))
	field.add_theme_stylebox_override("read_only", UiKit.box(Color("e6dccb"), Color("cbbfa9"), 10, 3, false, 6))
	field.add_theme_color_override("font_uneditable_color", Color("8f7f68"))
	field.text_changed.connect(_typed)
	field.text_submitted.connect(func(_t): field.release_focus())
	field.focus_exited.connect(_show)
	add_child(field)
	plus = _step_button("+", 1)
	add_child(plus)
	if with_all:
		all = UiKit.button("All", "tan", 17)
		all.pressed.connect(func(): set_value(most()))
		add_child(all)


func _step_button(text: String, dir: int) -> Button:
	var b := UiKit.button(text, "tan", roundi(20 * _k))
	b.custom_minimum_size = Vector2(46 * _k, 40 * _k) if _k > 1.0 else Vector2(42, 40)
	b.button_down.connect(func():
		_held = dir
		_held_t = 0.0
		_next = HOLD_AFTER
		_counted = false)
	b.button_up.connect(func(): _held = 0)
	b.pressed.connect(func():
		if _counted:
			_counted = false
			return
		set_value(value + dir))
	return b


func most() -> int:
	return maxi(lo, int(limit.call()))


func set_value(n: int) -> void:
	var was := value
	value = clampi(n, lo, most())
	_show()
	if value != was and changed.is_valid():
		changed.call(value)


## The limit may have moved (another row took coins or room): grey the buttons to match.
func sync() -> void:
	minus.disabled = value <= lo
	plus.disabled = value >= most()


func _show() -> void:
	if field.text != str(value):
		field.text = str(value)
		field.caret_column = field.text.length()
	sync()


## Digits only, and straight down to the limit; an emptied box waits for the next digit.
func _typed(t: String) -> void:
	var d := ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			d += ch
	if d == "":
		var was := value
		value = lo
		if t != "":
			field.text = ""
		sync()
		if value != was and changed.is_valid():
			changed.call(value)
		return
	set_value(d.to_int())


func _process(delta: float) -> void:
	if _held == 0:
		return
	_held_t += delta
	if _held_t < _next:
		return
	_next = _held_t + 0.07
	_counted = true
	set_value(value + _held * (1 if _held_t < 1.5 else (5 if _held_t < 3.0 else 25)))
