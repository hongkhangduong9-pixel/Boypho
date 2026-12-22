class_name MotorcycleVisual
extends Node3D

const FRONT_WHEEL_RADIUS_M: float = 0.29
const REAR_WHEEL_RADIUS_M: float = 0.30
const MAX_FORK_STEER_RAD: float = 0.28
const NORMAL_TAILLIGHT_ENERGY: float = 3.2
const BRAKE_TAILLIGHT_ENERGY: float = 7.5

@onready var _front_wheel: Node3D = $FrontForkAssembly/FrontWheel
@onready var _rear_wheel: Node3D = $Chassis/RearWheel
@onready var _front_fork: Node3D = $FrontForkAssembly
@onready var _taillight_mesh: MeshInstance3D = $Chassis/Taillight
@onready var _headlight_beam: MeshInstance3D = $FrontForkAssembly/HeadlightBeam

var _taillight_material: StandardMaterial3D = null


func _ready() -> void:
	if _taillight_mesh != null:
		var mat := _taillight_mesh.get_active_material(0)
		if mat is StandardMaterial3D:
			_taillight_material = mat.duplicate() as StandardMaterial3D
			_taillight_mesh.set_surface_override_material(0, _taillight_material)


func spin_wheels(distance_delta_m: float) -> void:
	if _front_wheel != null:
		_front_wheel.rotate_x(-distance_delta_m / FRONT_WHEEL_RADIUS_M)
	if _rear_wheel != null:
		_rear_wheel.rotate_x(-distance_delta_m / REAR_WHEEL_RADIUS_M)


func set_steering_visual(steer: float) -> void:
	if _front_fork != null:
		_front_fork.rotation.y = clampf(-steer, -1.0, 1.0) * MAX_FORK_STEER_RAD


func set_braking(active: bool) -> void:
	if _taillight_material != null:
		_taillight_material.emission_energy_multiplier = (
			BRAKE_TAILLIGHT_ENERGY if active else NORMAL_TAILLIGHT_ENERGY
		)


func set_headlight_enabled(enabled: bool) -> void:
	if _headlight_beam != null:
		_headlight_beam.visible = enabled
