class_name UiKit
## Shared look for all panels: cream boxes, brown outlines, Fredoka, chunky buttons.

const CREAM := Color("fff7e8")
const BROWN := Color("8a5a36")
const DARK := Color("5a3a22")
const SHADOW := Color("6b4326")
const MUTED := Color("a0714a")
const GREEN := Color("6cc24a")
const GREEN_DARK := Color("3f8f2e")
const TAN := Color("f2e2c8")
const TAN_DARK := Color("a37a50")
const GOLD := Color("c97a12")

static var _semi: Font
static var _bold: Font


static func font(bold: bool = true) -> Font:
	if _semi == null:
		_semi = load("res://ui/fonts/Fredoka-SemiBold.woff2")
		_bold = load("res://ui/fonts/Fredoka-Bold.woff2")
	return _bold if bold else _semi


static func box(bg: Color, border: Color, radius: int, bw: int = 4, shadow: bool = true, margin: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.5
	s.content_margin_bottom = margin * 0.5
	if shadow:
		s.shadow_color = Color(SHADOW, 0.9)
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 5)
	return s


static func panel(radius: int = 22, margin: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(CREAM, BROWN, radius, 4, true, margin))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func label(text: String, size: int, color: Color = DARK, bold: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func icon(name: String, size: int) -> TextureRect:
	var t := TextureRect.new()
	var path := "res://ui/icons/%s.png" % name
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## style: "green" (main action), "tan" (secondary), "gold" (money)
static func button(text: String, style: String = "green", size: int = 22, icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font(true))
	b.add_theme_font_size_override("font_size", size)
	var bg := GREEN
	var edge := GREEN_DARK
	var fg := Color.WHITE
	if style == "tan":
		bg = TAN
		edge = TAN_DARK
		fg = Color("6b4326")
	elif style == "gold":
		bg = Color("f6c443")
		edge = Color("b9801f")
		fg = Color("5a3a22")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := bg
		if state == "hover":
			c = bg.lightened(0.12)
		elif state == "pressed":
			c = bg.darkened(0.08)
		elif state == "disabled":
			c = Color("e6dccb")
		var s := box(c, edge if state != "disabled" else Color("cbbfa9"), 14, 4, false, 14)
		s.shadow_color = edge if state != "disabled" else Color("cbbfa9")
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 4) if state != "pressed" else Vector2(0, 1)
		b.add_theme_stylebox_override(state, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color("a89a86"))
	b.pressed.connect(func(): Sfx.play("click", -3.0))
	b.mouse_entered.connect(func():
		if not b.disabled:
			Sfx.play("hover", -10.0, 0.04, 60))
	if icon_name != "":
		var path := "res://ui/icons/%s.png" % icon_name
		if ResourceLoader.exists(path):
			b.icon = load(path)
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", size + 8)
	return b


## Full-screen dim layer + centred window with a title ribbon. Returns [root, body VBox].
static func modal(title: String, width: int) -> Array:
	var root := Control.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.12, 0.05, 0.35)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var win := panel(26, 30)
	win.custom_minimum_size = Vector2(width, 0)
	center.add_child(win)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	win.add_child(body)
	var ribbon := PanelContainer.new()
	var rs := box(Color("f0a529"), BROWN, 18, 4, true, 26)
	ribbon.add_theme_stylebox_override("panel", rs)
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rl := label(title, 30, Color.WHITE)
	rl.add_theme_color_override("font_outline_color", Color("b5571a"))
	rl.add_theme_constant_override("outline_size", 6)
	ribbon.add_child(rl)
	body.add_child(ribbon)
	return [root, body]


static func meter(value: float, max_value: float, w: int = 220, fill: Color = Color("6fa8c8")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = max_value
	bar.value = value
	bar.custom_minimum_size = Vector2(w, 22)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := box(Color("ecdcc4"), BROWN, 10, 3, false, 0)
	var fl := box(fill, fill, 8, 0, false, 0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fl)
	return bar
