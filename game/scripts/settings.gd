extends Node
## Player settings (volumes, window, touch controls). Saved to user://settings.cfg, separate from the farm save.

signal changed

const PATH := "user://settings.cfg"
const TOUCH_MODES := ["auto", "on", "off"]

var master := 0.8
var music := 0.6
var sfx := 0.8
var ambience := 0.6
var fullscreen := false
var touch_mode := "auto"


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


func save() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "master", master)
	c.set_value("audio", "music", music)
	c.set_value("audio", "sfx", sfx)
	c.set_value("audio", "ambience", ambience)
	c.set_value("display", "fullscreen", fullscreen)
	c.set_value("controls", "touch_mode", touch_mode)
	c.save(PATH)


func apply() -> void:
	_vol("Master", master)
	_vol("Music", music)
	_vol("SFX", sfx)
	_vol("Ambience", ambience)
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
