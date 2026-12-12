extends Node3D
## Makes the farm look like the current season and weather:
## grass / tree / wheat colours, snow on the roofs, seasonal decorative crops and flowers,
## rain and snow particles around the camera, and how much the weather dims the light.

const GRASS := {
	"spring": ["5aa83c", "8acb50"], "summer": ["4f9a30", "76bb40"],
	"autumn": ["9aa23e", "c8b358"], "winter": ["d9e2ea", "f6f8fb"],
}
const WHEAT := {
	"spring": ["6fb244", "9bd264"], "summer": ["dea040", "f8d470"],
	"autumn": ["c98a34", "e8b85a"], "winter": ["dea040", "f8d470"],
}
## Leaf materials -> colour per season.
const LEAVES := {
	"leafsGreen": {"spring": "5fae3d", "summer": "4e9e34", "autumn": "e8892c", "winter": "dfe8e4"},
	"leafsDark": {"spring": "3f8a35", "summer": "347a2c", "autumn": "c25a24", "winter": "b9c8c2"},
	"M_Hedge": {"spring": "4f9a3a", "summer": "3f8a30", "autumn": "b9772e", "winter": "cfdad5"},
	"grass": {"spring": "6cbd45", "summer": "5aa83a", "autumn": "b5a64a", "winter": "e6ecef"},
}
const ROOFS := ["M_RoofTin", "M_RoofWood", "M_RoofWood2", "M_RoofTile", "M_Shingle", "M_Dome"]
## Decorative (non-farmable) plants in the scene, by node-name prefix -> seasons they show in.
const DECO := {
	"A_flower_": ["spring", "summer", "autumn"],
	"House_Flower": ["spring", "summer"],
	"A_crop_carrot": ["spring", "summer"],
	"A_crop_turnip": ["spring", "autumn"],
	"A_crops_leafsStage": ["spring", "summer", "autumn"],
	"A_crop_pumpkin": ["summer", "autumn"],
	"Cabbage": ["spring", "summer", "autumn"],
	"CabLeaf": ["spring", "summer", "autumn"],
	"Tomato": ["summer"],
	"TomLeaf": ["summer"],
	"A_crops_wheatStage": ["spring", "summer", "autumn"],
}
## How weather changes the light: [sun energy factor, grey mix for ambient + sky].
const WEATHER_LIGHT := {
	"sunny": [1.0, 0.0], "cloudy": [0.75, 0.2], "rain": [0.5, 0.45], "storm": [0.38, 0.6], "snow": [0.7, 0.3],
}

var farm: Node3D
var camera: Camera3D
var light_factor := 1.0
var grey_mix := 0.0
var flash := 0.0 # lightning, 0..1

var _deco := {} # prefix -> Array[Node3D]
var _wheat_mass: Array[MeshInstance3D] = []
var _leaf_mats := {} # name -> StandardMaterial3D (override copies)
var _roof_orig := {} # material name -> [color_a, color_b]
var _rain: CPUParticles3D
var _snow: CPUParticles3D
var _season := ""
var _weather := ""
var _thunder_t := 6.0
var _target_light := 1.0
var _target_grey := 0.0


func setup(farm_root: Node3D, cam: Camera3D) -> void:
	farm = farm_root
	camera = cam
	for n in farm.find_children("*", "Node3D", true, false):
		var nm: String = n.name
		for prefix in DECO:
			if nm.begins_with(prefix):
				if not _deco.has(prefix):
					_deco[prefix] = []
				_deco[prefix].append(n)
				break
	_scan(farm)
	FarmLook._build_table()
	for r in ROOFS:
		var m: ShaderMaterial = FarmLook._table.get(r)
		if m:
			_roof_orig[r] = [m.get_shader_parameter("color_a"), m.get_shader_parameter("color_b")]
	_rain = _make_rain()
	_snow = _make_snow()
	Game.weather_changed.connect(func(_w): refresh())
	Game.day_started.connect(func(_d): refresh())
	refresh()


## New trees etc. appeared (bought land): give them the seasonal leaf colours too.
func adopt(n: Node) -> void:
	_scan(n)
	_apply_season(_season)


## Leaf materials: give every mesh that uses one a shared override we can recolour.
func _scan(root: Node) -> void:
	FarmLook._build_table()
	var wheat: Material = FarmLook._table.get("M_WheatMass")
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for i in m3.mesh.get_surface_count():
			var src := m3.mesh.surface_get_material(i)
			if src == null:
				continue
			var key := src.resource_name.get_slice(".", 0)
			if (key == "M_WheatMass" or src == wheat) and not m3 in _wheat_mass:
				_wheat_mass.append(m3)
			if LEAVES.has(key):
				if not _leaf_mats.has(key):
					var cur := m3.get_surface_override_material(i)
					var base: Material = cur if cur != null else src
					var copy := base.duplicate() as BaseMaterial3D
					if copy:
						copy.metallic = 0.0
						copy.roughness = 0.85
					_leaf_mats[key] = copy
				if _leaf_mats[key]:
					m3.set_surface_override_material(i, _leaf_mats[key])


func refresh() -> void:
	var s := Game.season()
	if s != _season:
		_season = s
		_apply_season(s)
	if Game.weather != _weather:
		_weather = Game.weather
		_apply_weather(_weather)


func _apply_season(s: String) -> void:
	var g: ShaderMaterial = FarmLook._table.get("M_Grass")
	if g:
		g.set_shader_parameter("color_a", Color(GRASS[s][0]))
		g.set_shader_parameter("color_b", Color(GRASS[s][1]))
	var w: ShaderMaterial = FarmLook._table.get("M_WheatMass")
	if w:
		w.set_shader_parameter("color_a", Color(WHEAT[s][0]))
		w.set_shader_parameter("color_b", Color(WHEAT[s][1]))
		w.set_shader_parameter("color_c", Color(WHEAT[s][1]).lightened(0.15))
	for mi in _wheat_mass:
		if is_instance_valid(mi):
			mi.visible = s != "winter"
	for key in _leaf_mats:
		var m: BaseMaterial3D = _leaf_mats[key]
		if m:
			m.albedo_color = Color(LEAVES[key][s])
	for r in _roof_orig:
		var m: ShaderMaterial = FarmLook._table[r]
		var a: Color = _roof_orig[r][0]
		var b: Color = _roof_orig[r][1]
		# Snow builds up over the first days of winter.
		var snow := 0.75 * clampf(float(Game.day_of_season()) / 3.0, 0.34, 1.0) if s == "winter" else 0.0
		m.set_shader_parameter("color_a", a.lerp(Color("e9eef3"), snow))
		m.set_shader_parameter("color_b", b.lerp(Color("ffffff"), snow))
	# Our own buildings and the Quaternius ones: their shingles go white too.
	FarmPieces.snow_roofs(0.7 * clampf(float(Game.day_of_season()) / 3.0, 0.34, 1.0) if s == "winter" else 0.0)
	for prefix in _deco:
		var show: bool = s in DECO[prefix]
		for n in _deco[prefix]:
			if is_instance_valid(n):
				n.visible = show


func _apply_weather(w: String) -> void:
	var l: Array = WEATHER_LIGHT.get(w, [1.0, 0.0])
	_target_light = l[0]
	_target_grey = l[1]
	_rain.emitting = w in ["rain", "storm"]
	_rain.amount = 1400 if w == "storm" else 900
	_snow.emitting = w == "snow"
	_thunder_t = randf_range(4.0, 9.0)


func _process(delta: float) -> void:
	light_factor = lerpf(light_factor, _target_light, 1.0 - exp(-1.5 * delta))
	grey_mix = lerpf(grey_mix, _target_grey, 1.0 - exp(-1.5 * delta))
	if camera:
		var f: Vector3 = camera._focus
		_rain.global_position = Vector3(f.x, 7.0, f.z)
		_snow.global_position = Vector3(f.x, 6.0, f.z)
	flash = maxf(0.0, flash - delta * 2.5)
	if _weather == "storm" and Game.clock_running:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			_thunder_t = randf_range(7.0, 16.0)
			flash = 1.0
			get_tree().create_timer(randf_range(0.3, 1.2)).timeout.connect(func(): Sfx.play("thunder", -4.0, 0.1, 0))


func _particle_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m


func _make_rain() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.014, 0.42, 0.014)
	mesh.material = _particle_mat(Color(0.78, 0.86, 1.0, 0.55))
	p.mesh = mesh
	p.amount = 900
	p.lifetime = 0.55
	p.preprocess = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 0.2, 13)
	p.direction = Vector3(0.12, -1, 0.05)
	p.spread = 2.0
	p.initial_velocity_min = 13.0
	p.initial_velocity_max = 15.0
	p.gravity = Vector3.ZERO
	p.emitting = false
	p.local_coords = false
	add_child(p)
	return p


func _make_snow() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _particle_mat(Color(1, 1, 1, 0.9))
	p.mesh = mesh
	p.amount = 900
	p.lifetime = 5.5
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 0.3, 13)
	p.direction = Vector3(0.25, -1, 0.15)
	p.spread = 18.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, -0.15, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.emitting = false
	p.local_coords = false
	add_child(p)
	return p
