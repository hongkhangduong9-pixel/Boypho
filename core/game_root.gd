extends Node3D

const MAIN_MENU_SCENE := preload("res://ui/main_menu.tscn")
const GARAGE_SCENE := preload("res://ui/garage.tscn")
const SETTINGS_SCENE := preload("res://ui/settings.tscn")
const RECORDS_SCENE := preload("res://ui/records.tscn")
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
@onready var _police_visual: PoliceChaseVisual = $PoliceChaseVisual

const StuntSystem := preload("res://gameplay/stunt_system.gd")

var _stunts: Node3D
var _juice: Node3D
const POLICE_SIDE_M := 1.05
var _police_history: Array = []
var _police_x := 0.0
var _police_kmh := 50.0
var _death_reason := ""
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
var _meta_layer: CanvasLayer
var _main_menu: MainMenu
var _garage: Garage
var _settings: Settings
var _records: Records
var _profile: Node
var _steer_sensitivity: float = 1.0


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
	_pursuit.distance_changed.connect(_on_pursuit_distance_changed)
	_pursuit.caught.connect(_on_caught)
	_pursuit.hard_crash.connect(_on_hard_crash)
	_score.score_changed.connect(_hud.set_score)
	_truck_buffs.ride_progress_changed.connect(_hud.set_ride_progress)
	_truck_buffs.buff_changed.connect(_hud.set_buff)
	_truck_buffs.buff_changed.connect(_on_buff_state_changed)
	_truck_buffs.flight_started.connect(_on_truck_flight_started)
	_truck_buffs.flight_finished.connect(_on_truck_flight_finished)
	_profile = get_node_or_null("/root/PlayerProfile")
	if _profile != null and _profile.has_signal("profile_changed"):
		_profile.connect("profile_changed", Callable(self, "_on_profile_changed"))

	_stunts = StuntSystem.new()
	_stunts.process_mode = Node.PROCESS_MODE_PAUSABLE
	_stunts.player = _player
	_stunts.world = _world
	_stunts.score = _score
	_stunts.death_finished.connect(_show_result)
	add_child(_stunts)
	_juice = preload("res://gameplay/juice.gd").new()
	_juice.process_mode = Node.PROCESS_MODE_PAUSABLE
	_juice.player = _player
	_juice.stunts = _stunts
	_juice.police = _police_visual
	add_child(_juice)
	_world.near_miss.connect(_juice.near_miss)
	_pursuit.distance_changed.connect(func(g: float) -> void: _juice.gap = g)
	_stunts.launched.connect(_juice.launched)
	_stunts.landed.connect(_juice.landed)
	_stunts.bounced.connect(_juice.bounced)
	var road: StandardMaterial3D = _world._materials["asphalt"]  # đường ướt bóng
	road.roughness = 0.16
	road.metallic = 0.45
	_build_pause_overlay()
	_build_meta_ui()
	_world.enable_hazards(true)
	_world.enable_coins(false)
	_world.set_magnet_active(false)
	_truck_visual.visible = false
	_police_visual.visible = false
	_truck_buffs.reset_run()
	_pursuit.reset_run()
	_score.start_run()
	_last_distance_m = 0.0
	_on_player_state_changed(_player.speed_kmh, _player.distance_m)
	_hud.set_pursuit_distance(_pursuit.normalized_gap)
	_controls.set_speed(_player.speed_kmh)
	_apply_profile_settings()
	_refresh_meta_ui()
	_enter_meta_menu()
	for ui: Node in [_meta_layer, _hud, _pause_layer]:
		_juice.sfx.hook_buttons(ui)


func _physics_process(delta: float) -> void:
	if _is_paused or _run_finished:
		return

	_world.advance_world(delta, _player.speed_kmh)
	if _player.speed_kmh > 0.0:
		_pursuit.report_clean_time(delta)
	_elapsed_game_time_s += delta
	_truck_buffs.tick(delta)
	_stunts.tick(delta, _truck_visual.visible)
	_update_police_visual(delta)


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
	_steering_input = clampf(value * _steer_sensitivity, -1.0, 1.0)
	_player.set_steering(_steering_input)


func _on_coin_collected(amount: int) -> void:
	_score.add_coins(amount)
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if profile != null and profile.has_method("add_coins"):
		profile.call("add_coins", amount)


func _on_buff_state_changed(buff_id: StringName, remaining_s: float) -> void:
	_world.set_magnet_active(buff_id == &"magnet" and remaining_s > 0.0)


func _on_pursuit_distance_changed(normalized_gap: float) -> void:
	_hud.set_pursuit_distance(normalized_gap)
	_police_visual.set_chase_intensity(1.0 - clampf(normalized_gap, 0.0, 1.0))


func _update_police_visual(delta: float) -> void:
	# CSGT phản ứng trễ 0,45 s cả khi đổi hướng lẫn đổi tốc độ.
	_police_history.append([_elapsed_game_time_s, _player.global_position.x, _player.speed_kmh])
	while _police_history.size() > 1 and _police_history[0][0] < _elapsed_game_time_s - 0.45:
		_police_history.pop_front()
	var past: Array = _police_history[0]
	_police_x = lerpf(_police_x, past[1], 1.0 - exp(-4.0 * delta))
	_police_kmh = lerpf(_police_kmh, past[2], 1.0 - exp(-2.0 * delta))
	var lag := clampf((_player.speed_kmh - _police_kmh) * 0.03, -0.4, 1.0)
	# Chạy lệch phải một chút để không che mất xe (skin) của người chơi.
	_police_visual.global_position = Vector3(_police_x + POLICE_SIDE_M, 0.0, lerpf(1.9, 3.2, _pursuit.normalized_gap) + lag)
	_police_visual.rotation.z = clampf((_police_x - past[1]) * 0.15, -0.4, 0.4)
	_police_visual.set_siren_active(true)
	_police_visual.spin_wheels(_player.speed_kmh / 3.6 * delta)


func _on_near_miss(points: int) -> void:
	_score.add_near_miss(points)


func _on_obstacle_hit(severity: int) -> void:
	if _stunts.airborne or _truck_riding or _truck_flying:
		return
	_vibrate_if_enabled(70 if severity < 2 else 150)
	if _juice.block.use_life():
		_world.clear_hazards.call_deferred(-4.0, 4.0)
		return
	if _truck_buffs.try_block_hit():
		return
	if severity < 2:
		_juice.hit()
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
	_police_visual.visible = true
	_truck_buffs.reset_run()
	_death_reason = reason
	_stunts.start_death()
	_juice.start_death()


func _show_result() -> void:
	_juice.sfx.play("over")
	var final_score: int = _score.finish_run()
	if _profile != null and _profile.has_method("add_coins"):
		_profile.call("add_coins", final_score / 100)
	_hud.show_game_over(final_score, int(_score.record), _death_reason)
	_refresh_meta_ui()


func _restart_run() -> void:
	if get_tree().paused:
		get_tree().paused = false
	_is_paused = false
	_run_finished = false
	_pause_layer.visible = false
	_meta_layer.visible = false
	_hud.visible = true
	_controls.visible = true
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
	_police_visual.visible = true
	_truck_buffs.reset_run()
	_stunts.reset()
	_juice.reset()
	_police_history.clear()
	_police_x = 0.0
	_police_kmh = 50.0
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
	_enter_meta_menu()


func _build_meta_ui() -> void:
	_meta_layer = CanvasLayer.new()
	_meta_layer.name = "MetaUI"
	_meta_layer.layer = 40
	_meta_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_meta_layer)

	_main_menu = MAIN_MENU_SCENE.instantiate() as MainMenu
	_garage = GARAGE_SCENE.instantiate() as Garage
	_settings = SETTINGS_SCENE.instantiate() as Settings
	_records = RECORDS_SCENE.instantiate() as Records
	_meta_layer.add_child(_main_menu)
	_meta_layer.add_child(_garage)
	_meta_layer.add_child(_settings)
	_meta_layer.add_child(_records)

	_main_menu.play_requested.connect(_start_run_from_menu)
	_main_menu.garage_requested.connect(_open_garage)
	_main_menu.settings_requested.connect(_open_settings)
	_main_menu.records_requested.connect(_open_records)
	_garage.back_requested.connect(_open_main_menu)
	_garage.purchase_requested.connect(_on_purchase_requested)
	_garage.select_requested.connect(_on_select_requested)
	_settings.back_requested.connect(_open_main_menu)
	_settings.setting_changed.connect(_on_setting_changed)
	_records.back_requested.connect(_open_main_menu)
	_show_meta_screen(&"hidden")


func _enter_meta_menu() -> void:
	if get_tree().paused == false:
		get_tree().paused = true
	_is_paused = true
	_player.set_steering(0.0)
	_player.set_action_axis(0.0)
	_controls.set_controls_enabled(false)
	_controls.visible = false
	_hud.visible = false
	_pause_layer.visible = false
	_truck_visual.visible = false
	_police_visual.visible = false
	_refresh_meta_ui()
	_show_meta_screen(&"main")


func _start_run_from_menu() -> void:
	_show_meta_screen(&"hidden")
	_restart_run()


func _show_meta_screen(screen: StringName) -> void:
	_meta_layer.visible = screen != &"hidden"
	_main_menu.visible = screen == &"main"
	_garage.visible = screen == &"garage"
	_settings.visible = screen == &"settings"
	_records.visible = screen == &"records"


func _open_main_menu() -> void:
	_refresh_meta_ui()
	_show_meta_screen(&"main")


func _open_garage() -> void:
	_refresh_meta_ui()
	_show_meta_screen(&"garage")


func _open_settings() -> void:
	_refresh_meta_ui()
	_show_meta_screen(&"settings")


func _open_records() -> void:
	_refresh_meta_ui()
	_show_meta_screen(&"records")


func _refresh_meta_ui() -> void:
	if _main_menu == null:
		return
	var snapshot: Dictionary = {}
	if _profile != null and _profile.has_method("get_profile_snapshot"):
		snapshot = _profile.call("get_profile_snapshot") as Dictionary
	_main_menu.apply_profile_snapshot(snapshot)
	_main_menu.set_high_score(int(_score.record))
	_garage.set_profile_snapshot(snapshot)
	_settings.apply_profile_snapshot(snapshot)
	_records.set_wallet_balance(int(snapshot.get("wallet", 0)))
	_records.set_high_score(int(_score.record))
	_apply_selected_cosmetics(snapshot)


func _on_profile_changed(snapshot: Dictionary) -> void:
	_main_menu.apply_profile_snapshot(snapshot)
	_garage.set_profile_snapshot(snapshot)
	_settings.apply_profile_snapshot(snapshot)
	_records.set_wallet_balance(int(snapshot.get("wallet", 0)))
	_records.set_high_score(int(_score.record))
	_apply_selected_cosmetics(snapshot)
	_apply_profile_settings()


func _apply_selected_cosmetics(snapshot: Dictionary) -> void:
	var raw_selected: Variant = snapshot.get("selected", {})
	if not raw_selected is Dictionary:
		return
	var selected: Dictionary = raw_selected
	var vehicle_id: StringName = StringName(selected.get(&"vehicle", &"starter_bike"))
	var helmet_id: StringName = StringName(selected.get(&"helmet", &"yellow_helmet"))
	_player.set_cosmetic_ids(vehicle_id, helmet_id)


func _on_purchase_requested(category: StringName, item_id: StringName, price: int) -> void:
	if _profile != null and _profile.has_method("purchase_item"):
		_profile.call("purchase_item", category, item_id, price)
	_refresh_meta_ui()


func _on_select_requested(category: StringName, item_id: StringName) -> void:
	if _profile != null and _profile.has_method("select_item"):
		_profile.call("select_item", category, item_id)
	_refresh_meta_ui()


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if _profile != null and _profile.has_method("set_setting"):
		_profile.call("set_setting", key, value)
	_apply_runtime_setting(key, value)


func _vibrate_if_enabled(duration_ms: int) -> void:
	if not OS.has_feature("mobile") or _profile == null or not _profile.has_method("get_setting"):
		return
	if bool(_profile.call("get_setting", &"vibration_enabled", true)):
		Input.vibrate_handheld(duration_ms)


func _apply_profile_settings() -> void:
	if _profile == null or not _profile.has_method("get_profile_snapshot"):
		return
	var snapshot: Dictionary = _profile.call("get_profile_snapshot") as Dictionary
	var settings: Variant = snapshot.get("settings", {})
	if settings is Dictionary:
		for key: Variant in settings:
			_apply_runtime_setting(StringName(key), settings[key])


func _apply_runtime_setting(key: StringName, value: Variant) -> void:
	match key:
		&"sound_enabled":
			var master_bus: int = AudioServer.get_bus_index("Master")
			if master_bus >= 0:
				AudioServer.set_bus_mute(master_bus, not bool(value))
		&"steer_sensitivity":
			_steer_sensitivity = clampf(float(value), 0.5, 1.5)
		&"high_graphics":
			get_viewport().scaling_3d_scale = 1.0 if bool(value) else 0.75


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
