class_name ModelUtil
## Helpers for imported Kenney/Quaternius models.

## Kenney glTFs are exported as fully metallic and with teal "grass" greens.
## This swaps in matte, palette-matched copies (shared per source material).
static var _cache := {}

const RECOLOR := {
	"grass": Color("6cbd45"),
	"leafsGreen": Color("5fae3d"),
	"leafsDark": Color("3f8a35"),
	"leafsFall": Color("f08a24"),
}


static func fix_materials(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for i in m3.mesh.get_surface_count():
			var src := m3.mesh.surface_get_material(i)
			if src is BaseMaterial3D:
				m3.set_surface_override_material(i, _matte(src))


static func _matte(src: BaseMaterial3D) -> BaseMaterial3D:
	if _cache.has(src):
		return _cache[src]
	var m := src.duplicate() as BaseMaterial3D
	m.metallic = 0.0
	m.roughness = 0.8
	var base := src.resource_name.get_slice(".", 0)
	if RECOLOR.has(base):
		m.albedo_color = RECOLOR[base]
	_cache[src] = m
	return m


static func load_model(path: String) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	fix_materials(n)
	return n
