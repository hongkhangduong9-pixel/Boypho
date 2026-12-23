class_name PlayerController
extends CharacterBody3D

signal state_changed(speed_kmh: float, distance_m: float)

const TUNING = preload("res://config/game_tuning.gd")
const MOTORCYCLE_SCENE_PATH := "res://assets/motorcycle/motorcycle.tscn"

@export var motorcycle_scene: PackedScene

var airborne := false
var stunt_zoom := 0.0
var speed_kmh: float = TUNING.START_SPEED_KMH
var distance_m: float = 0.0

var _steering_input: float = 0.0
var _action_axis: float = 0.0
var _steering: float = 0.0
var _lateral_speed_mps: float = 0.0
var _steer_fov_kick: float = 0.0
var _elapsed_time: float = 0.0
var _spawn_position: Vector3 = Vector3.ZERO
var _camera_position_ready: bool = false
var _motorcycle_visual: Node3D = null

@onready var _visual_pivot: Node3D = $VisualPivot
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_spawn_position = global_position
	_add_motorcycle_visual()
	reset_run()


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return

	_elapsed_time += delta
	var previous_distance_m := distance_m
	_update_speed(delta)
	_update_steering(delta)
	_update_player_motion(delta)
	_update_visual_tilt(delta)
	_update_motorcycle_visual(distance_m - previous_distance_m)
	_update_camera(delta)
	state_changed.emit(speed_kmh, distance_m)


func set_steering(value: float) -> void:
	_steering_input = clampf(value, -1.0, 1.0)


func set_action_axis(value: float) -> void:
	_action_axis = clampf(value, -1.0, 1.0)


func set_cosmetic_ids(vehicle_id: StringName, helmet_id: StringName) -> void:
	if _motorcycle_visual != null and _motorcycle_visual.has_method("set_cosmetic_ids"):
		_motorcycle_visual.call("set_cosmetic_ids", vehicle_id, helmet_id)


func reset_run() -> void:
	global_position = _spawn_position
	velocity = Vector3.ZERO
	speed_kmh = TUNING.START_SPEED_KMH
	distance_m = 0.0
	_steering_input = 0.0
	_action_axis = 0.0
	_steering = 0.0
	_lateral_speed_mps = 0.0
	_steer_fov_kick = 0.0
	_elapsed_time = 0.0
	_visual_pivot.rotation = Vector3.ZERO
	_camera_position_ready = false
	_update_motorcycle_visual(0.0)
	state_changed.emit(speed_kmh, distance_m)


func _update_speed(delta: float) -> void:
	var brake_amount := maxf(-_action_axis, 0.0)
	var wheelie_amount := maxf(_action_axis, 0.0)

	if brake_amount > 0.0:
		speed_kmh = move_toward(
			speed_kmh,
			0.0,
			TUNING.BRAKE_DECELERATION_KMH_PER_SECOND * brake_amount * delta
		)
	elif speed_kmh < TUNING.START_SPEED_KMH:
		speed_kmh = move_toward(
			speed_kmh,
			TUNING.START_SPEED_KMH,
			TUNING.RECOVERY_ACCELERATION_KMH_PER_SECOND * delta
		)
	elif wheelie_amount > 0.0:
		speed_kmh += TUNING.WHEELIE_ACCELERATION_KMH_PER_SECOND * wheelie_amount * delta
	else:
		speed_kmh = move_toward(
			speed_kmh,
			TUNING.START_SPEED_KMH,
			TUNING.COAST_DECELERATION_KMH_PER_SECOND * delta
		)

	speed_kmh = clampf(speed_kmh, 0.0, TUNING.MAX_SPEED_KMH)
	distance_m += speed_kmh / 3.6 * delta


func _update_steering(delta: float) -> void:
	var previous_steering := _steering
	var speed_difficulty := lerpf(
		1.0,
		TUNING.STEERING_RESPONSE_AT_MAX_SPEED_MULTIPLIER,
		_get_speed_ratio()
	)
	var wheelie_amount := maxf(_action_axis, 0.0)
	var wheelie_response := lerpf(1.0, TUNING.WHEELIE_STEERING_MULTIPLIER, wheelie_amount)
	_steering = move_toward(
		_steering,
		_steering_input,
		TUNING.STEERING_RESPONSE * speed_difficulty * wheelie_response * delta
	)
	var steering_snap := absf(_steering - previous_steering)
	_steer_fov_kick = minf(
		_steer_fov_kick + steering_snap * TUNING.CAMERA_STEER_FOV_KICK,
		TUNING.CAMERA_STEER_FOV_KICK
	)
	_steer_fov_kick = move_toward(
		_steer_fov_kick,
		0.0,
		TUNING.CAMERA_STEER_KICK_DECAY_PER_SECOND * delta
	)


func _update_player_motion(delta: float) -> void:
	var brake_amount := maxf(-_action_axis, 0.0)
	var wheelie_amount := maxf(_action_axis, 0.0)
	var steering_multiplier := lerpf(1.0, TUNING.DRIFT_STEERING_MULTIPLIER, brake_amount)
	steering_multiplier = lerpf(
		steering_multiplier,
		TUNING.WHEELIE_STEERING_MULTIPLIER,
		wheelie_amount
	)

	var speed_mps := speed_kmh / 3.6
	var lateral_speed_ratio := lerpf(
		TUNING.MAX_LATERAL_SPEED_RATIO,
		TUNING.MAX_LATERAL_SPEED_RATIO_AT_MAX_SPEED,
		_get_speed_ratio()
	)
	var max_lateral_speed := speed_mps * lateral_speed_ratio
	var target_lateral_speed := _steering * max_lateral_speed * steering_multiplier
	_lateral_speed_mps = move_toward(
		_lateral_speed_mps,
		target_lateral_speed,
		TUNING.LATERAL_ACCELERATION_MPS2 * delta
	)

	velocity = Vector3(_lateral_speed_mps, 0.0, 0.0)
	move_and_slide()

	var max_x := TUNING.ROAD_HALF_WIDTH_M - TUNING.PLAYER_EDGE_MARGIN_M
	var clamped_x := clampf(global_position.x, -max_x, max_x)
	if not is_equal_approx(clamped_x, global_position.x):
		global_position.x = clamped_x
		_lateral_speed_mps = 0.0
		velocity.x = 0.0


func _update_visual_tilt(delta: float) -> void:
	if airborne:
		return
	var brake_amount := maxf(-_action_axis, 0.0)
	var wheelie_amount := maxf(_action_axis, 0.0)
	var lean_multiplier := lerpf(1.0, TUNING.DRIFT_LEAN_MULTIPLIER, brake_amount)
	var lean_angle := deg_to_rad(TUNING.MAX_LEAN_DEGREES) * _steering * lean_multiplier
	var pitch_angle := deg_to_rad(
		TUNING.WHEELIE_PITCH_DEGREES * wheelie_amount - TUNING.BRAKE_PITCH_DEGREES * brake_amount
	)
	var tilt_weight := 1.0 - exp(-TUNING.VISUAL_TILT_RESPONSE * delta)
	_visual_pivot.rotation.x = lerpf(_visual_pivot.rotation.x, pitch_angle, tilt_weight)
	_visual_pivot.rotation.z = lerpf(_visual_pivot.rotation.z, -lean_angle, tilt_weight)
	_visual_pivot.rotation.y = 0.0
	var axle := Vector3(0, 0, 0.66)
	_visual_pivot.position = axle - Basis(Vector3.RIGHT, maxf(_visual_pivot.rotation.x, 0.0)) * axle


func _update_motorcycle_visual(distance_delta_m: float) -> void:
	if _motorcycle_visual == null:
		return

	if _motorcycle_visual.has_method("spin_wheels"):
		_motorcycle_visual.call("spin_wheels", distance_delta_m)
	if _motorcycle_visual.has_method("set_steering_visual"):
		_motorcycle_visual.call("set_steering_visual", _steering)
	if _motorcycle_visual.has_method("set_braking"):
		_motorcycle_visual.call("set_braking", _action_axis < -0.05)


func _update_camera(delta: float) -> void:
	var speed_ratio := _get_speed_ratio()
	var shake_ratio := inverse_lerp(TUNING.CAMERA_FAST_SHAKE_START, 1.0, speed_ratio)
	var shake_offset := Vector3(
		sin(_elapsed_time * TUNING.CAMERA_SHAKE_FREQUENCY_HZ) * TUNING.CAMERA_SHAKE_MAX_M * shake_ratio,
		cos(_elapsed_time * TUNING.CAMERA_SHAKE_FREQUENCY_HZ * 0.73)
		* TUNING.CAMERA_SHAKE_MAX_M * 0.42 * shake_ratio,
		0.0
	)
	var steer_offset := _steering * TUNING.CAMERA_STEER_OFFSET_M
	var camera_back_m := lerpf(
		TUNING.CAMERA_BACK_AT_NORMAL_SPEED_M,
		TUNING.CAMERA_BACK_AT_MAX_SPEED_M,
		speed_ratio
	)
	var camera_look_ahead_m := lerpf(
		TUNING.CAMERA_LOOK_AHEAD_AT_NORMAL_SPEED_M,
		TUNING.CAMERA_LOOK_AHEAD_AT_MAX_SPEED_M,
		speed_ratio
	)
	var desired_camera_position := global_position + Vector3(
		steer_offset,
		lerpf(TUNING.CAMERA_HEIGHT_M, 2.0, stunt_zoom),
		lerpf(camera_back_m, 4.2, stunt_zoom)
	) + shake_offset
	var desired_look_target := global_position + Vector3(
		steer_offset * 0.42,
		TUNING.CAMERA_LOOK_HEIGHT_M,
		-camera_look_ahead_m
	)

	if not _camera_position_ready:
		_camera.global_position = desired_camera_position
		_camera.look_at(desired_look_target, Vector3.UP)
		_camera_position_ready = true
	else:
		var position_weight := 1.0 - exp(-TUNING.CAMERA_POSITION_RESPONSE * delta)
		_camera.global_position = _camera.global_position.lerp(desired_camera_position, position_weight)
		var aim_weight := 1.0 - exp(-TUNING.CAMERA_AIM_RESPONSE * delta)
		var current_look_target := (
			_camera.global_position - _camera.global_basis.z * camera_look_ahead_m
		)
		_camera.look_at(current_look_target.lerp(desired_look_target, aim_weight), Vector3.UP)

	_camera.fov = clampf(
		lerpf(TUNING.CAMERA_FOV_AT_START_SPEED, TUNING.CAMERA_FOV_AT_MAX_SPEED, speed_ratio)
		+ _steer_fov_kick,
		60.0,
		95.0
	)
	_camera.fov = lerpf(_camera.fov, 48.0, stunt_zoom)


func _get_speed_ratio() -> float:
	return clampf(
		inverse_lerp(TUNING.START_SPEED_KMH, TUNING.MAX_SPEED_KMH, speed_kmh),
		0.0,
		1.0
	)


func _add_motorcycle_visual() -> void:
	var selected_scene := motorcycle_scene
	var motorcycle: Node = null
	if selected_scene == null and ResourceLoader.exists(MOTORCYCLE_SCENE_PATH):
		selected_scene = load(MOTORCYCLE_SCENE_PATH) as PackedScene

	if selected_scene != null:
		motorcycle = selected_scene.instantiate()
	if motorcycle is Node3D:
		motorcycle.name = "MotorcycleVisual"
		_motorcycle_visual = motorcycle as Node3D
	else:
		_motorcycle_visual = _create_placeholder_motorcycle()
	_visual_pivot.add_child(_motorcycle_visual)


func _create_placeholder_motorcycle() -> Node3D:
	var bike := Node3D.new()
	bike.name = "MotorcyclePlaceholder"
	var dark_material := _make_material(Color(0.075, 0.09, 0.12))
	var body_material := _make_material(Color(0.92, 0.19, 0.055))
	var trim_material := _make_material(Color(0.95, 0.67, 0.18))
	var tire_material := _make_material(Color(0.018, 0.022, 0.03))
	var lamp_material := _make_material(Color(1.0, 0.83, 0.43), 0.45)

	_add_box(bike, "Frame", Vector3(0.0, 0.66, 0.06), Vector3(0.24, 0.2, 0.84), dark_material)
	_add_box(bike, "FuelTank", Vector3(0.0, 0.88, -0.25), Vector3(0.43, 0.34, 0.47), body_material)
	_add_box(bike, "Seat", Vector3(0.0, 1.0, 0.31), Vector3(0.38, 0.13, 0.48), dark_material)
	_add_box(bike, "FrontFairing", Vector3(0.0, 0.9, -0.66), Vector3(0.46, 0.46, 0.32), body_material)
	_add_box(bike, "Handlebar", Vector3(0.0, 1.12, -0.61), Vector3(0.84, 0.055, 0.08), trim_material)
	_add_box(bike, "Headlamp", Vector3(0.0, 0.91, -0.835), Vector3(0.24, 0.12, 0.035), lamp_material)
	_add_wheel(bike, "RearWheel", Vector3(0.0, 0.32, 0.65), tire_material)
	_add_wheel(bike, "FrontWheel", Vector3(0.0, 0.32, -0.85), tire_material)
	return bike


func _add_box(
	parent: Node3D,
	node_name: String,
	box_position: Vector3,
	box_size: Vector3,
	material: StandardMaterial3D
) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mesh_instance.name = node_name
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = box_position
	parent.add_child(mesh_instance)


func _add_wheel(
	parent: Node3D,
	node_name: String,
	wheel_position: Vector3,
	material: StandardMaterial3D
) -> void:
	var mesh_instance := MeshInstance3D.new()
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.31
	wheel.bottom_radius = 0.31
	wheel.height = 0.16
	mesh_instance.name = node_name
	mesh_instance.mesh = wheel
	mesh_instance.material_override = material
	mesh_instance.position = wheel_position
	mesh_instance.rotation.z = PI * 0.5
	parent.add_child(mesh_instance)


func _make_material(color: Color, emission_energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_energy
	return material
