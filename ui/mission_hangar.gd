extends RefCounted
## Decorado fijo del parte de misión, agrupado en una malla reutilizable.

static var _mesh: ArrayMesh

static func prepare() -> void:
	if _mesh == null:
		var g := MeshKit.new()
		var iron := Color("#414a47")
		var wood := Color("#776548")
		var cement := Color("#75756a")
		g.paint(cement, MeshKit.MATTE)
		g.box(Vector3(38, 0.10, 38), Vector3(0, -0.05, 0))
		g.box(Vector3(38, 8, 0.25), Vector3(0, 4, 8))
		for bay in range(-4, 5):
			var x := bay * 3.8
			g.paint(iron, MeshKit.MATTE)
			g.box(Vector3(0.20, 7.8, 0.34), Vector3(x, 3.9, 7.72))
			g.box(Vector3(3.8, 0.18, 0.32), Vector3(x, 4.65, 7.70))
			# Ventanales altos, con perfiles delante del vidrio.
			g.paint(Color("#b8c5bb"), MeshKit.MATTE)
			g.box(Vector3(3.50, 1.32, 0.10), Vector3(x + 1.9, 3.75, 7.78))
			g.paint(iron, MeshKit.MATTE)
			g.box(Vector3(3.55, 0.07, 0.13), Vector3(x + 1.9, 3.75, 7.68))
			for pane in [0.98, 1.90, 2.82]:
				g.box(Vector3(0.065, 1.36, 0.13), Vector3(x + pane, 3.75, 7.68))
		# Portón corredero de tablones con refuerzos diagonales.
		for side in [-1, 1]:
			var x: float = side * 1.22
			g.paint(wood, MeshKit.MATTE)
			g.box(Vector3(2.42, 3.0, 0.22), Vector3(x, 1.5, 7.55))
			g.paint(iron, MeshKit.MATTE)
			for y in [0.20, 2.80]:
				g.box(Vector3(2.42, 0.12, 0.12), Vector3(x, y, 7.38))
			g.at(Vector3(x, 1.5, 7.38), Vector3(0, 0, side * 0.68))
			g.box(Vector3(0.13, 3.62, 0.12))
			g.at(Vector3.ZERO)
		# Cerchas transversales y juntas entre las losas de hormigón.
		g.paint(iron, MeshKit.MATTE)
		for z in [3.0, 7.0]:
			g.box(Vector3(38, 0.18, 0.16), Vector3(0, 4.9, z))
			for span in range(-5, 6):
				g.at(Vector3(span * 3.0, 5.38, z), Vector3(0, 0, 0.32 if span % 2 == 0 else -0.32))
				g.box(Vector3(3.2, 0.10, 0.12))
			g.at(Vector3.ZERO)
		g.paint(Color("#62625b"), MeshKit.MATTE)
		for seam in range(-3, 4):
			g.box(Vector3(0.018, 0.004, 32), Vector3(seam * 4.0, 0.002, 0))
			g.box(Vector3(32, 0.004, 0.018), Vector3(0, 0.002, seam * 4.0))
		# Cajas con listones y líneas pintadas en el suelo de la nave.
		for pos in [Vector3(-4.4, 0.5, 5.2), Vector3(-5.4, 0.5, 4.1), Vector3(5, 0.5, 6)]:
			g.paint(wood, MeshKit.MATTE)
			g.box(Vector3(1.55, 1, 1.05), pos)
			g.paint(Color("#514a38"), MeshKit.MATTE)
			for dx in [-0.55, 0.55]:
				g.box(Vector3(0.12, 1.03, 1.08), pos + Vector3.RIGHT * dx)
		g.paint(Color("#b39d66"), MeshKit.MATTE)
		for x in [-3.6, 3.6]:
			g.box(Vector3(0.075, 0.008, 13), Vector3(x, 0.005, -1))
		_mesh = g.commit()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.93
		_mesh.surface_set_material(0, material)

static func build() -> MeshInstance3D:
	prepare()
	var instance := MeshInstance3D.new()
	instance.mesh = _mesh
	return instance
