extends Node3D
## First-person courtyard crossing followed by a handoff to the normal player tank.

const Office := preload("res://levels/modes/barracks.gd")
const START := Vector3(.9, Office.FLOOR + .06, 96.6)
const GUARDS := [preload("res://data/tanks/panzer4.tres"),preload("res://data/tanks/panther.tres"),preload("res://data/tanks/panzer3.tres")]
const TOWER_ALARM_TIME := .82
const HANGAR_CENTER := Vector3(0,0,-30)
const HANGAR_HALF_DEPTH := 10.0
const PLANS_REMINDER := "No olvides recoger los planos."
const SPRINT := 6.8
const Watchtower := preload("res://levels/modes/escape_watchtower.gd")
const PLAN_TABLE := Office.CENTER + Office.DESK
var towers: Array[Watchtower] = []
var plans := Node3D.new()
var has_plans := false
var inside_office := true
var reminder_time := 0.0
var radio := AudioStreamPlayer.new()
var leaving_hangar := false
var _foot_defeat := false
var take_button := Button.new()
var hangar_mark := Node3D.new()
var lit_time := 0.0
var on_foot := true
var boarded := false
var mode: StoryMode
var hud: Hud
var radar: Radar
var touch: TouchControls
var driver: PlayerInputSource
var runner := CharacterBody3D.new()
var eyes := Camera3D.new()
var reveal := preload("res://levels/modes/detection_camera.gd").new()
var breath := AudioStreamPlayer.new()
const Lookout := preload("res://levels/modes/base_alert_patrol.gd")
var lookouts: Array[Lookout] = []
var patrols: Array[Tank] = []
var orders := Label.new()
var pause_button := Button.new()
var distance_display := -1
var hits := 0
var stride := 0.0
var exertion := 0.0
var masonry := StandardMaterial3D.new()
var climbing := -1.0
var climb_start := Vector3.ZERO

func bind(display: Hud, stick: TouchControls, map: Radar, input: PlayerInputSource) -> void:
	hud = display
	radar = map
	touch = stick
	driver = input
	set_physics_process(false)

func begin(owner_mode: StoryMode) -> void:
	mode = owner_mode
	masonry.albedo_texture = preload("res://assets/textures/photo_concrete.jpg")
	masonry.albedo_color = Color("#b2ad98")
	masonry.uv1_triplanar = true
	masonry.uv1_world_triplanar = true
	masonry.uv1_scale = Vector3.ONE*.4
	mode.world.command_office()
	# A sloped threshold connects the raised parquet and the yard for travel both ways.
	var threshold := StaticBody3D.new()
	threshold.position = Vector3(2.2,Office.FLOOR*.5-.045,85.52)
	threshold.rotation.x = -atan(Office.FLOOR/1.0)
	add_child(threshold)
	StructureFactory._box(threshold,Vector3(1.82,.09,1.08),Vector3.ZERO,Color("#867565"),2)
	StructureFactory._shape(threshold,Vector3(1.82,.09,1.08),Vector3.ZERO)
	# A masonry entrance screen keeps even a low, oblique searchlight out of the doorway.
	_solid(Vector3(2.2,1.55,83.5),Vector3(7.4,3.10,.44),Color("#8d826e"),2)
	_solid(Vector3(2.2,3.12,83.5),Vector3(7.6,.15,.65),Color("#797265"),2)
	_shelter(HANGAR_CENTER, 9, HANGAR_HALF_DEPTH, 7, 1, "HANGAR  02")
	var weather: Weather = mode.world.get_node("Weather")
	weather._apply(Color("#111a32"),Color("#374664"),Color("#b4ceff"),.37,.012,Color("#263449"),.78)
	_place_plans()
	var hangar_light := OmniLight3D.new()
	hangar_light.position = mode.player.position + Vector3(3.5,4.6,2)
	hangar_light.light_color = Color("#ffcf82")
	hangar_light.light_energy = 2.1
	hangar_light.omni_range = 11
	add_child(hangar_light)
	_checkpoint(70,-10,11)
	_checkpoint(39,-17,4)
	_checkpoint(5,-4,16)
	_add_tower(Vector3(0,0,50),Vector2(.5,70),14,0)
	_add_tower(Vector3(-7,0,18),Vector2(-6,39),15,2.2)
	_add_tower(Vector3(11,0,-15),Vector2(5,5),16,4.1)
	hangar_mark.position = mode.player.position
	hangar_mark.set_meta("radar_shape","diamond")
	hangar_mark.set_meta("radar_color",Color("#54caff"))
	add_child(hangar_mark)
	for side: int in [-1,1]:
		# A visible perimeter joins all three checkpoints at both ends.
		_solid(Vector3(32*side,1.15,30),Vector3(.5,2.3,146),Color("#776e5c"),2)
		for z: int in [12,45,77]:
			var x := side*(9.0 if z==45 else 15.0)
			_solid(Vector3(x,.79,z),Vector3(3.2,1.58,2),Color("#806648"),4)
			_solid(Vector3(x+side*.65,1.92,z),Vector3(1.65,.68,1.65),Color("#8c7355"),4)
	# Chest-high equipment stacks provide waiting places beside the openings.
	for spot: Vector2 in [Vector2(12.9,74),Vector2(-12.2,74),Vector2(6.6,43),Vector2(-19.1,43),Vector2(-6.3,8.5),Vector2(18.9,8.5)]:
		_solid(Vector3(spot.x,1.08,spot.y),Vector3(1.55,2.16,1.7),Color("#8e7757"),4)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.7
	capsule.radius = 0.36
	var shape := CollisionShape3D.new()
	shape.position.y = .85
	shape.shape = capsule
	runner.collision_layer = 0
	runner.collision_mask = Tank.LAYER_WORLD | Tank.LAYER_TANK | Tank.LAYER_BOUNDARY
	runner.add_child(shape)
	runner.position = START
	runner.floor_snap_length = .30
	add_child(runner)
	eyes.position.y = 1.64
	eyes.fov = 77
	runner.add_child(eyes)
	eyes.make_current()
	add_child(reveal)
	breath.stream = preload("res://assets/audio/running_breath.ogg")
	breath.bus = AudioSetup.SFX
	breath.volume_db = -52
	add_child(breath)
	radio.stream = load("%s/plans_reminder.ogg" % Loc.voice_dir())
	radio.bus = AudioSetup.VOICE
	radio.volume_db = 2.0
	add_child(radio)

	for point: Vector2 in [Vector2(-8,63), Vector2(8,31), Vector2(-11,-3)]:
		var enemy := mode._spawn_enemy(point,GUARDS[patrols.size()])
		enemy.rotation.y = -PI/2 if point.x < 0 else PI/2
		enemy.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
		enemy.drive_input.y = .60
		enemy.weapon.authorized = false
		enemy.concealed_from_instruments = true
		enemy.refresh_highlight()
		lookouts.append(Lookout.new(enemy,patrols.size()*2.1,point))
		patrols.append(enemy)
	driver.set_process(false)
	mode.player.weapon.authorized = false
	mode.player.health.invulnerable = true
	touch.reset_contacts()
	touch.show_fire_control = false
	radar.observer = runner
	radar.hide()
	hud.hide()
	hud.get_parent().add_child(orders)
	orders.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	orders.grow_horizontal = Control.GROW_DIRECTION_BOTH
	orders.offset_top = 18
	orders.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	orders.add_theme_font_size_override("font_size", 26)
	orders.add_theme_constant_override("outline_size", 6)
	orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.get_parent().add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left = -91
	pause_button.offset_right = -14
	pause_button.offset_top = 14
	pause_button.offset_bottom = 81
	pause_button.text = "Ⅱ"
	touch.exclusions.append(pause_button)
	pause_button.pressed.connect(func() -> void:
		hud.show()
		hud._set_paused(true))
	mode.ended.connect(func(_win: bool, _title: String, _detail: String) -> void:
		if on_foot:
			_foot_defeat = not _win
			_leave_foot_view())
	hud.get_parent().add_child(take_button)
	take_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	take_button.offset_left = -140
	take_button.offset_right = 140
	take_button.offset_top = -140
	take_button.offset_bottom = -68
	take_button.text = Loc.t("ROBAR LOS PLANOS")
	take_button.add_theme_font_size_override("font_size",24)
	take_button.hide()
	touch.exclusions.append(take_button)
	take_button.pressed.connect(take_plans)
	set_physics_process(true)

func _place_plans() -> void:
	plans.position = PLAN_TABLE + Vector3(0,Office.FLOOR+1.10,.08)
	add_child(plans)
	var sheet := Sprite3D.new()
	sheet.texture = preload("res://assets/textures/officers/hangar_drawing.webp")
	sheet.pixel_size = minf(1.48/sheet.texture.get_width(),.87/sheet.texture.get_height())
	sheet.rotation = Vector3(-PI/2,.08,0)
	sheet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sheet.layers = Office.INDOOR_LAYER
	plans.add_child(sheet)

## A low concrete checkpoint keeps the moving hulls visible from the approach.
## Both portals are wide enough for a tank during the battle phase.
func _checkpoint(z: float, left: float, right: float) -> void:
	var half_gate := 3.65
	for span: Vector2 in [Vector2(-32,left-half_gate),Vector2(left+half_gate,right-half_gate),Vector2(right+half_gate,32)]:
		var mid := (span.x+span.y)*.5
		var width := span.y-span.x
		_solid(Vector3(mid,.57,z),Vector3(width,1.14,.65),Color("#958c79"),2)
		for x: float in [span.x+.22,span.y-.22]:
			_solid(Vector3(x,.92,z),Vector3(.44,1.84,.85),Color("#6f6758"),2)
			StructureFactory._box(self,Vector3(.48,.16,.89),Vector3(x,1.60,z),Color("#d3be88"),0)

func _plans_in_reach() -> bool:
	if runner.position.distance_to(PLAN_TABLE) > 2.05:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eyes.global_position,plans.global_position+Vector3.UP*.05,Tank.LAYER_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func take_plans() -> void:
	if reveal.detector != null or not on_foot or mode.is_over or has_plans or get_tree().paused or not _plans_in_reach():
		return
	has_plans = true
	radio.stop()
	reminder_time = 0.0
	plans.hide()
	take_button.hide()
	hangar_mark.add_to_group(&"radar_marks")
	radar.show()
	Sfx.play_2d(self,Sfx.PICKUP,-9)
	distance_display = -1

func _add_tower(at: Vector3, lane: Vector2, sweep: float, start_phase: float) -> void:
	var tower := Watchtower.new()
	tower.position = at
	tower.lane = lane
	tower.half_sweep = sweep
	tower.phase = start_phase
	add_child(tower)
	towers.append(tower)

func _notification(what: int) -> void:
	if mode == null or not on_foot:
		return
	if what == NOTIFICATION_PAUSED:
		take_button.hide()
		pause_button.hide()
		orders.hide()
	elif what == NOTIFICATION_UNPAUSED:
		hud.hide()
		pause_button.show()
		orders.visible = reveal.detector == null

func _solid(at: Vector3, size: Vector3, color: Color, pattern: int) -> void:
	var solid := StaticBody3D.new()
	solid.position = at
	add_child(solid)
	if pattern == 2:
		var block := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		block.mesh = mesh
		block.material_override = masonry
		solid.add_child(block)
	else:
		StructureFactory._box(solid,size,Vector3.ZERO,color,pattern)
	StructureFactory._shape(solid,size,Vector3.ZERO)

func _shelter(center: Vector3, width: float, depth: float, height: float, opening: int, sign_text: String) -> void:
	var wall := Color("#84877a")
	for side: int in [-1,1]:
		_solid(center + Vector3(width*side,height/2,0), Vector3(.35,height,depth*2), wall, 2)
	_solid(center + Vector3(0,height/2,-depth*opening),Vector3(width*2,height,.35),wall,2)
	_solid(center + Vector3.UP*height,Vector3(width*2+.6,.3,depth*2+.6),Color("#494d49"),3)
	for z in [-depth*.65, 0.0, depth*.65]:
		for side: int in [-1,1]:
			StructureFactory._box(self,Vector3(.32,height,.28),center + Vector3((width-.25)*side,height/2,z),Color("#47483f"),3)
		StructureFactory._box(self,Vector3(width*2,.24,.28),center + Vector3(0,height-.3,z),Color("#47483f"),3)
	var lintel := center + Vector3(0,height-.45,depth*opening)
	_solid(lintel,Vector3(width*2,.9,.4),Color("#36463d"),3)
	var sign_label := Label3D.new()
	sign_label.text = sign_text
	sign_label.position = lintel + Vector3(0,0,.24)
	sign_label.pixel_size = .012
	add_child(sign_label)

func _physics_process(delta: float) -> void:
	if mode.is_over:
		return
	if leaving_hangar:
		_check_hangar_exit()
		return
	if not on_foot:
		return
	if reveal.detector != null:
		_advance_reveal(delta)
		return
	if climbing >= 0:
		climbing = minf(1,climbing + delta / .85)
		eyes.global_position = climb_start.lerp(mode.player.position + Vector3.UP * 2.5, smoothstep(0,1,climbing)) + Vector3.UP * sin(PI*climbing)*.8
		if climbing >= 1:
			_leave_foot_view()
			mode.message.emit(mode._objective_line(), true)
		return
	var pan := touch.consume_look_delta()
	runner.rotate_y(-pan.x * driver.look_sensitivity)
	eyes.rotation.x = clampf(eyes.rotation.x - pan.y * driver.look_sensitivity, -.9,.9)
	var stick := touch.move_vector + Input.get_vector("ui_left","ui_right","ui_down","ui_up")
	var move := runner.basis * Vector3(stick.x,0,-stick.y).limit_length(1)
	var before := runner.position
	runner.velocity.x = move.x * SPRINT
	runner.velocity.z = move.z * SPRINT
	runner.velocity.y = minf(runner.velocity.y,0.0) - 24.0*delta
	runner.move_and_slide()
	runner.position.x = clampf(runner.position.x,-31,31)
	runner.position.z = clampf(runner.position.z,-45,103)
	var distance := Vector2(runner.position.x-before.x,runner.position.z-before.z).length()
	stride += distance * 2.65
	var effort := clampf(distance / maxf(.001,delta * SPRINT),0,1)
	_update_breath(effort,delta)
	eyes.position.y = 1.64 + sin(stride)*.042*effort
	_check_office_exit(delta)
	var to_tank := runner.position.distance_to(mode.player.position)
	take_button.visible = not has_plans and _plans_in_reach()
	if take_button.visible and Input.is_action_just_pressed("ui_accept"):
		take_plans()
	var meters := ceili(to_tank) if has_plans else 0
	if meters != distance_display:
		distance_display = meters
		orders.text = ("%s  ·  %d m" % [Loc.t("HANGAR · ROMBO AZUL"), meters]) if has_plans else Loc.t("LOCALIZA LOS PLANOS")
		if reminder_time > 0:
			orders.text = Loc.t(PLANS_REMINDER)
		if hits > 0:
			orders.text += "  ·  " + Loc.t("HERIDO")
	if has_plans and to_tank < 5:
		for lookout in lookouts:
			lookout.stop()
		climbing = 0
		climb_start = eyes.global_position
		breath.stop()
		orders.text = Loc.t("SUBIENDO AL TANQUE")
		return
	if mode.continuation_grace > 0:
		for lookout in lookouts:
			lookout.drive()
		return
	for tank in patrols:
		if tank.position.distance_to(runner.position) < 3.0:
			_start_reveal(tank,true)
			return
	var spotted_by: Tank
	for lookout in lookouts:
		if lookout.tick(delta,eyes.global_position):
			hits += 1
			distance_display = -1
			if hits >= 2:
				_start_reveal(lookout.tank,true)
				return
		if lookout.just_spotted and spotted_by == null:
			spotted_by = lookout.tank
	lit_time = 0.0
	for tower in towers:
		var lit := tower.lamp.lights_point(eyes.global_position,[tower.get_rid()])
		tower.exposure = tower.exposure + delta if lit else 0.0
		lit_time = maxf(lit_time,tower.exposure)
		if tower.exposure >= TOWER_ALARM_TIME:
			Sfx.play_2d(self,preload("res://assets/audio/air_raid_siren.ogg"),-8)
			_start_reveal(tower,true)
			return
	if spotted_by != null:
		_start_reveal(spotted_by,false)
		return
	var watched := false
	for lookout in lookouts:
		watched = watched or lookout.exposure > .16
	if lit_time > 0 or watched:
		orders.text = Loc.t("¡FOCO! BUSCA COBERTURA")
		distance_display = -1

func _check_office_exit(delta: float) -> void:
	if has_plans:
		return
	if reminder_time > 0:
		reminder_time = maxf(0,reminder_time-delta)
		if reminder_time == 0:
			distance_display = -1
	var at := Vector2(runner.position.x,runner.position.z)
	if Office.FOOTPRINT.grow(-.45).has_point(at):
		inside_office = true
	elif inside_office and not Office.FOOTPRINT.has_point(at):
		inside_office = false
		if reminder_time == 0:
			radio.play()
			reminder_time = maxf(3.2,radio.stream.get_length())
			distance_display = -1

func _update_breath(effort: float, delta: float) -> void:
	# Leave the actor's pitch intact. After a run the last few breaths taper off.
	exertion = move_toward(exertion,effort,delta*(.70 if effort > exertion else .24))
	breath.volume_db = linear_to_db(maxf(.001,exertion*.9))
	if exertion >= .07 and not breath.playing:
		breath.play()
	elif exertion <= .012 and breath.playing:
		breath.stop()

func _start_reveal(source: CollisionObject3D, terminal: bool) -> void:
	if radar.scope():
		radar.toggle_scope()
	reveal.begin(eyes,source,terminal)
	orders.hide()
	radar.hide()
	take_button.hide()
	# Hold the encounter at the moment of discovery while the runner cannot see the route.
	# Keep touch contacts so a held joystick works as soon as the return shot ends.
	for guard in patrols:
		guard.get_node("TankMovement").set_physics_process(false)
		guard.turret_controller.set_process(false)
	for tower in towers:
		tower.set_physics_process(false)
	breath.stream_paused = true

func _advance_reveal(delta: float) -> void:
	touch.consume_look_delta()
	if not reveal.advance(delta):
		return
	for guard in patrols:
		guard.get_node("TankMovement").set_physics_process(true)
		guard.turret_controller.set_process(true)
	for tower in towers:
		tower.set_physics_process(true)
	var was_tower := reveal.detector is Watchtower
	reveal.detector = null
	if reveal.terminal:
		var detail := "TE HAN DESCUBIERTO" if was_tower else "NO HAS LLEGADO AL HANGAR"
		mode.finish(false,Loc.t("MISIÓN FRACASADA"),Loc.t(detail))
		return
	eyes.make_current()
	breath.stream_paused = false
	radar.visible = has_plans
	orders.show()
	distance_display = -1

func resume_foot() -> bool:
	if not _foot_defeat:
		return false
	_foot_defeat = false
	on_foot = true
	hits = 0
	lit_time = 0
	climbing = -1
	distance_display = -1
	runner.velocity = Vector3.ZERO
	for lookout in lookouts:
		lookout.stop()
		lookout.announced = false
	for tower in towers:
		tower.exposure = 0
	eyes.make_current()
	breath.stream_paused = false
	hud.hide()
	radar.observer = runner
	radar.visible = has_plans
	if has_plans and not hangar_mark.is_in_group(&"radar_marks"):
		hangar_mark.add_to_group(&"radar_marks")
	touch.exclusions.append(pause_button)
	touch.exclusions.append(take_button)
	touch.reset_contacts()
	pause_button.show()
	orders.show()
	set_physics_process(true)
	return true


func _leave_foot_view() -> void:
	on_foot = false
	for lookout in lookouts:
		lookout.stop()
	take_button.hide()
	touch.exclusions.erase(take_button)
	if radar.scope():
		radar.toggle_scope()
	radar.observer = null
	if hangar_mark.is_in_group(&"radar_marks"):
		hangar_mark.remove_from_group(&"radar_marks")
	set_physics_process(false)
	breath.stop()
	orders.hide()
	pause_button.hide()
	touch.exclusions.erase(pause_button)
	touch.reset_contacts()
	hud.show()
	if mode.is_over:
		radar.hide()
		for guard in patrols:
			guard.drive_input = Vector2.ZERO
		return
	boarded = true
	mode.player.camera.make_current()
	mode.player.weapon.authorized = true
	leaving_hangar = true
	set_physics_process(true)
	driver.set_process(true)
	touch.show_fire_control = true
	radar.show()

func _check_hangar_exit() -> void:
	var hull := mode.player.global_transform * mode.player.collision_bounds
	if hull.position.z <= HANGAR_CENTER.z + HANGAR_HALF_DEPTH:
		for lookout in lookouts:
			if is_instance_valid(lookout.tank) and not lookout.tank.is_destroyed:
				lookout.drive()
		return
	leaving_hangar = false
	set_physics_process(false)
	mode.player.health.invulnerable = false
	mode.world.start_battle_audio()
	mode.message.emit(mode._objective_line(),true)
	for tank in patrols:
		if not is_instance_valid(tank) or tank.is_destroyed:
			continue
		tank.weapon.authorized = true
		tank.drive_input = Vector2.ZERO
		tank.concealed_from_instruments = false
		tank.refresh_highlight()
		tank.get_node("AIBrain").process_mode = Node.PROCESS_MODE_INHERIT
