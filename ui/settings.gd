class_name Settings
extends Control

## Màn hình cài đặt ngoài trận. Nhận và vẽ cấu hình qua setter; không tự lưu file.

signal back_requested
signal setting_changed(key: StringName, value: Variant)

const KEY_SOUND: StringName = &"sound_enabled"
const KEY_VIBRATION: StringName = &"vibration_enabled"
const KEY_SENSITIVITY: StringName = &"steer_sensitivity"
const KEY_HIGH_GRAPHICS: StringName = &"high_graphics"

@onready var back_button: Button = $SafeRoot/TopRow/BackButton
@onready var sound_toggle: CheckButton = $SafeRoot/CardWrap/SettingsCard/CardMargin/ListColumn/SoundRow/SoundToggle
@onready var vibration_toggle: CheckButton = $SafeRoot/CardWrap/SettingsCard/CardMargin/ListColumn/VibrationRow/VibrationToggle
@onready var sensitivity_slider: HSlider = $SafeRoot/CardWrap/SettingsCard/CardMargin/ListColumn/SensitivityRow/SensitivitySlider
@onready var sensitivity_value: Label = $SafeRoot/CardWrap/SettingsCard/CardMargin/ListColumn/SensitivityRow/SensitivityValue
@onready var graphics_toggle: CheckButton = $SafeRoot/CardWrap/SettingsCard/CardMargin/ListColumn/GraphicsRow/GraphicsToggle

var _settings: Dictionary = {
	KEY_SOUND: true,
	KEY_VIBRATION: true,
	KEY_SENSITIVITY: 1.0,
	KEY_HIGH_GRAPHICS: true,
}
var _applying: bool = false


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	sound_toggle.toggled.connect(_on_sound_toggled)
	vibration_toggle.toggled.connect(_on_vibration_toggled)
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	graphics_toggle.toggled.connect(_on_graphics_toggled)
	_apply_to_controls()


## Nhận dictionary cấu hình để hiển thị (không phát ngược setting_changed).
func set_settings(settings: Dictionary) -> void:
	if settings.has(KEY_SOUND) or settings.has(String(KEY_SOUND)):
		_settings[KEY_SOUND] = bool(settings.get(KEY_SOUND, settings.get(String(KEY_SOUND), true)))
	if settings.has(KEY_VIBRATION) or settings.has(String(KEY_VIBRATION)):
		_settings[KEY_VIBRATION] = bool(settings.get(KEY_VIBRATION, settings.get(String(KEY_VIBRATION), true)))
	if settings.has(KEY_SENSITIVITY) or settings.has(String(KEY_SENSITIVITY)):
		var raw_sens: float = float(settings.get(KEY_SENSITIVITY, settings.get(String(KEY_SENSITIVITY), 1.0)))
		_settings[KEY_SENSITIVITY] = clampf(raw_sens, 0.5, 1.5)
	if settings.has(KEY_HIGH_GRAPHICS) or settings.has(String(KEY_HIGH_GRAPHICS)):
		_settings[KEY_HIGH_GRAPHICS] = bool(settings.get(KEY_HIGH_GRAPHICS, settings.get(String(KEY_HIGH_GRAPHICS), true)))

	if is_node_ready():
		_apply_to_controls()


## Tiện ích nhận trực tiếp snapshot từ PlayerProfile.
func apply_profile_snapshot(snapshot: Dictionary) -> void:
	var raw_settings: Variant = snapshot.get("settings", {})
	if raw_settings is Dictionary:
		set_settings(raw_settings)


func get_settings() -> Dictionary:
	return _settings.duplicate(true)


func _apply_to_controls() -> void:
	_applying = true
	sound_toggle.button_pressed = bool(_settings.get(KEY_SOUND, true))
	vibration_toggle.button_pressed = bool(_settings.get(KEY_VIBRATION, true))
	var sens: float = clampf(float(_settings.get(KEY_SENSITIVITY, 1.0)), 0.5, 1.5)
	sensitivity_slider.value = sens
	sensitivity_value.text = "%.2fx" % sens
	graphics_toggle.button_pressed = bool(_settings.get(KEY_HIGH_GRAPHICS, true))
	_applying = false


func _emit_setting(key: StringName, value: Variant) -> void:
	_settings[key] = value
	if not _applying:
		setting_changed.emit(key, value)


func _on_back_pressed() -> void:
	back_requested.emit()


func _on_sound_toggled(pressed: bool) -> void:
	_emit_setting(KEY_SOUND, pressed)


func _on_vibration_toggled(pressed: bool) -> void:
	_emit_setting(KEY_VIBRATION, pressed)


func _on_sensitivity_changed(value: float) -> void:
	var clamped: float = clampf(value, 0.5, 1.5)
	if sensitivity_value != null:
		sensitivity_value.text = "%.2fx" % clamped
	_emit_setting(KEY_SENSITIVITY, clamped)


func _on_graphics_toggled(pressed: bool) -> void:
	_emit_setting(KEY_HIGH_GRAPHICS, pressed)
