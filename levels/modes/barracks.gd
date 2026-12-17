extends StaticBody3D
## A single timber billet. Repeated pieces share geometry and one draw batch per finish.
var finishes: Dictionary = {}
var pieces: Dictionary = {}

func _ready() -> void:
	_finish("boards", Color("#b5a68c"), preload("res://assets/textures/photo_wood.jpg"))
	_finish("stud", Color("#816f55"), preload("res://assets/textures/photo_wood.jpg"))
	_finish("plaster", Color("#bead90"), preload("res://assets/textures/photo_plaster.jpg"))
	_finish("iron", Color("#414a47"), preload("res://assets/textures/photo_metal.jpg"))
	_finish("roof", Color("#6a7068"), preload("res://assets/textures/photo_roof.jpg"))
	_finish("locker", Color("#758174"), preload("res://assets/textures/photo_metal.jpg"))
	_finish("canvas", Color("#68694f"))
	_finish("linen", Color("#c4b799"))
	_finish("stripe", Color("#9b9177"))
	_finish("lamp", Color("#ffcf83"))
	var bulb: StandardMaterial3D = finishes.lamp
	bulb.emission_enabled = true
	bulb.emission = Color("#ffcf83")
	bulb.emission_energy_multiplier = 1.8
	_architecture()
	for side in [-1,1]:
		for z in [-2.4,.65,3.7]:
			_bunk(side*3.58,z)
	_lockers()
	_briefing_board()
	for z in [-2.8,2.7]:
		_part("iron",Vector3(0,3.72,z),Vector3(.028,.76,.028))
		_part("iron",Vector3(0,3.35,z),Vector3(.48,.12,.48),0,"round")
		_part("lamp",Vector3(0,3.26,z),Vector3(.29,.16,.29),0,"soft")
	var warm := OmniLight3D.new()
	warm.position = Vector3(0,2.95,-.8)
	warm.light_color = Color("#ffddb0")
	warm.light_energy = 1.3
	warm.omni_range = 9
	add_child(warm)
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

func _architecture() -> void:
	# Leave the door and clerestory openings physically open for movement and sight lines.
	_wall("boards",Vector3(0,-.08,0),Vector3(10,.16,12))
	_wall("plaster",Vector3(0,1.8,6),Vector3(10,3.6,.18))
	for side: int in [-1,1]:
		var x := 5.0*side
		_wall("plaster",Vector3(x,.75,0),Vector3(.18,1.5,12))
		_wall("boards",Vector3(x,3.13,0),Vector3(.18,.94,12))
		for z in [-5.25,-2.0,2.0,5.25]:
			var width := 1.5 if absf(z)>5 else 1.2
			_wall("plaster",Vector3(x,2.08,z),Vector3(.18,1.16,width))
		for z in [-6,-4,-2,0,2,4,6]:
			_part("stud",Vector3(x-side*.15,1.8,z),Vector3(.16,3.6,.14))
			_part("stud",Vector3(side*2.52,3.98,z),Vector3(5.18,.16,.14),-side*.16)
		_part("stud",Vector3(x,1.49,0),Vector3(.36,.1,12))
		for z in [-3.5,0,3.5]:
			_part("stud",Vector3(x,2.07,z),Vector3(.15,1.18,.065))
		_part("roof",Vector3(side*2.55,4.14,0),Vector3(5.45,.16,12.55),-side*.16)
		_wall("boards",Vector3(side*3.15,1.8,-6),Vector3(3.7,3.6,.21))
		_part("stud",Vector3(side*1.35,1.32,-5.84),Vector3(.13,2.64,.18))
		# Open door leaves against the outside walls.
		_part("stud",Vector3(side*2.02,1.28,-6.18),Vector3(1.29,2.54,.08))
	_wall("stud",Vector3(0,3.13,-6),Vector3(2.6,.94,.24))
	for z in [-2.0,2.0]:
		_part("stud",Vector3(0,3.57,z),Vector3(10,.15,.16))
	for i in 33:
		_part("stud",Vector3(-4.81+i*.30,.006,0),Vector3(.01,.012,11.98))
	_sign("BILLET   01",Vector3(0,3.05,-5.85),.006)
	_part("iron",Vector3(0,2.78,-5.80),Vector3(.40,.16,.15))

func _bunk(x: float, z: float) -> void:
	StructureFactory._shape(self,Vector3(1.36,1.76,2.25),Vector3(x,.88,z))
	for dx in [-.63,.63]:
		for dz in [-1.04,1.04]:
			_part("iron",Vector3(x+dx,.98,z+dz),Vector3(.055,1.96,.055),0,"round")
	for y in [.52,1.63]:
		_part("iron",Vector3(x,y-.1,z),Vector3(1.34,.09,2.17))
		_part("linen",Vector3(x,y,z),Vector3(1.30,.16,2.13))
		_part("canvas",Vector3(x,y+.105,z-.25),Vector3(1.32,.09,1.59))
		for band in [-.80,-.73]:
			_part("stripe",Vector3(x,y+.153,z+band),Vector3(1.31,.012,.034))
		_part("linen",Vector3(x,y+.16,z+.77),Vector3(.94,.22,.46),0,"soft")
		for dx in [-.63,.63]:
			_part("iron",Vector3(x+dx,y+.27,z+.79),Vector3(.05,.05,.5))
	for y in [.28,.58,.88,1.18]:
		_part("iron",Vector3(x,y,z-1.045),Vector3(1.27,.035,.04))
	_part("boards",Vector3(x,.16,z-.35),Vector3(.92,.3,.85))
	_part("iron",Vector3(x,.19,z-.79),Vector3(.18,.043,.025))

func _lockers() -> void:
	for i in 5:
		var x := -1.76+.88*i
		_wall("locker",Vector3(x,.94,5.50),Vector3(.84,1.88,.65))
		_part("iron",Vector3(x+.27,.96,5.15),Vector3(.04,.18,.05))
		for vent in 4:
			_part("iron",Vector3(x,1.66-vent*.052,5.16),Vector3(.42,.017,.025))

func _briefing_board() -> void:
	var at := Vector3(-3.2,1.98,-5.79)
	_part("stud",at,Vector3(2.30,1.46,.11))
	var map := Sprite3D.new()
	map.texture = preload("res://assets/campaign_art/map_normandy.webp")
	map.pixel_size = 1.82/map.texture.get_width()
	map.position = at+Vector3(-.12,-.05,.065)
	map.shaded = true
	add_child(map)
	_sign("NORMANDIE",at+Vector3(0,.61,.07),.004)
	_part("stud",Vector3(2.89,1.60,-5.82),Vector3(2.5,.15,.13))
	for i in 4:
		var x := 2.0+i*.52
		_part("iron",Vector3(x,1.55,-5.71),Vector3(.04,.13,.12))
		_part("canvas",Vector3(x,1.29,-5.63),Vector3(.32,.44,.17),0,"soft")

func _sign(words: String, at: Vector3, pixels: float) -> void:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.pixel_size = pixels
	label.modulate = Color("#e6d9bb")
	label.outline_size = 2
	add_child(label)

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
		display.multimesh = batch
		display.material_override = finishes[tags[0]]
		add_child(display)
	pieces.clear()
