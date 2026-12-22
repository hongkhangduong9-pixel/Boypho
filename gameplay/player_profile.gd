class_name PlayerProfile
extends Node

signal profile_changed(snapshot: Dictionary)

const DEFAULT_PROFILE_PATH := "user://player_profile.cfg"
const PROFILE_SECTION := "profile"
const OWNED_SECTION := "owned"
const SELECTED_SECTION := "selected"
const SETTINGS_SECTION := "settings"
const VEHICLE_CATEGORY: StringName = &"vehicle"
const HELMET_CATEGORY: StringName = &"helmet"
const DEFAULT_VEHICLE_ID: StringName = &"starter_bike"
const DEFAULT_HELMET_ID: StringName = &"yellow_helmet"
const MAX_WALLET_BALANCE := 9223372036854775807

## Public so the headless regression test can use an isolated user:// file.
var profile_path: String = DEFAULT_PROFILE_PATH

var _wallet_balance: int = 0
var _owned_items: Dictionary = {}
var _selected_items: Dictionary = {}
var _settings: Dictionary = {}
var _storage_available: bool = true


func _ready() -> void:
	_load_profile()
	profile_changed.emit(get_profile_snapshot())


func get_wallet_balance() -> int:
	return _wallet_balance


func add_coins(amount: int) -> void:
	if amount <= 0 or not _storage_available:
		return

	var previous_balance := _wallet_balance
	if amount > MAX_WALLET_BALANCE - _wallet_balance:
		_wallet_balance = MAX_WALLET_BALANCE
	else:
		_wallet_balance += amount
	if not _save_profile():
		_wallet_balance = previous_balance
		return
	profile_changed.emit(get_profile_snapshot())


func purchase_item(category: StringName, item_id: StringName, price: int) -> bool:
	if not _is_valid_item(category, item_id) or price < 0 or not _storage_available:
		return false
	if owns_item(category, item_id):
		return true
	if _wallet_balance < price:
		return false

	var previous_balance := _wallet_balance
	var owned := _get_owned_items(category)
	_wallet_balance -= price
	owned.append(item_id)
	_owned_items[category] = owned
	if not _save_profile():
		_wallet_balance = previous_balance
		owned.erase(item_id)
		_owned_items[category] = owned
		return false
	profile_changed.emit(get_profile_snapshot())
	return true


func owns_item(category: StringName, item_id: StringName) -> bool:
	if not _is_valid_item(category, item_id):
		return false
	return _get_owned_items(category).has(item_id)


func select_item(category: StringName, item_id: StringName) -> bool:
	if not owns_item(category, item_id) or not _storage_available:
		return false
	if StringName(_selected_items.get(category, &"")) == item_id:
		return true

	var previous_selection: StringName = StringName(_selected_items.get(category, &""))
	_selected_items[category] = item_id
	if not _save_profile():
		_selected_items[category] = previous_selection
		return false
	profile_changed.emit(get_profile_snapshot())
	return true


func get_profile_snapshot() -> Dictionary:
	return {
		"wallet": _wallet_balance,
		"owned": _owned_items.duplicate(true),
		"selected": _selected_items.duplicate(true),
		"settings": _settings.duplicate(true),
	}


func get_setting(key: StringName, default_value: Variant = null) -> Variant:
	if key.is_empty():
		return default_value
	return _settings.get(key, default_value)


func set_setting(key: StringName, value: Variant) -> void:
	if key.is_empty() or not _storage_available:
		return

	var had_previous_value := _settings.has(key)
	var previous_value: Variant = _settings.get(key)
	_settings[key] = value
	if not _save_profile():
		if had_previous_value:
			_settings[key] = previous_value
		else:
			_settings.erase(key)
		return
	profile_changed.emit(get_profile_snapshot())


func _load_profile() -> void:
	_set_default_profile()
	var config := ConfigFile.new()
	var load_error := config.load(profile_path)
	if load_error == ERR_FILE_NOT_FOUND:
		_storage_available = true
		if not _save_profile():
			_storage_available = false
			push_warning("PlayerProfile: could not create %s" % profile_path)
		return
	if load_error != OK:
		_storage_available = false
		push_warning("PlayerProfile: could not load %s (error %d)" % [profile_path, load_error])
		return

	_wallet_balance = maxi(_read_nonnegative_int(config, PROFILE_SECTION, "wallet_balance", 0), 0)
	_load_owned_category(config, VEHICLE_CATEGORY, DEFAULT_VEHICLE_ID)
	_load_owned_category(config, HELMET_CATEGORY, DEFAULT_HELMET_ID)
	_load_selected_category(config, VEHICLE_CATEGORY, DEFAULT_VEHICLE_ID)
	_load_selected_category(config, HELMET_CATEGORY, DEFAULT_HELMET_ID)
	_load_settings(config)
	_storage_available = true

	# Persist any missing defaults or invalid selections after a successful read.
	if not _save_profile():
		_storage_available = false
		push_warning("PlayerProfile: could not normalize %s" % profile_path)


func _set_default_profile() -> void:
	_wallet_balance = 0
	_owned_items = {
		VEHICLE_CATEGORY: [DEFAULT_VEHICLE_ID],
		HELMET_CATEGORY: [DEFAULT_HELMET_ID],
	}
	_selected_items = {
		VEHICLE_CATEGORY: DEFAULT_VEHICLE_ID,
		HELMET_CATEGORY: DEFAULT_HELMET_ID,
	}
	_settings = {}


func _load_owned_category(
	config: ConfigFile, category: StringName, default_item: StringName
) -> void:
	var category_key := String(category)
	var loaded_items: Array[StringName] = [default_item]
	var raw_items: Variant = config.get_value(OWNED_SECTION, category_key, [])
	if raw_items is Array or raw_items is PackedStringArray:
		for raw_item: Variant in raw_items:
			if raw_item is String or raw_item is StringName:
				var item_id := StringName(raw_item)
				if not item_id.is_empty() and not loaded_items.has(item_id):
					loaded_items.append(item_id)
	_owned_items[category] = loaded_items


func _load_selected_category(
	config: ConfigFile, category: StringName, default_item: StringName
) -> void:
	var selected_key := String(category)
	var raw_item: Variant = config.get_value(SELECTED_SECTION, selected_key, default_item)
	var selected_item := default_item
	if raw_item is String or raw_item is StringName:
		selected_item = StringName(raw_item)
	var owned := _get_owned_items(category)
	_selected_items[category] = selected_item if owned.has(selected_item) else default_item


func _load_settings(config: ConfigFile) -> void:
	_settings.clear()
	if not config.has_section(SETTINGS_SECTION):
		return
	for key: String in config.get_section_keys(SETTINGS_SECTION):
		_settings[StringName(key)] = config.get_value(SETTINGS_SECTION, key)


func _save_profile() -> bool:
	var config := ConfigFile.new()
	var load_error := config.load(profile_path)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		return false

	config.set_value(PROFILE_SECTION, "wallet_balance", _wallet_balance)
	config.set_value(
		OWNED_SECTION,
		String(VEHICLE_CATEGORY),
		_to_packed_strings(_get_owned_items(VEHICLE_CATEGORY))
	)
	config.set_value(
		OWNED_SECTION,
		String(HELMET_CATEGORY),
		_to_packed_strings(_get_owned_items(HELMET_CATEGORY))
	)
	var selected_vehicle := String(_selected_items.get(VEHICLE_CATEGORY, DEFAULT_VEHICLE_ID))
	var selected_helmet := String(_selected_items.get(HELMET_CATEGORY, DEFAULT_HELMET_ID))
	config.set_value(SELECTED_SECTION, String(VEHICLE_CATEGORY), selected_vehicle)
	config.set_value(SELECTED_SECTION, String(HELMET_CATEGORY), selected_helmet)
	for key: Variant in _settings:
		config.set_value(SETTINGS_SECTION, String(key), _settings[key])
	return config.save(profile_path) == OK


func _read_nonnegative_int(
	config: ConfigFile, section: String, key: String, default_value: int
) -> int:
	var value: Variant = config.get_value(section, key, default_value)
	if typeof(value) != TYPE_INT:
		return default_value
	return maxi(int(value), 0)


func _get_owned_items(category: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var raw_items: Variant = _owned_items.get(category, [])
	if raw_items is Array:
		for raw_item: Variant in raw_items:
			if raw_item is StringName:
				result.append(raw_item)
			elif raw_item is String:
				result.append(StringName(raw_item))
	return result


func _to_packed_strings(items: Array[StringName]) -> PackedStringArray:
	var result := PackedStringArray()
	for item_id: StringName in items:
		result.append(String(item_id))
	return result


func _is_valid_item(category: StringName, item_id: StringName) -> bool:
	return not item_id.is_empty() and (category == VEHICLE_CATEGORY or category == HELMET_CATEGORY)
