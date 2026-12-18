extends Node3D
const PatrolLamp := preload("res://levels/modes/patrol_lamp.gd")
const DetectionCamera := preload("res://levels/modes/detection_camera.gd")
const HEADLIGHT_SIGHT := 57.0
const HEADLIGHT_VIEW := 32.0
# Normandy patrols pass through the three sign approaches, with gaps between passes.
const SIGN_PATROLS := [
	[Vector2(-32,65),Vector2(4,65)],
	[Vector2(68,61),Vector2(43,54),Vector2(31,67)],
	[Vector2(38,-52),Vector2(15,-55)],
	[Vector2(69,-78),Vector2(41,-74),Vector2(51,-63)],
]
const CHURCH := Vector3(23,0,53)
const THIRD_SIGN := Vector3(42,0,-80)
const NORTH_EXIT_METRES := 150.0
const NORTH_EDGE := -264.0
const EXIT_RADIUS := 9.0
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
var reveal: DetectionCamera
var defeat_detail := ""
var patrol_legs: Array[int] = []
var _exit_marker: Node3D


static func exit_position(front: int) -> Vector3:
	return THIRD_SIGN + Vector3.FORWARD * NORTH_EXIT_METRES if front == Fronts.Id.NORMANDY else THIRD_SIGN


func enhanced_patrols() -> bool:
	return mode.front == Fronts.Id.NORMANDY


func setup(owner_mode: StoryMode) -> void:
	mode = owner_mode
	if enhanced_patrols():
		reveal = DetectionCamera.new()
		add_child(reveal)
	mode.player.weapon.authorized = false
	var weather: Weather = mode.world.get_node("Weather")
	weather._apply(Color("#111a32"),Color("#34405a"),Color("#aecafa"),.32,.025,Color("#263347"),.6)
	var church := StructureFactory.water_tower() if mode.front == Fronts.Id.AFRICA else PropFactory.church()
	add_child(church)
	church.position = CHURCH
	_sign(Vector3(3,0,72),Loc.t("← GRANJA    IGLESIA →") if mode.front != Fronts.Id.AFRICA else "←  ◇      H₂O  →")
	_sign(Vector3(46,0,60),Loc.t("PUENTE ↑"))
	_sign(THIRD_SIGN,Loc.t("PUESTO ALIADO"))
	var exit := exit_position(mode.front)
	if enhanced_patrols():
		_exit_marker = Node3D.new()
		_exit_marker.name = "AlliedExit"
		add_child(_exit_marker)
		_exit_marker.position = exit
		_exit_marker.set_meta("radar_color",Color("#70cfff"))
		_exit_marker.set_meta("radar_shape","diamond")
		for side in [-1,1]:
			var bags := PropFactory.sandbags(8.0)
			_exit_marker.add_child(bags)
			bags.position = Vector3(side*13.0,0,-3.0)
	for x in [-4,4]:
		var lantern := OmniLight3D.new()
		lantern.light_color = Color("#ffcf83")
		lantern.light_energy = 4
		lantern.omni_range = 10
		add_child(lantern)
		lantern.position = exit+Vector3(x,2,0)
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
	var starts := [Vector2(-34,65),Vector2(68,31),Vector2(14,-21),Vector2(69,-69)]
	for i in starts.size():
		var at: Vector2 = SIGN_PATROLS[i][0] if enhanced_patrols() else starts[i]
		var point := at if enhanced_patrols() and mode.fits(at) else mode.free_point_near(at,0,8)
		var heading := mode.yaw_towards(point,SIGN_PATROLS[i][1]) if enhanced_patrols() else -PI/2
		var guard := mode.spawn_tank(Fronts.tank("panzer4"),GameMode.ENEMY_TEAM,point,heading)
		patrol_legs.append(1)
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
	if mode.is_over or mode.player.is_destroyed:
		return
	headlights = not headlights
	lamps.visible = headlights

func tick(delta: float) -> void:
	if is_instance_valid(reveal) and reveal.detector != null:
		if not is_instance_valid(reveal.detector) or reveal.advance(delta):
			reveal.detector = null
			mode.finish(false,Loc.t("MISIÓN FRACASADA"),defeat_detail)
		return
	if caught or mode.is_over or mode.player.is_destroyed:
		return
	var player := mode.player
	for i in patrols.size():
		var guard := patrols[i]
		if not is_instance_valid(guard) or guard.is_destroyed:
			continue
		var searchlight := guard.turret.get_node("PatrolLamp") as SpotLight3D
		var target := player.global_position + Vector3.UP*1.35
		if mode.continuation_grace <= 0 and not player.health.invulnerable:
			var in_beam := _illuminates(searchlight, target)
			var lights_seen := enhanced_patrols() and headlights and _sees_headlights(guard,target)
			if in_beam or lights_seen:
				_catch(guard,in_beam)
				return
		if enhanced_patrols():
			_patrol_sign(i,guard,delta)
		else:
			_patrol(guard)
	_update_signs()
	if signs_read < signs.size():
		var sign_label := signs[signs_read]
		read_time = read_time + delta if sign_label.visible else 0.0
		if read_time >= 0.65:
			var completed := objective()
			signs_read += 1
			read_time = 0
			stopped_at_sign = false
			mode.objective_completed.emit(completed)
			if signs_read == signs.size() and is_instance_valid(_exit_marker):
				_exit_marker.add_to_group(&"radar_marks")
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
	var exit := exit_position(mode.front)
	var distance := Vector2(pos.x - exit.x,pos.z - exit.z).length() if enhanced_patrols() else pos.distance_to(exit)
	if signs_read == signs.size() and distance < EXIT_RADIUS:
		mode.objective_completed.emit(objective())
		mode._win(Loc.t("HAS VUELTO CON TU COMPAÑÍA"))


func objective() -> String:
	return Loc.t(ROUTE_HINTS[signs_read]) if signs_read < ROUTE_HINTS.size() else Loc.t("LLEGA AL PUESTO ALIADO")


func bearing() -> Vector2i:
	var destination: Vector3 = signs[signs_read].global_position if signs_read < signs.size() else exit_position(mode.front)
	var offset := destination - mode.player.global_position
	var local := mode.player.global_basis.inverse() * offset
	return Vector2i(posmod(roundi(atan2(local.x,-local.z) / (PI / 4.0)),8),roundi(Vector2(offset.x,offset.z).length()))


func guidance() -> String:
	var direction := bearing()
	var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	return "%s   %s %d m" % [Loc.t(ROUTE), arrows[direction.x], direction.y]


func progress_text() -> String:
	return (Loc.t("FAROS ENCENDIDOS") if headlights else Loc.t("FAROS APAGADOS")) + " · %d/3" % signs_read


func _catch(guard: Tank, in_beam: bool) -> void:
	caught = true
	defeat_detail = Loc.t("EL FARO ENEMIGO TE HA DESCUBIERTO" if in_beam else "TUS FAROS TE HAN DELATADO")
	var shot := AudioStreamPlayer3D.new()
	shot.stream = Sfx.CANNON
	shot.bus = AudioSetup.SFX
	shot.unit_size = 30.0
	shot.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shot)
	shot.global_position = guard.muzzle.global_position
	shot.finished.connect(shot.queue_free)
	shot.play()
	mode.player.health.apply_damage(mode.player.health.max_health,guard)


func show_attacker(guard: Tank) -> bool:
	if not is_instance_valid(reveal) or not is_instance_valid(guard) or guard.team != GameMode.ENEMY_TEAM:
		return false
	for patrol in patrols:
		if is_instance_valid(patrol):
			patrol.drive_input = Vector2.ZERO
			patrol.velocity = Vector3.ZERO
	reveal.begin(mode.player.camera,guard)
	return true


func restore_player_camera() -> void:
	if is_instance_valid(reveal) and reveal.current:
		mode.player.camera.make_current()


func _sees_headlights(guard: Tank, target: Vector3) -> bool:
	var start := guard.turret.global_position + Vector3.UP * .45
	var offset := target - start
	if offset.length_squared() > HEADLIGHT_SIGHT * HEADLIGHT_SIGHT:
		return false
	var forward := -guard.turret.global_basis.z
	if absf(Vector2(forward.x,forward.z).angle_to(Vector2(offset.x,offset.z))) > deg_to_rad(HEADLIGHT_VIEW):
		return false
	var excluded: Array[RID] = [guard.get_rid(),mode.player.get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(start,target,Tank.LAYER_WORLD | Tank.LAYER_TANK | Terrain.LAYER,excluded)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _patrol_sign(index: int, guard: Tank, delta: float) -> void:
	var route: Array = SIGN_PATROLS[index]
	var point: Vector2 = route[patrol_legs[index]]
	var brain: AIBrain = guard.get_node("AIBrain")
	# Only reuse navigation, not target acquisition or ordinary AI fire.
	brain._nav_tick(delta)
	if brain.drive_to(Vector3(point.x,0,point.y),.46,3.8):
		patrol_legs[index] = (patrol_legs[index] + 1) % route.size()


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
