extends Node3D
const PatrolLamp := preload("res://levels/modes/patrol_lamp.gd")
const CHURCH := Vector3(23,0,53)
const POST := Vector3(42,0,-80)
var mode: StoryMode
var headlights := false
var lamps := Node3D.new()
const ROUTE := "Cruce → derecha al puente → norte al puesto aliado"
const ROUTE_HINTS := ["ILUMINA EL CARTEL DEL CRUCE", "ILUMINA EL CARTEL DEL PUENTE", "ILUMINA EL CARTEL DEL PUESTO"]
var signs_read := 0
var read_time := 0.0
var stopped_at_sign := false
var caught := false
var patrols: Array[Tank] = []
var signs: Array[Label3D] = []
var crossed := false


func setup(owner_mode: StoryMode) -> void:
	mode = owner_mode
	mode.player.weapon.authorized = false
	var weather: Weather = mode.world.get_node("Weather")
	weather._apply(Color("#111a32"),Color("#34405a"),Color("#aecafa"),.32,.025,Color("#263347"),.6)
	var church := StructureFactory.water_tower() if mode.front == Fronts.Id.AFRICA else PropFactory.church()
	add_child(church)
	church.position = CHURCH
	_sign(Vector3(3,0,72),Loc.t("← GRANJA    IGLESIA →") if mode.front != Fronts.Id.AFRICA else "←  ◇      H₂O  →")
	_sign(Vector3(46,0,60),Loc.t("PUENTE ↑"))
	_sign(POST,Loc.t("PUESTO ALIADO"))
	for x in [-4,4]:
		var lantern := OmniLight3D.new()
		lantern.light_color = Color("#ffcf83")
		lantern.light_energy = 4
		lantern.omni_range = 10
		add_child(lantern)
		lantern.position = POST+Vector3(x,2,0)
	mode.player.chassis.add_child(lamps)
	lamps.visible = headlights
	for side in [-1,1]:
		var lamp := SpotLight3D.new()
		lamp.light_color = Color("#ffebba")
		lamp.light_energy = 7
		lamp.spot_range = 49
		lamp.spot_angle = 25
		lamp.spot_attenuation = .70
		lamp.position = Vector3(side*.83,1.31,-2.14)
		lamp.rotation.x = -.105
		lamps.add_child(lamp)
	for at: Vector2 in [Vector2(-34,65),Vector2(68,31),Vector2(14,-21),Vector2(69,-69)]:
		var point := mode.free_point_near(at,0,8)
		var guard := mode.spawn_tank(Fronts.tank("panzer4"),GameMode.ENEMY_TEAM,point,-PI/2)
		var searchlight := PatrolLamp.new()
		searchlight.name = "PatrolLamp"
		guard.turret.add_child(searchlight)
		guard.destroyed.connect(func(_tank: Tank, _killer: Node) -> void:
			searchlight.hide()
			searchlight.set_physics_process(false))
		guard.concealed_from_instruments = true
		guard.refresh_highlight()
		guard.set_meta("center_x",point.x)
		guard.set_meta("direction",1.0)
		var brain: AIBrain = guard.get_node("AIBrain")
		brain.shares_contact_on_hit = false
		brain.process_mode = Node.PROCESS_MODE_DISABLED
		patrols.append(guard)

func _sign(at: Vector3, words: String) -> void:
	var box := VectorMaterials.make_box(Vector3(4.4,1.22,.13),Color("#61513a"),0,1.0)
	add_child(box)
	box.position = at+Vector3.UP*2.2
	var pole := VectorMaterials.make_box(Vector3(.19,2.4,.16),Color("#51432e"),0,1.0)
	add_child(pole)
	pole.position = at+Vector3.UP*1.2
	var label := Label3D.new()
	label.text = words
	label.font_size = 60
	label.pixel_size = .006
	label.outline_size = 3
	label.shaded = true
	box.add_child(label)
	label.position.z = .085
	label.hide()
	signs.append(label)

func toggle() -> void:
	if mode.is_over:
		return
	headlights = not headlights
	lamps.visible = headlights

func tick(delta: float) -> void:
	if caught or mode.is_over or mode.player.is_destroyed:
		return
	var player := mode.player
	for guard in patrols:
		if not is_instance_valid(guard) or guard.is_destroyed:
			continue
		var searchlight := guard.turret.get_node("PatrolLamp") as SpotLight3D
		if mode.continuation_grace <= 0 and _illuminates(searchlight, player.global_position + Vector3.UP*1.35):
			caught = true
			var shot := AudioStreamPlayer3D.new()
			shot.stream = Sfx.CANNON
			shot.bus = AudioSetup.SFX
			shot.unit_size = 30.0
			shot.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(shot)
			shot.global_position = guard.muzzle.global_position
			shot.finished.connect(shot.queue_free)
			shot.play()
			player.health.apply_damage(player.health.max_health, guard)
			return
		_patrol(guard)
	_update_signs()
	if signs_read < signs.size():
		var sign_label := signs[signs_read]
		read_time = read_time + delta if sign_label.visible else 0.0
		if read_time >= 0.65:
			signs_read += 1
			read_time = 0
			stopped_at_sign = false
			mode.message.emit(sign_label.text + "  ·  %d/3" % signs_read,false)
		else:
			# El conductor espera la indicación. Se puede girar, retroceder o buscar el cartel de lado.
			var stop_z := sign_label.global_position.z + 12.0
			if player.position.z < stop_z:
				player.position.z = stop_z
				player.velocity.z = maxf(0,player.velocity.z)
				if not stopped_at_sign:
					mode.message.emit(objective(),true)
				stopped_at_sign = true
			elif player.position.z > stop_z + 2.0:
				stopped_at_sign = false
	var pos := player.position
	if pos.z < -49 and not crossed:
		crossed = true
		mode.message.emit(Loc.t("PUESTO ALIADO AL NORTE DEL PUENTE"),false)
	if signs_read == signs.size() and pos.distance_to(POST)<9:
		mode._win(Loc.t("HAS VUELTO CON TU COMPAÑÍA"))


func objective() -> String:
	return Loc.t(ROUTE_HINTS[signs_read]) if signs_read < ROUTE_HINTS.size() else Loc.t("LLEGA AL PUESTO ALIADO")


func guidance() -> String:
	var destination: Vector3 = signs[signs_read].global_position if signs_read < signs.size() else POST
	var offset := destination - mode.player.global_position
	var distance := Vector2(offset.x, offset.z).length()
	var local := mode.player.global_basis.inverse() * offset
	var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	var arrow: String = arrows[posmod(roundi(atan2(local.x, -local.z) / (PI / 4)), 8)]
	return "%s   %s %d m" % [Loc.t(ROUTE), arrow, roundi(distance)]


func _patrol(guard: Tank) -> void:
	var center: float = guard.get_meta("center_x")
	var direction: float = guard.get_meta("direction")
	if absf(guard.position.x - center) > 10:
		direction = signf(center - guard.position.x)
		guard.set_meta("direction",direction)
	var error := angle_difference(guard.rotation.y,-PI/2*direction)
	guard.drive_input = Vector2(clampf(-error,-1,1),.42 if absf(error)<.45 else 0.0)

func _illuminates(lamp: SpotLight3D, point: Vector3) -> bool:
	var offset := point - lamp.global_position
	if not lamp.is_visible_in_tree() or offset.length_squared() > lamp.spot_range * lamp.spot_range:
		return false
	if (-lamp.global_basis.z).angle_to(offset) > deg_to_rad(lamp.spot_angle):
		return false
	var ray := PhysicsRayQueryParameters3D.create(lamp.global_position,point,Tank.LAYER_WORLD | Terrain.LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _update_signs() -> void:
	for label in signs:
		label.visible = false
		if headlights and label.global_basis.z.dot(mode.player.position - label.global_position) > 0:
			for lamp: SpotLight3D in lamps.get_children():
				if _illuminates(lamp,label.global_position):
					label.visible = true
					break
