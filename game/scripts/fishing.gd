extends Node3D
## build-8l: fishing (Marlon's pick: a minigame). Pick the rod, click the water (the lane pond by
## the dock, or one of your duck ponds). The farmer walks to the bank and casts; the bobber floats.
## When it dips and a "!" pops up, click (or tap) quickly to hook the fish. Then the catch meter:
## a fish bobs up and down a tall bar; hold the mouse button / finger / use key to lift the green
## zone, let go to let it sink. Keep the fish inside the zone to fill the meter on the right; if
## the meter runs empty the fish gets away. Which fish bite depends on the season, the hour and the
## weather (Game.FISH); each one moves its own way (speed, dart).

const BITE_WINDOW := 1.1 # seconds to hook it once the bobber dips
const ZONE_H := 0.3 # the green zone's height (share of the bar)
const FILL := 0.36 # meter gained per second with the fish in the zone
const DRAIN := 0.24 # ... lost per second without it
const BAR := Vector2(70, 380) # the bar on screen (px)
## build-8s: by size: the green zone's height, meter fill / drain per second, and how fast the
## fish moves (share of its own speed). "big" is the old tuning.
const SIZES := {
	"small": {"zone": 0.44, "fill": 0.52, "drain": 0.15, "speed": 0.6, "name": "Small fish: easy"},
	"medium": {"zone": 0.36, "fill": 0.44, "drain": 0.19, "speed": 0.8, "name": "Medium fish"},
	"big": {"zone": ZONE_H, "fill": FILL, "drain": DRAIN, "speed": 1.0, "name": "Big fish: hold on!"},
}
var zone_h := ZONE_H
var _sz: Dictionary = SIZES.big

var main: Node3D
var state := "" # "", walk, wait, bite, reel
var water := {}
var fish := ""
var autoplay := false # tests: the zone follows the fish
var caught := "" # the last fish landed (tests)
var lost := 0 # fish that got away (tests)

var _shore := Vector3.ZERO
var _bob_at := Vector3.ZERO
var _cast_from := Vector3.ZERO
var _t := 0.0
var _wait := 0.0
var _bobber: Node3D
var _line: MeshInstance3D
var _line_mesh: ImmediateMesh
var _mark: Label3D
var _rng := RandomNumberGenerator.new()
var _holding := false
# catch meter
var _ui: Control
var _zone: ColorRect
var _fish_icon: TextureRect
var _fill: ColorRect
var zone_y := 0.0 # bottom of the zone, 0..1-ZONE_H
var _zone_v := 0.0
var fish_y := 0.5 # 0 bottom .. 1 top
var _fish_goal := 0.5
var _fish_v := 0.0
var progress := 0.3


func _ready() -> void:
	_rng.randomize()


func busy() -> bool:
	return state != ""


# ---------- where the water is ----------
## The water at a ground point: {"where": "lane"|"pond", "c": centre, "rx", "rz"} or {}.
func water_at(p: Vector3) -> Dictionary:
	for w in waters():
		var dx: float = (p.x - w.c.x) / w.rx
		var dz: float = (p.z - w.c.z) / w.rz
		if dx * dx + dz * dz <= 1.0:
			return w
	return {}


func waters() -> Array:
	var out: Array = []
	var world = main.world
	if world == null:
		return out
	if world.pond_center != Vector3.INF:
		out.append({"where": "lane", "c": world.pond_center, "rx": 1.6, "rz": 1.12})
	for pc in Game.layout.get("pieces", []):
		if pc.kind == "pond" and Game.piece_done(pc):
			out.append({"where": "pond", "c": world.piece_center(pc), "rx": DuckPond.R_WATER, "rz": DuckPond.R_WATER})
	return out


# ---------- casting ----------
## Clicked water with the rod: walk to the bank nearest the farmer, then cast.
func start(w: Dictionary) -> void:
	cancel(false)
	water = w
	var c: Vector3 = w.c
	var here: Vector3 = main.player.global_position
	var d := Vector3(here.x - c.x, 0, here.z - c.z)
	if d.length() < 0.01:
		d = Vector3(0, 0, 1)
	d = d.normalized()
	# build-8m: stand on a bit of bank you can walk to (the lane pond is out past your hedge).
	var world = main.world
	if world and world.has_method("reaches"):
		var cands: Array = []
		for k in 16:
			var ang := TAU * k / 16.0
			var dd := Vector3(cos(ang), 0, sin(ang))
			cands.append(dd)
		cands.sort_custom(func(x, y): return (c + Vector3(x.x * w.rx, 0, x.z * w.rz)).distance_to(here) < (c + Vector3(y.x * w.rx, 0, y.z * w.rz)).distance_to(here))
		var found := false
		for dd in cands:
			var spot: Vector3 = c + Vector3(dd.x * w.rx, 0, dd.z * w.rz) + dd * 0.32
			spot.y = 0.0
			if world.reaches(here, spot):
				d = dd
				found = true
				break
		if not found:
			Game.toast.emit("Can't find a way to the water from here", "rod")
			return
	var edge := c + Vector3(d.x * w.rx, 0, d.z * w.rz)
	_shore = edge + d * 0.32
	_shore.y = 0.0
	_bob_at = edge - d * minf(0.6, minf(w.rx, w.rz) * 0.6)
	_bob_at.y = c.y + 0.03
	state = "walk"
	main.go_to(_shore, 0.12)


func cancel(say := true) -> void:
	if state == "" and _bobber == null:
		return
	if say and state in ["wait", "bite"]:
		Game.toast.emit("Reeled in", "rod")
	state = ""
	fish = ""
	_holding = false
	if _bobber:
		_bobber.queue_free()
		_bobber = null
	if _line:
		_line.queue_free()
		_line = null
	_close_ui()


func _cast() -> void:
	var p = main.player
	if Game.carried_count() >= Game.carry_capacity():
		Game.toast.emit("Your hands are full: put things away before fishing", "rod")
		cancel(false)
		return
	if Game.fish_here(str(water.where)).is_empty():
		Game.toast.emit("Nothing's biting here right now. Try another time of day, or the other pond", "rod")
		cancel(false)
		return
	if not Game.use_energy(Game.CAST_ENERGY):
		cancel(false)
		return
	_cast_from = p.global_position
	var at: float = p.do_action(_bob_at, "reach")
	await get_tree().create_timer(maxf(0.05, at)).timeout
	if state != "walk":
		return
	Sfx.play("water", -6.0, 0.2)
	_bobber = Node3D.new()
	_bobber.name = "Bobber"
	FarmPieces._ball(_bobber, 0.035, Vector3(0, 0.02, 0), FarmPieces.mat("d8402f", 0.4))
	FarmPieces._ball(_bobber, 0.026, Vector3(0, 0.055, 0), FarmPieces.mat("fbfaf5", 0.4))
	_bobber.position = _bob_at
	main.add_child(_bobber)
	_line_mesh = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.name = "FishingLine"
	_line.mesh = _line_mesh
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.95, 0.95, 0.9, 0.85)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.material_override = lm
	main.add_child(_line)
	fish = Game.roll_fish(str(water.where), _rng)
	_wait = _rng.randf_range(2.5, 7.0) * (0.7 if Game.is_wet() else 1.0)
	_t = 0.0
	state = "wait"


# ---------- input (main sends clicks here while fishing) ----------
func on_press(pressed: bool) -> void:
	_holding = pressed
	if not pressed:
		return
	match state:
		"wait":
			cancel()
		"bite":
			_hook()


func _hook() -> void:
	if _mark:
		_mark.queue_free()
		_mark = null
	state = "reel"
	_sz = SIZES.get(Game.fish_size(fish), SIZES.big)
	zone_h = float(_sz.zone)
	progress = 0.3
	zone_y = 0.0
	_zone_v = 0.0
	fish_y = 0.35
	_fish_goal = 0.6
	_open_ui()
	Sfx.play("select", -2.0)


## Tests: jump straight to a bite of this fish.
func debug_bite(id: String) -> void:
	if state == "":
		return
	fish = id
	_hook()


# ---------- every frame ----------
func _process(delta: float) -> void:
	if state == "":
		return
	var p = main.player
	match state:
		"walk":
			var dist := Vector2(p.global_position.x - _shore.x, p.global_position.z - _shore.z).length()
			if dist < 0.3 or (not p.is_auto_walking() and dist < 0.9):
				state = "walk" # (stays until the cast lands)
				if not p.is_auto_walking():
					_cast_once()
			elif not p.is_auto_walking():
				Game.toast.emit("Can't reach the water from here", "rod")
				cancel(false)
		"wait":
			_t += delta
			_float_bobber(delta, 0.0)
			if _moved_off():
				cancel()
				return
			if _t >= _wait:
				state = "bite"
				_t = 0.0
				_show_mark()
				Sfx.play("water", -2.0, 0.3)
		"bite":
			_t += delta
			_float_bobber(delta, -0.05)
			if _t >= BITE_WINDOW:
				Game.toast.emit("Too slow, it got away! Click as soon as the bobber dips", "rod")
				lost += 1
				cancel(false)
		"reel":
			_reel(delta)
			_float_bobber(delta, -0.03 + sin(Time.get_ticks_msec() * 0.02) * 0.015)
	_draw_line()


var _casting := false
func _cast_once() -> void:
	if _casting:
		return
	_casting = true
	await _cast()
	_casting = false


func _moved_off() -> bool:
	var q: Vector3 = main.player.global_position
	return Vector2(q.x - _cast_from.x, q.z - _cast_from.z).length() > 0.45


func _float_bobber(_delta: float, dip: float) -> void:
	if _bobber:
		_bobber.position.y = _bob_at.y + dip + sin(Time.get_ticks_msec() * 0.003) * 0.008


func _show_mark() -> void:
	_mark = Label3D.new()
	_mark.text = "!"
	_mark.font = UiKit.font(true)
	_mark.font_size = 96
	_mark.pixel_size = 0.004
	_mark.modulate = Color("ffd65a")
	_mark.outline_size = 18
	_mark.outline_modulate = Color("b5571a")
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.position = Vector3(0, 0.35, 0)
	_bobber.add_child(_mark)


func _draw_line() -> void:
	if _line_mesh == null or _bobber == null:
		return
	var a: Vector3 = main.player.rod_tip()
	if a == Vector3.INF:
		a = main.player.global_position + Vector3(0, 0.9, 0)
	var b := _bobber.global_position + Vector3(0, 0.05, 0)
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var tight := 0.25 if state == "reel" else 1.0
	for i in 9:
		var t := i / 8.0
		var q := a.lerp(b, t)
		q.y -= sin(PI * t) * 0.12 * tight
		_line_mesh.surface_add_vertex(q)
	_line_mesh.surface_end()


# ---------- the catch meter ----------
func _reel(delta: float) -> void:
	delta = minf(delta, 0.05) # a long frame (a hitch, a screenshot) mustn't fling the bar or empty the meter
	var f: Dictionary = Game.FISH.get(fish, {"speed": 0.4, "dart": 0.2})
	# The fish: drifts toward a goal; now and then darts to a new one (quicker fish dart more).
	var spd := (0.2 + 0.7 * float(f.speed)) * float(_sz.speed)
	if _rng.randf() < delta * (0.5 + float(f.dart) * float(_sz.speed) * 1.2) or absf(_fish_goal - fish_y) < 0.03:
		var jump := _rng.randf_range(0.15, 0.35 + 0.5 * float(f.dart))
		_fish_goal = clampf(fish_y + jump * (1.0 if _rng.randf() < 0.5 else -1.0), 0.04, 0.96)
	var want := clampf((_fish_goal - fish_y) * 6.0, -spd, spd)
	_fish_v = move_toward(_fish_v, want, delta * 4.0 * (1.0 + float(f.dart)))
	fish_y = clampf(fish_y + _fish_v * delta, 0.0, 1.0)
	# The zone: rises while you hold, sinks when you let go.
	var hold := _holding or Input.is_action_pressed("use") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if autoplay:
		hold = fish_y - (zone_y + zone_h * 0.5) > _zone_v * 0.35 # aims where the zone is heading
	_zone_v += (2.6 if hold else -2.3) * delta
	_zone_v = clampf(_zone_v, -1.3, 1.3)
	zone_y += _zone_v * delta
	if zone_y < 0.0:
		zone_y = 0.0
		_zone_v = -_zone_v * 0.25
	elif zone_y > 1.0 - zone_h:
		zone_y = 1.0 - zone_h
		_zone_v = -_zone_v * 0.25
	var inside := fish_y >= zone_y and fish_y <= zone_y + zone_h
	progress = clampf(progress + (float(_sz.fill) if inside else -float(_sz.drain)) * delta, 0.0, 1.0)
	_update_ui(inside)
	if progress >= 1.0:
		_land()
	elif progress <= 0.0:
		Game.toast.emit("It got away! Keep the fish inside the green bar", "rod")
		Sfx.play("error", -8.0)
		lost += 1
		cancel(false)
		if main.player.chibi:
			main.player.chibi.emote("sigh", true)


func _land() -> void:
	var id := fish
	Game.add_item(id)
	Game.fish_caught[id] = int(Game.fish_caught.get(id, 0)) + 1
	caught = id
	var first := int(Game.fish_caught[id]) == 1
	Sfx.play("chores_done", -4.0)
	Vfx.float_item(main, main.player.global_position + Vector3(0, 0.9, 0), id, 1)
	Game.toast.emit(("A new fish! " if first else "") + "You caught a %s %s" % [Game.fish_size(id), Game.item_name(id).to_lower()], id)
	cancel(false)
	if main.player.chibi:
		main.player.chibi.emote("happy", true) # build-8o: a little cheer
	main.save_game()


func _open_ui() -> void:
	_close_ui()
	_ui = Control.new()
	_ui.name = "CatchMeter"
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.position = main.get_viewport().get_visible_rect().size * 0.5 + Vector2(230, -BAR.y * 0.5) # right of the farmer
	main.hud.add_child(_ui)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color("fff7e8"), Color("8a5a36"), 14, 4, true, 0))
	frame.position = Vector2(-14, -14)
	frame.size = BAR + Vector2(28 + 40, 28)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(frame)
	var water_r := ColorRect.new()
	water_r.color = Color("6fb6d0")
	water_r.size = BAR
	water_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(water_r)
	_zone = ColorRect.new()
	_zone.color = Color(0.42, 0.78, 0.3, 0.85)
	_zone.size = Vector2(BAR.x, BAR.y * zone_h)
	_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_zone)
	_fish_icon = TextureRect.new()
	var ip := "res://ui/icons/fish.png"
	if ResourceLoader.exists(ip):
		_fish_icon.texture = load(ip)
	_fish_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fish_icon.size = Vector2(48, 48)
	_fish_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fish_icon)
	var meter_bg := ColorRect.new()
	meter_bg.color = Color("e2cfae")
	meter_bg.position = Vector2(BAR.x + 14, 0)
	meter_bg.size = Vector2(18, BAR.y)
	meter_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(meter_bg)
	_fill = ColorRect.new()
	_fill.color = Color("f0a529")
	_fill.position = Vector2(BAR.x + 14, BAR.y)
	_fill.size = Vector2(18, 0)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fill)
	var szl := UiKit.label(str(_sz.name), 18, UiKit.DARK)
	szl.name = "SizeLabel"
	szl.position = Vector2(-30, -48)
	_ui.add_child(szl)
	var hint := UiKit.label("Hold to lift the green bar", 18, UiKit.DARK)
	hint.position = Vector2(-30, BAR.y + 20)
	_ui.add_child(hint)
	_update_ui(false)


func _update_ui(inside: bool) -> void:
	if _ui == null:
		return
	_zone.position.y = BAR.y * (1.0 - zone_y - zone_h)
	_zone.color = Color(0.42, 0.78, 0.3, 0.95) if inside else Color(0.42, 0.78, 0.3, 0.6)
	_fish_icon.position = Vector2(BAR.x * 0.5 - 24, BAR.y * (1.0 - fish_y) - 24)
	_fish_icon.rotation = sin(Time.get_ticks_msec() * 0.012) * 0.25
	_fish_icon.pivot_offset = Vector2(24, 24)
	_fill.size.y = BAR.y * progress
	_fill.position.y = BAR.y * (1.0 - progress)
	_fill.color = Color("5fae3d") if inside else Color("f0a529")


func _close_ui() -> void:
	if _ui and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null
