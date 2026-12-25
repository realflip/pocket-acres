extends Node
## Sound effects, music and ambience (autoload "Sfx").
## Sfx.play("till") anywhere. Music crossfades between the day and night loops with the clock.

const SFX_DIR := "res://audio/sfx/"
const POOL_SIZE := 14
const MUSIC_DAY := "res://audio/music/music_day.ogg"
const MUSIC_NIGHT := "res://audio/music/music_night.ogg"
## build-9e: a day tune for each season and a new night one (written and played in code,
## tools/synth_seasons.py). Without them, or with SEASONAL false, the two older loops play.
const SEASONAL := true
const MUSIC_SEASON := "res://audio/music/music_%s.ogg"
const MUSIC_NIGHT_NEW := "res://audio/music/music_night2.ogg"
## UI sounds from the Kenney UI Pack (CC0, build-8b): a call to the old name plays the Kenney
## file instead, trimmed (dB) to sit at the level of our own sounds. Our synth versions stay as
## a fallback if a file is missing.
const UI_SOUNDS := {"click": ["ui_click", -5.0], "hover": ["ui_tap", -12.0], "select": ["ui_switch", -6.0]}

var _streams := {} # name -> AudioStream
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {} # name -> msec, stops machine-gun repeats
var _day_player: AudioStreamPlayer
var _night_player: AudioStreamPlayer
var _night := false
var _music_tween: Tween
var _bird_t := 3.0
var _coins := -1
var _chores_done := false
var music_enabled := true
var _amb: AudioStreamPlayer # rain / winter wind loop
var _amb_name := "" # main turns this off while the title is fading etc. if needed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dir := DirAccess.open(SFX_DIR)
	if dir:
		for f in dir.get_files():
			# Exported builds list ".ogg.import"/".ogg.remap" instead of ".ogg".
			var base := f.trim_suffix(".import").trim_suffix(".remap")
			if base.ends_with(".ogg"):
				_streams[base.get_basename()] = load(SFX_DIR + base)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_day_player = _music_player(_day_track())
	_night_player = _music_player(MUSIC_NIGHT_NEW if SEASONAL and ResourceLoader.exists(MUSIC_NIGHT_NEW) else MUSIC_NIGHT)
	_track = _day_track()
	Game.day_started.connect(func(_d): _season_music())
	_night_player.volume_db = -60.0
	_day_player.play()
	_night_player.play()

	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambience"
	add_child(_amb)
	Game.weather_changed.connect(func(_w): _update_ambience())
	Game.day_started.connect(func(_d): _update_ambience())
	_update_ambience.call_deferred()

	_coins = Game.coins
	Game.coins_changed.connect(_on_coins)
	Game.chores_changed.connect(_on_chores)
	Game.hotbar_changed.connect(func(_s): play("select", -4.0))


var _track := ""


func _day_track() -> String:
	var p := MUSIC_SEASON % Game.season()
	return p if SEASONAL and ResourceLoader.exists(p) else MUSIC_DAY


## A new season (or a loaded farm in another one): fade over to its tune.
func _season_music() -> void:
	var want := _day_track()
	if want == _track or _day_player == null:
		return
	_track = want
	var st: AudioStream = load(want)
	if st is AudioStreamOggVorbis:
		st.loop = true
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_day_player, "volume_db", -60.0, 0.1 if _night else 2.0)
	_music_tween.tween_callback(func():
		_day_player.stream = st
		_day_player.play())
	if not _night:
		_music_tween.tween_property(_day_player, "volume_db", 0.0, 2.0)


func _music_player(path: String) -> AudioStreamPlayer:
	var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "Music"
	add_child(p)
	return p


## Play a one-shot. pitch_var adds a little random pitch so repeats don't sound robotic.
func play(name: String, volume_db: float = 0.0, pitch_var: float = 0.06, min_gap_ms: int = 40) -> void:
	var s: AudioStream = _streams.get(name)
	if UI_SOUNDS.has(name) and _streams.has(UI_SOUNDS[name][0]):
		s = _streams[UI_SOUNDS[name][0]]
		volume_db += UI_SOUNDS[name][1]
	if s == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(name, -100000)) < min_gap_ms:
		return
	_last_play[name] = now
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.bus = "Ambience" if name.begins_with("bird") else "SFX"
	p.play()


## Which stream a name plays (the Kenney UI file for click/hover/select); for the autotest.
func stream_name(name: String) -> String:
	if UI_SOUNDS.has(name) and _streams.has(UI_SOUNDS[name][0]):
		return UI_SOUNDS[name][0]
	return name if _streams.has(name) else ""


func step() -> void:
	play("step%d" % randi_range(0, 3), -6.0, 0.1, 120)


## Horse hooves.
func hoof() -> void:
	play("hoof%d" % randi_range(0, 1), -7.0, 0.1, 120)


func _on_coins(v: int) -> void:
	if _coins >= 0 and v > _coins:
		play("coin", -2.0, 0.03, 90)
	_coins = v


func _on_chores() -> void:
	if Game.chores_rewarded and not _chores_done:
		play("chores_done")
	_chores_done = Game.chores_rewarded


func _process(delta: float) -> void:
	var h := Game.hour()
	var night := h >= 19.5 or h < 5.5
	if night != _night:
		_night = night
		_crossfade()
	# Birdsong on daytime farm (not in the rain; fewer in winter).
	if Game.clock_running and h >= 6.0 and h < 19.0 and not Game.is_wet():
		_bird_t -= delta
		if _bird_t <= 0.0:
			_bird_t = randf_range(2.5, 7.0) * (3.0 if Game.season() == "winter" else 1.0)
			play("bird%d" % randi_range(0, 3), randf_range(-14.0, -6.0), 0.12, 0)


## Rain loop on wet days, a soft wind in winter.
func _update_ambience() -> void:
	var want := ""
	if Game.is_wet():
		want = "amb_rain"
	elif Game.season() == "winter":
		want = "amb_wind"
	if want == _amb_name:
		return
	_amb_name = want
	if want == "":
		var tw := create_tween()
		tw.tween_property(_amb, "volume_db", -60.0, 2.0)
		tw.tween_callback(_amb.stop)
		return
	var st: AudioStream = _streams.get(want)
	if st is AudioStreamOggVorbis:
		st.loop = true
	_amb.stream = st
	_amb.volume_db = -40.0
	_amb.play()
	create_tween().tween_property(_amb, "volume_db", -4.0 if want == "amb_rain" else -10.0, 2.5)


func _crossfade() -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(_day_player, "volume_db", -60.0 if _night else 0.0, 4.0)
	_music_tween.tween_property(_night_player, "volume_db", 0.0 if _night else -60.0, 4.0)


## Called after loading/new game so coin/chore sounds don't fire for the restored values.
func sync() -> void:
	_coins = Game.coins
	_chores_done = Game.chores_rewarded
	_season_music()
