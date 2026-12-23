# Người văng kiểu búp bê vải: các khớp Verlet nối bằng "xương".
extends Node3D
const P := [Vector3(0, 1.75, 0), Vector3(0, 1.45, 0), Vector3(0, 0.9, 0), Vector3(-.35, 1.2, 0), Vector3(-.55, .9, 0), Vector3(.35, 1.2, 0), Vector3(.55, .9, 0), Vector3(-.2, .5, 0), Vector3(-.25, .08, 0), Vector3(.2, .5, 0), Vector3(.25, .08, 0)]
const SKIN := Color(0.95, 0.7, 0.5)
const SHIRT := Color(0.9, 0.15, 0.2)
const PANTS := Color(0.15, 0.3, 0.7)
const BONES := [[0, 1, .08, SKIN], [1, 2, .2, SHIRT], [1, 3, .09, SHIRT], [3, 4, .07, SKIN], [1, 5, .09, SHIRT], [5, 6, .07, SKIN], [2, 7, .12, PANTS], [7, 8, .09, PANTS], [2, 9, .12, PANTS], [9, 10, .09, PANTS]]
var follow: Node3D
var pos: Array[Vector3] = []
var vel: Array[Vector3] = []
var meshes: Array[MeshInstance3D] = []
var head: MeshInstance3D


func start(at: Vector3, v: Vector3) -> void:
	process_physics_priority = 5  # sau cảnh ngã, trước máy quay
	for p in P:
		pos.append(at + p)
		vel.append(v + Vector3(randf_range(-6, 6), randf_range(-3, 6), randf_range(-6, 6)))
	for b in BONES:
		var c := CapsuleMesh.new()
		c.radius = b[2]
		c.height = P[b[0]].distance_to(P[b[1]]) + b[2] * 2.0
		meshes.append(_mesh(c, b[3]))
	var s := SphereMesh.new()
	s.radius = 0.2
	s.height = 0.4
	head = _mesh(s, SKIN)


func _mesh(mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color * 0.25
	mesh.material = m
	var i := MeshInstance3D.new()
	i.mesh = mesh
	add_child(i)
	return i


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var old := pos.duplicate()
	for i in pos.size():
		vel[i].y -= 18.0 * delta
		pos[i] += vel[i] * delta
	for n in 6:
		for b in BONES + [[0, 2]]:
			var d: Vector3 = pos[b[1]] - pos[b[0]]
			var fix: Vector3 = d * 0.5 * (1.0 - P[b[0]].distance_to(P[b[1]]) / maxf(d.length(), 0.001))
			pos[b[0]] += fix
			pos[b[1]] -= fix
	for i in pos.size():
		var hit := pos[i].y < 0.12
		pos[i] = Vector3(clampf(pos[i].x, -6.5, 6.5), maxf(pos[i].y, 0.12), pos[i].z)
		var v: Vector3 = (pos[i] - old[i]) / delta
		if hit:
			v = Vector3(v.x * 0.9, absf(vel[i].y) * 0.4 if vel[i].y < -3.0 else 0.0, v.z * 0.9)
		vel[i] = v
	for i in BONES.size():
		var a: Vector3 = pos[BONES[i][0]]
		var z: Vector3 = pos[BONES[i][1]]
		meshes[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (z - a).normalized())), (a + z) * 0.5)
	head.global_position = pos[0]
	if follow:
		follow.visible = false
		follow.global_position = pos[2]
