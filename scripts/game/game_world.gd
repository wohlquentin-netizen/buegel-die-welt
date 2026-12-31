extends Node3D
## Die 3D-Welt: Planet, Kamera, Eisen, Physik des Bügelns, Effekte, Zeitrafferbilder.
## Etappe 1: ein Planet, ein Eisen. Auto-Werkzeuge und Chaos werden in späteren Etappen ergänzt.

signal moment(text: String, kind: String)
signal level_completed(summary: Dictionary)
signal finish_started()

const MODE_IDLE := "idle"
const MODE_ATTRACT := "attract"
const MODE_PLAY := "play"
const MODE_FINISHING := "finishing"
const MODE_DONE := "done"

var viewport: SubViewport
var mode := MODE_IDLE
var paused := false
var interactive := false
var pointer_screen := Vector2.ZERO

var planet_def: Dictionary = {}
var fabric: Dictionary = {}
var planet: IronPlanet
var planet_id := ""
var upgrade: Dictionary = {}
var cfg_c: Dictionary = {}
var cfg_cam: Dictionary = {}
var cfg_chaos: Dictionary = {}
var cfg_rewards: Dictionary = {}
var cfg_tutorial: Dictionary = {}
var cfg_timelapse: Dictionary = {}
var cfg_constants: Dictionary = {}

# 3D-Aufbau
var camera: Camera3D
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var fill_light: DirectionalLight3D
var stars: MultiMeshInstance3D
var effects_root: Node3D
var decor_root: Node3D

# Eisen & Cursor
var iron: IronTool
var cursor_ring: MeshInstance3D
var cursor_material: StandardMaterial3D
var steam_particles: CPUParticles3D

# Kamera
var cam_yaw := 0.35
var cam_pitch := 0.22
var cam_distance := 8.8
var _h_offset := 0.0
var _orbit_drag := Vector2.ZERO
var _zoom_steps := 0.0
var _shake := 0.0
var _attract_time := 0.0
var _attract_first := true

# Zeiger & Eisen
var has_hit := false
var hit_dir := Vector3.ZERO
var hit_world := Vector3.ZERO
var pressing := false
var spraying := false
var _iron_has_pos := false
var _press_tilt := 0.0
var _last_hit_dir := Vector3.ZERO
var _has_last_hit_dir := false
var _iron_speed := 0.0
# Virtuelle Maus für Tests und automatische Abläufe (Etappe 1+)
var virtual_mouse_active := false
var virtual_lmb := false
var virtual_rmb := false

# Spielzustand
var elapsed := 0.0
var heat := 0.0
var steam := 0.0
var combo_time := 0.0
var combo_timer := 0.0
var combo := 1
var max_combo := 1
var combo_pop := 0.0
var _milestone_flags: Dictionary = {}
var _moment_cooldowns: Dictionary = {}
var _first_iron_done := false
var _idle_time := 0.0
var _tip_seen: Dictionary = {}
var _tip_current := ""
var _tip_timer := 0.0
var _tip_done_announced := false
var _finish_timer := 0.0
var _finish_hold := 1.25
var _finish_capture_at := 1.1
var _finish_capture_done := false
var _final_summary: Dictionary = {}
var _last_moment: Dictionary = {}

var stats: Dictionary = {}
var level_seed := 0
var rng := RandomNumberGenerator.new()

# Zeitraffer
var _frames: Array = []
var _capture_last_progress := 0.0
var _capture_delay := 0.3
var _capture_timer := 0.0
var _progress_capture_flags: Dictionary = {}

# Automatik (Etappe 2): Bügelroboter und Orbitflotte
var robot_nodes: Array = []
var ship_nodes: Array = []
var ship_timer := 0.0
var _orbit_time := 0.0
var _helper_announce_timer := 0.0
var _robot_announced := false
var _orbit_announced := false

# Chaos (Etappe 3): Brandflecken, Dampfwolken, Windböe, Protestierende
var chaos_enabled := false
var brand_risk := 0.0
var clouds: Array = []
var _cloud_timer := 0.0
var _wind_cooldown := 0.0
var _wind_total := 1.0
var protesters: Array = []
var _protest_speak_timer := 0.0
var _protest_line_index := 0
var _finish_cheer_done := false


func _ready() -> void:
	cfg_c = GameData.constants()
	cfg_cam = GameData.camera_cfg()
	cfg_chaos = GameData.chaos_cfg()
	cfg_rewards = GameData.rewards_cfg()
	cfg_tutorial = GameData.tutorial_cfg()
	cfg_timelapse = GameData.timelapse_cfg()
	cfg_constants = cfg_c
	chaos_enabled = int(GameData.meta().get("etappe", 1)) >= 3
	_reset_stats()
	_build_environment()
	_build_camera()
	_build_iron_nodes()
	_build_steam_particles()


func setup_viewport(vp: SubViewport) -> void:
	viewport = vp


func _reset_stats() -> void:
	stats = {
		"brands_created": 0,
		"brands_cleaned": 0,
		"clouds_spawned": 0,
		"clouds_hit": 0,
		"clouds_blown": 0,
		"protesters_scattered": 0,
		"auto_smoothed": 0.0
	}


func _random_unit(r: RandomNumberGenerator) -> Vector3:
	for _i in 16:
		var v := Vector3(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0))
		if v.length_squared() > 0.02 and v.length_squared() <= 1.0:
			return v.normalized()
	return Vector3.UP


# ---------------------------------------------------------------------------
# Aufbau der Umgebung
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.018, 0.028, 0.085)
	sky_mat.sky_horizon_color = Color(0.09, 0.13, 0.3)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.016, 0.024, 0.07)
	sky_mat.ground_horizon_color = Color(0.065, 0.09, 0.22)
	sky_mat.ground_curve = 0.12
	sky_mat.sun_angle_max = 0.0
	sky_mat.sun_curve = 0.02
	sky_mat.use_debanding = true
	var sky := Sky.new()
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.55, 0.86)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Sonne"
	sun.rotation_degrees = Vector3(-34.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.35
	sun.shadow_enabled = false
	add_child(sun)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "Fülllicht"
	fill_light.rotation_degrees = Vector3(24.0, 142.0, 0.0)
	fill_light.light_color = Color(0.46, 0.62, 1.0)
	fill_light.light_energy = 0.36
	fill_light.shadow_enabled = false
	add_child(fill_light)

	_build_stars()

	effects_root = Node3D.new()
	effects_root.name = "Effekte"
	add_child(effects_root)


func _build_stars() -> void:
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.045
	star_mesh.height = 0.09
	star_mesh.radial_segments = 6
	star_mesh.rings = 3
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.vertex_color_use_as_albedo = true
	star_mat.albedo_color = Color.WHITE
	star_mesh.material = star_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = star_mesh
	mm.instance_count = 440
	var rng_stars := RandomNumberGenerator.new()
	rng_stars.seed = 4444
	var palette := [
		Color(1.0, 0.95, 0.85),
		Color(0.74, 0.86, 1.0),
		Color(1.0, 0.82, 0.72),
		Color(0.82, 0.95, 1.0)
	]
	for i in 440:
		var dir := _random_unit(rng_stars)
		var dist := rng_stars.randf_range(25.0, 54.0)
		var sc := rng_stars.randf_range(0.7, 2.8)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), dir * dist))
		mm.set_instance_color(i, palette[rng_stars.randi_range(0, palette.size() - 1)])
	stars = MultiMeshInstance3D.new()
	stars.name = "Sterne"
	stars.multimesh = mm
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Kamera"
	camera.fov = float(cfg_cam.get("fov", 42.0))
	camera.near = 0.1
	camera.far = 140.0
	camera.current = true
	add_child(camera)


func _build_iron_nodes() -> void:
	iron = IronTool.new()
	iron.name = "Bügeleisen"
	add_child(iron)
	iron.configure(SaveManager.get_tier())

	cursor_ring = MeshInstance3D.new()
	cursor_ring.name = "CursorRing"
	cursor_ring.mesh = MeshFactory.make_torus(0.93, 1.0, 56, 8)
	cursor_material = StandardMaterial3D.new()
	cursor_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cursor_material.albedo_color = Color(1.0, 0.9, 0.58, 0.9)
	cursor_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cursor_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cursor_ring.material_override = cursor_material
	cursor_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cursor_ring.visible = false
	add_child(cursor_ring)


func _build_steam_particles() -> void:
	steam_particles = CPUParticles3D.new()
	steam_particles.name = "Dampfstoß"
	steam_particles.amount = 30
	steam_particles.lifetime = 0.95
	steam_particles.local_coords = false
	steam_particles.emitting = false
	steam_particles.one_shot = false
	steam_particles.explosiveness = 0.05
	steam_particles.direction = Vector3(0, 1, 0)
	steam_particles.spread = 58.0
	steam_particles.gravity = Vector3(0, 0.75, 0)
	steam_particles.initial_velocity_min = 0.35
	steam_particles.initial_velocity_max = 0.95
	steam_particles.damping_min = 0.35
	steam_particles.damping_max = 0.85
	steam_particles.scale_amount_min = 0.6
	steam_particles.scale_amount_max = 1.6
	steam_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam_particles.emission_sphere_radius = 0.13
	steam_particles.color = Color(1, 1, 1, 0.95)

	var puff := SphereMesh.new()
	puff.radius = 0.075
	puff.height = 0.15
	puff.radial_segments = 10
	puff.rings = 5
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color(0.88, 0.96, 1.0, 0.5)
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.roughness = 1.0
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.vertex_color_use_as_albedo = true
	puff.material = puff_mat
	steam_particles.mesh = puff
	add_child(steam_particles)


# ---------------------------------------------------------------------------
# Planet & Attract-Modus
# ---------------------------------------------------------------------------

func show_attract(requested_id: String = "") -> void:
	mode = MODE_ATTRACT
	paused = false
	interactive = false
	pressing = false
	spraying = false
	_clear_level_objects()

	var chosen := requested_id
	if chosen == "" or GameData.get_planet(chosen).is_empty():
		chosen = SaveManager.get_last_planet()
	if GameData.get_planet(chosen).is_empty() and not GameData.planets.is_empty():
		chosen = str(GameData.planets[0].get("id", ""))
	if chosen == "":
		return

	planet_def = GameData.get_planet(chosen)
	planet_id = chosen
	fabric = GameData.planet_fabric(planet_def)
	upgrade = SaveManager.get_current_upgrade()
	_setup_planet(planet_def)
	iron.configure(int(upgrade.get("tier", 0)))
	iron.visible = false
	iron.set_heat(0.25, 0.7)
	cursor_ring.visible = false
	steam_particles.emitting = false
	AudioManager.set_iron_loop(false)

	var tier_label := str(upgrade.get("name", "Reisebügeleisen"))
	iron.name = "Bügeleisen (%s)" % tier_label

	_attract_time = 0.0
	_attract_first = true
	_iron_has_pos = false
	_h_offset = float(cfg_cam.get("menu_h_offset", -1.95))
	cam_distance = float(cfg_cam.get("menu_distance", 7.9))
	cam_pitch = float(cfg_cam.get("menu_pitch", 0.16))
	cam_yaw = float(cfg_cam.get("yaw", 0.35))
	_update_camera(0.0, true)


func start_level(planet_data: Dictionary) -> void:
	if planet_data.is_empty():
		return
	_clear_level_objects()
	_reset_stats()

	mode = MODE_PLAY
	paused = false
	planet_def = planet_data
	planet_id = str(planet_data.get("id", ""))
	fabric = GameData.planet_fabric(planet_def)
	upgrade = SaveManager.get_current_upgrade()

	_setup_planet(planet_def)
	_safe_temp()

	elapsed = 0.0
	heat = 0.0
	steam = float(upgrade.get("steam_capacity", 80.0))
	combo_time = 0.0
	combo_timer = 0.0
	combo = 1
	max_combo = 1
	combo_pop = 0.0
	_milestone_flags.clear()
	_moment_cooldowns.clear()
	_first_iron_done = false
	_idle_time = 0.0
	_tip_seen.clear()
	_tip_current = ""
	_tip_timer = 0.0
	_tip_done_announced = false
	_finish_timer = 0.0
	_finish_capture_done = false
	_final_summary = {}
	_last_moment = {}
	has_hit = false
	pressing = false
	spraying = false
	_iron_has_pos = false
	_press_tilt = 0.0
	_has_last_hit_dir = false
	_iron_speed = 0.0
	_orbit_drag = Vector2.ZERO
	_zoom_steps = 0.0
	_shake = 0.0

	level_seed = int(planet_def.get("seed", 101)) * 1009 + int(cfg_c.get("rng_salt", 20261231))
	rng.seed = level_seed

	_frames.clear()
	_progress_capture_flags.clear()
	_capture_delay = float(cfg_c.get("first_capture_delay", 0.3))
	_capture_timer = float(cfg_timelapse.get("interval", 1.6))

	cam_yaw = float(cfg_cam.get("yaw", 0.35))
	cam_pitch = float(cfg_cam.get("pitch", 0.22))
	cam_distance = float(cfg_cam.get("distance", 8.8))
	_h_offset = 0.0
	_update_camera(0.0, true)

	iron.configure(int(upgrade.get("tier", 0)))
	iron.name = "Bügeleisen (%s)" % str(upgrade.get("name", "Reisebügeleisen"))
	iron.visible = false
	iron.set_heat(0.0, _safe_temp() / float(cfg_c.get("heat_max", 100.0)))
	cursor_ring.visible = false
	steam_particles.emitting = false
	AudioManager.set_iron_loop(false)

	_finish_cheer_done = false
	_init_level_systems()
	SaveManager.set_last_planet(planet_id)


func _setup_planet(planet_data: Dictionary) -> void:
	var p_threshold := float(cfg_c.get("complete_threshold", 0.92))
	var p_radius := float(cfg_c.get("planet_radius", 2.35))
	planet = IronPlanet.new()
	planet.name = "Planet"
	add_child(planet)
	planet.setup(planet_data, fabric, p_threshold, p_radius)
	_add_decor(planet, planet_data)


func _add_decor(target: IronPlanet, planet_data: Dictionary) -> void:
	var decor := str(planet_data.get("decor", "none"))
	if decor == "none":
		return
	decor_root = Node3D.new()
	decor_root.name = "Deko"
	target.add_child(decor_root)
	var accent := UiKit.color_from_hex(str(planet_data.get("accent", "#ffd166")), UiKit.YELLOW)
	if decor == "ring" or decor == "moons":
		var ring_mesh := MeshFactory.make_torus(target.radius * 1.52, target.radius * 1.74, 72, 14)
		var ring_mi := MeshInstance3D.new()
		ring_mi.name = "Ring"
		ring_mi.mesh = ring_mesh
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(accent.r, accent.g, accent.b, 0.62)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.roughness = 0.5
		rm.metallic = 0.25
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		rm.emission_enabled = true
		rm.emission = accent
		rm.emission_energy_multiplier = 0.25
		ring_mi.material_override = rm
		ring_mi.rotation_degrees = Vector3(24.0, 0.0, 22.0)
		ring_mi.position = Vector3(0, -0.06, 0)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor_root.add_child(ring_mi)
	if decor == "moons":
		var moon_data := [
			[0.17, Vector3(target.radius * 2.15, target.radius * 0.9, -target.radius * 0.65), Color(0.92, 0.9, 0.82)],
			[0.1, Vector3(-target.radius * 2.05, -target.radius * 0.55, target.radius * 0.95), Color(0.74, 0.85, 1.0)]
		]
		for md in moon_data:
			var moon := MeshInstance3D.new()
			var ms := SphereMesh.new()
			ms.radius = float(md[0])
			ms.height = float(md[0]) * 2.0
			ms.radial_segments = 24
			ms.rings = 12
			moon.mesh = ms
			var mm := StandardMaterial3D.new()
			mm.albedo_color = md[2]
			mm.roughness = 0.95
			moon.material_override = mm
			moon.position = md[1]
			decor_root.add_child(moon)


func _clear_level_objects() -> void:
	_clear_level_systems()
	if planet != null and is_instance_valid(planet):
		planet.queue_free()
	planet = null
	decor_root = null
	if effects_root != null:
		UiKit.clear_children(effects_root)
	_capture_into_cleanup()
	has_hit = false
	pressing = false
	spraying = false
	if steam_particles != null:
		steam_particles.emitting = false
	if cursor_ring != null:
		cursor_ring.visible = false
	if iron != null:
		iron.visible = false


func _capture_into_cleanup() -> void:
	_frames.clear()
	_progress_capture_flags.clear()
	_capture_last_progress = 0.0


func _init_level_systems() -> void:
	_build_helper_nodes()
	_setup_chaos()


func _clear_level_systems() -> void:
	for r in robot_nodes:
		if r is Dictionary:
			var node: Variant = (r as Dictionary).get("node")
			if node != null and is_instance_valid(node):
				(node as Node).queue_free()
	robot_nodes.clear()
	for s in ship_nodes:
		if s != null and is_instance_valid(s):
			(s as Node).queue_free()
	ship_nodes.clear()
	_clear_clouds()
	_clear_protesters()
	if effects_root != null:
		for c in effects_root.get_children():
			if str(c.name).begins_with("Bügelstrahl"):
				c.queue_free()


func apply_upgrade() -> void:
	upgrade = SaveManager.get_current_upgrade()
	if iron != null:
		iron.configure(int(upgrade.get("tier", 0)))
		iron.name = "Bügeleisen (%s)" % str(upgrade.get("name", "Reisebügeleisen"))
	if mode == MODE_PLAY:
		steam = minf(steam, float(upgrade.get("steam_capacity", 80.0)))
		_clear_level_systems()
		_build_helper_nodes()
		_setup_chaos()


func _helper_material(color: Color, metallic: float = 0.2, roughness: float = 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _make_robot_model() -> Node3D:
	var root := Node3D.new()
	root.name = "Bügelroboter"
	var body_mat := _helper_material(UiKit.CREAM, 0.4, 0.3)
	var dark_mat := _helper_material(Color(0.14, 0.2, 0.4), 0.6, 0.3)
	var glow_mat := _helper_material(Color(0.4, 0.95, 1.0), 0.0, 0.2)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.3, 0.9, 1.0)
	glow_mat.emission_energy_multiplier = 1.8
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.115
	sm.height = 0.23
	sm.radial_segments = 16
	sm.rings = 8
	body.mesh = sm
	body.material_override = body_mat
	body.position = Vector3(0, 0.09, 0)
	root.add_child(body)
	var sole := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.045, 0.17)
	sole.mesh = bm
	sole.material_override = dark_mat
	sole.position = Vector3(0, -0.01, 0)
	root.add_child(sole)
	var eye := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 0.035
	es.height = 0.07
	es.radial_segments = 10
	es.rings = 5
	eye.mesh = es
	eye.material_override = glow_mat
	eye.position = Vector3(0.095, 0.13, 0)
	root.add_child(eye)
	var ant := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 0.12
	cm.radial_segments = 6
	ant.mesh = cm
	ant.material_override = dark_mat
	ant.position = Vector3(-0.02, 0.27, 0)
	root.add_child(ant)
	root.scale = Vector3.ONE * 1.15
	return root


func _make_ship_model(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Orbit-Schiff"
	var hull := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.055
	cm.bottom_radius = 0.02
	cm.height = 0.22
	cm.radial_segments = 10
	hull.mesh = cm
	hull.material_override = _helper_material(UiKit.CREAM, 0.55, 0.25)
	hull.rotation_degrees = Vector3(0, 0, 90)
	root.add_child(hull)
	var wing := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.02, 0.24)
	wing.mesh = bm
	wing.material_override = _helper_material(color, 0.5, 0.3)
	wing.position = Vector3(-0.02, 0, 0)
	root.add_child(wing)
	var glow := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.045
	gs.height = 0.09
	gs.radial_segments = 10
	gs.rings = 5
	glow.mesh = gs
	var gm := _helper_material(Color(1.0, 0.85, 0.45, 1.0), 0.0, 0.2)
	gm.emission_enabled = true
	gm.emission = UiKit.YELLOW
	gm.emission_energy_multiplier = 2.2
	glow.material_override = gm
	glow.position = Vector3(-0.13, 0, 0)
	root.add_child(glow)
	root.scale = Vector3.ONE * 1.6
	return root


func _build_helper_nodes() -> void:
	robot_nodes.clear()
	ship_nodes.clear()
	_robot_announced = false
	_orbit_announced = false
	if planet == null or mode != MODE_PLAY:
		return
	var robots := int(upgrade.get("auto_robots", 0))
	for i in robots:
		var node := _make_robot_model()
		add_child(node)
		var start_dir := _random_unit(rng)
		robot_nodes.append({
			"node": node,
			"dir": start_dir,
			"target": start_dir,
			"timer": float(upgrade.get("auto_cycle", 1.8)) * (0.55 + 0.45 * float(i) / float(maxi(1, robots)))
		})
	var ships := int(upgrade.get("orbit_ships", 0))
	var ship_colors := [UiKit.YELLOW, UiKit.SKY, UiKit.CORAL, UiKit.MINT, UiKit.LILAC]
	for i in ships:
		var ship_node := _make_ship_model(ship_colors[i % ship_colors.size()])
		add_child(ship_node)
		ship_nodes.append(ship_node)
	ship_timer = float(upgrade.get("orbit_interval", 2.7))
	_helper_announce_timer = 1.4
	if mode == MODE_PLAY:
		_place_ships(0.0)


func _place_ships(delta: float) -> void:
	if ship_nodes.is_empty() or planet == null:
		return
	_orbit_time += delta
	var base_r := planet.radius * planet.scale.x
	var orbit_r := base_r * 1.95
	for i in ship_nodes.size():
		var ship: Node3D = ship_nodes[i]
		if ship == null or not is_instance_valid(ship):
			continue
		var a := _orbit_time * 1.25 + TAU * float(i) / float(ship_nodes.size())
		var local := Vector3(cos(a) * orbit_r, sin(a * 0.5 + float(i)) * orbit_r * 0.16, sin(a) * orbit_r)
		ship.position = planet.to_global(local)
		ship.look_at(planet.global_position, Vector3.UP)
		ship.rotate_object_local(Vector3.UP, -PI * 0.5)


# ---------------------------------------------------------------------------
# Eingaben von Main
# ---------------------------------------------------------------------------

func set_paused(value: bool) -> void:
	paused = value
	if paused:
		pressing = false
		spraying = false
		AudioManager.set_iron_loop(false)
		if steam_particles != null:
			steam_particles.emitting = false
		if effects_root != null:
			effects_root.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		if effects_root != null:
			effects_root.process_mode = Node.PROCESS_MODE_INHERIT


func set_interactive(value: bool) -> void:
	if interactive == value:
		return
	interactive = value
	if not interactive:
		pressing = false
		spraying = false
		AudioManager.set_iron_loop(false)
		if steam_particles != null:
			steam_particles.emitting = false


func set_pointer(screen_pos: Vector2) -> void:
	pointer_screen = screen_pos


func forward_input(event: InputEvent) -> void:
	if mode != MODE_PLAY or paused or not interactive:
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		var motion := event as InputEventMouseMotion
		_orbit_drag += motion.relative
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_steps -= 1.0
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_steps += 1.0


func add_shake(amount: float) -> void:
	if Settings.screen_shake:
		_shake = minf(0.35, maxf(_shake, amount))


# ---------------------------------------------------------------------------
# Kamera
# ---------------------------------------------------------------------------

func _update_camera(delta: float, force: bool = false) -> void:
	if camera == null:
		return
	var smooth := float(cfg_cam.get("smooth", 10.0))
	var sens := Settings.mouse_sensitivity if Settings != null else 1.0
	var attract_speed := float(cfg_cam.get("attract_rotate_speed", 0.16))

	if mode == MODE_ATTRACT:
		cam_yaw += attract_speed * delta
	elif mode == MODE_FINISHING or mode == MODE_DONE:
		cam_yaw += 0.22 * delta
	elif mode == MODE_PLAY and interactive and not paused:
		var yaw_in := 0.0
		var zoom_in := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			yaw_in -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			yaw_in += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			zoom_in -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			zoom_in += 1.0
		cam_yaw += yaw_in * float(cfg_cam.get("rotate_speed", 1.55)) * sens * delta
		cam_distance = clampf(cam_distance + zoom_in * float(cfg_cam.get("zoom_step", 0.55)) * sens * delta * 1.7, float(cfg_cam.get("distance_min", 6.9)), float(cfg_cam.get("distance_max", 11.5)))
		if _orbit_drag.length_squared() > 0.0:
			var drag_sens := float(cfg_cam.get("drag_sensitivity", 0.006)) * sens
			cam_yaw -= _orbit_drag.x * drag_sens
			cam_pitch = clampf(cam_pitch + _orbit_drag.y * drag_sens, float(cfg_cam.get("pitch_min", 0.03)), float(cfg_cam.get("pitch_max", 1.15)))
			_orbit_drag = Vector2.ZERO
		if absf(_zoom_steps) > 0.001:
			cam_distance = clampf(cam_distance + _zoom_steps * float(cfg_cam.get("zoom_step", 0.55)), float(cfg_cam.get("distance_min", 6.9)), float(cfg_cam.get("distance_max", 11.5)))
			_zoom_steps = 0.0
	else:
		_orbit_drag = Vector2.ZERO
		_zoom_steps = 0.0

	var dir := Vector3(cos(cam_pitch) * sin(cam_yaw), sin(cam_pitch), cos(cam_pitch) * cos(cam_yaw))
	camera.position = dir * cam_distance
	camera.look_at(Vector3.ZERO, Vector3.UP)

	var target_h := float(cfg_cam.get("menu_h_offset", -1.95)) if mode == MODE_ATTRACT else 0.0
	if force:
		_h_offset = target_h
	else:
		_h_offset = lerpf(_h_offset, target_h, 1.0 - exp(-smooth * delta))
	camera.h_offset = _h_offset

	if _shake > 0.001 and mode == MODE_PLAY and Settings.screen_shake:
		_shake = maxf(0.0, _shake - delta * 2.4)
		var t := float(Time.get_ticks_msec()) * 0.001
		camera.h_offset = _h_offset + sin(t * 61.0) * _shake
		camera.v_offset = cos(t * 73.0) * _shake * 0.75
	else:
		_shake = 0.0
		camera.v_offset = 0.0


func _tangent_basis(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.0001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


# ---------------------------------------------------------------------------
# Prozess-Schleife
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_update_cooldowns(delta)
	if effects_root != null and effects_root.process_mode == Node.PROCESS_MODE_DISABLED:
		AudioManager.set_iron_loop(false)
		return

	match mode:
		MODE_ATTRACT:
			_process_attract(delta)
		MODE_PLAY:
			if paused:
				AudioManager.set_iron_loop(false)
				return
			_process_play(delta)
		MODE_FINISHING:
			_process_finishing(delta)
		MODE_DONE:
			AudioManager.set_iron_loop(false)
			_update_camera(delta)
		_:
			AudioManager.set_iron_loop(false)


func _process_attract(delta: float) -> void:
	_attract_time += delta
	_update_camera(delta)
	if planet == null or iron == null:
		return
	if stars != null:
		stars.rotate_y(delta * 0.005)
	var cam_dir := camera.global_position.normalized()
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	var dir := (cam_dir + right * (0.33 * sin(_attract_time * 0.55)) + up * (0.2 * cos(_attract_time * 0.43))).normalized()
	var local_r := planet.get_local_radius(dir) + 0.16 + 0.035 * sin(_attract_time * 2.1)
	var target_pos := planet.to_global(dir * local_r)
	var basis := _tangent_basis(dir) * Basis(Vector3(0, 0, 1), 0.06 + 0.03 * sin(_attract_time * 1.3))
	var target_xform := Transform3D(basis, target_pos)
	if _attract_first:
		iron.transform = target_xform
		_attract_first = false
	else:
		iron.transform = iron.transform.interpolate_with(target_xform, 1.0 - exp(-8.0 * delta))
	iron.visible = false
	iron.set_heat(0.22 + 0.06 * sin(_attract_time * 1.1), 0.7)
	cursor_ring.visible = false
	steam_particles.emitting = false
	AudioManager.set_iron_loop(false)


func _process_play(delta: float) -> void:
	elapsed += delta
	_update_camera(delta)
	_update_timelapse(delta)
	_update_play_input(delta)
	_update_beginner_tips(delta)
	_update_auto_workers(delta)
	_update_chaos(delta)
	_update_timelapse_capture(delta)
	_update_moment_age(delta)

	if planet != null and planet.is_complete() and mode == MODE_PLAY:
		_begin_finishing()


func _process_finishing(delta: float) -> void:
	_finish_timer += delta
	_update_camera(delta)
	if planet != null:
		planet.polish_step(delta, float(cfg_c.get("finish_polish_rate", 5.5)))
	if not _finish_capture_done and _finish_timer >= _finish_capture_at:
		_finish_capture_done = true
		if planet != null:
			planet.flush_rebuild()
		_capture_frame()
	_update_finish_effects(delta)
	if _finish_timer >= _finish_hold:
		mode = MODE_DONE
		AudioManager.set_iron_loop(false)
		if planet != null:
			planet.flush_rebuild()
		_final_summary = _build_summary()
		level_completed.emit(_final_summary)


func _update_finish_effects(_delta: float) -> void:
	if mode == MODE_FINISHING and not _finish_cheer_done and _finish_timer >= 0.55:
		_finish_cheer_done = true
		if not protesters.is_empty():
			var ok_line := str(GameData.ui_cfg().get("protest_ok_line", "Na gut … hübsch geworden."))
			_emit_moment("protest_cheer", "", {"line": ok_line})


func _update_timelapse(delta: float) -> void:
	if mode != MODE_PLAY:
		return
	if _capture_delay > 0.0:
		_capture_delay -= delta
		if _capture_delay <= 0.0:
			_capture_frame()
	_capture_timer -= delta
	if _capture_timer <= 0.0:
		_capture_timer = float(cfg_timelapse.get("interval", 1.6))
		_capture_frame()


func _update_timelapse_capture(_delta: float) -> void:
	# Zusätzliche Aufnahme, wenn eine Dampfwolke den Fortschritt zurückwirft.
	if mode != MODE_PLAY or planet == null:
		return
	var prog := planet.get_progress()
	if prog < _capture_last_progress - 0.04:
		_capture_last_progress = prog
		_capture_frame()
	else:
		_capture_last_progress = maxf(_capture_last_progress, prog)


func _update_auto_workers(delta: float) -> void:
	if planet == null or mode != MODE_PLAY:
		return
	var fabric_mult := float(fabric.get("smooth_mult", 1.0))
	var cycle := maxf(0.2, float(upgrade.get("auto_cycle", 1.8)))
	var auto_radius := deg_to_rad(float(upgrade.get("auto_radius_deg", 10.0)))
	var auto_amount := float(upgrade.get("auto_power", 0.0)) * cycle * fabric_mult * 0.9
	for r in robot_nodes:
		var rec: Dictionary = r
		var node: Node3D = rec.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var dir: Vector3 = rec.get("dir", Vector3.UP)
		var target: Vector3 = rec.get("target", Vector3.UP)
		dir = dir.slerp(target, clampf(1.0 - exp(-2.6 * delta), 0.0, 1.0)).normalized()
		rec["dir"] = dir
		var local_r := planet.get_local_radius(dir) + 0.15
		var world_pos := planet.to_global(dir * local_r)
		node.position = world_pos
		var basis := _tangent_basis(dir)
		node.transform = Transform3D(basis.scaled(Vector3.ONE * 1.15), world_pos)
		var timer := float(rec.get("timer", 1.0)) - delta
		if timer <= 0.0:
			timer = cycle
			if auto_amount > 0.0 and not planet.is_complete():
				var reduced := planet.smooth_area(target, auto_radius, auto_amount, 0.28)
				if reduced > 0.0:
					stats["auto_smoothed"] = float(stats.get("auto_smoothed", 0.0)) + reduced
					_robot_announced = true
			var next_dir := planet.pick_unsmoothed_dir(rng)
			rec["target"] = next_dir
		rec["timer"] = timer

	if not ship_nodes.is_empty():
		_place_ships(delta)
		var interval := maxf(0.5, float(upgrade.get("orbit_interval", 2.7)))
		ship_timer -= delta
		if ship_timer <= 0.0:
			ship_timer = interval
			var ships := int(upgrade.get("orbit_ships", 0))
			var orbit_radius := deg_to_rad(float(upgrade.get("orbit_radius_deg", 10.5)))
			var orbit_amount := float(upgrade.get("orbit_power", 0.42)) * interval * fabric_mult * 0.7
			if ships > 0 and orbit_amount > 0.0 and not planet.is_complete():
				for k in ships:
					var target_dir := planet.pick_unsmoothed_dir(rng)
					var reduced := planet.smooth_area(target_dir, orbit_radius, orbit_amount, 0.35)
					if reduced > 0.0:
						stats["auto_smoothed"] = float(stats.get("auto_smoothed", 0.0)) + reduced
					_orbit_announced = true
					_spawn_orbit_beam(target_dir, k)
				AudioManager.play_sfx("whoosh", 1.35, -4.0)
				if _moment_ready("orbit_strike", 4.5):
					_emit_moment("orbit_strike", "Bügelstrahl aus dem Orbit! Volltreffer, Falte.")

	if _helper_announce_timer > 0.0:
		_helper_announce_timer -= delta
		if _helper_announce_timer <= 0.0:
			if int(upgrade.get("orbit_ships", 0)) > 0:
				_emit_moment("orbit_online", "Orbitflotte online! Achtung, Bügelstrahlen!")
			elif int(upgrade.get("auto_robots", 0)) > 0:
				_emit_moment("robot_online", "Bügelroboter an Bord! Sie kümmern sich um den Rest.")


func _spawn_orbit_beam(target_dir: Vector3, ship_index: int) -> void:
	if effects_root == null or planet == null or ship_nodes.is_empty():
		return
	var ship: Node3D = ship_nodes[ship_index % ship_nodes.size()]
	if ship == null or not is_instance_valid(ship):
		return
	var from := ship.position
	var surf := planet.to_global(target_dir * planet.get_local_radius(target_dir))
	var beam := MeshInstance3D.new()
	beam.name = "Bügelstrahl"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.09
	cm.height = 1.0
	cm.radial_segments = 10
	beam.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.45, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = UiKit.YELLOW
	mat.emission_energy_multiplier = 2.0
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effects_root.add_child(beam)
	var mid := (from + surf) * 0.5
	var dir := (surf - from)
	var length := maxf(0.1, dir.length())
	var up := dir.normalized()
	var x := up.cross(Vector3.UP)
	if x.length_squared() < 0.001:
		x = up.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(up).normalized()
	beam.transform = Transform3D(Basis(x, up * length, z), mid)
	var tw := beam.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.tween_callback(beam.queue_free)
	_spawn_puff_burst(surf + target_dir * 0.1, target_dir, 14, 1.4, 0.09, 0.7, Color(1.0, 0.92, 0.6, 0.7))


func _update_chaos(delta: float) -> void:
	if _wind_cooldown > 0.0:
		_wind_cooldown = maxf(0.0, _wind_cooldown - delta)
	if not chaos_enabled or planet == null or mode != MODE_PLAY:
		return
	_cloud_timer -= delta
	var max_clouds := int(cfg_chaos.get("cloud_max_active", 2))
	if _cloud_timer <= 0.0 and clouds.size() < max_clouds:
		_spawn_cloud()
		_cloud_timer = rng.randf_range(float(cfg_chaos.get("cloud_interval_min", 16.0)), float(cfg_chaos.get("cloud_interval_max", 26.0)))
	_update_clouds(delta)
	_update_protesters(delta)
	_update_protest_speech(delta)


func _setup_chaos() -> void:
	brand_risk = 0.0
	clouds.clear()
	protesters.clear()
	_wind_cooldown = 0.0
	_wind_total = maxf(0.01, float(cfg_chaos.get("wind_cooldown", 3.0)))
	_cloud_timer = float(cfg_chaos.get("cloud_start_delay", 18.0))
	_protest_speak_timer = rng.randf_range(1.6, 3.0)
	_protest_line_index = 0
	if not chaos_enabled or planet == null or mode != MODE_PLAY:
		return
	_build_protesters()


func _clear_clouds() -> void:
	for c in clouds:
		if c is Dictionary:
			var n: Variant = (c as Dictionary).get("node")
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
	clouds.clear()


func _clear_protesters() -> void:
	for p in protesters:
		if p is Dictionary:
			var pn: Variant = (p as Dictionary).get("node")
			if pn != null and is_instance_valid(pn):
				(pn as Node).queue_free()
	protesters.clear()


func _make_cloud_model() -> Node3D:
	var root := Node3D.new()
	root.name = "Dampfwolke"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.93, 1.0, 0.66)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.78, 1.0)
	mat.emission_energy_multiplier = 0.45
	var offsets := [Vector3(0, 0, 0), Vector3(0.3, 0.05, 0.04), Vector3(-0.28, 0.02, -0.06), Vector3(0.05, 0.17, -0.12), Vector3(-0.04, -0.08, 0.2)]
	var sizes := [0.34, 0.25, 0.27, 0.21, 0.23]
	for i in offsets.size():
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = float(sizes[i])
		sm.height = float(sizes[i]) * 2.0
		sm.radial_segments = 14
		sm.rings = 8
		puff.mesh = sm
		puff.material_override = mat
		puff.position = offsets[i]
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(puff)
	return root


func _cloud_spawn_point(surf: Vector3, n: Vector3, side: Vector3) -> Vector3:
	return surf + n * float(cfg_chaos.get("cloud_spawn_radius", 7.4)) + side


func _cloud_warning_active() -> bool:
	for c in clouds:
		if c is Dictionary and float((c as Dictionary).get("t", 0.0)) >= 0.62:
			return true
	return false


func _spawn_cloud() -> void:
	if planet == null or mode != MODE_PLAY:
		return
	var target := planet.pick_smoothed_dir(rng)
	var node := _make_cloud_model()
	add_child(node)
	var side_axis := _random_unit(rng).cross(target)
	if side_axis.length_squared() < 0.01:
		side_axis = _tangent_basis(target).x
	side_axis = side_axis.normalized()
	clouds.append({
		"node": node,
		"dir": target,
		"t": 0.0,
		"phase": rng.randf_range(0.0, TAU),
		"side": side_axis * rng.randf_range(1.6, 2.6),
		"warned": false
	})
	stats["clouds_spawned"] = int(stats.get("clouds_spawned", 0)) + 1
	AudioManager.play_sfx("cloud", 0.72, -7.0)


func _update_clouds(delta: float) -> void:
	if clouds.is_empty() or planet == null:
		return
	var approach := maxf(0.5, float(cfg_chaos.get("cloud_approach_time", 7.2)))
	var warn_at := 0.62
	for i in range(clouds.size() - 1, -1, -1):
		var c: Dictionary = clouds[i]
		var node: Node3D = c.get("node")
		if node == null or not is_instance_valid(node):
			clouds.remove_at(i)
			continue
		var target: Vector3 = c.get("dir", Vector3.UP)
		var t := float(c.get("t", 0.0)) + delta / approach
		c["t"] = t
		var phase := float(c.get("phase", 0.0))
		var surf := planet.to_global(target * planet.get_local_radius(target))
		var n := (surf - planet.global_position).normalized()
		var hover := surf + n * (float(cfg_chaos.get("cloud_hover_offset", 0.45)) + 0.3)
		var start := _cloud_spawn_point(surf, n, c.get("side", Vector3.ZERO) as Vector3)
		var u := smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
		var pos := start.lerp(hover, u)
		var wob := float(cfg_chaos.get("cloud_wobble", 0.4)) * (1.0 - 0.55 * clampf(t, 0.0, 1.0))
		var side_n: Vector3 = c.get("side", Vector3.ZERO)
		var side_dir := side_n.normalized() if side_n.length_squared() > 0.0001 else Vector3.RIGHT
		pos += n * sin(elapsed * 2.3 + phase) * wob * 0.45 + side_dir * sin(elapsed * 1.7 + phase * 1.3) * wob * 0.5
		node.position = pos
		node.rotation.y = elapsed * 0.7 + phase
		var size_pulse := 1.0 + 0.06 * sin(elapsed * 3.6 + phase)
		node.scale = Vector3.ONE * (1.25 + 0.25 * u) * size_pulse
		if not bool(c.get("warned", false)) and t >= warn_at:
			c["warned"] = true
			c["t"] = t
			clouds[i] = c
			if _moment_ready("cloud_warning", 1.0):
				_emit_moment("cloud_warning", "DAMPFWOLKE IM ANFLUG! Leertaste drücken für die Windböe!")
		if spraying and has_hit and hit_dir.angle_to(target) <= deg_to_rad(float(upgrade.get("brush_deg", 9.0)) + 4.0):
			_blow_cloud(i, "spray")
			continue
		if t >= 1.0:
			_cloud_hit(i)
		else:
			clouds[i] = c


func _blow_cloud(index: int, source: String) -> void:
	if index < 0 or index >= clouds.size():
		return
	var c: Dictionary = clouds[index]
	var node: Node3D = c.get("node")
	var pos := Vector3.ZERO
	if node != null and is_instance_valid(node):
		pos = node.position
		node.queue_free()
	clouds.remove_at(index)
	stats["clouds_blown"] = int(stats.get("clouds_blown", 0)) + 1
	_spawn_puff_burst(pos, Vector3.UP, 22, 2.4, 0.14, 0.9, Color(0.9, 0.96, 1.0, 0.7))
	if source == "wind":
		AudioManager.play_sfx("wind", 1.05, -1.0)
	else:
		AudioManager.play_sfx("hiss", 0.9, -3.0)
	if _moment_ready("cloud_wind", 1.2):
		_emit_moment("cloud_wind", "WUSCH! Dampfwolke weggepustet.")


func _cloud_hit(index: int) -> void:
	if index < 0 or index >= clouds.size():
		return
	var c: Dictionary = clouds[index]
	var node: Node3D = c.get("node")
	var target: Vector3 = c.get("dir", Vector3.UP)
	var pos := planet.to_global(target * planet.get_local_radius(target))
	if node != null and is_instance_valid(node):
		pos = node.position
		node.queue_free()
	clouds.remove_at(index)
	stats["clouds_hit"] = int(stats.get("clouds_hit", 0)) + 1
	AudioManager.play_sfx("cloud", 0.9, 0.0)
	add_shake(0.2)
	var n := (pos - planet.global_position).normalized()
	_spawn_puff_burst(pos, n, 36, 2.2, 0.17, 1.3, Color(0.86, 0.94, 1.0, 0.72))
	var amount := float(cfg_chaos.get("cloud_hit_rewrinkle_base", 0.45)) * float(fabric.get("cloud_rewrinkle", 0.16)) * float(cfg_chaos.get("cloud_rewrinkle_scale", 3.0))
	planet.add_wrinkles(target, deg_to_rad(float(cfg_chaos.get("cloud_hit_rewrinkle_deg", 16.0))), amount, 0.25)
	var min_scale := 1.0 - float(cfg_chaos.get("cloud_shrink_max", 0.15))
	var new_scale := maxf(min_scale, planet.scale.x - float(cfg_chaos.get("cloud_shrink_per_hit", 0.03)))
	planet.scale = Vector3.ONE * new_scale
	if _moment_ready("cloud_hit", 2.5):
		_emit_moment("cloud_hit", "DAMPFWOLKE! Der Planet ist eingelaufen und hat neue Falten.")


func request_wind() -> void:
	if mode != MODE_PLAY or paused or not interactive or not chaos_enabled or planet == null:
		return
	if _wind_cooldown > 0.0:
		return
	_wind_total = maxf(0.01, float(cfg_chaos.get("wind_cooldown", 3.0)))
	AudioManager.play_sfx("wind", 1.0, -1.0)
	if clouds.is_empty():
		_wind_cooldown = float(cfg_chaos.get("wind_empty_cooldown", 0.6))
		if _moment_ready("no_cloud", 2.0):
			_emit_moment("no_cloud", "Keine Dampfwolke in Sicht. Die Windböe bleibt geladen.")
		return
	_wind_cooldown = _wind_total
	var wp := planet.global_position + Vector3.UP * planet.radius
	_spawn_confetti(wp, Color(0.72, 0.88, 1.0), 16, 2.6, 0.05, 0.7)
	for i in range(clouds.size() - 1, -1, -1):
		_blow_cloud(i, "wind")


func _build_protesters() -> void:
	var count := int(cfg_chaos.get("protesters_count", 6))
	var ui := GameData.ui_cfg()
	var signs: Array = ui.get("protest_signs", ["NEIN!"])
	var r := RandomNumberGenerator.new()
	r.seed = level_seed + 77
	var colors := [UiKit.CORAL, UiKit.YELLOW, UiKit.MINT, UiKit.LILAC, UiKit.SKY, UiKit.CREAM]
	for i in count:
		var dir := _random_unit(r)
		var root := Node3D.new()
		root.name = "Bewohner%d" % (i + 1)
		add_child(root)
		var col: Color = colors[i % colors.size()]
		var body := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.045
		cm.height = 0.15
		cm.radial_segments = 12
		cm.rings = 4
		body.mesh = cm
		body.material_override = _helper_material(col, 0.0, 0.75)
		body.position = Vector3(0, 0.075, 0)
		root.add_child(body)
		var head := MeshInstance3D.new()
		var hsm := SphereMesh.new()
		hsm.radius = 0.042
		hsm.height = 0.084
		hsm.radial_segments = 12
		hsm.rings = 6
		head.mesh = hsm
		head.material_override = _helper_material(Color(1.0, 0.84, 0.7), 0.0, 0.8)
		head.position = Vector3(0, 0.18, 0)
		root.add_child(head)
		var pole := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius = 0.007
		pcm.bottom_radius = 0.007
		pcm.height = 0.2
		pcm.radial_segments = 6
		pole.mesh = pcm
		pole.material_override = _helper_material(Color(0.2, 0.16, 0.12), 0.1, 0.8)
		pole.position = Vector3(0.075, 0.19, 0)
		root.add_child(pole)
		var sign_label := Label3D.new()
		sign_label.text = str(signs[i % signs.size()])
		sign_label.font_size = 44
		sign_label.pixel_size = 0.0024
		sign_label.modulate = col
		sign_label.outline_size = 12
		sign_label.outline_modulate = Color(0.05, 0.08, 0.18, 1.0)
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_label.position = Vector3(0.075, 0.36, 0)
		root.add_child(sign_label)
		var basis := _tangent_basis(dir)
		root.transform = Transform3D(basis, planet.to_global(dir * (planet.get_local_radius(dir) + 0.02)))
		protesters.append({
			"node": root,
			"dir": dir,
			"axis": basis.x,
			"state": "walk",
			"timer": 0.0,
			"speed": maxf(0.02, float(cfg_chaos.get("protest_speed", 0.085)) * r.randf_range(0.75, 1.25)),
			"phase": r.randf_range(0.0, TAU),
			"label": sign_label
		})


func _update_protesters(delta: float) -> void:
	if protesters.is_empty() or planet == null:
		return
	var scare_rad := deg_to_rad(float(cfg_chaos.get("protest_scare_deg", 13.0)))
	var boost := float(cfg_chaos.get("protest_scatter_boost", 5.0))
	var walk_speed := float(cfg_chaos.get("protest_speed", 0.085))
	for rec in protesters:
		var r: Dictionary = rec
		var node: Node3D = r.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var dir: Vector3 = r.get("dir", Vector3.UP)
		var axis: Vector3 = r.get("axis", Vector3.RIGHT)
		var state := str(r.get("state", "walk"))
		var speed := float(r.get("speed", walk_speed))
		if state == "scatter":
			var timer := float(r.get("timer", 0.0)) - delta
			r["timer"] = timer
			if timer <= 0.0:
				r["state"] = "walk"
				r["speed"] = walk_speed
				state = "walk"
			else:
				dir = dir.rotated(axis, speed * boost * delta).normalized()
		if state == "walk":
			var wobble := 1.0 if sin(float(r.get("phase", 0.0)) + elapsed * 0.35) > -0.35 else -0.6
			dir = dir.rotated(axis, speed * wobble * delta).normalized()
		r["dir"] = dir
		var lift := 0.012 + absf(sin(elapsed * 6.5 + float(r.get("phase", 0.0)))) * 0.028
		var pos := planet.to_global(dir * (planet.get_local_radius(dir) + lift))
		node.transform = Transform3D(_tangent_basis(dir), pos)
		if pressing and has_hit and state == "walk" and hit_dir.angle_to(dir) <= scare_rad:
			_scare_protester(r)


func _scare_protester(rec: Dictionary) -> void:
	rec["state"] = "scatter"
	rec["timer"] = float(cfg_chaos.get("protest_scare_time", 1.0))
	var dir: Vector3 = rec.get("dir", Vector3.UP)
	var toward_hit := hit_dir - dir * hit_dir.dot(dir)
	if toward_hit.length_squared() > 0.0001:
		rec["axis"] = toward_hit.normalized().cross(dir).normalized()
	stats["protesters_scattered"] = int(stats.get("protesters_scattered", 0)) + 1
	AudioManager.play_sfx("squeak", rng.randf_range(0.9, 1.3), -3.0)
	if _moment_ready("protest_scare", float(cfg_chaos.get("protest_scatter_moment_cooldown", 1.4))):
		_emit_moment("protest_scare", "Bürgerprotest aufgelöst – durch Bügeln.")


func _update_protest_speech(delta: float) -> void:
	if protesters.is_empty():
		return
	_protest_speak_timer -= delta
	if _protest_speak_timer > 0.0:
		return
	var interval: Array = cfg_chaos.get("protest_speak_interval", [3.6, 6.2])
	if interval.size() >= 2:
		_protest_speak_timer = rng.randf_range(float(interval[0]), float(interval[1]))
	else:
		_protest_speak_timer = 4.5
	var lines: Array = GameData.ui_cfg().get("protest_lines", [])
	if lines.is_empty():
		return
	var line := str(lines[_protest_line_index % lines.size()])
	_protest_line_index += 1
	if _moment_ready("protest_line", 0.5):
		_emit_moment("protest_line", "", {"line": line})


func _update_moment_age(delta: float) -> void:
	if not _last_moment.is_empty():
		_last_moment["age"] = float(_last_moment.get("age", 0.0)) + delta


# ---------------------------------------------------------------------------
# Bügel-Logik
# ---------------------------------------------------------------------------

func _safe_temp() -> float:
	if fabric.is_empty() or cfg_c.is_empty():
		return 70.0
	var heat_max := float(cfg_c.get("heat_max", 100.0))
	return minf(heat_max, float(fabric.get("safe_temp", 70.0)) + float(upgrade.get("safe_temp_bonus", 0.0)))


func _pointer_hit(screen_pos: Vector2) -> Dictionary:
	if camera == null or planet == null:
		return {"hit": false}
	var origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	var scale_now := planet.scale.x
	var hit_radius := planet.radius * scale_now * (1.0 + planet.relief * 0.92 + 0.02)
	var b := origin.dot(ray_dir)
	var c := origin.dot(origin) - hit_radius * hit_radius
	var disc := b * b - c
	if disc < 0.0:
		return {"hit": false}
	var t := -b - sqrt(disc)
	if t < 0.0:
		return {"hit": false}
	var p := origin + ray_dir * t
	if p.length_squared() < 0.0001:
		return {"hit": false}
	return {"hit": true, "dir": p.normalized(), "world": p}


func _is_mouse_down(button: int) -> bool:
	if virtual_mouse_active:
		if button == MOUSE_BUTTON_LEFT:
			return virtual_lmb
		if button == MOUSE_BUTTON_RIGHT:
			return virtual_rmb
		return false
	return Input.is_mouse_button_pressed(button)


func _update_play_input(delta: float) -> void:
	var hit := _pointer_hit(pointer_screen)
	has_hit = bool(hit.get("hit", false))
	if has_hit:
		hit_dir = hit.get("dir", Vector3.ZERO)
		hit_world = hit.get("world", Vector3.ZERO)
	else:
		hit_dir = Vector3.ZERO
		hit_world = Vector3.ZERO

	var heat_max := float(cfg_c.get("heat_max", 100.0))
	var safe := _safe_temp()
	var brush_deg := float(upgrade.get("brush_deg", 9.0))
	var brush_rad := deg_to_rad(brush_deg)

	var lmb := _is_mouse_down(MOUSE_BUTTON_LEFT)
	var rmb := _is_mouse_down(MOUSE_BUTTON_RIGHT)
	var wants_spray := interactive and rmb and has_hit
	var can_spray := wants_spray and steam > 0.01
	spraying = can_spray
	pressing = interactive and lmb and has_hit and not spraying
	if wants_spray and not can_spray:
		if _moment_ready("steam_empty", float(cfg_chaos.get("steam_empty_cooldown", 2.2))):
			_emit_moment("steam_empty", "Dampf leer! Kurz durchatmen, dann füllt sich der Tank wieder.")

	if pressing:
		heat = minf(heat_max, heat + float(fabric.get("heat_rate", 30.0)) * float(upgrade.get("heat_rate_mult", 1.0)) * delta)
	if spraying:
		heat = maxf(0.0, heat - float(upgrade.get("steam_cool_rate", 55.0)) * delta)
	elif not pressing:
		heat = maxf(0.0, heat - float(fabric.get("heat_cool", 24.0)) * delta)

	if spraying:
		steam = maxf(0.0, steam - float(upgrade.get("steam_use", 24.0)) * delta)
	else:
		steam = minf(float(upgrade.get("steam_capacity", 80.0)), steam + float(upgrade.get("steam_regen", 12.0)) * delta)

	var reduced := 0.0
	if pressing and planet != null and mode == MODE_PLAY:
		var temp_factor := 0.9 + 0.1 * clampf(heat / maxf(1.0, safe), 0.0, 1.0)
		var amount := float(upgrade.get("power", 2.15)) * float(fabric.get("smooth_mult", 1.0)) * temp_factor * delta
		reduced = planet.smooth_area(hit_dir, brush_rad, amount, float(cfg_c.get("spray_falloff", 0.3)))

	if reduced > 0.0:
		_idle_time = 0.0
		combo_timer = float(cfg_rewards.get("combo_decay", 1.4))
		combo_time += delta
		var new_combo := GameRules.combo_for(combo_time, cfg_rewards)
		if new_combo > combo:
			combo = new_combo
			max_combo = maxi(max_combo, combo)
			combo_pop = 1.0
			AudioManager.play_sfx("combo", 1.0 + 0.04 * float(combo))
			_emit_moment("combo_up", "Combo x%d! Die Falten zittern." % combo, {"combo": combo})
		if not _first_iron_done:
			_first_iron_done = true
			_emit_moment("first_iron", "Der erste Berg wackelt! Weiter so.")
	else:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_time = 0.0
			combo = 1
			combo_timer = 0.0

	if pressing and heat > safe + float(cfg_chaos.get("brand_min_heat_above", 0.5)):
		if _moment_ready("hot_warning", float(cfg_chaos.get("hot_warning_cooldown", 2.6))):
			_emit_moment("hot_warning", "ZU HEISS! Rechtsklick gibt einen kühlenden Dampfstoß.")

	_update_chaos_hot(delta, pressing, spraying, safe, heat_max)
	_update_iron_visual(delta, brush_rad, safe, heat_max, reduced)

	if planet != null and mode == MODE_PLAY:
		_update_milestones(planet.get_progress())
		_update_idle(delta)

	var active_loop := pressing and interactive and not paused
	AudioManager.set_iron_loop(active_loop, heat / heat_max, 0.55 + 0.45 * clampf(combo_time / 6.0, 0.0, 1.0))


func _update_chaos_hot(delta: float, is_pressing: bool, is_spraying: bool, safe: float, heat_max: float) -> void:
	if not chaos_enabled or planet == null or mode != MODE_PLAY:
		brand_risk = maxf(0.0, brand_risk - delta * float(cfg_chaos.get("brand_risk_decay", 0.55)))
		return
	var over := heat - safe
	if is_pressing and over > float(cfg_chaos.get("brand_min_heat_above", 0.5)):
		var over_factor := 1.0 + over * float(cfg_chaos.get("brand_overheat_factor", 0.05))
		brand_risk += float(cfg_chaos.get("brand_risk_rate", 0.62)) * over_factor * delta
		if brand_risk >= 1.0:
			brand_risk = 0.0
			_create_brand(over)
	elif is_spraying:
		brand_risk = maxf(0.0, brand_risk - delta * float(cfg_chaos.get("brand_risk_spray_decay", 1.8)))
		if has_hit:
			var brush_rad := deg_to_rad(float(upgrade.get("brush_deg", 9.0))) + 0.06
			var removed := planet.clean_brands(hit_dir, brush_rad)
			if not removed.is_empty():
				stats["brands_cleaned"] = int(stats.get("brands_cleaned", 0)) + removed.size()
				AudioManager.play_sfx("hiss", 1.1, -2.0)
				for b in removed:
					var bd: Vector3 = (b as Dictionary).get("dir", hit_dir)
					var bp := planet.to_global(bd * (planet.get_local_radius(bd) + 0.12))
					_spawn_puff_burst(bp, bd, 16, 1.4, 0.1, 0.9, Color(0.95, 0.97, 1.0, 0.6))
				if _moment_ready("brand_cleaned", 1.2):
					_emit_moment("brand_cleaned", "Fleck weg! Dampf ist ein Wundermittel.")
	else:
		brand_risk = maxf(0.0, brand_risk - delta * float(cfg_chaos.get("brand_risk_decay", 0.55)))


func _create_brand(over: float) -> void:
	if planet == null:
		return
	var dir := hit_dir if has_hit else _random_unit(rng)
	var radius := deg_to_rad(float(cfg_chaos.get("brand_radius_deg", 6.8)))
	var strength := clampf(float(cfg_chaos.get("brand_strength_base", 0.62)) + over * float(cfg_chaos.get("brand_strength_over_factor", 0.015)), 0.25, 1.0)
	var res := planet.add_brand(dir, strength, radius)
	var is_new := bool(res.get("new", true))
	if is_new:
		stats["brands_created"] = int(stats.get("brands_created", 0)) + 1
	var bdir: Vector3 = res.get("dir", dir)
	var bp := planet.to_global(bdir * (planet.get_local_radius(bdir) + 0.1))
	_spawn_puff_burst(bp, bdir, 18, 1.2, 0.11, 1.3, Color(0.34, 0.3, 0.28, 0.72))
	AudioManager.play_sfx("burn", 0.9, 0.0)
	add_shake(0.18)
	heat = maxf(0.0, heat - float(cfg_chaos.get("brand_overheat_cool_drop", 12.0)))
	if is_new:
		if _moment_ready("brand_new", 1.5):
			_emit_moment("brand_new", "BRANDFLECK! Das war etwas zu viel Liebe.")
	else:
		if _moment_ready("brand_reinforced", 1.5):
			_emit_moment("brand_reinforced", "BRANDFLECK! Die Stelle qualmt schon.")
	if str(planet_def.get("fabric", "")) == "seide":
		if _moment_ready("silk_burn", 4.0):
			_emit_moment("silk_burn", "SEIDE! Das war knusprig. Kurze Züge und öfter dampfen!")


func _update_iron_visual(delta: float, brush_rad: float, safe: float, heat_max: float, reduced: float) -> void:
	var should_show := has_hit and interactive and mode == MODE_PLAY
	cursor_ring.visible = should_show
	steam_particles.emitting = spraying and should_show
	if not should_show or planet == null:
		iron.visible = false
		AudioManager.set_iron_loop(false)
		return

	var local_r := planet.get_local_radius(hit_dir)
	var surf_world := planet.to_global(hit_dir * local_r)
	var hover := 0.05 if pressing else 0.1
	var target_pos := surf_world + hit_dir * (hover + (0.025 if spraying else 0.0))
	_press_tilt = lerpf(_press_tilt, -0.055 if pressing else 0.045, 1.0 - exp(-11.0 * delta))
	var target_basis := _tangent_basis(hit_dir) * Basis(Vector3(0, 0, 1), _press_tilt)
	var target_xform := Transform3D(target_basis, target_pos)
	if not _iron_has_pos:
		iron.transform = target_xform
		_iron_has_pos = true
	else:
		iron.transform = iron.transform.interpolate_with(target_xform, 1.0 - exp(-24.0 * delta))
	iron.visible = true

	var heading_changed := 0.0
	if _has_last_hit_dir:
		heading_changed = _last_hit_dir.angle_to(hit_dir) / maxf(0.0001, delta)
	_last_hit_dir = hit_dir
	_has_last_hit_dir = true
	_iron_speed = lerpf(_iron_speed, heading_changed, 1.0 - exp(-9.0 * delta))

	var ring_world := planet.radius * planet.scale.x * sin(minf(brush_rad, 1.4)) * 1.05
	var ring_scale := Vector3.ONE * maxf(0.01, ring_world)
	cursor_ring.transform = Transform3D(_tangent_basis(hit_dir).scaled(ring_scale), surf_world + hit_dir * 0.05)

	var safe_ratio := safe / heat_max
	var heat_ratio := heat / heat_max
	var ring_col := Color(1.0, 0.9, 0.58, 0.9)
	if spraying:
		ring_col = Color(0.42, 0.82, 1.0, 0.95)
	elif heat > safe + 0.01:
		var pulse := 0.72 + 0.28 * sin(elapsed * 14.0)
		ring_col = Color(1.0, 0.25 + 0.12 * pulse, 0.25, 0.95)
	elif heat > safe - 8.0:
		ring_col = Color(1.0, 0.72, 0.32, 0.92)
	cursor_material.albedo_color = ring_col

	iron.set_heat(heat_ratio, safe_ratio)
	if reduced > 0.0 or pressing:
		iron.spin_roller(delta, 3.0 + _iron_speed * 2.2)

	if spraying:
		steam_particles.transform = Transform3D(_tangent_basis(hit_dir), surf_world + hit_dir * 0.18)


func _update_milestones(progress: float) -> void:
	var milestones: Array = cfg_c.get("milestones", [0.25, 0.5, 0.75, 0.9])
	for i in milestones.size():
		var value := float(milestones[i])
		if progress >= value and not _milestone_flags.has(i):
			_milestone_flags[i] = true
			if absf(value - float(cfg_tutorial.get("milestone_50", 0.5))) < 0.011:
				_emit_moment("milestone_50", "Halbzeit! Der Planet sieht schon deutlich weniger zerknittert aus.")
			elif absf(value - float(cfg_tutorial.get("milestone_75", 0.75))) < 0.011:
				_emit_moment("milestone_75", "Dreiviertel glatt! Nur noch ein paar Faltengebirge.")
			elif value >= float(cfg_tutorial.get("almost_done", 0.9)) - 0.011:
				_emit_moment("almost_done", "Nur noch ein klitzekleines Faltengebirge!")
	if not _progress_capture_flags.has("m25") and progress >= 0.25:
		_progress_capture_flags["m25"] = true
		_capture_frame()
	if not _progress_capture_flags.has("m50") and progress >= 0.5:
		_progress_capture_flags["m50"] = true
		_capture_frame()
	if not _progress_capture_flags.has("m75") and progress >= 0.75:
		_progress_capture_flags["m75"] = true
		_capture_frame()


func _update_idle(delta: float) -> void:
	if pressing or spraying or mode != MODE_PLAY:
		return
	_idle_time += delta
	var idle_limit := float(cfg_tutorial.get("idle_seconds", 9.0))
	if _idle_time >= idle_limit:
		if _moment_ready("idle", idle_limit):
			_emit_moment("idle", "Das Eisen wartet. Die Falten auch.")


# ---------------------------------------------------------------------------
# Abschluss
# ---------------------------------------------------------------------------

func _begin_finishing() -> void:
	if mode != MODE_PLAY:
		return
	mode = MODE_FINISHING
	pressing = false
	spraying = false
	interactive = false
	AudioManager.set_iron_loop(false)
	if steam_particles != null:
		steam_particles.emitting = false
	if cursor_ring != null:
		cursor_ring.visible = false
	if iron != null:
		iron.visible = false
	_finish_timer = 0.0
	_finish_hold = float(cfg_c.get("finish_hold_time", 1.25))
	_finish_capture_at = maxf(0.35, _finish_hold - 0.14)
	_finish_capture_done = false
	_finish_cheer_done = false
	_clear_clouds()
	_on_finish_begin()
	_emit_moment("finish", "GLATT! Der Planet glänzt.")
	AudioManager.play_sfx("fanfare")
	finish_started.emit()
	_update_finish_effects(0.0)


func _on_finish_begin() -> void:
	# Konfetti für den großen Moment
	var colors := [UiKit.CORAL, UiKit.YELLOW, UiKit.MINT, UiKit.SKY, UiKit.LILAC]
	for i in 6:
		if planet == null:
			break
		var dir := _random_unit(rng)
		var pos := planet.to_global(dir * planet.radius * 0.7) + Vector3(0, 0.4, 0)
		_spawn_confetti(pos, colors[i % colors.size()], 26, 3.6, 0.07, 1.5)


func _spawn_confetti(pos_world: Vector3, color: Color, amount: int = 24, speed: float = 3.2, size: float = 0.07, lifetime: float = 1.4) -> CPUParticles3D:
	if effects_root == null:
		return null
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -2.2, 0)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.angular_velocity_min = -240.0
	p.angular_velocity_max = 240.0
	p.color = color
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size, size, size * 0.35)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	effects_root.add_child(p)
	p.global_position = pos_world
	p.emitting = true
	get_tree().create_timer(lifetime + 0.7).timeout.connect(p.queue_free)
	return p


func _spawn_puff_burst(pos_world: Vector3, normal: Vector3, amount: int = 26, speed: float = 1.8, size: float = 0.12, lifetime: float = 1.1, color: Color = Color(0.88, 0.96, 1.0, 0.65)) -> CPUParticles3D:
	if effects_root == null:
		return null
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.85
	p.local_coords = false
	p.direction = normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	p.spread = 65.0
	p.gravity = Vector3(0, 0.45, 0)
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.damping_min = 0.5
	p.damping_max = 1.1
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	p.color = color
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	effects_root.add_child(p)
	p.global_position = pos_world
	p.emitting = true
	get_tree().create_timer(lifetime + 0.6).timeout.connect(p.queue_free)
	return p


# ---------------------------------------------------------------------------
# Zeitraffer
# ---------------------------------------------------------------------------

func _capture_frame() -> void:
	if viewport == null or DisplayServer.get_name() == "headless":
		return
	var tex := viewport.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	var w := int(cfg_timelapse.get("frame_width", 560))
	var h := int(cfg_timelapse.get("frame_height", 315))
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	_frames.append(ImageTexture.create_from_image(img))
	var max_frames := int(cfg_timelapse.get("max_frames", 12))
	while _frames.size() > max_frames:
		_frames.remove_at(1)


func _start_timelapse_timers() -> void:
	_capture_delay = float(cfg_c.get("first_capture_delay", 0.3))
	_capture_timer = float(cfg_timelapse.get("interval", 1.6))
	_progress_capture_flags.clear()
	_capture_last_progress = 0.0


# ---------------------------------------------------------------------------
# Momente & Zusammenfassung
# ---------------------------------------------------------------------------

func _update_cooldowns(delta: float) -> void:
	if _moment_cooldowns.is_empty():
		return
	for key in _moment_cooldowns.keys():
		var left := float(_moment_cooldowns[key]) - delta
		if left <= 0.0:
			_moment_cooldowns.erase(key)
		else:
			_moment_cooldowns[key] = left
	if combo_pop > 0.0:
		combo_pop = maxf(0.0, combo_pop - delta * 3.5)


func _moment_ready(key: String, cooldown: float) -> bool:
	if _moment_cooldowns.has(key):
		return false
	if cooldown > 0.0:
		_moment_cooldowns[key] = cooldown
	return true


func _emit_moment(key: String, fallback: String = "", replacements: Dictionary = {}) -> void:
	var text := GameData.moment(key, fallback)
	if text == "":
		text = fallback
	for token in replacements.keys():
		text = text.replace("{%s}" % str(token), str(replacements[token]))
	_last_moment = {"text": text, "kind": key, "age": 0.0}
	moment.emit(text, key)


func _build_summary() -> Dictionary:
	var shrink := 0.0
	if planet != null:
		shrink = clampf(1.0 - planet.scale.x, 0.0, 1.0)
	return {
		"planet_id": planet_id,
		"planet_name": str(planet_def.get("name", "")),
		"elapsed_time": elapsed,
		"max_combo": max_combo,
		"brands_created": int(stats.get("brands_created", 0)),
		"brands_cleaned": int(stats.get("brands_cleaned", 0)),
		"brands_active": planet.get_brand_count() if planet != null else 0,
		"clouds_spawned": int(stats.get("clouds_spawned", 0)),
		"clouds_hit": int(stats.get("clouds_hit", 0)),
		"clouds_blown": int(stats.get("clouds_blown", 0)),
		"shrink_pct": shrink,
		"protesters_scattered": int(stats.get("protesters_scattered", 0)),
		"auto_smoothed": float(stats.get("auto_smoothed", 0.0)),
		"frames": _frames.duplicate()
	}


func get_summary() -> Dictionary:
	if mode == MODE_DONE and not _final_summary.is_empty():
		return _final_summary.duplicate()
	return _build_summary()


func get_frames() -> Array:
	return _frames.duplicate()


func get_timelapse_frames() -> Dictionary:
	var planet_color := UiKit.color_from_hex(str(fabric.get("color", "#58b7ff")), UiKit.SKY)
	return Timelapse.collect_frames(_frames, cfg_timelapse, planet_color)


func get_progress() -> float:
	if planet == null:
		return 0.0
	return planet.get_progress()


func get_heat() -> float:
	return heat


func get_steam() -> float:
	return steam


# ---------------------------------------------------------------------------
# HUD-Daten
# ---------------------------------------------------------------------------

func get_hud_snapshot() -> Dictionary:
	var prog := 0.0
	var ratio := 0.0
	var brands_active := 0
	var shrink := 0.0
	if planet != null:
		prog = planet.get_progress()
		ratio = planet.get_smoothed_ratio()
		brands_active = planet.get_brand_count()
		shrink = clampf(1.0 - planet.scale.x, 0.0, 1.0)
	var heat_max := float(cfg_c.get("heat_max", 100.0))
	var safe := _safe_temp()
	var cap := float(upgrade.get("steam_capacity", 80.0))
	var t_index := GameData.get_planet_index(planet_id)
	return {
		"active": mode == MODE_PLAY or mode == MODE_FINISHING,
		"mode": mode,
		"planet_id": planet_id,
		"planet_name": str(planet_def.get("name", "")),
		"planet_tagline": str(planet_def.get("tagline", "")),
		"planet_index": t_index + 1,
		"planet_total": GameData.planets.size(),
		"fabric_name": str(fabric.get("name", "")),
		"fabric_color": str(fabric.get("color", "#58b7ff")),
		"fabric_weave": str(fabric.get("weave_name", "")),
		"fabric_tip": str(fabric.get("short_tip", "")),
		"planet_tip": str(planet_def.get("tip", "")),
		"progress": prog,
		"ratio": ratio,
		"time": elapsed,
		"time_text": UiKit.format_time(elapsed),
		"combo": combo,
		"combo_max_cfg": int(cfg_rewards.get("combo_max", 5)),
		"combo_active": combo_timer > 0.0,
		"combo_pop": combo_pop,
		"heat": heat,
		"heat_ratio": heat / heat_max,
		"safe_temp": safe,
		"safe_ratio": clampf(safe / heat_max, 0.0, 1.0),
		"overheated": heat > safe + 0.01,
		"steam": steam,
		"steam_max": cap,
		"steam_ratio": clampf(steam / maxf(1.0, cap), 0.0, 1.0),
		"spraying": spraying,
		"pressing": pressing,
		"upgrade_name": str(upgrade.get("name", "")),
		"upgrade_tier": int(upgrade.get("tier", 0)),
		"upgrade_brush_deg": float(upgrade.get("brush_deg", 9.0)),
		"buttons_total": SaveManager.get_buttons(),
		"brands_active": brands_active,
		"brands_created": int(stats.get("brands_created", 0)),
		"brands_cleaned": int(stats.get("brands_cleaned", 0)),
		"shrink_pct": shrink,
		"clouds_spawned": int(stats.get("clouds_spawned", 0)),
		"clouds_hit": int(stats.get("clouds_hit", 0)),
		"clouds_blown": int(stats.get("clouds_blown", 0)),
		"clouds_active": clouds.size(),
		"clouds_warning": _cloud_warning_active(),
		"protesters": protesters.size(),
		"protesters_scattered": int(stats.get("protesters_scattered", 0)),
		"wind_cooldown": _wind_cooldown,
		"wind_ratio": 0.0 if _wind_cooldown <= 0.001 else clampf(1.0 - _wind_cooldown / maxf(0.01, _wind_total), 0.0, 1.0),
		"wind_ready": _wind_cooldown <= 0.001,
		"last_moment": _last_moment.duplicate(),
		"tutorial_step": _current_tutorial_step(),
		"tutorial_visible": _tips_active() and _tip_current != "",
		"first_iron_done": _first_iron_done,
		"chaos_enabled": chaos_enabled,
		"workshop_enabled": true,
		"auto_enabled": not robot_nodes.is_empty() or not ship_nodes.is_empty(),
		"auto_robots": robot_nodes.size(),
		"orbit_ships": ship_nodes.size(),
		"auto_smoothed": float(stats.get("auto_smoothed", 0.0))
	}


func _tips_active() -> bool:
	return Settings.show_tips and not bool(SaveManager.data.get("tutorial_done", false)) and mode == MODE_PLAY


func _current_tutorial_step() -> String:
	if not _tips_active():
		return ""
	return _tip_current


func _wanted_tip() -> String:
	if not _first_iron_done:
		return "iron"
	if not _tip_seen.has("heat"):
		return "heat"
	var progress := 0.0
	if planet != null:
		progress = planet.get_progress()
	if not _tip_seen.has("wind") and (progress >= float(cfg_tutorial.get("tip_wind_progress", 0.18)) or int(stats.get("clouds_spawned", 0)) > 0):
		return "wind"
	if not _tip_seen.has("camera") and progress >= float(cfg_tutorial.get("tip_camera_progress", 0.34)):
		return "camera"
	return ""


func _update_beginner_tips(delta: float) -> void:
	if not _tips_active():
		_tip_current = ""
		_tip_timer = 0.0
		return
	var wanted := _wanted_tip()
	if wanted != _tip_current:
		_tip_current = wanted
		_tip_timer = 0.0
		if wanted != "":
			AudioManager.play_sfx("tip", 1.0, -5.0)
	if _tip_current == "" or _tip_current == "iron":
		return
	var dwell := maxf(0.5, float(cfg_tutorial.get("tip_dwell", 8.0)))
	_tip_timer += delta
	if _tip_timer >= dwell:
		_tip_seen[_tip_current] = true
		_tip_timer = 0.0
		_tip_current = ""
		_check_tutorial_finished()
		if _tips_active():
			var next_wanted := _wanted_tip()
			if next_wanted != "":
				_tip_current = next_wanted
				AudioManager.play_sfx("tip", 1.0, -5.0)


func _check_tutorial_finished() -> void:
	if not (_tip_seen.has("heat") and _tip_seen.has("wind") and _tip_seen.has("camera")):
		return
	SaveManager.mark_tutorial_done()
	if not _tip_done_announced:
		_tip_done_announced = true
		_emit_moment("tutorial_all_done", "Tipps komplett! Du weißt jetzt alles – viel Spaß beim Bügeln.")


func mark_tutorial_done() -> void:
	SaveManager.mark_tutorial_done()
