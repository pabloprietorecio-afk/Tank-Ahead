extends Node
## Exercise the same loading screen, results buttons and SDK callbacks used on Android.
class TestAds extends Admob:
	var loaded := false
	var shown := 0
	func get_consent_status() -> UserConsent:
		return UserConsent.new("NOT_REQUIRED")
	func load_rewarded_ad(_request: LoadAdRequest = null) -> void:
		pass
	func is_interstitial_ad_loaded() -> bool:
		return false
	func is_rewarded_ad_loaded() -> bool:
		return loaded
	func show_rewarded_ad(_id: String = "") -> void:
		shown += 1
		loaded = false

const Goals := preload("res://levels/modes/mission_objectives.gd")
const Folder := preload("res://ui/mission_folder.gd")
var sdk := TestAds.new()
var info := AdInfo.new({"ad_id":"test"})
var arena: Node
var clock: int
var start_ms: int

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func wait_offer() -> void:
	var hud: Hud = arena._hud
	var deadline := Time.get_ticks_msec() + 90000
	while not is_instance_valid(hud._continue_overlay) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert(is_instance_valid(hud._continue_overlay) and not hud._end_panel.visible)
	await get_tree().process_frame


func offer() -> Button:
	var hud: Hud = arena._hud
	var button := hud._continue_yes
	assert(button.text == Loc.t("SÍ") and hud._continue_no.text == Loc.t("NO"))
	assert(button.icon != null and hud._continue_no.icon != null and button.icon != hud._continue_no.icon)
	assert(button.size.x >= 236 and button.size.y >= 94 and hud._continue_no.size == button.size)
	assert(button.disabled or sdk.loaded)
	sdk.loaded = true
	Ads._loaded_r_id = info.get_ad_id()
	Ads.changed.emit()
	assert(not button.disabled)
	button.pressed.emit()
	return button

func reward() -> void:
	offer()
	Ads._on_reward_earned(AdInfo.new({"ad_id":"other"}),null)
	assert(not Ads._earned)
	Ads._on_reward_earned(info,null)
	assert(arena._mode.is_over)
	Ads._on_rewarded_closed(info)
	assert(not arena._mode.is_over and not get_tree().paused)
	Ads._on_reward_earned(info,null)
	assert(not arena._mode.revive_after_reward())

func wait_load() -> void:
	while Loading.current != null or get_tree().paused:
		await get_tree().process_frame

func run() -> void:
	var tree := get_tree()
	# Keep the fixture alive when the loader replaces the initial scene.
	tree.current_scene = null
	Ads._admob = sdk
	Ads.state = Ads.State.READY
	GameSession.mode = GameSession.Mode.STORY
	GameSession.debug_seed = 69
	GameSession.skip_intro = true
	var args := OS.get_cmdline_user_args()
	var kind := args[0] if args.size() else "base_alert"
	var found := false
	for side in [Fronts.Faction.ALLIES, Fronts.Faction.AXIS]:
		for front in [Fronts.Id.NORMANDY,Fronts.Id.AFRICA,Fronts.Id.KURSK]:
			GameSession.faction = side
			GameSession.front_choice = front
			var list := GameSession.missions()
			for i in list.size():
				if list[i]["type"] == kind:
					GameSession.mission_index = i
					found = true
					break
			if found:
				break
		if found:
			break
	assert(found)
	clock = Time.get_ticks_msec()
	Loading.open(tree,"res://levels/arena.tscn","test")
	await wait_load()
	start_ms = Time.get_ticks_msec()-clock
	arena = tree.current_scene
	var mode: StoryMode = arena._mode
	assert(mode.kind == kind and arena.can_retry_in_place())
	await check_goals(mode,0)
	if kind == "sabotage":
		check_sabotage_parts()
	var points := 340
	mode.score = points
	var tank := mode.player
	var at := tank.global_position + Vector3(3,0,2)
	tank.global_position = at
	var foot = mode.base_alert
	var runner_at := Vector3.ZERO
	if foot:
		runner_at = foot.runner.global_position
	if kind == "rescue":
		for i in 3:
			mode.rescue._lose(mode.rescue.crew[i])
	if kind == "infiltration":
		mode._phase = StoryMode.InfiltrationPhase.CONTACT
		mode._shot_pending = true
		mode._general.hide()
		mode._general_hitbox.collision_layer = 0
	if kind == "sink":
		for ship: Ship in mode._fleet:
			ship._leg = ship.course.size()
			ship._sail(.01)
			if mode.is_over:
				break
	if kind == "rail_escort":
		mode.convoy.integrity = 0
		mode._tick_escort(.01)
	if kind == "recon":
		mode.recon_seconds = 0
	if kind == "night_route":
		mode.night.caught = true
	if not mode.is_over and not foot and kind != "rail_escort":
		tank.health.invulnerable = false
		tank.health.apply_damage(100000.0)
	if not mode.is_over:
		mode.finish(false,"test","test")
	assert(mode.can_continue() and tree.paused)
	await wait_offer()
	var hud: Hud = arena._hud
	assert(hud._continue_yes.disabled and hud._continue_clock.seconds == 6)
	var digits: Array[Texture2D] = []
	for n in range(6, 0, -1):
		hud._continue_clock.show_seconds(n)
		var plate := hud._continue_clock.texture
		assert(hud._continue_clock.seconds == n and plate != null and not digits.has(plate))
		digits.append(plate)
	hud._continue_clock.show_seconds(6)
	if args.has("--shots"):
		sdk.loaded = true
		Ads._loaded_r_id = info.get_ad_id()
		Ads.changed.emit()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/ats-arcade-continuar.png")
	reward()
	assert(mode.score == points and not is_instance_valid(hud._continue_overlay))
	if foot:
		assert(foot.on_foot and foot.eyes.current and not foot.has_plans and foot.runner.global_position == runner_at)
		foot.runner.position = foot.PLAN_TABLE + Vector3(0,foot.Office.FLOOR,1)
		foot.take_plans()
		assert(foot.has_plans)
		await check_goals(mode,1)
	else:
		assert(not tank.is_destroyed and tank.health.fraction() == 1 and tank.global_position.is_equal_approx(at))
		if kind == "rescue":
			assert(mode.rescue.lost == 2)
		if kind == "infiltration":
			assert(mode._general.visible and not mode._shot_pending)
		if kind == "sink":
			for ship: Ship in mode._fleet:
				assert(not ship.has_escaped and ship.is_visible_in_tree())
		if kind == "rail_escort":
			assert(mode.convoy.integrity > 0)
		if kind == "recon":
			assert(mode.recon_seconds > 0)
		if kind == "night_route":
			assert(not mode.night.caught)
	if kind in ["sabotage","destroy","liberate"]:
		var second: Destructible = mode._objectives[1]
		second.take_hit(200000)
		var rows := Goals.rows(mode.mission,mode.recon_sign,mode)
		assert(rows[1].done and not rows[0].done)
		await check_goals(mode,1)
	mode.finish(false, "test", "test")
	assert(not mode.can_continue() and not mode.revive_after_reward())
	await tree.create_timer(1.3, true).timeout
	assert(hud._end_panel.visible and not is_instance_valid(hud._continue_overlay))
	if args.has("arcade"):
		await check_arcade()
	if args.has("restart"):
		await check_restart()
	# Terminar esta corrutina y soltar sus referencias a nodos de la partida
	# antes de desmontar el árbol y cerrar el motor.
	_finish_test.call_deferred(kind)


func _settle_real_time(milliseconds: int) -> void:
	var until := Time.get_ticks_msec() + milliseconds
	while Time.get_ticks_msec() < until:
		# La espera de cierre no debe saturar el runner headless ni agotar
		# el número de cuadros virtuales antes de que transcurra tiempo real.
		OS.delay_msec(1)
		await get_tree().process_frame


func _finish_test(kind: String) -> void:
	var tree := get_tree()
	# --fixed-fps acelera los temporizadores virtuales: debemos dejar que el
	# ResourceLoader y el audio completen su limpieza en tiempo de reloj real.
	await _settle_real_time(500)
	assert(Loading.current == null and Loading._pending.is_empty())
	for child: Node in tree.root.get_children():
		assert(not child is Loading)
	if is_instance_valid(tree.current_scene):
		var old_scene := tree.current_scene
		tree.current_scene = null
		old_scene.queue_free()
	arena = null
	Ads._admob = null
	var shown := sdk.shown
	sdk.free()
	await _settle_real_time(500)
	print("MISSION_RETRY_OK ",kind," shows=",shown)
	tree.quit.call_deferred()

func check_arcade() -> void:
	Premium.set_premium(true)
	arena._hud._restart()
	await wait_load()
	var hud: Hud = arena._hud
	var mode: StoryMode = arena._mode
	mode.finish(false, "test", "test")
	await wait_offer()
	assert(not hud._continue_yes.disabled and hud._continue_timer.wait_time == Hud.CONTINUE_SECONDS)
	var ads_before := sdk.shown
	hud._continue_yes.pressed.emit()
	assert(sdk.shown == ads_before and not mode.is_over and not get_tree().paused)
	mode.finish(false, "test", "test")
	assert(not mode.can_continue())
	hud._restart()
	await wait_load()
	mode = arena._mode
	hud = arena._hud
	mode.finish(false, "test", "test")
	await wait_offer()
	hud._continue_no.pressed.emit()
	assert(mode.is_over and hud._end_panel.visible and not is_instance_valid(hud._continue_overlay))
	hud._restart()
	await wait_load()
	mode = arena._mode
	hud = arena._hud
	mode.finish(false, "test", "test")
	await wait_offer()
	await hud._continue_timer.timeout
	assert(mode.is_over and hud._end_panel.visible and not is_instance_valid(hud._continue_overlay))
	hud._restart()
	await wait_load()
	Premium.set_premium(false)
	mode = arena._mode
	hud = arena._hud
	mode.finish(false, "test", "test")
	await wait_offer()
	offer()
	assert(hud._continue_timer.is_stopped())
	Ads._on_rewarded_closed(info)
	await get_tree().create_timer(1.7, true, false, true).timeout
	assert(mode.is_over and hud._end_panel.visible and not is_instance_valid(hud._continue_overlay))
	print("PASS arcade one continuation, Premium ad-free, No, expiry, unearned ad, restart")

func check_sabotage_parts() -> void:
	for kind: String in Goals.BUILDINGS:
		var props := Node3D.new()
		arena.add_child(props)
		var parts := StructureFactory.build(kind,props,Vector3.ZERO,0)
		var names := Goals.targets({"type":"sabotage","target":kind})
		assert(names.size() == parts.size()+3)
		for i in parts.size():
			assert(parts[i].objective_name == names[i])
		props.free()

func check_goals(mode: StoryMode, complete: int) -> void:
	var hud: Hud = arena._hud
	var rows := Goals.rows(mode.mission,mode.recon_sign,mode)
	assert(not rows.is_empty())
	var preview := Goals.rows(mode.mission,mode.recon_sign)
	assert(preview.size() == rows.size())
	var checked := 0
	var first := -1
	for i in rows.size():
		assert(rows[i].title == preview[i].title and not preview[i].done)
		if rows[i].done:
			checked += 1
		elif first < 0:
			first = i
	assert(checked == complete and first >= 0)
	var guide := hud._mission_guidance
	hud._guidance_sample = 0
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not hud._objective_banner.visible and guide.is_visible_in_tree())
	if guide.confirming():
		assert(complete > 0 and guide._distance.modulate.a == 0.0)
		guide.advance_confirmation(guide.CONFIRM_SECONDS)
	assert(guide._goal.text == rows[first].title)
	assert(guide.size == guide.PLATE_SIZE)
	if mode.kind in ["recon","defend"] or (mode.kind == "base_alert" and complete == 0):
		assert(guide._bearing.x < 0 and guide._distance.text.is_empty() and not guide._divider.visible)
	if mode.kind in ["rescue","breakthrough","boss","night_route"] or (mode.kind == "base_alert" and complete == 1):
		assert(guide._bearing.x >= 0 and guide._distance.text.ends_with(" m"))
	hud._orders_button.pressed.emit()
	assert(get_tree().paused and hud._orders_overlay.is_visible_in_tree())
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not guide.visible)
	var boxes := []
	for control in hud._orders_overlay.find_children("*","Control",true,false):
		if control is Folder.ObjectiveMark:
			boxes.append(control)
	assert(boxes.size() == rows.size())
	for i in rows.size():
		assert(boxes[i].checked == rows[i].done)
	if OS.get_cmdline_user_args().has("--shots") and complete == 1:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/ats-menu-shots/objetivos-fuga.png")
	hud._close_orders()
	hud._tick_goal_banner(.01)
	if OS.get_cmdline_user_args().has("--shots") and complete == 1:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/ats-menu-shots/aviso-fuga.png")
	hud._tick_goal_banner(3.05)
	hud._tick_goal_banner(.21)
	assert(not hud._objective_banner.visible)

func check_restart() -> void:
	var shell: Dictionary = arena._shell.duplicate()
	var land: Dictionary = arena._scenery_nodes.duplicate()
	var boundaries: Array = arena._obstacle_rects.duplicate()
	var old_hull: int = arena._player.get_instance_id()
	var office: int = arena._office.get_instance_id() if arena._office else 0
	var weak_arena: WeakRef = weakref(arena)
	clock = Time.get_ticks_msec()
	arena._hud._restart()
	await wait_load()
	var warm_ms := Time.get_ticks_msec()-clock
	assert(get_tree().current_scene == arena and arena._shell == shell and arena._scenery_nodes == land)
	assert(not is_instance_id_valid(old_hull) and arena._mode.score == 0 and not arena._mode.is_over)
	if office:
		assert(arena._office.get_instance_id() == office and not arena._mode.base_alert.has_plans)
	assert(arena._obstacle_rects == boundaries and arena._player.health.fraction() == 1)
	print("RETRY_BENCH ",arena._mode.kind," cold_ms=",start_ms," clean_ms=",warm_ms)
	if not arena._destructibles.is_empty():
		var prop: Destructible
		for ref: WeakRef in arena._destructibles:
			prop = ref.get_ref()
			if not prop.indestructible:
				break
		assert(not prop.indestructible)
		prop.take_hit(200000)
		clock = Time.get_ticks_msec()
		arena._hud._restart()
		await wait_load()
		var repaired_ms := Time.get_ticks_msec()-clock
		assert(arena._shell == shell and arena._scenery_nodes != land and arena._obstacle_rects == boundaries)
		for ref: WeakRef in arena._destructibles:
			assert(ref.get_ref().health == ref.get_ref().max_health)
		print("RETRY_REPAIRED_MS ",repaired_ms)
	GameSession.mission_index = (GameSession.mission_index + 1) % GameSession.missions().size()
	assert(not arena.can_retry_in_place())
	arena._hud._to_menu()
	# La vuelta al menú carga en un hilo; tres cuadros ya no garantizan el cambio.
	await wait_load()
	assert(weak_arena.get_ref() == null)
	assert(get_tree().current_scene != null and get_tree().current_scene.scene_file_path == Loading.MENU)
	assert(Loading.last_report.begins_with("OK | main_menu.tscn"))
