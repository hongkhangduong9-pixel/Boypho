extends Node3D
## Xe + người lái. 3 skin theo vehicle_id của Gara. Boy phố KHÔNG đội mũ bảo hiểm,
## nên "helmet_id" cũ giờ là màu tóc (giữ nguyên id để không mất đồ đã mua).

const MODEL_DIR := "res://assets/models/riders/%s.glb"
const SKINS := {&"starter_bike": "bike_hacma", &"street_neon": "bike_tiachop", &"turbo_red": "bike_hovang"}
## id không có trong bảng = giữ tóc vàng gốc của model
const HAIR_COLORS := {&"visor_cyan": Color(0.04, 0.75, 0.92, 1.0), &"rider_pro": Color(0.93, 0.95, 1.0, 1.0)}

const FRONT_WHEEL_RADIUS_M: float = 0.29
const REAR_WHEEL_RADIUS_M: float = 0.30
const MAX_FORK_STEER_RAD: float = 0.28
const NORMAL_TAILLIGHT_ENERGY: float = 3.2
const BRAKE_TAILLIGHT_ENERGY: float = 7.5

var skin: StringName = &""

var _wanted_skin: StringName = &"starter_bike"
var _chassis: Node3D
var _front_fork: Node3D
var _front_wheel: Node3D
var _rear_wheel: Node3D
var _taillight_material: StandardMaterial3D
var _headlight_beam: MeshInstance3D
var _hair: MeshInstance3D


func _ready() -> void:
	set_process(false)
	_headlight_beam = get_node_or_null("FrontForkAssembly/HeadlightBeam") as MeshInstance3D
	var beam_xform := Transform3D.IDENTITY
	if _headlight_beam:
		beam_xform = global_transform.affine_inverse() * _headlight_beam.global_transform
		_headlight_beam.get_parent().remove_child(_headlight_beam)
		_headlight_beam.owner = null
	# Bỏ khối giữ chỗ trong motorcycle.tscn.
	for id in ["Chassis", "FrontForkAssembly", "Rider"]:
		var old := get_node_or_null(id)
		if old:
			remove_child(old)
			old.free()
	_chassis = _container("Chassis", Vector3.ZERO)
	_front_fork = _container("FrontForkAssembly", Vector3(0.0, 0.0, -0.55))
	if _headlight_beam:
		_front_fork.add_child(_headlight_beam)
		_headlight_beam.transform = _front_fork.transform.affine_inverse() * beam_xform
	_add_rider()
	_build_bike(_wanted_skin)


func _process(_delta: float) -> void:
	_try_swap()


func _container(node_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	add_child(node)
	return node


func _load_model(id: String) -> Node3D:
	return (load(MODEL_DIR % id) as PackedScene).instantiate() as Node3D


func _add_rider() -> void:
	var model := _load_model("boy")
	var rider := model.find_child("Rider", true, false) as Node3D
	rider.get_parent().remove_child(rider)
	rider.owner = null
	add_child(rider)
	model.free()
	_hair = rider.find_child("Hair", true, false) as MeshInstance3D


# Chassis và FrontForkAssembly giữ nguyên, chỉ thay các mesh bên trong.
func _build_bike(id: StringName) -> void:
	var model := _load_model(SKINS[id])
	for target: Node3D in [_chassis, _front_fork]:
		for old in target.get_children():
			if old != _headlight_beam:
				target.remove_child(old)
				old.free()
		var source := model.find_child(String(target.name), true, false)
		for part in source.get_children():
			source.remove_child(part)
			part.owner = null
			target.add_child(part)
	model.free()
	_front_wheel = _front_fork.get_node("FrontWheel") as Node3D
	_rear_wheel = _chassis.get_node("RearWheel") as Node3D
	var taillight := _chassis.get_node("Taillight") as MeshInstance3D
	_taillight_material = taillight.get_active_material(0).duplicate() as StandardMaterial3D
	_taillight_material.emission_energy_multiplier = NORMAL_TAILLIGHT_ENERGY
	taillight.set_surface_override_material(0, _taillight_material)
	skin = id


# Đang ngã (bánh bị tách khỏi xe) thì đợi lắp lại rồi mới đổi skin.
func _try_swap() -> void:
	if _wanted_skin != skin and _front_wheel.get_parent() == _front_fork and _rear_wheel.get_parent() == _chassis:
		_build_bike(_wanted_skin)
	set_process(_wanted_skin != skin)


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
	_wanted_skin = vehicle_id if SKINS.has(vehicle_id) else &"starter_bike"
	if _front_wheel != null:
		_try_swap()
	_apply_hair(helmet_id)


func _apply_hair(id: StringName) -> void:
	if _hair == null:
		return
	for i in _hair.mesh.get_surface_count():
		var base := _hair.mesh.surface_get_material(i) as StandardMaterial3D
		if base == null or base.resource_name != "hair":  # giữ phần tóc cạo tối màu
			continue
		var tinted: StandardMaterial3D = null
		if HAIR_COLORS.has(id):
			tinted = base.duplicate() as StandardMaterial3D
			tinted.albedo_color = HAIR_COLORS[id]
			tinted.emission = HAIR_COLORS[id] * 0.3
		_hair.set_surface_override_material(i, tinted)
