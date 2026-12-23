# Gắn model .glb. Thiếu file thì trả null để game dùng khối cũ.
extends RefCounted


static func spawn(parent: Node, id: String, at := Vector3.ZERO, size := 1.0, yaw := 0.0, far := 0.0) -> Node3D:
	var path := "res://assets/models/%s.glb" % id
	if not ResourceLoader.exists(path):
		return null
	var n := (load(path) as PackedScene).instantiate() as Node3D
	parent.add_child(n)
	n.position = at
	n.scale = Vector3.ONE * size
	n.rotation.y = yaw
	if far > 0.0:  # cảnh nền: ẩn khi ở xa, không đổ bóng để nhẹ máy
		for m: GeometryInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = far
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
