class_name RunScore
extends Node

signal score_changed(score: int)

# Distance and flight score one point per metre; a coin is worth 100 points.
const COIN_SCORE_VALUE := 100
const MAX_NEAR_MISS_MULTIPLIER := 3.0
const NEAR_MISS_COMBO_STEP := 0.25
const COMBO_DECAY_DISTANCE_M := 180.0
const DEFAULT_RECORD_PATH := "user://records.cfg"
const RECORD_SECTION := "run"
const RECORD_KEY := "high_score"

var score: int = 0
var record: int = 0
var distance_m: float = 0.0
var coins: int = 0
var near_miss_points: int = 0
var flight_distance_m: float = 0.0
var near_miss_combo: int = 0
var record_path: String = DEFAULT_RECORD_PATH

var _distance_since_near_miss_m: float = 0.0
var _run_finished: bool = false


func _ready() -> void:
	record = _load_record()


func start_run() -> void:
	record = _load_record()
	score = 0
	distance_m = 0.0
	coins = 0
	near_miss_points = 0
	flight_distance_m = 0.0
	near_miss_combo = 0
	_distance_since_near_miss_m = 0.0
	_run_finished = false
	score_changed.emit(score)


func add_distance(meters: float) -> void:
	if _run_finished or not is_finite(meters) or meters <= 0.0:
		return

	var previous_distance_score := int(floor(distance_m))
	distance_m += meters
	var next_distance_score := int(floor(distance_m))
	_distance_since_near_miss_m += meters
	while near_miss_combo > 0 and _distance_since_near_miss_m >= COMBO_DECAY_DISTANCE_M:
		_distance_since_near_miss_m -= COMBO_DECAY_DISTANCE_M
		near_miss_combo -= 1

	_add_score(next_distance_score - previous_distance_score)


func add_coins(amount: int) -> void:
	if _run_finished or amount <= 0:
		return

	coins += amount
	_add_score(amount * COIN_SCORE_VALUE)


func add_bonus(points: int) -> void:
	if not _run_finished:
		_add_score(points)


func add_near_miss(points: int) -> void:
	if _run_finished or points <= 0:
		return

	near_miss_combo += 1
	_distance_since_near_miss_m = 0.0
	var combo_steps := maxi(near_miss_combo - 1, 0)
	var multiplier := minf(1.0 + float(combo_steps) * NEAR_MISS_COMBO_STEP, MAX_NEAR_MISS_MULTIPLIER)
	var awarded_points := int(round(float(points) * multiplier))
	near_miss_points += awarded_points
	_add_score(awarded_points)


func add_flight_distance(meters: float) -> void:
	if _run_finished or not is_finite(meters) or meters <= 0.0:
		return

	var previous_flight_score := int(floor(flight_distance_m))
	flight_distance_m += meters
	var next_flight_score := int(floor(flight_distance_m))
	_add_score(next_flight_score - previous_flight_score)


func finish_run() -> int:
	_run_finished = true
	var stored_record := _load_record()
	if score > stored_record:
		record = score
		_save_record(record)
	else:
		record = stored_record
	return score


func _add_score(points: int) -> void:
	if points <= 0:
		return

	score += points
	score_changed.emit(score)


func _load_record() -> int:
	var config := ConfigFile.new()
	if config.load(record_path) != OK:
		return 0
	return maxi(int(config.get_value(RECORD_SECTION, RECORD_KEY, 0)), 0)


func _save_record(value: int) -> bool:
	var config := ConfigFile.new()
	var load_error := config.load(record_path)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		return false
	config.set_value(RECORD_SECTION, RECORD_KEY, maxi(value, 0))
	return config.save(record_path) == OK
