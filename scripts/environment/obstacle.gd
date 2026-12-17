class_name Obstacle
extends Node3D
## A pooled hazard. Four kinds cover the classic runner vocabulary:
## jump over it, slide under it, change lane, or dodge a moving train.
##
## Art direction: amber/red always means "hazard" (nothing else in the corridor
## uses those hues), cyan/magenta always means "environment". Every hazard also
## gets a contact shadow so it sits on the road instead of floating over it.

signal released(node: Obstacle)
signal smashed(node: Obstacle)

enum Kind { BARRIER, OVERHEAD, BLOCKER, TRAIN }

const HEIGHT := {
	Kind.BARRIER: 0.98,      ## low: clear it with a jump
	Kind.OVERHEAD: 3.6,      ## hangs from 0.95 m upwards: slide under it
}

var kind: int = Kind.BARRIER
var lane: int = 1
var active: bool = false
var train_speed: float = 0.0

var _area: Area3D
var _shape: CollisionShape3D
var _box: BoxShape3D
var _visual: Node3D
var _built: bool = false
var _drift_phase: float = 0.0
var _pooled: bool = true


func _ready() -> void:
	name = "Obstacle"
	add_to_group("obstacle")
	position = Vector3(0, -500, 0)
	_area = Area3D.new()
	_area.name = "Hazard"
	_area.collision_layer = 1 << 2        # layer 3: "obstacle"
	_area.collision_mask = 0
	_area.monitoring = false
	_area.monitorable = false
	# The hazard Area3D is the node the player actually touches, so it carries
	# the group tag too (the Obstacle node is its parent).
	_area.add_to_group("obstacle")
	add_child(_area)
	_box = BoxShape3D.new()
	_shape = CollisionShape3D.new()
	_shape.shape = _box
	_area.add_child(_shape)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	set_physics_process(false)
	visible = false


# --- Pooling lifecycle -----------------------------------------------------

func configure(kind_value: int) -> void:
	kind = kind_value


func activate(lane_index: int, z_position: float, length: float = 0.0, speed: float = 0.0) -> void:
	if not _built:
		_build_visual()
		_built = true
	lane = lane_index
	position = Vector3(Player.LANE_X[lane_index], 0.0, z_position)
	visible = true
	active = true
	_pooled = false
	set_physics_process(true)
	_area.set_deferred("monitoring", true)
	_area.set_deferred("monitorable", true)
	if kind == Kind.TRAIN and length > 0.0:
		# Trains are long: recentre the body so the visuals match the collider.
		train_speed = speed
		set_meta("length", length)


func deactivate() -> void:
	_release()


## Returns the hazard to the pool. It must stop being monitorable as well as
## stop monitoring, or a parked instance sitting at the origin would be
## "touched" by the player the moment a new run starts.
func _release() -> void:
	if _pooled:
		return
	_pooled = true
	active = false
	visible = false
	set_physics_process(false)
	_area.set_deferred("monitoring", false)
	_area.set_deferred("monitorable", false)
	position = Vector3(0, -500, 0)
	released.emit(self)


## Called by the player when the shield/boost ploughs through this hazard.
func smash() -> void:
	if not active:
		return
	FX.burst(get_parent(), global_position + Vector3(0, 1.0, 0), Palette.MAGENTA, 22, 8.0, 0.55, 0.24)
	FX.ring(get_parent(), global_position + Vector3(0, 0.9, 0), Palette.HAZARD, 3.0, 0.45)
	deactivate()
	smashed.emit(self)


# --- Behaviour -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	# The run-over freeze: once the player is dead the world stops moving, so
	# nothing drifts past the wreck while the summary screen is up.
	if GameState.state == GameState.State.DEAD:
		return
	match kind:
		Kind.TRAIN:
			# Trains drive toward the player, shrinking the reaction window.
			position.z += train_speed * delta
			_drift_phase += delta * 2.0
			_visual.position.y = sin(_drift_phase) * 0.03
		Kind.BARRIER:
			_drift_phase += delta * 3.0
			_visual.scale.y = 1.0 + sin(_drift_phase) * 0.02


# --- Geometry --------------------------------------------------------------

func _build_visual() -> void:
	match kind:
		Kind.BARRIER:
			_build_barrier()
		Kind.OVERHEAD:
			_build_overhead()
		Kind.BLOCKER:
			_build_blocker()
		Kind.TRAIN:
			_build_train()


func _hazard_body() -> StandardMaterial3D:
	return Palette.mat(Color("3a3c6b"), 0.0, 0.3, 0.5)


func _build_barrier() -> void:
	## Waist-high hazard barrier: black/amber chevrons, a glowing top rail and a
	## flat bright top face so "this is low, jump it" reads instantly.
	var height: float = HEIGHT[Kind.BARRIER]
	var length := 1.0
	Palette.blob_shadow(_visual, Vector2(2.9, 1.7)).position = Vector3(0, 0.02, 0)
	Palette.box(_visual, Vector3(2.2, height * 0.72, length), Vector3(0, height * 0.36, 0), _hazard_body())
	# Top face: the single most important readability cue.
	Palette.strip(_visual, Vector3(2.32, 0.16, length + 0.1), Vector3(0, height * 0.9, 0), Palette.HAZARD, 3.4)
	# Diagonal chevrons on the face
	for i in 5:
		var x := -0.9 + float(i) * 0.45
		var stripe := Palette.strip(_visual, Vector3(0.18, height * 0.62, length + 0.06),
			Vector3(x, height * 0.36, 0), Palette.HAZARD, 1.6)
		stripe.rotation_degrees.z = 22.0
	Palette.strip(_visual, Vector3(2.24, 0.08, length + 0.04), Vector3(0, height * 0.12, 0), Palette.MAGENTA, 1.8)
	Palette.sphere(_visual, 0.11, Vector3(-1.0, height + 0.1, 0), Palette.mat(Palette.HAZARD, 4.0, 0.0, 0.2), 8)
	Palette.sphere(_visual, 0.11, Vector3(1.0, height + 0.1, 0), Palette.mat(Palette.HAZARD, 4.0, 0.0, 0.2), 8)
	Palette.point_light(_visual, Vector3(0, height + 0.4, 0), Palette.HAZARD, 1.6, 5.5)
	_set_collision(Vector3(2.2, height, length), Vector3(0, height * 0.5, 0))


func _build_overhead() -> void:
	## Hanging shutter. It starts at 0.95 m and runs off the top of the frame, so
	## jumping into it is never a way out. The clearance line is drawn as a
	## bright bar with downward chevrons above it — "duck here".
	var height: float = HEIGHT[Kind.OVERHEAD]
	var gap_y: float = 0.95
	Palette.blob_shadow(_visual, Vector2(2.7, 1.4)).position = Vector3(0, 0.02, 0)
	Palette.box(_visual, Vector3(2.3, height, 0.7), Vector3(0, gap_y + height * 0.5, 0), _hazard_body())
	# Clearance line: the thing the player must get under.
	Palette.strip(_visual, Vector3(2.36, 0.18, 0.76), Vector3(0, gap_y + 0.09, 0), Palette.HAZARD, 3.6)
	# Hazard panel above the line.
	Palette.box(_visual, Vector3(2.36, 0.5, 0.74), Vector3(0, gap_y + 0.55, 0),
		Palette.mat(Palette.HAZARD_DARK, 0.6, 0.0, 0.5))
	for i in 6:
		var x := -1.0 + float(i) * 0.4
		var stripe := Palette.strip(_visual, Vector3(0.12, 0.62, 0.76), Vector3(x, gap_y + 0.5, 0), Palette.RED, 1.6)
		stripe.rotation_degrees.z = 32.0
	# Downward chevrons = "slide under me".
	for i in 3:
		var x := -0.7 + float(i) * 0.7
		for side: float in [-1.0, 1.0]:
			var arm := Palette.strip(_visual, Vector3(0.42, 0.09, 0.78), Vector3(x + side * 0.16, gap_y + 1.35, 0), Palette.HAZARD, 3.0)
			arm.rotation_degrees.z = side * 38.0
	Palette.box(_visual, Vector3(2.5, 0.28, 0.86), Vector3(0, gap_y + height + 0.14, 0),
		Palette.mat(Palette.STEEL, 0.0, 0.6, 0.4))
	Palette.strip(_visual, Vector3(2.5, 0.08, 0.86), Vector3(0, gap_y + height + 0.3, 0), Palette.RED, 2.6)
	Palette.sphere(_visual, 0.12, Vector3(0, gap_y + height + 0.42, 0), Palette.mat(Palette.RED, 4.0, 0.0, 0.3), 8)
	Palette.point_light(_visual, Vector3(0, gap_y + 0.5, 0.45), Palette.RED, 1.3, 4.8)
	_set_collision(Vector3(2.3, height, 0.7), Vector3(0, gap_y + height * 0.5, 0))


func _build_blocker() -> void:
	## Full-height stack: only a lane change gets you past it. Bright cyan cap
	## keeps the silhouette readable at distance.
	Palette.blob_shadow(_visual, Vector2(2.8, 2.0)).position = Vector3(0, 0.02, 0)
	Palette.box(_visual, Vector3(2.1, 2.85, 1.5), Vector3(0, 1.43, 0), _hazard_body())
	# Bright top cap — hazard hue so it never reads as scenery.
	Palette.strip(_visual, Vector3(2.2, 0.18, 1.6), Vector3(0, 2.85, 0), Palette.HAZARD, 3.0)
	Palette.strip(_visual, Vector3(2.26, 0.1, 1.66), Vector3(0, 2.72, 0), Palette.HAZARD, 2.0)
	for i in 4:
		var y := 0.45 + float(i) * 0.7
		Palette.strip(_visual, Vector3(2.14, 0.06, 1.54), Vector3(0, y, 0), Palette.HAZARD, 1.5)
	# Face: warning chevrons the player sees head-on.
	for i in 3:
		var y := 1.15 + float(i) * 0.42
		for side: float in [-1.0, 1.0]:
			var arm := Palette.strip(_visual, Vector3(0.62, 0.12, 0.06), Vector3(side * 0.24, y, -0.76), Palette.HAZARD, 2.6)
			arm.rotation_degrees.z = side * 34.0
	Palette.strip(_visual, Vector3(0.14, 2.85, 0.06), Vector3(-1.02, 1.43, -0.76), Palette.RED, 2.4)
	Palette.strip(_visual, Vector3(0.14, 2.85, 0.06), Vector3(1.02, 1.43, -0.76), Palette.RED, 2.4)
	Palette.point_light(_visual, Vector3(0, 3.2, 0), Palette.HAZARD, 1.5, 5.5)
	_set_collision(Vector3(2.1, 2.85, 1.5), Vector3(0, 1.43, 0))


func _build_train() -> void:
	var length := 16.0
	Palette.blob_shadow(_visual, Vector2(2.8, length + 1.0)).position = Vector3(0, 0.02, 0)
	Palette.box(_visual, Vector3(2.2, 2.6, length), Vector3(0, 1.45, 0),
		Palette.mat(Color("353a68"), 0.0, 0.55, 0.35))
	# Window band + lit interior
	Palette.strip(_visual, Vector3(2.24, 0.55, length * 0.86), Vector3(0, 2.1, 0), Palette.CYAN, 1.7)
	Palette.strip(_visual, Vector3(2.26, 0.06, length * 0.9), Vector3(0, 1.8, 0), Palette.CYAN, 2.4)
	# Roof rail + underglow
	Palette.strip(_visual, Vector3(1.4, 0.08, length), Vector3(0, 2.8, 0), Palette.HAZARD, 2.4)
	Palette.strip(_visual, Vector3(2.28, 0.12, length), Vector3(0, 2.5, 0), Palette.HAZARD_DARK, 1.6)
	Palette.strip(_visual, Vector3(2.26, 0.1, length), Vector3(0, 0.18, 0), Palette.MAGENTA, 2.4)
	# Face: headlights + windscreen so it reads as "coming at you"
	Palette.strip(_visual, Vector3(1.5, 0.6, 0.08), Vector3(0, 2.1, -length * 0.5 - 0.04), Palette.CYAN, 2.2)
	Palette.sphere(_visual, 0.16, Vector3(-0.75, 0.75, -length * 0.5 - 0.06), Palette.mat(Palette.HAZARD, 4.0, 0.0, 0.2), 8)
	Palette.sphere(_visual, 0.16, Vector3(0.75, 0.75, -length * 0.5 - 0.06), Palette.mat(Palette.HAZARD, 4.0, 0.0, 0.2), 8)
	Palette.strip(_visual, Vector3(2.2, 0.16, 0.08), Vector3(0, 3.0, -length * 0.5 - 0.04), Palette.RED, 3.0)
	Palette.point_light(_visual, Vector3(0, 1.2, -length * 0.5 - 1.0), Palette.HAZARD, 2.2, 12.0)
	for i in 5:
		var z := -length * 0.4 + float(i) * (length * 0.2)
		Palette.box(_visual, Vector3(2.3, 0.5, 0.08), Vector3(0, 1.45, z),
			Palette.mat(Color("232a52"), 0.0, 0.4, 0.5))
	_set_collision(Vector3(2.2, 2.6, length), Vector3(0, 1.45, 0))


func _set_collision(size: Vector3, offset: Vector3) -> void:
	_box.size = size
	_shape.position = offset