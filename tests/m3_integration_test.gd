extends SceneTree

## Headless checks for the playable M3 root: module wiring, hazards, game over and restart.
## Run with: godot --headless --path . --script res://tests/m3_integration_test.gd

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const START_SPEED_KMH := 50.0

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M3 root integration test")
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_check(packed != null, "load main scene with M3 modules")
	if packed == null:
		_finish()
		return

	var game_root: Node3D = packed.instantiate() as Node3D
	_check(game_root != null, "instantiate GameRoot")
	if game_root == null:
		_finish()
		return

	root.add_child(game_root)
	await process_frame
	_check(bool(game_root.get_node("MetaUI/MainMenu").visible), "new app opens the main menu")
	game_root.call("_start_run_from_menu")
	await _test_modules_and_wiring(game_root)
	await _test_hit_game_over_and_restart(game_root)

	root.remove_child(game_root)
	game_root.free()
	_finish()


func _test_modules_and_wiring(game_root: Node3D) -> void:
	print("-- Modules, signals and live HUD state")
	var player: Node = game_root.get_node_or_null("PlayerController")
	var world: Node = game_root.get_node_or_null("WorldManager")
	var controls: Node = game_root.get_node_or_null("DriveControls")
	var pursuit: Node = game_root.get_node_or_null("PursuitController")
	var score: Node = game_root.get_node_or_null("RunScore")
	var hud: Node = game_root.get_node_or_null("HUD")
	_check(player != null, "main scene contains PlayerController")
	_check(world != null, "main scene contains WorldManager")
	_check(controls != null, "main scene contains DriveControls")
	_check(pursuit != null, "main scene contains PursuitController")
	_check(score != null, "main scene contains RunScore")
	_check(hud != null, "main scene contains HUD")
	if player == null or world == null or controls == null or pursuit == null or score == null or hud == null:
		return

	_check(bool(world.call("is_hazards_enabled")), "hazards enabled in the playable scene")
	_check(controls.is_connected("steer_changed", Callable(player, "set_steering")), "steering joystick reaches player")
	_check(controls.is_connected("action_changed", Callable(player, "set_action_axis")), "action joystick reaches player")
	_check(world.is_connected("obstacle_hit", Callable(game_root, "_on_obstacle_hit")), "obstacle hits reach pursuit")
	_check(world.is_connected("near_miss", Callable(game_root, "_on_near_miss")), "near-miss events reach score")
	_check(pursuit.is_connected("hard_crash", Callable(game_root, "_on_hard_crash")), "hard crash reaches game-over flow")
	_check(hud.is_connected("restart_requested", Callable(game_root, "_restart_run")), "HUD restart reaches GameRoot")
	_check(float(hud.call("get_pursuit_distance")) > 0.0, "HUD shows initial pursuit distance")

	controls.emit_signal("steer_changed", 1.0)
	for i in 30:
		await physics_frame
	_check(float(player.get("distance_m")) > 0.0, "player and root run physics")
	_check(float(world.get("_player_x")) > 0.0, "player position is passed to hazard collision")
	_check(int(score.get("score")) > 0, "distance updates run score")
	_check(float(hud.call("get_speed_kmh")) > 0.0, "player speed updates HUD")


func _test_hit_game_over_and_restart(game_root: Node3D) -> void:
	print("-- Hit, game over, and same-scene restart")
	var player: Node = game_root.get_node("PlayerController")
	var world: Node = game_root.get_node("WorldManager")
	var pursuit: Node = game_root.get_node("PursuitController")
	var score: Node = game_root.get_node("RunScore")
	var hud: Node = game_root.get_node("HUD")

	var score_before: int = int(score.get("score"))
	world.emit_signal("near_miss", 25)
	_check(int(score.get("score")) >= score_before + 25, "near miss adds score")
	var gap_before: float = float(pursuit.get("normalized_gap"))
	world.emit_signal("obstacle_hit", 1)
	_check(float(pursuit.get("normalized_gap")) < gap_before, "light hit brings police closer")
	world.emit_signal("obstacle_hit", 2)
	_check(bool(game_root.get("_run_finished")), "heavy hit ends active run")
	await Signal(game_root.get("_stunts"), "death_finished")
	_check(bool(hud.call("is_game_over_visible")), "crash displays game-over panel")
	_check(not bool(game_root.get_node("DriveControls").get("_controls_enabled")), "controls lock after game over")

	hud.call("_on_restart_pressed")
	_check(not bool(game_root.get("_run_finished")), "restart begins a new run")
	_check(not bool(hud.call("is_game_over_visible")), "restart hides game-over panel")
	_check(bool(game_root.get_node("DriveControls").get("_controls_enabled")), "restart enables driving controls")
	_check(is_equal_approx(float(player.get("speed_kmh")), START_SPEED_KMH), "restart restores start speed")
	_check(is_equal_approx(float(player.get("distance_m")), 0.0), "restart clears distance")
	_check(is_equal_approx(float(pursuit.get("normalized_gap")), 0.78), "restart resets police distance")
	_check(int(score.get("score")) == 0, "restart clears current score")
	_check(bool(world.call("is_hazards_enabled")), "restart keeps hazards active")

	var speed_at_restart: float = float(player.get("speed_kmh"))
	game_root.call("_toggle_pause")
	_check(bool(game_root.get("_is_paused")) and paused, "pause request pauses gameplay")
	game_root.call("_resume_run")
	_check(not bool(game_root.get("_is_paused")) and not paused, "resume request unpauses gameplay")
	_check(float(player.get("speed_kmh")) >= speed_at_restart, "player continues after resume")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _finish() -> void:
	if _failures == 0:
		print("M3 INTEGRATION TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M3 INTEGRATION TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
