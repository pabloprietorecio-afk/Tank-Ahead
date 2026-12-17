extends Control
## Ejecutar en un perfil temporal vacío; este escenario escribe partidas ficticias.

const FUGA := 13
const CARPIQUET := 2

func _ready() -> void:
	run.call_deferred()

func _profile() -> void:
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.clear_reward_unlock()
	GameSettings.ensure_loaded()
	Loc.apply("es")

func _save(total: int, convoy: bool, all_inserted: bool, merits: int = -1) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("campaign", "f0_c0", total)
	for id: int in GameSession.INSERTED_MISSIONS:
		cfg.set_value("campaign", GameSession.inserted_key(id, Fronts.Id.NORMANDY), all_inserted or (id == 1 and convoy))
	if merits >= 0:
		cfg.set_value("ranks", "merits", merits)
	assert(cfg.save(GameSession.PROGRESS_PATH) == OK)
	return cfg

func run() -> void:
	if OS.get_environment("ATS_MISSION_ORDER_TEST") != "1" or FileAccess.file_exists(GameSession.PROGRESS_PATH) or FileAccess.file_exists(Premium.PATH):
		push_error("La prueba requiere un perfil temporal vacío (ATS_MISSION_ORDER_TEST=1).")
		get_tree().quit(4)
		return
	_profile()
	var order := GameSession.story_order()
	assert(order == [0,1,13,2,3,4,5,6,7,8,9,10,11,12])
	assert(GameSession.missions()[FUGA].title == "FUGA CON LOS PLANOS")
	assert(GameSession.missions()[CARPIQUET].title == "EL AERÓDROMO DE CARPIQUET")
	for pair in [[0,1],[1,FUGA],[FUGA,CARPIQUET],[CARPIQUET,3],[11,12],[12,14]]:
		GameSession.mission_index = pair[0]
		assert(GameSession.next_story_index() == pair[1],str(pair))
	assert(GameSession._reward_key(FUGA) == "f0_c0_m8")
	for id in order:
		var free: bool = id < Premium.FREE_MISSIONS_PER_FRONT or id == FUGA
		assert(Premium.mission_is_free(id) == free)
		assert(Premium.mission_locked(id) == not free)
		assert(GameSession.mission_locked(id) == not free)

	# Todo Normandía completado en el orden antiguo, sin la nueva bandera.
	var old := _save(14,true,true,1670)
	old.set_value("mission_stars", "f0_c0_m8", 1)
	assert(old.save(GameSession.PROGRESS_PATH) == OK)
	for id in order:
		assert(GameSession.mission_completed(id))
	assert(GameSession.completed_missions() == 14 and Ranks.missions_won() == 14)
	assert(GameSession.mission_stars(FUGA) == 1)
	assert(GameSession.mark_mission_completed(FUGA) == 0 and Ranks.merits() == 1670)
	var legacy_cloud := PlayLink.pack()
	var unpacked := PlayLink.unpack(legacy_cloud)
	assert(unpacked.campaign.f0_c0 == 14 and not unpacked.campaign.has(GameSession.FUGA_EARLY_KEY))
	assert(PlayLink.restore(legacy_cloud))
	assert(GameSession.mission_completed(FUGA) and GameSession.completed_missions() == 14)

	# Nuevo y jugador con las dos primeras completadas: mismo acceso a Carpiquet.
	_save(0,false,false)
	assert(not GameSession.mission_available(FUGA) and not GameSession.mission_available(CARPIQUET))
	# Entrar por una pantalla Premium antigua no salta la progresión de un perfil nuevo.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fresh_menu := preload("res://levels/main_menu.tscn").instantiate()
	add_child(fresh_menu)
	fresh_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fresh_menu._page_premium(FUGA)
	assert(not fresh_menu._showing_premium and not is_instance_valid(fresh_menu._mission_desk))
	assert(is_instance_valid(fresh_menu.atlas) and fresh_menu.atlas.index == 2)
	fresh_menu.queue_free()
	await get_tree().process_frame
	_save(2,true,false,400)
	assert(GameSession.mission_available(FUGA) and GameSession.mission_available(CARPIQUET))
	# Al terminar la #2, la siguiente se abre por el parte, sin la pantalla Premium.
	GameSession.mission_index = 1
	var following := GameSession.next_story_index()
	assert(following == FUGA and not GameSession.mission_locked(following))
	GameSession.mission_index = following
	GameSession.menu_page = "briefing"
	var continue_menu := preload("res://levels/main_menu.tscn").instantiate()
	add_child(continue_menu)
	continue_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	assert(is_instance_valid(continue_menu._mission_desk) and not continue_menu._showing_premium)
	assert(continue_menu._subtitle.text == "MISIÓN 3 — FUGA CON LOS PLANOS")
	# Se comprueba también la ruta antigua, y que sigue existiendo el Premium normal.
	continue_menu._page_premium(FUGA)
	assert(is_instance_valid(continue_menu._mission_desk) and not continue_menu._showing_premium)
	continue_menu._page_premium(4)
	assert(continue_menu._showing_premium)
	continue_menu.queue_free()
	await get_tree().process_frame
	assert(GameSession.mission_stars(FUGA) == 0 and not GameSession.mission_completed(FUGA))
	assert(GameSession.mark_mission_completed(FUGA) == Ranks.MISSION)
	assert(GameSession.mark_mission_completed(FUGA) == 0)
	assert(GameSession.mission_completed(FUGA) and not GameSession.mission_completed(CARPIQUET))
	assert(GameSession.completed_missions() == 3 and Ranks.missions_won() == 3 and Ranks.merits() == 500)
	var reloaded := ConfigFile.new()
	assert(reloaded.load(GameSession.PROGRESS_PATH) == OK)
	assert(reloaded.get_value("campaign","f0_c0") == 2)
	assert(reloaded.get_value("campaign",GameSession.FUGA_EARLY_KEY) == 1)
	assert(GameSession.mission_stars(FUGA,reloaded) == 0)
	var new_cloud := PlayLink.pack()
	unpacked = PlayLink.unpack(new_cloud)
	assert(unpacked.campaign[GameSession.FUGA_EARLY_KEY] == 1 and unpacked.campaign.f0_c0 == 2)
	assert(PlayLink.restore(new_cloud) and GameSession.completed_missions() == 3)
	unpacked.campaign[GameSession.FUGA_EARLY_KEY] = 2
	assert(PlayLink.unpack(JSON.stringify(unpacked)).is_empty())

	# Carpiquet se gana a continuación normalmente y no pisa la Fuga.
	assert(GameSession.mark_mission_completed(CARPIQUET) == Ranks.MISSION)
	assert(GameSession.mission_completed(FUGA) and GameSession.mission_completed(CARPIQUET))
	assert(GameSession.completed_missions() == 4 and Ranks.merits() == 600)
	assert(GameSession.mission_stars(FUGA) == 0)
	assert(reloaded.load(GameSession.PROGRESS_PATH) == OK)
	reloaded.set_value("mission_stars","f0_c0_m8",1)
	assert(reloaded.save(GameSession.PROGRESS_PATH) == OK)
	assert(GameSession.mission_stars(FUGA) == 1 and GameSession.mission_stars(CARPIQUET) == 0)

	# La lista real prueba el orden y la marca del mismo ID que lee el guardado.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameSession.mission_index = FUGA
	var menu := preload("res://levels/main_menu.tscn").instantiate()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu._page_missions()
	for frame in range(4):
		await get_tree().process_frame
	var atlas = menu.atlas
	assert(atlas.index == 2)
	var fuga := atlas.mission_rows.get_child(2) as CheckBox
	var campo := atlas.mission_rows.get_child(3) as CheckBox
	assert(fuga.button_pressed and not campo.button_pressed)
	assert((fuga.get_node("MissionCaption") as Label).text.contains("3. FUGA CON LOS PLANOS"))
	assert((campo.get_node("MissionCaption") as Label).text.contains("4. EL AERÓDROMO DE CARPIQUET"))
	assert(fuga.get_node("CompletionInk").star_count == 1)
	assert(campo.get_node("CompletionInk").star_count == 0)
	menu.queue_free()

	# Una copia mezclada con un cliente anterior no cuenta la misma Fuga dos veces.
	reloaded.set_value("campaign","f0_c0",14)
	for id: int in GameSession.INSERTED_MISSIONS:
		reloaded.set_value("campaign",GameSession.inserted_key(id,Fronts.Id.NORMANDY),true)
	reloaded.set_value("campaign","f0_c1",3)
	reloaded.set_value("campaign","f1_c0",2)
	assert(reloaded.save(GameSession.PROGRESS_PATH) == OK)
	assert(GameSession.completed_missions() == 14 and Ranks.missions_won() == 19)
	for pair in [[Fronts.Faction.ALLIES,Fronts.Id.AFRICA],
			[Fronts.Faction.ALLIES,Fronts.Id.KURSK],[Fronts.Faction.AXIS,Fronts.Id.NORMANDY],
			[Fronts.Faction.AXIS,Fronts.Id.AFRICA],[Fronts.Faction.AXIS,Fronts.Id.KURSK]]:
		GameSession.faction = pair[0]
		GameSession.front_choice = pair[1]
		var other := GameSession.story_order()
		assert(other.size() == GameSession.missions().size())
		for i in other.size():
			assert(other[i] == i)
			assert(Premium.mission_is_free(i) == (i < Premium.FREE_MISSIONS_PER_FRONT))
		# Ni el mismo índice estable ni la posición #3 cambian de acceso en otro frente/bando.
		assert(not Premium.mission_is_free(FUGA) and Premium.mission_locked(FUGA))
		assert(Premium.mission_is_free(CARPIQUET) and not GameSession.mission_locked(CARPIQUET))
		GameSession.mission_index = 1
		assert(GameSession.next_story_index() == 2)
		if pair == [Fronts.Faction.ALLIES,Fronts.Id.AFRICA]:
			assert(GameSession.completed_missions() == 3 and GameSession.mission_completed(2))
		if pair == [Fronts.Faction.AXIS,Fronts.Id.NORMANDY]:
			assert(GameSession.completed_missions() == 2 and GameSession.mission_completed(1))

	# Recalcular méritos de un guardado sin sección ranks cuenta la Fuga temprana una vez.
	_profile()
	var prerank := _save(2,true,false)
	prerank.set_value("campaign",GameSession.FUGA_EARLY_KEY,1)
	assert(prerank.save(GameSession.PROGRESS_PATH) == OK)
	assert(Ranks.merits() == 3 * Ranks.MISSION)
	print("PASS: Fuga #3 gratis y Carpiquet gratis; continuación, Premium antiguo, guardados/nube y otros frentes")
	get_tree().quit()
