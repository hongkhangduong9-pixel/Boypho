extends SceneTree

## Headless tests for the M6 driving-feel changes.
## Run with: godot --headless --path . --script res://tests/m6_player_feel_test.gd

const PLAYER_SCENE := preload("res://player/player_controller.tscn")
const NORMAL_SPEED_KMH := 50.0
const MAX_SPEED_KMH := 200.0

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M6 player feel test")
	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	_check(player != null, "load player scene")
	if player == null:
		_finish()
		return

	root.add_child(player)
	await process_frame
	_test_speed(player)
	_test_steering(player)
	_test_camera(player)
	root.remove_child(player)
	player.free()
	_finish()


func _test_speed(player: CharacterBody3D) -> void:
	print("-- Normal, wheelie, coast and brake speed")
	player.call("reset_run")
	_check(
		is_equal_approx(float(player.get("speed_kmh")), NORMAL_SPEED_KMH),
		"normal run starts at 50 km/h"
	)
	player.call("_update_speed", 1.0)
	_check(
		is_equal_approx(float(player.get("speed_kmh")), NORMAL_SPEED_KMH),
		"normal speed stays at 50 km/h without wheelie"
	)

	player.call("set_action_axis", 1.0)
	player.call("_update_speed", 1.0)
	_check(float(player.get("speed_kmh")) > NORMAL_SPEED_KMH, "wheelie accelerates above normal speed")
	player.call("_update_speed", 4.0)
	_check(
		is_equal_approx(float(player.get("speed_kmh")), MAX_SPEED_KMH),
		"wheelie acceleration caps at 200 km/h"
	)

	player.call("set_action_axis", 0.0)
	player.call("_update_speed", 1.0)
	_check(
		is_equal_approx(float(player.get("speed_kmh")), 184.0),
		"speed coasts down after releasing wheelie"
	)
	player.call("_update_speed", 10.0)
	_check(
		is_equal_approx(float(player.get("speed_kmh")), NORMAL_SPEED_KMH),
		"speed coasts all the way back to normal cruising speed"
	)
	player.call("set_action_axis", 1.0)
	player.call("_update_speed", 4.0)
	_check(
		is_equal_approx(float(player.get("speed_kmh")), MAX_SPEED_KMH),
		"wheelie can accelerate back to the 200 km/h cap after coasting"
	)
	player.call("set_action_axis", -1.0)
	player.call("_update_speed", 1.0)
	_check(
		is_equal_approx(float(player.get("speed_kmh")), 124.0),
		"brake slows faster than coasting"
	)


func _test_steering(player: CharacterBody3D) -> void:
	print("-- Steering response and lean")
	player.call("reset_run")
	player.call("set_steering", 1.0)
	player.call("_update_steering", 0.05)
	var low_speed_steering := float(player.get("_steering"))
	player.call("reset_run")
	player.set("speed_kmh", MAX_SPEED_KMH)
	player.call("set_steering", 1.0)
	player.call("_update_steering", 0.05)
	var high_speed_steering := float(player.get("_steering"))
	_check(low_speed_steering > high_speed_steering, "steering response is reduced at 200 km/h")
	_check(low_speed_steering > 0.45, "normal-speed steering turns more promptly")

	player.call("reset_run")
	player.call("set_steering", 1.0)
	player.call("_update_steering", 1.0)
	player.call("_update_visual_tilt", 1.0)
	var visual_pivot := player.get_node_or_null("VisualPivot") as Node3D
	_check(
		visual_pivot != null and absf(visual_pivot.rotation.z) > deg_to_rad(30.0),
		"full steering produces a stronger visible lean"
	)


func _test_camera(player: CharacterBody3D) -> void:
	print("-- Speed-dependent camera distance and FOV")
	player.call("reset_run")
	player.call("_update_camera", 1.0)
	var camera := player.get_node_or_null("Camera3D") as Camera3D
	_check(camera != null, "PlayerController has its chase camera")
	if camera == null:
		return

	var slow_camera_distance := camera.global_position.distance_to(player.global_position)
	var slow_fov := camera.fov
	player.set("speed_kmh", MAX_SPEED_KMH)
	player.call("_update_camera", 1.0)
	var fast_camera_distance := camera.global_position.distance_to(player.global_position)
	_check(fast_camera_distance > slow_camera_distance, "camera pulls farther away at high speed")
	_check(fast_camera_distance < 8.5, "camera distance stays close to the motorcycle")
	_check(camera.fov > slow_fov, "FOV widens at high speed")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _finish() -> void:
	if _failures == 0:
		print("M6 PLAYER FEEL TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M6 PLAYER FEEL TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
