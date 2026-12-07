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
		"M_Grass": _noise_mat("5aa83c", "8acb50", 0.05, 0.35, 0.72, {"detail": 0.35, "detail_scale": 0.9}),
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
