extends Node3D
## First-person courtyard crossing followed by a handoff to the normal player tank.

const START := Vector3(0, 0, 91)
const SPRINT := 6.8
const BLAST_RADIUS := 3.8
var on_foot := true
var mode: StoryMode
var hud: Hud
var radar: Radar
var touch: TouchControls
var driver: PlayerInputSource
var runner := CharacterBody3D.new()
var eyes := Camera3D.new()
var breath := AudioStreamPlayer.new()
const Lookout := preload("res://levels/modes/base_alert_patrol.gd")
var lookouts: Array[Lookout] = []
var patrols: Array[Tank] = []
var orders := Label.new()
var pause_button := Button.new()
var distance_display := -1
var alarm_light := OmniLight3D.new()
var alarm_phase := 0.0
var marker := MeshInstance3D.new()
var next_bomb := 0.6
var fuse := 0.0
var hits := 0
var stride := 0.0
var exertion := 0.0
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
	var barracks := preload("res://levels/modes/barracks.gd").new()
	barracks.position = Vector3(0,0,92)
	add_child(barracks)
	_shelter(Vector3(0,0,-30), 9, 10, 7, 1, "HANGAR  02")
	alarm_light.position = Vector3(0, 2.85, 86.4)
	alarm_light.light_color = Color("#ff3921")
	alarm_light.omni_range = 9
	add_child(alarm_light)
	for side: int in [-1, 1]:
		# Timber revetments along the perimeter leave gaps between patrol lanes.
		for z: int in [-4,29,62]:
			var cover := Vector3(24.8*side,1.12,z)
			_solid(cover,Vector3(1.0,2.24,15),Color("#77654f"),4)
			for offset: int in [-6,-2,2,6]:
				StructureFactory._box(self,Vector3(.32,2.38,.26),cover+Vector3(side*.53,.04,offset),Color("#514b3c"),4)
		for z: int in [5, 43, 74]:
			var x := side * (11.0 if z == 43 else 16.0)
			_solid(Vector3(x,0.8,z), Vector3(4,1.6,2), Color("#655640"), 4)
			_solid(Vector3(x+side*.85,1.98,z), Vector3(1.85,.76,1.75), Color("#756046"), 4)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.7
	capsule.radius = 0.36
	var shape := CollisionShape3D.new()
	shape.position.y = .85
	shape.shape = capsule
	runner.collision_layer = 0
	runner.collision_mask = Tank.LAYER_WORLD | Tank.LAYER_TANK | Tank.LAYER_BOUNDARY
	runner.add_child(shape)
	runner.position = Terrain.on_ground(START)
	add_child(runner)
	eyes.position.y = 1.64
	eyes.fov = 77
	runner.add_child(eyes)
	eyes.make_current()
	breath.stream = preload("res://assets/audio/running_breath.ogg")
	breath.bus = AudioSetup.SFX
	breath.volume_db = -52
	add_child(breath)
	breath.finished.connect(breath.play)
	breath.play()
	var disk := CylinderMesh.new()
	disk.top_radius = BLAST_RADIUS
	disk.bottom_radius = BLAST_RADIUS
	disk.height = .045
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1,.24,.055,.5)
	marker.mesh = disk
	marker.material_override = mat
	add_child(marker)
	marker.hide()
	for point: Vector2 in [Vector2(-13,62), Vector2(14,29), Vector2(-14,-4)]:
		var enemy := mode._spawn_enemy(point)
		enemy.rotation.y = -PI/2 if point.x < 0 else PI/2
		enemy.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
		enemy.drive_input.y = .48
		lookouts.append(Lookout.new(enemy,patrols.size()*2.1))
		patrols.append(enemy)
	driver.set_process(false)
	mode.player.weapon.authorized = false
	mode.player.health.invulnerable = true
	touch.reset_contacts()
	touch.show_fire_control = false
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
			_leave_foot_view())
	Sfx.play_2d(self, preload("res://assets/audio/air_raid_siren.ogg"), -10)
	set_physics_process(true)

func _notification(what: int) -> void:
	if mode == null or not on_foot:
		return
	if what == NOTIFICATION_PAUSED:
		pause_button.hide()
		orders.hide()
	elif what == NOTIFICATION_UNPAUSED:
		hud.hide()
		pause_button.show()
		orders.show()

func _solid(at: Vector3, size: Vector3, color: Color, pattern: int) -> void:
	var solid := StaticBody3D.new()
	solid.position = at
	add_child(solid)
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
	if not on_foot or mode.is_over:
		return
	alarm_phase = fmod(alarm_phase + delta*5.2, TAU)
	alarm_light.light_energy = .4 + 2.8 * maxf(0, sin(alarm_phase))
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
	runner.velocity = move * SPRINT
	runner.move_and_slide()
	runner.position.x = clampf(runner.position.x,-31,31)
	runner.position.z = clampf(runner.position.z,-45,103)
	runner.position.y = Terrain.height(runner.position.x,runner.position.z)
	var distance := runner.position.distance_to(before)
	stride += distance * 2.65
	var effort := clampf(distance / maxf(.001,delta * SPRINT),0,1)
	exertion = move_toward(exertion,effort,delta * (.9 if effort > exertion else .45))
	breath.volume_db = linear_to_db(maxf(.001,exertion*.85))
	breath.pitch_scale = .9 + exertion*.18
	eyes.position.y = 1.64 + sin(stride)*.042*effort
	var to_tank := runner.position.distance_to(mode.player.position)
	var meters := ceili(to_tank)
	if meters != distance_display:
		distance_display = meters
		orders.text = "%s  ·  %d m" % [Loc.t("ALCANZA EL HANGAR"), meters]
		if hits > 0:
			orders.text += "  ·  " + Loc.t("HERIDO")
	if to_tank < 5:
		for lookout in lookouts:
			lookout.stop()
		climbing = 0
		climb_start = eyes.global_position
		breath.stop()
		marker.hide()
		orders.text = Loc.t("SUBIENDO AL TANQUE")
		return
	for tank in patrols:
		if absf(tank.position.x) > 22:
			tank.drive_input.y = signf(tank.position.x * tank.basis.z.x) * .48
		if tank.position.distance_to(runner.position) < 3.0:
			_fail()
			return
	for lookout in lookouts:
		if lookout.tick(delta,eyes.global_position):
			_wound()
			if mode.is_over:
				return
	_bombard(delta,move)

func _bombard(delta: float, direction: Vector3) -> void:
	if marker.visible:
		fuse -= delta
		marker.scale.x = .92 + .08 * sin(fuse*16)
		marker.scale.z = marker.scale.x
		if fuse <= 0:
			marker.hide()
			Fx.on(self).explosion(marker.position,1.25)
			Sfx.play_at(self,Sfx.EXPLOSION,marker.position,-3)
			if runner.position.distance_to(marker.position) < BLAST_RADIUS:
				_wound()
		return
	next_bomb -= delta
	if next_bomb > 0:
		return
	next_bomb = 2.3
	fuse = 2.5
	var target := runner.position + direction * SPRINT * 1.6
	target.z = clampf(target.z,-16,82)
	marker.position = Terrain.on_ground(target,.08)
	marker.show()
	Sfx.play_at(self,Sfx.BOMB_WHISTLE,marker.position,-7)

func _wound() -> void:
	hits += 1
	distance_display = -1
	if hits >= 2:
		_fail()

func _fail() -> void:
	mode.finish(false,Loc.t("MISIÓN FRACASADA"),Loc.t("NO HAS LLEGADO AL HANGAR"))

func _leave_foot_view() -> void:
	on_foot = false
	for lookout in lookouts:
		lookout.stop()
	alarm_light.hide()
	set_physics_process(false)
	marker.hide()
	breath.stop()
	orders.hide()
	pause_button.hide()
	touch.exclusions.erase(pause_button)
	touch.reset_contacts()
	mode.player.camera.make_current()
	mode.player.weapon.authorized = true
	mode.player.health.invulnerable = false
	driver.set_process(true)
	touch.show_fire_control = true
	hud.show()
	radar.show()
	for tank in patrols:
		tank.drive_input = Vector2.ZERO
		if not mode.is_over:
			tank.get_node("AIBrain").process_mode = Node.PROCESS_MODE_INHERIT
