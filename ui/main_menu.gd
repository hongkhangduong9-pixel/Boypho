class_name MainMenu
extends Control

## Màn hình menu chính ngoài trận cho "Tấp Vào Lề!".
## Chỉ hiển thị dữ liệu được truyền vào và phát signal; không tự lưu profile.

signal play_requested
signal garage_requested
signal settings_requested
signal records_requested

@onready var wallet_value_label: Label = $SafeRoot/TopRow/StatsRow/WalletBadge/WalletMargin/WalletHBox/WalletValue
@onready var record_value_label: Label = $SafeRoot/TopRow/StatsRow/RecordBadge/RecordMargin/RecordHBox/RecordValue
@onready var play_button: Button = $SafeRoot/ContentColumn/PlayButton
@onready var garage_button: Button = $SafeRoot/ContentColumn/SubButtons/GarageButton
@onready var settings_button: Button = $SafeRoot/ContentColumn/SubButtons/SettingsButton
@onready var records_button: Button = $SafeRoot/ContentColumn/SubButtons/RecordsButton

var _wallet_balance: int = 0
var _high_score: int = 0


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	garage_button.pressed.connect(_on_garage_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	records_button.pressed.connect(_on_records_pressed)
	set_wallet_balance(_wallet_balance)
	set_high_score(_high_score)


## Cập nhật số dư ví coin hiển thị trên menu chính.
func set_wallet_balance(amount: int) -> void:
	_wallet_balance = maxi(0, amount)
	if is_node_ready() and wallet_value_label != null:
		wallet_value_label.text = _format_int(_wallet_balance)


## Cập nhật kỷ lục điểm cao nhất hiển thị trên menu chính.
func set_high_score(score: int) -> void:
	_high_score = maxi(0, score)
	if is_node_ready() and record_value_label != null:
		record_value_label.text = _format_int(_high_score)


## Nhận trực tiếp snapshot từ PlayerProfile để đồng bộ ví.
func apply_profile_snapshot(snapshot: Dictionary) -> void:
	if snapshot.has("wallet"):
		set_wallet_balance(int(snapshot.get("wallet", 0)))


func get_wallet_balance() -> int:
	return _wallet_balance


func get_high_score() -> int:
	return _high_score


func _on_play_pressed() -> void:
	play_requested.emit()


func _on_garage_pressed() -> void:
	garage_requested.emit()


func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_records_pressed() -> void:
	records_requested.emit()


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
