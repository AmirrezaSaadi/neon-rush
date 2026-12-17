class_name Palette
extends RefCounted
## Central art direction for Neon Rush: colours, shared materials and fast
## primitive-geometry helpers.
##
## Every visual in the game is built from these helpers, so the whole world
## shares one coherent, cel-clean neon look and we never allocate a duplicate
## material or mesh.

# --- Core palette ----------------------------------------------------------
const NIGHT := Color("0b0a18")
const ASPHALT := Color("141527")
const ASPHALT_DARK := Color("0e0f1c")
const STEEL := Color("3a3f5c")
const STEEL_LIGHT := Color("6b7194")
const WALL := Color("1b1b33")
const WALL_WARM := Color("241d3d")
const CYAN := Color("2ee8ff")
const MAGENTA := Color("ff2f8e")
const PURPLE := Color("8a5cff")
const AMBER := Color("ffc247")
const HAZARD := Color("ff7a1f")
const HAZARD_DARK := Color("b3243a")
const LIME := Color("9dff6a")
const RED := Color("ff4b5c")
const WHITE := Color("e9f2ff")

# --- Cached resources ------------------------------------------------------
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func clear_caches() -> void:
	_mat_cache.clear()
	_mesh_cache.clear()


## Shared StandardMaterial3D. `emission` is an HDR multiplier (>1 glows).
static func mat(color: Color, emission: float = 0.0, metallic: float = 0.0, roughness: float = 0.75) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f" % [color.to_html(true), emission, metallic, roughness]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.6
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m


## Translucent material (used for shields, ghosts, HUD-ish 3D bits).
static func mat_transparent(color: Color, alpha: float = 0.35, emission: float = 0.0) -> StandardMaterial3D:
	var c := Color(color.r, color.g, color.b, alpha)
	var key := "t_%s_%.2f_%.2f" % [c.to_html(true), alpha, emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.25
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m


static func _mesh_key(kind: String, size: Vector3) -> String:
	return "%s_%.3f_%.3f_%.3f" % [kind, size.x, size.y, size.z]


static func shared_box(size: Vector3) -> BoxMesh:
	var key := _mesh_key("box", size)
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := BoxMesh.new()
	m.size = size
	_mesh_cache[key] = m
	return m


static func shared_cylinder(radius: float, height: float, sides: int = 12) -> CylinderMesh:
	var key := _mesh_key("cyl", Vector3(radius, height, sides))
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	_mesh_cache[key] = m
	return m


# --- Primitive builders ----------------------------------------------------

static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, casts_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shared_box(size)
	mi.material_override = material
	mi.position = pos
	if not casts_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, sides: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shared_cylinder(radius, height, sides)
	mi.material_override = material
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, segments: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = maxi(4, segments / 2)
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Neon light strip: an emissive slab that reads as a glowing bar.
static func strip(parent: Node3D, size: Vector3, pos: Vector3, color: Color, energy: float = 2.6) -> MeshInstance3D:
	return box(parent, size, pos, mat(color, energy, 0.0, 0.4), false)


## A soft dark blob on the ground: the contact shadow that stops characters and
## obstacles from looking pasted onto the road.
static func blob_shadow(parent: Node3D, size: Vector2, material: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mi.mesh = quad
	mi.material_override = material if material != null else shadow_material()
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func shadow_material() -> StandardMaterial3D:
	var key := "blob_shadow"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.albedo_color = Color(0.0, 0.0, 0.0, 0.62)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = m
	return m


## A small OmniLight3D with a warm/neon tint, cheap range, no shadows.
static func point_light(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	return l
