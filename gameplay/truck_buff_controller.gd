class_name TruckBuffController
extends Node

signal ride_progress_changed(progress: float)
signal buff_changed(buff_id: StringName, remaining_s: float)
signal buff_expired(buff_id: StringName)
signal flight_started
signal flight_finished(distance_m: float)

const RIDE_DURATION_S := 3.0
const NITRO_DURATION_S := 5.0
const MAGNET_DURATION_S := 8.0

## Test hook. Keep at -1 in game builds to choose a fresh random sequence.
var random_seed: int = -1

var _ride_active: bool = false
var _ride_elapsed_s: float = 0.0
var _flight_active: bool = false
var _active_buff_id: StringName = &""
var _buff_remaining_s: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	reset_run()


func reset_run() -> void:
	_ride_active = false
	_ride_elapsed_s = 0.0
	_flight_active = false
	_clear_buff(false)
	if random_seed >= 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	ride_progress_changed.emit(0.0)
	buff_changed.emit(&"", 0.0)


func begin_truck_ride() -> void:
	if _ride_active or _flight_active:
		return

	_ride_active = true
	_ride_elapsed_s = 0.0
	ride_progress_changed.emit(0.0)


func update_truck_ride(delta: float, aligned: bool) -> void:
	if not _ride_active:
		return
	if not aligned:
		end_truck_ride()
		return
	if not is_finite(delta) or delta <= 0.0:
		return

	_ride_elapsed_s = minf(_ride_elapsed_s + delta, RIDE_DURATION_S)
	var progress := clampf(_ride_elapsed_s / RIDE_DURATION_S, 0.0, 1.0)
	ride_progress_changed.emit(progress)
	if progress >= 1.0:
		_ride_active = false
		_ride_elapsed_s = 0.0
		_flight_active = true
		_activate_random_buff()
		flight_started.emit()


## Optional distance keeps the published no-argument call valid while letting
## GameRoot report the actual flight length when the bike lands.
func end_truck_ride(distance_m: float = 0.0) -> void:
	if _ride_active:
		_ride_active = false
		_ride_elapsed_s = 0.0
		ride_progress_changed.emit(0.0)
		return
	if not _flight_active:
		return

	_flight_active = false
	var safe_distance_m := maxf(distance_m, 0.0) if is_finite(distance_m) else 0.0
	flight_finished.emit(safe_distance_m)


func tick(delta: float) -> void:
	if _active_buff_id.is_empty() or _buff_remaining_s <= 0.0:
		return
	if not is_finite(delta) or delta <= 0.0:
		return

	_buff_remaining_s = maxf(_buff_remaining_s - delta, 0.0)
	if is_zero_approx(_buff_remaining_s):
		_clear_buff(true)
	else:
		buff_changed.emit(_active_buff_id, _buff_remaining_s)


func get_active_buff_id() -> StringName:
	return _active_buff_id


func get_buff_remaining_s() -> float:
	return _buff_remaining_s


func is_nitro_active() -> bool:
	return _active_buff_id == &"nitro" and _buff_remaining_s > 0.0


func is_magnet_active() -> bool:
	return _active_buff_id == &"magnet" and _buff_remaining_s > 0.0


func try_block_hit() -> bool:
	if is_nitro_active():
		return true
	if _active_buff_id == &"helmet":
		_clear_buff(true)
		return true
	return false


func _activate_random_buff() -> void:
	match _rng.randi_range(0, 2):
		0:
			_activate_buff(&"nitro", NITRO_DURATION_S)
		1:
			_activate_buff(&"helmet", 0.0)
		2:
			_activate_buff(&"magnet", MAGNET_DURATION_S)


func _activate_buff(buff_id: StringName, duration_s: float) -> void:
	if not _active_buff_id.is_empty():
		_clear_buff(true)
	_active_buff_id = buff_id
	_buff_remaining_s = duration_s
	buff_changed.emit(_active_buff_id, _buff_remaining_s)


func _clear_buff(emit_expired: bool) -> void:
	var previous_buff := _active_buff_id
	_active_buff_id = &""
	_buff_remaining_s = 0.0
	if emit_expired and not previous_buff.is_empty():
		buff_expired.emit(previous_buff)
		buff_changed.emit(&"", 0.0)
