# Ánh sáng, camera rung/nghiêng, lời thoại hài, turbo và đạo diễn cảnh ngã.
extends Node3D

var player: PlayerController
var stunts: Node3D
var police: Node3D
var shake := 0.0
var boost := 0.0
var combo := 0
var gap := 1.0
var taunt_t := 0.0
var dead_t := -1.0
var blink: Array = []
var stars := Node3D.new()
var sfx: Node
var flame: CPUParticles3D
var sparks: CPUParticles3D
var screen := ColorRect.new()
var rain := CPUParticles3D.new()
var _braking := false
var block: Node3D
var doll: Node3D


func _ready() -> void:
	process_physics_priority = 10  # chạy sau camera của xe
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-42, 35, 0)
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.8
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)
	var head := SpotLight3D.new()
	head.position = Vector3(0, 1.0, -0.8)
	head.rotation_degrees.x = -7
	head.light_color = Color(1.0, 0.9, 0.7)
	head.light_energy = 7.0
	head.spot_range = 32.0
	head.spot_angle = 30.0
	player.add_child(head)
	for c in [Color.RED, Color.BLUE]:
		var o := OmniLight3D.new()
		o.light_color = c
		o.omni_range = 8.0
		o.position = Vector3(-0.4 if c == Color.RED else 0.4, 1.4, 0)
		police.add_child(o)
		blink.append(o)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.5, 0.012)
	var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.albedo_color = Color(0.6, 0.75, 1.0, 0.3)
	drop.material = wet
	rain.mesh = drop
	rain.amount = 260
	rain.lifetime = 0.6
	rain.preprocess = 0.6
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(10, 0.5, 18)
	rain.direction = Vector3(0, -1, 0.35)
	rain.spread = 2.0
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 18.0
	rain.position = Vector3(0, 9, -12)
	add_child(rain)
	block = preload("res://gameplay/blockade.gd").new()
	block.juice = self
	add_child(block)
	add_child(stars)
	for i in 5:
		var s := Label3D.new()
		s.text = "★"
		s.font_size = 96
		s.modulate = Color.YELLOW
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.position = Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5)) * 0.5
		stars.add_child(s)
	stars.visible = false
	sfx = preload("res://gameplay/sfx.gd").new()
	sfx.juice = self
	add_child(sfx)
	flame = _particles(player, Color(0.3, 0.8, 1.0), 40, 0.22, 7.0, Vector3(0, 0, 1), 9.0)
	flame.position = Vector3(0.15, 0.45, 1.0)
	sparks = _particles(player, Color(1.0, 0.6, 0.15), 36, 0.35, 6.0, Vector3(0, 0.5, 1), 30.0)
	sparks.position = Vector3(0, 0.08, 0.7)
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	screen.color = Color.TRANSPARENT
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(screen)
	if OS.has_feature("android"):  # CHẾ ĐỘ AN TOÀN: thử khoanh vùng lỗi văng
		moon.shadow_enabled = false
		for n: Node3D in [moon, head, rain] + blink:
			n.visible = false
		var env := (get_parent().get_node("WorldEnvironment") as WorldEnvironment).environment
		env.glow_enabled = false


func _particles(parent: Node, color: Color, amount: int, life: float, speed: float, dir: Vector3, spread: float) -> CPUParticles3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.09
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	mesh.material = m
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_curve = curve
	parent.add_child(p)
	return p


func burst(at: Vector3, color: Color, amount: int, speed: float) -> void:
	var p := _particles(self, color, amount, 0.8, speed, Vector3.UP, 75.0)
	p.global_position = at
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(p.queue_free)


func flash(color: Color) -> void:
	screen.color = color
	screen.create_tween().tween_property(screen, "color:a", 0.0, 0.35)


func bounced(at: Vector3, strength: float) -> void:
	sfx.play("thud", clampf(strength - 9.0, -12.0, 3.0), randf_range(0.8, 1.2))
	burst(at, Color(0.55, 0.55, 0.6), 18, 3.5)
	burst(at, Color(1.0, 0.7, 0.2), 12, 6.0)
	shake = maxf(shake, minf(strength * 0.015, 0.2))


func launched() -> void:
	sfx.play("jump")


func landed() -> void:
	sfx.play("thud", 2.0)
	shake = 0.18
	burst(player.global_position + Vector3(0, 0.1, 0.4), Color(1.0, 0.7, 0.2), 30, 6.0)
	var pv: Node3D = player.get_node("VisualPivot")
	pv.scale = Vector3(1.2, 0.75, 1.1)
	pv.create_tween().tween_property(pv, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func say(text: String, at: Vector3, color := Color.WHITE) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.outline_size = 24
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.global_position = at
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", at.y + 0.8, 0.8)
	tw.tween_callback(l.queue_free)


func near_miss(_points: int) -> void:
	if player.airborne:
		return
	combo += 1
	sfx.play("whoosh", -2.0, randf_range(0.9, 1.2))
	sfx.play("ding", -4.0, 1.0 + mini(combo, 8) * 0.09)
	say("NƯỚC MÍA TURBO!" if combo % 3 == 0 else "NÉ ĐẸP x%d" % combo, player.global_position + Vector3(0, 2.1, -4), Color(0.4, 1.0, 0.9))
	boost = maxf(boost, 0.25)
	if combo % 3 == 0:
		player.speed_kmh = minf(player.speed_kmh + 35.0, 200.0)
		boost = 1.0
		sfx.play("turbo")
		flash(Color(0.3, 0.9, 1.0, 0.25))


func hit() -> void:
	combo = 0
	shake = 0.25
	sfx.play("hit", 3.0)
	flash(Color(1.0, 0.1, 0.05, 0.35))
	burst(player.global_position + Vector3(0, 0.6, -0.8), Color(1.0, 0.65, 0.15), 30, 7.0)
	say("ÁI DA!", player.global_position + Vector3(0, 2.0, -2), Color.ORANGE)


func start_death() -> void:
	dead_t = 0.0
	shake = 0.35
	Engine.time_scale = 0.3
	sfx.play("crash", 4.0)
	sfx.play("scream", 2.0)
	doll = preload("res://gameplay/ragdoll.gd").new()
	add_child(doll)
	doll.follow = stunts.rider
	doll.start(player.global_position, Vector3(randf_range(-3, 3), 9.0, -clampf(player.speed_kmh / 7.2, 5.0, 20.0)))
	flash(Color(1.0, 1.0, 1.0, 0.7))
	var front := player.global_position + Vector3(0, 0.7, -0.9)
	burst(front, Color(1.0, 0.65, 0.15), 60, 11.0)
	burst(front, Color(0.6, 0.8, 0.9), 30, 7.0)
	flame.emitting = false
	sparks.emitting = false
	say("BỐP!!!", player.global_position + Vector3(0, 1.8, -1.5), Color.RED)


func reset() -> void:
	block.reset()
	if doll:
		doll.follow = null  # nếu không, frame cuối của ragdoll ẩn lại người lái
		doll.queue_free()
		doll = null
	if stunts.rider:
		stunts.rider.visible = true
	dead_t = -1.0
	combo = 0
	shake = 0.0
	boost = 0.0
	stars.visible = false
	screen.color = Color.TRANSPARENT
	flame.emitting = false
	sparks.emitting = false
	sfx.play("horn", -3.0)
	flash(Color(0, 0, 0, 1))
	say("CHẠY!", player.global_position + Vector3(0, 2.4, -5), Color.YELLOW)


func _physics_process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in blink.size():
		blink[i].light_energy = 5.0 if int(t * 8.0) % 2 == i else 0.2
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	shake = move_toward(shake, 0.0, delta * 0.8)
	boost = move_toward(boost, 0.0, delta)
	cam.h_offset = randf_range(-shake, shake)
	cam.v_offset = randf_range(-shake, shake)
	if dead_t >= 0.0:
		_death_show(delta)
		return
	flame.emitting = boost > 0.3 or player._action_axis > 0.5
	sparks.emitting = not player.airborne and (player._action_axis < -0.3)
	var braking: bool = player._action_axis < -0.3 and not player.airborne
	if braking and not _braking:
		sfx.play("brake", -4.0)
	_braking = braking
	cam.rotate_object_local(Vector3.BACK, -player.velocity.x * 0.012)
	cam.fov += boost * 14.0
	taunt_t -= delta
	if gap < 0.45 and taunt_t <= 0.0 and police.visible:
		taunt_t = 4.0
		sfx.play("whistle", -5.0)
		say(["TẤP VÀO LỀ!", "Nón bảo hiểm đâu?", "Đứng lại cho anh!"].pick_random(), police.global_position + Vector3(0, 2.2, -0.5))


# Máy quay bám người văng, CSGT trờ tới hỏi giấy tờ, sao quay trên đầu.
func _death_show(delta: float) -> void:
	var before := dead_t
	dead_t += delta
	if dead_t > 0.25:
		Engine.time_scale = 1.0
	var who: Node3D = stunts.rider if stunts.rider else player
	var at := who.global_position + Vector3(0, 0, -0.8)
	var cam: Camera3D = stunts.cam
	if not cam.current:
		cam.global_transform = player.get_node("Camera3D").global_transform
		cam.current = true
	var k := 1.0 - exp(-4.0 * delta)
	cam.global_position = cam.global_position.lerp(at + Vector3(2.2, 2.0, 4.0), k)
	cam.look_at(at + Vector3(0, 0.3, 0))
	cam.fov = lerpf(cam.fov, 52.0, k)
	if dead_t > 1.0:
		police.global_position = police.global_position.lerp(at + Vector3(-1.4, -at.y, 1.2), k)
		stars.visible = true
		stars.global_position = at + Vector3(0, 0.6, -0.7)
		stars.rotate_y(delta * 5.0)
	if before < 1.5 and dead_t >= 1.5:
		say("Giấy tờ xe đâu em?", police.global_position + Vector3(0, 2.3, 0), Color.YELLOW)
