extends Node3D

const MAIN_MENU_PATH := "res://ui/main_menu.tscn"
const TRUCK_FIRST_SPAWN_DISTANCE_M: float = 120.0
const TRUCK_SPAWN_INTERVAL_M: float = 450.0
const TRUCK_PREVIEW_DISTANCE_M: float = 240.0
const TRUCK_STEER_TOLERANCE: float = 0.28
const TRUCK_LANE_TOLERANCE_M: float = 0.75
const TRUCK_FLIGHT_DURATION_S: float = 1.2
const TRUCK_FLIGHT_DISTANCE_M: float = 37.0

@onready var _player: PlayerController = $PlayerController
@onready var _world: WorldManager = $WorldManager
@onready var _controls: DriveControls = $DriveControls
@onready var _pursuit: PursuitController = $PursuitController
@onready var _score: RunScore = $RunScore
@onready var _hud: HUD = $HUD
@onready var _truck_buffs: TruckBuffController = $TruckBuffController
@onready var _truck_visual: TruckVisual = $TruckVisual

var _is_paused: bool = false
var _run_finished: bool = false
var _last_distance_m: float = 0.0
var _steering_input: float = 0.0
var _truck_spawn_distance_m: float = TRUCK_FIRST_SPAWN_DISTANCE_M
var _truck_riding: bool = false
var _truck_flying: bool = false
var _truck_flight_elapsed_s: float = 0.0
var _elapsed_game_time_s: float = 0.0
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
	_controls.steer_changed.connect(_on_steering_changed)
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
	_truck_buffs.ride_progress_changed.connect(_hud.set_ride_progress)
	_truck_buffs.buff_changed.connect(_hud.set_buff)
	_truck_buffs.buff_changed.connect(_on_buff_state_changed)
	_truck_buffs.flight_started.connect(_on_truck_flight_started)
	_truck_buffs.flight_finished.connect(_on_truck_flight_finished)

	_build_pause_overlay()
	_world.enable_hazards(true)
	_world.enable_coins(true)
	_world.set_magnet_active(false)
	_truck_visual.visible = false
	_truck_buffs.reset_run()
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
	_elapsed_game_time_s += delta
	_truck_buffs.tick(delta)
	_update_truck_encounter(delta)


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


func _on_steering_changed(value: float) -> void:
	_steering_input = clampf(value, -1.0, 1.0)


func _on_coin_collected(amount: int) -> void:
	_score.add_coins(amount)
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if profile != null and profile.has_method("add_coins"):
		profile.call("add_coins", amount)


func _on_buff_state_changed(buff_id: StringName, remaining_s: float) -> void:
	_world.set_magnet_active(buff_id == &"magnet" and remaining_s > 0.0)


func _on_near_miss(points: int) -> void:
	_score.add_near_miss(points)


func _on_obstacle_hit(severity: int) -> void:
	if _truck_buffs.try_block_hit():
		return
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
	_truck_riding = false
	_truck_flying = false
	_truck_visual.visible = false
	_truck_buffs.reset_run()
	var final_score: int = _score.finish_run()
	var record: int = int(_score.record)
	_hud.show_game_over(final_score, record, reason)


func _restart_run() -> void:
	if get_tree().paused:
		get_tree().paused = false
	_is_paused = false
	_run_finished = false
	_pause_layer.visible = false
	_controls.set_controls_enabled(true)
	_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_player.global_position.y = 0.0
	_last_distance_m = 0.0
	_steering_input = 0.0
	_truck_spawn_distance_m = TRUCK_FIRST_SPAWN_DISTANCE_M
	_truck_riding = false
	_truck_flying = false
	_truck_flight_elapsed_s = 0.0
	_elapsed_game_time_s = 0.0
	_truck_visual.visible = false
	_truck_buffs.reset_run()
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


func _update_truck_encounter(delta: float) -> void:
	if _truck_flying:
		_truck_flight_elapsed_s += delta
		var flight_progress: float = clampf(_truck_flight_elapsed_s / TRUCK_FLIGHT_DURATION_S, 0.0, 1.0)
		_player.global_position.y = 1.2 + 3.0 * 4.0 * flight_progress * (1.0 - flight_progress)
		if flight_progress >= 1.0:
			_player.global_position.y = 0.0
			_truck_flying = false
			_truck_buffs.end_truck_ride(TRUCK_FLIGHT_DISTANCE_M)
			_despawn_truck()
		return

	if _truck_riding:
		var aligned: bool = absf(_steering_input) <= TRUCK_STEER_TOLERANCE
		aligned = aligned and absf(_player.global_position.x - _truck_visual.position.x) <= TRUCK_LANE_TOLERANCE_M
		_truck_buffs.update_truck_ride(delta, aligned)
		if not aligned:
			_player.global_position.y = 0.0
			_truck_riding = false
			_despawn_truck()
		return

	if not _truck_visual.visible:
		if _player.distance_m >= _truck_spawn_distance_m:
			_truck_visual.position = Vector3(0.0, 0.0, -TRUCK_PREVIEW_DISTANCE_M)
			_truck_visual.visible = true
			_truck_visual.set_beacon_active(false)
		return

	var travel_distance_m: float = _player.speed_kmh / 3.6 * delta
	_truck_visual.position.z += travel_distance_m
	_truck_visual.spin_wheels(travel_distance_m)
	_truck_visual.set_ramp_pulse(_elapsed_game_time_s)

	var approach_marker: Marker3D = _truck_visual.get_node("Markers/ApproachMarker") as Marker3D
	var deck_start_marker: Marker3D = _truck_visual.get_node("Markers/DeckStartMarker") as Marker3D
	var deck_center_marker: Marker3D = _truck_visual.get_node("Markers/DeckCenterMarker") as Marker3D
	var approach_z: float = _truck_visual.position.z + approach_marker.position.z
	_truck_visual.set_beacon_active(approach_z >= -64.0 and approach_z < 0.0)
	var deck_start_z: float = _truck_visual.position.z + deck_start_marker.position.z
	if deck_start_z >= 0.0 and absf(_player.global_position.x - _truck_visual.position.x) <= TRUCK_LANE_TOLERANCE_M:
		_truck_visual.position.z = -deck_center_marker.position.z
		_player.global_position.y = 1.2
		_truck_riding = true
		_truck_buffs.begin_truck_ride()
		return

	if _truck_visual.position.z >= 24.0:
		_despawn_truck()


func _on_truck_flight_started() -> void:
	_truck_riding = false
	_truck_flying = true
	_truck_flight_elapsed_s = 0.0


func _on_truck_flight_finished(distance_m: float) -> void:
	_score.add_flight_distance(distance_m)


func _despawn_truck() -> void:
	_truck_visual.visible = false
	_truck_riding = false
	_truck_flying = false
	_truck_spawn_distance_m = _player.distance_m + TRUCK_SPAWN_INTERVAL_M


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
