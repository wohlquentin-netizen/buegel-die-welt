class_name IronPlanet
extends Node3D
## Der zerknitterte Planet. Falten sind echte Vertices; Bügeln glättet sie, Chaos bügelt sie zurück.

const LON := 112
const LAT := 56

var radius := 2.35
var relief := 0.08
var fabric: Dictionary = {}
var planet_def: Dictionary = {}
var seed_value := 101
var threshold := 0.92

var mesh_instance: MeshInstance3D
var atmosphere: MeshInstance3D
var _mesh := ArrayMesh.new()
var material: ShaderMaterial

var dirs := PackedVector3Array()
var profiles := PackedFloat32Array()
var remaining := PackedFloat32Array()
var scorch := PackedFloat32Array()
var weights := PackedFloat32Array()
var triangles := PackedInt32Array()
var normals := PackedVector3Array()
var vertices := PackedVector3Array()
var colors := PackedColorArray()

var brands: Array[Dictionary] = []
var _next_brand_id := 1
var _weighted_total := 1.0
var _weighted_left := 1.0
var _dirty := true
var _rebuild_accum := 0.0
var _complete := false
var built := false


func setup(planet_data: Dictionary, fabric_data: Dictionary, p_threshold: float, p_radius: float) -> void:
	planet_def = planet_data
	fabric = fabric_data
	threshold = clampf(p_threshold, 0.05, 1.0)
	radius = p_radius
	relief = float(planet_data.get("relief", 0.08))
	seed_value = int(planet_data.get("seed", 101))

	_build_topology()
	_build_profiles()

	remaining.resize(dirs.size())
	remaining.fill(1.0)
	scorch.resize(dirs.size())
	scorch.fill(0.0)
	brands.clear()
	_next_brand_id = 1
	_complete = false

	_weighted_total = 0.0
	for w in weights:
		_weighted_total += w
	_weighted_left = _weighted_total

	_setup_material()
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "PlanetMesh"
	mesh_instance.mesh = _mesh
	mesh_instance.material_override = material
	add_child(mesh_instance)
	_build_atmosphere()
	built = true
	_rebuild()


func _hex(value: Variant, fallback: Color) -> Color:
	return Color.from_string(str(value), fallback)


func _setup_material() -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/planet_fabric.gdshader")
	material.set_shader_parameter("fabric_color", _hex(fabric.get("color", "#58b7ff"), Color(0.35, 0.72, 1.0)))
	material.set_shader_parameter("dust_color", _hex(fabric.get("dust_color", "#d9c5a6"), Color(0.85, 0.77, 0.65)))
	material.set_shader_parameter("scorch_color", Color(0.07, 0.04, 0.025))
	material.set_shader_parameter("pattern_type", float(int(fabric.get("pattern", 0))))
	material.set_shader_parameter("roughness_value", float(fabric.get("roughness", 0.86)))
	material.set_shader_parameter("rim_strength", 0.42)
	material.set_shader_parameter("rim_color", _hex(fabric.get("rim_color", "#bfe9ff"), Color(0.75, 0.9, 1.0)))


func _build_atmosphere() -> void:
	if atmosphere != null and is_instance_valid(atmosphere):
		atmosphere.queue_free()
	atmosphere = MeshInstance3D.new()
	atmosphere.name = "Atmosphere"
	var sphere := SphereMesh.new()
	sphere.radius = radius * 1.055
	sphere.height = radius * 2.11
	sphere.radial_segments = 64
	sphere.rings = 32
	atmosphere.mesh = sphere
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/atmosphere.gdshader")
	mat.set_shader_parameter("glow_color", _hex(fabric.get("atmosphere", "#79d2ff"), Color(0.45, 0.8, 1.0)))
	mat.set_shader_parameter("power", 2.8)
	mat.set_shader_parameter("strength", 0.95)
	atmosphere.material_override = mat
	atmosphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(atmosphere)


func _build_topology() -> void:
	dirs.clear()
	var tri_list: Array[int] = []
	dirs.append(Vector3.UP)
	for lat in range(1, LAT):
		var theta := PI * float(lat) / float(LAT)
		var st := sin(theta)
		var ct := cos(theta)
		for lon in range(LON):
			var phi := TAU * float(lon) / float(LON)
			dirs.append(Vector3(st * cos(phi), ct, st * sin(phi)).normalized())
	dirs.append(Vector3.DOWN)
	var south := dirs.size() - 1

	for lon in range(LON):
		_push_tri(tri_list, 0, 1 + lon, 1 + (lon + 1) % LON)

	for lat in range(1, LAT - 1):
		var ring_a := 1 + (lat - 1) * LON
		var ring_b := 1 + lat * LON
		for lon in range(LON):
			var next_lon := (lon + 1) % LON
			var a := ring_a + lon
			var b := ring_a + next_lon
			var c := ring_b + lon
			var d := ring_b + next_lon
			_push_tri(tri_list, a, c, d)
			_push_tri(tri_list, a, d, b)

	var last_ring := 1 + (LAT - 2) * LON
	for lon in range(LON):
		var next_lon := (lon + 1) % LON
		_push_tri(tri_list, last_ring + lon, south, last_ring + next_lon)

	triangles = PackedInt32Array(tri_list)
	weights.resize(dirs.size())
	for i in dirs.size():
		var d := dirs[i]
		weights[i] = maxf(0.02, sqrt(maxf(0.0, 1.0 - d.y * d.y)))


func _push_tri(tri_list: Array[int], a: int, b: int, c: int) -> void:
	# Godot zeichnet Vorderseiten im Uhrzeigersinn. Wir prüfen die Windung
	# einmal an der Kugel und drehen sie bei Bedarf um.
	var pa := dirs[a]
	var pb := dirs[b]
	var pc := dirs[c]
	var n := (pb - pa).cross(pc - pa)
	var outward := pa + pb + pc
	if n.dot(outward) > 0.0:
		tri_list.append(a)
		tri_list.append(c)
		tri_list.append(b)
	else:
		tri_list.append(a)
		tri_list.append(b)
		tri_list.append(c)


func _build_profiles() -> void:
	profiles.resize(dirs.size())
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 17
	var count := int(planet_def.get("crease_count", 9))
	var c_normals: Array[Vector3] = []
	var c_offsets: Array[float] = []
	var c_widths: Array[float] = []
	var c_strengths: Array[float] = []
	for k in count:
		var n := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		if n.length() < 0.05:
			n = Vector3.RIGHT
		n = n.normalized()
		c_normals.append(n)
		c_offsets.append(rng.randf_range(-0.52, 0.52))
		c_widths.append(rng.randf_range(0.038, 0.082))
		c_strengths.append(rng.randf_range(0.58, 1.0))

	var offset_seed := float(seed_value) * 0.173
	for i in dirs.size():
		var d := dirs[i]
		var crease := 0.0
		for k in count:
			var dist: float = absf(d.dot(c_normals[k]) - c_offsets[k])
			var w: float = c_widths[k]
			var value: float = c_strengths[k] * exp(-(dist * dist) / (w * w))
			if value > crease:
				crease = value
		var f1 := noise.get_noise_3dv(d * 1.75 + Vector3(offset_seed, 1.7, 0.4))
		var f2 := noise.get_noise_3dv(d * 3.3 + Vector3(0.3, offset_seed, 5.5))
		var ridge1 := pow(clampf(1.0 - absf(f1), 0.0, 1.0), 2.4)
		var ridge2 := pow(clampf(1.0 - absf(f2), 0.0, 1.0), 3.2)
		var ridge := clampf(ridge1 * 0.72 + ridge2 * 0.36, 0.0, 1.0)
		var p := clampf(maxf(crease, ridge * 0.9) + crease * ridge * 0.2, 0.0, 1.0)
		profiles[i] = clampf(pow(p, 0.82), 0.0, 1.0)


func _process(delta: float) -> void:
	if not built or not _dirty:
		return
	_rebuild_accum += delta
	if _rebuild_accum >= 0.033:
		_rebuild()


func _rebuild() -> void:
	var count := dirs.size()
	vertices.resize(count)
	colors.resize(count)
	normals.resize(count)
	normals.fill(Vector3.ZERO)

	for i in count:
		var r := radius * (1.0 + remaining[i] * profiles[i] * relief)
		vertices[i] = dirs[i] * r
		colors[i] = Color(clampf(1.0 - remaining[i], 0.0, 1.0), clampf(scorch[i], 0.0, 1.0), 0.0, 1.0)

	var tri_count := triangles.size()
	var t := 0
	while t < tri_count:
		var ia := triangles[t]
		var ib := triangles[t + 1]
		var ic := triangles[t + 2]
		var pa := vertices[ia]
		var pb := vertices[ib]
		var pc := vertices[ic]
		# Auswärtsnormalen für die im Uhrzeigersinn gewickelten Flächen
		var face_n := (pc - pa).cross(pb - pa)
		normals[ia] += face_n
		normals[ib] += face_n
		normals[ic] += face_n
		t += 3

	for i in count:
		var n := normals[i]
		if n.length_squared() > 0.0000001:
			normals[i] = n.normalized()
		else:
			normals[i] = dirs[i]

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = triangles
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_dirty = false
	_rebuild_accum = 0.0


func flush_rebuild() -> void:
	if _dirty:
		_rebuild()


func get_smoothed_ratio() -> float:
	if _weighted_total <= 0.0:
		return 1.0
	return clampf(1.0 - _weighted_left / _weighted_total, 0.0, 1.0)


func get_progress() -> float:
	return clampf(get_smoothed_ratio() / maxf(0.001, threshold), 0.0, 1.0)


func is_complete() -> bool:
	return get_smoothed_ratio() >= threshold


func smooth_area(dir: Vector3, radius_rad: float, amount: float, min_falloff: float = 0.25) -> float:
	if amount <= 0.0:
		return 0.0
	var d := dir.normalized()
	var radius_clamped := clampf(radius_rad, 0.001, PI * 0.98)
	var cos_lim := cos(radius_clamped)
	var inv := 1.0 / maxf(0.0001, 1.0 - cos_lim)
	var weighted_reduction := 0.0
	var count := dirs.size()
	for i in count:
		if remaining[i] <= 0.0:
			continue
		var dv := dirs[i].dot(d)
		if dv <= cos_lim:
			continue
		var u := clampf((dv - cos_lim) * inv, 0.0, 1.0)
		var falloff := smoothstep(0.0, 1.0, u)
		falloff = min_falloff + (1.0 - min_falloff) * falloff
		var delta := minf(remaining[i], amount * falloff)
		if delta > 0.0:
			remaining[i] -= delta
			weighted_reduction += weights[i] * delta
	if weighted_reduction > 0.0:
		_weighted_left = maxf(0.0, _weighted_left - weighted_reduction)
		_dirty = true
	return weighted_reduction


func add_wrinkles(dir: Vector3, radius_rad: float, amount: float, min_falloff: float = 0.2) -> float:
	if amount <= 0.0:
		return 0.0
	var d := dir.normalized()
	var radius_clamped := clampf(radius_rad, 0.001, PI * 0.98)
	var cos_lim := cos(radius_clamped)
	var inv := 1.0 / maxf(0.0001, 1.0 - cos_lim)
	var weighted_added := 0.0
	var count := dirs.size()
	for i in count:
		if remaining[i] >= 1.0:
			continue
		var dv := dirs[i].dot(d)
		if dv <= cos_lim:
			continue
		var u := clampf((dv - cos_lim) * inv, 0.0, 1.0)
		var falloff := smoothstep(0.0, 1.0, u)
		falloff = min_falloff + (1.0 - min_falloff) * falloff
		var before := remaining[i]
		remaining[i] = minf(1.0, before + amount * falloff)
		weighted_added += weights[i] * (remaining[i] - before)
	if weighted_added > 0.0:
		_weighted_left = minf(_weighted_total, _weighted_left + weighted_added)
		_dirty = true
	return weighted_added


func polish_step(delta: float, rate: float) -> void:
	var step := rate * delta
	if step <= 0.0:
		return
	var changed := false
	var total := 0.0
	for i in dirs.size():
		var before := remaining[i]
		if before > 0.0:
			var after := maxf(0.0, before - step)
			remaining[i] = after
			total += weights[i] * (before - after)
			changed = true
	if changed:
		_weighted_left = maxf(0.0, _weighted_left - total)
		_dirty = true


func add_brand(dir: Vector3, strength: float, radius_rad: float) -> Dictionary:
	var d := dir.normalized()
	var reinforce_deg := float(GameData.chaos_cfg().get("brand_reinforce_deg", 3.2))
	var reinforce_rad := deg_to_rad(reinforce_deg)
	var str_clamped := clampf(strength, 0.25, 1.0)

	var nearest_index := -1
	var nearest_angle := 10.0
	for i in brands.size():
		var angle: float = acos(clampf((brands[i]["dir"] as Vector3).dot(d), -1.0, 1.0))
		if angle < nearest_angle:
			nearest_angle = angle
			nearest_index = i

	if nearest_index >= 0 and (nearest_angle <= reinforce_rad or brands.size() >= int(GameData.chaos_cfg().get("brand_max_count", 14))):
		var b: Dictionary = brands[nearest_index]
		b["strength"] = minf(1.0, float(b.get("strength", 0.6)) + 0.24)
		brands[nearest_index] = b
		_recompute_scorch()
		return {"id": int(b.get("id", 0)), "new": false, "dir": b.get("dir", d), "strength": float(b.get("strength", 0.8))}

	var id := _next_brand_id
	_next_brand_id += 1
	var brand := {"id": id, "dir": d, "strength": str_clamped, "radius": radius_rad}
	brands.append(brand)
	_recompute_scorch()
	return {"id": id, "new": true, "dir": d, "strength": str_clamped}


func _recompute_scorch() -> void:
	scorch.fill(0.0)
	var count := dirs.size()
	for b in brands:
		var bd: Vector3 = b.get("dir", Vector3.UP)
		var br := clampf(float(b.get("radius", 0.12)), 0.01, PI * 0.9)
		var bs := clampf(float(b.get("strength", 0.7)), 0.0, 1.0)
		var cos_lim := cos(br)
		var inv := 1.0 / maxf(0.0001, 1.0 - cos_lim)
		for i in count:
			var dv := dirs[i].dot(bd)
			if dv > cos_lim:
				var u := clampf((dv - cos_lim) * inv, 0.0, 1.0)
				var f := smoothstep(0.0, 1.0, u)
				f = 0.25 + 0.75 * f
				f *= 0.86 + 0.14 * profiles[i]
				scorch[i] = minf(1.0, scorch[i] + bs * f)
	_dirty = true


func clean_brands(dir: Vector3, radius_rad: float) -> Array:
	var removed: Array = []
	if brands.is_empty():
		return removed
	var d := dir.normalized()
	var kept: Array[Dictionary] = []
	var reach := maxf(radius_rad, 0.03)
	for b in brands:
		var angle: float = acos(clampf((b.get("dir", Vector3.UP) as Vector3).dot(d), -1.0, 1.0))
		var brand_reach := reach + float(b.get("radius", 0.1)) * 0.25
		if angle <= brand_reach:
			removed.append(b)
		else:
			kept.append(b)
	if not removed.is_empty():
		brands = kept
		_recompute_scorch()
	return removed


func get_brand_count() -> int:
	return brands.size()


func get_average_scorch() -> float:
	if _weighted_total <= 0.0:
		return 0.0
	var total := 0.0
	for i in dirs.size():
		total += weights[i] * scorch[i]
	return clampf(total / _weighted_total, 0.0, 1.0)


func _nearest_index(dir: Vector3) -> int:
	var d := dir.normalized()
	var theta := acos(clampf(d.y, -1.0, 1.0))
	var lat_i := clampi(int(round(theta / PI * float(LAT))), 1, LAT - 1)
	var phi := atan2(d.z, d.x)
	if phi < 0.0:
		phi += TAU
	var lon_i := int(round(phi / TAU * float(LON))) % LON
	return 1 + (lat_i - 1) * LON + lon_i


func get_local_radius(dir: Vector3) -> float:
	if dirs.is_empty():
		return radius
	var idx := _nearest_index(dir)
	return radius * (1.0 + remaining[idx] * profiles[idx] * relief)


func pick_unsmoothed_dir(rng: RandomNumberGenerator, attempts: int = 30) -> Vector3:
	if dirs.is_empty():
		return Vector3.UP
	var count := dirs.size()
	var best_idx := 0
	var best_score := -1.0
	for k in attempts:
		var idx := rng.randi_range(0, count - 1)
		var score := remaining[idx] * (0.35 + profiles[idx]) * (0.55 + 0.45 * rng.randf())
		if score > best_score:
			best_score = score
			best_idx = idx
	return dirs[best_idx]


func pick_smoothed_dir(rng: RandomNumberGenerator) -> Vector3:
	if dirs.is_empty():
		return Vector3.UP
	var total := 0.0
	for i in dirs.size():
		var s := 1.0 - remaining[i]
		if s > 0.2:
			total += s
	if total > 0.0:
		var pick := rng.randf() * total
		for i in dirs.size():
			var s := 1.0 - remaining[i]
			if s > 0.2:
				pick -= s
				if pick <= 0.0:
					return dirs[i]
		return dirs[0]
	return pick_unsmoothed_dir(rng, 60)


func get_max_remaining() -> float:
	var m := 0.0
	for v in remaining:
		if v > m:
			m = v
	return m


func force_complete_instant() -> void:
	remaining.fill(0.0)
	_weighted_left = 0.0
	_dirty = true
	flush_rebuild()


# ---------------------------------------------------------------------------
# Koop-Snapshot (Etappe 6): Der Host exportiert den Planetenzustand JSON-fähig.
# ---------------------------------------------------------------------------

func export_state() -> Dictionary:
	var brand_rows: Array = []
	for b in brands:
		var bd: Vector3 = b.get("dir", Vector3.UP)
		brand_rows.append({
			"id": int(b.get("id", 0)),
			"dir": [bd.x, bd.y, bd.z],
			"strength": float(b.get("strength", 0.7)),
			"radius": float(b.get("radius", 0.12))
		})
	return {
		"remaining": Marshalls.raw_to_base64(remaining.to_byte_array()),
		"brands": brand_rows,
		"next_brand_id": _next_brand_id
	}


func import_state(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	if not state.has("remaining") or not state.has("brands"):
		return false
	if typeof(state.get("brands")) != TYPE_ARRAY:
		return false
	var raw: PackedByteArray = Marshalls.base64_to_raw(str(state.get("remaining", "")))
	if raw.size() != remaining.size() * 4:
		return false
	var decoded: PackedFloat32Array = raw.to_float32_array()
	if decoded.size() != remaining.size():
		return false
	var new_brands: Array[Dictionary] = []
	for row in (state.get("brands", []) as Array):
		if typeof(row) != TYPE_DICTIONARY:
			return false
		var d: Variant = (row as Dictionary).get("dir", null)
		if typeof(d) != TYPE_ARRAY or (d as Array).size() != 3:
			return false
		var arr: Array = d
		if typeof(arr[0]) != TYPE_INT and typeof(arr[0]) != TYPE_FLOAT:
			return false
		if typeof(arr[1]) != TYPE_INT and typeof(arr[1]) != TYPE_FLOAT:
			return false
		if typeof(arr[2]) != TYPE_INT and typeof(arr[2]) != TYPE_FLOAT:
			return false
		var dir := Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		if dir.length_squared() < 0.000001:
			return false
		new_brands.append({
			"id": int((row as Dictionary).get("id", 0)),
			"dir": dir.normalized(),
			"strength": clampf(float((row as Dictionary).get("strength", 0.7)), 0.25, 1.0),
			"radius": clampf(float((row as Dictionary).get("radius", 0.12)), 0.01, PI * 0.9)
		})
	for i in decoded.size():
		remaining[i] = clampf(decoded[i], 0.0, 1.0)
	brands = new_brands
	var highest_id := 0
	for b in brands:
		highest_id = maxi(highest_id, int(b.get("id", 0)))
	_next_brand_id = maxi(highest_id + 1, int(state.get("next_brand_id", 1)))
	_weighted_left = 0.0
	for i in remaining.size():
		_weighted_left += remaining[i] * weights[i]
	_weighted_left = clampf(_weighted_left, 0.0, _weighted_total)
	_complete = get_smoothed_ratio() >= threshold
	_recompute_scorch()
	_dirty = true
	flush_rebuild()
	return true
