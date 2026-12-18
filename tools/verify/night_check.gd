extends Node
func _ready() -> void:
	run.call_deferred()

func run() -> void:
	GameSession.mode=GameSession.Mode.STORY
	GameSession.faction=Fronts.Faction.ALLIES
	GameSession.front_choice=Fronts.Id.NORMANDY
	GameSession.skip_intro=true
	var args:=OS.get_cmdline_user_args()
	if args.has("africa"):
		GameSession.front_choice = Fronts.Id.AFRICA
	elif args.has("kursk"):
		GameSession.front_choice = Fronts.Id.KURSK
	if args.has("landscape"):
		GameSession.debug_weather = Weather.Kind.SUNNY
	GameSession.debug_seed = int(args[1]) if args.size() > 1 and args[1].is_valid_int() else 69
	GameSession.mission_index=int(args[0]) if args.size()>0 else 9
	if args.has("fog"):
		var campaign := GameSession.missions()
		for index in campaign.size():
			if campaign[index].type == "night_route":
				GameSession.mission_index = index
				break
		assert(GameSession.current_mission().type == "night_route")
	var arena:=preload("res://levels/arena.tscn").instantiate()
	add_child(arena)
	var mode: StoryMode=arena.get_node("GameMode")
	while mode.player==null or arena._hud==null:
		await get_tree().process_frame
	for i in 12:
		await get_tree().physics_frame
	if args.has("landscape"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/hist-front-%d-%d.png" % [GameSession.front, GameSession.mission_index])
	arena._hud._orders_button.pressed.emit()
	assert(get_tree().paused and arena._hud._orders_overlay.visible)
	if args.has("capture"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/recon-folder.png")
	var resume: Button
	for button: Button in arena._hud._orders_overlay.find_children("*","Button",true,false):
		if button.text == Loc.t("CONTINUAR"):
			resume = button
			break
	assert(is_instance_valid(resume))
	resume.pressed.emit()
	assert(not get_tree().paused and arena._hud._orders_overlay == null)
	if mode.kind == "infiltration":
		assert(mode._column.size() == 4 and arena._hud._suspicion_label.visible)
		assert(mode._column[3].position.z < mode._column[2].position.z and mode._column[2].position.z < mode._column[0].position.z)
		mode._column[0].position.z = 9
		mode.player.position = Terrain.on_ground(Vector3(0,0,24))
		mode._tick_infiltration(0.1)
		assert(mode._phase == StoryMode.InfiltrationPhase.SEARCH)
		assert(mode.player.position.distance_to(mode._general.position) > 85)
		mode.player.set_binoculars(true)
		mode.player.camera.global_position = mode.player.position + Vector3.UP * 2.5
		mode.player.camera.look_at(mode._general.position + Vector3.UP)
		mode._tick_infiltration(0.1)
		assert(mode._phase == StoryMode.InfiltrationPhase.CONTACT)
		assert(mode._right_guards.size() == 2)
		arena._hud._tank_zoom.value = 10
		assert(is_equal_approx(tan(deg_to_rad(Tank.NORMAL_FOV/2))/tan(deg_to_rad(mode.player.camera.fov/2)),10))
		var aim := mode._general.position + Vector3.UP * .85
		if args.has("miss"):
			aim += Vector3.UP * 20
		elif args.has("armor"):
			aim = mode._commander.position + Vector3.UP
		mode.player.muzzle.look_at(aim)
		assert(mode.player.weapon.fire())
		for frame in 220:
			await get_tree().physics_frame
			if mode.is_over or mode._phase == StoryMode.InfiltrationPhase.ESCAPE:
				break
		if args.has("miss") or args.has("armor"):
			assert(mode.is_over and not mode._general.visible and mode._phase == StoryMode.InfiltrationPhase.CONTACT)
			print("PASS general escaped ",args)
			get_tree().quit()
			return
		assert(mode._phase == StoryMode.InfiltrationPhase.ESCAPE and not mode._general.visible)
		for guard in mode._column + mode._right_guards:
			assert(guard.get_node("AIBrain").forced_target == mode.player)
	if mode.kind == "rescue":
		var party = mode.rescue
		assert(mode.player.position.distance_to(party.DOOR) > 240)
		var initial := mode.alive
		mode.player.position = party.DOOR + Vector3(0,0,100)
		party.tick(0.1)
		assert(mode.alive == initial + 2)
		mode.player.position = party.DOOR + Vector3(0,0,8)
		party.tick(0.1)
		assert(mode.alive == initial + 4)
		party.aboard = 3
		party.tick(0.1)
		assert(mode.alive == initial + 6)
	if mode.kind == "recon":
		var target := mode._commander
		var point := target.position + Vector3.UP * 1.6
		assert(mode.player.position.distance_to(target.position) > 160)
		var flank := signf(target.position.x)
		print("Recon flank ", flank)
		var tower := mode.recon_tower
		var camera := tower.optics
		assert(camera.current and camera.global_position.y > 8 and not mode.player.weapon.fire())
		assert(not target.is_in_group(&"radar_marks") and not target.is_in_group(&"tanks"))
		camera.look_at(point)
		assert(not mode.can_mark_recon())
		if args.has("capture"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/recon-torre-inicio.png")
		var slider := arena._hud._scope_zoom as VSlider
		slider.value = 10.1
		var mid := camera.fov
		slider.value = 24
		assert(camera.fov < mid and tower.magnification == 24)
		assert(mode.can_mark_recon())
		if args.has("capture"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/recon-torre-zoom.png")
		mode.mark_recon()
		assert(mode.recon_marked and not target.health.invulnerable)
		assert(mode.player.camera.current and mode.player.weapon.authorized)
		assert(target.is_in_group(&"radar_marks") and target.get_meta("radar_shape") == "diamond")
		var brain: AIBrain = target.get_node("AIBrain")
		assert(brain.focus_objective and brain.objective == mode._recon_exit)
		assert(target.position.distance_to(mode.player.position) < brain.objective.distance_to(mode.player.position))
		if args.has("escape"):
			target.position = mode._recon_exit
			mode._process(0.01)
			assert(mode.is_over and not GameSession.mission_completed(GameSession.mission_index))
	if mode.kind == "rail_escort" and args.has("shells"):
		var raider := mode._raiders[0]
		mode.convoy.set_physics_process(false)
		mode.convoy.position.z = 100
		mode.player.position = Vector3(-12,0,85)
		raider.position = Vector3(RailConvoy.RAIL_X+29,0,100)
		raider.rotation.y = PI/2
		var shots := [0]
		raider.weapon.fired.connect(func(): shots[0] += 1)
		for frame in 640:
			await get_tree().physics_frame
			if mode.convoy.integrity < 100:
				break
		print("Convoy hit: ",shots[0]," shots, ",mode.convoy.integrity,"%")
		assert(shots[0] > 0 and mode.convoy.integrity < 100 and mode.convoy.integrity > 95)
		var hp := mode.convoy.integrity
		mode.convoy.take_hit(30,mode.player)
		assert(mode.convoy.integrity == hp)
		print("PASS live train attack")
		get_tree().quit()
		return
	if mode.kind == "rail_escort" and args.has("post"):
		var gun := mode.convoy.battery
		assert(gun.on_train and gun.get_parent() == mode.convoy and AaBattery.active == null)
		mode.convoy.integrity = 47.0
		var controls: TouchControls = arena._hud.touch
		var origin := Vector2(280,480)
		controls._on_press(2,origin)
		controls._on_drag(2,origin + Vector2(100,0),Vector2(100,0))
		assert(controls.move_vector.x > 0.5)
		mode.player.health.apply_damage(10000)
		assert(mode.player.is_destroyed and not mode.is_over and get_tree().paused)
		var modal: Control = arena._hud.get_node("TrainGunOffer")
		var action := modal.find_children("*","Button",true,false)[0] as Button
		assert(action.text == Loc.t("OCUPAR EL CAÑÓN"))
		action.pressed.emit()
		assert(not get_tree().paused and AaBattery.active == gun and mode.convoy.integrity == 47.0)
		var victim := mode._raiders[0]
		victim.position = gun.global_position + Vector3(17, -RailConvoy.DECK_TOP, 0)
		victim.drive_input = Vector2.ZERO
		mode.convoy.set_physics_process(false)
		gun.aim(angle_difference(gun._aim_yaw,-PI/2),-0.09)
		for frame in 110:
			await get_tree().physics_frame
		assert(gun.ready() and gun.camera.current)
		assert(controls.move_vector == Vector2.ZERO)
		var heading := gun._yaw
		controls._on_press(7,origin)
		controls._on_drag(7,origin + Vector2(120,0),Vector2(120,0))
		for step in 15:
			await get_tree().process_frame
		assert(angle_difference(heading,gun._yaw) < -0.1)
		controls._on_release(7)
		await get_tree().process_frame
		var released := gun._yaw
		for step in 20:
			await get_tree().process_frame
		assert(is_equal_approx(gun._yaw,released))
		gun.aim(angle_difference(gun._aim_yaw,heading),0)
		arena._hud.touch.fire_held = true
		for frame in 220:
			await get_tree().physics_frame
			if victim.is_destroyed:
				break
		arena._hud.touch.fire_held = false
		assert(gun.shots > 0 and victim.is_destroyed)
		mode.player.position = Vector3(175,0,175)
		mode.convoy.position.z = RailConvoy.END_Z + 0.1
		mode._tick_escort(0.01)
		assert(not mode.is_over and mode.convoy.moving)
		if args.has("loss"):
			mode.convoy.integrity = 0
		else:
			mode.convoy.position.z = RailConvoy.END_Z
		mode._tick_escort(0.01)
		assert(mode.is_over and mode.can_continue() == args.has("loss"))
		assert(GameSession.mission_completed(1) == (not args.has("loss")))
		print("PASS train gun modal, camera, firing, kill, convoy result ", args)
		get_tree().quit()
		return
	if mode.kind == "rail_escort":
		var deployed := mode._raiders.duplicate()
		var expected := 0
		for size in mode.RAID_SIZES:
			expected += GameSettings.batch(size)
		assert(deployed.size() == expected)
		for raider: Tank in deployed:
			assert(raider.visible and raider.get_node("AIBrain").process_mode == Node.PROCESS_MODE_DISABLED)
		for gate: float in mode.RAID_AT_Z:
			mode.convoy.position.z = gate
			mode.player.position = mode.convoy.position + Vector3(8,0,20)
			mode._tick_escort(0.0)
			assert(mode._raiders == deployed and mode.alive == expected)
			for raider: Tank in deployed:
				var active := raider.get_node("AIBrain").process_mode == Node.PROCESS_MODE_INHERIT
				assert(active == (gate <= float(raider.get_meta("departure_z"))))
		mode.convoy.position.z = RailConvoy.START_Z
		var car := mode.convoy.get_node("ProtectedFlatcar") as Marker3D
		for distance in [100, 269, 270, 300, 301]:
			mode.player.position = car.global_position + Vector3(0, 0, -distance)
			mode._tick_escort(0.0)
			assert(mode.is_over == (distance > 300))
			assert(mode.convoy.moving == (distance <= 300))
			if distance <= 300:
				assert(mode._escort_state.begins_with("ACÉRCATE") == (distance >= 270))
	if mode.kind=="night_route":
		while mode.night==null:
			await get_tree().physics_frame
		var night=mode.night
		assert(mode.status_text().contains(Loc.t(StoryMode.NightRoute.ROUTE)))
		assert(arena.get_node("Crickets").stream.loop)
		assert(not arena.has_node("SkyWar") and not arena.has_node("VoiceManager") and not arena.has_node("Ambience"))
		assert(mode.player._engine_sound == null and mode.player._idle_sound == null)
		for guard: Tank in night.patrols:
			assert(guard._engine_sound != null)
		for audio in arena.find_children("*", "AudioStreamPlayer", true, false):
			assert(not audio.playing or audio.name == "Crickets")
		assert(mode.player.position.distance_to(night.exit_position(mode.front))>100)
		assert(night.patrols.size() == 4 and not mode.player.weapon.fire())
		mode.missiles = 1
		mode.strikes = 1
		assert(not mode.fire_missile() and not mode.call_air_strike())
		assert(mode.missiles == 1 and mode.strikes == 1)
		assert(not night.headlights and not arena._hud._headlight_button.active)
		arena._hud._headlight_button.pressed.emit()
		var sign_label: Label3D = night.signs[0]
		mode.player.position = sign_label.global_position + Vector3(0,-2.2,18)
		mode.player.rotation = Vector3.ZERO
		night._update_signs()
		assert(sign_label.visible)
		assert(night.lamps.visible and night.patrols[0].get_node("AIBrain").process_mode==PROCESS_MODE_DISABLED)
		arena._hud._headlight_button.pressed.emit()
		night._update_signs()
		assert(not night.lamps.visible and not sign_label.visible)
		var button := arena._hud._headlight_button as HudIcon
		var touch := arena._hud.touch as TouchControls
		assert(not button.active and not touch.show_fire_control)
		assert(button.get_global_rect().has_point(touch.fire_center()))
		assert(button.global_position.x > touch.size.x * TouchControls.LEFT_ZONE_FRACTION)
		if args.has("patrols"):
			assert(night.enhanced_patrols())
			var near := [INF,INF,INF]
			for frame in 60 * 34:
				await get_tree().physics_frame
				for sign_index in 3:
					var label: Label3D = night.signs[sign_index]
					var guard: Tank = night.patrols[[0,1,3][sign_index]]
					var offset := guard.global_position - label.global_position
					near[sign_index] = minf(near[sign_index],Vector2(offset.x,offset.z).length())
			print("FOG_SIGN_DISTANCES ",near)
			for distance in near:
				assert(distance <= 12.0)
			print("FOG_PATROLS_OK")
			get_tree().quit()
			return
		for guard: Tank in night.patrols:
			assert(guard.concealed_from_instruments)
			guard.position = Vector3(-120,0,-140)
		mode.player.position = Vector3(130,0,-95)
		night.tick(1.0)
		assert(not mode.is_over and night.signs_read == 0 and mode.player.position.z > 80)
		if args.has("caught") or args.has("own-lights"):
			var first: Tank = night.patrols[0]
			for guard: Tank in night.patrols:
				guard.get_node("TankMovement").set_physics_process(false)
			var own_lights := args.has("own-lights")
			first.position = Vector3(0,0,81)
			mode.player.position = Vector3(0,0,120 if own_lights else 106)
			first.rotation.y = 0
			if own_lights:
				button.pressed.emit()
			night.tick(.01)
			assert(not night.caught)
			first.rotation.y = PI
			if own_lights:
				button.pressed.emit()
				night.tick(.01)
				assert(not night.caught and not night._illuminates(first.turret.get_node("PatrolLamp"),mode.player.position + Vector3.UP*1.35))
				button.pressed.emit()
				mode.continuation_grace = 5.0
				night.tick(.01)
				assert(not night.caught)
				mode.continuation_grace = 0.0
			var wall := StaticBody3D.new()
			wall.collision_layer = Tank.LAYER_WORLD
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(12,6,1)
			shape.shape = box
			wall.add_child(shape)
			arena.add_child(wall)
			wall.position = Vector3(0,2,98)
			await get_tree().physics_frame
			night.tick(.01)
			assert(not night.caught)
			wall.position.x = 50
			await get_tree().physics_frame
			night.tick(.01)
			assert(night.caught and mode.player.is_destroyed)
			if night.enhanced_patrols():
				assert(not mode.is_over and night.reveal.detector == first and night.reveal.current)
			var shots := 0
			for audio: AudioStreamPlayer3D in night.find_children("*", "AudioStreamPlayer3D", true, false):
				if audio.stream == Sfx.CANNON:
					assert(audio.playing and audio.bus == AudioSetup.SFX and audio.can_process())
					shots += 1
			assert(shots == 1)
			if night.enhanced_patrols():
				var initial_distance: float = night.reveal.global_position.distance_to(first.turret.global_position)
				for frame in 100:
					if mode.is_over:
						break
					await get_tree().physics_frame
				assert(night.reveal.current and night.reveal.global_position.distance_to(first.turret.global_position) < minf(initial_distance,12))
			assert(mode.is_over and mode.can_continue())
			assert(mode.revive_after_reward() and mode.player.camera.current and not night.caught)
			print("FOG_DETECTION_OK ", "headlights" if own_lights else "beam")
		else:
			mode.player.position = night.signs[1].global_position + Vector3(0,-2.2,24)
			button.pressed.emit()
			night.tick(.8)
			assert(night.signs_read == 0)
			for index in 3:
				mode.player.position = night.signs[index].global_position + Vector3(0,-2.2,20)
				mode.player.rotation = Vector3.ZERO
				night.tick(.3)
				assert(night.signs_read == index)
				night.tick(.4)
				assert(night.signs_read == index+1)
			mode.player.position = night.exit_position(mode.front)
			night.tick(.05)
			assert(mode.is_over and GameSession.mission_completed(GameSession.mission_index))
	print("PASS arena ",GameSession.mission_index+1," ",mode.kind)
	get_tree().quit()
