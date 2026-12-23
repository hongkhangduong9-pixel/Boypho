class_name MotorcycleVisual
extends Node3D
const Models := preload("res://assets/models/models.gd")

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
@onready var _body_main: MeshInstance3D = $Chassis/BodyMain
@onready var _body_wing: MeshInstance3D = $Chassis/BodyWing
@onready var _tail_fairing: MeshInstance3D = $Chassis/TailFairing
@onready var _helmet: MeshInstance3D = $Rider/Helmet
@onready var _helmet_stripe: MeshInstance3D = $Rider/HelmetStripe
@onready var _visor: MeshInstance3D = $Rider/Visor

var _taillight_material: StandardMaterial3D = null


func _use_model() -> void:
	var m := Models.spawn(self, "bike")
	if m == null:
		return
	var beam := _headlight_beam
	var beam_t := global_transform.affine_inverse() * beam.global_transform
	beam.get_parent().remove_child(beam)
	for id in ["Chassis", "FrontForkAssembly", "Rider"]:
		var old := get_node(id)
		remove_child(old)
		old.free()
		var part := m.find_child(id, true, false) as Node3D
		part.owner = null
		part.reparent(self, true)
	m.free()
	_front_fork = get_node("FrontForkAssembly") as Node3D
	_front_wheel = get_node("FrontForkAssembly/FrontWheel") as Node3D
	_rear_wheel = get_node("Chassis/RearWheel") as Node3D
	_front_fork.add_child(beam)
	beam.global_transform = global_transform * beam_t
	_taillight_mesh = get_node("Chassis/Taillight") as MeshInstance3D
	_body_main = get_node("Chassis/BodyMain") as MeshInstance3D
	_body_wing = get_node("Chassis/BodyWing") as MeshInstance3D
	_tail_fairing = get_node("Chassis/TailFairing") as MeshInstance3D
	_helmet = get_node("Rider/Helmet") as MeshInstance3D
	_helmet_stripe = get_node("Rider/HelmetStripe") as MeshInstance3D
	_visor = get_node("Rider/Visor") as MeshInstance3D
	# Sọc và kính đi theo nón khi nón văng ra.
	_helmet_stripe.reparent(_helmet, true)
	_visor.reparent(_helmet, true)


func _ready() -> void:
	_use_model()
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


func set_cosmetic_ids(vehicle_id: StringName, helmet_id: StringName) -> void:
	var body_color := Color(0.91, 0.24, 0.18, 1.0)
	match vehicle_id:
		&"street_neon":
			body_color = Color(0.04, 0.72, 0.84, 1.0)
		&"turbo_red":
			body_color = Color(0.98, 0.18, 0.07, 1.0)
	_set_mesh_color(_body_main, body_color)
	_set_mesh_color(_body_wing, body_color.lightened(0.08))
	_set_mesh_color(_tail_fairing, body_color.darkened(0.08))

	var helmet_color := Color(0.95, 0.76, 0.18, 1.0)
	var visor_color := Color(0.08, 0.11, 0.16, 1.0)
	match helmet_id:
		&"visor_cyan":
			visor_color = Color(0.04, 0.75, 0.92, 1.0)
		&"rider_pro":
			helmet_color = Color(0.13, 0.18, 0.24, 1.0)
			visor_color = Color(0.18, 0.32, 0.43, 1.0)
	_set_mesh_color(_helmet, helmet_color)
	_set_mesh_color(_helmet_stripe, helmet_color.lightened(0.2))
	_set_mesh_color(_visor, visor_color)


func _set_mesh_color(mesh_instance: MeshInstance3D, color: Color) -> void:
	if mesh_instance == null:
		return
	var material: Material = mesh_instance.get_active_material(0)
	if not material is StandardMaterial3D:
		return
	var color_material := (material as StandardMaterial3D).duplicate() as StandardMaterial3D
	color_material.albedo_color = color
	mesh_instance.set_surface_override_material(0, color_material)
