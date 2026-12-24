class_name Scenery
## Detalle del paisaje (OPCIONES → «PAISAJE»): BAJO es el aspecto de siempre, todo generado por
## código; MEDIO y ALTO añaden fotos CC0 de ambientCG (assets/textures): copas de árbol hechas de
## ramilletes de hojas, troncos con corteza, grano fotográfico en el suelo y, en ALTO, agua que
## refleja la orilla y los árboles (sondas de reflejo).

const NAMES: Array[String] = ["BAJO", "MEDIO", "ALTO"]
## Capa de dibujo del agua: solo ella recibe el reflejo de las sondas del río.
const WATER_LAYER: int = 1 << 19

static var _cards: Dictionary = {}
static var _leaf_materials: Dictionary = {}
static var _bark_materials: Dictionary = {}
static var _charred_leaves: ShaderMaterial
static var _charred_bark: ShaderMaterial
static var _textures: Dictionary = {}


## Pasa a los shaders comunes (casas, muros, rocas, tejados...) si llevan grano de foto. Se llama
## al montar el campo y la portada del menú.
const GLOBAL_TEXTURES := [["photo_brick", "photo_brick.jpg"], ["photo_stone", "photo_stone.jpg"], ["photo_concrete", "photo_concrete.jpg"],
			["photo_plaster", "photo_plaster.jpg"], ["photo_wood", "photo_wood.jpg"], ["photo_rock", "photo_rock.jpg"],
			["photo_roof", "photo_roof.jpg"], ["photo_slate", "photo_slate.jpg"], ["photo_soil", "ground_dirt.jpg"], ["photo_foam", "photo_foam.jpg"],
			["photo_metal", "photo_metal.jpg"], ["photo_rust", "photo_rust.jpg"], ["photo_rust_mask", "photo_rust_mask.jpg"]]

static func apply_globals() -> void:
	RenderingServer.global_shader_parameter_set(&"scenery_photo", 1.0 if detailed() else 0.0)
	if not detailed():
		return
	for pair in GLOBAL_TEXTURES:
		RenderingServer.global_shader_parameter_set(StringName(pair[0]), texture(pair[1]))


static func apply_globals_chunked() -> void:
	RenderingServer.global_shader_parameter_set(&"scenery_photo", 1.0 if detailed() else 0.0)
	if not detailed():
		return
	for pair in GLOBAL_TEXTURES:
		await Loading.breathe()
		RenderingServer.global_shader_parameter_set(StringName(pair[0]), texture(pair[1]))


## ¿Fotos y ramilletes? (MEDIO o ALTO)
static func detailed() -> bool:
	return GameSettings.active_scenery >= 1


## ¿Reflejos del agua? (ALTO)
static func high() -> bool:
	return GameSettings.active_scenery >= 2


static func texture(name: String) -> Texture2D:
	if not _textures.has(name):
		_textures[name] = load("res://assets/textures/%s" % name)
	return _textures[name]


## Copa de ramilletes en el mismo espacio que `PropFactory._crown_mesh` (radio ~0,6 en
## horizontal y ~0,45 en vertical, centrada en el origen), para usar la misma escala y posición.
## `cards` es cuántos ramilletes lleva y `spread` la abre (abedul, más rala).
static func leaf_crown_mesh(variant: int, cards: int = 120, spread: float = 1.0) -> ArrayMesh:
	var key: String = "%d|%d|%.2f" % [variant, cards, spread]
	if _cards.has(key):
		return _cards[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + variant * 31 + cards
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := Vector3(0.6, 0.56, 0.6) * spread
	for i in cards:
		# Más ramilletes cerca de la superficie de la copa que dentro.
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var depth: float = pow(rng.randf(), 0.6)
		var center: Vector3 = dir * radius * lerpf(0.15, 1.0, depth)
		# Un poco de bulto irregular: la copa no es un huevo perfecto.
		center += Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.05, 0.08), rng.randf_range(-0.08, 0.08))
		var size: float = rng.randf_range(0.3, 0.42) * spread
		var facing: Vector3 = (dir + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.3, 0.9), rng.randf_range(-0.7, 0.7))).normalized()
		# Oclusión: oscuro dentro y por debajo de la copa.
		var light: float = clampf(depth * 0.75 + (center.y / radius.y) * 0.25 + 0.2, 0.0, 1.0)
		add_card(st, rng, center, facing, size, light, radius, Vector3.ZERO)
	var mesh: ArrayMesh = st.commit()
	_cards[key] = mesh
	PerformanceProfile.trim_cache(_cards, 96)
	return mesh


## Una tarjeta de ramillete en `st`: centrada en `center`, mirando hacia `facing`, de lado
## `size`, con oclusión `light` (0 oscuro..1 al sol). La normal sale de `middle` hacia fuera
## (escalada por `radius`), como si la copa fuera una esfera.
static func add_card(st: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, facing: Vector3, size: float, light: float, radius: Vector3, middle: Vector3, tone: Color = Color.WHITE) -> void:
	var side: Vector3 = facing.cross(Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT).normalized()
	var up: Vector3 = side.cross(facing).normalized()
	var spin: float = rng.randf() * TAU
	var axis_a: Vector3 = (side * cos(spin) + up * sin(spin)) * size * 0.5
	var axis_b: Vector3 = (-side * sin(spin) + up * cos(spin)) * size * 0.5
	var cell: int = rng.randi() % 4
	var uv0 := Vector2(cell % 2, cell / 2) * 0.5
	var corners: Array = [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
	var points: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for c in corners:
		points.append(center + axis_a * c[0] + axis_b * c[1])
		uvs.append(uv0 + Vector2((c[0] + 1.0) * 0.25, (1.0 - c[1]) * 0.25))
	for index in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = points[index]
		var n: Vector3 = ((p - middle) / radius + Vector3(0.0, 0.35, 0.0)).normalized()
		st.set_normal(n)
		st.set_color(Color(light, light, light) * tone)
		st.set_uv(uvs[index])
		st.add_vertex(p)


static var _hedge_interior: ShaderMaterial

static func hedge_interior_material() -> ShaderMaterial:
	if _hedge_interior == null:
		_hedge_interior = ShaderMaterial.new()
		_hedge_interior.shader = preload("res://shaders/hedge_interior.gdshader")
		_hedge_interior.set_shader_parameter("noise_tex", VectorMaterials.noise())
	return _hedge_interior


## Ramilletes de un seto del bocage: `rings` son las secciones del seto (cada una, una lista de
## puntos de su contorno en el espacio del seto, con X a lo largo). Una tarjeta por punto y algo
## más arriba en la cresta.
static func hedge_cards(rings: Array) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = rings.size() * 7 + 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var twigs := SurfaceTool.new()
	twigs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_twigs := false
	for ring: Array in rings:
		var top: float = 1.0
		for point: Vector3 in ring:
			top = maxf(top, point.y)
		var middle := Vector3(ring[0].x, top * 0.44, 0.0)
		var radius := Vector3(1.6, maxf(top - 1.0, 0.5) * 0.65, 1.6)
		for point: Vector3 in ring:
			if point.y < 0.0:
				continue
			var sun := smoothstep(-0.2, 0.9, sin(point.x * 0.93 + point.z + top))
			var tone := Color.WHITE.lerp(Color(1.0, 0.84, 0.48), sun)
			for k in 2:
				var spread := Vector3(rng.randf_range(-0.64, 0.64), rng.randf_range(-0.24, 0.35), rng.randf_range(-0.16, 0.16))
				var center: Vector3 = middle.lerp(point, 0.90) + spread * 0.70
				var out: Vector3 = (center - middle).normalized()
				var facing: Vector3 = (out + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.7), rng.randf_range(-0.6, 0.6))).normalized()
				var light: float = clampf(0.35 + (center.y - 1.0) / maxf(top - 1.0, 0.5) * 0.6, 0.0, 1.0)
				add_card(st, rng, center, facing, rng.randf_range(0.73, 1.12), light, radius, middle, tone)
			if point.y > top * 0.40 and rng.randf() < 0.24:
				has_twigs = true
				var outward := (point - middle).normalized()
				var tip := point + outward * rng.randf_range(0.15, 0.39)
				var fork := point.lerp(tip, 0.52)
				var bud := tip + Vector3(rng.randf_range(-0.27, 0.27), 0.12, 0)
				var bark := Color(0.22, 0.19, 0.12)
				_hedge_sprig(twigs, point - outward * 0.28, tip, 0.025, bark)
				_hedge_sprig(twigs, fork, bud, 0.015, bark)
				add_card(st, rng, tip, outward, 0.54, 0.90, radius, middle, tone)
				if sun > 0.48:
					for flower in 7:
						var at := bud + Vector3(rng.randf_range(-0.09, 0.09), rng.randf_range(-0.045, 0.07), rng.randf_range(-0.08, 0.08))
						_hedge_sprig(twigs, at, at + Vector3(0.012, 0.028, 0.012), rng.randf_range(0.024, 0.040), Color(0.89, 0.85, 0.68))
	var leaves := MeshInstance3D.new()
	leaves.name = "Hojas"
	leaves.add_to_group(&"adaptive_hedge_detail")
	leaves.mesh = st.commit()
	leaves.material_override = leaf_material(Color(0.66, 0.63, 0.52), 0.012)
	leaves.set_meta(&"foliage", true)
	leaves.set_meta(&"leaf_cards", true)
	leaves.add_to_group(&"adaptive_foliage")
	if has_twigs:
		var sprigs := MeshInstance3D.new()
		sprigs.mesh = twigs.commit()
		if _sprig_material == null:
			_sprig_material = StandardMaterial3D.new()
			_sprig_material.vertex_color_use_as_albedo = true
			_sprig_material.vertex_color_is_srgb = true
			_sprig_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		sprigs.material_override = _sprig_material
		sprigs.visibility_range_end = 42.0
		leaves.add_child(sprigs)
	return leaves


static var _sprig_material: StandardMaterial3D

## Dos caras cruzadas para ramillas finas y los pequeños grupos de flor del espino.
static func _hedge_sprig(st: SurfaceTool, start: Vector3, end: Vector3, width: float, color: Color) -> void:
	var axis := (end - start).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP).normalized()
	for cross_axis: Vector3 in [side, axis.cross(side)]:
		for vertex: Vector3 in [start - cross_axis * width, start + cross_axis * width, end]:
			st.set_normal(Vector3.UP)
			st.set_color(color)
			st.add_vertex(vertex)


## Penacho de palmera (paisaje MEDIO o ALTO): `fronds` hojas que salen de la cima, suben un poco
## y se arquean hacia abajo, cada una una tira doblada en V a lo largo del raquis con la textura
## `palm_frond.png`. En el espacio del penacho de siempre (`PropFactory._palm_mesh`): unidad = la
## altura de la palmera, origen en la cima.
static func palm_crown_mesh(variant: int, fronds: int = 16) -> ArrayMesh:
	var key: String = "palm|%d|%d" % [variant, fronds]
	if _cards.has(key):
		return _cards[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant * 17
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 6
	for f in fronds:
		var yaw: float = TAU * f / fronds + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-out.z, 0.0, out.x)
		var length: float = rng.randf_range(0.36, 0.48)
		var width: float = length * 0.33
		# Las de arriba, más tiesas; las de abajo, más caídas.
		var rise: float = rng.randf_range(0.25, 0.75)
		var droop: float = rng.randf_range(0.55, 1.0)
		var fold: float = width * 0.22
		var light: float = 0.55 + rise * 0.45
		var spine: Array[Vector3] = []
		for i in steps + 1:
			var t: float = float(i) / steps
			# Arco: sale hacia arriba y fuera, y la punta cae.
			spine.append(out * length * t + Vector3.UP * (rise * length * t - droop * length * t * t * 1.1))
		for i in steps:
			var a: Vector3 = spine[i]
			var b: Vector3 = spine[i + 1]
			var wa: float = width * 0.5 * (1.0 - float(i) / steps * 0.55)
			var wb: float = width * 0.5 * (1.0 - float(i + 1) / steps * 0.55)
			var va: float = 1.0 - float(i) / steps
			var vb: float = 1.0 - float(i + 1) / steps
			# Tres puntos por sección: borde, raquis (más alto: la V) y otro borde.
			var quad: Array = [
				[a - side * wa, Vector2(0.0, va)], [a + Vector3.UP * fold, Vector2(0.5, va)], [a + side * wa, Vector2(1.0, va)],
				[b - side * wb, Vector2(0.0, vb)], [b + Vector3.UP * fold, Vector2(0.5, vb)], [b + side * wb, Vector2(1.0, vb)],
			]
			for tri in [[0, 3, 1], [1, 3, 4], [1, 4, 2], [2, 4, 5]]:
				for k in tri:
					var point: Vector3 = quad[k][0]
					st.set_normal((Vector3.UP * 0.8 + out * 0.5 + (point - Vector3.UP * 0.05).normalized() * 0.3).normalized())
					st.set_color(Color(light, light, light))
					st.set_uv(quad[k][1])
					st.add_vertex(point)
	var mesh: ArrayMesh = st.commit()
	_cards[key] = mesh
	PerformanceProfile.trim_cache(_cards, 96)
	return mesh


## Espigas de un trigal (paisaje MEDIO o ALTO): `rows` son las hileras como [x de su centro,
## z, largo, alto de la masa]. Tarjetas a lo largo de cada hilera, con su pie algo hundido en la
## masa; el shader la gira hacia la cámara (wheat_cards.gdshader). Una cada ~0,35 m.
static func wheat_cards_mesh(rows: Array, seed_value: int, spacing := Vector2(0.28, 0.42), tall_range := Vector2(0.7, 0.9), sink := Vector2(0.3, 0.45), half_range := Vector2(0.3, 0.4)) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for row: Array in rows:
		var x0: float = row[0] - row[2] * 0.5 + 0.3
		var x1: float = row[0] + row[2] * 0.5 - 0.3
		var x: float = x0
		while x <= x1:
			var base := Vector3(x + rng.randf_range(-0.12, 0.12), row[3] - rng.randf_range(sink.x, sink.y), row[1] + rng.randf_range(-0.3, 0.3))
			var tall: float = rng.randf_range(tall_range.x, tall_range.y)
			var half: float = rng.randf_range(half_range.x, half_range.y)
			var cell: int = rng.randi() % 4
			var uv0 := Vector2(cell % 2, cell / 2) * 0.5
			var corners: Array = [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]]
			for index in [0, 1, 2, 0, 2, 3]:
				var c: Array = corners[index]
				st.set_custom(0, Color(base.x, base.y, base.z, half))
				st.set_uv(uv0 + Vector2(c[0] * 0.5, (1.0 - c[1]) * 0.5))
				st.set_uv2(Vector2(c[1], c[0]))
				st.set_normal(Vector3.UP)
				st.add_vertex(base + Vector3(0.0, tall * c[1], 0.0))
			x += rng.randf_range(spacing.x, spacing.y)
	return st.commit()


static func wheat_material(tint: Color, atlas: String = "wheat_atlas.png", bend: float = 0.22) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/wheat_cards.gdshader")
	mat.set_shader_parameter("noise_tex", VectorMaterials.noise())
	mat.set_shader_parameter("atlas", texture(atlas))
	mat.set_shader_parameter("wind_bend", bend)
	mat.set_shader_parameter("tint", tint)
	return mat


## Copa de pino (paisaje MEDIO o ALTO): pisos de ramillas de acículas (atlas `pine_atlas.png`)
## alrededor del tronco, del 40 % de la altura a la punta, cada vez más cortos hacia arriba, casi
## tumbados como las ramas de verdad y algo caídos en las puntas. Espacio unidad = la altura del
## árbol, con el origen al pie del tronco.
static func pine_crown_mesh(variant: int) -> ArrayMesh:
	var key: String = "pine|%d" % variant
	if _cards.has(key):
		return _cards[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + variant * 13
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var whorls: int = 9
	for w in whorls:
		var t: float = float(w) / (whorls - 1)
		var y: float = lerpf(0.4, 0.97, t) + rng.randf_range(-0.015, 0.015)
		var reach: float = lerpf(0.2, 0.035, pow(t, 0.9))
		var branches: int = 7 if t < 0.7 else 5
		var turn: float = rng.randf() * TAU
		for b in branches:
			var yaw: float = turn + TAU * b / branches + rng.randf_range(-0.25, 0.25)
			var out := Vector3(cos(yaw), 0.0, sin(yaw))
			# Dos tarjetas por rama: una cerca del tronco y otra en la punta, que cae algo.
			for part in 2:
				var along: float = reach * (0.35 + part * 0.5)
				var center: Vector3 = out * along + Vector3.UP * (y - part * reach * 0.18)
				var facing: Vector3 = (Vector3.UP * 1.6 + out * (0.5 + part * 0.5) + Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))).normalized()
				var light: float = clampf(0.35 + t * 0.45 + part * 0.2, 0.0, 1.0)
				Scenery.add_card(st, rng, center, facing, reach * rng.randf_range(0.95, 1.25), light, Vector3(0.25, 0.4, 0.25), Vector3(0.0, 0.68, 0.0))
	# Guía en la punta.
	Scenery.add_card(st, rng, Vector3(0.0, 0.99, 0.0), Vector3(1.0, 0.2, 0.0).normalized(), 0.06, 1.0, Vector3(0.25, 0.4, 0.25), Vector3(0.0, 0.68, 0.0))
	Scenery.add_card(st, rng, Vector3(0.0, 0.99, 0.0), Vector3(0.0, 0.2, 1.0).normalized(), 0.06, 1.0, Vector3(0.25, 0.4, 0.25), Vector3(0.0, 0.68, 0.0))
	var mesh: ArrayMesh = st.commit()
	_cards[key] = mesh
	PerformanceProfile.trim_cache(_cards, 96)
	return mesh


## Material de las hojas, uno por tono de especie (se comparte entre todos los árboles).
static func leaf_material(tint: Color, sway: float = 0.04, atlas: String = "leaves_atlas.png") -> ShaderMaterial:
	var key: String = "%s|%.3f|%s" % [tint.to_html(), sway, atlas]
	if not _leaf_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/leaf_cards.gdshader")
		mat.set_shader_parameter("atlas", texture(atlas))
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("sway", sway)
		_leaf_materials[key] = mat
		PerformanceProfile.trim_cache(_leaf_materials, 96)
	return _leaf_materials[key]


static func charred_leaves() -> ShaderMaterial:
	if _charred_leaves == null:
		_charred_leaves = leaf_material(Color.WHITE, 0.0).duplicate()
		_charred_leaves.set_shader_parameter("charred", 1.0)
	return _charred_leaves


static func bark_material(tint: Color = Color.WHITE) -> ShaderMaterial:
	var key: String = tint.to_html()
	if not _bark_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/bark.gdshader")
		mat.set_shader_parameter("bark", texture("bark.jpg"))
		mat.set_shader_parameter("bark_normal", texture("bark_n.jpg"))
		mat.set_shader_parameter("tint", tint)
		_bark_materials[key] = mat
		PerformanceProfile.trim_cache(_bark_materials, 48)
	return _bark_materials[key]


static func charred_bark() -> ShaderMaterial:
	if _charred_bark == null:
		_charred_bark = bark_material().duplicate()
		_charred_bark.set_shader_parameter("charred", 1.0)
	return _charred_bark


## Pone la copa a un árbol: con el paisaje en BAJO, la de siempre (`core_mesh` con su material);
## en MEDIO o ALTO, solo los ramilletes (más densos hacia dentro, para que no se vea a través).
static func add_crown(prop: Node3D, core_mesh: Mesh, core_material: Material, leaf_tint: Color, scale: Vector3, position: Vector3, cards: int = 120, spread: float = 1.0) -> void:
	var yaw: float = randf() * TAU
	if not detailed():
		var core := MeshInstance3D.new()
		core.mesh = core_mesh
		core.material_override = core_material
		core.position = position
		core.rotation.y = yaw
		core.scale = scale
		core.set_meta(&"foliage", true)
		core.add_to_group(&"adaptive_foliage")
		prop.add_child(core)
		return
	var leaves := MeshInstance3D.new()
	leaves.mesh = leaf_crown_mesh(int(yaw * 10.0) % 3, cards, spread)
	leaves.material_override = leaf_material(leaf_tint)
	leaves.scale = scale
	leaves.position = position
	leaves.rotation.y = yaw
	leaves.set_meta(&"foliage", true)
	leaves.set_meta(&"leaf_cards", true)
	leaves.add_to_group(&"adaptive_foliage")
	prop.add_child(leaves)
	# Keep a cheap canopy silhouette for distant trees and constrained devices. A distance
	# transition only changes drawing; the Destructible and its collision stay the same.
	if OS.get_name() == "Android" and GameSettings.graphics_auto:
		var fallback := MeshInstance3D.new()
		fallback.mesh = core_mesh
		fallback.material_override = core_material
		fallback.position = position
		fallback.rotation.y = yaw
		fallback.scale = scale
		fallback.set_meta(&"foliage", true)
		add_canopy_lod(prop, leaves, fallback)


static func add_canopy_lod(prop: Node3D, near_mesh: MeshInstance3D, far_mesh: MeshInstance3D) -> void:
	var distance := 115.0 if GameSettings.performance_tier == PerformanceProfile.HIGH else 80.0
	near_mesh.visibility_range_end = distance
	near_mesh.add_to_group(&"adaptive_leaf_lod_near")
	near_mesh.visible = GameSettings.performance_stage < 2
	far_mesh.visibility_range_begin = 0.0 if GameSettings.performance_stage >= 2 else distance
	far_mesh.set_meta(&"lod_distance", distance)
	far_mesh.add_to_group(&"adaptive_leaf_lod_far")
	prop.add_child(far_mesh)


## Paisaje en MEDIO o ALTO: el tronco sube hasta dentro de la copa (si no, asoma su corte
## plano entre los ramilletes) y le salen tres o cuatro ramas hacia el borde de la copa.
## `top` es la altura (m) a la que acaba el tronco y `reach` el radio de la copa.
static func add_branches(prop: Node3D, trunk: MeshInstance3D, top: float, reach: float, thickness: float) -> void:
	if not detailed():
		return
	trunk.scale = Vector3(thickness, top, thickness)
	trunk.position.y = top * 0.5
	var start: float = top * 0.62
	var count: int = 3 + randi() % 2
	var turn: float = randf() * TAU
	for i in count:
		var yaw: float = turn + TAU * i / count + randf_range(-0.4, 0.4)
		var length: float = reach * randf_range(0.5, 0.72)
		var lean: float = randf_range(0.75, 1.05)
		var branch := MeshInstance3D.new()
		branch.mesh = trunk.mesh
		branch.material_override = trunk.material_override
		# El cilindro va de -0,5 a 0,5 en Y: se gira y se lleva su base al tronco.
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean)
		var at := Vector3(0.0, start + randf_range(-0.1, 0.15) * top, 0.0)
		branch.transform = Transform3D(basis * Basis.from_scale(Vector3(thickness * 0.38, length, thickness * 0.38)), at + basis * Vector3(0.0, length * 0.5, 0.0))
		branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.add_child(branch)


## Material del tronco: corteza fotográfica en MEDIO o ALTO; si no, el procedural de siempre.
static func trunk_material(fallback: Material, tint: Color = Color.WHITE) -> Material:
	return bark_material(tint) if detailed() else fallback

static func trim_caches() -> void:
	PerformanceProfile.trim_cache(_cards, 24)
	PerformanceProfile.trim_cache(_leaf_materials, 24)
	PerformanceProfile.trim_cache(_bark_materials, 12)
