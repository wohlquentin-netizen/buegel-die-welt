class_name MeshFactory
extends RefCounted
## Eigene Ring-Meshes statt TorusMesh: volle Kontrolle und sauber im Headless-Test.


static func make_torus(inner_radius: float, outer_radius: float, rings: int = 32, ring_segments: int = 10) -> ArrayMesh:
	var major := (inner_radius + outer_radius) * 0.5
	var tube := maxf(0.0001, (outer_radius - inner_radius) * 0.5)
	rings = maxi(3, rings)
	ring_segments = maxi(3, ring_segments)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(rings * ring_segments)
	norms.resize(rings * ring_segments)
	for i in rings:
		var u := TAU * float(i) / float(rings)
		var cu := cos(u)
		var su := sin(u)
		for j in ring_segments:
			var v := TAU * float(j) / float(ring_segments)
			var cv := cos(v)
			var sv := sin(v)
			var n := Vector3(cv * cu, sv, cv * su)
			var idx := i * ring_segments + j
			verts[idx] = Vector3(major * cu, 0.0, major * su) + n * tube
			norms[idx] = n
	for i in rings:
		var ni := (i + 1) % rings
		for j in ring_segments:
			var nj := (j + 1) % ring_segments
			var a := i * ring_segments + j
			var b := ni * ring_segments + j
			var c := ni * ring_segments + nj
			var d := i * ring_segments + nj
			indices.append(a)
			indices.append(b)
			indices.append(c)
			indices.append(a)
			indices.append(c)
			indices.append(d)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
