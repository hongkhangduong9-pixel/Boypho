extends SceneTree

## Headless checks for GameRoot truck-ride visuals, HUD, scoring and abort flow.
## Run with: godot --headless --path . --script res://tests/m4_integration_test.gd

const MAIN_SCENE_PATH := "res://scenes/main.tscn"

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M4 truck integration test")
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_check(packed != null, "load main scene with truck and buff modules")
	if packed == null:
		_finish()
		return

	var game_root: Node3D = packed.instantiate() as Node3D
	_check(game_root != null, "instantiate M4 GameRoot")
	if game_root == null:
		_finish()
		return

	root.add_child(game_root)
	await process_frame
	_check(bool(game_root.get_node("MetaUI/MainMenu").visible), "new app opens the main menu")
	game_root.call("_start_run_from_menu")
	_test_successful_ride(game_root)
	_test_misaligned_abort(game_root)

	root.remove_child(game_root)
	game_root.free()
	_finish()


func _test_successful_ride(game_root: Node3D) -> void:
	print("-- Three-second straight ride, flight and score")
	var player: Node3D = game_root.get_node("PlayerController") as Node3D
	var truck: Node3D = game_root.get_node("TruckVisual") as Node3D
	var buffs: Node = game_root.get_node("TruckBuffController")
	var score: Node = game_root.get_node("RunScore")
	var hud: Node = game_root.get_node("HUD")
	_check(truck != null and not truck.visible, "truck is pooled/hidden before encounter")
	_check(buffs != null and buffs.has_method("begin_truck_ride"), "main scene has TruckBuffController")
	_check(hud.has_method("set_buff") and hud.has_method("set_ride_progress"), "HUD exposes M4 display API")

	truck.position = Vector3(0.0, 0.0, -5.5)
	truck.visible = true
	game_root.call("_update_truck_encounter", 0.016)
	_check(bool(game_root.get("_truck_riding")), "deck approach starts truck ride")
	_check(is_equal_approx(float(player.global_position.y), 1.2), "player aligns to truck bed height")

	game_root.call("_update_truck_encounter", 1.0)
	_check(bool(hud.call("is_ride_panel_visible")), "HUD shows progress while holding straight")
	_check(is_equal_approx(float(hud.call("get_ride_progress")), 1.0 / 3.0), "HUD progress tracks one of three seconds")
	game_root.call("_update_truck_encounter", 1.0)
	game_root.call("_update_truck_encounter", 1.0)
	_check(bool(game_root.get("_truck_flying")), "three aligned seconds launch the bike")
	_check(not StringName(buffs.call("get_active_buff_id")).is_empty(), "successful ride grants one buff")
	_check(bool(hud.call("is_buff_badge_visible")), "HUD shows the granted buff")

	game_root.call("_update_truck_encounter", 0.6)
	_check(float(player.global_position.y) > 1.2, "flight animates the bike above the bed")
	game_root.call("_update_truck_encounter", 0.6)
	_check(not bool(game_root.get("_truck_flying")), "flight lands after its short arc")
	_check(is_equal_approx(float(score.get("flight_distance_m")), 37.0), "landing distance is awarded to RunScore")
	_check(not bool(game_root.get("_run_finished")), "truck ride and landing are not a crash")


func _test_misaligned_abort(game_root: Node3D) -> void:
	print("-- Steering off the truck aborts without game over")
	game_root.call("_restart_run")
	var player: Node3D = game_root.get_node("PlayerController") as Node3D
	var truck: Node3D = game_root.get_node("TruckVisual") as Node3D
	var buffs: Node = game_root.get_node("TruckBuffController")
	var hud: Node = game_root.get_node("HUD")

	truck.position = Vector3(0.0, 0.0, -5.5)
	truck.visible = true
	game_root.call("_update_truck_encounter", 0.016)
	game_root.call("_on_steering_changed", 0.6)
	game_root.call("_update_truck_encounter", 0.1)
	_check(not bool(game_root.get("_truck_riding")), "steering off truck exits ride")
	_check(not truck.visible, "failed ride returns truck to hidden state")
	_check(is_zero_approx(float(player.global_position.y)), "failed ride drops back to road height")
	_check(StringName(buffs.call("get_active_buff_id")).is_empty(), "failed ride awards no buff")
	_check(not bool(hud.call("is_game_over_visible")), "failed ride does not end the run")
	_check(not bool(hud.call("is_ride_panel_visible")), "failed ride clears HUD progress")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _finish() -> void:
	if _failures == 0:
		print("M4 INTEGRATION TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M4 INTEGRATION TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
