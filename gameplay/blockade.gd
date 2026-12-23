# Sự kiện ngã tư (vuốt lên) / xe tải chắn ngang (vuốt xuống) và coin mạng.
extends Node3D
const Hz := preload("res://world/hazard_visuals.gd")
var juice: Node3D
var wait := 10.0
var wall: Node3D
var truck := true
var cars: Array[Node3D] = []
var from_z := 1.0  # <= 0: đang diễn
var starts := {}
var prompt := Label.new()
var hud := Label.new()
var lives := 0
var coin: Node3D
var coin_wait := 6.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	for l: Label in [prompt, hud]:
		l.add_theme_constant_override("outline_size", 16)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(l)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 96)
	prompt.add_theme_color_override("font_color", Color.YELLOW)
	prompt.visible = false
	hud.position = Vector2(30, 100)
	hud.add_theme_font_size_override("font_size", 40)
	hud.add_theme_color_override("font_color", Color(1, 0.4, 0.45))


func reset() -> void:
	_end()
	if coin:
		coin.queue_free()
		coin = null
	lives = 0
	hud.text = ""
	wait = 10.0
	truck = true


func _end() -> void:
	if wall:
		wall.queue_free()
		wall = null
	cars.clear()
	if from_z <= 0.0:
		juice.player.airborne = false
		juice.stunts._cine_end()
		juice.player.get_node("VisualPivot").transform = Transform3D.IDENTITY
	from_z = 1.0
	prompt.visible = false
	Engine.time_scale = 1.0


func use_life() -> bool:
	if lives <= 0:
		return false
	lives -= 1
	hud.text = "MẠNG +%d" % lives if lives > 0 else ""
	var at: Vector3 = juice.player.global_position + Vector3(0, 0.8, -1.5)
	for c: Color in [Color.ORANGE, Color.WHITE, Color(0.3, 0.5, 1.0)]:
		juice.burst(at, c, 35, 11.0)
	juice.sfx.play("crash")
	juice.shake = 0.3
	juice.say("VỠ TAN!", at + Vector3(0, 1.4, -2), Color.YELLOW)
	return true


func _input(e: InputEvent) -> void:
	var dir := 0.0
	if e is InputEventScreenTouch and e.pressed:
		starts[e.index] = e.position
	elif e is InputEventScreenDrag and starts.has(e.index):
		var d: Vector2 = e.position - starts[e.index]
		if absf(d.y) > 60.0 and absf(d.y) > absf(d.x):
			dir = signf(d.y)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and absf(e.relative.y) > 12.0:
		dir = signf(e.relative.y)
	elif e.is_action_pressed("ui_up"):
		dir = -1.0
	elif e.is_action_pressed("ui_down"):
		dir = 1.0
	if prompt.visible and dir == (1.0 if truck else -1.0):
		from_z = minf(wall.position.z, 0.0)
		juice.player.airborne = true
		prompt.visible = false
		juice.sfx.play("jump", 3.0, 0.7 if truck else 1.0)
		juice.burst(juice.player.global_position, Color(1.0, 0.6, 0.15), 40, 8.0)


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color * 0.2
	mesh.material = m
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.position = at
	wall.add_child(i)


func _spawn() -> void:
	truck = not truck
	wall = Node3D.new()
	add_child(wall)
	wall.position.z = -90.0
	if truck:  # gầm cao 1,7 m
		_box(Vector3(13, 1.7, 2.4), Vector3(-0.5, 2.65, 0), Color(0.8, 0.82, 0.9))
		_box(Vector3(13, 0.18, 2.5), Vector3(-0.5, 1.8, 0), Color(1.0, 0.7, 0.0))
		_box(Vector3(2.4, 2.8, 2.5), Vector3(7.3, 2.0, 0), Color(0.9, 0.18, 0.12))
		for x: float in [-6.4, -5.5, 6.0, 7.6]:
			_box(Vector3(0.7, 1.2, 2.6), Vector3(x, 0.6, 0), Color(0.04, 0.04, 0.05))
	else:
		_box(Vector3(40, 0.02, 11), Vector3(0, 0.02, 0), Color(0.07, 0.08, 0.1))
		for x in range(-4, 5):
			_box(Vector3(0.6, 0.02, 2.0), Vector3(x * 1.1, 0.04, 6.8), Color.WHITE)
		for i in 4:
			var c: Node3D = Hz.build_hazard_node("car", juice.get_parent()._world._hazard_materials)
			wall.add_child(c)
			var d := 1.0 if i < 2 else -1.0
			c.position = Vector3(-15.0 + i * 8.0, 0.05, -2.4 * d)
			c.rotation.y = d * PI / 2
			c.set_meta("v", d * 10.0)
			cars.append(c)
	juice.say("XE TẢI CHẮN ĐƯỜNG!" if truck else "NGÃ TƯ!", Vector3(0, 4.0, -30), Color.RED)
	juice.sfx.play("alarm")


func _coins(delta: float, player: PlayerController) -> void:
	if coin == null:
		coin_wait -= delta
		if coin_wait > 0.0 or wall != null:
			return
		coin = Node3D.new()
		add_child(coin)
		coin.position = Vector3([-3.0, 0.0, 3.0].pick_random(), 1.0, -70.0)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.65
		disc.bottom_radius = 0.65
		disc.height = 0.12
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(1.0, 0.8, 0.15)
		gold.emission_enabled = true
		gold.emission = gold.albedo_color
		disc.material = gold
		var mi := MeshInstance3D.new()
		mi.mesh = disc
		mi.rotation.x = PI / 2
		coin.add_child(mi)
		var l := Label3D.new()
		l.text = "+1"
		l.font_size = 140
		l.outline_size = 36
		l.modulate = Color(1.0, 0.15, 0.25)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		coin.add_child(l)
		return
	coin.position.z += player.speed_kmh / 3.6 * delta
	coin.rotate_y(delta * 4.0)
	var got := absf(coin.position.z) < 1.5 and absf(player.global_position.x - coin.position.x) < 1.3
	if got:
		lives = mini(lives + 1, 3)
		hud.text = "MẠNG +%d" % lives
		juice.sfx.play("win")
	if got or coin.position.z > 8.0:
		coin.queue_free()
		coin = null
		coin_wait = randf_range(10.0, 16.0)


func _act(player: PlayerController, k: float) -> void:
	var pivot: Node3D = player.get_node("VisualPivot")
	var w := sin(PI * k)
	var eye: Vector3
	if truck:  # nằm sát đất, máy quay vòng qua nóc xe
		pivot.rotation.z = 1.35 * smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.8, 1.0, k))
		eye = player.global_position + Vector3(2.8 * w, 1.2 + 5.0 * w, lerpf(4.5, -4.0, k))
	else:  # bay cao, xoay ngang 1 vòng
		pivot.position.y = 4.2 * w
		pivot.rotation.y = TAU * smoothstep(0.1, 0.9, k)
		var a := lerpf(-0.9, 0.9, k)
		eye = pivot.global_position + Vector3(sin(a) * 4.0, 1.0 - w * 0.9, cos(a) * 4.0)
	var at := pivot.global_position + Vector3(0, 0.6, 0)
	var blend := smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.85, 1.0, k))
	var main: Camera3D = player.get_node("Camera3D")
	var st: Node3D = juice.stunts
	st.cam.global_transform = main.global_transform.interpolate_with(Transform3D(Basis(), eye).looking_at(at), blend)
	st.cam.fov = lerpf(main.fov, 48.0, blend)
	st.cam.current = true
	Engine.time_scale = lerpf(1.0, 0.3, blend)
	var h := get_viewport().get_visible_rect().size.y * 0.11 * blend
	st.bars[0].offset_bottom = h
	st.bars[1].offset_top = -h


func _physics_process(delta: float) -> void:
	var game := get_parent().get_parent()
	if game._run_finished:
		prompt.visible = false
		return
	var player: PlayerController = juice.player
	_coins(delta, player)
	if wall == null:
		wait -= delta
		if wait <= 0.0 and juice.stunts.ramp == null and not player.airborne:
			_spawn()
		return
	juice.stunts.next_m = player.distance_m + 100.0  # không chen dốc vào sự kiện
	game._world.clear_hazards(-5.0, 120.0)
	wall.position.z += player.speed_kmh / 3.6 * delta
	var z := wall.position.z
	for c in cars:
		c.position.x = wrapf(c.position.x + c.get_meta("v") * delta, -16.0, 16.0)
	if from_z <= 0.0:
		var k := clampf((z - from_z) / (10.0 - from_z), 0.0, 1.0)
		_act(player, k)
		if k >= 1.0:
			var pts := 1000 if truck else 750
			game._score.add_bonus(pts)
			juice.say("QUÁ ĐỈNH! +%d" % pts, player.global_position + Vector3(0, 2.5, -5), Color.YELLOW)
			juice.sfx.play("win")
			_end()
			juice.landed()
			wait = randf_range(12.0, 20.0)
	elif z > -2.0:
		if use_life():
			_end()
			wait = randf_range(12.0, 20.0)
		else:
			prompt.visible = false
			Engine.time_scale = 1.0
			juice.sfx.play("scream")
			game._on_hard_crash()
	elif z > -24.0:
		if not prompt.visible:
			starts.clear()
			prompt.text = "⬇\nVUỐT XUỐNG!" if truck else "⬆\nVUỐT LÊN!"
			prompt.visible = true
		Engine.time_scale = 0.25
