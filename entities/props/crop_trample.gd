class_name CropTrample
extends Node
## Hace que un cultivo (trigal, girasoles) se aplaste al paso de los tanques y se quede aplastado.
##
## Lleva un mapa de lo pisado (una imagen de un byte por cada medio metro del campo). Cada décima
## de segundo estampa en él la huella de los tanques que hay dentro; el material del cultivo
## (`textured_fill.gdshader`) lee el mapa, baja las hileras donde está pisado y les cambia el color.
## El cambio se hace debajo del casco, así que no se ve el momento en que se tumban.
## Las explosiones (`blast_at`) tumban un círculo de borde irregular y las grandes queman el centro.

## Lado de cada celda del mapa (m).
const CELL: float = 0.5
## Cada cuánto se mira dónde están los tanques (s).
const STEP: float = 0.1
## Lo que tiene que moverse un tanque para volver a estampar su huella (m).
const MOVED: float = 0.3

## Tamaño del campo (m), centrado en el nodo padre.
var size: Vector2

var _field: Node3D
var _cells: Vector2i
var _data: PackedByteArray
var _image: Image
var _texture: ImageTexture
## Lo quemado por explosiones (otra imagen igual; solo se crea si algo estalla en el campo).
var _scorch_data: PackedByteArray
var _scorch_image: Image
var _scorch_texture: ImageTexture
var _materials: Array[ShaderMaterial] = []
var _due: float = 0.0
## Última posición estampada de cada tanque (por id de instancia), en el plano del campo.
var _last: Dictionary = {}


## Cuelga del campo `field` (de tamaño `field_size`, centrado en él, con `rows` hileras a lo largo
## de Z de `row_width` m de ancho) y conecta sus materiales: cada elemento de `looks` es
## [material, altura a la que queda aplastado (fracción), color].
static func attach(field: Node3D, field_size: Vector2, rows: int, row_width: float, looks: Array) -> CropTrample:
	var trample := CropTrample.new()
	trample.name = "Pisadas"
	trample.size = field_size
	trample._field = field
	trample._cells = Vector2i(maxi(ceili(field_size.x / CELL), 1), maxi(ceili(field_size.y / CELL), 1))
	trample._data.resize(trample._cells.x * trample._cells.y)
	trample._image = Image.create_from_data(trample._cells.x, trample._cells.y, false, Image.FORMAT_R8, trample._data)
	trample._texture = ImageTexture.create_from_image(trample._image)
	for look: Array in looks:
		var material: ShaderMaterial = look[0]
		material.set_shader_parameter("trample", trample._texture)
		material.set_shader_parameter("trample_size", field_size)
		material.set_shader_parameter("trample_height", look[1])
		material.set_shader_parameter("trample_color", look[2])
		material.set_shader_parameter("trample_rows", float(rows))
		material.set_shader_parameter("trample_spread", field_size.y / rows / row_width * 1.03)
		trample._materials.append(material)
	field.add_child(trample)
	return trample


func reset() -> void:
	_last.clear()
	_due = 0.0
	_data.fill(0)
	_image.set_data(_cells.x, _cells.y, false, Image.FORMAT_R8, _data)
	_texture.update(_image)
	if _scorch_image != null:
		_scorch_data.fill(0)
		_scorch_image.set_data(_cells.x, _cells.y, false, Image.FORMAT_R8, _scorch_data)
		_scorch_texture.update(_scorch_image)


func _physics_process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = STEP
	var changed: bool = false
	for node: Node in get_tree().get_nodes_in_group(&"tanks"):
		var tank := node as Tank
		if tank == null:
			continue
		var local: Vector3 = _field.to_local(tank.global_position)
		var reach: float = tank.footprint.length() * 0.5
		if absf(local.x) > size.x * 0.5 + reach or absf(local.z) > size.y * 0.5 + reach or absf(local.y) > 3.0:
			continue
		var at := Vector2(local.x, local.z)
		var id: int = tank.get_instance_id()
		if _last.has(id) and (_last[id] as Vector2).distance_to(at) < MOVED:
			continue
		_last[id] = at
		var ahead: Vector3 = _field.global_basis.inverse() * -tank.global_basis.z
		changed = stamp(at, Vector2(ahead.x, ahead.z), tank.footprint * 0.5) or changed
	if changed:
		_image.set_data(_cells.x, _cells.y, false, Image.FORMAT_R8, _data)
		_texture.update(_image)


## Aplasta el rectángulo centrado en `center` (plano del campo, m), orientado según `forward`, de
## medio ancho `half.x` y medio largo `half.y`. Devuelve si ha cambiado algo.
func stamp(center: Vector2, forward: Vector2, half: Vector2) -> bool:
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	var side := Vector2(-forward.y, forward.x)
	var reach: float = half.length()
	var from := Vector2i(((center - Vector2(reach, reach) + size * 0.5) / CELL).floor()).clamp(Vector2i.ZERO, _cells - Vector2i.ONE)
	var to := Vector2i(((center + Vector2(reach, reach) + size * 0.5) / CELL).floor()).clamp(Vector2i.ZERO, _cells - Vector2i.ONE)
	if center.x + reach < -size.x * 0.5 or center.x - reach > size.x * 0.5 or center.y + reach < -size.y * 0.5 or center.y - reach > size.y * 0.5:
		return false
	var changed: bool = false
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var index: int = y * _cells.x + x
			if _data[index] == 255:
				continue
			var offset: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL - size * 0.5 - center
			if absf(offset.dot(side)) <= half.x and absf(offset.dot(forward)) <= half.y:
				_data[index] = 255
				changed = true
	return changed


## Cuánto está aplastado el punto `at` del campo (plano del campo, m): 0 en pie, 1 tumbado.
func crushed_at(at: Vector2) -> float:
	var cell := Vector2i(((at + size * 0.5) / CELL).floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= _cells.x or cell.y >= _cells.y:
		return 0.0
	return _data[cell.y * _cells.x + cell.x] / 255.0


## Parte del campo aplastada (0..1).
func crushed_share() -> float:
	return _data.count(255) / float(maxi(_data.size(), 1))


## Una explosión en `point` (global) tumba el cultivo de todos los campos en un círculo de radio
## `radius` (de borde irregular) y, si `burn`, deja quemado el centro.
static func blast_at(tree: SceneTree, point: Vector3, radius: float, burn: bool) -> void:
	for node: Node in tree.get_nodes_in_group(&"crop_fields"):
		var trample := node.get_node_or_null(^"Pisadas") as CropTrample
		if trample != null:
			trample.blast(trample._field.to_local(point), radius, burn)


func blast(local: Vector3, radius: float, burn: bool) -> void:
	var center := Vector2(local.x, local.z)
	if absf(local.y) > radius + 3.0 or absf(center.x) > size.x * 0.5 + radius or absf(center.y) > size.y * 0.5 + radius:
		return
	if burn and _scorch_image == null:
		_scorch_data.resize(_cells.x * _cells.y)
		_scorch_image = Image.create_from_data(_cells.x, _cells.y, false, Image.FORMAT_R8, _scorch_data)
		_scorch_texture = ImageTexture.create_from_image(_scorch_image)
		for material in _materials:
			material.set_shader_parameter("scorch", _scorch_texture)
	# Borde comido: el radio cambia con el ángulo (cinco lóbulos al azar).
	var lobes: Array[float] = []
	for i in 5:
		lobes.append(randf_range(0.75, 1.2))
	var turn: float = randf() * TAU
	var from := Vector2i(((center - Vector2.ONE * radius * 1.25 + size * 0.5) / CELL).floor()).clamp(Vector2i.ZERO, _cells - Vector2i.ONE)
	var to := Vector2i(((center + Vector2.ONE * radius * 1.25 + size * 0.5) / CELL).floor()).clamp(Vector2i.ZERO, _cells - Vector2i.ONE)
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var offset: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL - size * 0.5 - center
			var angle: float = fposmod(offset.angle() + turn, TAU) / TAU * 5.0
			var k: int = int(angle)
			var reach: float = radius * lerpf(lobes[k % 5], lobes[(k + 1) % 5], angle - k)
			var d: float = offset.length() / maxf(reach, 0.01)
			if d > 1.0:
				continue
			var index: int = y * _cells.x + x
			_data[index] = 255
			if burn:
				var black: int = int(clampf((1.0 - d) * 2.2, 0.0, 1.0) * 255.0)
				_scorch_data[index] = maxi(_scorch_data[index], black)
	_image.set_data(_cells.x, _cells.y, false, Image.FORMAT_R8, _data)
	_texture.update(_image)
	if burn:
		_scorch_image.set_data(_cells.x, _cells.y, false, Image.FORMAT_R8, _scorch_data)
		_scorch_texture.update(_scorch_image)
