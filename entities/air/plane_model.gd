class_name PlaneModel
extends RefCounted
## Modelos 3D de los aviones de la época, hechos por código con sus medidas reales: fuselaje de
## secciones redondeadas (motor en línea, radial o de bombardero con el morro acristalado), alas
## con perfil alar y su planta (trapezoidal, elíptica como la del Spitfire, de gaviota invertida
## como la del Stuka), cola, cabina de cristal con el piloto dentro, radiadores, góndolas de los
## bimotores y cuatrimotores, torretas, el tren fijo del Stuka y los cañones del Hurricane IID. La
## hélice girando es un disco borroso, como se ve de verdad.
##
## La pintura (shaders/plane_paint.gdshader) va por bando, frente y modelo: camuflaje de la época,
## escarapelas, estrellas y cruces, bandas de teatro de operaciones, franjas de invasión de
## Normandía, líneas de paneles, desconchones, hollín de los escapes y suciedad.
##
## Los ejes: el morro mira a -Z, +X es el ala derecha y +Y arriba; el origen, el centro del
## fuselaje. Las mallas se hacen una vez por modelo y los materiales una vez por modelo, frente
## y bando.

## Partes (UV.x de cada vértice), para la pintura.
enum Part { FUSELAGE, WING, TAILPLANE, FIN, ENGINE_FACE, SPINNER, NACELLE, POD, INTAKE, PILOT, DARK_METAL }

## Naciones (marcas) y esquemas de pintura.
enum Nation { RAF, USA, GERMANY, USSR }
enum Scheme { RAF_DESERT, RAF_EUROPE, US_OLIVE, US_METAL, LW_FIGHTER, LW_DESERT, LW_BOMBER, VVS }

## Medidas reales (m) y forma de cada modelo. Las que no se dan salen de DEFAULT.
## profile: inline (motor en línea, morro afilado), radial (capó redondo) o bomber.
## wing_z: dónde cae el cuarto de cuerda de la raíz del ala, en fracción del largo desde el morro.
## wing_y: altura de la raíz del ala en fracción de la media altura del fuselaje (-1 abajo).
const DEFAULT: Dictionary = {
	"span": 11.0, "length": 9.5, "nation": Nation.RAF, "profile": "inline", "engines": 1, "blades": 3,
	"fus_w": 0.52, "fus_h": 0.72, "wing_z": 0.36, "wing_y": -0.55, "root_chord": 2.5, "taper": 0.45,
	"planform": "tapered", "dihedral": 6.0, "wing_t": 0.15, "sweep": 0.0,
	"tail_span": 0.35, "tail_chord": 0.42, "fin_h": 1.5, "fin_chord": 1.5, "fin": "single",
	"canopy": "bubble", "canopy_z": 0.42, "canopy_len": 1.7, "canopy_h": 0.5,
	"radiator": "", "prop_r": 1.6, "nacelles": [], "nacelle_r": 0.6, "glass_nose": 0.0,
	"turrets": [], "gear": "", "pods": "",
}
const SPECS: Dictionary = {
	"P-51 MUSTANG": {"nation": Nation.USA, "span": 11.28, "length": 9.83, "blades": 4, "fus_w": 0.46, "fus_h": 0.78, "wing_z": 0.39, "root_chord": 2.65, "taper": 0.42, "wing_t": 0.15, "radiator": "belly_aft", "prop_r": 1.7, "canopy_z": 0.43, "canopy_len": 1.9, "canopy_h": 0.56, "fin_h": 1.55, "fin_chord": 1.6},
	"P-47 THUNDERBOLT": {"nation": Nation.USA, "span": 12.42, "length": 11.0, "profile": "radial", "blades": 4, "fus_w": 0.72, "fus_h": 0.92, "wing_z": 0.36, "root_chord": 2.9, "taper": 0.5, "planform": "semi_elliptic", "prop_r": 2.0, "canopy_z": 0.4, "canopy_len": 1.9, "canopy_h": 0.55, "fin_h": 1.7, "fin_chord": 1.9},
	"HAWKER TYPHOON": {"span": 12.67, "length": 9.73, "blades": 4, "fus_w": 0.56, "fus_h": 0.82, "wing_z": 0.37, "root_chord": 2.9, "taper": 0.55, "wing_t": 0.19, "dihedral": 5.5, "radiator": "chin_big", "prop_r": 2.1, "canopy_z": 0.4, "canopy_len": 1.6, "canopy_h": 0.52, "fin_h": 1.6, "fin_chord": 1.6},
	"B-26 MARAUDER": {"nation": Nation.USA, "span": 21.65, "length": 17.8, "profile": "bomber", "engines": 2, "blades": 4, "fus_w": 1.05, "fus_h": 1.2, "wing_z": 0.37, "wing_y": 0.25, "root_chord": 3.8, "taper": 0.45, "wing_t": 0.17, "dihedral": 2.0, "tail_span": 0.4, "tail_chord": 0.6, "fin_h": 4.2, "fin_chord": 3.4, "canopy": "framed", "canopy_z": 0.2, "canopy_len": 2.3, "canopy_h": 0.6, "nacelles": [0.29], "nacelle_r": 0.82, "prop_r": 2.05, "glass_nose": 0.05, "turrets": ["top_aft", "tail"]},
	"B-17": {"nation": Nation.USA, "span": 31.6, "length": 22.66, "profile": "bomber", "engines": 4, "fus_w": 1.15, "fus_h": 1.45, "wing_z": 0.37, "wing_y": -0.25, "root_chord": 5.9, "taper": 0.42, "wing_t": 0.18, "dihedral": 4.5, "tail_span": 0.42, "tail_chord": 0.62, "fin_h": 4.9, "fin_chord": 7.0, "canopy": "framed", "canopy_z": 0.2, "canopy_len": 2.5, "canopy_h": 0.62, "nacelles": [0.22, 0.47], "nacelle_r": 0.75, "prop_r": 1.75, "glass_nose": 0.05, "turrets": ["top", "ball", "tail"]},
	"BF 109": {"nation": Nation.GERMANY, "span": 9.92, "length": 8.95, "fus_w": 0.44, "fus_h": 0.74, "wing_z": 0.37, "root_chord": 2.15, "taper": 0.52, "wing_t": 0.14, "radiator": "wings", "prop_r": 1.5, "canopy": "framed", "canopy_z": 0.43, "canopy_len": 1.55, "canopy_h": 0.46, "fin_h": 1.35, "fin_chord": 1.25},
	"FW 190": {"nation": Nation.GERMANY, "span": 10.51, "length": 8.95, "profile": "radial", "fus_w": 0.6, "fus_h": 0.78, "wing_z": 0.35, "root_chord": 2.5, "taper": 0.45, "wing_t": 0.15, "prop_r": 1.65, "canopy_z": 0.42, "canopy_len": 1.75, "canopy_h": 0.5, "fin_h": 1.4, "fin_chord": 1.4},
	"FW 190 F": {"nation": Nation.GERMANY, "span": 10.51, "length": 8.95, "profile": "radial", "fus_w": 0.6, "fus_h": 0.78, "wing_z": 0.35, "root_chord": 2.5, "taper": 0.45, "wing_t": 0.15, "prop_r": 1.65, "canopy_z": 0.42, "canopy_len": 1.75, "canopy_h": 0.5, "fin_h": 1.4, "fin_chord": 1.4, "pods": "bomb"},
	"JU 88": {"nation": Nation.GERMANY, "span": 20.08, "length": 14.36, "profile": "bomber", "engines": 2, "fus_w": 0.88, "fus_h": 1.1, "wing_z": 0.4, "wing_y": -0.35, "root_chord": 3.9, "taper": 0.45, "wing_t": 0.16, "dihedral": 5.0, "tail_span": 0.4, "tail_chord": 0.55, "fin_h": 3.0, "fin_chord": 2.9, "canopy": "framed", "canopy_z": 0.14, "canopy_len": 3.0, "canopy_h": 0.72, "nacelles": [0.25], "nacelle_r": 0.78, "prop_r": 1.75, "glass_nose": 0.06},
	"HURRICANE": {"span": 12.19, "length": 9.84, "fus_w": 0.55, "fus_h": 0.88, "wing_z": 0.38, "root_chord": 2.75, "taper": 0.5, "wing_t": 0.19, "dihedral": 4.0, "radiator": "belly", "prop_r": 1.68, "canopy": "framed", "canopy_z": 0.43, "canopy_len": 1.6, "canopy_h": 0.5, "fin_h": 1.6, "fin_chord": 1.7},
	"HURRICANE IID": {"span": 12.19, "length": 9.84, "fus_w": 0.55, "fus_h": 0.88, "wing_z": 0.38, "root_chord": 2.75, "taper": 0.5, "wing_t": 0.19, "dihedral": 4.0, "radiator": "belly", "prop_r": 1.68, "canopy": "framed", "canopy_z": 0.43, "canopy_len": 1.6, "canopy_h": 0.5, "fin_h": 1.6, "fin_chord": 1.7, "pods": "cannon"},
	"SPITFIRE": {"span": 11.23, "length": 9.12, "fus_w": 0.45, "fus_h": 0.75, "wing_z": 0.37, "root_chord": 2.55, "planform": "elliptic", "wing_t": 0.13, "radiator": "wings", "prop_r": 1.65, "canopy_z": 0.44, "canopy_len": 1.55, "canopy_h": 0.47, "fin_h": 1.4, "fin_chord": 1.3},
	"P-40 KITTYHAWK": {"span": 11.38, "length": 10.16, "fus_w": 0.5, "fus_h": 0.8, "wing_z": 0.37, "root_chord": 2.6, "taper": 0.48, "wing_t": 0.15, "radiator": "chin_big", "prop_r": 1.7, "canopy": "framed", "canopy_z": 0.43, "canopy_len": 1.6, "canopy_h": 0.48, "fin_h": 1.6, "fin_chord": 1.6},
	"BLENHEIM": {"span": 17.17, "length": 12.98, "profile": "bomber", "engines": 2, "fus_w": 0.75, "fus_h": 0.9, "wing_z": 0.33, "wing_y": 0.0, "root_chord": 3.3, "taper": 0.42, "wing_t": 0.16, "dihedral": 6.5, "tail_span": 0.36, "tail_chord": 0.55, "fin_h": 2.3, "fin_chord": 2.2, "canopy": "none", "nacelles": [0.25], "nacelle_r": 0.72, "prop_r": 1.6, "glass_nose": 0.09, "turrets": ["top_mid"]},
	"JU 87 STUKA": {"nation": Nation.GERMANY, "span": 13.8, "length": 11.0, "fus_w": 0.52, "fus_h": 0.82, "wing_z": 0.33, "root_chord": 2.9, "taper": 0.45, "wing_t": 0.16, "planform": "gull_inverted", "radiator": "chin", "prop_r": 1.7, "canopy": "long", "canopy_z": 0.42, "canopy_len": 3.2, "canopy_h": 0.6, "fin_h": 1.9, "fin_chord": 1.9, "gear": "spats", "pods": "bomb"},
	"HE 111": {"nation": Nation.GERMANY, "span": 22.6, "length": 16.4, "profile": "bomber", "engines": 2, "fus_w": 0.95, "fus_h": 1.15, "wing_z": 0.33, "wing_y": -0.4, "root_chord": 4.6, "planform": "semi_elliptic", "taper": 0.4, "wing_t": 0.17, "dihedral": 4.0, "tail_span": 0.4, "tail_chord": 0.55, "fin_h": 2.9, "fin_chord": 3.0, "canopy": "none", "nacelles": [0.25], "nacelle_r": 0.8, "prop_r": 1.75, "glass_nose": 0.12, "turrets": ["top_aft", "gondola"]},
	"IL-2 SHTURMOVIK": {"nation": Nation.USSR, "span": 14.6, "length": 11.6, "fus_w": 0.6, "fus_h": 0.88, "wing_z": 0.37, "root_chord": 3.1, "taper": 0.45, "wing_t": 0.16, "sweep": 13.0, "radiator": "belly", "prop_r": 1.8, "canopy": "long", "canopy_z": 0.42, "canopy_len": 2.6, "canopy_h": 0.62, "fin_h": 1.8, "fin_chord": 1.8},
	"YAK-9": {"nation": Nation.USSR, "span": 9.74, "length": 8.55, "fus_w": 0.45, "fus_h": 0.75, "wing_z": 0.39, "root_chord": 2.35, "taper": 0.5, "wing_t": 0.14, "radiator": "belly", "prop_r": 1.5, "canopy_z": 0.45, "canopy_len": 1.55, "canopy_h": 0.47, "fin_h": 1.35, "fin_chord": 1.3},
	"LA-5": {"nation": Nation.USSR, "span": 9.8, "length": 8.67, "profile": "radial", "fus_w": 0.62, "fus_h": 0.8, "wing_z": 0.38, "root_chord": 2.45, "taper": 0.5, "wing_t": 0.15, "prop_r": 1.55, "canopy": "framed", "canopy_z": 0.45, "canopy_len": 1.6, "canopy_h": 0.47, "fin_h": 1.4, "fin_chord": 1.3},
	"PE-2": {"nation": Nation.USSR, "span": 17.16, "length": 12.66, "profile": "bomber", "engines": 2, "fus_w": 0.72, "fus_h": 0.88, "wing_z": 0.36, "wing_y": -0.3, "root_chord": 3.3, "taper": 0.42, "wing_t": 0.15, "dihedral": 6.0, "tail_span": 0.36, "tail_chord": 0.55, "fin": "twin", "fin_h": 2.2, "fin_chord": 1.6, "canopy": "long", "canopy_z": 0.3, "canopy_len": 3.4, "canopy_h": 0.6, "nacelles": [0.25], "nacelle_r": 0.65, "prop_r": 1.5, "glass_nose": 0.07},
}

## Colores de pintura por esquema: lomo, segundo color del camuflaje y panza.
const COLORS: Dictionary = {
	Scheme.RAF_DESERT: [Color(0.66, 0.55, 0.38), Color(0.38, 0.28, 0.18), Color(0.45, 0.58, 0.74)],
	Scheme.RAF_EUROPE: [Color(0.4, 0.42, 0.42), Color(0.22, 0.26, 0.19), Color(0.6, 0.62, 0.62)],
	Scheme.US_OLIVE: [Color(0.3, 0.29, 0.2), Color(0.27, 0.27, 0.19), Color(0.5, 0.51, 0.51)],
	Scheme.US_METAL: [Color(0.74, 0.75, 0.77), Color(0.66, 0.67, 0.7), Color(0.72, 0.73, 0.75)],
	Scheme.LW_FIGHTER: [Color(0.22, 0.24, 0.25), Color(0.33, 0.33, 0.37), Color(0.6, 0.66, 0.7)],
	Scheme.LW_DESERT: [Color(0.73, 0.6, 0.42), Color(0.44, 0.44, 0.3), Color(0.5, 0.64, 0.74)],
	Scheme.LW_BOMBER: [Color(0.17, 0.2, 0.16), Color(0.25, 0.29, 0.2), Color(0.56, 0.66, 0.74)],
	Scheme.VVS: [Color(0.3, 0.35, 0.21), Color(0.11, 0.11, 0.1), Color(0.57, 0.66, 0.73)],
}
## Cómo se reparte el camuflaje: 0 liso, 1 manchas, 2 astillas (la «Splitter» alemana).
const PATTERN: Dictionary = {
	Scheme.RAF_DESERT: 1, Scheme.RAF_EUROPE: 1, Scheme.US_OLIVE: 0, Scheme.US_METAL: 0,
	Scheme.LW_FIGHTER: 2, Scheme.LW_DESERT: 0, Scheme.LW_BOMBER: 2, Scheme.VVS: 1,
}

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


## Avión listo para colgar de un nodo: devuelve [cuerpo (Node3D), hélices (Array[Node3D])].
static func create(model_name: String, battle_front: int, faction: int) -> Array:
	var spec: Dictionary = spec_of(model_name)
	if not _meshes.has(model_name):
		_meshes[model_name] = _build(spec)
	var built: Dictionary = _meshes[model_name]
	var key: String = "%s|%d|%d" % [model_name, battle_front, faction]
	if not _materials.has(key):
		_materials[key] = _make_materials(model_name, spec, battle_front)
	var mats: Dictionary = _materials[key]
	var root := Node3D.new()
	root.name = "Model"
	var body := MeshInstance3D.new()
	body.mesh = built["paint"]
	body.material_override = mats["paint"]
	root.add_child(body)
	var glass := MeshInstance3D.new()
	glass.mesh = built["glass"]
	glass.material_override = mats["glass"]
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	var props: Array[Node3D] = []
	for prop: Dictionary in built["props"]:
		var hub := Node3D.new()
		hub.position = prop["at"]
		root.add_child(hub)
		var disc := MeshInstance3D.new()
		disc.mesh = built["disc"]
		disc.scale = Vector3.ONE * float(prop["r"])
		disc.material_override = mats["disc"]
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub.add_child(disc)
		props.append(hub)
	return [root, props]


static func spec_of(model_name: String) -> Dictionary:
	var spec: Dictionary = DEFAULT.duplicate(true)
	spec.merge(SPECS.get(model_name, {}), true)
	return spec


## Esquema de pintura de un modelo en un frente (lo que llevaban de verdad en esa campaña).
static func scheme_of(model_name: String, spec: Dictionary, battle_front: int) -> int:
	match int(spec["nation"]):
		Nation.RAF:
			return Scheme.RAF_DESERT if battle_front == Fronts.Id.AFRICA else Scheme.RAF_EUROPE
		Nation.USA:
			# En 1944 los Mustang y las Fortalezas llegaban ya sin pintar, en metal.
			return Scheme.US_METAL if model_name in ["P-51 MUSTANG", "B-17"] else Scheme.US_OLIVE
		Nation.GERMANY:
			if battle_front == Fronts.Id.AFRICA:
				return Scheme.LW_DESERT
			return Scheme.LW_FIGHTER if spec["engines"] == 1 and model_name != "JU 87 STUKA" else Scheme.LW_BOMBER
	return Scheme.VVS


# ---------------------------------------------------------------------------------------------
# Geometría

## Ayudante para coser mallas con índices.
class Mesher:
	var st := SurfaceTool.new()
	var count: int = 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func vertex(at: Vector3, part: int, v: float = 0.0) -> int:
		st.set_uv(Vector2(part, v))
		st.add_vertex(at)
		count += 1
		return count - 1

	## (Godot toma como cara delantera la que se ve en el sentido de las agujas del reloj: aquí
	## se piensa al revés y se invierte al guardar.)
	func tri(a: int, b: int, c: int) -> void:
		st.add_index(a)
		st.add_index(c)
		st.add_index(b)

	## Une anillos consecutivos (mismo número de puntos, cerrados) y los orienta hacia fuera.
	## `cap_part` es la parte de la tapa del principio (la del final es de la misma parte).
	func loft(rings: Array, part: int, vs: Array = [], cap_start: bool = false, cap_end: bool = false, cap_part: int = -1) -> void:
		var n: int = (rings[0] as PackedVector3Array).size()
		var first: int = count
		for r in rings.size():
			var ring: PackedVector3Array = rings[r]
			for k in n:
				vertex(ring[k], part, vs[r] if r < vs.size() else float(r) / maxf(rings.size() - 1.0, 1.0))
		# Orientación: la normal del primer cuadrilátero útil debe apuntar lejos del eje.
		var flip: bool = false
		for r in rings.size() - 1:
			var ra: PackedVector3Array = rings[r]
			var rb: PackedVector3Array = rings[r + 1]
			var normal: Vector3 = (rb[0] - ra[0]).cross(ra[1] - ra[0])
			if normal.length_squared() > 0.000001:
				var centre: Vector3 = Vector3.ZERO
				for p in ra:
					centre += p
				centre /= n
				flip = normal.dot(ra[0] - centre) < 0.0
				break
		for r in rings.size() - 1:
			for k in n:
				var a: int = first + r * n + k
				var b: int = first + r * n + (k + 1) % n
				var c: int = a + n
				var d: int = b + n
				if flip:
					tri(a, d, c)
					tri(a, b, d)
				else:
					tri(a, c, d)
					tri(a, d, b)
		if cap_start:
			_cap(rings[0], rings[1], cap_part if cap_part >= 0 else part)
		if cap_end:
			_cap(rings[rings.size() - 1], rings[rings.size() - 2], part)

	## Tapa plana de un anillo, mirando lejos del anillo vecino.
	func _cap(ring: PackedVector3Array, inner: PackedVector3Array, part: int) -> void:
		var centre := Vector3.ZERO
		var other := Vector3.ZERO
		for k in ring.size():
			centre += ring[k]
			other += inner[k]
		centre /= ring.size()
		other /= inner.size()
		var out: Vector3 = centre - other
		var c: int = vertex(centre, part)
		var start: int = count
		for p in ring:
			vertex(p, part)
		for k in ring.size():
			var a: int = start + k
			var b: int = start + (k + 1) % ring.size()
			var normal: Vector3 = (ring[(k + 1) % ring.size()] - centre).cross(ring[k] - centre)
			if normal.dot(out) >= 0.0:
				tri(c, b, a)
			else:
				tri(c, a, b)

	func commit() -> ArrayMesh:
		st.generate_normals()
		return st.commit()


static func _build(spec: Dictionary) -> Dictionary:
	var paint := Mesher.new()
	var glass := Mesher.new()
	var props: Array = []
	var length: float = spec["length"]
	var nose: float = -length * 0.5
	# Fuselaje.
	var frame: Dictionary = _fuselage(paint, glass, spec)
	# Alas, cola y deriva.
	var wing: Dictionary = _wings(paint, spec, frame)
	_tail(paint, spec, frame)
	# Motores: el del morro o las góndolas en las alas.
	var blades_r: float = spec["prop_r"]
	if spec["engines"] == 1:
		var front_z: float = frame["front_z"]
		var hub_r: float = frame["front_r"]
		if spec["profile"] == "radial":
			# Buje pequeño delante del capó; el disco de la hélice justo delante.
			_lathe(paint, Vector3(0.0, 0.0, front_z + 0.05), Vector3(0.0, 0.0, front_z - 0.45), [[0.0, 0.22], [0.5, 0.2], [0.85, 0.13], [1.0, 0.0]], Part.SPINNER)
			props.append({"at": Vector3(0.0, 0.0, front_z - 0.25), "r": blades_r})
		else:
			var tip: float = nose
			_lathe(paint, Vector3(0.0, frame["front_y"], front_z + 0.02), Vector3(0.0, frame["front_y"], tip), [[0.0, hub_r], [0.35, hub_r * 0.92], [0.7, hub_r * 0.6], [0.92, hub_r * 0.22], [1.0, 0.0]], Part.SPINNER)
			props.append({"at": Vector3(0.0, frame["front_y"], lerpf(front_z, tip, 0.35)), "r": blades_r})
	for x_frac: float in spec["nacelles"]:
		for side: float in [-1.0, 1.0]:
			var x: float = side * x_frac * spec["span"] * 0.5
			var at: Dictionary = _wing_at(spec, frame, absf(x) / (spec["span"] * 0.5))
			var r: float = spec["nacelle_r"]
			var y: float = at["y"] - r * 0.12
			var front: float = at["le"] - r * 1.5
			var back: float = at["le"] + at["chord"] * 1.05
			_lathe(paint, Vector3(x, y, front), Vector3(x, y, back), [[0.0, r * 0.88], [0.08, r * 0.98], [0.3, r], [0.6, r * 0.86], [0.9, r * 0.4], [1.0, 0.05]], Part.NACELLE, true, Part.ENGINE_FACE)
			_lathe(paint, Vector3(x, y, front + 0.02), Vector3(x, y, front - 0.6), [[0.0, 0.24], [0.5, 0.2], [0.85, 0.12], [1.0, 0.0]], Part.SPINNER)
			props.append({"at": Vector3(x, y, front - 0.3), "r": blades_r})
	# Radiadores y tomas de aire.
	_radiators(paint, spec, frame, wing)
	# Cabina, piloto y torretas.
	_cockpit(paint, glass, spec, frame)
	_extras(paint, glass, spec, frame, wing)
	return {"paint": paint.commit(), "glass": glass.commit(), "props": props, "disc": _disc_mesh()}


## Perfil del fuselaje: [t, ancho, alto arriba, alto abajo, altura del eje], en fracciones.
const PROFILES: Dictionary = {
	"inline": [[0.0, 0.34, 0.36, 0.42, -0.08], [0.05, 0.6, 0.6, 0.72, -0.05], [0.18, 0.9, 0.84, 0.95, 0.0], [0.34, 1.0, 0.96, 1.0, 0.02], [0.5, 0.93, 0.9, 0.9, 0.06], [0.7, 0.6, 0.62, 0.62, 0.14], [0.88, 0.32, 0.45, 0.38, 0.22], [1.0, 0.1, 0.3, 0.16, 0.28]],
	"radial": [[0.0, 0.86, 0.86, 0.86, 0.0], [0.04, 0.97, 0.97, 0.97, 0.0], [0.14, 1.0, 1.0, 1.0, 0.0], [0.33, 0.96, 0.97, 0.98, 0.02], [0.52, 0.8, 0.84, 0.82, 0.07], [0.75, 0.5, 0.56, 0.5, 0.15], [0.9, 0.28, 0.4, 0.3, 0.22], [1.0, 0.1, 0.28, 0.14, 0.28]],
	"bomber": [[0.0, 0.08, 0.08, 0.08, -0.08], [0.03, 0.45, 0.45, 0.5, -0.06], [0.1, 0.82, 0.82, 0.86, -0.02], [0.24, 1.0, 1.0, 1.0, 0.0], [0.55, 0.95, 0.95, 0.92, 0.02], [0.78, 0.58, 0.62, 0.52, 0.1], [0.92, 0.3, 0.4, 0.28, 0.18], [1.0, 0.12, 0.26, 0.14, 0.22]],
}


## Lo que vale el perfil en `t` (interpolación suave entre los puntos).
static func _profile_at(rows: Array, t: float) -> Array:
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if t <= b[0] or i == rows.size() - 2:
			var f: float = clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			var pa: Array = rows[maxi(i - 1, 0)]
			var pb: Array = rows[mini(i + 2, rows.size() - 1)]
			var out: Array = [t]
			for k in range(1, 5):
				out.append(cubic_interpolate(a[k], b[k], pa[k], pb[k], f))
			return out
	return rows[rows.size() - 1]


static func _fuselage(paint: Mesher, glass: Mesher, spec: Dictionary) -> Dictionary:
	var length: float = spec["length"]
	var w: float = spec["fus_w"]
	var h: float = spec["fus_h"]
	var rows: Array = PROFILES[spec["profile"]]
	# Desde dónde empieza: en los de motor en línea, detrás de la hélice y su buje.
	var start: float = -length * 0.5
	if spec["engines"] == 1:
		start += 0.55 if spec["profile"] == "inline" else 0.45
	var finish: float = length * 0.5 - length * 0.035
	var segments: int = 18
	var stations: Array[float] = []
	var count: int = 34
	for i in count + 1:
		var u: float = float(i) / count
		stations.append(u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65)
	var rings: Array = []
	var vs: Array = []
	var glass_rings: Array = []
	var glass_t: float = spec["glass_nose"] / (finish - start) * length
	var section: Array = []
	for t in stations:
		var p: Array = _profile_at(rows, t)
		var z: float = lerpf(start, finish, t)
		var ring := PackedVector3Array()
		for k in segments:
			var a: float = TAU * k / segments
			var c: float = cos(a)
			var s: float = sin(a)
			var x: float = signf(c) * pow(absf(c), 2.0 / 2.4) * w * p[1]
			var y: float = signf(s) * pow(absf(s), 2.0 / 2.4) * h * (p[2] if s > 0.0 else p[3])
			ring.append(Vector3(x, y + h * p[4], z))
		section.append([z, w * p[1], h * p[2], h * p[3], h * p[4]])
		if t < glass_t:
			glass_rings.append(ring)
		else:
			# El primer anillo pintado repite el último de cristal: sin rendija entre los dos.
			if rings.is_empty() and not glass_rings.is_empty():
				glass_rings.append(ring)
			rings.append(ring)
			vs.append(t)
	if glass_rings.size() >= 2:
		glass.loft(glass_rings, Part.FUSELAGE, [], true, false)
	var face: int = Part.ENGINE_FACE if spec["profile"] == "radial" else Part.FUSELAGE
	paint.loft(rings, Part.FUSELAGE, vs, glass_rings.size() < 2, true, face)
	var first: Array = _profile_at(rows, 0.0)
	return {
		"start": start, "finish": finish, "sections": section, "front_z": start,
		"front_r": minf(w * first[1], h * first[2]) * 0.98, "front_y": h * first[4],
	}


## Medidas del fuselaje en `z`: [ancho, alto arriba, alto abajo, eje].
static func _fus_at(frame: Dictionary, z: float) -> Array:
	var sections: Array = frame["sections"]
	if z <= sections[0][0]:
		return [sections[0][1], sections[0][2], sections[0][3], sections[0][4]]
	for i in sections.size() - 1:
		var a: Array = sections[i]
		var b: Array = sections[i + 1]
		if z <= b[0]:
			var f: float = (z - a[0]) / maxf(b[0] - a[0], 0.0001)
			return [lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[3], b[3], f), lerpf(a[4], b[4], f)]
	var last: Array = sections[sections.size() - 1]
	return [last[1], last[2], last[3], last[4]]


## Planta del ala en la fracción `t` de la semienvergadura: cuerda, borde de ataque y altura.
static func _wing_at(spec: Dictionary, frame: Dictionary, t: float) -> Dictionary:
	var half: float = spec["span"] * 0.5
	var root: float = spec["root_chord"]
	var chord: float
	match spec["planform"]:
		"elliptic":
			chord = root * sqrt(maxf(1.0 - t * t, 0.0))
		"semi_elliptic":
			chord = root * lerpf(1.0 - (1.0 - spec["taper"]) * t, sqrt(maxf(1.0 - t * t, 0.0)), 0.5)
		_:
			chord = root * (1.0 - (1.0 - spec["taper"]) * t)
			if t > 0.9:
				# Punta redondeada.
				var e: float = (t - 0.9) / 0.1
				chord *= lerpf(1.0, 0.3, 1.0 - sqrt(maxf(1.0 - e * e, 0.0)))
	chord = maxf(chord, root * 0.05)
	var length: float = spec["length"]
	var qc: float = -length * 0.5 + length * spec["wing_z"]
	qc += maxf(t - 0.3, 0.0) * half * tan(deg_to_rad(spec["sweep"]))
	var fus: Array = _fus_at(frame, qc)
	var y_root: float = fus[3] + spec["wing_y"] * (fus[2] if spec["wing_y"] > 0.0 else fus[1])
	var x: float = t * half
	var y: float = y_root + x * tan(deg_to_rad(spec["dihedral"]))
	if spec["planform"] == "gull_inverted":
		# Ala de gaviota invertida: baja hasta el tren y desde ahí sube.
		var bend: float = half * 0.32
		y = y_root - minf(x, bend) * tan(deg_to_rad(13.0)) + maxf(x - bend, 0.0) * tan(deg_to_rad(9.0))
	return {"chord": chord, "le": qc - chord * 0.25, "y": y, "x": x}


## Sección de perfil alar (NACA de 4 cifras): anillo cerrado de puntos (u, y) con u de 0 a 1.
static func _airfoil(points: int, thickness: float, camber: float) -> Array:
	var ring: Array = []
	for k in range(points, -1, -1):
		var u: float = 0.5 * (1.0 - cos(PI * k / points))
		ring.append(Vector2(u, camber * 4.0 * u * (1.0 - u) + _naca(u, thickness)))
	for k in range(1, points):
		var u: float = 0.5 * (1.0 - cos(PI * k / points))
		ring.append(Vector2(u, camber * 4.0 * u * (1.0 - u) - _naca(u, thickness)))
	return ring


static func _naca(u: float, thickness: float) -> float:
	return 5.0 * thickness * (0.2969 * sqrt(u) - 0.126 * u - 0.3516 * u * u + 0.2843 * u * u * u - 0.1036 * u * u * u * u)


## Superficie sustentadora: estaciones [x, y, borde de ataque z, cuerda, espesor relativo].
## `vertical` la hace deriva (la envergadura va en Y y el espesor en X).
static func _surface(mesher: Mesher, stations: Array, part: int, camber: float, vertical: bool = false, x_shift: float = 0.0, cap_root: bool = false) -> void:
	var rings: Array = []
	var vs: Array = []
	var foil_points: int = 9
	for st: Array in stations:
		var foil: Array = _airfoil(foil_points, st[4], camber)
		var ring := PackedVector3Array()
		for p: Vector2 in foil:
			var z: float = st[2] + p.x * st[3]
			var thick: float = p.y * st[3]
			if vertical:
				ring.append(Vector3(x_shift + thick, st[1], z))
			else:
				ring.append(Vector3(st[0], st[1] + thick, z))
		rings.append(ring)
	# La v de cada vértice, su fracción de envergadura; la raíz solo se tapa si queda a la vista.
	mesher.loft(rings, part, [], cap_root, true)


static func _wings(paint: Mesher, spec: Dictionary, frame: Dictionary) -> Dictionary:
	var ts: Array[float] = [0.0, 0.06, 0.14, 0.24, 0.34, 0.45, 0.56, 0.66, 0.76, 0.84, 0.9, 0.94, 0.97, 0.99, 1.0]
	if spec["planform"] == "gull_inverted":
		ts = [0.0, 0.08, 0.16, 0.24, 0.29, 0.32, 0.35, 0.4, 0.5, 0.6, 0.7, 0.8, 0.88, 0.94, 0.97, 0.99, 1.0]
	for side: float in [-1.0, 1.0]:
		var stations: Array = []
		for t in ts:
			var at: Dictionary = _wing_at(spec, frame, t)
			var thick: float = lerpf(spec["wing_t"], spec["wing_t"] * 0.62, t)
			if t > 0.96:
				thick *= lerpf(1.0, 0.25, (t - 0.96) / 0.04)
			stations.append([side * at["x"], at["y"], at["le"], at["chord"], thick])
		_surface(paint, stations, Part.WING, 0.02)
	return {"tip": _wing_at(spec, frame, 1.0), "root": _wing_at(spec, frame, 0.0)}


static func _tail(paint: Mesher, spec: Dictionary, frame: Dictionary) -> void:
	var length: float = spec["length"]
	var half: float = spec["span"] * spec["tail_span"] * 0.5
	var root: float = spec["root_chord"] * spec["tail_chord"]
	var te: float = length * 0.5 - length * 0.025
	var fus: Array = _fus_at(frame, te - root * 0.5)
	var y: float = fus[3] + fus[1] * 0.15
	for side: float in [-1.0, 1.0]:
		var stations: Array = []
		for t: float in [0.0, 0.2, 0.45, 0.7, 0.86, 0.95, 1.0]:
			var chord: float = root * (1.0 - 0.45 * t)
			if t > 0.8:
				var e: float = (t - 0.8) / 0.2
				chord *= lerpf(1.0, 0.25, 1.0 - sqrt(maxf(1.0 - e * e, 0.0)))
			stations.append([side * t * half, y, te - chord, chord, lerpf(0.11, 0.06, t) * (0.3 if t >= 1.0 else 1.0)])
		_surface(paint, stations, Part.TAILPLANE, 0.0)
	# Deriva (o dos, en los extremos del estabilizador).
	var fin_h: float = spec["fin_h"]
	var fin_root: float = spec["fin_chord"]
	var xs: Array[float] = [0.0]
	if spec["fin"] == "twin":
		xs = [-half * 0.98, half * 0.98]
	for x in xs:
		var base: float = (fus[3] + fus[1] * 0.7) if spec["fin"] != "twin" else y - fin_h * 0.35
		var height: float = fin_h if spec["fin"] != "twin" else fin_h
		var stations: Array = []
		var fin_te: float = length * 0.5
		for t: float in [0.0, 0.25, 0.5, 0.72, 0.86, 0.95, 1.0]:
			var chord: float = fin_root * (1.0 - 0.5 * t)
			if t > 0.75:
				var e: float = (t - 0.75) / 0.25
				chord *= lerpf(1.0, 0.2, 1.0 - sqrt(maxf(1.0 - e * e, 0.0)))
			# El borde de salida casi vertical (timón) y el de ataque en flecha.
			var te_z: float = fin_te - t * fin_root * 0.08
			stations.append([0.0, base + t * height, te_z - chord, chord, lerpf(0.12, 0.07, t) * (0.3 if t >= 1.0 else 1.0)])
		_surface(paint, stations, Part.FIN, 0.0, true, x, spec["fin"] == "twin")


## Sólido de revolución de `a` a `b` con radios [s, r] a lo largo (s de 0 a 1).
static func _lathe(mesher: Mesher, a: Vector3, b: Vector3, radii: Array, part: int, cap: bool = false, cap_part: int = -1, squash: Vector2 = Vector2.ONE, segments: int = 14, steps: int = 10) -> void:
	var axis: Vector3 = b - a
	var dir: Vector3 = axis.normalized()
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	var side: Vector3 = dir.cross(up).normalized()
	up = side.cross(dir).normalized()
	var rings: Array = []
	var vs: Array = []
	for i in steps + 1:
		var s: float = float(i) / steps
		var r: float = _radius(radii, s)
		var centre: Vector3 = a + axis * s
		var ring := PackedVector3Array()
		for k in segments:
			var ang: float = TAU * k / segments
			ring.append(centre + side * cos(ang) * r * squash.x + up * sin(ang) * r * squash.y)
		rings.append(ring)
		vs.append(s)
	mesher.loft(rings, part, vs, cap, false, cap_part)


static func _radius(radii: Array, s: float) -> float:
	for i in radii.size() - 1:
		var a: Array = radii[i]
		var b: Array = radii[i + 1]
		if s <= b[0]:
			var f: float = (s - a[0]) / maxf(b[0] - a[0], 0.0001)
			return lerpf(a[1], b[1], f * f * (3.0 - 2.0 * f))
	return radii[radii.size() - 1][1]


static func _radiators(paint: Mesher, spec: Dictionary, frame: Dictionary, wing: Dictionary) -> void:
	var length: float = spec["length"]
	var nose: float = -length * 0.5
	match spec["radiator"]:
		"belly", "belly_aft":
			var z0: float = nose + length * (0.46 if spec["radiator"] == "belly_aft" else 0.38)
			var z1: float = z0 + length * (0.24 if spec["radiator"] == "belly_aft" else 0.18)
			var fus: Array = _fus_at(frame, (z0 + z1) * 0.5)
			var y: float = fus[3] - fus[2] * 0.92
			_lathe(paint, Vector3(0.0, y, z0), Vector3(0.0, y, z1), [[0.0, 0.3], [0.12, 0.34], [0.5, 0.36], [1.0, 0.08]], Part.POD, true, Part.INTAKE, Vector2(1.0, 0.85))
		"chin", "chin_big":
			var big: bool = spec["radiator"] == "chin_big"
			var z0: float = frame["start"] + 0.15
			var z1: float = z0 + length * (0.22 if big else 0.16)
			var fus: Array = _fus_at(frame, z0 + 0.4)
			var y: float = fus[3] - fus[2] * 0.82
			var r: float = 0.36 if big else 0.28
			_lathe(paint, Vector3(0.0, y, z0), Vector3(0.0, y + 0.1, z1), [[0.0, r * 0.88], [0.15, r], [0.6, r * 0.9], [1.0, r * 0.2]], Part.POD, true, Part.INTAKE, Vector2(1.25, 0.9))
		"wings":
			# Un radiador bajo cada ala (Spitfire, Bf 109).
			for side: float in [-1.0, 1.0]:
				var at: Dictionary = _wing_at(spec, frame, 0.26)
				var y: float = at["y"] - at["chord"] * spec["wing_t"] * 0.35 - 0.12
				var z0: float = at["le"] + at["chord"] * 0.25
				_lathe(paint, Vector3(side * at["x"], y, z0), Vector3(side * at["x"], y, z0 + at["chord"] * 0.6), [[0.0, 0.17], [0.2, 0.2], [0.7, 0.18], [1.0, 0.05]], Part.POD, true, Part.INTAKE, Vector2(1.5, 0.75))


static func _cockpit(paint: Mesher, glass: Mesher, spec: Dictionary, frame: Dictionary) -> void:
	if spec["canopy"] == "none":
		return
	var length: float = spec["length"]
	var centre: float = -length * 0.5 + length * spec["canopy_z"]
	var span_z: float = spec["canopy_len"]
	var z0: float = centre - span_z * 0.5
	var rings: Array = []
	var steps: int = 12
	var segments: int = 12
	var peak: float = 0.36 if spec["canopy"] != "long" else 0.3
	for i in steps + 1:
		var s: float = float(i) / steps
		var z: float = z0 + s * span_z
		var fus: Array = _fus_at(frame, z)
		# Parabrisas delante, más inclinado; la cubierta cae despacio hacia atrás.
		var e: float = (s - peak) / (peak if s < peak else 1.0 - peak)
		var shape: float = sqrt(maxf(1.0 - e * e, 0.0))
		if spec["canopy"] != "bubble":
			shape = pow(shape, 0.6)
		var height: float = maxf(spec["canopy_h"] * shape, 0.02)
		var half_w: float = fus[0] * 0.66 * maxf(pow(shape, 0.35), 0.2)
		var base: float = fus[3] + fus[1] * 0.82
		var ring := PackedVector3Array()
		for k in segments:
			var a: float = PI * k / (segments - 1)
			var c: float = cos(a)
			var sn: float = sin(a)
			ring.append(Vector3(signf(c) * pow(absf(c), 0.85) * half_w, base + pow(sn, 0.85) * height, z))
		rings.append(ring)
	# Medio anillo abierto por abajo: se cierra contra el fuselaje.
	var first: int = glass.count
	for r in rings.size():
		for p in rings[r]:
			glass.vertex(p, Part.FUSELAGE, float(r) / steps)
	for r in rings.size() - 1:
		for k in segments - 1:
			var a: int = first + r * segments + k
			var b: int = a + 1
			var c: int = a + segments
			var d: int = c + 1
			glass.tri(a, d, c)
			glass.tri(a, b, d)
	# El piloto (y el artillero de atrás, en las cabinas largas): cabeza con casco y hombros.
	var heads: Array[float] = [peak + 0.12]
	if spec["canopy"] == "long":
		heads = [0.26, 0.78]
	for s in heads:
		var z: float = z0 + s * span_z
		var fus: Array = _fus_at(frame, z)
		var base: float = fus[3] + fus[1] * 0.82
		_lathe(paint, Vector3(0.0, base - 0.05, z), Vector3(0.0, base + 0.42, z), [[0.0, 0.2], [0.35, 0.2], [0.5, 0.11], [0.62, 0.13], [0.85, 0.12], [1.0, 0.0]], Part.PILOT)


const TURRET_Z: Dictionary = {"top": 0.3, "top_aft": 0.56, "top_mid": 0.52}


static func _extras(paint: Mesher, glass: Mesher, spec: Dictionary, frame: Dictionary, wing: Dictionary) -> void:
	var length: float = spec["length"]
	var nose: float = -length * 0.5
	for turret: String in spec["turrets"]:
		match turret:
			"top", "top_aft", "top_mid":
				var z: float = nose + length * float(TURRET_Z[turret])
				var fus: Array = _fus_at(frame, z)
				var base: float = fus[3] + fus[1] * 0.9
				_lathe(glass, Vector3(0.0, base - 0.1, z), Vector3(0.0, base + 0.55, z), [[0.0, 0.5], [0.4, 0.46], [0.75, 0.32], [1.0, 0.0]], Part.FUSELAGE)
				_gun(paint, Vector3(0.0, base + 0.3, z), Vector3(0.0, 0.1, 1.0), 1.1)
			"ball":
				var z: float = nose + length * 0.56
				var fus: Array = _fus_at(frame, z)
				var y: float = fus[3] - fus[2] * 0.95
				_lathe(paint, Vector3(0.0, y + 0.35, z), Vector3(0.0, y - 0.6, z), [[0.0, 0.3], [0.3, 0.52], [0.6, 0.5], [0.9, 0.25], [1.0, 0.0]], Part.DARK_METAL)
			"gondola":
				var z0: float = nose + length * 0.3
				var fus: Array = _fus_at(frame, z0)
				var y: float = fus[3] - fus[2] * 0.9
				_lathe(paint, Vector3(0.0, y, z0), Vector3(0.0, y + 0.1, z0 + length * 0.16), [[0.0, 0.2], [0.2, 0.42], [0.8, 0.38], [1.0, 0.1]], Part.FUSELAGE, true, Part.FUSELAGE, Vector2(1.0, 0.8))
			"tail":
				var z: float = length * 0.5 - length * 0.03
				var fus: Array = _fus_at(frame, z)
				_lathe(glass, Vector3(0.0, fus[3], z - 1.2), Vector3(0.0, fus[3], z + 0.35), [[0.0, 0.25], [0.5, 0.36], [0.85, 0.3], [1.0, 0.0]], Part.FUSELAGE)
				_gun(paint, Vector3(0.0, fus[3], z), Vector3(0.0, 0.0, 1.0), 0.9)
	var half: float = spec["span"] * 0.5
	match spec["gear"]:
		"spats":
			# El tren fijo carenado del Stuka, en el codo del ala.
			for side: float in [-1.0, 1.0]:
				var at: Dictionary = _wing_at(spec, frame, 0.32)
				var top := Vector3(side * at["x"], at["y"] - 0.1, at["le"] + at["chord"] * 0.3)
				var foot: Vector3 = top + Vector3(0.0, -1.55, -0.25)
				_lathe(paint, top, foot, [[0.0, 0.28], [0.5, 0.22], [1.0, 0.2]], Part.WING, false, -1, Vector2(0.55, 1.0))
				_lathe(paint, foot + Vector3(0.0, 0.05, -0.75), foot + Vector3(0.0, 0.0, 0.85), [[0.0, 0.08], [0.25, 0.32], [0.6, 0.34], [1.0, 0.05]], Part.WING, false, -1, Vector2(0.62, 1.0))
	match spec["pods"]:
		"cannon":
			# Los cañones de 40 mm del Hurricane IID, bajo las alas.
			for side: float in [-1.0, 1.0]:
				var at: Dictionary = _wing_at(spec, frame, 0.36)
				var y: float = at["y"] - 0.28
				_lathe(paint, Vector3(side * at["x"], y, at["le"] + at["chord"] * 0.7), Vector3(side * at["x"], y, at["le"] - 1.2), [[0.0, 0.05], [0.12, 0.17], [0.55, 0.16], [0.62, 0.07], [1.0, 0.06]], Part.POD)
		"bomb":
			# Una bomba bajo el fuselaje.
			var z: float = nose + length * 0.42
			var fus: Array = _fus_at(frame, z)
			var y: float = fus[3] - fus[2] - 0.32
			_lathe(paint, Vector3(0.0, y, z - 1.0), Vector3(0.0, y, z + 1.0), [[0.0, 0.05], [0.18, 0.24], [0.6, 0.24], [0.85, 0.12], [1.0, 0.1]], Part.DARK_METAL)
	# Escapes de los motores en línea: dos filas de toberas a los lados del morro.
	if spec["engines"] == 1 and spec["profile"] == "inline":
		var z_start: float = frame["start"] + 0.25
		for side: float in [-1.0, 1.0]:
			for i in 6:
				var z: float = z_start + i * 0.17
				var fus: Array = _fus_at(frame, z)
				var at := Vector3(side * fus[0] * 0.97, fus[3] + fus[1] * 0.22, z)
				_lathe(paint, at, at + Vector3(side * 0.06, -0.015, 0.05), [[0.0, 0.04], [1.0, 0.032]], Part.DARK_METAL, true, -1, Vector2(1.0, 0.55), 6, 1)


static func _gun(paint: Mesher, at: Vector3, dir: Vector3, length: float) -> void:
	for side: float in [-1.0, 1.0]:
		var offset := Vector3(side * 0.12, 0.0, 0.0)
		_lathe(paint, at + offset, at + offset + dir.normalized() * length, [[0.0, 0.04], [1.0, 0.03]], Part.DARK_METAL, true, -1, Vector2.ONE, 6, 1)


## Disco de la hélice girando (radio 1; se escala con la hélice).
static func _disc_mesh() -> ArrayMesh:
	var mesher := Mesher.new()
	var segments: int = 32
	var centre: int = mesher.vertex(Vector3.ZERO, 0, 0.0)
	for k in segments:
		var a: float = TAU * k / segments
		mesher.vertex(Vector3(cos(a), sin(a), 0.0), 0, 1.0)
	for k in segments:
		mesher.tri(centre, 1 + k, 1 + (k + 1) % segments)
	return mesher.commit()


# ---------------------------------------------------------------------------------------------
# Pintura

static func _make_materials(model_name: String, spec: Dictionary, battle_front: int) -> Dictionary:
	var scheme: int = scheme_of(model_name, spec, battle_front)
	var colors: Array = COLORS[scheme]
	var nation: int = spec["nation"]
	var length: float = spec["length"]
	var half: float = spec["span"] * 0.5
	var mat := VectorMaterials._shader_material("res://shaders/plane_paint.gdshader")
	mat.set_shader_parameter("top_a", colors[0])
	mat.set_shader_parameter("top_b", colors[1])
	mat.set_shader_parameter("belly", colors[2])
	mat.set_shader_parameter("pattern", PATTERN[scheme])
	mat.set_shader_parameter("metal", 1.0 if scheme == Scheme.US_METAL else 0.0)
	mat.set_shader_parameter("nation", nation)
	# Los cazas alemanes llevan los costados del color de la panza, con manchas.
	mat.set_shader_parameter("side_mottle", 1.0 if scheme == Scheme.LW_FIGHTER else 0.0)
	mat.set_shader_parameter("plane_length", length)
	mat.set_shader_parameter("half_span", half)
	mat.set_shader_parameter("fus_w", spec["fus_w"])
	mat.set_shader_parameter("fus_h", spec["fus_h"])
	# Marcas: en las alas, a 2/3 de la semienvergadura; en el fuselaje, entre el ala y la cola.
	var wing_t: float = 0.66
	var root: float = spec["root_chord"]
	var chord: float = root * (1.0 - (1.0 - spec["taper"]) * wing_t)
	var qc: float = -length * 0.5 + length * spec["wing_z"]
	mat.set_shader_parameter("wing_mark", Vector3(half * wing_t, qc + chord * 0.2, chord * 0.36))
	var fus_z: float = length * (0.18 if spec["engines"] == 1 else 0.14)
	mat.set_shader_parameter("fus_mark", Vector3(fus_z, 0.0, spec["fus_h"] * (0.52 if spec["engines"] == 1 else 0.5)))
	mat.set_shader_parameter("fin_mark", Vector3(length * 0.5 - spec["fin_chord"] * 0.45, spec["fus_h"] * 0.4 + spec["fin_h"] * 0.55, spec["fin_h"] * 0.24))
	# Bandas y franjas de cada teatro de operaciones.
	var band := Color(0.0, 0.0, 0.0, 0.0)
	var under_tips := Color(0.0, 0.0, 0.0, 0.0)
	if nation == Nation.GERMANY and battle_front == Fronts.Id.AFRICA:
		band = Color(0.92, 0.92, 0.88, 1.0)
	elif nation == Nation.GERMANY and battle_front == Fronts.Id.KURSK:
		band = Color(0.92, 0.75, 0.15, 1.0)
		under_tips = Color(0.92, 0.75, 0.15, 1.0)
	elif scheme == Scheme.RAF_EUROPE:
		band = Color(0.7, 0.75, 0.64, 1.0)
	mat.set_shader_parameter("band", band)
	mat.set_shader_parameter("band_z", length * 0.33)
	mat.set_shader_parameter("under_tips", under_tips)
	# Franjas de invasión (Normandía, junio de 1944): cazas y bimotores aliados, no los B-17.
	var stripes: bool = battle_front == Fronts.Id.NORMANDY and nation in [Nation.USA, Nation.RAF] and model_name != "B-17"
	mat.set_shader_parameter("stripes", 1.0 if stripes else 0.0)
	mat.set_shader_parameter("stripe_w", 0.46 if spec["engines"] == 1 else 0.61)
	mat.set_shader_parameter("stripe_x", spec["fus_w"] + (half - spec["fus_w"]) * 0.42)
	mat.set_shader_parameter("stripe_z", length * 0.3)
	# Morro y buje.
	var spinner: Color = colors[1].darkened(0.3)
	match scheme:
		Scheme.RAF_EUROPE:
			spinner = Color(0.7, 0.75, 0.64)
		Scheme.US_METAL:
			spinner = Color(0.75, 0.12, 0.1)
		Scheme.US_OLIVE:
			spinner = Color(0.85, 0.85, 0.82)
		Scheme.LW_FIGHTER, Scheme.LW_BOMBER:
			spinner = Color(0.12, 0.15, 0.12)
		Scheme.LW_DESERT:
			spinner = Color(0.92, 0.92, 0.88)
		Scheme.VVS:
			spinner = Color(0.6, 0.1, 0.08)
	mat.set_shader_parameter("spinner", spinner)
	# Hollín de los escapes: [desde dónde (z), si hay, a qué altura].
	var exhaust := Vector3(0.0, 0.0, 0.0)
	if spec["engines"] == 1:
		if spec["profile"] == "inline":
			exhaust = Vector3(-length * 0.5 + 0.75, 1.0, spec["fus_h"] * 0.22)
		else:
			exhaust = Vector3(-length * 0.5 + 0.45 + length * 0.12, 1.0, -spec["fus_h"] * 0.25)
	mat.set_shader_parameter("exhaust", exhaust)
	var glass_mat := VectorMaterials._shader_material("res://shaders/plane_glass.gdshader")
	glass_mat.set_shader_parameter("frame_color", colors[0].darkened(0.1))
	glass_mat.set_shader_parameter("framed", 0.0 if spec["canopy"] == "bubble" else 1.0)
	var disc := VectorMaterials._shader_material("res://shaders/prop_disc.gdshader")
	disc.set_shader_parameter("blades", spec["blades"])
	disc.set_shader_parameter("tip_color", Color(0.95, 0.78, 0.1, 1.0) if nation in [Nation.RAF, Nation.USA] else Color(0.1, 0.1, 0.1, 0.0))
	return {"paint": mat, "glass": glass_mat, "disc": disc}
