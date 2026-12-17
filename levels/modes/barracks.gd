extends StaticBody3D
## Command office. World-space photographic finishes share one draw per material and shape.
const FLOOR := 0.22
const INDOOR_LAYER := 4
const CENTER := Vector3(0,0,92)
const FOOTPRINT := Rect2(-5,86,10,12)
const DESK := Vector3(-2.2,0,-2.6)
var finishes: Dictionary = {}
var pieces: Dictionary = {}

func _ready() -> void:
	name = "OfficersOffice"
	_finish("walnut",Color("#98734f"),preload("res://assets/textures/photo_wood.jpg"))
	_finish("oak",Color("#cba47b"),preload("res://assets/textures/photo_wood.jpg"))
	_finish("plaster",Color("#d4c8ae"),preload("res://assets/textures/photo_plaster.jpg"))
	_finish("green",Color("#305953"))
	_finish("ivory",Color("#ece2c9"))
	_finish("brass",Color("#b29758"))
	finishes.brass.metallic = .55
	finishes.brass.roughness = .36
	_finish("black",Color("#262a2b"))
	_finish("leather",Color("#583c32"))
	_finish("parquet",Color("#ffffff"),preload("res://assets/textures/officers/parquet.webp"))
	finishes.parquet.uv1_scale = Vector3.ONE*.28
	finishes.parquet.roughness = .62
	_finish("gold",Color("#bf9863"))
	_finish("cloth",Color("#415350"))
	_finish("book",Color("#734441"))
	_finish("shade",Color("#327653"))
	finishes.shade.emission_enabled = true
	finishes.shade.emission = Color("#16432c")
	_room()
	_desk()
	_archive()
	_map_and_clock()
	_lighting()
	_batch()

func _finish(key: String, tint: Color, texture: Texture2D = null) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = texture
	mat.roughness = .91
	if texture:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * .65
	finishes[key] = mat

func _part(finish: String, at: Vector3, size: Vector3, angle := 0.0, form := "box") -> void:
	var key := finish + "/" + form
	if not pieces.has(key):
		pieces[key] = []
	var orientation := Basis(Vector3.BACK, angle) * Basis.from_scale(size)
	pieces[key].append(Transform3D(orientation,at))

func _wall(finish: String, at: Vector3, size: Vector3) -> void:
	_part(finish,at,size)
	StructureFactory._shape(self,size,at)

func _room() -> void:
	# The continuous slab is above the terrain. The visible flooring is a single tiled texture.
	_wall("parquet",Vector3(0,FLOOR-.16,0),Vector3(10,.32,12))
	_wall("plaster",Vector3(0,2,6),Vector3(10,4,.2))
	_wall("plaster",Vector3(0,3.8,0),Vector3(10.3,.24,12.3))
	# Off-centre door and solid front wall shelter the desk and the far end of the room.
	_wall("plaster",Vector3(-1.85,2,-6),Vector3(6.3,4,.22))
	_wall("plaster",Vector3(4.05,2,-6),Vector3(1.9,4,.22))
	_wall("walnut",Vector3(2.2,3.29,-6),Vector3(1.8,1.42,.24))
	for x: float in [1.32,3.08]:
		_part("oak",Vector3(x,1.4,-5.84),Vector3(.12,2.4,.15))
	_part("oak",Vector3(2.2,2.62,-5.84),Vector3(1.9,.13,.15))
	for side: int in [-1,1]:
		var x := side*5.0
		_wall("plaster",Vector3(x,2,0),Vector3(.2,4,12))
		_part("walnut",Vector3(x-side*.12,.72,0),Vector3(.10,1.10,11.9))
		for y: float in [.34,1.31,3.54]:
			_part("oak",Vector3(x-side*.18,y,0),Vector3(.15,.10,11.9))
		for i in 12:
			_part("oak",Vector3(x-side*.19,.80,-5.5+i),Vector3(.08,.84,.065))
		for z: float in [-3.6,.1,3.7]:
			_part("walnut",Vector3(x-side*.14,2.34,z),Vector3(.12,1.69,2.04))
			for j in 8:
				_part("cloth",Vector3(x-side*.24,2.33,z-.86+j*.245),Vector3(.12,1.48,.21))
			_part("oak",Vector3(x-side*.23,1.46,z),Vector3(.27,.12,2.18))
	for z: float in [-4,0,4]:
		_part("walnut",Vector3(0,3.60,z),Vector3(10,.20,.16))
	var runner := MeshInstance3D.new()
	var weave := PlaneMesh.new()
	weave.size = Vector2(2.42,7.85)
	var textile := StandardMaterial3D.new()
	textile.albedo_texture = preload("res://assets/textures/officers/runner.webp")
	textile.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	textile.roughness = 1
	runner.position = Vector3(.85,FLOOR+.025,.55)
	runner.mesh = weave
	runner.material_override = textile
	runner.layers = INDOOR_LAYER
	add_child(runner)
	# A framed exit plate is visible past the desk from the rear of the room.
	_part("green",Vector3(2.20,2.95,-5.82),Vector3(1.48,.33,.06))
	var exit_sign := Label3D.new()
	exit_sign.text = "SORTIE   →"
	exit_sign.pixel_size = .006
	exit_sign.font_size = 34
	exit_sign.modulate = Color("#f0deaf")
	exit_sign.position = Vector3(2.2,2.95,-5.77)
	exit_sign.layers = INDOOR_LAYER
	add_child(exit_sign)

func _desk() -> void:
	var d := DESK + Vector3.UP*FLOOR
	_wall("walnut",d+Vector3.UP*.48,Vector3(2.86,.94,1.25))
	_part("oak",d+Vector3.UP*.98,Vector3(3.12,.13,1.53))
	_part("green",d+Vector3(0,1.065,.08),Vector3(1.7,.035,.97))
	for side: int in [-1,1]:
		for i in 3:
			var drawer := d+Vector3(side*.98,.29+.235*i,.642)
			_part("oak",drawer,Vector3(.75,.206,.055))
			_part("brass",drawer+Vector3(0,0,.048),Vector3(.22,.038,.06))
	# Green glass banker's lamp, brass standard and black Bakelite field telephone.
	var l := d+Vector3(-1.13,1.06,-.34)
	_part("brass",l+Vector3.UP*.05,Vector3(.33,.10,.27),0,"round")
	_part("brass",l+Vector3.UP*.29,Vector3(.055,.48,.055),0,"round")
	_part("shade",l+Vector3.UP*.55,Vector3(.55,.23,.30),0,"soft")
	_light(l+Vector3(0,.44,.17),Color("#ffe6b2"),1.1,3.9)
	var phone := d+Vector3(1.12,1.13,-.25)
	_part("black",phone,Vector3(.41,.14,.33))
	_part("brass",phone+Vector3(0,.085,.07),Vector3(.19,.035,.19),0,"round")
	_part("black",phone+Vector3(0,.17,-.05),Vector3(.48,.09,.11),0,"soft")
	for x: float in [-.19,.19]:
		_part("black",phone+Vector3(x,.13,-.05),Vector3(.12,.12,.15),0,"soft")
	for i in 3:
		_part("ivory",d+Vector3(.96,1.065+i*.025,.39-i*.017),Vector3(.59,.020,.37))
	_part("brass",d+Vector3(.80,1.16,.41),Vector3(.27,.025,.025))
	_chair(d + Vector3(0,0,-1.23))
	_chair(Vector3(3.6,FLOOR,2.3))

func _chair(p: Vector3) -> void:
	StructureFactory._shape(self,Vector3(.70,1.05,.64),p+Vector3.UP*.53)
	for x: float in [-.27,.27]:
		for z: float in [-.23,.23]:
			_part("walnut",p+Vector3(x,.23,z),Vector3(.07,.46,.07))
		_part("walnut",p+Vector3(x,.68,-.02),Vector3(.075,.085,.57))
	_part("leather",p+Vector3.UP*.49,Vector3(.66,.17,.61),0,"soft")
	_part("walnut",p+Vector3(0,.80,-.26),Vector3(.66,.68,.09))
	_part("leather",p+Vector3(0,.85,-.20),Vector3(.61,.60,.12),0,"soft")

func _archive() -> void:
	for bay in 3:
		var x := -3.72+bay*1.10
		_wall("walnut",Vector3(x,1.34,5.66),Vector3(1.09,2.28,.51))
		for row in 4:
			var y := .43+row*.48
			_part("oak",Vector3(x,y,5.33),Vector3(1.08,.06,.20))
			for i in 6:
				var h := .26+.045*((i+row)%4)
				var book := Vector3(x-.43+i*.157,y+.046+h*.5,5.32)
				var binding: String = ["cloth","leather","book"][(i+bay+row)%3]
				_part(binding,book,Vector3(.135,h,.25))
				_part("gold",book+Vector3(0,h*.18,-.131),Vector3(.099,.024,.015))
		for dx: float in [-.53,.53]:
			_part("oak",Vector3(x+dx,1.39,5.35),Vector3(.065,2.22,.13))
	# Reference volumes on the wall beside the illuminated map.
	for row in 2:
		var y := 1.80 + row*.55
		_part("oak",Vector3(-4.52,y,-2.05),Vector3(.59,.08,2.38))
		for i in 12:
			var h := .28+.045*((i+row)%4)
			var book := Vector3(-4.59,y+.055+h*.5,-3.04+i*.178)
			_part(["book","green","leather"][(i+row)%3],book,Vector3(.34,h,.145))
			_part("gold",book+Vector3(.18,.06,0),Vector3(.015,.023,.10))
	for i in 3:
		var at := Vector3(3.76,.61+i*.69,-4.40)
		_wall("green",at,Vector3(1.15,.66,.91))
		_part("brass",at+Vector3(0,.08,.473),Vector3(.29,.089,.045))
		_part("ivory",at+Vector3(0,.08,.502),Vector3(.22,.045,.009))

func _map_and_clock() -> void:
	var at := Vector3(-1.67,2.25,-5.78)
	_part("walnut",at,Vector3(3.94,2.24,.15))
	_part("ivory",at+Vector3(0,0,.092),Vector3(3.75,2.08,.043))
	var map := Sprite3D.new()
	map.texture = preload("res://assets/campaign_art/map_normandy.webp")
	map.pixel_size = minf(3.50/map.texture.get_width(),1.87/map.texture.get_height())
	map.position = at+Vector3(0,0,.124)
	map.layers = INDOOR_LAYER
	add_child(map)
	var clock := Vector3(.66,2.88,-5.74)
	for finish: String in ["brass","ivory"]:
		var size := .64 if finish == "brass" else .55
		_part(finish,clock,Vector3(size,size,.08),0,"soft")
		clock.z += .063
	for i in 12:
		var angle := TAU*i/12.0
		_part("black",clock+Vector3(sin(angle)*.215,cos(angle)*.215,0),Vector3(.021,.048,.018),-angle)
	_part("black",clock+Vector3(.043,.047,.012),Vector3(.023,.16,.022),-.72)
	_part("black",clock+Vector3(-.055,.052,.026),Vector3(.018,.19,.018),.78)

func _light(p: Vector3, color: Color, energy: float, reach: float) -> void:
	var source := OmniLight3D.new()
	source.position = p
	source.light_color = color
	source.light_energy = energy
	source.omni_range = reach
	source.light_cull_mask = INDOOR_LAYER
	add_child(source)

func _lighting() -> void:
	for z: float in [-2.4,2.8]:
		_part("brass",Vector3(0,3.38,z),Vector3(.04,.40,.04),0,"round")
		_part("ivory",Vector3(0,3.13,z),Vector3(.66,.28,.66),0,"soft")
		_light(Vector3(0,2.98,z),Color("#ffe4ba"),1.65,7.0)

func _batch() -> void:
	var soft := SphereMesh.new()
	soft.radial_segments = 12
	soft.rings = 6
	soft.height = 1
	var tube := CylinderMesh.new()
	tube.radial_segments = 10
	tube.rings = 1
	tube.height = 1
	var shapes := {"box":BoxMesh.new(),"round":tube,"soft":soft}
	for key: String in pieces:
		var tags := key.split("/")
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shapes[tags[1]]
		batch.instance_count = pieces[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,pieces[key][i])
		var display := MultiMeshInstance3D.new()
		display.layers = INDOOR_LAYER
		display.multimesh = batch
		display.material_override = finishes[tags[0]]
		add_child(display)
	pieces.clear()
