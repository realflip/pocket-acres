class_name GardenPlants
## build-8j (Marlon's Dec 18 sticky): garden crops you can tell apart while they grow.
## Before this every garden crop used the same two Kenney leaf models until it was ripe.
## Now each one is drawn here in code, in four growth stages, with its own shape:
##   turnip:  a rosette of broad, dark leaves; the purple-and-white top shows from stage 2
##   carrot:  fine feathery fronds, bright yellow-green; an orange shoulder from stage 2
##   potato:  a low bushy mound of small round leaves; white flowers from stage 2
##   tomato:  a plant climbing a wooden stake; yellow flowers, then small green fruit
##   pumpkin: a sprawling vine with big round leaves; a yellow flower, then a little green pumpkin
##   melon:   a lighter, lower vine with lobed leaves; a small striped melon
## Ripe turnips, carrots, pumpkins and melons keep their Kenney models; ripe tomatoes and
## potatoes are this plant's last stage plus their fruit (farm_plot._add_fruit).
## One mesh per crop and stage, coloured by vertex colour, shared by every tile.

const CROPS := ["turnip", "carrot", "potato", "tomato", "pumpkin", "melon"]
const STAGES := 4
## Everything below is modelled small; this sizes it to sit with the Kenney ripe crops.
const K := 1.5

static var _meshes := {}
static var _mat: StandardMaterial3D


static func has(crop: String) -> bool:
	return crop in CROPS


## Growth stage 0..3 from days grown (age >= 1) and days to ripe.
static func stage_for(age: int, days: int) -> int:
	if age >= days:
		return STAGES - 1
	return clampi(int(float(age) / maxf(1.0, float(days)) * STAGES), 0, STAGES - 1)


static func plant(crop: String, stage: int, salt: int = 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(crop, clampi(stage, 0, STAGES - 1))
	mi.material_override = material()
	mi.rotation.y = float(absi(salt) % 628) / 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.name = "Garden_%s_%d" % [crop, stage]
	return mi


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true # the colours below are picked in sRGB, like the rest of the game
		_mat.roughness = 0.88
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.backlight_enabled = true
		_mat.backlight = Color(0.08, 0.1, 0.04)
	return _mat


static func mesh(crop: String, s: int) -> ArrayMesh:
	var key := "%s:%d" % [crop, s]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(crop) + s * 7
	match crop:
		"turnip": _turnip(st, s, rng)
		"carrot": _carrot(st, s, rng)
		"potato": _potato(st, s, rng)
		"tomato": _tomato(st, s, rng)
		"pumpkin": _pumpkin(st, s, rng)
		"melon": _melon(st, s, rng)
	st.generate_normals()
	var m := st.commit()
	_meshes[key] = m
	return m


# ---------- building blocks ----------
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a * K)
	st.set_color(cb)
	st.add_vertex(b * K)
	st.set_color(cc)
	st.add_vertex(c * K)


## A leaf from `base` heading out along `dir` (flat), rising at `lift` radians and drooping
## toward its tip. width = widest point as a share of its length. Pointed or round tip.
static func _leaf(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, width: float, lift: float,
		droop: float, c0: Color, c1: Color, round_tip := false, curl := 0.0) -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var side := Vector3(-d.z, 0, d.x)
	var n := 6
	var mid: Array[Vector3] = []
	var hw: Array[float] = []
	for i in n + 1:
		var t := float(i) / n
		var p := base + d * (length * t * cos(lift)) + Vector3.UP * (length * t * sin(lift) - droop * length * t * t)
		mid.append(p)
		var prof := sqrt(maxf(0.0, 1.0 - pow(2.0 * t - 1.0, 2.0))) if round_tip else sin(PI * t)
		hw.append(length * width * 0.5 * prof)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var ca := c0.lerp(c1, t0)
		var cb := c0.lerp(c1, t1)
		# Folded a little along the midrib (curl lifts the edges), so it isn't paper-flat.
		var up0 := Vector3.UP * hw[i] * curl
		var up1 := Vector3.UP * hw[i + 1] * curl
		var l0 := mid[i] + side * hw[i] + up0
		var r0 := mid[i] - side * hw[i] + up0
		var l1 := mid[i + 1] + side * hw[i + 1] + up1
		var r1 := mid[i + 1] - side * hw[i + 1] + up1
		var e0 := ca.darkened(0.12)
		var e1 := cb.darkened(0.12)
		_tri(st, mid[i], l0, l1, ca, e0, e1)
		_tri(st, mid[i], l1, mid[i + 1], ca, e1, cb)
		_tri(st, mid[i], mid[i + 1], r1, ca, cb, e1)
		_tri(st, mid[i], r1, r0, ca, e1, e0)


## A thin stem: two crossed strips from a to b.
static func _stem(st: SurfaceTool, a: Vector3, b: Vector3, w: float, c0: Color, c1: Color) -> void:
	var d := (b - a).normalized()
	var s1 := d.cross(Vector3.FORWARD if absf(d.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized() * w * 0.5
	var s2 := d.cross(s1).normalized() * w * 0.5
	for s: Vector3 in [s1, s2]:
		_tri(st, a - s, a + s, b + s, c0, c0, c1)
		_tri(st, a - s, b + s, b - s, c0, c1, c1)


## A low-poly ball. `colf` picks each vertex's colour from its unit direction.
static func _ball(st: SurfaceTool, c: Vector3, r: Vector3, colf: Callable, seg := 8, rings := 5) -> void:
	var pts := []
	for j in rings + 1:
		var row := []
		var th := PI * float(j) / rings
		for i in seg + 1:
			var ph := TAU * float(i) / seg
			row.append(Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)))
		pts.append(row)
	for j in rings:
		for i in seg:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var cc: Vector3 = pts[j + 1][i + 1]
			var dd: Vector3 = pts[j + 1][i]
			var pa := c + a * r
			var pb := c + b * r
			var pc := c + cc * r
			var pd := c + dd * r
			_tri(st, pa, pc, pb, colf.call(a), colf.call(cc), colf.call(b))
			_tri(st, pa, pd, pc, colf.call(a), colf.call(dd), colf.call(cc))


static func _flat(c: Color) -> Callable:
	return func(_v: Vector3) -> Color: return c


## A five-petal flower seen from above (a tiny star) with a dot in the middle.
static func _flower(st: SurfaceTool, at: Vector3, r: float, petal: Color, eye: Color) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		var p := at + Vector3(cos(a), 0.15, sin(a)) * r
		var l := at + Vector3(cos(a + 0.5), 0.05, sin(a + 0.5)) * r * 0.45
		var rr := at + Vector3(cos(a - 0.5), 0.05, sin(a - 0.5)) * r * 0.45
		_tri(st, at, rr, p, eye, petal, petal)
		_tri(st, at, p, l, eye, petal, petal)
	_ball(st, at + Vector3(0, r * 0.15, 0), Vector3.ONE * r * 0.3, _flat(eye), 5, 3)


static func _dir(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


# ---------- the crops ----------
## Turnip: a rosette of broad, dark blue-green leaves; the purple-and-white top from stage 2.
static func _turnip(st: SurfaceTool, s: int, rng: RandomNumberGenerator) -> void:
	var n := 4 + s
	var length := 0.09 + 0.04 * s
	var c0 := Color("2f6b33")
	var c1 := Color("4f9a48")
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.25, 0.25)
		_leaf(st, Vector3(0, 0.02, 0) + _dir(a) * 0.012, _dir(a), length * rng.randf_range(0.85, 1.1), 0.62,
			deg_to_rad(rng.randf_range(52, 66)), 0.55, c0, c1, true, 0.25)
	if s >= 2:
		var r := 0.028 + 0.01 * (s - 2)
		var top := func(v: Vector3) -> Color: return Color("a4588f").lerp(Color("f3eee2"), clampf(0.55 - v.y, 0.0, 1.0))
		_ball(st, Vector3(0, 0.012, 0), Vector3(r, r * 0.75, r), top)


## Carrot: fine, feathery fronds; the orange shoulder peeks out from stage 2.
static func _carrot(st: SurfaceTool, s: int, rng: RandomNumberGenerator) -> void:
	var n := 5 + 2 * s
	var h := 0.09 + 0.05 * s
	var c0 := Color("5f9e2e")
	var c1 := Color("a8d65a")
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.3, 0.3)
		var lean := rng.randf_range(0.18, 0.4)
		var top := Vector3(cos(a) * h * lean, h * rng.randf_range(0.8, 1.1), sin(a) * h * lean)
		_stem(st, Vector3(0, 0.01, 0), top, 0.006, c0, c1)
		# Little leaflets in pairs up the stem.
		for k in 4:
			var t := 0.45 + 0.15 * k
			var p := Vector3(0, 0.01, 0).lerp(top, t)
			var ll := 0.03 * (1.15 - 0.2 * k) * (0.8 + 0.15 * s)
			for sd: float in [-1.0, 1.0]:
				var da := a + sd * 1.3
				_leaf(st, p, _dir(da), ll, 0.45, deg_to_rad(35), 0.3, c0.lerp(c1, t), c1, false)
	if s >= 2:
		_ball(st, Vector3(0, 0.0, 0), Vector3(0.024, 0.02, 0.024), _flat(Color("f08a2a")), 7, 4)


## Potato: a low, bushy mound of small round leaves; white flowers from stage 2.
static func _potato(st: SurfaceTool, s: int, rng: RandomNumberGenerator) -> void:
	var n := 8 + 4 * s
	var rad := 0.05 + 0.03 * s
	var hgt := 0.05 + 0.03 * s
	var c0 := Color("3f7d2c")
	var c1 := Color("6aa842")
	for i in n:
		var a := rng.randf() * TAU
		var t := rng.randf_range(0.2, 1.0)
		var base := Vector3(cos(a) * rad * t * 0.6, 0.015 + hgt * (1.0 - t * t * 0.6), sin(a) * rad * t * 0.6)
		_stem(st, Vector3(0, 0.0, 0), base, 0.006, c0, c0)
		_leaf(st, base, _dir(a), 0.05 + 0.012 * s, 0.75, deg_to_rad(rng.randf_range(10, 35)), 0.25, c0, c1, true, 0.2)
	if s >= 2:
		for k in 2 + s:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a) * rad * 0.35, hgt + 0.035, sin(a) * rad * 0.35)
			_flower(st, p, 0.016, Color("f4eefa"), Color("f2c53d"))


## Tomato: a plant tied up a wooden stake; yellow flowers, then small green fruit.
static func _tomato(st: SurfaceTool, s: int, rng: RandomNumberGenerator) -> void:
	var wood := Color("9a6a3c")
	_stem(st, Vector3(0.035, 0.0, 0.0), Vector3(0.035, 0.28, 0.0), 0.014, wood.darkened(0.15), wood)
	var h := 0.1 + 0.065 * s
	var c0 := Color("3d7a2a")
	var c1 := Color("6db143")
	_stem(st, Vector3(0, 0.0, 0), Vector3(0.012, h, 0.0), 0.012, c0, c1)
	var k := 0
	var y := 0.035
	while y < h:
		var a := k * 2.4 + rng.randf_range(-0.2, 0.2)
		var p := Vector3(0.006, y, 0)
		_leaf(st, p, _dir(a), 0.055 + 0.01 * s, 0.55, deg_to_rad(25), 0.35, c0, c1, false, 0.15)
		_leaf(st, p + _dir(a) * 0.03 + Vector3(0, 0.004, 0), _dir(a + 0.7), 0.03, 0.6, deg_to_rad(15), 0.2, c0, c1, true)
		y += 0.04
		k += 1
	if s >= 2:
		for i in 2:
			var a := rng.randf() * TAU
			_flower(st, Vector3(cos(a) * 0.04, h * 0.75 + 0.02 * i, sin(a) * 0.04), 0.012, Color("f3cf2e"), Color("d9a21a"))
	if s >= 3:
		for i in 3:
			var a := TAU * i / 3.0 + 0.4
			_ball(st, Vector3(cos(a) * 0.045, h * 0.5 + 0.02 * i, sin(a) * 0.045), Vector3.ONE * 0.02, _flat(Color("7cb648")), 6, 4)


## Pumpkin: a sprawling vine with big round leaves; a yellow flower, then a small green pumpkin.
static func _pumpkin(st: SurfaceTool, s: int, rng: RandomNumberGenerator) -> void:
	var c0 := Color("2f6e26")
	var c1 := Color("5c9e3a")
	var runners := 2 + mini(s, 2)
	var reach := 0.08 + 0.05 * s
	for r in runners:
		var a := TAU * r / runners + rng.randf_range(-0.3, 0.3)
		var end := _dir(a) * reach + Vector3(0, 0.012, 0)
		_stem(st, Vector3(0, 0.012, 0), end, 0.008, c0, c0)
		var leaves := 1 + mini(s, 2)
		for i in leaves:
			var t := (i + 1.0) / (leaves + 0.5)
			var p := Vector3(0, 0.012, 0).lerp(end, t)
			var la := a + (0.9 if i % 2 == 0 else -0.9)
			var stalk := p + Vector3(0, 0.03 + 0.008 * s, 0) + _dir(la) * 0.015
			_stem(st, p, stalk, 0.006, c0, c1)
			_leaf(st, stalk, _dir(la), 0.075 + 0.015 * s, 0.95, deg_to_rad(12), 0.15, c0, c1, true, 0.3)
	# A big leaf in the middle.
	_leaf(st, Vector3(0, 0.03 + 0.01 * s, 0), _dir(rng.randf() * TAU), 0.07 + 0.015 * s, 0.95, deg_to_rad(30), 0.2, c0, c1, true, 0.3)
	if s >= 1:
		var fa := rng.randf() * TAU
		_flower(st, _dir(fa) * reach * 0.6 + Vector3(0, 0.03, 0), 0.022, Color("f5b52a"), Color("e08a1a"))
	if s >= 2:
		var pa := rng.randf() * TAU
		var r := 0.03 + 0.012 * (s - 2)
		# Ribbed: darker lines down the sides.
		var ribs := func(v: Vector3) -> Color: return Color("5f9a3a") if fmod(absf(atan2(v.z, v.x)) * 8.0 / PI, 2.0) < 1.0 else Color("47812c")
		_ball(st, _dir(pa) * reach * 0.75 + Vector3(0, r * 0.7, 0), Vector3(r * 1.2, r * 0.85, r * 1.2), ribs, 12, 5)


## Melon: a lower, lighter vine with lobed leaves; small yellow flowers, then a striped melon.
static func _melon(st: SurfaceTool, s: int, rng: RandomNumberGenerator) -> void:
	var c0 := Color("4f8f36")
	var c1 := Color("8cc45a")
	var runners := 3 + mini(s, 2)
	var reach := 0.07 + 0.045 * s
	for r in runners:
		var a := TAU * r / runners + rng.randf_range(-0.35, 0.35)
		var end := _dir(a) * reach + Vector3(0, 0.008, 0)
		_stem(st, Vector3(0, 0.008, 0), end, 0.006, c0, c0)
		for i in 1 + mini(s, 2):
			var t := (i + 1.0) / (s + 2.5)
			var p := Vector3(0, 0.008, 0).lerp(end, t) + Vector3(0, 0.012, 0)
			# A lobed leaf: three small round lobes fanned out.
			var la := a + (1.0 if i % 2 == 0 else -1.0)
			for lobe: float in [-0.55, 0.0, 0.55]:
				_leaf(st, p, _dir(la + lobe), (0.04 + 0.008 * s) * (1.0 if lobe == 0.0 else 0.8), 0.8, deg_to_rad(18), 0.15, c0, c1, true, 0.2)
	if s >= 1:
		for i in 2:
			var fa := rng.randf() * TAU
			_flower(st, _dir(fa) * reach * 0.5 + Vector3(0, 0.025, 0), 0.014, Color("f3d43a"), Color("d9a21a"))
	if s >= 2:
		var pa := rng.randf() * TAU
		var r := 0.028 + 0.01 * (s - 2)
		var stripes := func(v: Vector3) -> Color: return Color("8fcf6a") if fmod(absf(atan2(v.z, v.x)) * 10.0 / PI, 2.0) < 1.0 else Color("4f8a35")
		_ball(st, _dir(pa) * reach * 0.7 + Vector3(0, r * 0.85, 0), Vector3(r * 1.1, r * 0.9, r), stripes, 12, 5)
