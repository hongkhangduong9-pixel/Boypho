extends SceneTree
## Smoke test mốc 1 — chạy headless bằng Godot 4.8:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Kiểm tra: đúng engine 4.8, main scene load được và là scene 3D tối thiểu,
## export preset Android khớp đúng đường dẫn APK mà workflow dùng.

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const EXPORT_PRESETS_PATH := "res://export_presets.cfg"
const PRESET_NAME := "Android"
const EXPECTED_APK_PATH := "build/tap-vao-le-debug.apk"
const EXPECTED_PACKAGE := "com.antigem.tapvaole"
const EXPECTED_ABI := "arm64-v8a"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	print("== Smoke test Tấp Vào Lề! (Godot %s)" % Engine.get_version_info().get("string", "?"))
	_test_engine_version()
	_test_landscape_setting()
	_test_main_scene()
	_test_export_preset()
	if _failures == 0:
		print("SMOKE TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("SMOKE TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _test_engine_version() -> void:
	print("-- Engine")
	var info: Dictionary = Engine.get_version_info()
	var major := int(info.get("major", 0))
	var minor := int(info.get("minor", 0))
	_check(major == 4 and minor == 8, "Godot 4.8 (đang chạy: %s)" % String(info.get("string", "?")))


func _test_landscape_setting() -> void:
	print("-- Display orientation")
	var orientation := int(ProjectSettings.get_setting("display/window/handheld/orientation", -1))
	_check(orientation == 0, "project orientation = landscape (0; thực tế: %d)" % orientation)


func _test_main_scene() -> void:
	print("-- Main scene")
	var main_scene_setting := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(main_scene_setting == MAIN_SCENE_PATH, "application/run/main_scene = %s" % MAIN_SCENE_PATH)

	var packed := load(MAIN_SCENE_PATH) as PackedScene
	_check(packed != null, "load được %s" % MAIN_SCENE_PATH)
	if packed == null:
		return

	var root := packed.instantiate()
	_check(root != null, "instantiate được main scene")
	if root == null:
		return

	_check(str(root.name) == "GameRoot", "root tên GameRoot (thực tế: %s)" % str(root.name))
	_check(root is Node3D, "root là Node3D")

	get_root().add_child(root)

	var cameras := root.find_children("*", "Camera3D", true, false)
	_check(cameras.size() >= 1, "có ít nhất 1 Camera3D")
	var has_current_camera := false
	for node in cameras:
		if node is Camera3D and node.current:
			has_current_camera = true
			break
	_check(has_current_camera, "có Camera3D đang current")

	var environments := root.find_children("*", "WorldEnvironment", true, false)
	_check(environments.size() >= 1, "có WorldEnvironment")

	get_root().remove_child(root)
	root.free()


func _test_export_preset() -> void:
	print("-- Export preset")
	var cfg := ConfigFile.new()
	var err := cfg.load(EXPORT_PRESETS_PATH)
	_check(err == OK, "đọc được %s" % EXPORT_PRESETS_PATH)
	if err != OK:
		return

	var preset_section := ""
	for section in cfg.get_sections():
		if section.begins_with("preset.") and String(cfg.get_value(section, "name", "")) == PRESET_NAME:
			preset_section = section
			break
	_check(not preset_section.is_empty(), "tìm thấy preset \"%s\" trong export_presets.cfg" % PRESET_NAME)
	if preset_section.is_empty():
		return

	var options_section := preset_section + ".options"
	_check(String(cfg.get_value(preset_section, "platform", "")) == "Android", "preset platform = Android")

	var export_path := String(cfg.get_value(preset_section, "export_path", ""))
	_check(export_path == EXPECTED_APK_PATH, "export_path = %s (thực tế: %s)" % [EXPECTED_APK_PATH, export_path])

	# Workflow đặt biến APK_PATH; preset và workflow phải trỏ cùng một file.
	var workflow_apk_path := OS.get_environment("APK_PATH")
	if workflow_apk_path.is_empty():
		workflow_apk_path = EXPECTED_APK_PATH
	_check(export_path == workflow_apk_path, "export_path khớp APK_PATH của workflow (%s)" % workflow_apk_path)

	var package_name := String(cfg.get_value(options_section, "package/unique_name", ""))
	_check(package_name == EXPECTED_PACKAGE, "package/unique_name = %s (thực tế: %s)" % [EXPECTED_PACKAGE, package_name])

	var abi_enabled := bool(cfg.get_value(options_section, "architectures/" + EXPECTED_ABI, false))
	_check(abi_enabled, "bật kiến trúc %s" % EXPECTED_ABI)
