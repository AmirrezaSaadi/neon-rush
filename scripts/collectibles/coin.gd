class_name Coin
extends Area3D
## Spinning collectible with magnet attraction and a pop effect.

signal released(node: Coin)

const GRAB_RADIUS := 0.68

var active: bool = false

var _visual: Node3D
var _spin: float = 0.0
var _bob_offset: float = 0.0
var _magnet_speed: float = 0.0
var _player: Node3D
var _pooled: bool = false


func _ready() -> void:
	name = "Coin"
	add_to_group("coin")
	collision_layer = 1 << 3          # layer 4: "collectible"
	collision_mask = 1 << 1           # watch the player's hitbox
	monitoring = false

	var shape := SphereShape3D.new()
	shape.radius = GRAB_RADIUS
	var collide := CollisionShape3D.new()
	collide.shape = shape
	add_child(collide)

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_build_visual()

	area_entered.connect(_on_area_entered)
	visible = false
	set_physics_process(false)


func _build_visual() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.3
	torus.rings = 6
	torus.ring_segments = 20
	ring.mesh = torus
	ring.material_override = Palette.mat(Palette.AMBER, 2.8, 0.85, 0.25)
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(ring)

	var core := Palette.sphere(_visual, 0.11, Vector3.ZERO, Palette.mat(Palette.WHITE, 3.4, 0.0, 0.2), 8)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func activate(lane_x: float, height: float, z_position: float) -> void:
	position = Vector3(lane_x, height, z_position)
	_bob_offset = randf() * TAU
	_magnet_speed = 0.0
	active = true
	_pooled = false
	visible = true
	set_physics_process(true)
	set_deferred("monitoring", true)
	_visual.scale = Vector3.ONE


func deactivate() -> void:
	_release()


## Puts the coin back in the pool. Guarded so a coin can never be handed to
## the pool twice (which would make it spawn duplicate copies of itself).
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
	_spin += delta * 3.2
	_visual.rotation.y = _spin
	_visual.position.y = sin(_spin * 0.9 + _bob_offset) * 0.08

	# --- Magnet power-up ---
	if GameState.has_magnet():
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player")
		if _player != null:
			var to_player: Vector3 = (_player.global_position + Vector3(0, 0.95, 0)) - global_position
			var distance := to_player.length()
			if distance < GameState.MAGNET_RADIUS:
				_magnet_speed = minf(_magnet_speed + 55.0 * delta, 38.0)
				global_position += to_player.normalized() * _magnet_speed * delta
				_visual.rotation.z += delta * 6.0


func _on_area_entered(area: Area3D) -> void:
	if not active or GameState.state == GameState.State.DEAD:
		return
	if area.collision_layer & (1 << 1) == 0:
		return
	collect()


func collect() -> void:
	if not active:
		return
	set_deferred("monitoring", false)
	var streak := GameState.add_coin(global_position)
	AudioBank.play_coin_chain(streak)
	FX.burst(get_parent(), global_position, Palette.AMBER, 10, 4.5, 0.36, 0.16)

	# Little fly-to-HUD flourish before the coin is pooled again.
	_visual.scale = Vector3.ONE * 1.6
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_visual, "scale", Vector3(0.01, 0.01, 0.01), 0.18)
	tween.tween_property(self, "position:y", global_position.y + 0.5, 0.18)
	active = false
	set_physics_process(false)
	tween.chain().tween_callback(_release)
