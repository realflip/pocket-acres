extends Node
## Player settings (volumes, window, touch controls). Saved to user://settings.cfg, separate from the farm save.

signal changed

const PATH := "user://settings.cfg"
const TOUCH_MODES := ["auto", "on", "off"]
## Game speed: everything runs faster (walking, the clock, animals), so a day takes less real time.
const SPEEDS := [1.0, 1.5, 2.0]

var master := 0.8
var music := 0.6
var sfx := 0.8
var ambience := 0.6
var fullscreen := false
var touch_mode := "auto"
var game_speed := 1.0
var crop_bars := true
## build-9a (tester): the market asks "Buy this?" before it takes your coins.
var confirm_buy := true
var skip_ask := false # the autotest presses Buy without the question (never saved)
## The miniature look: a soft blur near the top and bottom of the screen.
var miniature := true
## Graphics: "auto" (full effects on PC, light on phones), "high" or "low".
const GRAPHICS := ["auto", "high", "low"]
var graphics := "auto"
## build-8l: the last version whose "What's new" card was shown.
var seen_version := ""


## Full lighting effects (ambient occlusion, bounce light, soft shadows, haze)? They need the
## Forward+ renderer, which PCs get; phones run the lighter Mobile renderer.
func high_graphics() -> bool:
	for x in OS.get_cmdline_user_args():
		if x == "--look=old":
			return false
	if graphics == "low":
		return false
	return RenderingServer.get_current_rendering_method() == "forward_plus"


func _enter_tree() -> void:
	for bus in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	_load()
	apply()


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	master = c.get_value("audio", "master", master)
	music = c.get_value("audio", "music", music)
	sfx = c.get_value("audio", "sfx", sfx)
	ambience = c.get_value("audio", "ambience", ambience)
	fullscreen = c.get_value("display", "fullscreen", fullscreen)
	touch_mode = c.get_value("controls", "touch_mode", touch_mode)
	game_speed = float(c.get_value("game", "speed", game_speed))
	crop_bars = bool(c.get_value("game", "crop_bars", crop_bars))
	confirm_buy = bool(c.get_value("game", "confirm_buy", confirm_buy))
	miniature = bool(c.get_value("display", "miniature", miniature))
	graphics = str(c.get_value("display", "graphics", graphics))
	seen_version = str(c.get_value("game", "seen_version", seen_version))
	if not graphics in GRAPHICS:
		graphics = "auto"


func save() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "master", master)
	c.set_value("audio", "music", music)
	c.set_value("audio", "sfx", sfx)
	c.set_value("audio", "ambience", ambience)
	c.set_value("display", "fullscreen", fullscreen)
	c.set_value("controls", "touch_mode", touch_mode)
	c.set_value("game", "speed", game_speed)
	c.set_value("game", "crop_bars", crop_bars)
	c.set_value("game", "confirm_buy", confirm_buy)
	c.set_value("display", "miniature", miniature)
	c.set_value("display", "graphics", graphics)
	c.set_value("game", "seen_version", seen_version)
	c.save(PATH)


func apply() -> void:
	_vol("Master", master)
	_vol("Music", music)
	_vol("SFX", sfx)
	_vol("Ambience", ambience)
	var testing := false
	for x in OS.get_cmdline_user_args():
		testing = testing or x.begins_with("--autotest")
	Engine.time_scale = 1.0 if testing else game_speed
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(want)
	changed.emit()


func set_value(key: String, value) -> void:
	set(key, value)
	apply()
	save()


## Should the on-screen joystick and buttons show?
func touch_enabled() -> bool:
	if "--touch" in OS.get_cmdline_user_args():
		return true
	match touch_mode:
		"on": return true
		"off": return false
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


static func _vol(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
