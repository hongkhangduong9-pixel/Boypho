extends SceneTree

## Headless verification for M4-05 coin pool and magnet attraction.
## Run with: godot --headless --path . --script res://world/test_coins_headless.gd

const WORLD_SCENE_PATH := "res://world/world_manager.tscn"
const SPEED_KMH := 120.0

var _checks: int = 0
var _failures: int = 0
var _coins_collected: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M4-05 coins headless test")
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

	world.connect("coin_collected", Callable(self, "_on_coin_collected"))
	get_root().add_child(world)
	await process_frame

	_test_pool_and_zero_lights(world)
	_test_direct_lane_pickup(world)
	_test_magnet_cross_lane_pickup(world)

	get_root().remove_child(world)
	world.free()
	_finish()


func _on_coin_collected(amount: int) -> void:
	_coins_collected += amount


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _test_pool_and_zero_lights(world: Node3D) -> void:
	print("-- Fixed coin pool and zero Light3D")
	_check(
		world.find_children("*", "Light3D", true, false).is_empty(),
		"world + hazard + coin pools contain zero Light3D nodes"
	)
	var init_stats: Dictionary = world.call("get_coin_pool_stats")
	var init_created: int = int(init_stats["created_count"])
	_check(init_created == 36, "pre-allocates fixed pool of 36 coins")
	_check(int(init_stats["active_count"]) == 0, "coins start disabled with 0 active")

	world.call("enable_coins", true)
	world.call("reset_world", 881122)
	var first_active: Array = world.get("_active_coins")
	var first_count: int = first_active.size()
	_check(first_count >= 3 and first_count <= 5, "reset_world spawns initial ribbon of 3-5 coins")

	for _step in range(180):
		world.call("advance_world", 0.25, SPEED_KMH)
	var after_run: Dictionary = world.call("get_coin_pool_stats")
	_check(
		int(after_run["created_count"]) == init_created,
		"advancing 1.5 km allocates zero extra coin nodes"
	)
	_check(
		int(after_run["borrowed_count"]) > 20 and int(after_run["returned_count"]) > 15,
		"coin pool borrows and returns recycled nodes"
	)

	world.call("reset_world", 881122)
	var after_reset: Dictionary = world.call("get_coin_pool_stats")
	_check(
		int(after_reset["active_count"]) + int(after_reset["idle_count"]) == init_created,
		"active + idle always equals fixed coin pool size"
	)


func _test_direct_lane_pickup(world: Node3D) -> void:
	print("-- Direct same-lane pickup vs opposite-lane miss")
	world.call("enable_coins", true)
	world.call("set_magnet_active", false)
	world.call("reset_world", 554433)
	_coins_collected = 0

	var active: Array = world.get("_active_coins")
	_check(not active.is_empty(), "spawned coin ribbon for direct pickup test")
	if active.is_empty():
		return
	var target_entry: Dictionary = active[0]
	var coin_x: float = float(target_entry["x"])
	world.call("set_player_x", coin_x)
	for _step in range(60):
		world.call("advance_world", 0.05, SPEED_KMH)
	_check(_coins_collected >= 3, "riding same lane collects coin ribbon")

	# Opposite lane without magnet must NOT collect that first ribbon.
	world.call("reset_world", 554433)
	_coins_collected = 0
	var active_opp: Array = world.get("_active_coins")
	var opp_x: float = -3.0 if float(active_opp[0]["x"]) >= 0.0 else 3.0
	world.call("set_player_x", opp_x)
	for _step in range(60):
		world.call("advance_world", 0.05, SPEED_KMH)
	_check(_coins_collected == 0, "without magnet, opposite-lane coins are not collected")


func _test_magnet_cross_lane_pickup(world: Node3D) -> void:
	print("-- Magnet attracts coins across all 3 lanes within >= 14 m")
	world.call("enable_coins", true)
	world.call("set_magnet_active", true)
	world.call("reset_world", 554433)
	_coins_collected = 0
	_check(float(world.get("MAGNET_RADIUS_Z")) >= 14.0, "MAGNET_RADIUS_Z >= 14.0 m")

	var active_mag: Array = world.get("_active_coins")
	var far_x: float = -3.0 if float(active_mag[0]["x"]) >= 0.0 else 3.0
	world.call("set_player_x", far_x)
	for _step in range(80):
		world.call("advance_world", 0.05, SPEED_KMH)
	_check(_coins_collected >= 3, "with magnet active, coins are pulled across lanes and collected")

	world.call("set_magnet_active", false)


func _finish() -> void:
	if _failures == 0:
		print("M4-05 COINS TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M4-05 COINS TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
