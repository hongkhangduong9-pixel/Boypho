class_name DriveControls
extends CanvasLayer

## Điều khiển cảm ứng màn hình ngang cho "Tấp Vào Lề!".
## Chỉ phát tín hiệu lái, phanh/bốc đầu và tạm dừng; không đọc trực tiếp node gameplay.

signal steer_changed(value: float)
signal action_changed(value: float)
signal pause_requested

const BASE_MARGIN_X: float = 28.0
const BASE_MARGIN_Y: float = 20.0
const PAD_RADIUS: float = 78.0
const KNOB_RADIUS: float = 30.0
const MAX_TRAVEL: float = 54.0
const TOUCH_CAPTURE_RADIUS: float = 132.0
const DEADZONE: float = 0.08
const EMIT_EPSILON: float = 0.001

const COLOR_BASE_FILL := Color(0.04, 0.08, 0.14, 0.56)
const COLOR_BASE_FILL_ACTIVE := Color(0.06, 0.12, 0.22, 0.72)
const COLOR_STEER_RING := Color(0.24, 0.88, 0.96, 0.65)
const COLOR_STEER_KNOB := Color(0.32, 0.92, 1.0, 0.92)
const COLOR_WHEELIE := Color(1.0, 0.78, 0.22, 0.92)
const COLOR_BRAKE := Color(1.0, 0.34, 0.36, 0.92)
const COLOR_ACTION_RING := Color(0.88, 0.93, 1.0, 0.45)
const COLOR_ACTION_KNOB := Color(0.95, 0.97, 1.0, 0.9)
const COLOR_DISABLED_TINT := Color(0.55, 0.6, 0.68, 0.38)
const COLOR_GUIDE := Color(1.0, 1.0, 1.0, 0.18)
const COLOR_ARROW_DIM := Color(0.82, 0.9, 1.0, 0.45)

@onready var safe_root: Control = $SafeRoot
@onready var speed_badge: PanelContainer = $SafeRoot/TopBar/SpeedBadge
@onready var speed_label: Label = $SafeRoot/TopBar/SpeedBadge/SpeedLabel
@onready var pause_button: Button = $SafeRoot/TopBar/PauseButton
@onready var steer_zone: Control = $SafeRoot/SteerZone
@onready var action_zone: Control = $SafeRoot/ActionZone

var _controls_enabled: bool = true
var _speed_kmh: float = 0.0

var _steer_pointer_id: int = -1
var _action_pointer_id: int = -1
var _steer_value: float = 0.0
var _action_value: float = 0.0
var _steer_visual_offset: Vector2 = Vector2.ZERO
var _action_visual_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	for z: Control in [steer_zone, action_zone]:  # nút to hơn
		z.pivot_offset = Vector2(0.0 if z == steer_zone else z.size.x, z.size.y)
		z.scale = Vector2.ONE * 1.35
	pause_button.pressed.connect(_on_pause_pressed)
	steer_zone.draw.connect(_draw_steer_pad)
	action_zone.draw.connect(_draw_action_pad)

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)

	_apply_safe_area()
	set_speed(_speed_kmh)
	_update_visuals()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_touches()
	elif what == NOTIFICATION_WM_SIZE_CHANGED:
		if is_node_ready():
			_apply_safe_area()


## Bật hoặc tắt toàn bộ điều khiển lái và nút tạm dừng.
func set_controls_enabled(enabled: bool) -> void:
	if _controls_enabled == enabled:
		return
	_controls_enabled = enabled
	if not _controls_enabled:
		_reset_touches()
	if is_node_ready():
		pause_button.disabled = not _controls_enabled
		_update_visuals()


## Cập nhật tốc độ hiển thị (km/h) trên góc màn hình.
func set_speed(value: float) -> void:
	_speed_kmh = maxf(0.0, value)
	if is_node_ready() and speed_label != null:
		speed_label.text = "%d km/h" % int(roundf(_speed_kmh))


func _input(event: InputEvent) -> void:
	if not _controls_enabled or not visible:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_handle_pointer_down(touch.index, touch.position)
		else:
			_handle_pointer_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_pointer_move(drag.index, drag.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_handle_pointer_down(-2, mb.position)
		else:
			_handle_pointer_up(-2)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _steer_pointer_id == -2 or _action_pointer_id == -2:
			_handle_pointer_move(-2, mm.position)


func _handle_pointer_down(pointer_id: int, pos: Vector2) -> void:
	if pause_button.get_global_rect().grow(8.0).has_point(pos):
		return

	var steer_center := _get_zone_center(steer_zone)
	var action_center := _get_zone_center(action_zone)
	var dist_steer := pos.distance_to(steer_center)
	var dist_action := pos.distance_to(action_center)

	var can_claim_steer := _steer_pointer_id == -1 and dist_steer <= TOUCH_CAPTURE_RADIUS
	var can_claim_action := _action_pointer_id == -1 and dist_action <= TOUCH_CAPTURE_RADIUS

	if can_claim_steer and can_claim_action:
		if dist_steer <= dist_action:
			can_claim_action = false
		else:
			can_claim_steer = false

	if can_claim_steer:
		_steer_pointer_id = pointer_id
		_update_steer_from_pos(pos)
	elif can_claim_action:
		_action_pointer_id = pointer_id
		_update_action_from_pos(pos)


func _handle_pointer_move(pointer_id: int, pos: Vector2) -> void:
	if pointer_id == _steer_pointer_id:
		_update_steer_from_pos(pos)
	elif pointer_id == _action_pointer_id:
		_update_action_from_pos(pos)


func _handle_pointer_up(pointer_id: int) -> void:
	if pointer_id == _steer_pointer_id:
		_steer_pointer_id = -1
		_steer_visual_offset = Vector2.ZERO
		_set_steer_value(0.0)
		steer_zone.queue_redraw()
	elif pointer_id == _action_pointer_id:
		_action_pointer_id = -1
		_action_visual_offset = Vector2.ZERO
		_set_action_value(0.0)
		action_zone.queue_redraw()


func _update_steer_from_pos(global_pos: Vector2) -> void:
	var center := _get_zone_center(steer_zone)
	var delta := global_pos - center
	var clamped_x := clampf(delta.x, -MAX_TRAVEL, MAX_TRAVEL)
	var clamped_y := clampf(delta.y * 0.22, -12.0, 12.0)
	_steer_visual_offset = Vector2(clamped_x, clamped_y)
	_set_steer_value(_apply_deadzone(clamped_x / MAX_TRAVEL))
	steer_zone.queue_redraw()


func _update_action_from_pos(global_pos: Vector2) -> void:
	var center := _get_zone_center(action_zone)
	var delta := global_pos - center
	var clamped_y := clampf(delta.y, -MAX_TRAVEL, MAX_TRAVEL)
	var clamped_x := clampf(delta.x * 0.22, -12.0, 12.0)
	_action_visual_offset = Vector2(clamped_x, clamped_y)
	# Kéo lên (delta.y < 0) => +1 bốc đầu; kéo xuống (delta.y > 0) => -1 phanh/drift.
	_set_action_value(_apply_deadzone(-clamped_y / MAX_TRAVEL))
	action_zone.queue_redraw()


func _apply_deadzone(raw: float) -> float:
	var clamped := clampf(raw, -1.0, 1.0)
	var magnitude := absf(clamped)
	if magnitude < DEADZONE:
		return 0.0
	var scaled := (magnitude - DEADZONE) / (1.0 - DEADZONE)
	return clampf(signf(clamped) * scaled, -1.0, 1.0)


func _set_steer_value(next_value: float) -> void:
	var clamped := clampf(next_value, -1.0, 1.0)
	if absf(clamped - _steer_value) > EMIT_EPSILON or (clamped == 0.0 and _steer_value != 0.0):
		_steer_value = clamped
		steer_changed.emit(_steer_value)


func _set_action_value(next_value: float) -> void:
	var clamped := clampf(next_value, -1.0, 1.0)
	if absf(clamped - _action_value) > EMIT_EPSILON or (clamped == 0.0 and _action_value != 0.0):
		_action_value = clamped
		action_changed.emit(_action_value)


func _reset_touches() -> void:
	var had_steer := _steer_value != 0.0 or _steer_pointer_id != -1
	var had_action := _action_value != 0.0 or _action_pointer_id != -1
	_steer_pointer_id = -1
	_action_pointer_id = -1
	_steer_visual_offset = Vector2.ZERO
	_action_visual_offset = Vector2.ZERO
	if had_steer:
		_set_steer_value(0.0)
	if had_action:
		_set_action_value(0.0)
	if is_node_ready():
		_update_visuals()


func _on_pause_pressed() -> void:
	if not _controls_enabled:
		return
	pause_requested.emit()


func _get_zone_center(zone: Control) -> Vector2:
	return zone.get_global_rect().get_center()


func _apply_safe_area() -> void:
	if safe_root == null:
		return

	var left := BASE_MARGIN_X
	var top := BASE_MARGIN_Y
	var right := BASE_MARGIN_X
	var bottom := BASE_MARGIN_Y

	var safe_area := DisplayServer.get_display_safe_area()
	var window_size := Vector2(DisplayServer.window_get_size())
	var vp := get_viewport()
	var viewport_size := vp.get_visible_rect().size if vp != null else Vector2.ZERO

	if window_size.x > 0.0 and window_size.y > 0.0 and safe_area.size.x > 0 and safe_area.size.y > 0 and viewport_size.x > 0.0 and viewport_size.y > 0.0:
		var scale_x := viewport_size.x / window_size.x
		var scale_y := viewport_size.y / window_size.y
		left = maxf(left, float(safe_area.position.x) * scale_x)
		top = maxf(top, float(safe_area.position.y) * scale_y)
		right = maxf(right, (window_size.x - float(safe_area.end.x)) * scale_x)
		bottom = maxf(bottom, (window_size.y - float(safe_area.end.y)) * scale_y)

	safe_root.offset_left = left
	safe_root.offset_top = top
	safe_root.offset_right = -right
	safe_root.offset_bottom = -bottom


func _update_visuals() -> void:
	var alpha := 1.0 if _controls_enabled else 0.45
	steer_zone.modulate.a = alpha
	action_zone.modulate.a = alpha
	speed_badge.modulate.a = 1.0 if _controls_enabled else 0.65
	steer_zone.queue_redraw()
	action_zone.queue_redraw()


func _draw_steer_pad() -> void:
	var center := steer_zone.size * 0.5
	var active := _steer_pointer_id != -1
	var fill := COLOR_BASE_FILL_ACTIVE if active else COLOR_BASE_FILL
	var ring := COLOR_STEER_RING if _controls_enabled else COLOR_DISABLED_TINT
	var knob_color := COLOR_STEER_KNOB if _controls_enabled else COLOR_DISABLED_TINT

	steer_zone.draw_circle(center, PAD_RADIUS, fill)
	steer_zone.draw_arc(center, PAD_RADIUS, 0.0, TAU, 48, ring, 3.0, true)

	# Thanh dẫn hướng ngang mảnh
	steer_zone.draw_line(center + Vector2(-MAX_TRAVEL, 0.0), center + Vector2(MAX_TRAVEL, 0.0), COLOR_GUIDE, 4.0, true)

	# Mũi tên trái / phải
	var left_color := COLOR_STEER_KNOB if _steer_value < -0.1 else COLOR_ARROW_DIM
	var right_color := COLOR_STEER_KNOB if _steer_value > 0.1 else COLOR_ARROW_DIM
	_draw_triangle(steer_zone, center + Vector2(-PAD_RADIUS + 18.0, 0.0), Vector2(-1.0, 0.0), 10.0, left_color)
	_draw_triangle(steer_zone, center + Vector2(PAD_RADIUS - 18.0, 0.0), Vector2(1.0, 0.0), 10.0, right_color)

	# Núm joystick
	var knob_pos := center + _steer_visual_offset
	steer_zone.draw_circle(knob_pos + Vector2(0.0, 3.0), KNOB_RADIUS, Color(0.0, 0.0, 0.0, 0.35))
	steer_zone.draw_circle(knob_pos, KNOB_RADIUS, knob_color)
	steer_zone.draw_arc(knob_pos, KNOB_RADIUS - 4.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.45), 2.0, true)


func _draw_action_pad() -> void:
	var center := action_zone.size * 0.5
	var active := _action_pointer_id != -1
	var fill := COLOR_BASE_FILL_ACTIVE if active else COLOR_BASE_FILL

	var ring := COLOR_ACTION_RING
	var knob_color := COLOR_ACTION_KNOB
	if not _controls_enabled:
		ring = COLOR_DISABLED_TINT
		knob_color = COLOR_DISABLED_TINT
	elif _action_value > 0.1:
		ring = COLOR_WHEELIE
		knob_color = COLOR_WHEELIE
	elif _action_value < -0.1:
		ring = COLOR_BRAKE
		knob_color = COLOR_BRAKE

	action_zone.draw_circle(center, PAD_RADIUS, fill)
	action_zone.draw_arc(center, PAD_RADIUS, 0.0, TAU, 48, ring, 3.0, true)

	# Thanh dẫn hướng dọc mảnh
	action_zone.draw_line(center + Vector2(0.0, -MAX_TRAVEL), center + Vector2(0.0, MAX_TRAVEL), COLOR_GUIDE, 4.0, true)

	# Mũi tên lên (bốc đầu) / xuống (phanh/drift)
	var up_color := COLOR_WHEELIE if _action_value > 0.1 else Color(1.0, 0.82, 0.32, 0.55)
	var down_color := COLOR_BRAKE if _action_value < -0.1 else Color(1.0, 0.42, 0.44, 0.55)
	_draw_triangle(action_zone, center + Vector2(0.0, -PAD_RADIUS + 18.0), Vector2(0.0, -1.0), 10.0, up_color)
	_draw_triangle(action_zone, center + Vector2(0.0, PAD_RADIUS - 18.0), Vector2(0.0, 1.0), 10.0, down_color)

	# Núm joystick
	var knob_pos := center + _action_visual_offset
	action_zone.draw_circle(knob_pos + Vector2(0.0, 3.0), KNOB_RADIUS, Color(0.0, 0.0, 0.0, 0.35))
	action_zone.draw_circle(knob_pos, KNOB_RADIUS, knob_color)
	action_zone.draw_arc(knob_pos, KNOB_RADIUS - 4.0, 0.0, TAU, 32, Color(0.08, 0.12, 0.18, 0.35), 2.0, true)


func _draw_triangle(target: Control, tip: Vector2, dir: Vector2, size: float, color: Color) -> void:
	var n := dir.normalized()
	var perp := Vector2(-n.y, n.x)
	var pts := PackedVector2Array([
		tip + n * size,
		tip - n * (size * 0.65) + perp * (size * 0.72),
		tip - n * (size * 0.65) - perp * (size * 0.72),
	])
	target.draw_colored_polygon(pts, color)
