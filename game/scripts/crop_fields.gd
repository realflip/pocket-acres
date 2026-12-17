class_name CropFields
## Full, tall crops for the fields around your land (the ones for sale): golden wheat in
## rows, tall corn, rice. Since build-8a also the crops in your own big fields: every field
## crop (wheat, corn, rice, barley, oats, soybeans, sunflowers, canola) as a dense patch per
## tile that grows from green shoots to its ripe look (`tile_patch`). Each plant is a small clump of stalks built here in code (no outside
## art), drawn many times over with a MultiMesh, and swaying gently in the wind.
## Vertex colour: r = height along the plant (0 root .. 1 tip), g = how much it sways,
## b = which part (0 stalk / leaf, 1 ear / tassel).

const PLANT_SHADER := """
shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform vec3 color_a : source_color;   // stalk at the root
uniform vec3 color_b : source_color;   // stalk at the tip
uniform vec3 color_c : source_color;   // ears / tassels / petals (part 1)
uniform vec3 color_d : source_color;   // part 0.5: the sunflower's seed disc, soy pods
uniform bool has_d = false;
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
	if (has_d && vpart > 0.3 && vpart < 0.7) {
		col = color_d;
	} else {
		col = mix(col, color_c, step(0.7, vpart));
	}
	// a little darker deep inside the crop, lighter at the tips
	col *= 0.72 + 0.4 * vh;
	ALBEDO = col;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25) * (1.0 - vpart);
}
"""

const WHEAT := {
	"spring": ["4f8a2c", "8fcb56", "a6d46a"], "summer": ["b07a2c", "e9c25e", "f4d77a"],
	"autumn": ["bf8c38", "ecc462", "f8dc86"], "winter": ["9c8a6a", "c8b48a", "d0bc92"],
}
const CORN := {
	"spring": ["3f7a2a", "7cbf4e", "a8c860"], "summer": ["3a7a28", "6fb243", "d9c15a"],
	"autumn": ["a98c4a", "dcbc6c", "efd690"], "winter": ["8a7a5e", "b0a07c", "b8a684"],
}

## The for-sale rice fields: green paddies, golden in autumn.
const RICE := {
	"spring": ["3f7f2a", "7cc24a", "9fd060"], "summer": ["3c7c2a", "74bb46", "b8cf6a"],
	"autumn": ["a8a246", "dcd06a", "f0da80"], "winter": ["8f8466", "b8aa86", "c2b48e"],
}

## build-8a: your own big-field crops. Per kind: the plant mesh, its look growing (green) and
## ripe (stalk root, stalk tip, ears/flowers[, disc/pods]), and how it fills one 0.5 m tile:
## rows across the tile, plants per row, twin clumps, and its size in your field.
const GROWING := ["3f7f2a", "78bf4a", "9acc5c"]
const KINDS := {
	"wheat": {"ripe": ["b07a2c", "e9c25e", "f4d77a"], "rows": 2, "per": 4, "twin": 2, "size": 0.9},
	"corn": {"ripe": ["3a7a28", "6fb243", "d9c15a"], "rows": 1, "per": 2, "twin": 1, "size": 0.72},
	"rice": {"ripe": ["8a8a3a", "c9c060", "e3c770"], "rows": 2, "per": 3, "twin": 1, "size": 0.95},
	"barley": {"ripe": ["a2782e", "dcbb62", "ead08a"], "rows": 2, "per": 4, "twin": 2, "size": 0.9},
	"oats": {"ripe": ["9c8a48", "d8c88a", "efe2b0"], "rows": 2, "per": 4, "twin": 1, "size": 0.9},
	"soy": {"ripe": ["4f8a2c", "8cbf4a", "d2b46a"], "rows": 2, "per": 2, "twin": 1, "size": 1.0},
	"sunflower": {"ripe": ["3d7a2a", "6fae44", "f5c628", "5a3a1e"], "rows": 1, "per": 2, "twin": 1, "size": 0.78},
	"canola": {"ripe": ["3f7a2a", "74b04a", "f2d62a"], "rows": 2, "per": 2, "twin": 1, "size": 0.95},
}

static var _mats := {}
static var _meshes := {}
static var _tile_mats := {}


static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = FarmLook._shader(PLANT_SHADER)
		_mats[kind] = m
		set_season(Game.season())
	return _mats[kind]


static func set_season(s: String) -> void:
	for kind in _mats:
		var pal: Array = {"wheat": WHEAT, "rice": RICE}.get(kind, CORN)[s]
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
	var row_gap: float = {"wheat": 0.5, "rice": 0.4}.get(kind, 0.62)
	var step: float = float({"wheat": 0.14, "rice": 0.16}.get(kind, 0.3)) / (1.0 if dense else 0.6)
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
	mm.mesh = plant_mesh(kind)
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material(kind)
	mmi.name = "Crop_" + kind
	return mmi


# ---------- build-8a: more crops, and your own big fields ----------

## The mesh for one plant (or clump) of a crop.
static func plant_mesh(kind: String) -> ArrayMesh:
	match kind:
		"wheat":
			return wheat_clump()
		"rice":
			return _cached(kind, _rice)
		"barley":
			return _cached(kind, _barley)
		"oats":
			return _cached(kind, _oats)
		"soy":
			return _cached(kind, _soy)
		"sunflower":
			return _cached(kind, _sunflower)
		"canola":
			return _cached(kind, _canola)
	return corn_plant()


static func _cached(kind: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		build.call(st)
		st.generate_normals()
		_meshes[kind] = st.commit()
	return _meshes[kind]


## A stalk: two crossed blades.
static func _stalk(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h0: float, h1: float) -> void:
	_blade(st, a, b, w, h0, h1, 1.0, 0.0, Vector3(1, 0, 0))
	_blade(st, a, b, w, h0, h1, 1.0, 0.0, Vector3(0, 0, 1))


## Rice: a dense tuft of thin arching blades, panicles nodding over at the top.
static func _rice(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 11:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var h := rng.randf_range(0.32, 0.46)
		var mid := d * 0.05 + Vector3(0, h * 0.6, 0)
		var tip := d * rng.randf_range(0.12, 0.18) + Vector3(0, h, 0)
		_blade(st, Vector3.ZERO, mid, 0.03, 0.0, 0.5, 0.8, 0.0, Vector3(-d.z, 0, d.x))
		_blade(st, mid, tip, 0.026, 0.5, 0.85, 1.0, 0.0, Vector3(-d.z, 0, d.x))
	for i in 5:
		var a := i * TAU / 5.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var top := d * 0.05 + Vector3(0, rng.randf_range(0.42, 0.5), 0)
		_blade(st, Vector3.ZERO, top, 0.018, 0.0, 0.85, 1.0, 0.0, Vector3(-d.z, 0, d.x))
		# the panicle droops out and down
		_spindle(st, top, top + d * 0.12 - Vector3(0, 0.08, 0), 0.02, 1.0, 1.0)


## Barley: like wheat, with long whiskers (awns) on each ear.
static func _barley(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.07)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.08)
		var top := base + lean + Vector3(0, rng.randf_range(0.4, 0.5), 0)
		_stalk(st, base, top, 0.03, 0.0, 0.8)
		# barley ears nod a little
		var ear_tip := top + lean * 1.2 + Vector3(0, 0.1, 0)
		_spindle(st, top, ear_tip, 0.022, 1.0, 1.0)
		for k in 3:
			var aw := Vector3(cos(a + k * 2.1), 0, sin(a + k * 2.1)) * 0.03
			_blade(st, ear_tip - (ear_tip - top) * 0.3, ear_tip + aw + Vector3(0, 0.1, 0), 0.008, 1.0, 1.0, 1.0, 1.0, Vector3(-aw.z, 0, aw.x) + Vector3(0.001, 0, 0))
	for i in 3:
		var a := i * TAU / 3.0 + 0.9
		var d := Vector3(cos(a), 0, sin(a))
		_blade(st, Vector3(0, 0.05, 0), d * 0.15 + Vector3(0, 0.22, 0), 0.04, 0.1, 0.45, 0.6, 0.0, Vector3(-d.z, 0.3, d.x))


## Oats: taller, airy stalks with little spikelets dangling all the way up the top.
static func _oats(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.06)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.08)
		var top := base + lean + Vector3(0, rng.randf_range(0.5, 0.62), 0)
		_stalk(st, base, top, 0.022, 0.0, 0.9)
		for k in 5:
			var at := base.lerp(top, 0.68 + k * 0.07)
			var sd := Vector3(cos(a + k * 1.9), 0, sin(a + k * 1.9))
			_spindle(st, at, at + sd * 0.05 - Vector3(0, 0.05, 0), 0.012, 1.0, 1.0)
	for i in 3:
		var a := i * TAU / 3.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		_blade(st, Vector3(0, 0.04, 0), d * 0.15 + Vector3(0, 0.25, 0), 0.035, 0.1, 0.45, 0.6, 0.0, Vector3(-d.z, 0.3, d.x))


## Soybeans: a low round bush of broad leaves, pods tucked in along the stems.
static func _soy(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	_stalk(st, Vector3.ZERO, Vector3(0, 0.3, 0), 0.03, 0.0, 0.7)
	for i in 12:
		var a := i * 2.4 + rng.randf() * 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var y := 0.08 + (i % 4) * 0.07
		var root := Vector3(0, y, 0)
		var tip := root + d * rng.randf_range(0.12, 0.17) + Vector3(0, 0.06, 0)
		_blade(st, root, tip, 0.11, y / 0.35, minf(1.0, y / 0.35 + 0.3), 0.7, 0.0, Vector3(-d.z, 0.25, d.x))
	for i in 7:
		var a := i * 0.9 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var at := Vector3(0, 0.1 + (i % 3) * 0.06, 0) + d * 0.05
		_spindle(st, at, at + d * 0.03 - Vector3(0, 0.06, 0), 0.016, 0.6, 0.5)


## Sunflower: a tall stalk, big leaves, and a flower head (petals around a dark disc) facing out.
static func _sunflower(st: SurfaceTool) -> void:
	var top := Vector3(0.0, 1.05, 0.03)
	_stalk(st, Vector3.ZERO, top, 0.05, 0.0, 0.85)
	for i in 6:
		var a := i * 2.5 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var y := 0.2 + i * 0.13
		var root := Vector3(0, y, 0)
		var side := Vector3(-d.z, 0, d.x)
		var h := y / 1.05
		_blade(st, root, root + d * 0.12 + Vector3(0, 0.05, 0), 0.06, h, h + 0.05, 0.6, 0.0, side)
		_blade(st, root + d * 0.12 + Vector3(0, 0.05, 0), root + d * 0.24 - Vector3(0, 0.02, 0), 0.14, h + 0.05, h + 0.1, 0.6, 0.0, side)
	# The head faces +Z, tilted down a little.
	var c := top + Vector3(0, 0.02, 0.05)
	var face := Basis(Vector3.RIGHT, 0.35)
	var n := 10
	var disc_r := 0.085
	var cd := Color(1.0, 0.5, 0.5)
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var p0 := c + face * Vector3(cos(a0) * disc_r, sin(a0) * disc_r, 0)
		var p1 := c + face * Vector3(cos(a1) * disc_r, sin(a1) * disc_r, 0)
		for v in [c + face * Vector3(0, 0, 0.01), p0, p1]:
			st.set_color(cd)
			st.add_vertex(v)
	for k in 14:
		var a := TAU * k / 14.0
		var dir := face * Vector3(cos(a), sin(a), 0)
		var p := c + dir * disc_r * 0.9
		_blade(st, p, p + dir * 0.075 - face.z * 0.01, 0.05, 1.0, 1.0, 0.5, 1.0, face * Vector3(-sin(a), cos(a), 0))


## Canola: a leafy bush topped with clusters of bright yellow flowers.
static func _canola(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 5:
		var a := i * TAU / 5.0 + rng.randf() * 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var top := d * 0.07 + Vector3(0, rng.randf_range(0.42, 0.52), 0)
		_stalk(st, Vector3.ZERO, top, 0.02, 0.0, 0.85)
		for k in 3:
			var off := Vector3(cos(a + k * 2.1), 0, sin(a + k * 2.1)) * 0.035
			_spindle(st, top + off - Vector3(0, 0.03, 0), top + off * 1.3 + Vector3(0, 0.05, 0), 0.03, 1.0, 1.0)
	for i in 6:
		var a := i * TAU / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		_blade(st, Vector3(0, 0.04, 0), d * 0.16 + Vector3(0, 0.18, 0), 0.08, 0.1, 0.4, 0.5, 0.0, Vector3(-d.z, 0.3, d.x))


## The material for a crop in your own field: growing (green) or ripe.
static func tile_material(kind: String, ripe: bool) -> ShaderMaterial:
	var key := "%s_%s" % [kind, "r" if ripe else "g"]
	if not _tile_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FarmLook._shader(PLANT_SHADER)
		var info: Dictionary = KINDS.get(kind, KINDS.corn)
		var pal: Array = info.ripe if ripe else GROWING
		m.set_shader_parameter("color_a", Color(pal[0]))
		m.set_shader_parameter("color_b", Color(pal[1]))
		# Growing: the ears take on a hint of their ripe colour; flowers stay green buds.
		var bud: bool = kind in ["sunflower", "canola"]
		m.set_shader_parameter("color_c", Color(pal[2]) if ripe else (Color(GROWING[1]) if bud else Color(pal[2]).lerp(Color(info.ripe[2]), 0.25)))
		m.set_shader_parameter("has_d", pal.size() > 3)
		if pal.size() > 3:
			m.set_shader_parameter("color_d", Color(pal[3]))
		m.set_shader_parameter("wind", 1.0)
		m.set_shader_parameter("grow", 1.0)
		_tile_mats[key] = m
	return _tile_mats[key]


## One tile of a crop in your field: a dense patch, `g` grown (0.2 shoots .. 1 full), rows
## along x so neighbouring tiles join into long rows. `salt` varies the plants per tile.
static func tile_patch(kind: String, g: float, ripe: bool, salt: int, dense := true) -> MultiMeshInstance3D:
	var info: Dictionary = KINDS.get(kind, KINDS.corn)
	const T := 0.5
	var rows: int = info.rows
	var per: int = info.per if dense else maxi(1, int(info.per) - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var xf: Array[Transform3D] = []
	var size: float = info.size
	for r in rows:
		for k in per:
			for twin in int(info.twin):
				var x := -T * 0.5 + (k + 0.5 + rng.randf_range(-0.25, 0.25)) * T / per
				var z := -T * 0.5 + (r + 0.5) * T / rows + rng.randf_range(-0.04, 0.04) + (twin - 0.5) * 0.06 * (int(info.twin) - 1)
				var s := size * rng.randf_range(0.88, 1.12)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * lerpf(0.55, 1.0, g), s * g * rng.randf_range(0.92, 1.08), s * lerpf(0.55, 1.0, g)))
				xf.append(Transform3D(b, Vector3(x, 0, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = plant_mesh(kind)
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = tile_material(kind, ripe)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mmi.name = "Patch_" + kind
	return mmi
