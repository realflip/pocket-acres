class_name FarmLook
## Brings back the textured look of the Blender renders in the game.
## Blender's procedural materials (noise, gradients, wave stripes) don't survive glTF,
## so the farm model arrives with flat colours. This swaps those materials, by name,
## for small shaders that recreate them (world-space noise and local-space stripes).

const NOISE_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float scale = 0.06;   // world units -> noise uv
uniform float detail_scale = 0.4;
uniform float lo = 0.35;
uniform float hi = 0.7;
uniform float detail = 0.25;
uniform float streaks = 0.0;   // wheat straw streaks
uniform float roughness_v = 0.85;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise, wpos.xz * scale).r;
	float d = texture(noise, wpos.xz * detail_scale + vec2(0.37, 0.71)).r;
	float f = smoothstep(lo, hi, n + (d - 0.5) * detail);
	vec3 col = mix(color_a, color_b, f);
	if (streaks > 0.0) {
		float s = 0.5 + 0.5 * sin((wpos.x - wpos.z) * 90.0 + d * 12.0);
		col = mix(col, color_c, s * streaks);
	}
	ALBEDO = col;
	ROUGHNESS = roughness_v;
}
"""

const GRADIENT_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec3 color_low : source_color;
uniform vec3 color_mid : source_color;
uniform vec3 color_high : source_color;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float y_low = -1.6;
uniform float y_high = -0.2;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = clamp((wpos.y - y_low) / (y_high - y_low), 0.0, 1.0);
	float n = texture(noise, vec2(wpos.x + wpos.z, wpos.y * 3.0) * 0.25).r;
	t = clamp(t + (n - 0.5) * 0.35, 0.0, 1.0);
	vec3 col = t < 0.5 ? mix(color_low, color_mid, t * 2.0) : mix(color_mid, color_high, (t - 0.5) * 2.0);
	// soft horizontal strata
	col *= 0.93 + 0.07 * sin(wpos.y * 26.0 + n * 4.0);
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
"""

const STRIPE_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform float period = 0.1;
uniform int axis = 0;          // local axis the stripes vary along: 0=x, 1=y, 2=z
uniform bool saw = false;      // boards/shingles (hard edge) vs corrugation (smooth)
uniform float roughness_v = 0.7;
varying vec3 lpos;
void vertex() { lpos = VERTEX; }
void fragment() {
	float c = axis == 0 ? lpos.x : (axis == 1 ? lpos.y : lpos.z);
	float t = fract(c / period);
	float f = saw ? smoothstep(0.0, 0.85, t) : 0.5 + 0.5 * sin(t * 6.2831853);
	if (saw) { f *= smoothstep(1.0, 0.9, t); } // thin dark gap between boards
	ALBEDO = mix(color_a, color_b, f);
	ROUGHNESS = roughness_v;
}
"""

## Grass for the whole land: big patches of light and dark green, a fine speckle of blades,
## a few dry tufts, and a little bump so it catches the light. Dirt paths are painted in from
## a soft mask (a picture of where the roads are), so their edges are worn and uneven
## instead of square.
const GRASS_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 path_a : source_color = vec3(0.70, 0.55, 0.36);
uniform vec3 path_b : source_color = vec3(0.84, 0.70, 0.50);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(-17.0, -17.0, 34.0, 34.0);
uniform float mask_on = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h_at(vec2 p) {
	return texture(noise, p * 1.9 + vec2(0.11, 0.53)).r * 0.6 + texture(noise, vec2(p.x * 7.0, p.y * 1.4) + vec2(0.7, 0.2)).r * 0.4;
}
void fragment() {
	vec2 p = wpos.xz;
	float big = texture(noise, p * 0.045).r;
	float mid = texture(noise, p * 0.21 + vec2(0.31, 0.77)).r;
	float fine = texture(noise, p * 1.9 + vec2(0.11, 0.53)).r;
	float blade = texture(noise, vec2(p.x * 7.0, p.y * 1.4) + vec2(0.7, 0.2)).r;
	vec3 col = mix(color_a, color_b, smoothstep(0.3, 0.72, big + (mid - 0.5) * 0.35));
	col *= 0.9 + 0.19 * (fine * 0.6 + blade * 0.4);
	// warm dry patches and a few darker clumps
	col = mix(col, col * vec3(1.12, 1.06, 0.78), smoothstep(0.62, 0.8, mid) * 0.45);
	col *= 1.0 - 0.14 * smoothstep(0.66, 0.8, fine);
	// paths
	float pathf = 0.0;
	if (mask_on > 0.5) {
		vec2 muv = (p - mask_rect.xy) / mask_rect.zw;
		float m = texture(mask, muv).r;
		float edge = m + (mid - 0.5) * 0.45 + (fine - 0.5) * 0.3;
		pathf = smoothstep(0.42, 0.56, edge);
		vec3 pc = mix(path_a, path_b, smoothstep(0.3, 0.7, fine)) * (0.9 + 0.18 * mid);
		pc *= 1.0 - 0.25 * smoothstep(0.7, 0.85, texture(noise, p * 3.7).r); // pebbles
		// trodden grass just outside the path
		col = mix(col, col * vec3(1.06, 1.0, 0.8), smoothstep(0.2, 0.42, edge) * 0.5);
		col = mix(col, pc, pathf);
	}
	ALBEDO = col;
	ROUGHNESS = 0.92;
	// a small bump from the blade pattern (less on paths)
	float e = 0.02;
	float hx = h_at(p + vec2(e, 0.0)) - h_at(p - vec2(e, 0.0));
	float hz = h_at(p + vec2(0.0, e)) - h_at(p - vec2(0.0, e));
	float k = mix(0.9, 0.3, pathf);
	NORMAL_MAP = normalize(vec3(-hx * k * 6.0, -hz * k * 6.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
}
"""

## Tilled soil with furrows running across each tile; wet soil is darker and a little shiny.
const SOIL_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float period = 0.11;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise, wpos.xz * 1.6).r;
	float d = texture(noise, wpos.xz * 6.0 + vec2(0.4, 0.2)).r;
	float t = fract(wpos.z / period + (n - 0.5) * 0.35);
	float ridge = sin(t * 6.2831853) * 0.5 + 0.5;
	vec3 col = mix(color_a, color_b, ridge * 0.7 + (d - 0.5) * 0.4);
	col *= 0.9 + 0.2 * n;
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, wet);
	float slope = cos(t * 6.2831853);
	NORMAL_MAP = normalize(vec3(0.0, -slope * 0.9, 1.0)) * 0.5 + 0.5;
}
"""

static var _cache := {}
static var _noise_tex: NoiseTexture2D


static func _noise() -> NoiseTexture2D:
	if _noise_tex == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.02
		fn.fractal_octaves = 3
		_noise_tex = NoiseTexture2D.new()
		_noise_tex.width = 512
		_noise_tex.height = 512
		_noise_tex.seamless = true
		_noise_tex.noise = fn
		_noise_tex.generate_mipmaps = true
	return _noise_tex


static func _shader(code: String) -> Shader:
	if not _cache.has(code):
		var s := Shader.new()
		s.code = code
		_cache[code] = s
	return _cache[code]


static func _noise_mat(a: String, b: String, scale: float, lo: float, hi: float, extra := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(NOISE_SHADER)
	m.set_shader_parameter("color_a", Color(a))
	m.set_shader_parameter("color_b", Color(b))
	m.set_shader_parameter("color_c", Color(extra.get("c", b)))
	m.set_shader_parameter("noise", _noise())
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("lo", lo)
	m.set_shader_parameter("hi", hi)
	for k in ["detail", "detail_scale", "streaks", "roughness_v"]:
		if extra.has(k):
			m.set_shader_parameter(k, extra[k])
	return m


static func _stripe_mat(a: String, b: String, period: float, axis: int, saw: bool, rough: float = 0.7) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(STRIPE_SHADER)
	m.set_shader_parameter("color_a", Color(a))
	m.set_shader_parameter("color_b", Color(b))
	m.set_shader_parameter("period", period)
	m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("saw", saw)
	m.set_shader_parameter("roughness_v", rough)
	return m


## Material name (from Blender) -> replacement. Built once.
static var _table := {}


static func _build_table() -> void:
	if not _table.is_empty():
		return
	var soil := ShaderMaterial.new()
	soil.shader = _shader(GRADIENT_SHADER)
	soil.set_shader_parameter("color_low", Color("6a3f26"))
	soil.set_shader_parameter("color_mid", Color("8a5434"))
	soil.set_shader_parameter("color_high", Color("a8703f"))
	soil.set_shader_parameter("noise", _noise())
	_table = {
		"M_Grass": _grass_mat(),
		"M_SoilSide": soil,
		"M_WheatMass": _noise_mat("dea040", "f8d470", 0.35, 0.3, 0.7, {"detail": 0.5, "detail_scale": 2.5, "streaks": 0.25, "c": "f9e08a", "roughness_v": 0.8}),
		"M_Path": _noise_mat("cfa66e", "e2c08c", 0.12, 0.3, 0.75, {"detail": 0.4, "detail_scale": 1.6, "roughness_v": 0.95}),
		"M_Tilled": _noise_mat("6e4127", "8a5534", 0.2, 0.3, 0.75, {"detail": 0.5, "detail_scale": 2.0, "roughness_v": 0.98}),
		"M_RoofTin": _stripe_mat("6c7079", "8d929b", 0.07, 0, false, 0.55),
		"M_RoofWood": _stripe_mat("8a5a34", "a46c40", 0.09, 0, true, 0.8),
		"M_RoofWood2": _stripe_mat("7d5030", "9a6640", 0.08, 0, true, 0.8),
		"M_RoofTile": _stripe_mat("a94c35", "c7623f", 0.1, 1, true, 0.75),
		"M_Dome": _stripe_mat("9aa0a8", "b9bec5", 0.09, 0, false, 0.45),
		"M_Siding": _stripe_mat("e3d2b0", "f4e8cf", 0.09, 1, true, 0.85),
		"M_Shingle": _stripe_mat("4f4844", "6b625b", 0.085, 1, true, 0.85),
		"M_Deck": _stripe_mat("b58a5e", "c99f72", 0.1, 0, true, 0.8),
	}


static func _grass_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(GRASS_SHADER)
	m.set_shader_parameter("color_a", Color("5aa83c"))
	m.set_shader_parameter("color_b", Color("8acb50"))
	m.set_shader_parameter("noise", _noise())
	return m


## Tilled soil (furrows), dry or wet.
static func soil_mat(wet: bool) -> ShaderMaterial:
	var key := "soil_wet" if wet else "soil_dry"
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = _shader(SOIL_SHADER)
	m.set_shader_parameter("color_a", Color("3a2010") if wet else Color("5e3720"))
	m.set_shader_parameter("color_b", Color("5a3320") if wet else Color("8f5c38"))
	m.set_shader_parameter("noise", _noise())
	m.set_shader_parameter("wet", 1.0 if wet else 0.0)
	_cache[key] = m
	return m


## Walk the farm and swap matching materials.
static func apply(root: Node) -> int:
	_build_table()
	var swapped := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for i in m3.mesh.get_surface_count():
			var src := m3.mesh.surface_get_material(i)
			if src == null:
				continue
			var key := src.resource_name.get_slice(".", 0)
			if _table.has(key):
				m3.set_surface_override_material(i, _table[key])
				swapped += 1
	return swapped


## build-8d: the starter farm gets the same trees as the blank farm (our 7g models: two round
## broadleaf kinds, a poplar and a pine) in place of its old Kenney trees. Same spots and turns;
## the trees' own collision ("Tree-colonly") stays as it was. Returns how many were swapped.
static func new_trees(root: Node3D) -> int:
	var kinds := {"A_tree_oak": 0, "A_tree_fat": 1, "A_tree_detailed": 2, "A_tree_default": 3}
	var n := 0
	for c in root.get_children():
		var nm := String(c.name)
		if not nm.begins_with("A_tree_") or not c is Node3D:
			continue
		var base := nm.get_slice(".", 0).trim_suffix("_i")
		var old := c as Node3D
		var tr := FarmPieces.tree(int(kinds.get(base, n)) + 4 * (n % 2))
		tr.name = "Tree8d_%d" % n
		tr.position = old.position
		tr.rotation.y = old.rotation.y
		# The Kenney trees were scaled 1.3–2.0; ours are bigger to start with.
		tr.scale *= clampf(old.scale.x / 1.55, 0.85, 1.3)
		old.visible = false
		old.name = "Old_" + nm
		root.add_child(tr)
		n += 1
	return n
