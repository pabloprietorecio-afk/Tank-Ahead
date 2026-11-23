extends SceneTree
## Comprueba que las normales de las mallas de los aviones miran hacia fuera.
func _init() -> void:
	var spec: Dictionary = PlaneModel.spec_of("P-47 THUNDERBOLT")
	var built: Dictionary = PlaneModel._build(spec)
	var mesh: ArrayMesh = built["paint"]
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Ala: el punto más alto a x = 3 m; fuselaje: el más alto en z = 0.
	var best_w: int = -1
	var best_f: int = -1
	for i in verts.size():
		var part: int = int(uvs[i].x + 0.5)
		if part == 1 and absf(verts[i].x - 3.0) < 0.4 and (best_w < 0 or verts[i].y > verts[best_w].y):
			best_w = i
		if part == 0 and absf(verts[i].z) < 0.3 and (best_f < 0 or verts[i].y > verts[best_f].y):
			best_f = i
	print("ala arriba: ", verts[best_w], " normal ", normals[best_w])
	var glass: ArrayMesh = built["glass"]
	var g: Array = glass.surface_get_arrays(0)
	var gv: PackedVector3Array = g[Mesh.ARRAY_VERTEX]
	var gn: PackedVector3Array = g[Mesh.ARRAY_NORMAL]
	var top: int = 0
	for i in gv.size():
		if gv[i].y > gv[top].y:
			top = i
	print("cristal arriba: ", gv[top], " normal ", gn[top])
	print("fuselaje arriba: ", verts[best_f], " normal ", normals[best_f])
	# Primer triángulo que contenga best_w: su orden.
	for t in range(0, idx.size(), 3):
		if idx[t] == best_w or idx[t + 1] == best_w or idx[t + 2] == best_w:
			var a: Vector3 = verts[idx[t]]
			var b: Vector3 = verts[idx[t + 1]]
			var c: Vector3 = verts[idx[t + 2]]
			print("tri ala: (b-a)x(c-a) = ", (b - a).cross(c - a).normalized())
			break
	for name: String in PlaneModel.SPECS:
		var b: Dictionary = PlaneModel._build(PlaneModel.spec_of(name))
		var tris: int = 0
		for m: ArrayMesh in [b["paint"], b["glass"]]:
			tris += m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
		print("TRIS %-18s %d" % [name, tris])
	quit()
