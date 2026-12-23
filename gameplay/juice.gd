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
	combo += 1
	var at := player.global_position + Vector3(0, 2.0, -3)
	if combo % 3 == 0:
		player.speed_kmh = minf(player.speed_kmh + 35.0, 200.0)
		boost = 1.0
		say("NƯỚC MÍA TURBO!", at, Color.GREEN_YELLOW)
	else:
		say(["HÚ HỒN!", "SUÝT NỮA!", "ẢO MA!"].pick_random(), at, Color.CYAN)


func hit() -> void:
	combo = 0
	shake = 0.25
	say("ÁI DA!", player.global_position + Vector3(0, 2.0, -2), Color.ORANGE)


func start_death() -> void:
	dead_t = 0.0
	shake = 0.35
	Engine.time_scale = 0.3
	say("BỐP!!!", player.global_position + Vector3(0, 1.8, -1.5), Color.RED)


func reset() -> void:
	dead_t = -1.0
	combo = 0
	shake = 0.0
	boost = 0.0
	stars.visible = false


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
	cam.rotate_object_local(Vector3.BACK, -player.velocity.x * 0.012)
	cam.fov += boost * 14.0
	taunt_t -= delta
	if gap < 0.45 and taunt_t <= 0.0 and police.visible:
		taunt_t = 4.0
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
