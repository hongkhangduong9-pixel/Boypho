class_name PursuitController
extends Node

signal distance_changed(normalized_gap: float)
signal caught
signal hard_crash

const INITIAL_GAP := 0.78
const LIGHT_HIT_GAP_LOSS := 0.22
const CLEAN_RECOVERY_PER_SECOND := 0.04

# 0 means caught; 1 means the rider has opened the maximum gap.
var normalized_gap: float = INITIAL_GAP
var _run_finished: bool = false


func _ready() -> void:
	reset_run()


func reset_run() -> void:
	normalized_gap = INITIAL_GAP
	_run_finished = false
	distance_changed.emit(normalized_gap)


func report_hit(severity: int) -> void:
	if _run_finished or severity < 1:
		return

	if severity >= 2:
		_run_finished = true
		hard_crash.emit()
		return

	normalized_gap = maxf(normalized_gap - LIGHT_HIT_GAP_LOSS, 0.0)
	distance_changed.emit(normalized_gap)
	if is_zero_approx(normalized_gap):
		_run_finished = true
		caught.emit()


func report_clean_time(seconds: float) -> void:
	if _run_finished or not is_finite(seconds) or seconds <= 0.0:
		return

	var recovered_gap := minf(seconds * CLEAN_RECOVERY_PER_SECOND, 1.0)
	var next_gap := minf(normalized_gap + recovered_gap, 1.0)
	if not is_equal_approx(next_gap, normalized_gap):
		normalized_gap = next_gap
		distance_changed.emit(normalized_gap)
