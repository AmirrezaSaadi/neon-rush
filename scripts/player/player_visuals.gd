class_name PlayerVisuals
extends Node3D
## Builds the runner out of primitives and animates it procedurally.
##
## No skeletal animation resources are needed: the pose targets for run, jump,
## fall, slide and death are blended in code, which keeps the character looking
## alive while staying dependency-free.

const BLEND_RATE := 14.0
const SLIDE_DROP := 0.62

var _rig: Node3D
var _root: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _fore_l: Node3D
var _fore_r: Node3D
var _thigh_l: Node3D
var _thigh_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _shield: MeshInstance3D
var _magnet_ring: MeshInstance3D
var _boost_trail: GPUParticles3D
var _blob: MeshInstance3D

var _phase: float = 0.0
var _lean: float = 0.0
var _death_spin: float = 0.0
var _dying: bool = false

# Blended pose values (current → target each frame).
var _p_thigh := Vector2.ZERO   # (left, right)
var _p_shin := Vector2.ZERO
var _p_arm := Vector2.ZERO
var _p_fore := Vector2.ZERO
var _p_root_y: float = 0.0
var _p_root_pitch: float = 0.0
var _p_torso_pitch: float = 0.0


func _init() -> void:
	name = "Visuals"


func _ready() -> void:
	_build()


func _build() -> void:
	# Brighter, slightly self-lit suit so the runner never reads as a black blob
	# against the dark road, with emissive joints that show the run cycle.
	var suit := Palette.mat(Color("3c3c78"), 0.22, 0.2, 0.55)
	var suit_dark := Palette.mat(Color("2b2b56"), 0.14, 0.15, 0.6)
	var trim := Palette.mat(Palette.CYAN, 2.6, 0.2, 0.35)
	var accent := Palette.mat(Palette.MAGENTA, 1.6, 0.1, 0.45)
	var skin := Palette.mat(Color("f2c9a0"), 0.0, 0.0, 0.8)
	var visor := Palette.mat(Color("7ff5ff"), 3.2, 0.3, 0.2)

	# Contact shadow (sits outside the rig so animation never moves it).
	_blob = Palette.blob_shadow(self, Vector2(1.35, 1.7))
	_blob.position = Vector3(0, 0.02, 0.05)

	# Rim light: lifts the silhouette off the dark road.
	Palette.point_light(self, Vector3(0, 1.75, 0.75), Color("cfeeff"), 2.2, 4.2)

	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.scale = Vector3(1.1, 1.1, 1.1)
	add_child(_rig)

	_root = Node3D.new()
	_root.name = "Root"
	_rig.add_child(_root)

	# --- Legs (thigh → shin → shoe) ---
	_thigh_l = _limb(_root, Vector3(-0.14, 0.9, 0), suit_dark, 0.14, 0.44)
	_thigh_r = _limb(_root, Vector3(0.14, 0.9, 0), suit_dark, 0.14, 0.44)
	_shin_l = _limb(_thigh_l, Vector3(0, -0.44, 0), suit, 0.12, 0.42)
	_shin_r = _limb(_thigh_r, Vector3(0, -0.44, 0), suit, 0.12, 0.42)
	Palette.strip(_thigh_l, Vector3(0.15, 0.07, 0.15), Vector3(0, -0.4, 0), Palette.CYAN, 2.2)
	Palette.strip(_thigh_r, Vector3(0.15, 0.07, 0.15), Vector3(0, -0.4, 0), Palette.CYAN, 2.2)
	Palette.strip(_shin_l, Vector3(0.14, 0.06, 0.14), Vector3(0, -0.16, 0), Palette.MAGENTA, 1.8)
	Palette.strip(_shin_r, Vector3(0.14, 0.06, 0.14), Vector3(0, -0.16, 0), Palette.MAGENTA, 1.8)
	_shoe(_shin_l, Vector3(0, -0.44, -0.06))
	_shoe(_shin_r, Vector3(0, -0.44, -0.06))

	# --- Torso ---
	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position = Vector3(0, 0.9, 0)
	_root.add_child(_torso)
	Palette.box(_torso, Vector3(0.52, 0.62, 0.3), Vector3(0, 0.32, 0), suit)
	Palette.strip(_torso, Vector3(0.5, 0.05, 0.32), Vector3(0, 0.46, 0), Palette.CYAN, 2.6)
	Palette.strip(_torso, Vector3(0.54, 0.08, 0.3), Vector3(0, 0.06, 0), Palette.MAGENTA, 1.8)
	# Jacket flare so the shoulders read at distance.
	Palette.box(_torso, Vector3(0.62, 0.2, 0.34), Vector3(0, 0.5, 0), suit)
	# Backpack
	Palette.box(_torso, Vector3(0.34, 0.42, 0.18), Vector3(0, 0.3, 0.22), suit_dark)
	Palette.strip(_torso, Vector3(0.1, 0.3, 0.02), Vector3(0, 0.3, 0.32), Palette.LIME, 2.2)

	# --- Head ---
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 0.72, 0)
	_torso.add_child(_head)
	Palette.sphere(_head, 0.17, Vector3.ZERO, skin, 12)
	Palette.box(_head, Vector3(0.3, 0.13, 0.06), Vector3(0, 0.02, -0.16), visor)
	Palette.box(_head, Vector3(0.34, 0.16, 0.3), Vector3(0, 0.11, 0.02), suit_dark)

	# --- Arms (shoulder → forearm) ---
	_arm_l = _limb(_torso, Vector3(-0.33, 0.52, 0), suit, 0.11, 0.32)
	_arm_r = _limb(_torso, Vector3(0.33, 0.52, 0), suit, 0.11, 0.32)
	_fore_l = _limb(_arm_l, Vector3(0, -0.32, 0), suit_dark, 0.1, 0.3)
	_fore_r = _limb(_arm_r, Vector3(0, -0.32, 0), suit_dark, 0.1, 0.3)
	Palette.box(_fore_l, Vector3(0.12, 0.07, 0.13), Vector3(0, -0.32, 0), trim)
	Palette.box(_fore_r, Vector3(0.12, 0.07, 0.13), Vector3(0, -0.32, 0), trim)

	# --- Power-up visuals (toggled at runtime) ---
	_shield = Palette.sphere(self, 1.05, Vector3(0, 1.0, 0), Palette.mat_transparent(Palette.CYAN, 0.16, 2.0), 16)
	_shield.visible = false

	_magnet_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.28
	torus.rings = 10
	torus.ring_segments = 28
	_magnet_ring.mesh = torus
	_magnet_ring.material_override = Palette.mat(Palette.MAGENTA, 3.0, 0.0, 0.3)
	_magnet_ring.position = Vector3(0, 0.95, 0)
	_magnet_ring.rotation_degrees = Vector3(90, 0, 0)
	_magnet_ring.visible = false
	add_child(_magnet_ring)

	_boost_trail = GPUParticles3D.new()
	_boost_trail.amount = 48
	_boost_trail.lifetime = 0.7
	_boost_trail.emitting = false
	_boost_trail.local_coords = false
	_boost_trail.visibility_aabb = AABB(Vector3(-4, -4, -14), Vector3(8, 8, 18))
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0, 0.15, 1)
	proc.spread = 22.0
	proc.initial_velocity_min = 6.0
	proc.initial_velocity_max = 12.0
	proc.gravity = Vector3.ZERO
	proc.scale_min = 0.4
	proc.scale_max = 1.0
	proc.color = Palette.CYAN
	_boost_trail.process_material = proc
	_boost_trail.draw_pass_1 = _trail_quad()
	_boost_trail.position = Vector3(0, 0.9, 0.4)
	add_child(_boost_trail)


func _limb(parent: Node3D, pivot: Vector3, material: Material, width: float, length: float) -> Node3D:
	## A pivot Node3D with a box limb hanging below it, so rotation.x swings it.
	var pivot_node := Node3D.new()
	pivot_node.position = pivot
	parent.add_child(pivot_node)
	Palette.box(pivot_node, Vector3(width, length, width), Vector3(0, -length * 0.5, 0), material)
	return pivot_node


func _shoe(parent: Node3D, offset: Vector3) -> void:
	Palette.box(parent, Vector3(0.16, 0.1, 0.3), offset, Palette.mat(Color("0f0e1e"), 0.0, 0.2, 0.5))
	Palette.strip(parent, Vector3(0.17, 0.04, 0.06), offset + Vector3(0, 0.02, -0.08), Palette.CYAN, 2.4)


func _trail_quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.26)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Palette.CYAN
	mat.emission_enabled = true
	mat.emission = Palette.CYAN
	mat.emission_energy_multiplier = 3.5
	quad.material = mat
	return quad


# --- Public toggles --------------------------------------------------------

func reset() -> void:
	_dying = false
	_death_spin = 0.0
	_phase = 0.0
	_p_thigh = Vector2.ZERO
	_p_shin = Vector2.ZERO
	_p_arm = Vector2.ZERO
	_p_fore = Vector2.ZERO
	_p_root_y = 0.0
	_p_root_pitch = 0.0
	_p_torso_pitch = 0.0
	_rig.rotation = Vector3.ZERO
	_rig.position = Vector3.ZERO
	_root.rotation = Vector3.ZERO
	_root.position = Vector3.ZERO


func set_shield(active: bool) -> void:
	if _shield.visible != active:
		_shield.visible = active
		if active:
			FX.ring(self, Vector3(0, 1.0, 0), Palette.CYAN, 2.2, 0.45)


func set_magnet(active: bool) -> void:
	_magnet_ring.visible = active


func set_boost(active: bool) -> void:
	_boost_trail.emitting = active


func set_dying(active: bool) -> void:
	_dying = active


# --- Animation -------------------------------------------------------------

func animate(delta: float, speed: float, lateral: float, vertical_velocity: float, dying: bool) -> void:
	if dying:
		_animate_death(delta)
		return

	var running := speed > 0.2
	var target_thigh := Vector2.ZERO
	var target_shin := Vector2.ZERO
	var target_arm := Vector2.ZERO
	var target_fore := Vector2.ZERO
	var target_root_y := 0.0
	var target_root_pitch := 0.0
	var target_torso_pitch := 0.0

	if _is_sliding():
		# Feet-first slide: lean the whole body back, legs extended forward.
		target_root_y = -SLIDE_DROP
		target_root_pitch = -1.05
		target_thigh = Vector2(-0.15, -0.05)
		target_shin = Vector2(-0.55, -0.65)
		target_arm = Vector2(-0.5, 0.4)
		target_fore = Vector2(-0.9, -0.9)
		target_torso_pitch = 0.35
	elif not _is_grounded():
		var rising := vertical_velocity > 1.0
		if rising:
			target_thigh = Vector2(-0.85, -0.25)
			target_shin = Vector2(0.95, 0.35)
			target_arm = Vector2(-1.9, -1.7)
			target_fore = Vector2(-0.5, -0.5)
		else:
			target_thigh = Vector2(0.5, -0.6)
			target_shin = Vector2(0.25, 0.8)
			target_arm = Vector2(-1.2, -1.5)
			target_fore = Vector2(-0.7, -0.4)
		target_root_pitch = 0.12
		target_torso_pitch = -0.06
	else:
		_phase += delta * (3.4 + speed * 0.62)
		var swing := sin(_phase)
		var counter := sin(_phase + PI)
		target_thigh = Vector2(swing * 0.95, counter * 0.95)
		target_shin = Vector2(maxf(0.0, -swing) * 1.35, maxf(0.0, -counter) * 1.35)
		target_arm = Vector2(counter * 0.85, swing * 0.85)
		target_fore = Vector2(-0.55 - absf(counter) * 0.35, -0.55 - absf(swing) * 0.35)
		target_root_y = absf(sin(_phase * 1.0)) * 0.05 + _land_squash() * -0.14
		target_torso_pitch = 0.1

	var fast := 1.0 - exp(-BLEND_RATE * delta)
	var slow := 1.0 - exp(-6.0 * delta)
	_p_thigh = _p_thigh.lerp(target_thigh, fast)
	_p_shin = _p_shin.lerp(target_shin, fast)
	_p_arm = _p_arm.lerp(target_arm, fast)
	_p_fore = _p_fore.lerp(target_fore, fast)
	_p_root_y = lerpf(_p_root_y, target_root_y, fast)
	var pitch_blend := slow if not running else fast
	_p_root_pitch = lerpf(_p_root_pitch, target_root_pitch, pitch_blend)
	_p_torso_pitch = lerpf(_p_torso_pitch, target_torso_pitch, pitch_blend)

	_thigh_l.rotation.x = _p_thigh.x
	_thigh_r.rotation.x = _p_thigh.y
	_shin_l.rotation.x = _p_shin.x
	_shin_r.rotation.x = _p_shin.y
	_arm_l.rotation.x = _p_arm.x
	_arm_r.rotation.x = _p_arm.y
	_fore_l.rotation.x = _p_fore.x
	_fore_r.rotation.x = _p_fore.y
	_root.position.y = _p_root_y
	_root.rotation.x = _p_root_pitch
	_torso.rotation.x = _p_torso_pitch

	# Speed lean + lane-switch bank.
	var speed_factor := clampf((speed - 12.0) / 24.0, 0.0, 1.0)
	_lean = lerpf(_lean, -0.1 - speed_factor * 0.14, slow)
	_rig.rotation.x = _lean
	_rig.rotation.z = lerpf(_rig.rotation.z, -clampf(lateral, -1.0, 1.0) * 0.3, fast)
	_root.rotation.y = lerpf(_root.rotation.y, -clampf(lateral, -1.0, 1.0) * 0.25, fast)

	_shield.rotation.y += delta * 1.2
	_magnet_ring.rotation.z += delta * 3.0
	_head.rotation.y = lerpf(_head.rotation.y, -_rig.rotation.z * 0.5, slow)

	# Contact shadow shrinks and fades as the runner leaves the ground.
	if _blob != null:
		var height := maxf(0.0, (get_parent() as Player).position.y)
		var shrink := 1.0 / (1.0 + height * 0.35)
		_blob.scale = Vector3(shrink, shrink, 1.0)
		_blob.transparency = clampf(height / 3.2, 0.0, 0.85)


func _animate_death(delta: float) -> void:
	_death_spin += delta * 7.0
	_rig.rotation.x = lerpf(_rig.rotation.x, -1.6, 1.0 - exp(-6.0 * delta))
	_rig.rotation.z += delta * 5.5
	_root.rotation.x = lerpf(_root.rotation.x, -0.6, 1.0 - exp(-5.0 * delta))
	_thigh_l.rotation.x = lerpf(_thigh_l.rotation.x, 1.1, 1.0 - exp(-7.0 * delta))
	_thigh_r.rotation.x = lerpf(_thigh_r.rotation.x, -0.9, 1.0 - exp(-7.0 * delta))
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.4, 1.0 - exp(-7.0 * delta))
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.2, 1.0 - exp(-7.0 * delta))
	_magnet_ring.visible = false
	_shield.visible = false
	_boost_trail.emitting = false


# --- Small helpers ---------------------------------------------------------

func _is_sliding() -> bool:
	var player := get_parent() as Player
	return player != null and player.sliding


func _is_grounded() -> bool:
	var player := get_parent() as Player
	return player == null or player.grounded


func _land_squash() -> float:
	var player := get_parent() as Player
	if player == null:
		return 0.0
	return clampf(player._land_squash, 0.0, 1.0)