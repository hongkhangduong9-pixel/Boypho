class_name WorldManager
extends Node3D
const Models := preload("res://assets/models/models.gd")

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
const COIN_SEED_SALT := 0x2F7B1
const POOL_SIZE_PER_KIND := 8
const COIN_POOL_SIZE := 36
const COIN_SPAWN_Z := -165.0
const COIN_FIRST_Z := -42.0
const COIN_DESPAWN_Z := 12.0
const COIN_ROW_SPACING_M := 26.0
const COIN_IN_LINE_SPACING_M := 4.2
const COIN_HEIGHT_M := 0.95
const COIN_COLLECT_HALF_WIDTH_M := 1.05
const MAGNET_RADIUS_Z := 18.0 # >= 14.0 m vertical attraction across all 3 lanes.
const MAGNET_PULL_SPEED_MPS := 36.0
const MAGNET_COLLECT_HALF_WIDTH_M := 1.25
const MAGNET_COLLECT_HALF_LEN_M := 1.6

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
var _coin_container: Node3D = null
var _coin_pool: Array[Dictionary] = []
var _active_coins: Array[Dictionary] = []
var _coin_materials: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _hazard_rng := RandomNumberGenerator.new()
var _coin_rng := RandomNumberGenerator.new()

var _hazards_enabled: bool = false
var _coins_enabled: bool = false
var _magnet_active: bool = false
var _player_x: float = 0.0
var _distance_since_spawn_m: float = 0.0
var _distance_since_coin_spawn_m: float = 0.0
var _total_distance_m: float = 0.0
var _next_row_spacing_m: float = ROW_SPACING_START_M
var _last_open_lane: int = 1
var _warning_pulse_time: float = 0.0
var _coin_anim_time: float = 0.0
var _row_counter: int = 0
var _pool_created_count: int = 0
var _pool_borrowed_count: int = 0
var _pool_returned_count: int = 0
var _coin_pool_created_count: int = 0
var _coin_pool_borrowed_count: int = 0
var _coin_pool_returned_count: int = 0


func _ready() -> void:
	_build_materials()
	_hazard_materials = HazardVisuals.create_materials()
	_hazard_container = Node3D.new()
	_hazard_container.name = "Hazards"
	add_child(_hazard_container)
	_init_hazard_pool()
	_coin_container = Node3D.new()
	_coin_container.name = "Coins"
	add_child(_coin_container)
	_build_coin_materials()
	_init_coin_pool()
	reset_world()


func reset_world(seed: int = -1) -> void:
	if seed < 0:
		_rng.randomize()
		_hazard_rng.randomize()
		_coin_rng.randomize()
	else:
		_rng.seed = seed
		_hazard_rng.seed = seed ^ HAZARD_SEED_SALT
		_coin_rng.seed = seed ^ COIN_SEED_SALT
	# Rebuild scenery after seeding so the same seed gives the same layout.
	for segment in _segments:
		remove_child(segment)
		segment.free()
	_segments.clear()
	for index in range(SEGMENT_COUNT):
		_segments.append(_make_segment(index))
		_segments[index].position.z = -float(index) * SEGMENT_LENGTH_M
	_release_all_hazards()
	_release_all_coins()
	_distance_since_spawn_m = 0.0
	_distance_since_coin_spawn_m = 0.0
	_total_distance_m = 0.0
	_next_row_spacing_m = ROW_SPACING_START_M
	_last_open_lane = 1
	_warning_pulse_time = 0.0
	_coin_anim_time = 0.0
	_row_counter = 0
	if _hazards_enabled:
		_spawn_hazard_row(HAZARD_FIRST_Z)
	if _coins_enabled:
		_spawn_coin_line(COIN_FIRST_Z)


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


func enable_coins(enabled: bool) -> void:
	if _coins_enabled == enabled:
		return
	_coins_enabled = enabled
	_release_all_coins()
	_distance_since_coin_spawn_m = 0.0
	if _coins_enabled and is_inside_tree():
		_spawn_coin_line(COIN_FIRST_Z)


func set_magnet_active(active: bool) -> void:
	_magnet_active = active


func is_coins_enabled() -> bool:
	return _coins_enabled


func is_magnet_active() -> bool:
	return _magnet_active


func get_active_coin_count() -> int:
	return _active_coins.size()


func get_coin_pool_stats() -> Dictionary:
	return {
		"created_count": _coin_pool_created_count,
		"idle_count": _coin_pool.size(),
		"active_count": _active_coins.size(),
		"borrowed_count": _coin_pool_borrowed_count,
		"returned_count": _coin_pool_returned_count,
	}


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
	if _coins_enabled:
		_advance_coins(delta, distance)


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
		warn_strip.scale = Vector3.ONE
	var warn_beacon: MeshInstance3D = entry.get("warn_beacon") as MeshInstance3D
	if warn_beacon != null:
		warn_beacon.visible = false
		warn_beacon.scale = Vector3.ONE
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


# Xoá vật cản trong đoạn [near_m, far_m] phía trước xe.
func clear_hazards(near_m: float, far_m: float) -> void:
	for i in range(_active_hazards.size() - 1, -1, -1):
		var ahead := -float(_active_hazards[i]["z"])
		if ahead >= near_m and ahead <= far_m:
			_return_to_pool(_active_hazards[i])
			_active_hazards.remove_at(i)


func _advance_hazards(delta: float, distance: float) -> void:
	_warning_pulse_time += delta
	_total_distance_m += distance
	_distance_since_spawn_m += distance
	while _distance_since_spawn_m >= _next_row_spacing_m:
		_distance_since_spawn_m -= _next_row_spacing_m
		_spawn_hazard_row(HAZARD_SPAWN_Z)
		_next_row_spacing_m = _compute_next_row_spacing()

	var index := _active_hazards.size() - 1
	while index >= 0:
		var entry: Dictionary = _active_hazards[index]
		var node: Node3D = entry["node"] as Node3D
		var prev_z: float = float(entry["z"])
		var new_z: float = prev_z + distance
		entry["z"] = new_z
		if node != null:
			node.position.z = new_z

		# Compact semi-transparent warning with smooth pulse animation (>= 1.15 s at 200 km/h).
		var in_warning_zone := new_z >= -WARNING_DISTANCE_M and new_z < 2.0
		if in_warning_zone:
			entry["warned"] = true
		var warn_strip: MeshInstance3D = entry.get("warn_strip") as MeshInstance3D
		var warn_beacon: MeshInstance3D = entry.get("warn_beacon") as MeshInstance3D
		var pulse_wave: float = 0.5 + 0.5 * sin(_warning_pulse_time * 7.5 + float(entry["row_id"]) * 0.9)
		if warn_strip != null:
			warn_strip.visible = in_warning_zone
			if in_warning_zone:
				var strip_sx: float = lerpf(0.88, 1.08, pulse_wave)
				var strip_sz: float = lerpf(0.9, 1.12, pulse_wave)
				warn_strip.scale = Vector3(strip_sx, 1.0, strip_sz)
		if warn_beacon != null:
			warn_beacon.visible = in_warning_zone
			if in_warning_zone:
				var base_y: float = 2.25 if int(entry["severity"]) >= HazardVisuals.SEVERITY_HEAVY else 1.18
				warn_beacon.position.y = base_y + sin(_warning_pulse_time * 6.0 + float(entry["lane"])) * 0.11
				var b_scale: float = lerpf(0.88, 1.18, pulse_wave)
				warn_beacon.scale = Vector3(b_scale, b_scale, b_scale)

		# Chó chạy ngang, xe tạt vào, cành rơi; vào đúng làn khi còn 25 m.
		var vb: Node3D = entry.get("visual_body") as Node3D
		if vb != null and not bool(entry["dog_dodging"]):
			var a := clampf((-new_z - 25.0) / 25.0, 0.0, 1.0)
			var side := float(int(entry["lane"]) - 1)
			if side == 0.0:
				side = 1.0 if int(entry["row_id"]) % 2 == 0 else -1.0
			match String(entry["kind"]):
				"dog":
					vb.position = Vector3(side * 6.0 * a, absf(sin(new_z * 1.5)) * 0.25, 0)
					vb.rotation.y = PI if side > 0.0 else 0.0
				"car":
					vb.position.x = side * 4.5 * a
				"branch":
					vb.position.y = 7.0 * a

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


func _build_coin_materials() -> void:
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(1.0, 0.82, 0.2)
	rim_mat.metallic = 0.72
	rim_mat.roughness = 0.24
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(1.0, 0.76, 0.14)
	rim_mat.emission_energy_multiplier = 1.15

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.96, 0.62, 0.1)
	core_mat.metallic = 0.55
	core_mat.roughness = 0.34
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.96, 0.58, 0.08)
	core_mat.emission_energy_multiplier = 0.55

	_coin_materials = {
		"rim": rim_mat,
		"core": core_mat,
	}


func _init_coin_pool() -> void:
	_coin_pool.clear()
	for _slot in range(COIN_POOL_SIZE):
		_coin_pool.append(_allocate_pooled_coin())


func _allocate_pooled_coin() -> Dictionary:
	var coin := Node3D.new()
	coin.name = "PoolCoin_%02d" % _coin_pool_created_count
	coin.visible = false
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.42
	rim_mesh.bottom_radius = 0.42
	rim_mesh.height = 0.11
	rim_mesh.radial_segments = 14
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	rim.mesh = rim_mesh
	rim.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	rim.material_override = _coin_materials["rim"]
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coin.add_child(rim)

	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.26
	core_mesh.bottom_radius = 0.26
	core_mesh.height = 0.13
	core_mesh.radial_segments = 12
	var core := MeshInstance3D.new()
	core.name = "Core"
	core.mesh = core_mesh
	core.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	core.material_override = _coin_materials["core"]
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coin.add_child(core)

	_coin_container.add_child(coin)
	_coin_pool_created_count += 1
	return {
		"node": coin,
		"x": 0.0,
		"y": COIN_HEIGHT_M,
		"z": COIN_DESPAWN_Z,
		"phase": 0.0,
		"collected": false,
		"magnetized": false,
	}


func _acquire_pooled_coin() -> Dictionary:
	var entry: Dictionary = _allocate_pooled_coin() if _coin_pool.is_empty() else _coin_pool.pop_back()
	_coin_pool_borrowed_count += 1
	return entry


func _return_coin_to_pool(entry: Dictionary) -> void:
	var node: Node3D = entry.get("node") as Node3D
	if node != null:
		node.visible = false
		node.position = Vector3(0.0, COIN_HEIGHT_M, COIN_DESPAWN_Z)
	entry["collected"] = false
	entry["magnetized"] = false
	_coin_pool.append(entry)
	_coin_pool_returned_count += 1


func _release_all_coins() -> void:
	while not _active_coins.is_empty():
		var entry: Dictionary = _active_coins.pop_back()
		_return_coin_to_pool(entry)


func _spawn_coin_line(start_z: float) -> void:
	if _coin_container == null:
		return
	var lane_idx: int = _coin_rng.randi_range(0, LANE_CENTERS.size() - 1)
	var lane_x: float = float(LANE_CENTERS[lane_idx])
	var count: int = _coin_rng.randi_range(3, 5)
	for i in range(count):
		var entry: Dictionary = _acquire_pooled_coin()
		var z_pos: float = start_z - float(i) * COIN_IN_LINE_SPACING_M
		var phase: float = float(i) * 0.55
		var node: Node3D = entry["node"] as Node3D
		if node != null:
			node.position = Vector3(lane_x, COIN_HEIGHT_M, z_pos)
			node.rotation = Vector3(0.0, phase, 0.0)
			node.visible = true
		entry["x"] = lane_x
		entry["y"] = COIN_HEIGHT_M
		entry["z"] = z_pos
		entry["phase"] = phase
		entry["collected"] = false
		entry["magnetized"] = false
		_active_coins.append(entry)


func _advance_coins(delta: float, distance: float) -> void:
	_coin_anim_time += delta
	_distance_since_coin_spawn_m += distance
	while _distance_since_coin_spawn_m >= COIN_ROW_SPACING_M:
		_distance_since_coin_spawn_m -= COIN_ROW_SPACING_M
		_spawn_coin_line(COIN_SPAWN_Z)

	var index: int = _active_coins.size() - 1
	while index >= 0:
		var entry: Dictionary = _active_coins[index]
		var node: Node3D = entry["node"] as Node3D
		var prev_z: float = float(entry["z"])
		var coin_x: float = float(entry["x"])
		var coin_y: float = float(entry["y"])
		var new_z: float = prev_z + distance
		var collected: bool = false

		var was_magnetized: bool = bool(entry["magnetized"])
		if _magnet_active and (was_magnetized or (new_z >= -MAGNET_RADIUS_Z and new_z <= 3.0)):
			entry["magnetized"] = true
			var pull_x: float = maxf(absf(_player_x - coin_x) * clampf(delta * 10.0, 0.0, 1.0), MAGNET_PULL_SPEED_MPS * delta)
			coin_x = move_toward(coin_x, _player_x, pull_x)
			coin_y = move_toward(coin_y, COIN_HEIGHT_M, 14.0 * delta)
			# Home toward Z=0 without letting high road speed shoot the coin past the bike.
			new_z = move_toward(prev_z, 0.0, maxf(distance, MAGNET_PULL_SPEED_MPS * delta))
			if absf(coin_x - _player_x) <= MAGNET_COLLECT_HALF_WIDTH_M and absf(new_z) <= MAGNET_COLLECT_HALF_LEN_M:
				collected = true
		elif not _magnet_active:
			var crossed_player: bool = (new_z + 0.55 >= 0.0) and (prev_z - 0.55 <= 0.0)
			if crossed_player and absf(coin_x - _player_x) <= COIN_COLLECT_HALF_WIDTH_M:
				collected = true

		entry["x"] = coin_x
		entry["y"] = coin_y
		entry["z"] = new_z
		if collected:
			entry["collected"] = true
			_active_coins.remove_at(index)
			_return_coin_to_pool(entry)
			coin_collected.emit(1)
		else:
			if node != null:
				var bob_y: float = coin_y + sin(_coin_anim_time * 4.5 + float(entry["phase"])) * 0.08
				node.position = Vector3(coin_x, bob_y, new_z)
				node.rotation.y = float(entry["phase"]) + _coin_anim_time * 3.4
			_active_coins[index] = entry
			if new_z >= COIN_DESPAWN_Z:
				_active_coins.remove_at(index)
				_return_coin_to_pool(entry)
		index -= 1


func _build_materials() -> void:
	var lamp_cone := StandardMaterial3D.new()
	lamp_cone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lamp_cone.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lamp_cone.cull_mode = BaseMaterial3D.CULL_DISABLED
	lamp_cone.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	lamp_cone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_cone.albedo_color = Color(1.0, 0.8, 0.36, 0.085)

	var lamp_pool := StandardMaterial3D.new()
	lamp_pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lamp_pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lamp_pool.cull_mode = BaseMaterial3D.CULL_DISABLED
	lamp_pool.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	lamp_pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_pool.albedo_color = Color(1.0, 0.82, 0.4, 0.13)

	_materials = {
		"asphalt": _material(Color(0.105, 0.125, 0.175), 0.88),
		"shoulder": _material(Color(0.155, 0.18, 0.23), 0.88),
		"paint": _material(Color(0.86, 0.9, 0.96), 0.6, 1.0),
		"edge": _material(Color(0.96, 0.74, 0.28), 0.5, 1.35),
		"ground": _material(Color(0.032, 0.048, 0.072), 1.0),
		"trunk": _material(Color(0.22, 0.15, 0.11), 0.95),
		"foliage": _material(Color(0.08, 0.28, 0.23), 0.9),
		"lamp": _material(Color(1.0, 0.84, 0.45), 0.25, 3.2),
		"lamp_cone": lamp_cone,
		"lamp_pool": lamp_pool,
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
		for item_index in [0, 2]:
			var z := -5.0 - float(item_index) * 10.0
			var x: float = float(side) * (8.0 + _rng.randf_range(0.0, 3.0))
			var tree := Node3D.new()
			tree.name = "Tree_%d_%d_%d" % [segment_index, int(side), item_index]
			tree.position = Vector3(x, 0, z)
			segment.add_child(tree)
			if Models.spawn(tree, "tree", Vector3.ZERO, 1.0, _rng.randf() * TAU, 110.0):
				continue
			_add_box(tree, "Trunk", Vector3(0.28, 2.2, 0.28), Vector3(0, 1.1, 0), _materials["trunk"])
			_add_box(tree, "Canopy", Vector3(1.8, 2.1, 1.8), Vector3(0, 2.75, 0), _materials["foliage"])
		# Dãy nhà phố có cửa sổ và biển hiệu phát sáng.
		for n in range(3):
			if Models.spawn(segment, "shophouse", Vector3(side * 15.5, 0, -8.0 - n * 16.0), _rng.randf_range(1.3, 1.8), -side * PI / 2, 150.0):
				continue
			var h := _rng.randf_range(4.0, 9.0)
			var bx: float = side * 14.0
			var bz := -6.0 - n * 12.0
			var wall := Color.from_hsv(_rng.randf(), 0.45, 0.32)
			_add_box(segment, "House", Vector3(4, h, 10), Vector3(bx, h / 2, bz), _material(wall, 0.8))
			for floor_i in int(h / 2):
				for k in [-3.0, 0.0, 3.0]:
					_add_box(segment, "Window", Vector3(0.08, 0.9, 1.6), Vector3(bx - side * 2.02, 2.2 + floor_i * 1.8, bz + k), _materials["lamp"] if _rng.randf() < 0.45 else _materials["shoulder"])
			var neon := Color.from_hsv(_rng.randf(), 0.9, 1.0)
			_add_box(segment, "Awning", Vector3(1.2, 0.18, 9), Vector3(bx - side * 2.5, 1.7, bz), _material(neon, 0.5, 1.6))
		# Brighter warm emissive/additive street lamps on both sides (zero Light3D).
		for lamp_index in range(4):
			var lamp_z: float = -6.0 - float(lamp_index) * 12.0
			var post := Node3D.new()
			post.name = "StreetLamp_%d_%d_%d" % [segment_index, int(side), lamp_index]
			post.position = Vector3(side * 6.0, 0, lamp_z)
			segment.add_child(post)
			if not Models.spawn(post, "street_lamp", Vector3.ZERO, 1.0, 0.0 if side < 0 else PI, 130.0):
				_add_box(post, "Post", Vector3(0.13, 4.6, 0.13), Vector3(0, 2.3, 0), _materials["shoulder"])
				_add_box(post, "Arm", Vector3(1.15, 0.1, 0.1), Vector3(-side * 0.52, 4.55, 0), _materials["shoulder"])
			var glow: MeshInstance3D = _add_box(post, "Glow", Vector3(0.52, 0.12, 0.34), Vector3(-side * 1.3, 4.5, 0), _materials["lamp"])
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cone_mesh := CylinderMesh.new()
			cone_mesh.top_radius = 0.24
			cone_mesh.bottom_radius = 2.65
			cone_mesh.height = 4.45
			cone_mesh.radial_segments = 10
			var cone := MeshInstance3D.new()
			cone.name = "LightCone"
			cone.mesh = cone_mesh
			cone.position = Vector3(-side * 1.02, 2.24, 0.0)
			cone.material_override = _materials["lamp_cone"]
			cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.add_child(cone)
			var pool_mesh := CylinderMesh.new()
			pool_mesh.top_radius = 2.75
			pool_mesh.bottom_radius = 2.75
			pool_mesh.height = 0.02
			pool_mesh.radial_segments = 10
			var pool := MeshInstance3D.new()
			pool.name = "RoadPool"
			pool.mesh = pool_mesh
			pool.position = Vector3(-side * 1.55, 0.015, 0.0)
			pool.material_override = _materials["lamp_pool"]
			pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.add_child(pool)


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
