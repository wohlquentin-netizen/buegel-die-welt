class_name IronTool
extends Node3D
## Sichtbares Bügeleisen. Sechs Stufen, von Reisebügeleisen bis Orbitflotte.

var tier := 0
var model: Node3D
var sole_material: StandardMaterial3D
var glow_material: StandardMaterial3D
var body_material: StandardMaterial3D
var _roller: Node3D
var _built := false


func configure(p_tier: int) -> void:
	tier = clampi(p_tier, 0, 5)
	_build_model()


func _mat(color: Color, metallic: float = 0.2, roughness: float = 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, scl: Vector3, mat: Material, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = mat
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


func _cylinder(top: float, bottom: float, height: float, segments: int = 20) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 2
	return m


func _build_model() -> void:
	if model != null and is_instance_valid(model):
		model.queue_free()
	model = Node3D.new()
	model.name = "IronModel"
	add_child(model)
	_built = true
	_roller = null

	var scale_by_tier := [0.95, 1.04, 1.24, 1.12, 1.36, 1.28]
	var body_colors := [
		UiKit.CORAL,
		UiKit.SKY,
		UiKit.YELLOW,
		UiKit.MINT,
		Color(1.0, 0.55, 0.2, 1.0),
		UiKit.CREAM
	]
	var handle_colors := [
		Color(0.1, 0.16, 0.36, 1.0),
		Color(0.95, 0.97, 1.0, 1.0),
		Color(0.11, 0.17, 0.38, 1.0),
		Color(0.95, 0.97, 1.0, 1.0),
		Color(0.11, 0.17, 0.38, 1.0),
		UiKit.YELLOW
	]
	var s: float = float(scale_by_tier[tier])
	model.scale = Vector3.ONE * s

	sole_material = _mat(Color(0.2, 0.27, 0.42, 1.0), 0.75, 0.32)
	glow_material = _mat(Color(3.0, 2.2, 1.2, 1.0), 0.0, 0.4)
	body_material = _mat(body_colors[tier], 0.15, 0.36)
	body_material.emission_enabled = true
	body_material.emission = body_colors[tier].darkened(0.55)
	body_material.emission_energy_multiplier = 0.35
	var handle_mat := _mat(handle_colors[tier], 0.25, 0.38)
	handle_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var sole_width := 0.58 if tier < 4 else 0.64
	# Sohle
	_add_mesh(model, _box(Vector3(sole_width, 0.055, 0.28)), Vector3(0, 0.03, 0), Vector3.ZERO, Vector3.ONE, sole_material, "Sole")
	# Spitze
	_add_mesh(model, _box(Vector3(0.1, 0.048, 0.2)), Vector3(sole_width * 0.5 + 0.035, 0.034, 0), Vector3(0, 0, -0.18), Vector3.ONE, sole_material, "Tip")
	# Glühende Sohlenkante
	_add_mesh(model, _box(Vector3(sole_width + 0.02, 0.022, 0.295)), Vector3(0, 0.064, 0), Vector3.ZERO, Vector3.ONE, glow_material, "HeatGlow")

	# Körper
	var body_scale := Vector3(sole_width * 0.82, 0.21, 0.26)
	if tier >= 4:
		body_scale = Vector3(sole_width * 0.78, 0.24, 0.27)
	_add_mesh(model, _sphere(0.5), Vector3(-0.015, 0.165, 0), Vector3.ZERO, body_scale, body_material, "Body")

	# Bügel
	var handle := MeshFactory.make_torus(0.085, 0.155, 24, 10)
	_add_mesh(model, handle, Vector3(-0.03, 0.16, 0), Vector3(PI * 0.5, 0, 0), Vector3(1.3, 0.6, 1.55), handle_mat, "Handle")

	# Wassertank & Regler ab Dampfbügeleisen
	if tier >= 1:
		var tank_mat := StandardMaterial3D.new()
		tank_mat.albedo_color = Color(0.5, 0.86, 1.0, 0.72)
		tank_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tank_mat.roughness = 0.2
		tank_mat.metallic = 0.1
		var tank_h := 0.2 if tier < 4 else 0.25
		_add_mesh(model, _cylinder(0.058, 0.068, tank_h, 18), Vector3(-0.205, 0.125 + tank_h * 0.5, 0), Vector3.ZERO, Vector3.ONE, tank_mat, "WaterTank")
		_add_mesh(model, _sphere(0.058), Vector3(-0.205, 0.128 + tank_h, 0), Vector3.ZERO, Vector3(1, 0.55, 1), handle_mat, "TankCap")
		_add_mesh(model, _cylinder(0.032, 0.032, 0.022, 16), Vector3(0.155, 0.135, 0), Vector3(0, 0, PI * 0.5), Vector3.ONE, handle_mat, "Dial")
		_add_mesh(model, _sphere(0.018), Vector3(0.165, 0.156, 0.0), Vector3.ZERO, Vector3.ONE, _mat(UiKit.YELLOW, 0.0, 0.4), "DialLight")

	# Bügelroboter: Antenne und leuchtende Augen
	if tier == 3 or tier == 5:
		var metal := _mat(UiKit.CREAM, 0.5, 0.3)
		_add_mesh(model, _cylinder(0.008, 0.008, 0.13, 8), Vector3(-0.1, 0.31, 0), Vector3.ZERO, Vector3.ONE, metal, "Antenna")
		_add_mesh(model, _sphere(0.028), Vector3(-0.1, 0.385, 0), Vector3.ZERO, Vector3.ONE, _mat(UiKit.YELLOW, 0.1, 0.3), "AntennaTip")
		var eye_mat := _mat(Color(0.4, 0.95, 1.0), 0.0, 0.2)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(0.3, 0.9, 1.0)
		eye_mat.emission_energy_multiplier = 1.6
		_add_mesh(model, _sphere(0.022), Vector3(0.185, 0.225, 0.07), Vector3.ZERO, Vector3(1, 1, 0.6), eye_mat, "EyeL")
		_add_mesh(model, _sphere(0.022), Vector3(0.185, 0.225, -0.07), Vector3.ZERO, Vector3(1, 1, 0.6), eye_mat, "EyeR")

	# Dampfwalze: Walze, Schornstein, Geländer
	if tier == 4:
		_roller = Node3D.new()
		_roller.name = "Roller"
		_roller.position = Vector3(0.36, 0.15, 0)
		model.add_child(_roller)
		var roller_mat := _mat(Color(0.95, 0.72, 0.2, 1.0), 0.65, 0.28)
		_add_mesh(_roller, _cylinder(0.145, 0.145, 0.62, 22), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), Vector3.ONE, roller_mat, "RollerDrum")
		var stripe_mat := _mat(Color(0.16, 0.22, 0.42, 1.0), 0.4, 0.45)
		for z_off in [-0.22, 0.0, 0.22]:
			_add_mesh(_roller, _cylinder(0.149, 0.149, 0.05, 22), Vector3(0, 0, z_off), Vector3(PI * 0.5, 0, 0), Vector3.ONE, stripe_mat)
		var dark := _mat(Color(0.15, 0.18, 0.28, 1.0), 0.5, 0.45)
		_add_mesh(model, _cylinder(0.045, 0.06, 0.24, 14), Vector3(-0.17, 0.37, 0.0), Vector3.ZERO, Vector3.ONE, dark, "Smokestack")
		_add_mesh(model, _cylinder(0.064, 0.064, 0.035, 14), Vector3(-0.17, 0.495, 0.0), Vector3.ZERO, Vector3.ONE, _mat(UiKit.YELLOW, 0.55, 0.3), "StackRim")
		_add_mesh(model, _box(Vector3(0.1, 0.035, 0.68)), Vector3(0.2, 0.285, 0), Vector3(0, 0, 0.12), Vector3.ONE, dark, "RollerFrame")
		for z_side in [-0.3, 0.3]:
			_add_mesh(model, _box(Vector3(0.05, 0.23, 0.035)), Vector3(0.28, 0.19, z_side), Vector3(0, 0, -0.25), Vector3.ONE, dark, "RollerArm")

	# Orbitflotte: Goldene Flügel und Halo
	if tier == 5:
		var gold := _mat(UiKit.YELLOW, 0.7, 0.25)
		_add_mesh(model, _box(Vector3(0.2, 0.028, 0.14)), Vector3(-0.2, 0.235, 0.17), Vector3(0.25, -0.25, 0.2), Vector3.ONE, gold, "FinL")
		_add_mesh(model, _box(Vector3(0.2, 0.028, 0.14)), Vector3(-0.2, 0.235, -0.17), Vector3(-0.25, 0.25, 0.2), Vector3.ONE, gold, "FinR")
		var halo := MeshFactory.make_torus(0.13, 0.165, 24, 8)
		var halo_mat := _mat(UiKit.SKY, 0.2, 0.25)
		halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		halo_mat.emission_enabled = true
		halo_mat.emission = UiKit.SKY
		halo_mat.emission_energy_multiplier = 1.3
		_add_mesh(model, halo, Vector3(-0.04, 0.36, 0), Vector3(PI * 0.5, 0.15, 0), Vector3(1.0, 0.6, 1.0), halo_mat, "Halo")

	set_heat(0.0, 0.7)


func set_heat(heat_ratio: float, safe_ratio: float = 0.7) -> void:
	if not _built or glow_material == null:
		return
	var t := clampf(heat_ratio, 0.0, 1.0)
	var col: Color
	if t < 0.45:
		col = Color(0.32, 0.78, 1.0).lerp(Color(1.0, 0.82, 0.38), t / 0.45)
	else:
		col = Color(1.0, 0.82, 0.38).lerp(Color(1.0, 0.2, 0.12), clampf((t - 0.45) / 0.4, 0.0, 1.0))
	var energy := 0.35 + 2.6 * t
	if t > safe_ratio + 0.03:
		col = col.lerp(Color(1.0, 0.1, 0.08), 0.35)
		energy += 1.0
	glow_material.albedo_color = Color(col.r, col.g, col.b, 1.0)
	glow_material.emission_enabled = true
	glow_material.emission = col
	glow_material.emission_energy_multiplier = energy


func spin_roller(delta: float, speed: float) -> void:
	if _roller != null and is_instance_valid(_roller):
		_roller.rotate_object_local(Vector3.UP, -speed * delta)
