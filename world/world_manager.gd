class_name WorldManager
extends Node3D

## Pooled night-road loop with optional fair three-lane hazards for M3.
## The player stays near Z=0 while road segments and hazards travel toward +Z.

signal coin_collected(amount: int)
signal near_miss(points: int)
signal obstacle_hit(severity: int)

const HazardVisuals := preload("res://world/hazard_visuals.gd")

const ROAD_WIDTH_M := 10.0
const SEGMENT_LENGTH_M := 48.0
const SEGMENT_COUNT := 6
const LANE_CENTERS := [-3.0, 0.0, 3.0]

const HAZARD_SPAWN_Z := -190.0
const HAZARD_FIRST_Z := -95.0
const HAZARD_DESPAWN_Z := 18.0
const WARNING_DISTANCE_M := 64.0 # >= 1.0 s warning at 200 km/h (55.56 m/s).
const ROW_SPACING_START_M := 52.0
const ROW_SPACING_MIN_M := 36.0
const ROW_SPACING_RAMP_DISTANCE_M := 2500.0
const PLAYER_HALF_WIDTH_M := 0.42
const NEAR_MISS_MARGIN_M := 0.95
const NEAR_MISS_POINTS_LIGHT := 25
const NEAR_MISS_POINTS_HEAVY := 50
const HAZARD_SEED_SALT := 0x5A3C9
const POOL_SIZE_PER_KIND := 8

const HAZARD_KINDS_LIGHT := [HazardVisuals.HAZARD_POTHOLE, HazardVisuals.HAZARD_BRANCH]
const HAZARD_KINDS_HEAVY := [
	HazardVisuals.HAZARD_CART,
	HazardVisuals.HAZARD_CAR,
	HazardVisuals.HAZARD_DOG,
]
const ALL_HAZARD_KINDS := [
	HazardVisuals.HAZARD_POTHOLE,
	HazardVisuals.HAZARD_BRANCH,
	HazardVisuals.HAZARD_CART,
	HazardVisuals.HAZARD_CAR,
	HazardVisuals.HAZARD_DOG,
]

var _segments: Array[Node3D] = []
var _materials: Dictionary = {}
var _hazard_materials: Dictionary = {}
var _hazard_container: Node3D = null
var _hazard_pools: Dictionary = {}
var _active_hazards: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _hazard_rng := RandomNumberGenerator.new()

var _hazards_enabled: bool = false
var _player_x: float = 0.0
var _distance_since_spawn_m: float = 0.0
var _total_distance_m: float = 0.0
var _next_row_spacing_m: float = ROW_SPACING_START_M
var _last_open_lane: int = 1
var _warning_pulse_time: float = 0.0
var _row_counter: int = 0
var _pool_created_count: int = 0
var _pool_borrowed_count: int = 0
var _pool_returned_count: int = 0


func _ready() -> void:
	_build_materials()
	_hazard_materials = HazardVisuals.create_materials()
	_hazard_container = Node3D.new()
	_hazard_container.name = "Hazards"
	add_child(_hazard_container)
	_init_hazard_pool()
	reset_world()


func reset_world(seed: int = -1) -> void:
	if seed < 0:
		_rng.randomize()
		_hazard_rng.randomize()
	else:
		_rng.seed = seed
		_hazard_rng.seed = seed ^ HAZARD_SEED_SALT
	# Rebuild scenery after seeding so the same seed gives the same layout.
	for segment in _segments:
		remove_child(segment)
		segment.free()
	_segments.clear()
	for index in range(SEGMENT_COUNT):
		_segments.append(_make_segment(index))
		_segments[index].position.z = -float(index) * SEGMENT_LENGTH_M
	_release_all_hazards()
	_distance_since_spawn_m = 0.0
	_total_distance_m = 0.0
	_next_row_spacing_m = ROW_SPACING_START_M
	_last_open_lane = 1
	_warning_pulse_time = 0.0
	_row_counter = 0
	if _hazards_enabled:
		_spawn_hazard_row(HAZARD_FIRST_Z)


func enable_hazards(enabled: bool) -> void:
	if _hazards_enabled == enabled:
		return
	_hazards_enabled = enabled
	_release_all_hazards()
	_distance_since_spawn_m = 0.0
	_next_row_spacing_m = ROW_SPACING_START_M
	_last_open_lane = 1
	if _hazards_enabled and is_inside_tree():
		_spawn_hazard_row(HAZARD_FIRST_Z)


func is_hazards_enabled() -> bool:
	return _hazards_enabled


func get_active_hazard_count() -> int:
	return _active_hazards.size()


func get_pool_stats() -> Dictionary:
	var idle_count: int = 0
	for kind_key in _hazard_pools.keys():
		var bucket: Array = _hazard_pools[kind_key]
		idle_count += bucket.size()
	return {
		"created_count": _pool_created_count,
		"idle_count": idle_count,
		"active_count": _active_hazards.size(),
		"borrowed_count": _pool_borrowed_count,
		"returned_count": _pool_returned_count,
	}


func set_player_x(value: float) -> void:
	var half_road := ROAD_WIDTH_M * 0.5
	_player_x = clampf(value, -half_road, half_road)


func advance_world(delta: float, speed_kmh: float) -> void:
	if delta <= 0.0 or speed_kmh <= 0.0:
		return
	var distance := speed_kmh / 3.6 * delta
	for segment in _segments:
		segment.position.z += distance
		while segment.position.z >= SEGMENT_LENGTH_M:
			segment.position.z -= SEGMENT_LENGTH_M * SEGMENT_COUNT
	if _hazards_enabled:
		_advance_hazards(delta, distance)


func _init_hazard_pool() -> void:
	_hazard_pools.clear()
	for kind_val in ALL_HAZARD_KINDS:
		var kind: String = String(kind_val)
		var bucket: Array[Dictionary] = []
		for _slot in range(POOL_SIZE_PER_KIND):
			bucket.append(_allocate_pooled_hazard(kind))
		_hazard_pools[kind] = bucket


func _allocate_pooled_hazard(kind: String) -> Dictionary:
	var node: Node3D = HazardVisuals.build_hazard_node(kind, _hazard_materials)
	node.name = "Pool_%s_%02d" % [kind, _pool_created_count]
	node.visible = false
	_hazard_container.add_child(node)
	_pool_created_count += 1
	return {
		"node": node,
		"visual_body": node.get_node_or_null("VisualBody"),
		"warn_strip": node.get_node_or_null("WarningStrip"),
		"warn_beacon": node.get_node_or_null("WarningBeacon"),
		"row_id": 0,
		"kind": kind,
		"severity": HazardVisuals.SEVERITY_LIGHT,
		"lane": 0,
		"z": HAZARD_DESPAWN_Z,
		"half_width": 0.85,
		"half_length": 0.85,
		"warned": false,
		"resolved": false,
		"dog_dodging": false,
	}


func _acquire_pooled_hazard(kind: String) -> Dictionary:
	if not _hazard_pools.has(kind):
		_hazard_pools[kind] = []
	var bucket: Array = _hazard_pools[kind]
	var entry: Dictionary = _allocate_pooled_hazard(kind) if bucket.is_empty() else bucket.pop_back()
	_hazard_pools[kind] = bucket
	_pool_borrowed_count += 1
	return entry


func _return_to_pool(entry: Dictionary) -> void:
	var node: Node3D = entry.get("node") as Node3D
	if node != null:
		node.visible = false
		node.position = Vector3(0.0, 0.0, HAZARD_DESPAWN_Z)
	var visual_body: Node3D = entry.get("visual_body") as Node3D
	if visual_body != null:
		visual_body.position = Vector3.ZERO
	var warn_strip: MeshInstance3D = entry.get("warn_strip") as MeshInstance3D
	if warn_strip != null:
		warn_strip.visible = false
	var warn_beacon: MeshInstance3D = entry.get("warn_beacon") as MeshInstance3D
	if warn_beacon != null:
		warn_beacon.visible = false
	entry["warned"] = false
	entry["resolved"] = false
	entry["dog_dodging"] = false
	var kind: String = String(entry["kind"])
	if not _hazard_pools.has(kind):
		_hazard_pools[kind] = []
	var bucket: Array = _hazard_pools[kind]
	bucket.append(entry)
	_hazard_pools[kind] = bucket
	_pool_returned_count += 1


func _release_all_hazards() -> void:
	while not _active_hazards.is_empty():
		var entry: Dictionary = _active_hazards.pop_back()
		_return_to_pool(entry)


func _advance_hazards(delta: float, distance: float) -> void:
	_warning_pulse_time += delta
	_total_distance_m += distance
	_distance_since_spawn_m += distance
	while _distance_since_spawn_m >= _next_row_spacing_m:
		_distance_since_spawn_m -= _next_row_spacing_m
		_spawn_hazard_row(HAZARD_SPAWN_Z)
		_next_row_spacing_m = _compute_next_row_spacing()

	var pulse_on := fmod(_warning_pulse_time * 6.0, 1.0) < 0.55
	var index := _active_hazards.size() - 1
	while index >= 0:
		var entry: Dictionary = _active_hazards[index]
		var node: Node3D = entry["node"] as Node3D
		var prev_z: float = float(entry["z"])
		var new_z: float = prev_z + distance
		entry["z"] = new_z
		if node != null:
			node.position.z = new_z

		# Keep a bright emissive warning visible for at least WARNING_DISTANCE_M.
		var in_warning_zone := new_z >= -WARNING_DISTANCE_M and new_z < 2.0
		if in_warning_zone:
			entry["warned"] = true
		var warn_strip: MeshInstance3D = entry.get("warn_strip") as MeshInstance3D
		var warn_beacon: MeshInstance3D = entry.get("warn_beacon") as MeshInstance3D
		if warn_strip != null:
			warn_strip.visible = in_warning_zone and pulse_on
		if warn_beacon != null:
			warn_beacon.visible = in_warning_zone

		# Dog comic dodge jump when hit so only the player crashes.
		if bool(entry["dog_dodging"]):
			var visual_body: Node3D = entry.get("visual_body") as Node3D
			if visual_body != null:
				visual_body.position.y += delta * 5.2
				visual_body.position.x += delta * 6.5

		# Continuous swept check across Z=0 prevents tunneling at high speed.
		if not bool(entry["resolved"]):
			var half_len: float = float(entry["half_length"])
			var crossed_player := (new_z + half_len >= 0.0) and (prev_z - half_len <= 0.0)
			if crossed_player:
				var lane_x: float = float(LANE_CENTERS[int(entry["lane"])])
				var dx := absf(_player_x - lane_x)
				var hit_limit: float = float(entry["half_width"]) + PLAYER_HALF_WIDTH_M
				var near_limit: float = hit_limit + NEAR_MISS_MARGIN_M
				var severity: int = int(entry["severity"])
				if dx <= hit_limit:
					entry["resolved"] = true
					if String(entry["kind"]) == HazardVisuals.HAZARD_DOG:
						entry["dog_dodging"] = true
					obstacle_hit.emit(severity)
				elif dx <= near_limit:
					entry["resolved"] = true
					var pts := NEAR_MISS_POINTS_HEAVY if severity >= HazardVisuals.SEVERITY_HEAVY else NEAR_MISS_POINTS_LIGHT
					near_miss.emit(pts)

		_active_hazards[index] = entry
		if new_z >= HAZARD_DESPAWN_Z:
			_active_hazards.remove_at(index)
			_return_to_pool(entry)
		index -= 1


func _spawn_hazard_row(z_pos: float) -> void:
	if _hazard_container == null:
		return
	var open_lane := _pick_reachable_open_lane()
	_last_open_lane = open_lane

	var candidate_lanes: Array[int] = []
	for lane in range(LANE_CENTERS.size()):
		if lane != open_lane:
			candidate_lanes.append(lane)

	# Block either 1 or 2 lanes, never all 3.
	var difficulty := clampf(_total_distance_m / ROW_SPACING_RAMP_DISTANCE_M, 0.0, 1.0)
	var two_blocked_chance := lerpf(0.28, 0.62, difficulty)
	var block_count := 2 if _hazard_rng.randf() < two_blocked_chance else 1
	if block_count == 1 and candidate_lanes.size() == 2:
		var drop_idx := _hazard_rng.randi_range(0, 1)
		candidate_lanes.remove_at(drop_idx)

	_row_counter += 1
	for lane_idx in candidate_lanes:
		var heavy_chance := lerpf(0.38, 0.66, difficulty)
		var is_heavy := _hazard_rng.randf() < heavy_chance
		var kind_pool: Array = HAZARD_KINDS_HEAVY if is_heavy else HAZARD_KINDS_LIGHT
		var kind: String = String(kind_pool[_hazard_rng.randi_range(0, kind_pool.size() - 1)])
		var severity := HazardVisuals.SEVERITY_HEAVY if is_heavy else HazardVisuals.SEVERITY_LIGHT
		_create_hazard_entry(kind, severity, lane_idx, z_pos, _row_counter)


func _pick_reachable_open_lane() -> int:
	# Choose an open lane equal to or adjacent to the previous open lane.
	var options: Array[int] = []
	for lane in range(LANE_CENTERS.size()):
		if absi(lane - _last_open_lane) <= 1:
			options.append(lane)
	return options[_hazard_rng.randi_range(0, options.size() - 1)]


func _compute_next_row_spacing() -> float:
	var difficulty := clampf(_total_distance_m / ROW_SPACING_RAMP_DISTANCE_M, 0.0, 1.0)
	var base := lerpf(ROW_SPACING_START_M, ROW_SPACING_MIN_M, difficulty)
	return base + _hazard_rng.randf_range(-2.0, 6.0)


func _create_hazard_entry(kind: String, severity: int, lane_idx: int, z_pos: float, row_id: int) -> void:
	var entry: Dictionary = _acquire_pooled_hazard(kind)
	var node: Node3D = entry["node"] as Node3D
	var dims: Vector2 = _hazard_hitbox_dims(kind)
	if node != null:
		node.position = Vector3(float(LANE_CENTERS[lane_idx]), 0.0, z_pos)
		node.visible = true
	var visual_body: Node3D = entry.get("visual_body") as Node3D
	if visual_body != null:
		visual_body.position = Vector3.ZERO
	entry["row_id"] = row_id
	entry["severity"] = severity
	entry["lane"] = lane_idx
	entry["z"] = z_pos
	entry["half_width"] = dims.x
	entry["half_length"] = dims.y
	entry["warned"] = false
	entry["resolved"] = false
	entry["dog_dodging"] = false
	_active_hazards.append(entry)


func _hazard_hitbox_dims(kind: String) -> Vector2:
	match kind:
		HazardVisuals.HAZARD_POTHOLE:
			return Vector2(0.85, 0.85)
		HazardVisuals.HAZARD_BRANCH:
			return Vector2(0.95, 0.6)
		HazardVisuals.HAZARD_CART:
			return Vector2(0.82, 1.02)
		HazardVisuals.HAZARD_CAR:
			return Vector2(0.92, 1.8)
		HazardVisuals.HAZARD_DOG:
			return Vector2(0.68, 0.55)
		_:
			return Vector2(0.85, 0.85)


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
			var x: float = float(side) * (8.0 + _rng.randf_range(0.0, 3.0))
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
