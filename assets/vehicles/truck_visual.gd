class_name TruckVisual
extends Node3D
const Models := preload("res://assets/models/models.gd")

## Purely visual controller for the M4 flatbed truck with rear ramp.
## Contains no gameplay logic, physics, input handling, or Light3D nodes.

const WHEEL_RADIUS_M: float = 0.52
const BEACON_ENERGY_IDLE: float = 2.0
const BEACON_ENERGY_ACTIVE: float = 4.5
const CHEVRON_ENERGY_BASE: float = 1.8
const CHEVRON_ENERGY_PEAK: float = 3.6

@onready var _wheel_fl: Node3D = $Wheels/WheelFL
@onready var _wheel_fr: Node3D = $Wheels/WheelFR
@onready var _wheel_rl1: Node3D = $Wheels/WheelRL1
@onready var _wheel_rr1: Node3D = $Wheels/WheelRR1
@onready var _wheel_rl2: Node3D = $Wheels/WheelRL2
@onready var _wheel_rr2: Node3D = $Wheels/WheelRR2
@onready var _beacon_mesh: MeshInstance3D = $Cab/RoofBeacon
@onready var _chevron_1: MeshInstance3D = $RearRamp/Chevron1
@onready var _chevron_2: MeshInstance3D = $RearRamp/Chevron2
@onready var _chevron_3: MeshInstance3D = $RearRamp/Chevron3

var _beacon_material: StandardMaterial3D = null
var _chevron_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	if Models.spawn(self, "truck"):
		# Giữ đèn hiệu và mũi tên để còn nhấp nháy.
		for id in ["Chassis", "Flatbed", "Wheels", "RearRamp/RampSurface"]:
			(get_node(id) as Node3D).visible = false
		for c in $Cab.get_children():
			if c.name != &"RoofBeacon":
				c.visible = false
	if _beacon_mesh != null:
		var mat: Material = _beacon_mesh.get_active_material(0)
		if mat is StandardMaterial3D:
			_beacon_material = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			_beacon_mesh.set_surface_override_material(0, _beacon_material)

	var chevrons: Array[MeshInstance3D] = [_chevron_1, _chevron_2, _chevron_3]
	for chev in chevrons:
		if chev == null:
			_chevron_materials.append(null)
			continue
		var cmat: Material = chev.get_active_material(0)
		if cmat is StandardMaterial3D:
			var dup: StandardMaterial3D = (cmat as StandardMaterial3D).duplicate() as StandardMaterial3D
			chev.set_surface_override_material(0, dup)
			_chevron_materials.append(dup)
		else:
			_chevron_materials.append(null)


func spin_wheels(distance_delta_m: float) -> void:
	var angle: float = -distance_delta_m / WHEEL_RADIUS_M
	var wheels: Array[Node3D] = [_wheel_fl, _wheel_fr, _wheel_rl1, _wheel_rr1, _wheel_rl2, _wheel_rr2]
	for wheel in wheels:
		if wheel != null:
			wheel.rotate_x(angle)


func set_beacon_active(active: bool) -> void:
	if _beacon_material != null:
		_beacon_material.emission_energy_multiplier = (
			BEACON_ENERGY_ACTIVE if active else BEACON_ENERGY_IDLE
		)


func set_ramp_pulse(time_s: float) -> void:
	var count: int = _chevron_materials.size()
	for idx in range(count):
		var mat: StandardMaterial3D = _chevron_materials[idx]
		if mat == null:
			continue
		var phase: float = fmod(time_s * 2.5 - float(idx) * 0.33, 1.0)
		if phase < 0.0:
			phase += 1.0
		var wave: float = maxf(0.0, 1.0 - absf(phase - 0.5) * 4.0)
		mat.emission_energy_multiplier = lerpf(CHEVRON_ENERGY_BASE, CHEVRON_ENERGY_PEAK, wave)
