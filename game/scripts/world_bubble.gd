class_name WorldBubble
extends Node3D
## build-8d: a calm sign over a building. A small paper bubble with an icon (and maybe a short
## number like "2/6" or "×3") instead of big floating text. The full text (what a site still
## needs, when a machine is ready, the upkeep cost) shows under it when the farmer walks up,
## so it works the same with a mouse or on a phone (no hover needed).

const TONES := ["plain", "ready", "warn", "alert"]
## How close the farmer must be (metres, on the ground) to see the full text.
const DETAIL_RANGE := 2.2
const SIZE := 0.42 # bubble height in metres

var icon_name := ""
var text := ""
var tone := "plain"
var detail := ""
var _detail_label: Label3D
var _bob := false
var _t := 0.0
var _check := 0.0
## Only the bubble nearest the farmer shows its full text, so neighbours don't pile up.
static var _shown: WorldBubble = null
static var _shown_d := 99.0


static func make(icon: String, short_text := "", bubble_tone := "plain", full_text := "", bob := false) -> WorldBubble:
	var b := WorldBubble.new()
	b.name = "Bubble"
	b.icon_name = icon
	b.text = short_text
	b.tone = bubble_tone if bubble_tone in TONES else "plain"
	b.detail = full_text
	b._bob = bob
	b._build()
	return b


func _build() -> void:
	var pill := text != ""
	var bg := Sprite3D.new()
	bg.name = "Paper"
	bg.texture = load("res://ui/skin/bubble_%s_%s.png" % ["pill" if pill else "round", tone])
	_style(bg, 20)
	bg.pixel_size = SIZE / 148.0
	add_child(bg)
	# The bubble's tail ends at this node's origin: lift the art so it sits above it.
	bg.position.y = SIZE * 0.5
	var ic := Sprite3D.new()
	ic.name = "Icon"
	var path := "res://ui/icons/%s.png" % icon_name
	if ResourceLoader.exists(path):
		ic.texture = load(path)
	_style(ic, 21)
	ic.pixel_size = SIZE * 0.58 / 128.0
	ic.position = Vector3(-SIZE * 0.36 if pill else 0.0, SIZE * 0.57, 0.0)
	add_child(ic)
	if pill:
		var lb := _label(text, 40, Color("5a3a22"))
		lb.name = "Short"
		lb.outline_size = 0
		lb.position = Vector3(SIZE * 0.32, SIZE * 0.57, 0.0)
		lb.render_priority = 22
		add_child(lb)
	if detail != "":
		_detail_label = _label(detail, 34, Color("fff7e8"))
		_detail_label.name = "Detail"
		_detail_label.outline_size = 12
		_detail_label.outline_modulate = Color({"plain": "5a3a22", "ready": "2f6f22", "warn": "8a5a1e", "alert": "7a2a1e"}[tone])
		# Above the bubble (below it would sit on the roof).
		_detail_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_detail_label.position = Vector3(0, SIZE * 1.12, 0)
		_detail_label.render_priority = 23
		_detail_label.outline_render_priority = 22
		_detail_label.visible = false
		add_child(_detail_label)


func _style(s: Sprite3D, prio: int) -> void:
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.render_priority = prio


func _label(t: String, size: int, col: Color) -> Label3D:
	var lb := Label3D.new()
	lb.text = t
	lb.font = UiKit.font(true)
	lb.font_size = size
	lb.pixel_size = 0.0042
	lb.modulate = col
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	return lb


## Is the full text showing (the farmer is close)? For tests.
func detail_shown() -> bool:
	return _detail_label != null and _detail_label.visible


func _process(delta: float) -> void:
	if _bob:
		_t += delta
		for n in ["Paper", "Icon", "Short"]:
			var c := get_node_or_null(n) as Node3D
			if c:
				c.position.y = (SIZE * 0.5 if n == "Paper" else SIZE * 0.57) + sin(_t * 3.0) * 0.03
	if _detail_label == null:
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.2
	var sc := get_tree().current_scene
	var p: Node3D = sc.get("player") if sc and "player" in sc else null
	if p == null or not is_instance_valid(p):
		_detail_label.visible = false
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if _shown == self:
		_shown_d = d
		if d >= DETAIL_RANGE:
			_shown = null
	elif d < DETAIL_RANGE and (_shown == null or not is_instance_valid(_shown) or d < _shown_d):
		_shown = self
		_shown_d = d
	_detail_label.visible = _shown == self


func _exit_tree() -> void:
	if _shown == self:
		_shown = null
