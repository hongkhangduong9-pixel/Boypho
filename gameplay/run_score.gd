class_name RunScore
extends Node

signal score_changed(score: int)

# Distance and flight score one point per metre; a coin is worth 100 points.
const COIN_SCORE_VALUE := 100
const MAX_NEAR_MISS_MULTIPLIER := 3.0
const NEAR_MISS_COMBO_STEP := 0.25
const COMBO_DECAY_DISTANCE_M := 180.0

var score: int = 0
var distance_m: float = 0.0
var coins: int = 0
var near_miss_points: int = 0
var flight_distance_m: float = 0.0
var near_miss_combo: int = 0

var _distance_since_near_miss_m: float = 0.0
var _run_finished: bool = false


func start_run() -> void:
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
	return score


func _add_score(points: int) -> void:
	if points <= 0:
		return

	score += points
	score_changed.emit(score)
