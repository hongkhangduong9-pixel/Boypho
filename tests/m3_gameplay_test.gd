extends SceneTree

## Headless M3 checks for pursuit outcomes and run-score rules.
## Run with: godot --headless --path . --script res://tests/m3_gameplay_test.gd

const PURSUIT_SCENE := preload("res://gameplay/pursuit_controller.tscn")
const SCORE_SCRIPT := preload("res://gameplay/run_score.gd")
const TEST_RECORD_PATH := "user://m3-gameplay-test-records.cfg"

var _checks := 0
var _failures := 0
var _caught_events := 0
var _hard_crash_events := 0
var _distance_events := 0
var _last_gap: float = -1.0
var _score_events := 0
var _last_score: int = -1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M3 pursuit and score test")
	_test_pursuit()
	_test_score()
	if _failures == 0:
		print("M3 GAMEPLAY TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M3 GAMEPLAY TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)


func _test_pursuit() -> void:
	print("-- Pursuit gap and crash outcomes")
	var pursuit := PURSUIT_SCENE.instantiate()
	pursuit.connect("distance_changed", Callable(self, "_on_distance_changed"))
	pursuit.connect("caught", Callable(self, "_on_caught"))
	pursuit.connect("hard_crash", Callable(self, "_on_hard_crash"))
	root.add_child(pursuit)

	_check(pursuit.has_method("reset_run"), "PursuitController có reset_run")
	_check(pursuit.has_method("report_hit"), "PursuitController có report_hit")
	_check(pursuit.has_method("report_clean_time"), "PursuitController có report_clean_time")
	_check(
		is_equal_approx(float(pursuit.get("normalized_gap")), 0.78),
		"run bắt đầu với khoảng cách CSGT chuẩn hóa"
	)
	_check(_distance_events >= 1, "phát khoảng cách ban đầu cho HUD")

	pursuit.call("report_clean_time", 5.0)
	_check(
		is_equal_approx(float(pursuit.get("normalized_gap")), 0.98),
		"chạy sạch tăng khoảng cách CSGT"
	)
	pursuit.call("report_clean_time", -1.0)
	_check(
		is_equal_approx(float(pursuit.get("normalized_gap")), 0.98),
		"thời gian sạch không hợp lệ không đổi trạng thái"
	)
	pursuit.call("report_hit", 1)
	_check(
		is_equal_approx(float(pursuit.get("normalized_gap")), 0.76),
		"va nhẹ làm CSGT áp sát"
	)

	pursuit.call("reset_run")
	for _hit_index in range(4):
		pursuit.call("report_hit", 1)
	_check(_caught_events == 1, "gap về 0 phát caught đúng một lần")
	pursuit.call("report_hit", 1)
	_check(_caught_events == 1, "va chạm sau khi bị bắt không phát caught lặp")

	pursuit.call("reset_run")
	pursuit.call("report_hit", 2)
	_check(_hard_crash_events == 1, "va nặng phát hard_crash")
	pursuit.call("report_hit", 1)
	_check(_hard_crash_events == 1, "trạng thái crash kết thúc lượt")
	_check(_last_gap > 0.0, "crash không giả lập bị CSGT bắt kịp")

	root.remove_child(pursuit)
	pursuit.free()


func _test_score() -> void:
	print("-- Distance, coins, near-miss combo and flight score")
	_remove_test_record()
	var score := SCORE_SCRIPT.new() as Node
	score.set("record_path", TEST_RECORD_PATH)
	score.connect("score_changed", Callable(self, "_on_score_changed"))
	root.add_child(score)

	_check(score.has_method("start_run"), "RunScore có start_run")
	_check(score.has_method("add_distance"), "RunScore có add_distance")
	_check(score.has_method("add_coins"), "RunScore có add_coins")
	_check(score.has_method("add_near_miss"), "RunScore có add_near_miss")
	_check(score.has_method("add_flight_distance"), "RunScore có add_flight_distance")
	_check(score.has_method("finish_run"), "RunScore có finish_run")

	score.call("start_run")
	score.call("add_distance", 10.5)
	score.call("add_coins", 2)
	score.call("add_near_miss", 20)
	score.call("add_near_miss", 20)
	score.call("add_flight_distance", 5.3)
	_check(int(score.get("score")) == 260, "điểm cộng quãng đường, coin, combo và bay")
	_check(int(score.get("near_miss_combo")) == 2, "né sát liên tiếp tăng combo")

	score.call("add_distance", 180.0)
	_check(int(score.get("near_miss_combo")) == 1, "combo giảm sau 180 m sạch")
	score.call("add_near_miss", 20)
	_check(int(score.get("score")) == 465, "combo giảm còn tăng điểm x1.25")
	_check(_score_events > 0 and _last_score == 465, "score_changed gửi điểm hiện tại")

	var final_score := int(score.call("finish_run"))
	score.call("add_coins", 10)
	_check(final_score == 465, "finish_run trả điểm cuối")
	_check(int(score.get("score")) == final_score, "điểm khóa sau khi kết thúc lượt")
	_check(int(score.get("record")) == final_score, "kỷ lục mới được lưu sau khi kết thúc")
	root.remove_child(score)
	score.free()

	var next_run := SCORE_SCRIPT.new() as Node
	next_run.set("record_path", TEST_RECORD_PATH)
	root.add_child(next_run)
	_check(int(next_run.get("record")) == final_score, "kỷ lục còn sau khi tạo RunScore mới")
	next_run.call("start_run")
	_check(int(next_run.get("score")) == 0, "start_run reset dữ liệu lượt")
	_check(int(next_run.get("near_miss_combo")) == 0, "start_run reset combo")
	next_run.call("add_distance", 10.0)
	next_run.call("finish_run")
	_check(int(next_run.get("record")) == final_score, "điểm thấp hơn không ghi đè kỷ lục")
	next_run.call("start_run")
	next_run.call("add_distance", 500.0)
	next_run.call("finish_run")
	_check(int(next_run.get("record")) == 500, "kỷ lục tăng khi đạt điểm cao hơn")
	root.remove_child(next_run)
	next_run.free()
	_remove_test_record()


func _remove_test_record() -> void:
	var absolute_path := ProjectSettings.globalize_path(TEST_RECORD_PATH)
	if FileAccess.file_exists(TEST_RECORD_PATH):
		DirAccess.remove_absolute(absolute_path)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _on_distance_changed(normalized_gap: float) -> void:
	_distance_events += 1
	_last_gap = normalized_gap


func _on_caught() -> void:
	_caught_events += 1


func _on_hard_crash() -> void:
	_hard_crash_events += 1


func _on_score_changed(score: int) -> void:
	_score_events += 1
	_last_score = score
