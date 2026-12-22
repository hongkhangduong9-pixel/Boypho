extends SceneTree

## Headless checks for M5 profile persistence, menus, garage, and settings wiring.
## Run with: godot --headless --path . --script res://tests/m5_integration_test.gd

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const TEST_PROFILE_PATH := "user://m5_integration_test.cfg"

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M5 menu and profile integration test")
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_check(packed != null, "load main game scene")
	if packed == null:
		_finish()
		return

	var game_root: Node3D = packed.instantiate() as Node3D
	_check(game_root != null, "instantiate GameRoot with meta UI")
	if game_root == null:
		_finish()
		return

	root.add_child(game_root)
	await process_frame
	var profile: Node = root.get_node_or_null("PlayerProfile")
	var menu: MainMenu = game_root.get_node_or_null("MetaUI/MainMenu") as MainMenu
	var garage: Garage = game_root.get_node_or_null("MetaUI/Garage") as Garage
	var settings: Settings = game_root.get_node_or_null("MetaUI/Settings") as Settings
	var records: Records = game_root.get_node_or_null("MetaUI/Records") as Records
	_check(profile != null, "autoload provides persistent PlayerProfile")
	_check(menu != null and garage != null and settings != null and records != null, "all M5 screens are present")
	if profile == null or menu == null or garage == null or settings == null or records == null:
		game_root.queue_free()
		_finish()
		return

	profile.set("profile_path", TEST_PROFILE_PATH)
	profile.call("_load_profile")
	_check(menu.visible and paused, "app opens into a paused main menu")
	profile.call("add_coins", 200)
	_check(menu.get_wallet_balance() == 200, "profile wallet updates the main menu")

	game_root.call("_open_garage")
	_check(garage.visible and not menu.visible, "main menu opens the garage")
	game_root.call("_on_purchase_requested", &"vehicle", &"street_neon", 150)
	_check(int(profile.call("get_wallet_balance")) == 50, "successful garage purchase spends wallet balance")
	_check(bool(profile.call("owns_item", &"vehicle", &"street_neon")), "purchase persists vehicle ownership")
	game_root.call("_on_select_requested", &"vehicle", &"street_neon")
	var snapshot: Dictionary = profile.call("get_profile_snapshot") as Dictionary
	var selected: Dictionary = snapshot.get("selected", {})
	_check(StringName(selected.get(&"vehicle", &"")) == &"street_neon", "garage selection persists")
	_check(garage.get_wallet_balance() == 50, "garage refreshes wallet after purchase")
	var body_main: MeshInstance3D = game_root.get_node("PlayerController/VisualPivot/MotorcycleVisual/Chassis/BodyMain") as MeshInstance3D
	var body_material: StandardMaterial3D = body_main.get_active_material(0) as StandardMaterial3D
	_check(body_material != null and body_material.albedo_color == Color(0.04, 0.72, 0.84, 1.0), "selected bike changes fairing color in gameplay")
	profile.call("add_coins", 100)
	game_root.call("_on_purchase_requested", &"helmet", &"visor_cyan", 80)
	game_root.call("_on_select_requested", &"helmet", &"visor_cyan")
	var visor: MeshInstance3D = game_root.get_node("PlayerController/VisualPivot/MotorcycleVisual/Rider/Visor") as MeshInstance3D
	var visor_material: StandardMaterial3D = visor.get_active_material(0) as StandardMaterial3D
	_check(visor_material != null and visor_material.albedo_color == Color(0.04, 0.75, 0.92, 1.0), "selected helmet changes visor color in gameplay")

	game_root.call("_on_setting_changed", &"steer_sensitivity", 1.25)
	game_root.call("_on_setting_changed", &"high_graphics", false)
	_check(is_equal_approx(float(game_root.get("_steer_sensitivity")), 1.25), "steer sensitivity applies to gameplay")
	_check(is_equal_approx(root.get_viewport().scaling_3d_scale, 0.75), "low graphics setting reduces 3D render scale")
	_check(is_equal_approx(float(profile.call("get_setting", &"steer_sensitivity", 1.0)), 1.25), "settings persist through PlayerProfile")
	_check(settings.visible == false and records.visible == false, "other meta screens remain hidden")

	game_root.call("_open_records")
	_check(records.visible and records.get_wallet_balance() == 50, "records screen shows current wallet")
	game_root.call("_start_run_from_menu")
	_check(not paused and not menu.visible, "play starts the game and hides menus")
	_check(bool(game_root.get_node("DriveControls").get("_controls_enabled")), "play enables driving controls")
	game_root.call("_on_menu_requested")
	_check(paused and menu.visible, "game over menu action returns to the main menu")

	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	paused = false
	root.remove_child(game_root)
	game_root.free()
	_finish()


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _finish() -> void:
	if _failures == 0:
		print("M5 INTEGRATION TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M5 INTEGRATION TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
