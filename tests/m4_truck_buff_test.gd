extends SceneTree

## Headless M4 checks for truck alignment, flight signals and every buff.
## Run with: godot --headless --path . --script res://tests/m4_truck_buff_test.gd

const TRUCK_BUFF_SCENE := preload("res://gameplay/truck_buff_controller.tscn")
const BUFF_IDS: Array[StringName] = [&"nitro", &"helmet", &"magnet"]
const BUFF_DURATIONS := [5.0, 0.0, 8.0]

var _checks := 0
var _failures := 0
var _ride_progress: float = -1.0
var _buff_id: StringName = &""
var _buff_remaining_s: float = -1.0
var _expired_ids: Array[StringName] = []
var _flight_started_count := 0
var _flight_finished_count := 0
var _last_flight_distance_m: float = -1.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M4 truck ride and buff test")
	_test_misaligned_ride_aborts()
	_test_each_buff()
	_test_reset_clears_buff()
	if _failures == 0:
		print("M4 TRUCK BUFF TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M4 TRUCK BUFF TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)


func _test_misaligned_ride_aborts() -> void:
	print("-- Misaligned approach")
	var controller := _make_controller(0)
	controller.call("begin_truck_ride")
	controller.call("update_truck_ride", 1.5, true)
	_check(is_equal_approx(_ride_progress, 0.5), "ride progress follows aligned time")
	controller.call("update_truck_ride", 0.1, false)
	_check(is_zero_approx(_ride_progress), "misalignment resets ride progress")
	_check(_flight_started_count == 0, "misalignment before 3 seconds does not start flight")
	_check(StringName(controller.call("get_active_buff_id")) == &"", "aborted ride grants no buff")
	controller.call("end_truck_ride")
	_check(_flight_finished_count == 0, "aborted ride does not emit flight_finished")
	_free_controller(controller)


func _test_each_buff() -> void:
	print("-- Buff choice, duration, block and flight length")
	for buff_index in range(BUFF_IDS.size()):
		var controller := _make_controller(buff_index)
		controller.call("begin_truck_ride")
		controller.call("update_truck_ride", 1.5, true)
		_check(_flight_started_count == 0, "buff %s waits for full ride" % BUFF_IDS[buff_index])
		_check(
			StringName(controller.call("get_active_buff_id")) == &"",
			"no buff is given before 3 seconds"
		)
		controller.call("update_truck_ride", 1.5, true)
		_check(_flight_started_count == 1, "3 seconds starts flight for %s" % BUFF_IDS[buff_index])
		_check(
			StringName(controller.call("get_active_buff_id")) == BUFF_IDS[buff_index],
			"seed selects expected %s buff" % BUFF_IDS[buff_index]
		)
		_check(
			is_equal_approx(
				float(controller.call("get_buff_remaining_s")), BUFF_DURATIONS[buff_index]
			),
			"%s has contract duration" % BUFF_IDS[buff_index]
		)
		controller.call("end_truck_ride", 37.5)
		_check(_flight_finished_count == 1, "landing emits flight_finished once")
		_check(is_equal_approx(_last_flight_distance_m, 37.5), "landing reports flight distance")
		controller.call("end_truck_ride", 10.0)
		_check(_flight_finished_count == 1, "duplicate landing is ignored")
		_test_buff_behavior(controller, BUFF_IDS[buff_index])
		_free_controller(controller)


func _test_buff_behavior(controller: Node, buff_id: StringName) -> void:
	match buff_id:
		&"nitro":
			_check(bool(controller.call("is_nitro_active")), "nitro reports active")
			_check(bool(controller.call("try_block_hit")), "nitro blocks hit")
			_check(bool(controller.call("try_block_hit")), "nitro blocks repeated hits")
			controller.call("tick", 4.0)
			_check(
				is_equal_approx(float(controller.call("get_buff_remaining_s")), 1.0),
				"nitro counts down without early expiry"
			)
			controller.call("tick", 1.0)
			_check(StringName(controller.call("get_active_buff_id")) == &"", "expired nitro clears id")
			_check(not bool(controller.call("is_nitro_active")), "expired nitro no longer blocks")
			_check(_buff_id == &"" and is_zero_approx(_buff_remaining_s), "expiry clears HUD state")
			_check(_expired_ids == [&"nitro"], "nitro expiry emits buff_expired")
		&"helmet":
			_check(bool(controller.call("try_block_hit")), "helmet blocks its one hit")
			_check(StringName(controller.call("get_active_buff_id")) == &"", "used helmet clears id")
			_check(not bool(controller.call("try_block_hit")), "used helmet cannot block twice")
			_check(_expired_ids == [&"helmet"], "helmet use emits buff_expired")
		&"magnet":
			_check(bool(controller.call("is_magnet_active")), "magnet reports active")
			_check(not bool(controller.call("try_block_hit")), "magnet does not block hits")
			controller.call("tick", 7.5)
			_check(
				is_equal_approx(float(controller.call("get_buff_remaining_s")), 0.5),
				"magnet counts down to 0.5 seconds"
			)
			controller.call("tick", 0.5)
			_check(StringName(controller.call("get_active_buff_id")) == &"", "expired magnet clears id")
			_check(not bool(controller.call("is_magnet_active")), "expired magnet no longer attracts")
			_check(_buff_id == &"" and is_zero_approx(_buff_remaining_s), "expiry clears HUD state")
			_check(_expired_ids == [&"magnet"], "magnet expiry emits buff_expired")


func _test_reset_clears_buff() -> void:
	print("-- Reset clears ride and buff indicators")
	var controller := _make_controller(0)
	controller.call("begin_truck_ride")
	controller.call("update_truck_ride", 3.0, true)
	_check(StringName(controller.call("get_active_buff_id")) == &"nitro", "test has an active buff")
	controller.call("reset_run")
	_check(StringName(controller.call("get_active_buff_id")) == &"", "reset clears active buff")
	_check(is_zero_approx(float(controller.call("get_buff_remaining_s"))), "reset clears timer")
	_check(is_zero_approx(_ride_progress), "reset clears ride progress")
	_check(_buff_id == &"" and is_zero_approx(_buff_remaining_s), "reset notifies HUD to clear buff")
	_free_controller(controller)


func _make_controller(buff_index: int) -> Node:
	_ride_progress = -1.0
	_buff_id = &""
	_buff_remaining_s = -1.0
	_expired_ids.clear()
	_flight_started_count = 0
	_flight_finished_count = 0
	_last_flight_distance_m = -1.0

	var seed_value := _find_seed_for_buff(buff_index)
	var controller := TRUCK_BUFF_SCENE.instantiate()
	controller.set("random_seed", seed_value)
	controller.connect("ride_progress_changed", Callable(self, "_on_ride_progress_changed"))
	controller.connect("buff_changed", Callable(self, "_on_buff_changed"))
	controller.connect("buff_expired", Callable(self, "_on_buff_expired"))
	controller.connect("flight_started", Callable(self, "_on_flight_started"))
	controller.connect("flight_finished", Callable(self, "_on_flight_finished"))
	root.add_child(controller)
	return controller


func _find_seed_for_buff(buff_index: int) -> int:
	for candidate_seed in range(10000):
		var rng := RandomNumberGenerator.new()
		rng.seed = candidate_seed
		if rng.randi_range(0, BUFF_IDS.size() - 1) == buff_index:
			return candidate_seed
	return 0


func _free_controller(controller: Node) -> void:
	root.remove_child(controller)
	controller.free()


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _on_ride_progress_changed(progress: float) -> void:
	_ride_progress = progress


func _on_buff_changed(buff_id: StringName, remaining_s: float) -> void:
	_buff_id = buff_id
	_buff_remaining_s = remaining_s


func _on_buff_expired(buff_id: StringName) -> void:
	_expired_ids.append(buff_id)


func _on_flight_started() -> void:
	_flight_started_count += 1


func _on_flight_finished(distance_m: float) -> void:
	_flight_finished_count += 1
	_last_flight_distance_m = distance_m
