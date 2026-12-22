extends Node3D

const MAIN_MENU_PATH := "res://ui/main_menu.tscn"

@onready var _player: PlayerController = $PlayerController
@onready var _world: WorldManager = $WorldManager
@onready var _controls: DriveControls = $DriveControls
@onready var _pursuit: PursuitController = $PursuitController
@onready var _score: RunScore = $RunScore
@onready var _hud: HUD = $HUD

var _is_paused: bool = false
var _run_finished: bool = false
var _last_distance_m: float = 0.0
var _pause_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_pursuit.process_mode = Node.PROCESS_MODE_PAUSABLE
	_score.process_mode = Node.PROCESS_MODE_PAUSABLE
	_controls.process_mode = Node.PROCESS_MODE_ALWAYS
	_hud.process_mode = Node.PROCESS_MODE_ALWAYS

	_controls.steer_changed.connect(_player.set_steering)
	_controls.action_changed.connect(_player.set_action_axis)
	_controls.pause_requested.connect(_toggle_pause)
	_hud.pause_requested.connect(_toggle_pause)
	_hud.restart_requested.connect(_restart_run)
	_hud.menu_requested.connect(_on_menu_requested)
	_player.state_changed.connect(_on_player_state_changed)
	_world.coin_collected.connect(_on_coin_collected)
	_world.near_miss.connect(_on_near_miss)
	_world.obstacle_hit.connect(_on_obstacle_hit)
	_pursuit.distance_changed.connect(_hud.set_pursuit_distance)
	_pursuit.caught.connect(_on_caught)
	_pursuit.hard_crash.connect(_on_hard_crash)
	_score.score_changed.connect(_hud.set_score)

	_build_pause_overlay()
	_world.enable_hazards(true)
	_pursuit.reset_run()
	_score.start_run()
	_last_distance_m = 0.0
	_on_player_state_changed(_player.speed_kmh, _player.distance_m)
	_hud.set_pursuit_distance(_pursuit.normalized_gap)
	_controls.set_speed(_player.speed_kmh)


func _physics_process(delta: float) -> void:
	if _is_paused or _run_finished:
		return

	_world.advance_world(delta, _player.speed_kmh)
	if _player.speed_kmh > 0.0:
		_pursuit.report_clean_time(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _on_player_state_changed(speed_kmh: float, distance_m: float) -> void:
	_controls.set_speed(speed_kmh)
	_hud.set_speed(speed_kmh)
	_world.set_player_x(_player.global_position.x)
	var distance_delta: float = maxf(distance_m - _last_distance_m, 0.0)
	_last_distance_m = distance_m
	if distance_delta > 0.0:
		_score.add_distance(distance_delta)


func _on_coin_collected(amount: int) -> void:
	_score.add_coins(amount)


func _on_near_miss(points: int) -> void:
	_score.add_near_miss(points)


func _on_obstacle_hit(severity: int) -> void:
	_pursuit.report_hit(severity)


func _on_caught() -> void:
	_finish_run("CSGT BẮT KỊP!")


func _on_hard_crash() -> void:
	_finish_run("VA CHẠM MẠNH!")


func _finish_run(reason: String) -> void:
	if _run_finished:
		return

	_run_finished = true
	if get_tree().paused:
		get_tree().paused = false
	_is_paused = false
	_pause_layer.visible = false
	_player.set_steering(0.0)
	_player.set_action_axis(0.0)
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_controls.set_controls_enabled(false)
	var final_score: int = _score.finish_run()
	var record: int = final_score
	if _score.has_method("save_record_if_best"):
		record = int(_score.call("save_record_if_best", final_score))
	elif _score.has_method("get_record"):
		record = maxi(final_score, int(_score.call("get_record")))
	_hud.show_game_over(final_score, record, reason)


func _restart_run() -> void:
	if get_tree().paused:
		get_tree().paused = false
	_is_paused = false
	_run_finished = false
	_pause_layer.visible = false
	_controls.set_controls_enabled(true)
	_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_last_distance_m = 0.0
	_player.reset_run()
	_world.reset_world()
	_pursuit.reset_run()
	_score.start_run()
	_hud.reset_hud()
	_hud.set_pursuit_distance(_pursuit.normalized_gap)


func _toggle_pause() -> void:
	if _run_finished:
		return
	if _is_paused:
		_resume_run()
		return

	_is_paused = true
	_player.set_steering(0.0)
	_player.set_action_axis(0.0)
	_controls.set_controls_enabled(false)
	_pause_layer.visible = true
	get_tree().paused = true


func _resume_run() -> void:
	get_tree().paused = false
	_is_paused = false
	_pause_layer.visible = false
	_controls.set_controls_enabled(true)


func _on_menu_requested() -> void:
	if ResourceLoader.exists(MAIN_MENU_PATH):
		get_tree().paused = false
		get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _build_pause_overlay() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseOverlay"
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.008, 0.018, 0.035, 0.78)
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.name = "PausePanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -190.0
	panel.offset_top = -112.0
	panel.offset_right = 190.0
	panel.offset_bottom = 112.0
	backdrop.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	panel.add_child(column)

	var title := Label.new()
	title.text = "TẠM DỪNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	column.add_child(title)

	var resume_button := Button.new()
	resume_button.text = "TIẾP TỤC"
	resume_button.custom_minimum_size = Vector2(260.0, 62.0)
	resume_button.pressed.connect(_resume_run)
	column.add_child(resume_button)

	_pause_layer.visible = false
