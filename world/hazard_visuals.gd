class_name HazardVisuals
extends RefCounted

## Lightweight, zero-Light3D low-poly visual builders for M3 three-lane hazards.
## All models use shared StandardMaterial3D instances, base pivot at Y=0,
## and face toward +Z (oncoming) or across X (crossing dog).

const Models := preload("res://assets/models/models.gd")
const HAZARD_POTHOLE := "pothole"
const HAZARD_BRANCH := "branch"
const HAZARD_CART := "cart"
const HAZARD_CAR := "car"
const HAZARD_DOG := "dog"

const SEVERITY_LIGHT := 1
const SEVERITY_HEAVY := 2


static func create_materials() -> Dictionary:
	return {
		"pothole_dark": _mat(Color(0.03, 0.035, 0.045), 0.96),
		"pothole_rim": _mat(Color(0.32, 0.34, 0.4), 0.9),
		"cone_orange": _mat(Color(0.96, 0.42, 0.14), 0.55, 0.35),
		"cone_white": _mat(Color(0.94, 0.95, 0.97), 0.55, 0.2),
		"bark": _mat(Color(0.24, 0.17, 0.13), 0.94),
		"leaf_dark": _mat(Color(0.11, 0.3, 0.22), 0.88),
		"leaf_light": _mat(Color(0.22, 0.48, 0.32), 0.84),
		"cart_steel": _mat(Color(0.62, 0.67, 0.74), 0.36, 0.0, 0.65),
		"cart_roof": _mat(Color(0.86, 0.24, 0.2), 0.62),
		"cart_glow": _mat(Color(1.0, 0.82, 0.42), 0.25, 2.4),
		"cart_frame": _mat(Color(0.16, 0.18, 0.24), 0.68, 0.0, 0.4),
		"car_body": _mat(Color(0.18, 0.48, 0.86), 0.34, 0.0, 0.35),
		"car_window": _mat(Color(0.09, 0.14, 0.22), 0.18, 0.0, 0.6),
		"car_tire": _mat(Color(0.08, 0.09, 0.11), 0.92),
		"car_headlight": _mat(Color(1.0, 0.96, 0.8), 0.2, 3.6),
		"car_taillight": _mat(Color(1.0, 0.16, 0.16), 0.25, 2.4),
		"dog_fur": _mat(Color(0.84, 0.62, 0.32), 0.82),
		"dog_dark": _mat(Color(0.28, 0.18, 0.12), 0.85),
		"dog_collar": _mat(Color(0.92, 0.22, 0.28), 0.6),
		"warn_light": _emissive_translucent(Color(1.0, 0.78, 0.24, 0.26)),
		"warn_heavy": _emissive_translucent(Color(1.0, 0.24, 0.2, 0.32)),
		"warn_beacon_light": _emissive_translucent(Color(1.0, 0.82, 0.28, 0.42)),
		"warn_beacon_heavy": _emissive_translucent(Color(1.0, 0.26, 0.22, 0.48)),
	}


static func build_hazard_node(kind: String, materials: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Hazard_%s" % kind

	var body := Node3D.new()
	body.name = "VisualBody"
	root.add_child(body)

	var cfg: Array = {HAZARD_CAR: ["car", 0.88], HAZARD_CART: ["noodle_cart", 0.9], HAZARD_DOG: ["dog", 0.85],
		HAZARD_POTHOLE: ["pothole", 0.75], HAZARD_BRANCH: ["fallen_branch", 0.75]}.get(kind, [])
	if not cfg.is_empty() and Models.spawn(body, cfg[0], Vector3.ZERO, cfg[1]):
		if kind == HAZARD_POTHOLE:
			Models.spawn(body, "barrier", Vector3(0, 0, -1.1), 0.6)
	else:
		match kind:
			HAZARD_POTHOLE:
				_build_pothole(body, materials)
			HAZARD_BRANCH:
				_build_branch(body, materials)
			HAZARD_CART:
				_build_noodle_cart(body, materials)
			HAZARD_CAR:
				_build_alley_car(body, materials)
			HAZARD_DOG:
				_build_dog(body, materials)
			_:
				_build_pothole(body, materials)

	var is_heavy := kind == HAZARD_CART or kind == HAZARD_CAR or kind == HAZARD_DOG
	var warn_mat: Material = materials["warn_heavy"] if is_heavy else materials["warn_light"]
	var beacon_mat: Material = (
		materials["warn_beacon_heavy"] if is_heavy else materials["warn_beacon_light"]
	)
	var warning_strip := _add_box(
		root,
		"WarningStrip",
		Vector3(1.28, 0.02, 6.2),
		Vector3(0.0, 0.018, 4.1),
		warn_mat
	)
	warning_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warning_strip.visible = false

	var warn_bar := _add_box(
		root,
		"WarningBeacon",
		Vector3(0.78, 0.08, 0.14),
		Vector3(0.0, 2.25 if is_heavy else 1.18, 0.0),
		beacon_mat
	)
	warn_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warn_bar.visible = false

	return root


static func _build_pothole(parent: Node3D, m: Dictionary) -> void:
	_add_cyl(parent, "Rim", 1.05, 1.12, 0.04, Vector3(0.0, 0.02, 0.0), m["pothole_rim"], 10)
	_add_cyl(parent, "Pit", 0.84, 0.78, 0.05, Vector3(0.0, 0.022, 0.0), m["pothole_dark"], 10)
	_add_cyl(parent, "ConeBase", 0.22, 0.26, 0.05, Vector3(-0.78, 0.025, 0.52), m["cone_orange"], 6)
	_add_cyl(parent, "ConeBody", 0.06, 0.18, 0.56, Vector3(-0.78, 0.31, 0.52), m["cone_orange"], 8)
	_add_cyl(parent, "ConeStripe", 0.105, 0.135, 0.11, Vector3(-0.78, 0.34, 0.52), m["cone_white"], 8)
	# Rào chắn sọc, đèn chớp và đá vỡ
	for i in 6:
		_add_box(parent, "Stripe%d" % i, Vector3(0.3, 0.32, 0.12), Vector3(-0.75 + i * 0.3, 0.72, -0.8), m["cone_orange" if i % 2 == 0 else "cone_white"])
	for x in [-0.8, 0.8]:
		_add_box(parent, "Leg%d" % int(x > 0), Vector3(0.09, 0.8, 0.4), Vector3(x, 0.4, -0.8), m["cart_frame"])
		_add_sphere(parent, "Flash%d" % int(x > 0), 0.13, 0.26, Vector3(x, 1.0, -0.8), m["car_headlight"])
	for i in 11:
		var a := i * TAU / 11.0
		_add_box(parent, "Rock%d" % i, Vector3(0.26, 0.14, 0.2), Vector3(cos(a), 0.08, sin(a)), m["pothole_rim"]).rotation = Vector3(a, a * 2, 0.3)


static func _build_branch(parent: Node3D, m: Dictionary) -> void:
	var log_mesh: MeshInstance3D = _add_cyl(parent, "Log", 0.12, 0.18, 2.1, Vector3(0.0, 0.24, 0.0), m["bark"], 7)
	log_mesh.rotation = Vector3(0.0, 0.22, PI * 0.5)
	_add_sphere(parent, "FoliageA", 0.65, 0.72, Vector3(-0.55, 0.52, -0.15), m["leaf_dark"])
	_add_sphere(parent, "FoliageB", 0.52, 0.62, Vector3(0.35, 0.5, 0.22), m["leaf_light"])
	_add_sphere(parent, "FoliageC", 0.42, 0.5, Vector3(0.05, 0.74, -0.25), m["leaf_dark"])
	for i in 18:
		var x := -1.0 + i * 0.12
		_add_sphere(parent, "Leaf%d" % i, 0.24, 0.34, Vector3(x, 0.45 + 0.3 * absf(sin(i * 2.3)), 0.35 * sin(i * 1.7)), m["leaf_light" if i % 3 == 0 else "leaf_dark"])
	for i in 4:
		_add_cyl(parent, "Twig%d" % i, 0.03, 0.08, 0.9, Vector3(-0.7 + i * 0.45, 0.55, 0), m["bark"]).rotation = Vector3(0.6 - i * 0.4, 0, 0.8 - i * 0.5)


static func _build_noodle_cart(parent: Node3D, m: Dictionary) -> void:
	_add_wheel(parent, "WheelL", 0.26, 0.1, Vector3(-0.74, 0.26, 0.38), m["car_tire"])
	_add_wheel(parent, "WheelR", 0.26, 0.1, Vector3(0.74, 0.26, 0.38), m["car_tire"])
	_add_wheel(parent, "CasterL", 0.14, 0.08, Vector3(-0.68, 0.14, -0.68), m["car_tire"])
	_add_wheel(parent, "CasterR", 0.14, 0.08, Vector3(0.68, 0.14, -0.68), m["car_tire"])
	_add_box(parent, "Base", Vector3(1.5, 0.76, 1.95), Vector3(0.0, 0.66, 0.0), m["cart_steel"])
	_add_box(parent, "DisplayGlow", Vector3(1.36, 0.64, 0.72), Vector3(0.0, 1.36, 0.48), m["cart_glow"])
	_add_box(parent, "PostFL", Vector3(0.07, 1.0, 0.07), Vector3(-0.71, 1.54, 0.9), m["cart_frame"])
	_add_box(parent, "PostFR", Vector3(0.07, 1.0, 0.07), Vector3(0.71, 1.54, 0.9), m["cart_frame"])
	_add_box(parent, "PostBL", Vector3(0.07, 1.0, 0.07), Vector3(-0.71, 1.54, -0.9), m["cart_frame"])
	_add_box(parent, "PostBR", Vector3(0.07, 1.0, 0.07), Vector3(0.71, 1.54, -0.9), m["cart_frame"])
	_add_box(parent, "Roof", Vector3(1.72, 0.16, 2.2), Vector3(0.0, 2.08, 0.0), m["cart_roof"])
	for i in 7:
		_add_box(parent, "Canopy%d" % i, Vector3(0.26, 0.22, 2.4), Vector3(-0.78 + i * 0.26, 2.2, 0), m["cone_white" if i % 2 else "cart_roof"])
	for x in [-0.7, 0.7]:
		_add_sphere(parent, "Lantern%d" % int(x > 0), 0.17, 0.4, Vector3(x, 1.78, 1.05), m["car_taillight"])
		_add_cyl(parent, "Pot%d" % int(x > 0), 0.24, 0.2, 0.32, Vector3(x * 0.55, 1.2, -0.45), m["cart_steel"], 14)
	var shop_sign := Label3D.new()
	shop_sign.text = "PHỞ ĐÊM"
	shop_sign.font_size = 80
	shop_sign.pixel_size = 0.004
	shop_sign.outline_size = 20
	shop_sign.modulate = Color(1, 0.9, 0.3)
	shop_sign.position = Vector3(0, 0.68, 1.0)
	parent.add_child(shop_sign)


static func _build_alley_car(parent: Node3D, m: Dictionary) -> void:
	for x_sign in [-1.0, 1.0]:
		for z_pos in [-1.12, 1.12]:
			var wname: String = "Wheel_%s_%s" % ["L" if x_sign < 0.0 else "R", "F" if z_pos > 0.0 else "B"]
			_add_wheel(parent, wname, 0.34, 0.22, Vector3(float(x_sign) * 0.86, 0.34, float(z_pos)), m["car_tire"])
	_add_box(parent, "BodyLower", Vector3(1.78, 0.62, 3.6), Vector3(0.0, 0.62, 0.0), m["car_body"])
	_add_box(parent, "Cabin", Vector3(1.56, 0.56, 1.85), Vector3(0.0, 1.2, -0.2), m["car_body"])
	_add_box(parent, "Windshield", Vector3(1.42, 0.44, 0.14), Vector3(0.0, 1.18, 0.72), m["car_window"])
	_add_box(parent, "RearGlass", Vector3(1.42, 0.42, 0.14), Vector3(0.0, 1.18, -1.1), m["car_window"])
	_add_box(parent, "HeadlightL", Vector3(0.36, 0.18, 0.1), Vector3(-0.56, 0.68, 1.8), m["car_headlight"])
	_add_box(parent, "HeadlightR", Vector3(0.36, 0.18, 0.1), Vector3(0.56, 0.68, 1.8), m["car_headlight"])
	_add_box(parent, "TaillightL", Vector3(0.32, 0.14, 0.08), Vector3(-0.58, 0.72, -1.8), m["car_taillight"])
	_add_box(parent, "TaillightR", Vector3(0.32, 0.14, 0.08), Vector3(0.58, 0.72, -1.8), m["car_taillight"])
	for x in [-0.9, 0.9]:
		var n := int(x > 0)
		_add_box(parent, "Mirror%d" % n, Vector3(0.2, 0.14, 0.12), Vector3(x * 1.08, 1.06, 0.7), m["car_body"])
		_add_box(parent, "SideGlass%d" % n, Vector3(0.04, 0.34, 1.5), Vector3(x * 0.88, 1.24, -0.2), m["car_window"])
		for z in [-1.12, 1.12]:
			_add_wheel(parent, "Hub%d_%d" % [n, int(z > 0)], 0.18, 0.26, Vector3(x * 0.96, 0.34, z), m["cart_steel"])
	_add_wheel(parent, "Hood", 0.16, 1.74, Vector3(0, 0.82, 1.66), m["car_body"])
	_add_box(parent, "Grille", Vector3(0.7, 0.2, 0.08), Vector3(0, 0.62, 1.82), m["car_tire"])
	_add_box(parent, "Bumper", Vector3(1.86, 0.18, 0.2), Vector3(0, 0.42, 1.8), m["cart_steel"])
	_add_box(parent, "Plate", Vector3(0.5, 0.18, 0.04), Vector3(0, 0.44, 1.92), m["cone_white"])


static func _build_dog(parent: Node3D, m: Dictionary) -> void:
	# Facing +X so it reads clearly as a dog darting across the lane.
	_add_box(parent, "Torso", Vector3(0.92, 0.42, 0.42), Vector3(0.0, 0.58, 0.0), m["dog_fur"])
	_add_box(parent, "Head", Vector3(0.38, 0.34, 0.34), Vector3(0.52, 0.82, 0.0), m["dog_fur"])
	_add_box(parent, "Snout", Vector3(0.24, 0.16, 0.2), Vector3(0.76, 0.74, 0.0), m["dog_dark"])
	_add_box(parent, "EarL", Vector3(0.14, 0.22, 0.08), Vector3(0.46, 0.96, -0.18), m["dog_dark"])
	_add_box(parent, "EarR", Vector3(0.14, 0.22, 0.08), Vector3(0.46, 0.96, 0.18), m["dog_dark"])
	_add_box(parent, "Collar", Vector3(0.12, 0.3, 0.34), Vector3(0.38, 0.68, 0.0), m["dog_collar"])
	var tail: MeshInstance3D = _add_box(parent, "Tail", Vector3(0.12, 0.38, 0.1), Vector3(-0.54, 0.82, 0.0), m["dog_fur"])
	tail.rotation = Vector3(0.0, 0.0, 0.55)
	for lx in [-0.3, 0.3]:
		for lz in [-0.14, 0.14]:
			_add_box(
				parent,
				"Leg_%s_%s" % ["F" if lx > 0.0 else "B", "L" if lz < 0.0 else "R"],
				Vector3(0.14, 0.42, 0.12),
				Vector3(float(lx), 0.21, float(lz)),
				m["dog_fur"]
			)
	_add_sphere(parent, "Chest", 0.3, 0.55, Vector3(0.25, 0.6, 0), m["dog_fur"])
	_add_sphere(parent, "Rump", 0.27, 0.5, Vector3(-0.3, 0.6, 0), m["dog_fur"])
	for z in [-0.1, 0.1]:
		_add_sphere(parent, "Eye%d" % int(z > 0), 0.05, 0.1, Vector3(0.7, 0.89, z), m["car_headlight"])


static func _mat(
	color: Color,
	roughness: float,
	emission_energy: float = 0.0,
	metallic: float = 0.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_energy
	return mat


static func _emissive_translucent(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = color
	return mat


static func _add_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	at: Vector3,
	material: Material
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.position = at
	inst.material_override = material
	parent.add_child(inst)
	return inst


static func _add_cyl(
	parent: Node3D,
	node_name: String,
	top_r: float,
	bot_r: float,
	height: float,
	at: Vector3,
	material: Material,
	segments: int = 8
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = segments
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.position = at
	inst.material_override = material
	parent.add_child(inst)
	return inst


static func _add_wheel(
	parent: Node3D,
	node_name: String,
	radius: float,
	width: float,
	at: Vector3,
	material: Material
) -> MeshInstance3D:
	var wheel := _add_cyl(parent, node_name, radius, radius, width, at, material, 12)
	wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)
	return wheel


static func _add_sphere(
	parent: Node3D,
	node_name: String,
	radius: float,
	height: float,
	at: Vector3,
	material: Material
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 4
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.position = at
	inst.material_override = material
	parent.add_child(inst)
	return inst
