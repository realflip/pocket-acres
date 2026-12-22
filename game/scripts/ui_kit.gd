class_name UiKit
## Shared look for all panels, "farm market" style: wooden frames round cream paper, kraft
## seed-packet labels, chalkboard price tags, striped shop awnings; Fredoka, chunky buttons.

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


## A 9-patch from res://ui/skin. tex_margin: the frame's width in the texture; pad: room
## between the frame's outer edge and the content.
static func skin(name: String, tex_margin: int, pad_x: int, pad_y: int, tile := true) -> StyleBox:
	var path := "res://ui/skin/%s.png" % name
	if not ResourceLoader.exists(path):
		return box(CREAM, BROWN, 18, 4, true, pad_x)
	var s := StyleBoxTexture.new()
	s.texture = load(path)
	s.set_texture_margin_all(tex_margin)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y + 4
	if tile:
		s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return s


## A big window frame (wood round paper).
static func wood(margin: int = 30) -> StyleBox:
	return skin("panel_wood", 40, maxi(margin, 34), maxi(int(margin * 0.8), 30))


## A small frame for HUD pieces.
static func wood_small(pad_x: int = 18, pad_y: int = 12) -> StyleBox:
	return skin("panel_wood_s", 22, pad_x, pad_y)


## Kraft paper with a stitched edge, like a seed packet (section headers, cards, toasts).
static func kraft(light := false, pad_x: int = 14, pad_y: int = 8) -> StyleBox:
	return skin("kraft_light" if light else "kraft", 16, pad_x, pad_y)


static func panel(radius: int = 22, margin: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", wood(margin) if radius >= 24 else wood_small(maxi(margin, 18), 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A little chalkboard tag, for prices.
static func price_tag(text: String, size: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", skin("chalk", 12, 12, 4, false))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, size, Color("f4f1e6"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## A section heading on a strip of kraft paper.
static func heading(text: String, size: int = 20, icon_name: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kraft(false, 16, 6))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	if icon_name != "":
		h.add_child(icon(icon_name, size + 8))
	h.add_child(label(text, size, DARK))
	return p


## A striped shop awning across the top of a window.
static func awning(height: int = 46) -> TextureRect:
	var t := TextureRect.new()
	var path := "res://ui/skin/awning.png"
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(0, height)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## A small bounce when something appears (windows, cards).
static func pop_in(c: Control, from := 0.9, time := 0.2) -> void:
	# The pivot follows the size (it isn't known until layout); the tween belongs to c, so
	# closing the window straight away just drops it.
	c.resized.connect(func(): c.pivot_offset = c.size * 0.5)
	var go := func() -> void:
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2.ONE * from
		c.modulate.a = 0.0
		var tw := c.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(c, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, time * 0.6)
	if c.is_inside_tree():
		go.call()
	else:
		c.ready.connect(go, CONNECT_ONE_SHOT)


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
	# A little squish when pressed.
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		if b.is_inside_tree() and not b.disabled:
			b.create_tween().tween_property(b, "scale", Vector2(1.05, 0.9), 0.06))
	b.button_up.connect(func():
		if b.is_inside_tree():
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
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
	var win := PanelContainer.new()
	win.add_theme_stylebox_override("panel", wood(30))
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.custom_minimum_size = Vector2(width, 0)
	center.add_child(win)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	win.add_child(body)
	body.add_child(title_sign(title))
	pop_in(win)
	return [root, body]


## build-8z: content that scrolls when it's taller than the window allows. reserve = the height
## the rest of the panel needs (title, tabs, buttons, frame). Fits itself again when either changes.
static func scroll_fit(content: Control, reserve: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	var fit := func():
		if sc.is_inside_tree():
			sc.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, maxf(160.0, sc.get_viewport_rect().size.y - reserve))
	content.minimum_size_changed.connect(fit)
	sc.tree_entered.connect(func():
		sc.get_viewport().size_changed.connect(fit)
		fit.call_deferred())
	sc.tree_exiting.connect(func():
		if sc.get_viewport().size_changed.is_connected(fit):
			sc.get_viewport().size_changed.disconnect(fit))
	return sc


## A wooden sign with the window's title on it.
static func title_sign(title: String, size: int = 30) -> PanelContainer:
	var sign := PanelContainer.new()
	sign.add_theme_stylebox_override("panel", skin("sign", 30, 34, 8, false))
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rl := label(title, size, Color("fff3dc"))
	rl.add_theme_color_override("font_outline_color", Color("5a3218"))
	rl.add_theme_constant_override("outline_size", 7)
	sign.add_child(rl)
	return sign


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


## A Label3D for a name painted on a board: shrinks to fit max_w x max_h (metres).
## Returns [label, its width in metres].
static func name_labels(nm: String, max_w: float, max_h: float, px: float) -> Array:
	var lb := Label3D.new()
	lb.name = "FarmName"
	lb.text = nm
	lb.font = UiKit.font(true)
	lb.font_size = 48
	lb.outline_size = 0
	lb.double_sided = false
	var sz := UiKit.font(true).get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 48)
	var p := minf(px, minf(max_w / maxf(1.0, sz.x), max_h / maxf(1.0, sz.y)))
	lb.pixel_size = p
	return [lb, sz.x * p]
