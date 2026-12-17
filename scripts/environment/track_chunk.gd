class_name TrackChunk
extends Node3D
## One 30 m slice of the neon metro corridor.
##
## Six decoration variants are built once at start-up (see `build_variant`).
## Every chunk instance duplicates one of them at its first spawn and then
## re-randomises which feature groups are visible on each respawn, so the
## corridor keeps changing without allocating nodes during play.

const LENGTH := 30.0
const ROAD_HALF := 4.8
const PLATFORM_OUTER := 7.6

const SIGN_WORDS: Array[String] = ["NEON", "RUSH", "METRO", "GRID 7", "SYNTH", "SECTOR", "NIGHT CITY", "TURBO", "◆ ◆ ◆", "OVERDRIVE"]
## Amber/orange/red are reserved for hazards, so signage never uses them.
const SIGN_COLORS: Array[Color] = [Palette.CYAN, Palette.MAGENTA, Palette.PURPLE, Palette.LIME]

var begin_z: float = 0.0
var variant_index: int = -1
var active: bool = false

var _decor: Node3D
var _features: Array[Node3D] = []
var _signs: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []


func _ready() -> void:
	name = "Chunk"
	visible = false
	set_physics_process(false)


# --- Pooling lifecycle -----------------------------------------------------

func spawn(z_begin: float, variant: Node3D, variant_id: int, rng: RandomNumberGenerator) -> void:
	begin_z = z_begin
	position = Vector3(0, 0, z_begin)
	if _decor == null:
		# First spawn: take a private copy of the shared variant.
		_decor = variant.duplicate() as Node3D
		_decor.name = "Decor"
		add_child(_decor)
		_collect_tags(_decor)
		variant_index = variant_id
	_randomize(rng)
	visible = true
	active = true


func recycle() -> void:
	active = false
	visible = false


func _collect_tags(root: Node) -> void:
	_features.clear()
	_signs.clear()
	_labels.clear()
	var stack: Array[Node] = []
	for child in root.get_children():
		stack.append(child)
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.has_meta("feature"):
			_features.append(node as Node3D)
		if node.has_meta("sign"):
			_signs.append(node as MeshInstance3D)
		if node is Label3D:
			_labels.append(node as Label3D)
		for child in node.get_children():
			stack.append(child)


func _randomize(rng: RandomNumberGenerator) -> void:
	for feature in _features:
		if not is_instance_valid(feature):
			continue
		# Drop roughly a third of the scenery each time the chunk comes around.
		feature.visible = rng.randf() > 0.34
	for sign in _signs:
		if not is_instance_valid(sign):
			continue
		var color: Color = SIGN_COLORS[rng.randi_range(0, SIGN_COLORS.size() - 1)]
		sign.material_override = Palette.mat(color, 3.0, 0.0, 0.35)
	for label in _labels:
		if not is_instance_valid(label):
			continue
		label.text = SIGN_WORDS[rng.randi_range(0, SIGN_WORDS.size() - 1)]
		label.modulate = SIGN_COLORS[rng.randi_range(0, SIGN_COLORS.size() - 1)]


# --- Shared variant construction ------------------------------------------
# GDScript resolves static function calls in declaration order, so every helper
# below is declared before the function that calls it.

static func _feature(parent: Node3D, feature_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = feature_name
	node.set_meta("feature", true)
	parent.add_child(node)
	return node


static func _add_buildings(parent: Node3D, rng: RandomNumberGenerator, style: int) -> void:
	var body := Palette.mat(Color("16152c"), 0.0, 0.25, 0.62)
	var count := 3 if style == 1 else (1 if style == 3 else 2)
	for side: float in [-1.0, 1.0]:
		for i in count:
			var width := rng.randf_range(5.0, 9.0)
			var height := rng.randf_range(6.0, 17.0)
			var depth := rng.randf_range(7.0, 13.0)
			var x := side * (PLATFORM_OUTER + 2.0 + rng.randf_range(0.0, 2.5))
			var z := -rng.randf_range(2.0, LENGTH - depth * 0.5)
			var tower := _feature(parent, "Building")
			Palette.box(tower, Vector3(width, height, depth), Vector3(x, height * 0.5 - 0.5, z), body)
			# Lit window bands
			var bands := rng.randi_range(1, 3)
			for b in bands:
				var y := rng.randf_range(1.5, height - 1.0)
				var color: Color = SIGN_COLORS[rng.randi_range(0, SIGN_COLORS.size() - 1)]
				Palette.strip(tower, Vector3(width + 0.06, 0.34, depth + 0.06), Vector3(x, y, z), color, 1.1)
			Palette.strip(tower, Vector3(width * 0.9, 0.14, depth * 0.9), Vector3(x, height - 0.4, z), Palette.CYAN, 1.0)
			# Vertical holographic sign facing the track
			if rng.randf() < 0.75:
				var sign_height := rng.randf_range(3.0, minf(7.0, height - 1.0))
				var inner_x := x - side * (width * 0.5 + 0.25)
				var sign := Palette.strip(tower, Vector3(0.22, sign_height, 1.3),
					Vector3(inner_x, rng.randf_range(sign_height * 0.6 + 1.0, height - 0.8), z), Palette.CYAN, 3.0)
				sign.set_meta("sign", true)


static func _add_pillars(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var steel := Palette.mat(Color("2b2a4d"), 0.0, 0.6, 0.4)
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var node := _feature(parent, "Pillar")
			var z := -rng.randf_range(3.0, LENGTH - 3.0)
			var x := side * (PLATFORM_OUTER + 0.6)
			Palette.cylinder(node, 0.32, 7.6, Vector3(x, 3.8, z), steel, 10)
			Palette.strip(node, Vector3(0.8, 0.14, 0.8), Vector3(x, 7.5, z), Palette.CYAN, 2.4)
			Palette.strip(node, Vector3(0.36, 0.5, 0.36), Vector3(x, 2.4, z), Palette.MAGENTA, 1.6)


static func _add_beams(parent: Node3D, rng: RandomNumberGenerator, style: int) -> void:
	var steel := Palette.mat(Color("20203c"), 0.0, 0.6, 0.42)
	var count := 3 if style == 2 else (1 if style == 3 else 2)
	for i in count:
		var node := _feature(parent, "Beam")
		var z := -rng.randf_range(4.0, LENGTH - 4.0)
		Palette.box(node, Vector3(17.0, 0.6, 0.95), Vector3(0, 6.7, z), steel)
		Palette.strip(node, Vector3(17.0, 0.09, 0.62), Vector3(0, 6.35, z), Palette.PURPLE, 1.6)
		Palette.strip(node, Vector3(0.5, 0.5, 0.5), Vector3(0, 6.3, z), Palette.CYAN, 2.6)


static func _add_streetlights(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var node := _feature(parent, "Streetlight")
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var z := -rng.randf_range(5.0, LENGTH - 5.0)
	var x := side * (PLATFORM_OUTER - 0.5)
	Palette.cylinder(node, 0.16, 5.8, Vector3(x, 2.9, z), Palette.mat(Color("33324f"), 0.0, 0.7, 0.35), 8)
	Palette.strip(node, Vector3(1.1, 0.16, 0.45), Vector3(x - side * 0.5, 5.75, z), Color("dff2ff"), 3.0)
	Palette.point_light(node, Vector3(x - side * 0.6, 5.5, z), Color("cfe6ff"), 1.7, 11.0)


static func _add_billboard(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var node := _feature(parent, "Billboard")
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var z := -rng.randf_range(6.0, LENGTH - 6.0)
	var x := side * (PLATFORM_OUTER - 0.35)
	var color: Color = SIGN_COLORS[rng.randi_range(0, SIGN_COLORS.size() - 1)]

	Palette.box(node, Vector3(0.24, 2.1, 3.6), Vector3(x, 2.7, z), Palette.mat(Color("0f0e1f"), 0.0, 0.5, 0.4))
	Palette.strip(node, Vector3(0.3, 1.55, 3.0), Vector3(x - side * 0.02, 2.7, z), color, 2.0)
	Palette.box(node, Vector3(0.34, 0.3, 3.7), Vector3(x, 3.85, z), Palette.mat(Palette.STEEL, 0.0, 0.7, 0.3))
	Palette.box(node, Vector3(0.34, 0.55, 0.4), Vector3(x, 0.85, z), Palette.mat(Palette.STEEL, 0.0, 0.7, 0.3))
	Palette.point_light(node, Vector3(x - side * 0.9, 2.7, z), color, 1.8, 8.0)

	var label := Label3D.new()
	label.text = SIGN_WORDS[rng.randi_range(0, SIGN_WORDS.size() - 1)]
	label.font_size = 96
	label.pixel_size = 0.008
	label.width = 400.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.outline_size = 22
	label.outline_modulate = Color(0.01, 0.01, 0.04, 0.95)
	label.modulate = color
	label.shaded = false
	label.double_sided = true
	label.no_depth_test = false
	label.rotation_degrees = Vector3(0, 90.0 * -side, 0)
	label.position = Vector3(x - side * 0.16, 2.7, z)
	node.add_child(label)


static func _add_crates(parent: Node3D, rng: RandomNumberGenerator) -> void:
	## Stacks of shipping crates on the platform: cheap detail that breaks up
	## the repeating wall silhouette.
	var crate := Palette.mat(Color("26254a"), 0.0, 0.35, 0.55)
	var trim_a := Palette.mat(Palette.HAZARD, 1.4, 0.0, 0.4)
	var trim_b := Palette.mat(Palette.CYAN, 1.4, 0.0, 0.4)
	for side: float in [-1.0, 1.0]:
		if rng.randf() < 0.45:
			continue
		var node := _feature(parent, "Crates")
		var x := side * rng.randf_range(5.6, 6.9)
		var z := -rng.randf_range(4.0, LENGTH - 4.0)
		var stack := rng.randi_range(1, 3)
		for level in stack:
			var size := Vector3(rng.randf_range(1.0, 1.5), rng.randf_range(0.8, 1.1), rng.randf_range(1.0, 1.5))
			var y := 0.74 + size.y * 0.5 + float(level) * 0.95
			Palette.box(node, size, Vector3(x + rng.randf_range(-0.2, 0.2), y, z), crate)
			var edge := trim_a if rng.randf() < 0.5 else trim_b
			Palette.strip(node, Vector3(size.x + 0.04, 0.06, size.z + 0.04), Vector3(x, y + size.y * 0.4, z), edge.albedo_color, 1.2)


static func _add_pipes(parent: Node3D, rng: RandomNumberGenerator) -> void:
	## Service pipes running along the ceiling — extra parallax overhead.
	var steel := Palette.mat(Color("2f2e52"), 0.0, 0.65, 0.38)
	var node := _feature(parent, "Pipes")
	var y := rng.randf_range(4.4, 5.4)
	var x := rng.randf_range(-5.5, 5.5)
	var main_pipe := Palette.cylinder(node, 0.22, LENGTH, Vector3(x, y, -LENGTH * 0.5), steel, 8)
	main_pipe.rotation_degrees.x = 90.0
	var second_pipe := Palette.cylinder(node, 0.14, LENGTH, Vector3(x + 0.5, y + 0.35, -LENGTH * 0.5), steel, 8)
	second_pipe.rotation_degrees.x = 90.0
	for i in 3:
		var z := -float(i) * 11.0 - 4.0
		Palette.strip(node, Vector3(0.06, 0.06, 1.4), Vector3(x, y + 0.55, z), Palette.LIME, 1.4)


static func _add_road(root: Node3D) -> void:
	var road_mat := Palette.mat(Color("131327"), 0.0, 0.62, 0.34)
	Palette.box(root, Vector3(ROAD_HALF * 2.0, 0.5, LENGTH), Vector3(0, -0.25, -LENGTH * 0.5), road_mat)

	# Lane dividers (dashed) — a strong speed cue running under the player.
	for lane_divider: float in [-1.2, 1.2]:
		for i in 4:
			var z := -3.0 - float(i) * 7.5
			Palette.strip(root, Vector3(0.13, 0.025, 2.2), Vector3(lane_divider, 0.012, z), Palette.CYAN, 1.05)

	# Cross lines: subtle tech-floor grid.
	for i in 2:
		var z := -8.0 - float(i) * 15.0
		Palette.strip(root, Vector3(ROAD_HALF * 2.0 - 0.4, 0.02, 0.14), Vector3(0, 0.01, z), Palette.PURPLE, 0.9)

	# Neon lane edges: magenta on the left, cyan on the right.
	for side: float in [-1.0, 1.0]:
		var color: Color = Palette.MAGENTA if side < 0.0 else Palette.CYAN
		Palette.strip(root, Vector3(0.18, 0.16, LENGTH), Vector3(side * (ROAD_HALF - 0.02), 0.07, -LENGTH * 0.5), color, 2.4)
		Palette.strip(root, Vector3(0.07, 0.2, LENGTH), Vector3(side * (ROAD_HALF - 0.02), 0.1, -LENGTH * 0.5), Palette.WHITE, 1.4)


static func _add_platforms(root: Node3D) -> void:
	var deck := Palette.mat(Color("191835"), 0.0, 0.28, 0.62)
	for side: float in [-1.0, 1.0]:
		var center_x := side * ((ROAD_HALF + PLATFORM_OUTER) * 0.5)
		Palette.box(root, Vector3(PLATFORM_OUTER - ROAD_HALF, 0.74, LENGTH), Vector3(center_x, 0.37, -LENGTH * 0.5), deck)
		Palette.strip(root, Vector3(0.16, 0.06, LENGTH), Vector3(side * (ROAD_HALF + 0.12), 0.74, -LENGTH * 0.5), Palette.PURPLE, 1.8)
		Palette.strip(root, Vector3(0.1, 0.05, LENGTH), Vector3(side * (PLATFORM_OUTER - 0.05), 0.74, -LENGTH * 0.5), Palette.MAGENTA, 1.4)


static func _add_features(root: Node3D, rng: RandomNumberGenerator, style: int) -> void:
	var container := Node3D.new()
	container.name = "Features"
	root.add_child(container)

	_add_buildings(container, rng, style)
	_add_pillars(container, rng)
	_add_beams(container, rng, style)
	_add_streetlights(container, rng)
	_add_billboard(container, rng)
	_add_crates(container, rng)
	if style == 2 or style == 3:
		_add_pipes(container, rng)


static func build_variant(rng: RandomNumberGenerator, style: int, variant_id: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Variant%d" % variant_id
	_add_road(root)
	_add_platforms(root)
	_add_features(root, rng, style)
	return root