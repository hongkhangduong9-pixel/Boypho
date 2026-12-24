class_name PoliceChaseVisual
extends Node3D
const Models := preload("res://assets/models/models.gd")

## Purely visual stylized pursuit motorcycle for M6-02.
## Original low-poly asset: no real badges/logos, no gameplay logic, no Light3D.

const WHEEL_RADIUS_M: float = 0.31
const SIREN_ENERGY_LOW: float = 0.45
const SIREN_ENERGY_HIGH: float = 5.2
const SIREN_RATE_BASE_HZ: float = 2.6
const SIREN_RATE_MAX_HZ: float = 5.8

@onready var _front_wheel: Node3D = $Wheels/FrontWheel
@onready var _rear_wheel: Node3D = $Wheels/RearWheel
@onready var _beacon_red: MeshInstance3D = $Lightbar/BeaconRed
@onready var _beacon_blue: MeshInstance3D = $Lightbar/BeaconBlue
@onready var _beacon_red_halo: MeshInstance3D = $Lightbar/RedHalo
@onready var _beacon_blue_halo: MeshInstance3D = $Lightbar/BlueHalo

var _siren_active: bool = true
var _chase_intensity: float = 0.5
var _siren_phase: float = 0.0
var _red_mat: StandardMaterial3D = null
var _blue_mat: StandardMaterial3D = null


func _ready() -> void:
	var model := Models.spawn(self, "police_bike")
	if model:
		for c in get_children():
			if c is Node3D and c != model and c.name != &"Lightbar":
				c.visible = false
		_front_wheel = model.find_child("FrontWheel", true, false) as Node3D
		_rear_wheel = model.find_child("RearWheel", true, false) as Node3D
		var red := model.find_child("BeaconRed", true, false) as MeshInstance3D
		if red != null:  # model có đèn riêng gắn trên xe: bỏ giàn đèn khối cũ
			($Lightbar as Node3D).visible = false
			_beacon_red = red
			_beacon_blue = model.find_child("BeaconBlue", true, false) as MeshInstance3D
			_beacon_red_halo = model.find_child("RedHalo", true, false) as MeshInstance3D
			_beacon_blue_halo = model.find_child("BlueHalo", true, false) as MeshInstance3D
	if _beacon_red != null:
		var rm: Material = _beacon_red.get_active_material(0)
		if rm is StandardMaterial3D:
			_red_mat = (rm as StandardMaterial3D).duplicate() as StandardMaterial3D
			_beacon_red.set_surface_override_material(0, _red_mat)
	if _beacon_blue != null:
		var bm: Material = _beacon_blue.get_active_material(0)
		if bm is StandardMaterial3D:
			_blue_mat = (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
			_beacon_blue.set_surface_override_material(0, _blue_mat)
	_apply_siren_visual()


func _process(delta: float) -> void:
	if not _siren_active:
		return
	var rate_hz: float = lerpf(SIREN_RATE_BASE_HZ, SIREN_RATE_MAX_HZ, _chase_intensity)
	_siren_phase = fmod(_siren_phase + delta * rate_hz, 1.0)
	_apply_siren_visual()


func spin_wheels(distance_delta_m: float) -> void:
	var angle: float = -distance_delta_m / WHEEL_RADIUS_M
	if _front_wheel != null:
		_front_wheel.rotate_x(angle)
	if _rear_wheel != null:
		_rear_wheel.rotate_x(angle)


func set_siren_active(active: bool) -> void:
	_siren_active = active
	_apply_siren_visual()


func set_chase_intensity(intensity: float) -> void:
	_chase_intensity = clampf(intensity, 0.0, 1.0)
	_apply_siren_visual()


func _apply_siren_visual() -> void:
	var red_on: bool = _siren_active and _siren_phase < 0.5
	var blue_on: bool = _siren_active and not red_on
	var peak: float = lerpf(3.6, SIREN_ENERGY_HIGH, _chase_intensity)
	if _red_mat != null:
		_red_mat.emission_energy_multiplier = peak if red_on else SIREN_ENERGY_LOW
	if _blue_mat != null:
		_blue_mat.emission_energy_multiplier = peak if blue_on else SIREN_ENERGY_LOW
	if _beacon_red_halo != null:
		_beacon_red_halo.visible = red_on
	if _beacon_blue_halo != null:
		_beacon_blue_halo.visible = blue_on
