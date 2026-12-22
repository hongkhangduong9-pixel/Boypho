class_name WindStreaks
extends Control

## Hiệu ứng vệt gió tốc độ ở mép màn hình, nhẹ cho mobile.
## Hoàn toàn không nhận chạm (MOUSE_FILTER_IGNORE) và tự tắt ở tốc độ thấp.

const STREAK_COUNT: int = 24
const START_SPEED_KMH: float = 65.0
const MAX_SPEED_KMH: float = 200.0
const MAX_ALPHA: float = 0.42

const COLOR_BASE := Color(0.84, 0.94, 1.0, 1.0)
const COLOR_NITRO := Color(0.32, 0.92, 1.0, 1.0)

var _intensity: float = 0.0
var _nitro_boost: bool = false
var _phase: Array[float] = []
var _angle: Array[float] = []
var _speed_mul: Array[float] = []
var _length_mul: Array[float] = []
var _thickness: Array[float] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_pool()
	visible = false


func _process(delta: float) -> void:
	if _intensity <= 0.005:
		if visible:
			visible = false
		return

	if not visible:
		visible = true

	var rate: float = 1.6 + _intensity * 3.8
	if _nitro_boost:
		rate *= 1.35

	for i in range(STREAK_COUNT):
		var p: float = _phase[i] + delta * rate * _speed_mul[i]
		if p >= 1.0:
			p = fmod(p, 1.0)
		_phase[i] = p

	queue_redraw()


func _draw() -> void:
	if _intensity <= 0.005:
		return

	var rect_size: Vector2 = size
	if rect_size.x <= 1.0 or rect_size.y <= 1.0:
		return

	var center := Vector2(rect_size.x * 0.5, rect_size.y * 0.44)
	var half_diag: float = Vector2(rect_size.x * 0.5, rect_size.y * 0.56).length()
	var base_color: Color = COLOR_NITRO if _nitro_boost else COLOR_BASE
	var active_count: int = int(roundf(lerpf(8.0, float(STREAK_COUNT), _intensity)))

	for i in range(active_count):
		var p: float = _phase[i]
		# Fade in near mid-outer band, fade out past edge so center stays clean.
		var env: float = sin(p * PI)
		var alpha: float = env * _intensity * MAX_ALPHA
		if alpha <= 0.01:
			continue

		var dir := Vector2(cos(_angle[i]), sin(_angle[i]))
		# Start streaks outside center (0.42..0.95 of radius) so player/score remain crisp.
		var r_start: float = lerpf(half_diag * 0.42, half_diag * 1.02, p)
		var seg_len: float = half_diag * (0.09 + 0.16 * _intensity) * _length_mul[i]
		var r_end: float = r_start + seg_len

		var from_pos: Vector2 = center + dir * r_start
		var to_pos: Vector2 = center + dir * r_end

		var col: Color = base_color
		col.a = alpha
		draw_line(from_pos, to_pos, col, _thickness[i] * (0.85 + 0.55 * _intensity), true)


## Cập nhật tốc độ (km/h) để điều chỉnh cường độ vệt gió mượt mà.
func set_speed(speed_kmh: float) -> void:
	var safe_speed: float = maxf(0.0, speed_kmh) if is_finite(speed_kmh) else 0.0
	var target: float = clampf(
		(safe_speed - START_SPEED_KMH) / (MAX_SPEED_KMH - START_SPEED_KMH),
		0.0,
		1.0
	)
	# Ease-in slightly so low-speed cruising stays calm and high-speed pops.
	_intensity = target * target * (3.0 - 2.0 * target)
	if _intensity <= 0.005:
		visible = false
	else:
		visible = true


## Tăng nhẹ cảm giác tốc độ khi có buff Nitro.
func set_nitro_active(active: bool) -> void:
	_nitro_boost = active


## Trả về cường độ gió hiện tại trong [0, 1].
func get_intensity() -> float:
	return _intensity


## Đặt lại hiệu ứng về 0 (ẩn hoàn toàn).
func reset() -> void:
	_intensity = 0.0
	_nitro_boost = false
	visible = false


func _init_pool() -> void:
	_phase.resize(STREAK_COUNT)
	_angle.resize(STREAK_COUNT)
	_speed_mul.resize(STREAK_COUNT)
	_length_mul.resize(STREAK_COUNT)
	_thickness.resize(STREAK_COUNT)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5A17C0D3

	for i in range(STREAK_COUNT):
		# Concentrate streaks on left/right sides (avoid straight top/bottom HUD).
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var spread: float = rng.randf_range(-0.56, 0.56)
		_angle[i] = (0.0 if side > 0.0 else PI) + spread
		_phase[i] = float(i) / float(STREAK_COUNT)
		_speed_mul[i] = rng.randf_range(0.78, 1.32)
		_length_mul[i] = rng.randf_range(0.72, 1.35)
		_thickness[i] = rng.randf_range(1.4, 2.8)
