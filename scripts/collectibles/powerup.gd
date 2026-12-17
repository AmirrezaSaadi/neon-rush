class_name PowerUp
extends Area3D
## Rare pickup: Coin Magnet or Shield Boost. Both are timed and clearly
## telegraphed by colour, sound and a HUD timer.

signal released(node: PowerUp)

enum Kind { MAGNET, BOOST }

const GRAB_RADIUS := 1.0

var kind: int = Kind.MAGNET
var active: bool = false

var _visual: Node3D
var _spin: float = 0.0
var _bob_offset: float = 0.0
var _glow: OmniLight3D
var _pooled: bool = false


func _ready() -> void:
	name = "PowerUp"
	add_to_group("powerup")
	collision_layer = 1 << 4          # layer 5: "powerup"
	collision_mask = 1 << 1
	monitoring = false

	var shape := SphereShape3D.new()
	shape.radius = GRAB_RADIUS
	var collide := CollisionShape3D.new()
	collide.shape = shape
	add_child(collide)

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	area_entered.connect(_on_area_entered)
	visible = false
	set_physics_process(false)


func configure(kind_value: int) -> void:
	kind = kind_value
	_build_visual()


func _build_visual() -> void:
	for child in _visual.get_children():
		child.queue_free()

	var color := Palette.MAGENTA if kind == Kind.MAGNET else Palette.CYAN
	var dark := Palette.mat(Color("141330"), 0.0, 0.4, 0.4)

	var cage := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.46
	torus.rings = 12
	torus.ring_segments = 26
	cage.mesh = torus
	cage.material_override = Palette.mat(color, 3.2, 0.4, 0.25)
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(cage)

	if kind == Kind.MAGNET:
		# Horseshoe magnet silhouette: two prongs and a bridge.
		Palette.box(_visual, Vector3(0.5, 0.16, 0.16), Vector3(0, 0.14, 0), dark)
		Palette.box(_visual, Vector3(0.16, 0.45, 0.16), Vector3(-0.18, -0.1, 0), dark)
		Palette.box(_visual, Vector3(0.16, 0.45, 0.16), Vector3(0.18, -0.1, 0), dark)
		Palette.strip(_visual, Vector3(0.19, 0.14, 0.19), Vector3(-0.18, -0.3, 0), Palette.RED, 3.0)
		Palette.strip(_visual, Vector3(0.19, 0.14, 0.19), Vector3(0.18, -0.3, 0), Palette.WHITE, 2.4)
	else:
		# Shield crest.
		Palette.box(_visual, Vector3(0.42, 0.5, 0.12), Vector3(0, 0.05, 0), dark)
		var tip := Palette.box(_visual, Vector3(0.3, 0.3, 0.14), Vector3(0, -0.28, 0), dark)
		tip.rotation_degrees.z = 45.0
		Palette.strip(_visual, Vector3(0.3, 0.09, 0.14), Vector3(0, 0.16, 0), Palette.CYAN, 3.2)
		Palette.strip(_visual, Vector3(0.09, 0.3, 0.14), Vector3(0, 0.03, 0), Palette.CYAN, 3.2)

	_glow = Palette.point_light(_visual, Vector3.ZERO, color, 2.4, 6.0)
	_glow.set_meta("powerup_glow", true)


func activate(lane_x: float, height: float, z_position: float) -> void:
	position = Vector3(lane_x, height, z_position)
	_bob_offset = randf() * TAU
	active = true
	_pooled = false
	visible = true
	set_physics_process(true)
	set_deferred("monitoring", true)
	_visual.scale = Vector3.ONE


func deactivate() -> void:
	_release()


## Hands the pickup back to the pool exactly once.
func _release() -> void:
	if _pooled:
		return
	_pooled = true
	active = false
	visible = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	position = Vector3(0, -500, 0)
	released.emit(self)


func _physics_process(delta: float) -> void:
	if GameState.state == GameState.State.DEAD:
		return
	_spin += delta * 2.1
	_visual.rotation.y = _spin
	_visual.rotation.x = sin(_spin * 0.7) * 0.25
	_visual.position.y = sin(_spin * 1.3 + _bob_offset) * 0.12
	if _glow != null:
		_glow.light_energy = 2.0 + sin(_spin * 3.0) * 0.8


func _on_area_entered(area: Area3D) -> void:
	if not active or GameState.state == GameState.State.DEAD:
		return
	if area.collision_layer & (1 << 1) == 0:
		return
	pick_up()


func pick_up() -> void:
	if not active:
		return
	var color := Palette.MAGENTA if kind == Kind.MAGNET else Palette.CYAN
	var label := "magnet" if kind == Kind.MAGNET else "boost"

	FX.burst(get_parent(), global_position, color, 26, 8.0, 0.6, 0.26)
	FX.ring(get_parent(), global_position, color, 3.4, 0.5)
	AudioBank.play(label)
	if kind == Kind.MAGNET:
		GameState.activate_magnet()
	else:
		GameState.activate_boost()

	active = false
	_release()
