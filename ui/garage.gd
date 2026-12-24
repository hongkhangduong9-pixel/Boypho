class_name Garage
extends Control

## Màn hình gara chọn và mua xe/kiểu tóc theo snapshot từ PlayerProfile.
## (category "helmet" giữ nguyên id cũ để không mất dữ liệu; boy phố không đội mũ.)
## Không tự trừ ví hay tự lưu profile; chỉ phát purchase_requested/select_requested.

signal back_requested
signal purchase_requested(category: StringName, item_id: StringName, price: int)
signal select_requested(category: StringName, item_id: StringName)

const VEHICLE_CATEGORY: StringName = &"vehicle"
const HELMET_CATEGORY: StringName = &"helmet"
const DEFAULT_VEHICLE_ID: StringName = &"starter_bike"
const DEFAULT_HELMET_ID: StringName = &"yellow_helmet"

const COLOR_CYAN := Color(0.24, 0.90, 1.0, 1.0)
const COLOR_GOLD := Color(1.0, 0.82, 0.24, 1.0)
const COLOR_EMERALD := Color(0.18, 0.84, 0.64, 1.0)
const COLOR_MUTED := Color(0.56, 0.68, 0.82, 1.0)
const COLOR_TEXT := Color(0.95, 0.98, 1.0, 1.0)
const COLOR_CARD_BG := Color(0.06, 0.11, 0.19, 0.94)
const COLOR_DARK_TEXT := Color(0.03, 0.09, 0.14, 1.0)

@onready var back_button: Button = $SafeRoot/TopRow/BackButton
@onready var wallet_value_label: Label = $SafeRoot/TopRow/WalletBadge/WalletMargin/WalletHBox/WalletValue
@onready var vehicle_tab_button: Button = $SafeRoot/TabsRow/VehicleTabButton
@onready var helmet_tab_button: Button = $SafeRoot/TabsRow/HelmetTabButton
@onready var items_row: HBoxContainer = $SafeRoot/ItemsScroll/ItemsRow

var _active_category: StringName = VEHICLE_CATEGORY
var _wallet_balance: int = 0
var _owned_items: Dictionary = {
	VEHICLE_CATEGORY: [DEFAULT_VEHICLE_ID],
	HELMET_CATEGORY: [DEFAULT_HELMET_ID],
}
var _selected_items: Dictionary = {
	VEHICLE_CATEGORY: DEFAULT_VEHICLE_ID,
	HELMET_CATEGORY: DEFAULT_HELMET_ID,
}
var _catalog: Dictionary = {}


func _ready() -> void:
	if _catalog.is_empty():
		_catalog = _build_default_catalog()
	back_button.pressed.connect(_on_back_pressed)
	vehicle_tab_button.pressed.connect(_on_vehicle_tab_pressed)
	helmet_tab_button.pressed.connect(_on_helmet_tab_pressed)
	_refresh_ui()


## Truyền catalog các xe và nón từ tầng điều phối.
func set_catalog(catalog: Dictionary) -> void:
	_catalog = catalog.duplicate(true)
	if is_node_ready():
		_refresh_items()


## Truyền snapshot profile từ PlayerProfile ({wallet, owned, selected}).
func set_profile_snapshot(snapshot: Dictionary) -> void:
	if snapshot.has("wallet"):
		_wallet_balance = maxi(0, int(snapshot.get("wallet", 0)))

	var raw_owned: Variant = snapshot.get("owned", {})
	if raw_owned is Dictionary:
		var owned_dict: Dictionary = raw_owned
		_owned_items[VEHICLE_CATEGORY] = _extract_id_list(owned_dict, VEHICLE_CATEGORY, DEFAULT_VEHICLE_ID)
		_owned_items[HELMET_CATEGORY] = _extract_id_list(owned_dict, HELMET_CATEGORY, DEFAULT_HELMET_ID)

	var raw_selected: Variant = snapshot.get("selected", {})
	if raw_selected is Dictionary:
		var selected_dict: Dictionary = raw_selected
		_selected_items[VEHICLE_CATEGORY] = _extract_selected_id(selected_dict, VEHICLE_CATEGORY, DEFAULT_VEHICLE_ID)
		_selected_items[HELMET_CATEGORY] = _extract_selected_id(selected_dict, HELMET_CATEGORY, DEFAULT_HELMET_ID)

	if is_node_ready():
		_refresh_ui()


## Cập nhật riêng số dư ví coin.
func set_wallet_balance(amount: int) -> void:
	_wallet_balance = maxi(0, amount)
	if is_node_ready():
		_refresh_ui()


func get_active_category() -> StringName:
	return _active_category


func get_wallet_balance() -> int:
	return _wallet_balance


func _on_back_pressed() -> void:
	back_requested.emit()


func _on_vehicle_tab_pressed() -> void:
	if _active_category == VEHICLE_CATEGORY:
		return
	_active_category = VEHICLE_CATEGORY
	_refresh_ui()


func _on_helmet_tab_pressed() -> void:
	if _active_category == HELMET_CATEGORY:
		return
	_active_category = HELMET_CATEGORY
	_refresh_ui()


func _refresh_ui() -> void:
	if wallet_value_label != null:
		wallet_value_label.text = _format_int(_wallet_balance)
	_update_tab_styles()
	_refresh_items()


func _update_tab_styles() -> void:
	var is_vehicle: bool = _active_category == VEHICLE_CATEGORY
	vehicle_tab_button.button_pressed = is_vehicle
	helmet_tab_button.button_pressed = not is_vehicle
	vehicle_tab_button.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_vehicle else Color(0.76, 0.84, 0.94, 0.88)
	helmet_tab_button.modulate = Color(1.0, 1.0, 1.0, 1.0) if not is_vehicle else Color(0.76, 0.84, 0.94, 0.88)


func _refresh_items() -> void:
	if items_row == null:
		return
	for child: Node in items_row.get_children():
		items_row.remove_child(child)
		child.queue_free()

	var entries: Array = _get_catalog_entries(_active_category)
	var owned_list: Array[StringName] = _get_owned_list(_active_category)
	var selected_id: StringName = StringName(_selected_items.get(_active_category, &""))

	for entry_var: Variant in entries:
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var
		var item_id := StringName(entry.get("id", &""))
		if item_id.is_empty():
			continue
		var item_name: String = String(entry.get("name", String(item_id)))
		var description: String = String(entry.get("description", ""))
		var price: int = maxi(0, int(entry.get("price", 0)))
		var is_owned: bool = owned_list.has(item_id)
		var is_selected: bool = is_owned and item_id == selected_id
		var card := _build_item_card(_active_category, item_id, item_name, description, price, is_owned, is_selected)
		items_row.add_child(card)


func _build_item_card(
	category: StringName,
	item_id: StringName,
	item_name: String,
	description: String,
	price: int,
	is_owned: bool,
	is_selected: bool
) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(248, 286)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = COLOR_CARD_BG
	card_style.border_width_left = 2
	card_style.border_width_top = 2
	card_style.border_width_right = 2
	card_style.border_width_bottom = 2
	card_style.border_color = COLOR_GOLD if is_selected else (COLOR_CYAN if is_owned else Color(0.32, 0.44, 0.60, 0.55))
	card_style.corner_radius_top_left = 18
	card_style.corner_radius_top_right = 18
	card_style.corner_radius_bottom_right = 18
	card_style.corner_radius_bottom_left = 18
	card.add_theme_stylebox_override("panel", card_style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	card.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var badge := Label.new()
	badge.text = "ĐANG DÙNG" if is_selected else ("ĐÃ SỞ HỮU" if is_owned else ("%s COIN" % _format_int(price)))
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_color", COLOR_GOLD if is_selected else (COLOR_CYAN if is_owned else COLOR_MUTED))
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(badge)

	var title := Label.new()
	title.text = item_name
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", COLOR_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)

	var desc := Label.new()
	desc.text = description
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", COLOR_MUTED)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(desc)

	var action_btn := Button.new()
	action_btn.custom_minimum_size = Vector2(0, 50)
	action_btn.focus_mode = Control.FOCUS_NONE
	action_btn.add_theme_font_size_override("font_size", 17)

	var btn_style := StyleBoxFlat.new()
	btn_style.corner_radius_top_left = 12
	btn_style.corner_radius_top_right = 12
	btn_style.corner_radius_bottom_right = 12
	btn_style.corner_radius_bottom_left = 12

	if is_selected:
		action_btn.text = "ĐANG DÙNG"
		action_btn.disabled = true
		btn_style.bg_color = Color(0.18, 0.24, 0.34, 0.85)
		action_btn.add_theme_color_override("font_disabled_color", COLOR_GOLD)
	elif is_owned:
		action_btn.text = "CHỌN"
		btn_style.bg_color = COLOR_CYAN
		action_btn.add_theme_color_override("font_color", COLOR_DARK_TEXT)
		action_btn.pressed.connect(func() -> void: select_requested.emit(category, item_id))
	else:
		var can_afford: bool = _wallet_balance >= price
		action_btn.text = "MUA · %s" % _format_int(price)
		action_btn.disabled = not can_afford
		btn_style.bg_color = COLOR_EMERALD if can_afford else Color(0.16, 0.22, 0.30, 0.72)
		action_btn.add_theme_color_override("font_color", COLOR_DARK_TEXT)
		action_btn.add_theme_color_override("font_disabled_color", COLOR_MUTED)
		action_btn.pressed.connect(func() -> void: purchase_requested.emit(category, item_id, price))

	action_btn.add_theme_stylebox_override("normal", btn_style)
	action_btn.add_theme_stylebox_override("hover", btn_style)
	action_btn.add_theme_stylebox_override("pressed", btn_style)
	action_btn.add_theme_stylebox_override("disabled", btn_style)
	col.add_child(action_btn)

	return card


func _get_catalog_entries(category: StringName) -> Array:
	if _catalog.has(category):
		var raw_a: Variant = _catalog.get(category, [])
		return raw_a if raw_a is Array else []
	var str_key: String = String(category)
	if _catalog.has(str_key):
		var raw_b: Variant = _catalog.get(str_key, [])
		return raw_b if raw_b is Array else []
	return []


func _get_owned_list(category: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var raw: Variant = _owned_items.get(category, [])
	if raw is Array or raw is PackedStringArray:
		for item: Variant in raw:
			var id := StringName(item)
			if not id.is_empty() and not result.has(id):
				result.append(id)
	return result


func _extract_id_list(source: Dictionary, category: StringName, fallback_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = [fallback_id]
	var raw: Variant = source.get(category, source.get(String(category), []))
	if raw is Array or raw is PackedStringArray:
		for item: Variant in raw:
			var id := StringName(item)
			if not id.is_empty() and not result.has(id):
				result.append(id)
	return result


func _extract_selected_id(source: Dictionary, category: StringName, fallback_id: StringName) -> StringName:
	var raw: Variant = source.get(category, source.get(String(category), fallback_id))
	var id := StringName(raw)
	return id if not id.is_empty() else fallback_id


func _build_default_catalog() -> Dictionary:
	return {
		VEHICLE_CATEGORY: [
			{
				"id": DEFAULT_VEHICLE_ID,
				"name": "Hắc Mã 110",
				"price": 0,
				"description": "Xe số đen bạc mở khóa sẵn, dễ lái ở 50 km/h.",
			},
			{
				"id": &"street_neon",
				"name": "Tia Chớp 150",
				"price": 150,
				"description": "Côn tay xanh, mâm xanh, pô bạc.",
			},
			{
				"id": &"turbo_red",
				"name": "Hổ Vàng 155",
				"price": 320,
				"description": "Đen nhám tem vàng, mâm vàng.",
			},
		],
		HELMET_CATEGORY: [
			{
				"id": DEFAULT_HELMET_ID,
				"name": "Tóc Vàng Hoe",
				"price": 0,
				"description": "Đầu vuốt chuẩn boy phố. Nón bảo hiểm? Để ở nhà.",
			},
			{
				"id": &"visor_cyan",
				"name": "Tóc Xanh Neon",
				"price": 80,
				"description": "Nhuộm xanh neon, từ xa đã thấy.",
			},
			{
				"id": &"rider_pro",
				"name": "Tóc Bạch Kim",
				"price": 180,
				"description": "Tẩy trắng bạch kim, chơi lớn.",
			},
		],
	}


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
