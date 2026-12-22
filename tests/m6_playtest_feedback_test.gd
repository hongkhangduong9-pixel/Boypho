extends SceneTree

## Headless regression checks for M6 visual playtest feedback.
## Run with: godot --headless --path . --script res://tests/m6_playtest_feedback_test.gd

const MAIN_SCENE := preload("res://scenes/main.tscn")
const MAX_SPEED_KMH := 200.0

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("== M6 playtest feedback visual test")
	var game_root := MAIN_SCENE.instantiate() as Node3D
	_check(game_root != null, "load integrated game scene")
	if game_root == null:
		_finish()
		return

	root.add_child(game_root)
	await process_frame
	var world := game_root.get_node_or_null("WorldManager") as Node3D
	var hud := game_root.get_node_or_null("HUD") as CanvasLayer
	_check(world != null, "integrated scene has WorldManager")
	_check(hud != null, "integrated scene has HUD")
	if world != null:
		_test_road_lamps(world)
		_test_compact_warning_pulse(world)
	if hud != null:
		_test_speed_wind_streaks(hud)
	_test_visible_police_chase(game_root)

	root.remove_child(game_root)
	game_root.free()
	_finish()


func _test_road_lamps(world: Node3D) -> void:
	print("-- Brighter two-sided street lamps")
	var lamps: Array[Node] = []
	for node: Node in world.find_children("*", "Node3D", true, false):
		if String(node.name).begins_with("StreetLamp_"):
			lamps.append(node)

	var left_lamps: int = 0
	var right_lamps: int = 0
	var bright_glows: int = 0
	var complete_lamps: int = 0
	for lamp: Node in lamps:
		var lamp_node := lamp as Node3D
		if lamp_node.position.x < 0.0:
			left_lamps += 1
		else:
			right_lamps += 1
		var glow := lamp.get_node_or_null("Glow") as MeshInstance3D
		var cone := lamp.get_node_or_null("LightCone") as MeshInstance3D
		var pool := lamp.get_node_or_null("RoadPool") as MeshInstance3D
		if glow != null and cone != null and pool != null:
			complete_lamps += 1
		if glow != null:
			var material := glow.material_override as StandardMaterial3D
			if material != null and material.emission_enabled and material.emission_energy_multiplier >= 3.0:
				bright_glows += 1
	_check(lamps.size() == 48, "48 street lamps cover the pooled road segments")
	_check(left_lamps == 24 and right_lamps == 24, "street lamps are balanced on both road sides")
	_check(complete_lamps == 48, "each lamp has a glow, translucent cone and road pool")
	_check(bright_glows == 48, "each lamp glow uses warm high-emission material")
	_check(
		world.find_children("*", "Light3D", true, false).is_empty(),
		"road lamps add no dynamic Light3D"
	)

	var lane_dash := world.get_node_or_null("RoadSegment00/LaneDash") as MeshInstance3D
	var dash_material: StandardMaterial3D = null
	if lane_dash != null:
		dash_material = lane_dash.material_override as StandardMaterial3D
	_check(
		dash_material != null and dash_material.emission_enabled,
		"lane markings stay emissive and readable at night"
	)


func _test_compact_warning_pulse(world: Node3D) -> void:
	print("-- Compact translucent obstacle warning pulse")
	world.call("reset_world", 7319)
	world.call("advance_world", 0.6, MAX_SPEED_KMH)
	var active_hazards: Array = world.get("_active_hazards")
	var warning_strip: MeshInstance3D = null
	var warning_beacon: MeshInstance3D = null
	for raw_entry: Variant in active_hazards:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		var node := entry.get("node") as Node3D
		if node == null:
			continue
		var strip := node.get_node_or_null("WarningStrip") as MeshInstance3D
		var beacon := node.get_node_or_null("WarningBeacon") as MeshInstance3D
		if strip != null and beacon != null and strip.visible and beacon.visible:
			warning_strip = strip
			warning_beacon = beacon
			break

	_check(
		warning_strip != null and warning_beacon != null,
		"warning strip and beacon appear before the hazard"
	)
	if warning_strip == null or warning_beacon == null:
		return

	var strip_mesh := warning_strip.mesh as BoxMesh
	var beacon_mesh := warning_beacon.mesh as BoxMesh
	_check(
		strip_mesh != null and strip_mesh.size.x <= 1.3 and strip_mesh.size.z <= 6.3,
		"warning strip remains compact"
	)
	_check(
		beacon_mesh != null and beacon_mesh.size.x <= 0.8 and beacon_mesh.size.z <= 0.15,
		"warning beacon remains compact"
	)
	_check(
		_material_is_translucent(warning_strip.material_override, 0.35),
		"warning strip is translucent"
	)
	_check(
		_material_is_translucent(warning_beacon.material_override, 0.5),
		"warning beacon is translucent"
	)

	var start_y: float = warning_beacon.position.y
	var start_scale: Vector3 = warning_beacon.scale
	var pulse_changed: bool = false
	var stayed_visible: bool = true
	for _step in range(3):
		world.call("advance_world", 0.04, MAX_SPEED_KMH)
		stayed_visible = stayed_visible and warning_strip.visible and warning_beacon.visible
		var y_changed: bool = absf(warning_beacon.position.y - start_y) > 0.001
		var scale_changed: bool = warning_beacon.scale.distance_to(start_scale) > 0.001
		if y_changed or scale_changed:
			pulse_changed = true
	_check(stayed_visible, "warning remains on during its pulse")
	_check(pulse_changed, "warning beacon animates smoothly instead of blinking off")


func _material_is_translucent(material: Material, max_alpha: float) -> bool:
	if not material is StandardMaterial3D:
		return false
	var standard_material := material as StandardMaterial3D
	return (
		standard_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and standard_material.albedo_color.a > 0.0
		and standard_material.albedo_color.a < max_alpha
	)


func _test_speed_wind_streaks(hud: CanvasLayer) -> void:
	print("-- Speed-dependent wind streak HUD effect")
	var wind := hud.get_node_or_null("WindStreaks") as Control
	_check(wind != null, "HUD contains the wind-streak layer")
	if wind == null:
		return
	_check(
		wind.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"wind layer does not intercept touch input"
	)

	hud.call("set_speed", 50.0)
	_check(is_zero_approx(float(hud.call("get_wind_intensity"))), "wind effect is off at normal speed")
	_check(not wind.visible, "wind layer is hidden below its speed threshold")
	hud.call("set_speed", 100.0)
	var mid_intensity: float = float(hud.call("get_wind_intensity"))
	_check(mid_intensity > 0.0 and mid_intensity < 1.0, "wind intensity eases in with speed")
	hud.call("set_speed", MAX_SPEED_KMH)
	_check(
		is_equal_approx(float(hud.call("get_wind_intensity")), 1.0),
		"wind effect reaches full strength at 200 km/h"
	)
	_check(wind.visible, "wind streaks show at maximum speed")
	hud.call("reset_hud")
	_check(
		is_zero_approx(float(hud.call("get_wind_intensity"))) and not wind.visible,
		"HUD reset clears wind streaks"
	)


func _test_visible_police_chase(game_root: Node3D) -> void:
	print("-- Police stays inside the chase-camera frame")
	game_root.call("_restart_run")
	var player := game_root.get_node_or_null("PlayerController") as CharacterBody3D
	var police := game_root.get_node_or_null("PoliceChaseVisual") as Node3D
	var pursuit := game_root.get_node_or_null("PursuitController")
	_check(
		player != null and police != null and pursuit != null,
		"root scene has player, police and pursuit controller"
	)
	if player == null or police == null or pursuit == null:
		return

	player.call("_update_camera", 1.0)
	game_root.call("_update_police_visual", 0.016)
	var camera := player.get_node_or_null("Camera3D") as Camera3D
	_check(camera != null, "player has the chase camera")
	if camera == null:
		return

	var camera_back: float = absf(camera.global_position.z - player.global_position.z)
	var initial_police_gap: float = absf(police.global_position.z - player.global_position.z)
	_check(
		police.visible and initial_police_gap < camera_back,
		"CSGT is visible between player and chase camera"
	)
	var police_upper_body := police.global_position + Vector3(0.0, 1.4, 0.0)
	_check(
		camera.is_position_in_frustum(police_upper_body),
		"CSGT upper body is inside the actual chase-camera frustum"
	)

	pursuit.call("report_hit", 1)
	game_root.call("_update_police_visual", 0.016)
	var close_gap: float = absf(police.global_position.z - player.global_position.z)
	_check(close_gap < initial_police_gap, "CSGT visibly closes after a light hit")
	pursuit.call("report_clean_time", 5.0)
	game_root.call("_update_police_visual", 0.016)
	var recovered_gap: float = absf(police.global_position.z - player.global_position.z)
	_check(recovered_gap > close_gap, "CSGT falls back after clean driving")

	player.set("speed_kmh", MAX_SPEED_KMH)
	player.call("_update_camera", 1.0)
	game_root.call("_update_police_visual", 0.016)
	var fast_camera := player.get_node_or_null("Camera3D") as Camera3D
	var fast_police_upper_body := police.global_position + Vector3(0.0, 1.4, 0.0)
	_check(
		fast_camera != null and fast_camera.is_position_in_frustum(fast_police_upper_body),
		"CSGT remains in frame when the camera pulls back at high speed"
	)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % description)
	else:
		_failures += 1
		printerr("  FAIL %s" % description)


func _finish() -> void:
	if _failures == 0:
		print("M6 PLAYTEST FEEDBACK TEST PASSED (%d checks)" % _checks)
		quit(0)
	else:
		printerr("M6 PLAYTEST FEEDBACK TEST FAILED: %d/%d checks failed" % [_failures, _checks])
		quit(1)
