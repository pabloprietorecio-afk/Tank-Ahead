class_name BuildingDamage
## Los edificios se rompen por donde les dan (Destructible.take_hit, si el edificio lleva la marca
## de `mark`):
## - cada impacto abre un boquete en el muro o el tejado, con el borde de ladrillo o piedra rota
##   y el tizne de la explosión (damage.gdshaderinc; hasta 6 por pieza, los más viejos se cierran);
## - las ventanas de cerca revientan (se quedan en un hueco negro), con lluvia de cristales;
## - las contraventanas de cerca salen volando y caen al suelo;
## - cuando le queda menos de la mitad de aguante, por dentro empieza a arder y echar humo;
## - y al caer no desaparece entero: el tejado y lo alto de los muros se vienen abajo, pero quedan
##   en pie los muros del lado contrario al de los impactos, más bajos cuanto más cerca de ellos
##   (`ruin_shell`), con los huecos de las ventanas tiznados, entre los escombros.

const MAX_WOUNDS: int = 6
const SURFACE_BOX := "res://shaders/surface_box.gdshader"
const TEXTURED_FILL := "res://shaders/textured_fill.gdshader"


## Marca `prop` como edificio: su planta (`size`, centrada, desde el suelo) y el material de sus
## muros, para los boquetes y para sus ruinas.
static func mark(prop: Destructible, size: Vector3, wall_color: Color, wall_pattern: int) -> void:
	prop.set_meta(&"building", {"size": size, "color": wall_color, "pattern": wall_pattern})


static func is_building(prop: Node) -> bool:
	return prop.has_meta(&"building")


## Un impacto de `amount` de daño en `point` (mundo).
static func wound(prop: Destructible, point: Vector3, amount: float) -> void:
	var info: Dictionary = prop.get_meta(&"building")
	var size: Vector3 = info["size"]
	var local: Vector3 = prop.to_local(point)
	var normal := Vector3.UP
	if local.y < size.y:
		# En un muro: el punto se lleva a la cara más cercana (los disparos dan algo dentro).
		var fx: float = absf(local.x) / maxf(size.x * 0.5, 0.1)
		var fz: float = absf(local.z) / maxf(size.z * 0.5, 0.1)
		if fx > fz:
			local.x = signf(local.x) * size.x * 0.5
			normal = Vector3(signf(local.x), 0.0, 0.0)
		else:
			local.z = signf(local.z) * size.z * 0.5
			normal = Vector3(0.0, 0.0, signf(local.z))
		local.y = clampf(local.y, 0.3, size.y - 0.2)
	var at: Vector3 = prop.to_global(local)
	var world_normal: Vector3 = (prop.global_basis * normal).normalized()
	var radius: float = clampf(0.55 + amount * 0.025, 0.7, 1.7)
	var reach: float = radius * 2.0
	var glass: bool = false
	for child in prop.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or not mesh.visible:
			continue
		var mat := mesh.material_override as ShaderMaterial
		if mat == null or mat.shader == null:
			continue
		var path: String = mat.shader.resource_path
		if path != SURFACE_BOX and path != TEXTURED_FILL:
			continue
		if not (mesh.global_transform * mesh.get_aabb()).grow(reach).has_point(at):
			continue
		var r: float = radius
		if mesh.has_meta(&"window"):
			# La ventana entera revienta si el impacto le cae cerca.
			if mesh.global_position.distance_to(at) > radius * 1.6:
				continue
			r = 2.0
			glass = true
		if not mesh.has_meta(&"own_material"):
			# Los materiales de los tejados se comparten entre casas: este ya es solo suyo.
			mat = mat.duplicate()
			mesh.material_override = mat
			mesh.set_meta(&"own_material", true)
		var spot: Vector3 = mesh.to_local(at) * mesh.scale
		var list: PackedVector4Array = mesh.get_meta(&"wounds", PackedVector4Array())
		list.append(Vector4(spot.x, spot.y, spot.z, r))
		if list.size() > MAX_WOUNDS:
			list.remove_at(0)
		mesh.set_meta(&"wounds", list)
		mat.set_shader_parameter("damage", list)
		mat.set_shader_parameter("damage_count", list.size())
	var fx := Fx.on(prop)
	if glass:
		fx.chips(at + world_normal * 0.3, world_normal, Color(0.62, 0.7, 0.74), 0.7)
	# Cascotes del muro que salen despedidos hacia fuera.
	fx.chips(at + world_normal * 0.2, (world_normal + Vector3.UP * 0.4).normalized(), info["color"], clampf(radius, 0.8, 1.4))
	for child in prop.get_children():
		if child is Node3D and child.has_meta(&"shutter") and not child.has_meta(&"loose"):
			if (child as Node3D).global_position.distance_to(at) < reach + 0.6:
				_blow_off(child, at, world_normal)
	# Muy tocado: arde por dentro, con humo saliendo por el boquete.
	if prop.burns > 0.0 and prop.health < prop.max_health * 0.55 and not prop.has_meta(&"smoking"):
		prop.set_meta(&"smoking", true)
		var blaze := Blaze.new()
		blaze.extent = Vector3(minf(size.x, size.z) * 0.22, 0.4, minf(size.x, size.z) * 0.22)
		blaze.power = clampf(size.y * 0.22, 0.6, 1.1)
		blaze.smoke = 0.9
		var inside: Vector3 = local - normal * 1.2
		inside.y = clampf(local.y, 0.8, size.y * 0.6)
		blaze.position = inside
		prop.add_child(blaze)


## Una contraventana sale despedida y cae al suelo, unos metros más allá del muro.
static func _blow_off(node: Node3D, from: Vector3, normal: Vector3) -> void:
	node.set_meta(&"loose", true)
	var away: Vector3 = node.global_position - from
	away.y = 0.0
	away = (away.normalized() * 0.5 + normal).normalized() if away.length_squared() > 0.01 else normal
	var land: Vector3 = node.global_position + away * randf_range(1.6, 4.0)
	land.y = 0.06
	var peak: Vector3 = (node.global_position + land) * 0.5 + Vector3.UP * randf_range(0.6, 1.4)
	var spin := Vector3(PI * 0.5 * (1.0 if randf() < 0.5 else -1.0), node.rotation.y + randf_range(-1.5, 1.5), randf_range(-0.3, 0.3))
	var tween := node.create_tween()
	tween.tween_property(node, "global_position", peak, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "global_position", land, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(node, "rotation", spin, 0.6)


## Lo que queda en pie de un edificio derrumbado: muros de alturas melladas (más altos cuanto más
## lejos de `hit`, el punto de la planta por donde le han dado), con los huecos de las ventanas
## negros de humo, vigas carbonizadas caídas hacia dentro y cascotes, más fuera por donde reventó.
## Solo decorado: va dentro de los restos (Remains), que no estorban ni paran disparos.
static func ruin_shell(prop: Destructible, hit: Vector2) -> Node3D:
	var info: Dictionary = prop.get_meta(&"building")
	var size: Vector3 = info["size"]
	var wall_color: Color = info["color"]
	var pattern: int = info["pattern"]
	var root := Node3D.new()
	root.name = "Ruina"
	var thick: float = 0.45
	var diagonal: float = Vector2(size.x, size.z).length()
	var soot: Color = Fx.CHARRED * 1.5
	var bits: Array = []
	for wall in 4:
		var along_x: bool = wall < 2
		var side: float = -1.0 if wall % 2 == 0 else 1.0
		var length: float = size.x if along_x else size.z - thick * 2.0
		var pieces: int = maxi(roundi(length / 1.8), 2)
		var piece: float = length / pieces
		for i in pieces:
			var offset: float = -length * 0.5 + piece * (i + 0.5)
			var at: Vector2 = Vector2(offset, side * (size.z - thick) * 0.5) if along_x else Vector2(side * (size.x - thick) * 0.5, offset)
			var tall: float = size.y * clampf(-0.05 + 1.25 * at.distance_to(hit) / diagonal + randf_range(-0.12, 0.12), 0.06, 0.92)
			if tall < 0.35:
				continue
			var block := VectorMaterials.make_box(Vector3(piece, tall, thick) if along_x else Vector3(thick, tall, piece), wall_color.darkened(randf_range(0.05, 0.3)), pattern, 1.3)
			block.position = Vector3(at.x, tall * 0.5, at.y)
			root.add_child(block)
			if tall > size.y * 0.55 and i % 2 == 1:
				# Hueco de ventana, negro de humo, con el tiznón que dejó la llama al salir.
				bits.append([Transform3D(Basis.from_scale(Vector3(0.9, 1.0, thick + 0.08) if along_x else Vector3(thick + 0.08, 1.0, 0.9)), Vector3(at.x, size.y * 0.5, at.y)), soot])
				bits.append([Transform3D(Basis.from_scale(Vector3(1.1, 0.5, thick + 0.04) if along_x else Vector3(thick + 0.04, 0.5, 1.1)), Vector3(at.x, minf(size.y * 0.5 + 0.78, tall - 0.26), at.y)), wall_color.darkened(0.72).srgb_to_linear()])
	var back: Vector2 = -hit.normalized() if hit.length_squared() > 0.01 else Vector2(1.0, 0.0)
	for i in 5:
		var length: float = minf(size.x, size.z) * randf_range(0.5, 0.9)
		var lean := Basis.from_euler(Vector3(randf_range(0.35, 0.8), randf() * TAU, randf_range(-0.2, 0.2)))
		bits.append([Transform3D(lean * Basis.from_scale(Vector3(0.2, 0.2, length)), Vector3(back.x * randf_range(0.0, 0.3) * size.x, randf_range(0.3, 0.6) * size.y * 0.5, back.y * randf_range(0.0, 0.3) * size.z)), Fx.CHARRED * randf_range(1.5, 3.0)])
	for i in 14:
		var chunk_size := Vector3(randf_range(0.4, 1.0), randf_range(0.25, 0.6), randf_range(0.4, 0.9))
		var where: Vector2 = Vector2(randf_range(-0.4, 0.4) * size.x, randf_range(-0.4, 0.4) * size.z) if i < 6 else hit * 1.1 + Vector2(randf_range(-2.4, 2.4), randf_range(-2.4, 2.4))
		var tumbled := Basis.from_euler(Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4)))
		bits.append([Transform3D(tumbled * Basis.from_scale(chunk_size), Vector3(where.x, chunk_size.y * 0.35, where.y)), (PropFactory.BRICK if i % 3 == 0 else wall_color).darkened(randf_range(0.2, 0.5)).srgb_to_linear()])
	root.add_child(Remains.pile(bits))
	return root
