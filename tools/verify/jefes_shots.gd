extends Node
## Capturas del jefe de frente y de su condecoración (render del entorno, no móvil real).
## Uso: xvfb-run godot --path . --rendering-driver vulkan --rendering-method mobile \
##   --resolution 1280x720 res://tools/verify/jefes_shots.tscn

var _dir: String


func _ready() -> void:
	_dir = ProjectSettings.globalize_path("res://shots_out")
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _snap(shot: String) -> void:
	await _frames(3)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(shot + ".png"))
	print("SHOT ", shot)


func _run() -> void:
	# Expediente con Normandía completada: la condecoración especial sale ganada.
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	cfg.set_value("campaign", "f0_c0", 15)
	for index: int in GameSession.INSERTED_MISSIONS:
		cfg.set_value("campaign", GameSession.inserted_key(index, Fronts.Id.NORMANDY), true)
	cfg.save(GameSession.PROGRESS_PATH)
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var panel := ServicePanel.open(host)
	await _frames(5)
	panel._show_tab(1)
	await get_tree().create_timer(1.0).timeout
	panel.scroll.scroll_vertical = 100000
	await _frames(5)
	await _snap("jefes_condecoracion")
	panel.queue_free()
	host.queue_free()
	# El Rey del Bocage en su primer portillo, con su barra de fases.
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.mission_index = Campaign.front_boss_index(Fronts.Faction.ALLIES, Fronts.Id.NORMANDY)
	GameSession.skip_intro = true
	var arena: Node = load("res://levels/arena.tscn").instantiate()
	add_child(arena)
	await _frames(3)
	await get_tree().create_timer(6.0).timeout
	var mode: StoryMode = arena.get_node("GameMode")
	var boss: Tank = mode._commander
	mode.player.global_position = Terrain.on_ground(boss.global_position + Vector3(9.0, 0.0, 30.0))
	mode.player.velocity = Vector3.ZERO
	await get_tree().create_timer(2.5).timeout
	print("JEFE ", mode.status_text(), " | ", mode.boss_bar())
	await _snap("jefes_rey_del_bocage")
	# Con prismáticos: la barra de zoom debe caer a la derecha de su silueta,
	# sin tapar radar ni botones (arreglo de Puerto).
	mode.player.set_binoculars(true)
	await get_tree().create_timer(1.5).timeout
	await _snap("jefes_zoom_prismaticos")
	mode.player.set_binoculars(false)
	print("JEFES SHOTS DONE")
	get_tree().quit()
