class_name Records
extends Control

## Màn hình xem kỷ lục điểm cao nhất. Không tự đọc/ghi file.

signal back_requested

@onready var back_button: Button = $SafeRoot/TopRow/BackButton
@onready var high_score_value: Label = $SafeRoot/CardWrap/RecordsCard/CardMargin/ContentColumn/StatsRow/HighScoreBox/HighScoreMargin/HighScoreColumn/HighScoreValue
@onready var wallet_value: Label = $SafeRoot/CardWrap/RecordsCard/CardMargin/ContentColumn/StatsRow/WalletBox/WalletMargin/WalletColumn/WalletValue

var _high_score: int = 0
var _wallet_balance: int = 0


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	set_high_score(_high_score)
	set_wallet_balance(_wallet_balance)


## Cập nhật điểm kỷ lục hiển thị.
func set_high_score(score: int) -> void:
	_high_score = maxi(0, score)
	if is_node_ready() and high_score_value != null:
		high_score_value.text = _format_int(_high_score)


## Cập nhật số dư ví coin hiện có.
func set_wallet_balance(amount: int) -> void:
	_wallet_balance = maxi(0, amount)
	if is_node_ready() and wallet_value != null:
		wallet_value.text = _format_int(_wallet_balance)


func get_high_score() -> int:
	return _high_score


func get_wallet_balance() -> int:
	return _wallet_balance


func _on_back_pressed() -> void:
	back_requested.emit()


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
