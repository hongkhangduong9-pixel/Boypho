extends Node3D
const Models := preload("res://assets/models/models.gd")

signal death_finished
signal launched
signal landed
signal bounced(at: Vector3, strength: float)

const PIVOT_C := Vector3(0, 0.7, 0)

var player: PlayerController
var world: WorldManager
var score: RunScore
var airborne := false
var ramp: Node3D
var big := false
var next_m := 90.0
var count := 0
var t := 0.0
var dur := 1.0
var rider: Node3D
var rider_home: Transform3D
var rider_parent: Node
var bodies: Array = []
var homes: Array = []
var done_t := 0.0
var dead_time := 0.0
var label: Label3D


var cam := Camera3D.new()
var trail := CPUParticles3D.new()
var bars: Array = []


# Máy quay điện ảnh: xoay quanh xe ở góc thấp, quay chậm mượt, viền phim.
func _cine(p: float) -> void:
	var w := smoothstep(0.0, 0.25, p) * (1.0 - smoothstep(0.75, 1.0, p))
	Engine.time_scale = lerpf(1.0, 0.25 if big else 0.45, w)
	var main: Camera3D = player.get_node("Camera3D")
	var side := -1.0 if player.global_position.x > 0 else 1.0
	var a := side * lerpf(0.7, 2.2 if big else 1.6, p)
	var at := player.global_position + Vector3(0, 0.8, 0)
	var shot := Transform3D(Basis(), at + Vector3(sin(a) * 4.2, lerpf(-0.5, 1.2, p), cos(a) * 4.2))
	shot.origin.y = maxf(shot.origin.y, 0.35)
	cam.global_transform = main.global_transform.interpolate_with(shot.looking_at(at), w)
	cam.fov = lerpf(main.fov, 52.0, w)
	cam.current = true
	trail.global_position = player.global_position + Vector3(0, 0.5, 0.5)
	trail.initial_velocity_min = player.speed_kmh / 3.6
	trail.initial_velocity_max = player.speed_kmh / 3.6
	trail.emitting = true
	var h := get_viewport().get_visible_rect().size.y * 0.11 * w
	bars[0].offset_bottom = h
	bars[1].offset_top = -h


func _cine_end() -> void:
	player.get_node("Camera3D").current = true
	trail.emitting = false
	bars[0].offset_bottom = 0.0
	bars[1].offset_top = 0.0


func _ready() -> void:
	add_child(cam)
	var dof := CameraAttributesPractical.new()
	dof.dof_blur_far_enabled = true
	dof.dof_blur_far_distance = 14.0
	cam.attributes = dof
	var spark := SphereMesh.new()
	spark.radius = 0.07
	spark.height = 0.14
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.3, 0.9, 1.0)
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = 3.0
	spark.material = glow
	trail.mesh = spark
	trail.amount = 90
	trail.lifetime = 0.5
	trail.local_coords = false
	trail.direction = Vector3(0, 0, 1)
	trail.spread = 6.0
	trail.gravity = Vector3.ZERO
	trail.emitting = false
	add_child(trail)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if i == 0 else Control.PRESET_BOTTOM_WIDE)
		layer.add_child(bar)
		bars.append(bar)
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 96
	label.pixel_size = 0.005
	label.outline_size = 24
	label.modulate = Color(1, 0.85, 0.2)
	label.visible = false
	add_child(label)


func reset() -> void:
	_cine_end()
	Engine.time_scale = 1.0
	if rider and rider.get_parent() == self:
		rider.reparent(rider_parent, false)
		rider.transform = rider_home
	for h in homes:
		h[0].reparent(h[1], false)
		h[0].transform = h[2]
	homes.clear()
	bodies.clear()
	if ramp:
		ramp.queue_free()
		ramp = null
	airborne = false
	player.airborne = false
	player.stunt_zoom = 0.0
	player.get_node("VisualPivot").transform = Transform3D.IDENTITY
	label.visible = false
	next_m = 90.0
	count = 0


func _make_ramp() -> void:
	big = count % 3 == 2
	count += 1
	ramp = Node3D.new()
	add_child(ramp)
	ramp.position = Vector3([-3.0, 0.0, 3.0].pick_random(), 0, -150)
	var h := 1.9 if big else 0.85
	if not Models.spawn(ramp, "ramp_big" if big else "ramp_small"):
		var deck := PrismMesh.new()
		deck.left_to_right = 1.0
		deck.size = Vector3(6.0 if big else 3.6, h, 2.5)
		_part(deck, Vector3(0, h / 2, 0), Color(0.95, 0.7, 0.05), 0.25).rotation.y = PI / 2
		for side in [-1.3, 1.3]:
			for i in 5:
				var lamp := BoxMesh.new()
				lamp.size = Vector3(0.14, 0.14, 0.4)
				var z := 2.4 - i * 1.1 if big else 1.4 - i * 0.65
				var deck_len := deck.size.x
				_part(lamp, Vector3(side, h * clampf(0.5 - z / deck_len, 0, 1) + 0.1, z), Color(1, 0.2, 0.8) if big else Color(0.1, 0.9, 1), 3.0)
	world.clear_hazards(135.0, 168.0)


func _part(mesh: Mesh, at: Vector3, color: Color, glow: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = glow
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.position = at
	ramp.add_child(i)
	return i


func tick(delta: float, truck_busy: bool) -> void:
	var step := player.speed_kmh / 3.6 * delta
	if ramp == null:
		if player.distance_m >= next_m and not truck_busy:
			_make_ramp()
	else:
		var before := ramp.position.z
		ramp.position.z += step
		if not airborne and before < 0 and ramp.position.z >= 0 and absf(player.global_position.x - ramp.position.x) < 1.6:
			_launch()
		if ramp.position.z > 20:
			ramp.queue_free()
			ramp = null
			next_m = player.distance_m + 130.0
	if not airborne:
		return
	t += delta
	var p := minf(t / dur, 1.0)
	var pivot: Node3D = player.get_node("VisualPivot")
	player.global_position.y = 4.0 * (6.0 if big else 2.8) * p * (1.0 - p)
	_cine(p)
	if big:
		var w := sin(PI * p)
		pivot.rotation = Vector3(0.25 * w, 0.7 * w, -0.7 * w)
		pivot.position = PIVOT_C - pivot.basis * PIVOT_C
		if rider:
			rider.position = rider_home.origin + Vector3(0, 0.4, 0.5) * w
			rider.rotation.x = -0.9 * w
	else:
		pivot.rotation = Vector3(TAU * smoothstep(0.05, 0.95, p), 0, 0)
		pivot.position = PIVOT_C - pivot.basis * PIVOT_C
	label.global_position = player.global_position + Vector3(0, 2.4, -1)
	if p >= 1.0:
		_land()


func _find_rider() -> void:
	if rider == null:
		rider = player.get_node("VisualPivot").find_child("Rider", true, false)
		if rider:
			rider_home = rider.transform
			rider_parent = rider.get_parent()


func _launch() -> void:
	_find_rider()
	airborne = true
	player.airborne = true
	t = 0.0
	launched.emit()
	dur = 2.3 if big else 1.15
	var jump_m := player.speed_kmh / 3.6 * dur
	world.clear_hazards(-5.0, jump_m + 40.0)
	score.add_flight_distance(jump_m)
	label.text = ("SIÊU BAY %d m!" if big else "BACKFLIP %d m!") % roundi(jump_m)
	label.visible = true


func _land() -> void:
	_cine_end()
	airborne = false
	player.airborne = false
	player.stunt_zoom = 0.0
	player.global_position.y = 0.0
	Engine.time_scale = 1.0
	if rider:
		rider.transform = rider_home
	score.add_bonus(1000 if big else 500)
	label.visible = false
	landed.emit()


func start_death() -> void:
	Engine.time_scale = 1.0
	_cine_end()
	_find_rider()
	airborne = false
	label.visible = false
	done_t = 0.0
	dead_time = 0.0
	bodies.clear()
	var pivot: Node3D = player.get_node("VisualPivot")
	# Quán tính theo tốc độ lúc va chạm.
	var f := clampf(player.speed_kmh / 3.6, 10.0, 40.0)
	var side := player.velocity.x + randf_range(-2.0, 2.0)
	for wheel_name in ["FrontWheel", "RearWheel"]:
		_detach(pivot.find_child(wheel_name, true, false), Vector3(randf_range(-5, 5), randf_range(4, 7), -f * 0.6), Vector3(-18, 0, randf_range(-3, 3)))
	if rider:
		var helmet := rider.find_child("Helmet", true, false)
		for part_name in ["HelmetStripe", "Visor"]:
			var part := rider.find_child(part_name, true, false) as Node3D
			if part and helmet:
				homes.append([part, part.get_parent(), part.transform])
				part.reparent(helmet, true)
		_detach(helmet, Vector3(randf_range(-4, 4), 9, -f * 0.55), Vector3(8, 9, 3))
		rider.reparent(self, true)
		bodies.append(_body(rider, Vector3(side, 8.0 + f * 0.08, -f * 0.5), Vector3(-9, randf_range(-3, 3), randf_range(-3, 3))))
	bodies.append(_body(pivot, Vector3([-5.0, 5.0].pick_random(), 5.0, f * 0.12), Vector3(-5, randf_range(-3, 3), randf_range(4, 7))))


func _detach(n: Node3D, v: Vector3, spin: Vector3) -> void:
	if n == null:
		return
	homes.append([n, n.get_parent(), n.transform])
	n.reparent(self, true)
	bodies.append(_body(n, v, spin))


# Hộp bao của model, dùng để va chạm đúng với mặt đường.
func _bounds(n: Node3D) -> AABB:
	var inv := n.global_transform.affine_inverse()
	var list := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		list.append(n)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in list:
		if not m.visible or String(m.name).containsn("beam"):
			continue
		var a: AABB = (inv * m.global_transform) * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box


func _body(n: Node3D, v: Vector3, spin: Vector3) -> Dictionary:
	var box := _bounds(n)
	var e := (box.size * 0.5).clamp(Vector3.ONE * 0.08, Vector3(1.0, 1.0, 1.2))
	var c := box.get_center()
	return {"n": n, "v": v, "s": spin, "e": e, "c": c, "p": n.global_transform * c, "rest": false}


func _physics_process(delta: float) -> void:
	if bodies.is_empty():
		return
	dead_time += delta
	var settled := true
	for b in bodies:
		if b.rest:
			continue
		settled = false
		var n: Node3D = b.n
		var rot: Basis = n.global_basis
		var v: Vector3 = b.v
		var s: Vector3 = b.s
		var p: Vector3 = b.p
		var e: Vector3 = b.e
		v.y -= 18.0 * delta
		p += v * delta
		if s.length() > 0.001:
			rot = Basis(s.normalized(), s.length() * delta) * rot
		var half := absf(rot.x.y) * e.x + absf(rot.y.y) * e.y + absf(rot.z.y) * e.z
		if absf(p.x) > 6.5:
			p.x = clampf(p.x, -6.5, 6.5)
			v.x *= -0.5
		if p.y <= half:
			p.y = half
			if v.y < -3.0:
				bounced.emit(Vector3(p.x, 0.05, p.z), -v.y)
				v = Vector3(v.x * 0.7, -v.y * 0.35, v.z * 0.7)
				s = s * 0.5 + Vector3(v.z, 0, -v.x) * 0.3
			else:
				v.y = 0.0
				v *= exp(-2.5 * delta)
				s *= exp(-5.0 * delta)
				# Đổ xuống nằm trên mặt phẳng nhất.
				var up: Vector3 = rot[e.min_axis_index()].normalized()
				if up.y < 0.0:
					up = -up
				var axis := up.cross(Vector3.UP)
				if axis.length() > 0.001:
					rot = Basis(axis.normalized(), minf(up.angle_to(Vector3.UP), 6.0 * delta)) * rot
				b.rest = v.length() < 0.6 and s.length() < 0.8 and up.y > 0.99
		var c: Vector3 = b.c
		n.global_transform = Transform3D(rot, p - rot * c)
		b.v = v
		b.s = s
		b.p = p
	if settled or dead_time > 5.0:
		done_t += delta
		if done_t > 0.6:
			bodies.clear()
			death_finished.emit()
