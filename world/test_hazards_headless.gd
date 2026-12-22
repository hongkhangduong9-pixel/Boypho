extends SceneTree

## Headless verification for M3-01 fair hazards, fixed pooling, warning timing,
## hit detection and near-miss emission.
## Run with: godot --headless --path . --script res://world/test_hazards_headless.gd

const WORLD_SCENE_PATH := "res://world/world_manager.tscn"
const MAX_SPEED_KMH := 200.0
const LANE_CENTERS := [-3.0, 0.0, 3.0]

var _checks: int = 0
var _failures: int = 0
var _hits: Array[int] = []
var _near_misses: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M3-01 hazards headless test")
	var packed: PackedScene = load(WORLD_SCENE_PATH) as PackedScene
	_check(packed != null, "load world_manager.tscn")
	if packed == null:
		_finish()
		return

	var world: Node3D = packed.instantiate() as Node3D
	_check(world != null, "instantiate WorldManager")
	if world == null:
		_finish()
		return

	world.connect("obstacle_hit", Callable(self, "_on_hit"))
	world.connect("near_miss", Callable(self, "_on_near_miss"))
	get_root().add_child(world)
	await process_frame

	_test_pool_and_reuse(world)
	_test_warning_and_fairness(world)
	_test_hit_and_near_miss(world)

	get_root().remove_child(world)
	world.free()
	_finish()


func _on_hit(severity: int) -> void:
	_hits.append(severity)


func _on_near_miss(points: int) -> void:
	_near_misses.append(points)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _test_pool_and_reuse(world: Node3D) -> void:
	print("-- Fixed pool allocation and reuse")
	_check(
		world.find_children("*", "Light3D", true, false).is_empty(),
		"world + hazard pool contain zero Light3D nodes"
	)
	var initial_stats: Dictionary = world.call("get_pool_stats")
	var initial_created: int = int(initial_stats["created_count"])
	_check(initial_created == 40, "pre-allocates fixed pool of 40 hazard nodes (8 x 5 kinds)")
	_check(int(initial_stats["active_count"]) == 0, "hazards start disabled with 0 active")

	world.call("enable_hazards", true)
	world.call("reset_world", 424242)
	for _step in range(120):
		world.call("advance_world", 0.25, MAX_SPEED_KMH)
	var after_run: Dictionary = world.call("get_pool_stats")
	_check(
		int(after_run["created_count"]) == initial_created,
		"advancing ~1.67 km at 200 km/h allocates zero extra hazard nodes"
	)
	_check(
		int(after_run["borrowed_count"]) > 20 and int(after_run["returned_count"]) > 15,
		"pool actively borrows and returns recycled hazard nodes"
	)

	world.call("reset_world", 424242)
	var after_reset: Dictionary = world.call("get_pool_stats")
	_check(
		int(after_reset["created_count"]) == initial_created,
		"reset_world reuses the same fixed pool without recreating nodes"
	)
	_check(
		int(after_reset["active_count"]) + int(after_reset["idle_count"]) == initial_created,
		"active + idle always equals total pool size"
	)


func _test_warning_and_fairness(world: Node3D) -> void:
	print("-- Warning timing (>= 1.0 s at 200 km/h) and fair rows")
	world.call("reset_world", 13579)
	world.call("enable_hazards", true)
	var warning_dist: float = float(world.get("WARNING_DISTANCE_M"))
	var warning_time_s: float = warning_dist / (MAX_SPEED_KMH / 3.6)
	_check(warning_time_s >= 1.0, "warning distance gives >= 1.0 s at 200 km/h")

	var rows_by_id: Dictionary = {}
	var any_warning_visible: bool = false
	for _step in range(200):
		world.call("advance_world", 0.1, MAX_SPEED_KMH)
		var hazards_root: Node = world.get_node_or_null("Hazards")
		if hazards_root != null:
			for child in hazards_root.get_children():
				if child is Node3D and (child as Node3D).visible:
					var beacon: Node = child.get_node_or_null("WarningBeacon")
					if beacon is MeshInstance3D and (beacon as MeshInstance3D).visible:
						any_warning_visible = true
		var active_list: Array = world.get("_active_hazards")
		for entry_var in active_list:
			var entry: Dictionary = entry_var
			var rid: int = int(entry["row_id"])
			if not rows_by_id.has(rid):
				rows_by_id[rid] = []
			var lanes: Array = rows_by_id[rid]
			var lane_idx: int = int(entry["lane"])
			if not lanes.has(lane_idx):
				lanes.append(lane_idx)
			rows_by_id[rid] = lanes

	var all_fair: bool = true
	for rid_key in rows_by_id.keys():
		var blocked_lanes: Array = rows_by_id[rid_key]
		if blocked_lanes.size() >= 3:
			all_fair = false
	_check(rows_by_id.size() >= 5, "observed at least 5 hazard rows during simulation")
	_check(all_fair, "no row blocks all 3 lanes")
	_check(any_warning_visible, "warning beacon becomes visible when hazard enters warning zone")


func _test_hit_and_near_miss(world: Node3D) -> void:
	print("-- Direct hit and near-miss signals")
	world.call("enable_hazards", true)
	world.call("reset_world", 777111)
	_hits.clear()
	_near_misses.clear()

	# Align player directly with the first spawned hazard lane to trigger hit.
	var active: Array = world.get("_active_hazards")
	_check(not active.is_empty(), "first hazard row spawns after reset")
	if active.is_empty():
		return
	var target: Dictionary = active[0]
	var target_lane: int = int(target["lane"])
	var target_severity: int = int(target["severity"])
	world.call("set_player_x", float(LANE_CENTERS[target_lane]))
	world.call("advance_world", 0.5, MAX_SPEED_KMH)
	for _step in range(30):
		world.call("advance_world", 0.08, MAX_SPEED_KMH)
		if not _hits.is_empty():
			break
	_check(not _hits.is_empty() and _hits[0] == target_severity, "direct collision emits matching obstacle_hit severity")

	# Reset and ride just outside the hitbox edge of the same seeded hazard for near-miss.
	world.call("reset_world", 777111)
	_hits.clear()
	_near_misses.clear()
	var active_nm: Array = world.get("_active_hazards")
	var nm_target: Dictionary = active_nm[0]
	var nm_lane: int = int(nm_target["lane"])
	var nm_half_w: float = float(nm_target["half_width"])
	var offset: float = nm_half_w + 0.42 + 0.45
	var lane_x: float = float(LANE_CENTERS[nm_lane])
	var near_x: float = lane_x - offset if lane_x >= 0.0 else lane_x + offset
	world.call("set_player_x", near_x)
	for _step in range(35):
		world.call("advance_world", 0.08, MAX_SPEED_KMH)
		if not _near_misses.is_empty() or not _hits.is_empty():
			break
	_check(_hits.is_empty(), "near-miss pass does not emit obstacle_hit")
	_check(not _near_misses.is_empty() and _near_misses[0] > 0, "near-miss pass emits positive points")


func _finish() -> void:
	if _failures == 0:
		print("M3-01 HAZARDS TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M3-01 HAZARDS TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
