class_name CropCalendar
extends Control
## build-8r: the crop calendar (a Journal tab). One row per crop, the four seasons as columns:
## a green bar where you can plant and still harvest, amber where it's too late to plant
## (it would wither before ripening), a red line for today and a star on each festival day.

const ICON := 26
const NAME_W := 104
const DAYS_W := 42
const CELL := 112
const ROW := 30
const HEAD := 34
const STATUS_W := 120
const GREEN := Color("6fb35a")
const GOLD := Color("d9b44a")
const AMBER := Color("f0a64a")
const GRID := Color("e2cfae")
const TODAY := Color("d0453a")

var _icons := {}
## For tests: crop -> its status text.
var status := {}


func _ready() -> void:
	custom_minimum_size = Vector2(ICON + 8 + NAME_W + DAYS_W + CELL * 4 + STATUS_W, HEAD + ROW * Game.SEEDS.size() + 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for sid in Game.SEEDS:
		var it: String = Game.CROPS[Game.ITEMS[sid].plants].item
		var p := "res://ui/icons/%s.png" % it
		if ResourceLoader.exists(p):
			_icons[sid] = load(p)


func _x0() -> float:
	return ICON + 8 + NAME_W + DAYS_W


## The last day of season s (0-3) you can plant crop and still harvest it, or -1 if none.
## Days count 1..season_days inside the season.
func last_plant_day(crop: String, s: int) -> int:
	var sname: String = Game.SEASONS[s]
	if not Game.in_season(crop, sname):
		return -1
	var left := Game.season_days # days in this season after day 0
	for k in range(1, 4):
		if Game.in_season(crop, Game.SEASONS[(s + k) % 4]):
			left += Game.season_days
		else:
			break
	# Planted on day d, it's ripe on day d + crop_days, which must be inside the window.
	return mini(Game.season_days, left - Game.crop_days(crop))


func _status(crop: String) -> String:
	var si := Game.season_index()
	if Game.in_season(crop):
		var left := Game.window_days_left(crop)
		var need := Game.crop_days(crop)
		if need <= left:
			var slack := left - need
			return "Plant now" if slack > 2 else ("Plant today!" if slack == 0 else "%d days left" % slack)
		return "Too late"
	for k in range(1, 4):
		var sn: String = Game.SEASONS[(si + k) % 4]
		if Game.in_season(crop, sn):
			return "In " + sn.capitalize()
	return ""


func _draw() -> void:
	var f := UiKit.font(true)
	var x0 := _x0()
	var si := Game.season_index()
	# Season headers, this season highlighted.
	for s in 4:
		var r := Rect2(x0 + s * CELL, 0, CELL - 4, HEAD - 6)
		draw_rect(r, Color("f6e3bd") if s == si else Color("fbf2e0"))
		var sn: String = Game.SEASONS[s].capitalize()
		draw_string(f, Vector2(r.position.x + 8, 20), sn, HORIZONTAL_ALIGNMENT_LEFT, CELL - 30, 16, UiKit.DARK)
		# Festival star.
		var fx := x0 + s * CELL + (Game.festival_day() - 0.5) / float(Game.season_days) * (CELL - 4)
		_star(Vector2(fx, HEAD - 3), 5.0, Color("e0607a"))
	draw_string(f, Vector2(ICON + 8 + NAME_W, 20), "Days", HORIZONTAL_ALIGNMENT_LEFT, DAYS_W, 14, UiKit.MUTED)
	draw_string(f, Vector2(x0 + CELL * 4 + 6, 20), "Now", HORIZONTAL_ALIGNMENT_LEFT, STATUS_W, 14, UiKit.MUTED)
	var y := float(HEAD)
	for sid in Game.SEEDS:
		var crop: String = Game.ITEMS[sid].plants
		if y > HEAD and int((y - HEAD) / ROW) % 2 == 1:
			draw_rect(Rect2(0, y, x0 + CELL * 4 + STATUS_W, ROW), Color(1, 1, 1, 0.35))
		if _icons.has(sid):
			draw_texture_rect(_icons[sid], Rect2(2, y + 2, ICON, ICON), false)
		var nm: String = Game.item_name(Game.CROPS[crop].item)
		draw_string(f, Vector2(ICON + 8, y + 20), nm, HORIZONTAL_ALIGNMENT_LEFT, NAME_W, 16, UiKit.DARK)
		draw_string(f, Vector2(ICON + 8 + NAME_W, y + 20), "%d" % Game.crop_days(crop), HORIZONTAL_ALIGNMENT_LEFT, DAYS_W, 15, UiKit.MUTED)
		var col := GOLD if crop in Game.FIELD_CROPS else GREEN
		for s in 4:
			var cx := x0 + s * CELL
			draw_rect(Rect2(cx, y + ROW - 2, CELL - 4, 1), GRID)
			var lp := last_plant_day(crop, s)
			if lp == -1:
				continue
			var w := CELL - 4.0
			var ok_w := clampf(lp / float(Game.season_days), 0.0, 1.0) * w
			if ok_w > 0.0:
				draw_rect(Rect2(cx, y + 8, ok_w, ROW - 16), col)
			if ok_w < w:
				draw_rect(Rect2(cx + ok_w, y + 8, w - ok_w, ROW - 16), AMBER)
		var st := _status(crop)
		status[crop] = st
		var sc := UiKit.GREEN_DARK if st.begins_with("Plant") else (Color("b8432f") if st == "Too late" or st.ends_with("left") else UiKit.MUTED)
		draw_string(f, Vector2(x0 + CELL * 4 + 6, y + 20), st, HORIZONTAL_ALIGNMENT_LEFT, STATUS_W, 15, sc)
		y += ROW
	# Today.
	var tx := x0 + si * CELL + (Game.day_of_season() - 0.5) / float(Game.season_days) * (CELL - 4)
	draw_rect(Rect2(tx - 1, 2, 3, y - 2), TODAY)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)
