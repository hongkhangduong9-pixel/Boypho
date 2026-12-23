# Ngã tư bị xe chắn: quay chậm, chạm màn hình để nhảy qua.
extends Node3D
const Models := preload("res://assets/models/models.gd")
var juice: Node3D
var wait := 14.0
var wall: Node3D
var from_z := 1.0  # <= 0: đang nhảy
var prompt := Label.new()


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	prompt.text = "⚠ NGÃ TƯ BỊ CHẶN ⚠\n👆 CHẠM ĐỂ NHẢY!"
	prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 64)
	prompt.add_theme_color_override("font_color", Color.YELLOW)
	prompt.add_theme_constant_override("outline_size", 16)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.visible = false
	layer.add_child(prompt)


func reset() -> void:
	if wall:
		wall.queue_free()
		wall = null
	if from_z <= 0.0:
		juice.player.airborne = false
	juice.player.get_node("VisualPivot").position.y = 0.0
	from_z = 1.0
	wait = 14.0
	prompt.visible = false
	Engine.time_scale = 1.0


func _input(e: InputEvent) -> void:
	var tap := (e is InputEventScreenTouch or e is InputEventMouseButton) and e.is_pressed()
	if prompt.visible and (tap or e.is_action_pressed("ui_accept")):
		from_z = minf(wall.position.z, 0.0)
		juice.player.airborne = true
		prompt.visible = false
		Engine.time_scale = 1.0
		juice.sfx.play("jump", 3.0)


func _physics_process(delta: float) -> void:
	var game := get_parent().get_parent()
	if game._run_finished:
		prompt.visible = false
		return
	var player: PlayerController = juice.player
	if wall == null:
		wait -= delta
		if wait <= 0.0 and juice.stunts.ramp == null and not player.airborne and not game._truck_riding and not game._truck_flying:
			wall = Node3D.new()
			add_child(wall)
			wall.position.z = -90.0
			for x in [-3.2, 0.0, 3.2]:
				Models.spawn(wall, "car", Vector3(x, 0, 0), 0.8, PI / 2)
			juice.say("PHÍA TRƯỚC BỊ CHẶN!", Vector3(0, 3.5, -30), Color.RED)
			juice.sfx.play("alarm")
		return
	game._world.clear_hazards(-5.0, 120.0)
	wall.position.z += player.speed_kmh / 3.6 * delta
	var z := wall.position.z
	var pivot: Node3D = player.get_node("VisualPivot")
	if from_z <= 0.0:
		var k := clampf((z - from_z) / (7.0 - from_z), 0.0, 1.0)
		pivot.position.y = sin(PI * k) * 3.2
		if k >= 1.0:
			game._score.add_bonus(750)
			juice.say("QUA MẶT CẢ NGÃ TƯ! +750", player.global_position + Vector3(0, 2.5, -5), Color.YELLOW)
			juice.sfx.play("win")
			juice.landed()
			reset()
			wait = randf_range(18.0, 28.0)
	elif z > -1.5:
		prompt.visible = false
		Engine.time_scale = 1.0
		juice.sfx.play("scream")
		game._on_hard_crash()
	elif z > -22.0 and not prompt.visible:
		prompt.visible = true
		Engine.time_scale = 0.35
