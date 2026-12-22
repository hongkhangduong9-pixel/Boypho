extends SceneTree

## Headless integration checks for the first playable M2 scene.
## Run with: godot --headless --path . --script res://tests/m2_integration_test.gd

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const START_SPEED_KMH := 50.0
const SEGMENT_LENGTH_M := 48.0
const SEGMENT_COUNT := 6
const LOOP_TEST_SPEED_KMH := 200.0
const LOOP_TEST_DELTA_SECONDS := 18.0

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M2 integration test")
	var packed := load(MAIN_SCENE_PATH) as PackedScene
	_check(packed != null, "load được main scene tích hợp")
	if packed == null:
		_finish()
		return

	var game_root := packed.instantiate() as Node3D
	_check(game_root != null, "instantiate GameRoot")
	if game_root == null:
		_finish()
		return

	get_root().add_child(game_root)
	await process_frame
	_check(bool(game_root.get_node("MetaUI/MainMenu").visible), "new app opens the main menu")
	_check(paused, "gameplay waits while the main menu is open")
	game_root.call("_start_run_from_menu")
	_test_scene_api(game_root)
	await _test_runtime_wiring(game_root)
	_test_world_loop(game_root)
	_test_pause_resume(game_root)

	get_root().remove_child(game_root)
	game_root.free()
	_finish()


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _test_scene_api(game_root: Node3D) -> void:
	print("-- Main scene and public APIs")
	_check(game_root.name == "GameRoot", "root tên GameRoot")

	var player := game_root.get_node_or_null("PlayerController")
	var world := game_root.get_node_or_null("WorldManager")
	var controls := game_root.get_node_or_null("DriveControls")
	_check(player != null, "có PlayerController")
	_check(world != null, "có WorldManager")
	_check(controls != null, "có DriveControls")
	if player == null or world == null or controls == null:
		return

	_check(player.has_method("set_steering"), "PlayerController có set_steering")
	_check(player.has_method("set_action_axis"), "PlayerController có set_action_axis")
	_check(player.has_method("reset_run"), "PlayerController có reset_run")
	_check(player.has_signal("state_changed"), "PlayerController phát state_changed")
	_check(world.has_method("reset_world"), "WorldManager có reset_world")
	_check(world.has_method("advance_world"), "WorldManager có advance_world")
	_check(controls.has_signal("steer_changed"), "DriveControls phát steer_changed")
	_check(controls.has_signal("action_changed"), "DriveControls phát action_changed")
	_check(controls.has_signal("pause_requested"), "DriveControls phát pause_requested")

	_check(
		player.is_connected("state_changed", Callable(game_root, "_on_player_state_changed")),
		"GameRoot nhận state_changed từ PlayerController"
	)
	_check(
		controls.is_connected("steer_changed", Callable(player, "set_steering")),
		"joystick lái nối tới PlayerController"
	)
	_check(
		controls.is_connected("action_changed", Callable(player, "set_action_axis")),
		"joystick hành động nối tới PlayerController"
	)

	var visual := player.get_node_or_null("VisualPivot/MotorcycleVisual")
	_check(visual != null, "PlayerController tự tải motorcycle visual")
	if visual != null:
		_check(visual.has_method("spin_wheels"), "visual có hook spin_wheels")
		_check(visual.has_method("set_steering_visual"), "visual có hook set_steering_visual")
		_check(visual.has_method("set_braking"), "visual có hook set_braking")


func _test_runtime_wiring(game_root: Node3D) -> void:
	print("-- Live steering, wheel, brake and pause wiring")
	var player := game_root.get_node_or_null("PlayerController") as CharacterBody3D
	var world := game_root.get_node_or_null("WorldManager")
	var controls := game_root.get_node_or_null("DriveControls")
	if player == null or world == null or controls == null:
		return

	var segments := _get_segments(world)
	_check(not segments.is_empty(), "WorldManager tạo road segments khi vào scene")
	if segments.is_empty():
		return
	var first_segment := segments[0]
	var world_z_before := first_segment.position.z
	await physics_frame
	await physics_frame
	_check(
		not is_equal_approx(first_segment.position.z, world_z_before),
		"GameRoot tiến world theo tốc độ xe"
	)

	var vehicle := player.get_node_or_null("VisualPivot/MotorcycleVisual") as Node3D
	var front_fork: Node3D = null
	var front_wheel: Node3D = null
	if vehicle != null:
		front_fork = vehicle.get_node_or_null("FrontForkAssembly") as Node3D
		front_wheel = vehicle.get_node_or_null("FrontForkAssembly/FrontWheel") as Node3D
	controls.emit_signal("steer_changed", 1.0)
	await physics_frame
	await physics_frame
	_check(float(player.get("distance_m")) > 0.0, "xe tích lũy quãng đường")
	_check(float(player.global_position.x) > 0.0, "signal joystick làm xe rẽ phải")
	if front_fork != null:
		_check(
			not is_equal_approx(float(front_fork.rotation.y), 0.0),
			"hook steering xoay phuộc trước"
		)
	if front_wheel != null:
		_check(
			not is_equal_approx(float(front_wheel.rotation.x), 0.0),
			"hook wheel quay bánh theo quãng đường"
		)

	controls.emit_signal("action_changed", -1.0)
	await physics_frame
	await physics_frame
	var taillight: MeshInstance3D = null
	if vehicle != null:
		taillight = vehicle.get_node_or_null("Chassis/Taillight") as MeshInstance3D
	if taillight is MeshInstance3D:
		var brake_material := taillight.get_active_material(0)
		_check(
			brake_material is StandardMaterial3D
			and is_equal_approx((brake_material as StandardMaterial3D).emission_energy_multiplier, 7.5),
			"hook phanh tăng sáng đèn hậu"
		)

	controls.emit_signal("action_changed", 1.0)
	await physics_frame
	await physics_frame
	var visual_pivot := player.get_node_or_null("VisualPivot") as Node3D
	_check(
		visual_pivot != null and visual_pivot.rotation.x > 0.0,
		"joystick hành động kích hoạt wheelie"
	)

	player.call("reset_run")
	_check(
		is_equal_approx(float(player.get("speed_kmh")), START_SPEED_KMH)
		and is_equal_approx(float(player.get("distance_m")), 0.0),
		"reset_run khôi phục tốc độ đầu và quãng đường"
	)


func _test_world_loop(game_root: Node3D) -> void:
	print("-- Seed repeatability and 100 km pooled road")
	var world := game_root.get_node_or_null("WorldManager")
	if world == null:
		return

	# Keep this M2-only road loop isolated from M3 collisions. M3 has separate
	# headless checks with hazards enabled and direct hit/near-miss coverage.
	world.call("enable_hazards", false)
	world.call("reset_world", 912345)
	var first_layout := _capture_tree_positions(world)
	world.call("reset_world", 912345)
	var second_layout := _capture_tree_positions(world)
	_check(first_layout.size() == 48, "có 48 cây nền trong 6 đoạn")
	_check(first_layout == second_layout, "cùng seed dựng lại đúng layout cây")
	_check(
		world.find_children("*", "Light3D", true, false).is_empty(),
		"world không tạo light động"
	)

	var segments := _get_segments(world)
	_check(segments.size() == SEGMENT_COUNT, "pool có đúng 6 road segment")
	var simulated_distance_m := 0.0
	var loop_remained_valid := true
	for _step in range(100):
		world.call("advance_world", LOOP_TEST_DELTA_SECONDS, LOOP_TEST_SPEED_KMH)
		simulated_distance_m += LOOP_TEST_SPEED_KMH / 3.6 * LOOP_TEST_DELTA_SECONDS
		if not _world_loop_is_valid(world):
			loop_remained_valid = false
	_check(is_equal_approx(simulated_distance_m, 100000.0), "test chạy đúng 100 km")
	_check(loop_remained_valid, "pool luôn kín trong suốt 100 km")

	segments = _get_segments(world)
	var z_positions: Array[float] = []
	var bounds_ok := segments.size() == SEGMENT_COUNT
	for segment in segments:
		var segment_z := float(segment.position.z)
		z_positions.append(segment_z)
		if segment_z < -SEGMENT_LENGTH_M * SEGMENT_COUNT or segment_z >= SEGMENT_LENGTH_M:
			bounds_ok = false
	_check(bounds_ok, "100 km không đẩy segment ra khỏi vòng lặp")

	z_positions.sort()
	var spacing_ok := z_positions.size() == SEGMENT_COUNT
	for index in range(1, z_positions.size()):
		if not is_equal_approx(z_positions[index] - z_positions[index - 1], SEGMENT_LENGTH_M):
			spacing_ok = false
	if z_positions.size() == SEGMENT_COUNT:
		var wrap_gap := z_positions[0] + SEGMENT_LENGTH_M * SEGMENT_COUNT
		wrap_gap -= z_positions[z_positions.size() - 1]
		if not is_equal_approx(wrap_gap, SEGMENT_LENGTH_M):
			spacing_ok = false
	_check(spacing_ok, "100 km không tạo khe giữa các road segment")


func _test_pause_resume(game_root: Node3D) -> void:
	print("-- Pause and resume")
	var controls := game_root.get_node_or_null("DriveControls")
	var pause_layer := game_root.get_node_or_null("PauseOverlay") as CanvasLayer
	if controls == null or pause_layer == null:
		_check(false, "pause overlay được tạo")
		return

	controls.emit_signal("pause_requested")
	_check(paused, "pause_requested tạm dừng SceneTree")
	_check(pause_layer.visible, "pause overlay hiện ra")
	controls.emit_signal("pause_requested")
	_check(not paused, "pause_requested lần hai tiếp tục game")
	_check(not pause_layer.visible, "pause overlay được ẩn khi tiếp tục")


func _get_segments(world: Node) -> Array[Node3D]:
	var segments: Array[Node3D] = []
	for node in world.find_children("RoadSegment*", "Node3D", true, false):
		segments.append(node as Node3D)
	return segments


func _capture_tree_positions(world: Node) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for node in world.find_children("Tree_*", "Node3D", true, false):
		positions.append((node as Node3D).position)
	return positions


func _world_loop_is_valid(world: Node) -> bool:
	var segments := _get_segments(world)
	if segments.size() != SEGMENT_COUNT:
		return false

	var z_positions: Array[float] = []
	for segment in segments:
		var segment_z := float(segment.position.z)
		if segment_z < -SEGMENT_LENGTH_M * SEGMENT_COUNT or segment_z >= SEGMENT_LENGTH_M:
			return false
		z_positions.append(segment_z)

	z_positions.sort()
	for index in range(1, z_positions.size()):
		if not is_equal_approx(z_positions[index] - z_positions[index - 1], SEGMENT_LENGTH_M):
			return false
	var wrap_gap := z_positions[0] + SEGMENT_LENGTH_M * SEGMENT_COUNT
	wrap_gap -= z_positions[z_positions.size() - 1]
	return is_equal_approx(wrap_gap, SEGMENT_LENGTH_M)


func _finish() -> void:
	if _failures == 0:
		print("M2 INTEGRATION TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M2 INTEGRATION TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
