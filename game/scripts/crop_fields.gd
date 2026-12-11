class_name CropFields
## Full, tall crops for the fields around your land (the ones for sale): golden wheat in
## rows, and tall corn. Each plant is a small clump of stalks built here in code (no outside
## art), drawn many times over with a MultiMesh, and swaying gently in the wind.
## Vertex colour: r = height along the plant (0 root .. 1 tip), g = how much it sways,
## b = which part (0 stalk / leaf, 1 ear / tassel).

const PLANT_SHADER := """
shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform vec3 color_a : source_color;   // stalk at the root
uniform vec3 color_b : source_color;   // stalk at the tip
uniform vec3 color_c : source_color;   // ears / tassels
uniform float wind = 1.0;
uniform float grow = 1.0;   // spring crops are still short
varying float vh;
varying float vpart;
void vertex() {
	VERTEX.y *= grow;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.4 + w.x * 0.8 + w.z * 0.55) + 0.35 * sin(TIME * 3.1 + w.x * 2.3);
	VERTEX.x += s * 0.035 * COLOR.g * wind;
	VERTEX.z += s * 0.02 * COLOR.g * wind;
	vh = COLOR.r;
	vpart = COLOR.b;
}
void fragment() {
	vec3 col = mix(color_a, color_b, smoothstep(0.0, 1.0, vh));
	col = mix(col, color_c, vpart);
	// a little darker deep inside the crop, lighter at the tips
	col *= 0.72 + 0.4 * vh;
	ALBEDO = col;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25) * (1.0 - vpart);
}
"""

const WHEAT := {
	"spring": ["4f8a2c", "8fcb56", "a6d46a"], "summer": ["b07a2c", "e9c25e", "f4d77a"],
	"autumn": ["9c6a2a", "dcae55", "e9c46e"], "winter": ["9c8a6a", "c8b48a", "d0bc92"],
}
const CORN := {
	"spring": ["3f7a2a", "7cbf4e", "a8c860"], "summer": ["3a7a28", "6fb243", "d9c15a"],
	"autumn": ["8a6a36", "c9a45c", "e0c27a"], "winter": ["8a7a5e", "b0a07c", "b8a684"],
}

static var _mats := {}
static var _meshes := {}


static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = FarmLook._shader(PLANT_SHADER)
		_mats[kind] = m
		set_season(Game.season())
	return _mats[kind]


static func set_season(s: String) -> void:
	for kind in _mats:
		var pal: Array = (WHEAT if kind == "wheat" else CORN)[s]
		var m: ShaderMaterial = _mats[kind]
		m.set_shader_parameter("color_a", Color(pal[0]))
		m.set_shader_parameter("color_b", Color(pal[1]))
		m.set_shader_parameter("color_c", Color(pal[2]))
		m.set_shader_parameter("wind", 0.0 if s == "winter" else 1.0)
		m.set_shader_parameter("grow", 0.62 if s == "spring" else 1.0)


## A thin blade (a flat strip) from a to b, width w at the root narrowing to the tip.
static func _blade(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h0: float, h1: float, sway: float, part: float, side: Vector3) -> void:
	var s0 := side.normalized() * w * 0.5
	var s1 := s0 * 0.25
	var c0 := Color(h0, sway * h0, part)
	var c1 := Color(h1, sway * h1, part)
	var verts := [[c0, a - s0], [c0, a + s0], [c1, b + s1], [c0, a - s0], [c1, b + s1], [c1, b - s1]]
	for v in verts:
		st.set_color(v[0])
		st.add_vertex(v[1])


## A spindle (an ear of wheat, a tassel): a stretched diamond, 4 sides.
static func _spindle(st: SurfaceTool, base: Vector3, tip: Vector3, r: float, h: float, sway: float) -> void:
	var mid := base.lerp(tip, 0.45)
	var ring: Array[Vector3] = []
	for k in 4:
		var a := k * PI * 0.5 + 0.4
		ring.append(mid + Vector3(cos(a), 0, sin(a)) * r)
	var c := Color(h, sway * h, 1.0)
	for k in 4:
		var p0: Vector3 = ring[k]
		var p1: Vector3 = ring[(k + 1) % 4]
		for tri in [[base, p1, p0], [tip, p0, p1]]:
			for v in tri:
				st.set_color(c)
				st.add_vertex(v)


## One clump of wheat: 7 stalks leaning out a little, each with an ear.
static func wheat_clump() -> ArrayMesh:
	if _meshes.has("wheat"):
		return _meshes["wheat"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.07)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(0.42, 0.55)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.07)
		var top := base + lean + Vector3(0, h, 0)
		_blade(st, base, top, 0.035, 0.0, 0.8, 1.0, 0.0, Vector3(-sin(a), 0, cos(a)))
		_blade(st, base, top, 0.035, 0.0, 0.8, 1.0, 0.0, Vector3(cos(a), 0, sin(a)))
		var ear_tip := top + lean * 0.6 + Vector3(0, 0.13, 0)
		_spindle(st, top, ear_tip, 0.024, 1.0, 1.0)
	# a couple of leaves low down
	for i in 3:
		var a := i * TAU / 3.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		_blade(st, Vector3(0, 0.05, 0), d * 0.16 + Vector3(0, 0.24, 0), 0.04, 0.1, 0.45, 0.6, 0.0, Vector3(-d.z, 0.3, d.x))
	st.generate_normals()
	var m := st.commit()
	_meshes["wheat"] = m
	return m


## One corn plant: a tall stalk, broad arching leaves, a tassel and a cob.
static func corn_plant() -> ArrayMesh:
	if _meshes.has("corn"):
		return _meshes["corn"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.02, 1.05, 0.0)
	_blade(st, Vector3.ZERO, top, 0.06, 0.0, 0.85, 1.0, 0.0, Vector3(1, 0, 0))
	_blade(st, Vector3.ZERO, top, 0.06, 0.0, 0.85, 1.0, 0.0, Vector3(0, 0, 1))
	for i in 6:
		var a := i * 2.3 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var y := 0.18 + i * 0.13
		var root := Vector3(0, y, 0)
		var midp := root + d * 0.2 + Vector3(0, 0.16, 0)
		var tip := root + d * 0.42 + Vector3(0, 0.02, 0)
		var side := Vector3(-d.z, 0, d.x)
		var h := y / 1.05
		_blade(st, root, midp, 0.09, h, h + 0.15, 0.8, 0.0, side)
		_blade(st, midp, tip, 0.08, h + 0.15, h + 0.25, 0.8, 0.0, side)
	# tassel
	for i in 4:
		var a := i * PI * 0.5
		_blade(st, top, top + Vector3(cos(a) * 0.08, 0.14, sin(a) * 0.08), 0.02, 0.9, 1.0, 1.0, 1.0, Vector3(-sin(a), 0, cos(a)))
	# a cob, leaning out from the stalk
	_spindle(st, Vector3(0.02, 0.5, 0), Vector3(0.1, 0.74, 0.03), 0.05, 0.6, 0.4)
	st.generate_normals()
	var m := st.commit()
	_meshes["corn"] = m
	return m


## Fill a w x h area (local, from 0,0) with rows of a crop. along_x: rows run along x.
## Returns the MultiMeshInstance3D.
static func plant_rows(kind: String, w: float, h: float, along_x: bool, salt: int, dense := true) -> MultiMeshInstance3D:
	var row_gap := 0.5 if kind == "wheat" else 0.62
	var step := (0.14 if kind == "wheat" else 0.3) / (1.0 if dense else 0.6)
	var length := (w if along_x else h) - 0.4
	var across := (h if along_x else w) - 0.3
	var nrows := int(across / row_gap)
	var off := ((h if along_x else w) - (nrows - 1) * row_gap) * 0.5
	var per := int(length / step)
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var xf: Array[Transform3D] = []
	for r in nrows:
		for k in per:
			for twin in (2 if kind == "wheat" else 1):
				var along := 0.2 + (k + rng.randf()) * step
				var c := off + r * row_gap + rng.randf_range(-0.09, 0.09) + (twin - 0.5) * 0.12
				var pos := Vector3(along, 0, c) if along_x else Vector3(c, 0, along)
				var s := rng.randf_range(0.85, 1.15)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s))
				xf.append(Transform3D(b, pos))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = wheat_clump() if kind == "wheat" else corn_plant()
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material(kind)
	mmi.name = "Crop_" + kind
	return mmi
