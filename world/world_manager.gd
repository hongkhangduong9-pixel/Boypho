class_name WorldManager
extends Node3D

## A small pooled night-road loop. The player stays near Z=0 while segments
## travel toward +Z and are recycled behind the far end of the road.

signal coin_collected(amount: int)
signal near_miss(points: int)
signal obstacle_hit(severity: int)

const ROAD_WIDTH_M := 10.0
const SEGMENT_LENGTH_M := 48.0
const SEGMENT_COUNT := 6
const LANE_CENTERS := [-3.0, 0.0, 3.0]

var _segments: Array[Node3D] = []
var _materials: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_build_materials()
	for index in range(SEGMENT_COUNT):
		_segments.append(_make_segment(index))
	reset_world()


func reset_world(seed: int = -1) -> void:
	if seed < 0:
		_rng.randomize()
	else:
		_rng.seed = seed
	for index in range(_segments.size()):
		_segments[index].position.z = -float(index) * SEGMENT_LENGTH_M


func advance_world(delta: float, speed_kmh: float) -> void:
	if delta <= 0.0 or speed_kmh <= 0.0:
		return
	var distance := speed_kmh / 3.6 * delta
	for segment in _segments:
		segment.position.z += distance
		while segment.position.z >= SEGMENT_LENGTH_M:
			segment.position.z -= SEGMENT_LENGTH_M * SEGMENT_COUNT


func _build_materials() -> void:
	_materials = {
		"asphalt": _material(Color(0.055, 0.067, 0.09), 0.92),
		"shoulder": _material(Color(0.10, 0.13, 0.16), 0.9),
		"paint": _material(Color(0.72, 0.78, 0.84), 0.65, 0.7),
		"edge": _material(Color(0.15, 0.72, 0.86), 0.55, 1.1),
		"ground": _material(Color(0.012, 0.025, 0.038), 1.0),
		"trunk": _material(Color(0.16, 0.105, 0.075), 1.0),
		"foliage": _material(Color(0.025, 0.13, 0.12), 1.0),
		"lamp": _material(Color(0.25, 0.65, 0.82), 0.35, 2.0),
	}


func _material(color: Color, roughness: float, emission_energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_energy
	return material


func _make_segment(index: int) -> Node3D:
	var segment := Node3D.new()
	segment.name = "RoadSegment%02d" % index
	add_child(segment)
	_add_box(segment, "Road", Vector3(ROAD_WIDTH_M, 0.12, SEGMENT_LENGTH_M), Vector3(0, -0.08, -SEGMENT_LENGTH_M * 0.5), _materials["asphalt"])
	_add_box(segment, "LeftShoulder", Vector3(1.5, 0.1, SEGMENT_LENGTH_M), Vector3(-5.75, -0.12, -SEGMENT_LENGTH_M * 0.5), _materials["shoulder"])
	_add_box(segment, "RightShoulder", Vector3(1.5, 0.1, SEGMENT_LENGTH_M), Vector3(5.75, -0.12, -SEGMENT_LENGTH_M * 0.5), _materials["shoulder"])
	_add_box(segment, "LeftEdgeLine", Vector3(0.12, 0.025, SEGMENT_LENGTH_M), Vector3(-4.65, 0, -SEGMENT_LENGTH_M * 0.5), _materials["edge"])
	_add_box(segment, "RightEdgeLine", Vector3(0.12, 0.025, SEGMENT_LENGTH_M), Vector3(4.65, 0, -SEGMENT_LENGTH_M * 0.5), _materials["edge"])
	for lane_x in [-1.5, 1.5]:
		for dash_index in range(6):
			var dash_z := -3.0 - float(dash_index) * 7.0
			_add_box(segment, "LaneDash", Vector3(0.075, 0.025, 3.2), Vector3(lane_x, 0.005, dash_z), _materials["paint"])
	_add_box(segment, "NightGround", Vector3(54, 0.08, SEGMENT_LENGTH_M), Vector3(0, -0.28, -SEGMENT_LENGTH_M * 0.5), _materials["ground"])
	_add_scenery(segment, index)
	return segment


func _add_scenery(segment: Node3D, segment_index: int) -> void:
	for side in [-1.0, 1.0]:
		for item_index in range(4):
			var z := -5.0 - float(item_index) * 10.0
			var x := side * (8.0 + _rng.randf_range(0.0, 3.0))
			var tree := Node3D.new()
			tree.name = "Tree_%d_%d_%d" % [segment_index, int(side), item_index]
			tree.position = Vector3(x, 0, z)
			segment.add_child(tree)
			_add_box(tree, "Trunk", Vector3(0.28, 2.2, 0.28), Vector3(0, 1.1, 0), _materials["trunk"])
			_add_box(tree, "Canopy", Vector3(1.8, 2.1, 1.8), Vector3(0, 2.75, 0), _materials["foliage"])
		# Street lamps make the road readable without adding collision or gameplay.
		for lamp_index in range(2):
			var lamp_z := -8.0 - float(lamp_index) * 24.0
			var post := Node3D.new()
			post.name = "StreetLamp_%d_%d_%d" % [segment_index, int(side), lamp_index]
			post.position = Vector3(side * 6.1, 0, lamp_z)
			segment.add_child(post)
			_add_box(post, "Post", Vector3(0.12, 4.0, 0.12), Vector3(0, 2.0, 0), _materials["shoulder"])
			_add_box(post, "Arm", Vector3(0.9, 0.1, 0.1), Vector3(-side * 0.4, 3.95, 0), _materials["shoulder"])
			_add_box(post, "Glow", Vector3(0.42, 0.12, 0.32), Vector3(-side * 0.78, 3.88, 0), _materials["lamp"])
			var light := OmniLight3D.new()
			light.name = "LampLight"
			light.position = Vector3(-side * 0.78, 3.75, 0)
			light.light_color = Color(0.22, 0.62, 0.82)
			light.light_energy = 0.65
			light.omni_range = 8.0
			post.add_child(light)


func _add_box(parent: Node3D, node_name: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = at
	instance.material_override = material
	parent.add_child(instance)
	return instance
