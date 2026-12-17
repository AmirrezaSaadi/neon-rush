class_name FX
extends RefCounted
## Fire-and-forget particle bursts and small juice helpers.
##
## Every effect is a one-shot GPUParticles3D that frees itself, and all
## particles share a handful of cached billboard meshes.

static var _spark_cache: Dictionary = {}


static func _spark_mesh(color: Color, size: float = 0.22) -> QuadMesh:
	var key := "%s_%.2f" % [color.to_html(true), size]
	if _spark_cache.has(key):
		return _spark_cache[key]
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	quad.material = mat
	_spark_cache[key] = quad
	return quad


static func burst(parent: Node, pos: Vector3, color: Color, count: int = 16, speed: float = 6.0, lifetime: float = 0.55, size: float = 0.22, gravity: float = -6.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.7
	p.emitting = true
	p.draw_pass_1 = _spark_mesh(color, size)
	p.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	p.position = pos

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.25
	proc.direction = Vector3(0, 1, 0)
	proc.spread = 180.0
	proc.initial_velocity_min = speed * 0.4
	proc.initial_velocity_max = speed
	proc.gravity = Vector3(0, gravity, 0)
	proc.damping_min = 1.0
	proc.damping_max = 3.0
	proc.scale_min = 0.5
	proc.scale_max = 1.2
	proc.color = Color(color.r, color.g, color.b, 1.0)
	p.process_material = proc

	parent.add_child(p)
	var timer := p.get_tree().create_timer(lifetime + 0.5)
	timer.timeout.connect(p.queue_free)


static func ring(parent: Node, pos: Vector3, color: Color, radius: float = 1.2, lifetime: float = 0.4) -> void:
	## Flat expanding shockwave ring — used on crashes and power-up pickups.
	if parent == null or not parent.is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	torus.rings = 8
	torus.ring_segments = 24
	mi.mesh = torus
	mi.material_override = Palette.mat_transparent(color, 0.9, 3.0)
	mi.rotation_degrees = Vector3(90, 0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	var start_scale := maxf(0.05, radius * 0.2)
	mi.scale = Vector3.ONE * start_scale
	var tween := mi.create_tween().set_parallel(true)
	tween.tween_property(mi, "scale", Vector3.ONE * radius, lifetime)
	tween.tween_property(mi, "transparency", 1.0, lifetime)
	tween.chain().tween_callback(mi.queue_free)


## Quick squash & stretch on a node — reads as weight without physics.
## Works for both Control (Vector2 scale) and Node3D (Vector3 scale).
##
## The resting scale is remembered on the node and any previous pop is killed
## first. Without that, popping again mid-animation would use the *inflated*
## scale as the new base, and a coin trail would grow the label without bound.
static func pop(node: Node, amount: float = 0.25, duration: float = 0.22) -> void:
	if node == null or not node.is_inside_tree():
		return
	var base: Variant = node.get_meta("fx_pop_base", null)
	if base == null:
		base = node.get("scale")
		node.set_meta("fx_pop_base", base)
	var previous: Variant = node.get_meta("fx_pop_tween", null)
	if previous is Tween and (previous as Tween).is_valid():
		(previous as Tween).kill()

	var target: Variant
	if base is Vector3:
		target = (base as Vector3) * (1.0 + amount)
	elif base is Vector2:
		target = (base as Vector2) * (1.0 + amount)
	else:
		return

	node.set("scale", base)
	var tween := node.create_tween()
	node.set_meta("fx_pop_tween", tween)
	tween.tween_property(node, "scale", target, duration * 0.35)
	tween.tween_property(node, "scale", base, duration * 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
