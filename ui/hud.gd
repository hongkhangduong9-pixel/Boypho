class_name HUD
extends CanvasLayer

## Giao diện HUD trong trận và màn hình kết thúc lượt cho "Tấp Vào Lề!".
## Chỉ nhận dữ liệu hiển thị qua hàm public và phát signal; không đọc trực tiếp node gameplay.

signal pause_requested
signal restart_requested
signal menu_requested

const BASE_MARGIN_X: float = 28.0
const BASE_MARGIN_Y: float = 20.0
const DEFAULT_REASON: String = "TẤP VÀO LỀ!"

const COLOR_SAFE := Color(0.24, 0.92, 0.62, 1.0)
const COLOR_WARN := Color(1.0, 0.78, 0.22, 1.0)
const COLOR_DANGER := Color(1.0, 0.30, 0.32, 1.0)
const COLOR_RECORD_GOLD := Color(1.0, 0.82, 0.24, 1.0)
const COLOR_TEXT_NORMAL := Color(0.95, 0.98, 1.0, 1.0)

@onready var safe_root: Control = $SafeRoot
@onready var speed_label: Label = $SafeRoot/TopBar/SpeedBadge/SpeedLabel
@onready var pursuit_label: Label = $SafeRoot/TopBar/CenterRow/PursuitPanel/PursuitMargin/PursuitRow/PursuitLabel
@onready var pursuit_bar: ProgressBar = $SafeRoot/TopBar/CenterRow/PursuitPanel/PursuitMargin/PursuitRow/PursuitBar
@onready var score_value_label: Label = $SafeRoot/TopBar/CenterRow/ScoreBadge/ScoreMargin/ScoreRow/ScoreValue
@onready var game_over_overlay: ColorRect = $GameOverOverlay
@onready var reason_label: Label = $GameOverOverlay/CenterWrap/GameOverCard/CardMargin/CardColumn/ReasonLabel
@onready var final_score_label: Label = $GameOverOverlay/CenterWrap/GameOverCard/CardMargin/CardColumn/StatsRow/ScoreBox/ScoreBoxMargin/ScoreBoxColumn/FinalScoreValue
@onready var record_title_label: Label = $GameOverOverlay/CenterWrap/GameOverCard/CardMargin/CardColumn/StatsRow/RecordBox/RecordBoxMargin/RecordBoxColumn/RecordTitle
@onready var record_value_label: Label = $GameOverOverlay/CenterWrap/GameOverCard/CardMargin/CardColumn/StatsRow/RecordBox/RecordBoxMargin/RecordBoxColumn/RecordValue
@onready var restart_button: Button = $GameOverOverlay/CenterWrap/GameOverCard/CardMargin/CardColumn/RestartButton
@onready var menu_button: Button = $GameOverOverlay/CenterWrap/GameOverCard/CardMargin/CardColumn/MenuButton

var _speed_kmh: float = 0.0
var _pursuit_gap: float = 1.0
var _score: int = 0
var _record: int = 0
var _pulse_time: float = 0.0
var _pursuit_fill_style: StyleBoxFlat = null


func _ready() -> void:
	var existing_fill: StyleBox = pursuit_bar.get_theme_stylebox("fill")
	if existing_fill is StyleBoxFlat:
		_pursuit_fill_style = (existing_fill as StyleBoxFlat).duplicate() as StyleBoxFlat
		pursuit_bar.add_theme_stylebox_override("fill", _pursuit_fill_style)

	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)

	_apply_safe_area()
	set_speed(_speed_kmh)
	set_pursuit_distance(_pursuit_gap)
	set_score(_score)
	game_over_overlay.visible = false


func _process(delta: float) -> void:
	if _pursuit_gap <= 0.25 and not game_over_overlay.visible:
		_pulse_time += delta * 8.0
		var pulse: float = 0.72 + 0.28 * sin(_pulse_time)
		pursuit_label.modulate = Color(1.0, 0.36 + 0.3 * pulse, 0.36 + 0.3 * pulse, 1.0)
	else:
		_pulse_time = 0.0
		pursuit_label.modulate = COLOR_TEXT_NORMAL


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		if is_node_ready():
			_apply_safe_area()


## Cập nhật tốc độ hiển thị (km/h).
func set_speed(value: float) -> void:
	_speed_kmh = maxf(0.0, value)
	if is_node_ready() and speed_label != null:
		speed_label.text = "%d km/h" % int(roundf(_speed_kmh))


## Cập nhật thanh khoảng cách CSGT chuẩn hóa trong [0, 1] (0: bị bắt, 1: an toàn).
func set_pursuit_distance(value: float) -> void:
	_pursuit_gap = clampf(value, 0.0, 1.0)
	if not is_node_ready():
		return
	pursuit_bar.value = _pursuit_gap * 100.0
	var bar_color: Color = _get_pursuit_color(_pursuit_gap)
	if _pursuit_fill_style != null:
		_pursuit_fill_style.bg_color = bar_color


## Cập nhật điểm hiện tại của lượt chạy.
func set_score(value: int) -> void:
	_score = maxi(0, value)
	if is_node_ready() and score_value_label != null:
		score_value_label.text = _format_int(_score)


## Hiện bảng kết thúc lượt với điểm, kỷ lục và lý do thua.
func show_game_over(score: int, record: int, reason: String = DEFAULT_REASON) -> void:
	_score = maxi(0, score)
	_record = maxi(_score, maxi(0, record))
	var display_reason: String = reason.strip_edges()
	if display_reason.is_empty():
		display_reason = DEFAULT_REASON
	var is_new_record: bool = _score > 0 and _score >= record

	if is_node_ready():
		score_value_label.text = _format_int(_score)
		reason_label.text = display_reason
		final_score_label.text = _format_int(_score)
		record_value_label.text = _format_int(_record)
		if is_new_record:
			record_title_label.text = "KỶ LỤC MỚI!"
			record_title_label.add_theme_color_override("font_color", COLOR_RECORD_GOLD)
			record_value_label.add_theme_color_override("font_color", COLOR_RECORD_GOLD)
		else:
			record_title_label.text = "KỶ LỤC"
			record_title_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90, 1.0))
			record_value_label.add_theme_color_override("font_color", COLOR_TEXT_NORMAL)
		game_over_overlay.visible = true


## Ẩn bảng kết thúc lượt khi chơi lại.
func hide_game_over() -> void:
	if is_node_ready() and game_over_overlay != null:
		game_over_overlay.visible = false


## Đưa HUD về trạng thái đầu lượt để restart nhanh dưới 2 giây.
func reset_hud() -> void:
	set_speed(0.0)
	set_pursuit_distance(1.0)
	set_score(0)
	hide_game_over()


## Hỗ trợ phát sự kiện tạm dừng nếu tầng gọi cần ủy quyền qua HUD.
func request_pause() -> void:
	pause_requested.emit()


func is_game_over_visible() -> bool:
	if game_over_overlay == null:
		return false
	return game_over_overlay.visible


func get_speed_kmh() -> float:
	return _speed_kmh


func get_pursuit_distance() -> float:
	return _pursuit_gap


func get_score() -> int:
	return _score


func _on_restart_pressed() -> void:
	hide_game_over()
	restart_requested.emit()


func _on_menu_pressed() -> void:
	menu_requested.emit()


func _get_pursuit_color(gap: float) -> Color:
	if gap > 0.55:
		return COLOR_SAFE
	if gap > 0.25:
		return COLOR_WARN
	return COLOR_DANGER


func _format_int(value: int) -> String:
	var s: String = str(maxi(0, value))
	var length: int = s.length()
	if length <= 3:
		return s
	var parts: PackedStringArray = PackedStringArray()
	var idx: int = length
	while idx > 0:
		var start: int = maxi(0, idx - 3)
		parts.insert(0, s.substr(start, idx - start))
		idx = start
	return " ".join(parts)


func _apply_safe_area() -> void:
	if safe_root == null:
		return

	var left: float = BASE_MARGIN_X
	var top: float = BASE_MARGIN_Y
	var right: float = BASE_MARGIN_X
	var bottom: float = BASE_MARGIN_Y

	var safe_area: Rect2i = DisplayServer.get_display_safe_area()
	var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
	var vp: Viewport = get_viewport()
	var viewport_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2.ZERO

	if window_size.x > 0.0 and window_size.y > 0.0 and safe_area.size.x > 0 and safe_area.size.y > 0 and viewport_size.x > 0.0 and viewport_size.y > 0.0:
		var scale_x: float = viewport_size.x / window_size.x
		var scale_y: float = viewport_size.y / window_size.y
		left = maxf(left, float(safe_area.position.x) * scale_x)
		top = maxf(top, float(safe_area.position.y) * scale_y)
		right = maxf(right, (window_size.x - float(safe_area.end.x)) * scale_x)
		bottom = maxf(bottom, (window_size.y - float(safe_area.end.y)) * scale_y)

	safe_root.offset_left = left
	safe_root.offset_top = top
	safe_root.offset_right = -right
	safe_root.offset_bottom = -bottom
