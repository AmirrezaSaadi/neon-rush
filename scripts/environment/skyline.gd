class_name Skyline
extends Node3D
## Distant city silhouettes + a low city plane.
##
## The skyline is kept at a constant distance ahead of the player so it reads
## as infinitely far away; the fog swallows the seam. One MultiMesh keeps the
## whole backdrop to a single draw call.

const DISTANCE := 205.0
const TOWER_COUNT := 90
const GRID := 3.2

var _target: Node3D
var _multimesh: MultiMeshInstance3D


func setup(target: Node3D) -> void:
	_target = target
	_build()
	global_position = Vector3(0, 0, target.global_position.z - DISTANCE)


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242

	var tower := BoxMesh.new()
	tower.size = Vector3(1, 1, 1)
	var tower_mat := Palette.mat(Color("0d0c1c"), 0.0, 0.2, 0.7)
	tower_mat.emission_enabled = true
	tower_mat.emission = Palette.PURPLE
	tower_mat.emission_energy_multiplier = 0.12
	tower.material = tower_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tower
	mm.instance_count = TOWER_COUNT

	for i in TOWER_COUNT:
		var side := -1.0 if (i % 2 == 0) else 1.0
		var x := side * rng.randf_range(12.0, 120.0)
		var z := rng.randf_range(-70.0, 40.0)
		var height := rng.randf_range(18.0, 90.0)
		var width := rng.randf_range(8.0, 22.0)
		var depth := rng.randf_range(8.0, 22.0)
		var basis := Basis(Vector3.UP, rng.randf_range(-0.2, 0.2))
		basis = basis.scaled(Vector3(width, height, depth))
		var origin := Vector3(x, height * 0.5 - 22.0, z)
		mm.set_instance_transform(i, Transform3D(basis, origin))

	_multimesh = MultiMeshInstance3D.new()
	_multimesh.name = "DistantTowers"
	_multimesh.multimesh = mm
	_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_multimesh)

	# A dark city plane far below the viaduct: reads as "the city continues".
	var plane := MeshInstance3D.new()
	var plane_mesh := PlaneMesh.new()
	plane_mesh.size = Vector2(1400, 1400)
	var plane_mat := Palette.mat(Color("07070f"), 0.0, 0.1, 0.85)
	plane_mesh.material = plane_mat
	plane.mesh = plane_mesh
	plane.position = Vector3(0, -26.0, 0)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)

	# Neon horizon strip just behind the towers.
	var horizon := MeshInstance3D.new()
	var horizon_mesh := BoxMesh.new()
	horizon_mesh.size = Vector3(900, 0.6, 0.6)
	horizon_mesh.material = Palette.mat(Palette.MAGENTA, 2.2, 0.0, 0.3)
	horizon.mesh = horizon_mesh
	horizon.position = Vector3(0, 6.0, 44.0)
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horizon)


func _process(_delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	# Follow in whole steps so the backdrop never appears to slide.
	global_position = Vector3(0, 0, _target.global_position.z - DISTANCE)
