extends Node3D

signal death_finished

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
var done_t := 0.0
var label: Label3D


func _ready() -> void:
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 96
	label.pixel_size = 0.005
	label.outline_size = 24
	label.modulate = Color(1, 0.85, 0.2)
	label.visible = false
	add_child(label)


func reset() -> void:
	Engine.time_scale = 1.0
	if rider and rider.get_parent() == self:
		rider.reparent(rider_parent, false)
		rider.transform = rider_home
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
	var slow := big and p > 0.2 and p < 0.75
	Engine.time_scale = 0.35 if slow else 1.0
	player.stunt_zoom = move_toward(player.stunt_zoom, 1.0 if slow else 0.0, delta * 5.0)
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
	dur = 2.3 if big else 1.15
	var jump_m := player.speed_kmh / 3.6 * dur
	world.clear_hazards(-5.0, jump_m + 40.0)
	score.add_flight_distance(jump_m)
	label.text = ("SIÊU BAY %d m!" if big else "BACKFLIP %d m!") % roundi(jump_m)
	label.visible = true


func _land() -> void:
	airborne = false
	player.airborne = false
	player.stunt_zoom = 0.0
	player.global_position.y = 0.0
	Engine.time_scale = 1.0
	if rider:
		rider.transform = rider_home
	score.add_bonus(1000 if big else 500)
	label.visible = false


func start_death() -> void:
	Engine.time_scale = 1.0
	_find_rider()
	airborne = false
	label.visible = false
	done_t = 0.0
	bodies = [_body(player.get_node("VisualPivot"), Vector3(randf_range(-3, 3), 6, -8), Vector3(5, 2, 7), Vector3(0, 0, PI / 2), 0.35)]
	if rider:
		rider.reparent(self, true)
		bodies.append(_body(rider, Vector3(randf_range(-3, 3), 10, -12), Vector3(-9, 3, 4), Vector3(-PI / 2, 0, 0), 0.0))


func _body(n: Node3D, v: Vector3, spin: Vector3, rest: Vector3, floor_y: float) -> Dictionary:
	return {"n": n, "v": v, "s": spin, "rest": rest, "y": floor_y, "hits": 0}


func _physics_process(delta: float) -> void:
	if bodies.is_empty():
		return
	var settled := true
	for b in bodies:
		if b.hits >= 2:
			continue
		settled = false
		var n: Node3D = b.n
		b.v.y -= 18.0 * delta
		n.global_position += b.v * delta
		n.rotation += b.s * delta
		if n.global_position.y <= b.y and b.v.y < 0:
			n.global_position.y = b.y
			b.hits += 1
			b.v = Vector3(b.v.x * 0.5, -b.v.y * 0.35, b.v.z * 0.5)
			b.s *= 0.5
			if b.hits >= 2:
				n.rotation = b.rest
	var cam: Camera3D = player.get_node("Camera3D")
	cam.look_at(bodies[-1].n.global_position + Vector3(0, 0.4, 0))
	if settled:
		done_t += delta
		if done_t > 0.6:
			bodies.clear()
			death_finished.emit()
