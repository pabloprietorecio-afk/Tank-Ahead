extends Node
## Verificación del prototipo Supervivencia Puerto (rama feature/supervivencia-puerto):
## trazado puerto, buque + salva naval, avería por módulos, salida a pie a por la pieza,
## jefe de oleada y cine. Con `-- --shots` guarda capturas en res://capturas/.

var _failures: int = 0
var _shots: bool = false


func _ready() -> void:
	_shots = "--shots" in OS.get_cmdline_user_args()
	run.call_deferred()


func _expect(cond: bool, what: String) -> bool:
	if cond:
		print("PUERTO OK ", what)
	else:
		_failures += 1
		printerr("PUERTO FALLO ", what)
	return cond


func _shot(name: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://capturas"))
	img.save_png(ProjectSettings.globalize_path("res://capturas/" + name + ".png"))
	print("PUERTO SHOT ", name)


func run() -> void:
	GameSession.mode = GameSession.Mode.SURVIVAL
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.skip_intro = true
	GameSession.debug_seed = 20261220
	Loc.apply("es")
	var tree := get_tree()
	tree.current_scene = null
	Loading.open(tree, "res://levels/arena.tscn", "Puerto")
	var guard: int = 0
	while (tree.current_scene == null or Loading.current != null or not tree.current_scene._mounted) and guard < 3600:
		await tree.process_frame
		guard += 1
	var arena: Node = tree.current_scene
	if not _expect(arena != null and arena._mounted, "arena montada"):
		_finish()
		return
	var mode: SurvivalMode = arena._mode
	_expect(arena._layout_name == "puerto", "trazado puerto (es %s)" % arena._layout_name)
	_expect(Backdrop.sea_side == Vector2(0, -1), "mar al norte")
	_expect(mode._ship != null and is_instance_valid(mode._ship), "buque fondeado")
	# Puerto de verdad: muelle sin arena, grúas y patio de contenedores.
	_expect(arena._quay, "muelle de hormigón sin playa (quay)")
	var port_stats: Dictionary = mode._port_stats
	_expect(int(port_stats.get("gruas", 0)) >= 5,
		"grúas portuarias (%d)" % int(port_stats.get("gruas", 0)))
	_expect(int(port_stats.get("contenedores", 0)) >= 120,
		"contenedores en el patio (%d)" % int(port_stats.get("contenedores", 0)))
	_expect(mode._decor.get_node_or_null("PuertoReal") != null, "malla del puerto montada")
	_expect(mode._decor.get_node_or_null("MercanteAmarrado") != null, "mercante amarrado al cantil")
	_expect(mode._crane_trolley != null, "carro de grúa con contenedor colgando")
	# Rutas libres: corredor de la vía, calle del patio y explanada del cantil
	# sin sólidos del decorado encima.
	var rail_x: float = mode._rail_x()
	var blocked := 0
	var blocked_at: Array = []
	for body in mode._decor.get_children():
		if body is StaticBody3D:
			var p: Vector3 = (body as StaticBody3D).position
			if absf(p.x - rail_x) < 8.0 and p.z > -170.0 and p.z < 180.0:
				blocked += 1
				blocked_at.append(p)
			if p.z < -192.0 and p.z > -262.0:
				blocked += 1
				blocked_at.append(p)
	_expect(blocked == 0, "vía del convoy y cantil despejados (%d sólidos en %s)" % [blocked, str(blocked_at)])
	# Pasillos transversales del patio: el tanque (huella ~4,2x4,6 m) atraviesa
	# ambos patios de norte a sur y las calles entre filas de este a oeste.
	var aisles: Array = port_stats.get("pasillos", [])
	_expect(aisles.size() >= 4, "pasillos entre contenedores (%d)" % aisles.size())
	for aisle_x in aisles:
		var aisle_blocked: Array = []
		var z := -138.0
		while z <= 134.0:
			# Rodeo dentro del pasillo; donde un edificio de la ciudad se mete
			# en la línea del pasillo fuera de las filas, se rodea por la calle.
			if not (mode.fits(Vector2(float(aisle_x), z), 3.0)
					or mode.fits(Vector2(float(aisle_x) - 3.5, z), 3.0)
					or mode.fits(Vector2(float(aisle_x) + 3.5, z), 3.0)
					or mode.fits(Vector2(float(aisle_x) - 8.0, z), 3.0)
					or mode.fits(Vector2(float(aisle_x) + 8.0, z), 3.0)):
				aisle_blocked.append(z)
			z += 4.0
		_expect(aisle_blocked.is_empty(),
			"pasillo x=%.0f practicable norte-sur (bloqueos en z=%s)" % [float(aisle_x), str(aisle_blocked)])
	for street in [[-63.0, -165.0, -75.0], [83.0, 90.0, 172.0]]:
		var street_blocked: Array = []
		var x: float = street[1]
		while x <= float(street[2]):
			# Vehículos aparcados y patas de grúa en la calle se rodean dentro
			# de la propia calle: no cuentan como cierre.
			if not (mode.fits(Vector2(x, float(street[0])), 3.0)
					or mode.fits(Vector2(x, float(street[0]) - 7.0), 3.0)
					or mode.fits(Vector2(x, float(street[0]) + 7.0), 3.0)
					or mode.fits(Vector2(x - 4.0, float(street[0])), 3.0)
					or mode.fits(Vector2(x + 4.0, float(street[0])), 3.0)):
				street_blocked.append(x)
			x += 4.0
		_expect(street_blocked.is_empty(),
			"calle z=%.0f practicable este-oeste (bloqueos en x=%s)" % [float(street[0]), str(street_blocked)])
	# Cine de entrada (al empezar la oleada 1): salta y comprueba que devuelve el control.
	var cine_guard: int = 0
	while mode.wave < 1 and cine_guard < 1800:
		await tree.process_frame
		cine_guard += 1
	await tree.create_timer(1.4).timeout
	await _shot("01-cine-entrada-puerto")
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	_expect(not tree.paused, "cine saltable devuelve el control")
	await tree.create_timer(1.0).timeout
	await _shot("02-puerto-tanque")
	# Capturas del puerto de verdad, de día: muelle, calle entre pilas y cantil.
	if _shots:
		var home: Vector3 = mode.player.global_position
		mode.player.global_position = Vector3(-16.0, 0.4, -92.0)
		mode.player.rotation.y = 0.30
		await tree.create_timer(1.0).timeout
		await _shot("25-muelle-gruas-contenedores")
		mode.player.global_position = Vector3(-84.0, 0.4, -63.0)
		mode.player.rotation.y = PI * 0.5
		await tree.create_timer(1.0).timeout
		await _shot("26-calle-entre-pilas")
		mode.player.global_position = Vector3(-134.7, 0.4, -88.0)
		mode.player.rotation.y = PI
		await tree.create_timer(1.0).timeout
		await _shot("29-pasillo-entre-contenedores")
		mode.player.global_position = Vector3(-2.0, 0.4, -168.0)
		mode.player.rotation.y = -0.12
		await tree.create_timer(1.0).timeout
		await _shot("27-cantil-buque")
		mode.player.global_position = Vector3(-38.0, 0.4, -63.0)
		mode.player.rotation.y = PI * 0.5
		mode.player.set_binoculars(true)
		await tree.create_timer(1.0).timeout
		await _shot("28-prismaticos-contenedores")
		mode.player.set_binoculars(false)
		mode.player.global_position = home
		mode.player.rotation.y = 0.0
		await tree.create_timer(0.6).timeout
	# Prismáticos: la barra de zoom va a la derecha de la silueta sin tapar radar ni botones.
	mode.player.set_binoculars(true)
	await tree.create_timer(0.4).timeout
	var zoom_rect: Rect2 = mode._hud._tank_zoom.get_global_rect()
	_expect(mode._hud._tank_zoom.visible and not zoom_rect.intersects(mode._radar.get_global_rect())
		and not zoom_rect.intersects(mode._hud._missile_button.get_global_rect())
		and not zoom_rect.intersects(mode._hud._strike_button.get_global_rect()),
		"barra de zoom sin tapar radar ni botones (%s)" % str(zoom_rect))
	await _shot("18-zoom-prismaticos")
	mode.player.set_binoculars(false)
	await tree.process_frame
	# Salva naval forzada en oleada 2 (adelantada tras el feedback de Pablo).
	mode.wave = 2
	mode._naval_timer = 0.01
	mode._naval_seen = true
	await tree.create_timer(0.6).timeout
	var strikes: Array = tree.get_nodes_in_group(&"naval_strikes")
	_expect(not strikes.is_empty(), "salva naval lanzada")
	_expect(mode._naval_timer > 11.0, "salvas más espaciadas (siguiente en %.0f s)" % mode._naval_timer)
	if not strikes.is_empty():
		var strike: NavalStrike = strikes[0]
		_expect(strike.size.x > strike.size.y * 1.6, "salva rectangular %s" % str(strike.size))
		_expect(strike.contains(strike.global_position + Vector3(20.0, 0.0, 0.0))
			and not strike.contains(strike.global_position + Vector3(0.0, 0.0, 20.0)),
			"zona rectangular: dentro a lo largo, fuera a lo ancho")
	await _shot("03-marca-bombardeo-naval")
	await tree.create_timer(2.0).timeout
	# Avería: aviso amarillo y luego rotura de oruga.
	mode.wave = 3
	mode._module_warned = ""
	mode._on_player_damaged(20.0, null)
	_expect(mode._module_warned != "", "aviso amarillo de módulo (%s)" % mode._module_warned)
	mode._module_warned_at = mode._clock - 10.0
	mode._on_player_damaged(20.0, null)
	_expect(mode._module_broken != "", "avería grave (%s)" % mode._module_broken)
	_expect(mode._ceasefire, "alto el fuego desde que aparece el botón de bajar")
	_expect(mode._parts_button.kind == HudIcon.Kind.WRENCH, "botón de bajar con icono de llave")
	_expect(not mode.player.weapon.authorized, "jugador desarmado durante el alto el fuego")
	_expect(mode._ship.max_health >= 2000.0, "buque duradero (%.0f de vida)" % mode._ship.max_health)
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	await _shot("04-averia-en-pantalla")
	# Caso real de Pablo: enemigos vivos disparando antes de bajar; al bajar,
	# alto el fuego total durante varios segundos (sin disparos ni daño nuevos).
	var shots := [0]
	for node in tree.get_nodes_in_group(&"tanks"):
		var enemy := node as Tank
		if enemy != null and enemy != mode.player and not enemy.is_destroyed:
			enemy.weapon.fired.connect(func() -> void: shots[0] += 1)
			enemy.trigger_held = true
	await tree.create_timer(1.5).timeout
	# Salida a pie: bajar, ir a la pieza (teletransporte de prueba), volver y reparar.
	var health_before: float = mode.player.health.current
	shots[0] = 0
	await tree.create_timer(2.0).timeout
	_expect(shots[0] == 0, "cero disparos con el botón de bajar en pantalla (%d)" % shots[0])
	shots[0] = 0
	mode._go_on_foot()
	await tree.create_timer(3.0).timeout
	_expect(shots[0] == 0, "cero disparos enemigos durante la fase a pie (%d)" % shots[0])
	_expect(tree.get_nodes_in_group(&"air_strikes").is_empty()
		and tree.get_nodes_in_group(&"strafes").is_empty()
		and tree.get_nodes_in_group(&"naval_strikes").is_empty(),
		"sin bombardeos ni salvas durante la fase a pie")
	_expect(not mode.raids_active() and not mode.strafes_active(),
		"aviación enemiga en pausa a pie")
	await tree.physics_frame
	_expect(mode._on_foot and mode._runner != null, "fase a pie")
	_expect(mode._foot_variant == "reloj" and mode._foot_left < 40.0,
		"contrarreloj visible (%.0f s)" % mode._foot_left)
	_expect(mode._parts != null and is_instance_valid(mode._parts), "punto de piezas colocado")
	_expect(mode._parts.is_in_group(&"radar_marks")
		and bool(mode._parts.get_meta("radar_blink", false)),
		"herramientas marcadas y parpadeando en el radar")
	var guide: Dictionary = mode.guidance_info()
	_expect(not guide.is_empty() and int((guide["bearing"] as Vector2i).y) > 0,
		"flechita hacia las herramientas (%s)" % str(guide.get("bearing", Vector2i.ZERO)))
	_expect(mode._runner_cam != null and mode._runner_cam.current, "primera persona a pie")
	_expect(mode.player.health.invulnerable, "tanque invulnerable en la fase a pie")
	mode.player.health.apply_damage(50.0, null)
	_expect(mode.player.health.current == health_before, "sin daño al tanque durante la fase a pie")
	await _shot("05-primera-persona-pieza")
	# Expiración sin piezas (Pablo): aviso, tanque sin reparar tal como estaba,
	# alto el fuego levantado y la partida sigue; se puede reintentar.
	var broken_before: String = mode._module_broken
	mode._foot_left = 0.05
	await tree.create_timer(0.6).timeout
	_expect(not mode._on_foot and mode._module_broken == broken_before
		and not mode._ceasefire and mode.player.weapon.authorized and not mode.is_over,
		"tiempo expirado sin piezas: sin reparar y la partida continúa")
	mode._go_on_foot()
	await tree.physics_frame
	_expect(mode._on_foot and mode._foot_variant == "reloj",
		"reintento del mismo reto tras expirar el tiempo")
	mode._runner.global_position = mode._parts.global_position + Vector3(1.5, 0.3, 0.0)
	await tree.physics_frame
	await tree.physics_frame
	_expect(mode._carrying, "pieza cogida")
	_expect(mode.player.is_in_group(&"radar_marks"), "tanque marcado en el radar a pie")
	guide = mode.guidance_info()
	_expect(not guide.is_empty() and str(guide["goal"]).contains("TANQUE"),
		"flechita de vuelta al tanque al llevar la pieza")
	await tree.process_frame
	await tree.process_frame
	_expect(mode._hud != null and is_instance_valid(mode._hud._mission_guidance)
		and mode._hud._mission_guidance.visible,
		"panel de flechita visible en pantalla a pie")
	mode._foot_left = 30.0
	# Sin tocar el tanque no hay reparación ni subida.
	mode._runner.global_position = mode.player.global_position + Vector3(7.0, 0.3, 0.0)
	await tree.create_timer(0.6).timeout
	_expect(mode._on_foot and not mode._repairing and mode._repair_progress <= 0.01,
		"sin contacto con el tanque no se repara ni se sube")
	# Al chocar con el tanque: barra verde y aún a pie hasta llenarla.
	mode._runner.global_position = mode.player.global_position + Vector3(3.0, 0.3, 0.0)
	await tree.create_timer(1.2).timeout
	_expect(mode._on_foot and mode._repairing and mode._repair_progress > 0.1,
		"barra verde de reparación rellenándose (%.0f%%)" % (mode._repair_progress * 100.0))
	_expect(mode._repair_bar.visible, "barra de reparación visible")
	await _shot("05b-barra-reparacion")
	await tree.create_timer(2.6).timeout
	_expect(not mode._on_foot and mode._module_broken == "", "reparado y subido al tanque al llenar la barra en contacto")
	_expect(not mode._ceasefire, "alto el fuego levantado tras reparar")
	_expect(not mode.player.health.invulnerable, "invulnerabilidad retirada al volver")
	_expect(mode.player.speed_factor == 1.0 and mode.player.turret_controller.speed_factor == 1.0,
		"factores restaurados")
	# Jefe de oleada 5 con cine.
	mode.wave = 5
	mode._spawn_boss()
	await tree.create_timer(1.2).timeout
	_expect(mode._boss != null and is_instance_valid(mode._boss), "jefe en el campo")
	if mode._boss != null:
		# Primer jefe asequible (Pablo: «demasiado potente»): antes 1344 de
		# blindaje, 27,6 de daño y recarga 2,2 s.
		_expect(mode._boss.health.max_health >= 300.0 and mode._boss.health.max_health <= 520.0,
			"primer jefe con blindaje asequible (%.0f)" % mode._boss.health.max_health)
		_expect(mode._boss.stats.damage <= 20.0,
			"primer jefe con daño asequible (%.1f)" % mode._boss.stats.damage)
		_expect(mode._boss.stats.reload_time >= 2.7,
			"primer jefe con cadencia asequible (%.2f s)" % mode._boss.stats.reload_time)
		_expect(mode._boss.stats.max_speed >= 12.0, "jefe rápido (%.1f m/s)" % mode._boss.stats.max_speed)
		var boss_base: TankStats = mode.roster(1)[0]
		for candidate in mode.roster(1):
			if candidate.cost > boss_base.cost \
					or (candidate.cost == boss_base.cost and candidate.max_armor > boss_base.max_armor):
				boss_base = candidate
		var tier2: TankStats = mode._boss_stats(boss_base, 2)
		var tier4: TankStats = mode._boss_stats(boss_base, 4)
		_expect(tier2.max_armor > mode._boss.stats.max_armor and tier2.damage > mode._boss.stats.damage
			and tier4.max_armor > tier2.max_armor and tier4.reload_time < tier2.reload_time,
			"jefes siguientes escalan (blindaje %.0f→%.0f→%.0f)" % [
				mode._boss.stats.max_armor, tier2.max_armor, tier4.max_armor])
		_expect(mode.objective_lines().size() > 0, "barra de vida del jefe en objetivos")
	for node in arena.get_children():
		if node is PuertoCine:
			_expect((node as PuertoCine).duration >= 6.0,
				"presentación del jefe más larga (%.1f s)" % (node as PuertoCine).duration)
			_expect((node as PuertoCine).close_factor < 0.8,
				"cámara del jefe más cerca (%.2f)" % (node as PuertoCine).close_factor)
	await _shot("06-cine-jefe")
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	# Fase del convoy: tren en marcha, ametralladora del vagón y recompensa.
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	mode.wave = 4
	mode._begin_convoy_rendezvous()
	await tree.create_timer(0.5).timeout
	_expect(mode._convoy_rendezvous and not mode.convoy_phase, "misión del convoy anunciada, aún sin empezar")
	_expect(mode._convoy_mark != null and mode._convoy_mark.is_in_group(&"radar_marks"),
		"punto del convoy marcado en el radar")
	guide = mode.guidance_info()
	_expect(str(guide.get("goal", "")).contains("CONVOY"), "flechita hacia el convoy")
	_expect(mode.player.health.invulnerable and not mode.player.weapon.authorized,
		"alto el fuego yendo al convoy: no te matan por el camino")
	await _shot("24-cita-convoy")
	mode.player.global_position = mode._convoy_mark.global_position + Vector3(0.0, 0.3, 0.0)
	await tree.create_timer(0.8).timeout
	_expect(mode.convoy_phase and mode._convoy != null and is_instance_valid(mode._convoy),
		"al llegar al punto empieza la ametralladora del convoy")
	_expect(AaBattery.active != null, "ametralladora del vagón ocupada")
	_expect(absf(mode._convoy.position.x - arena.rail_line) < 0.5 and not arena.rail_ew,
		"convoy sobre la vía norte-sur (x=%.0f)" % mode._convoy.position.x)
	_expect(mode._convoy_tank_total >= 10, "más tanques ligeros contra el convoy (%d)" % mode._convoy_tank_total)
	await tree.create_timer(3.0).timeout
	_expect(mode._convoy_tanks.size() >= 1, "tanques extra del convoy en el campo (%d)" % mode._convoy_tanks.size())
	await _shot("07-convoy-ametralladora")
	mode.air_reward(Vector3.ZERO)
	# Al llegar a destino, los enemigos extra desaparecen.
	var extra: Tank = mode._convoy_tanks[0] if not mode._convoy_tanks.is_empty() else null
	mode._convoy.position.z = SurvivalMode.CONVOY_DEST_Z - 1.0
	mode._update_convoy_phase(0.01)
	await tree.process_frame
	_expect(not mode.convoy_phase, "convoy llega a destino y cierra la fase")
	_expect(mode._hud._message_time > 6.0,
		"texto de fin del convoy dura más en pantalla (%.1f s)" % mode._hud._message_time)
	_expect(extra == null or not is_instance_valid(extra), "enemigos extra desaparecen al llegar el convoy")
	# Y el convoy puede ser destruido, sin recompensa.
	mode._start_convoy_phase()
	await tree.create_timer(0.5).timeout
	var heal_before: float = mode.player.health.current
	mode._convoy.integrity = 0.0
	mode._update_convoy_phase(0.01)
	await tree.process_frame
	_expect(not mode.convoy_phase and mode._convoy == null, "convoy destruido cierra la fase")
	_expect(mode.player.health.current <= heal_before, "sin recompensa si destruyen el convoy")
	mode.wave = 12
	_expect(mode.convoy_tank_total() > mode._convoy_tank_total,
		"tanques del convoy crecientes (%d en oleada 12)" % mode.convoy_tank_total())
	# Segunda salida a pie: infiltración en hangar y noche al salir.
	mode.wave = 6
	mode._breakdown_wave = -1
	mode._module_warned = "oruga"
	mode._module_warned_at = mode._clock - 10.0
	mode._on_player_damaged(20.0, null)
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	mode._go_on_foot()
	await tree.physics_frame
	_expect(mode._foot_variant == "hangar" and mode._hangar != null, "variante hangar enemigo")
	_expect(mode._dusk and not mode._night, "atardece al bajar hacia el hangar")
	_expect(mode._hangar.get_node_or_null("HangarDetalle") != null,
		"hangar detallado en una malla fusionada")
	_expect(mode._hangar_lights.size() >= 10, "mucha vigilancia fuera del hangar (%d focos)" % mode._hangar_lights.size())
	await _shot("22-instruccion-al-bajar")
	# Interior en primera persona desde la puerta, mirando al fondo (pieza/banco).
	mode._runner.global_position = mode._hangar.global_transform * Vector3(0.0, 0.3, 10.5)
	mode._runner.rotation.y = mode._hangar.rotation.y
	mode._runner_yaw = mode._runner.rotation.y
	await tree.create_timer(0.8).timeout
	await _shot("08-hangar-pieza")
	mode._runner.global_position = mode._hangar.global_transform * Vector3(-1.5, 0.3, 5.5)
	mode._runner.rotation.y = mode._hangar.rotation.y + 0.5
	mode._runner_yaw = mode._runner.rotation.y
	await tree.create_timer(0.5).timeout
	await _shot("08b-hangar-tanque-reparacion")
	# Dentro del hangar no hay luces ni detección (Pablo): no sube, baja.
	mode._runner.global_position = mode._hangar.global_transform * Vector3(0.0, 0.3, 0.0)
	mode._detection = 0.5
	mode._detection_grace = 0.0
	for i in 20:
		mode._clock += 0.1
		mode._update_hangar_watch(0.1)
	_expect(mode._detection < 0.5, "dentro del hangar la detección no sube (%.2f)" % mode._detection)
	# Fuera, con las luces de torres y tanques, sí te pueden ver.
	# Fuera, plantado en el haz de un foco guardián, la detección sube.
	mode._update_hangar_watch(0.01)
	var guard_spot: SpotLight3D = mode._hangar_lights[0]
	var beam_at: Vector3 = guard_spot.global_position \
		- guard_spot.global_transform.basis.z * 13.0
	beam_at.y = Terrain.height(beam_at.x, beam_at.z) + 0.3
	mode._runner.global_position = beam_at
	mode._detection = 0.0
	mode._detection_grace = 0.0
	var seen_max: float = 0.0
	for i in 30:
		mode._clock += 0.05
		mode._update_hangar_watch(0.1)
		seen_max = maxf(seen_max, mode._detection)
	_expect(seen_max > 0.05, "fuera del hangar las luces sí detectan (%.2f)" % seen_max)
	mode._detection = 0.0
	mode._runner.global_position = mode._parts.global_position + Vector3(1.5, 0.3, 0.0)
	await tree.physics_frame
	await tree.physics_frame
	_expect(mode._carrying, "pieza cogida en el hangar")
	_expect(mode._night and mode._escaping and not mode._escaped,
		"al recoger anochece y empieza el escape sigiloso")
	guide = mode.guidance_info()
	_expect(str(guide.get("goal", "")).contains("ESCAPA"),
		"flechita de escape de la zona del hangar")
	_expect(mode._escape_mark != null and mode._escape_mark.is_in_group(&"radar_marks"),
		"salida del hangar marcada en el radar")
	_expect(mode.status_text().contains(" s") and mode.status_text().contains("DETECCIÓN"),
		"contador y etapa visibles a pie: %s" % mode.status_text())
	_expect(mode._hangar.get_node_or_null("TorreSalida") != null
		and mode._hangar.get_node_or_null("TanqueSalida") != null,
		"torres y tanques guardando la salida del hangar")
	# Escape esquivando los focos: fuera de la zona, la flecha pasa al tanque.
	mode._foot_left = 60.0
	mode._runner.global_position = mode._hangar.global_transform * Vector3(0.0, 0.3, 16.0)
	mode._runner.rotation.y = mode._hangar.rotation.y
	mode._runner_yaw = mode._runner.rotation.y
	await tree.create_timer(1.2).timeout
	await _shot("08c-escape-noche-focos")
	mode._runner.rotation.y = mode._hangar.rotation.y + PI
	mode._runner_yaw = mode._runner.rotation.y
	await tree.create_timer(0.8).timeout
	await _shot("20-salida-hangar-guardias")
	mode._runner.rotation.y = mode._hangar.rotation.y
	mode._runner_yaw = mode._runner.rotation.y
	mode._runner.global_position = mode._escape_mark.global_position + Vector3(0.0, 0.3, 0.0)
	await tree.physics_frame
	await tree.physics_frame
	_expect(mode._escaped, "fuera de la zona del hangar")
	guide = mode.guidance_info()
	_expect(str(guide.get("goal", "")).contains("TANQUE"),
		"tras escapar, flechita de vuelta al tanque")
	mode._foot_left = 30.0
	mode._runner.global_position = mode.player.global_position + Vector3(3.0, 0.3, 0.0)
	await tree.create_timer(3.8).timeout
	_expect(not mode._on_foot and mode._night, "batalla de noche tras reparar")
	await _shot("09-noche-puerto")
	await _shot("21-noche-focos")
	# Caso real de Pablo (0.1.198): una salva en curso coincide con el fin de la
	# oleada 3 y el inicio de la fase antiaérea. Al caer no debe robar la cámara
	# de la batería ni dejar la fase atascada: la antiaérea avanza, termina y la
	# siguiente oleada arranca con la cámara y los controles del tanque.
	mode._freeze_enemies(true)
	mode.player.health.heal(1000.0)
	mode.wave = 3
	mode._breakdown_wave = -1
	mode._module_broken = ""
	mode._module_warned = "oruga"
	mode._module_warned_at = mode._clock - 10.0
	mode._pending.clear()
	mode.alive = 0
	var salvo: NavalStrike = NavalStrike.launch(arena, mode.player.global_position,
		mode._ship.global_position + Vector3(15.0, 5.2, 1.5), mode._ship)
	mode._end_wave()
	mode._air_warning = 0.1
	await tree.create_timer(0.6).timeout
	_expect(mode.air_phase and AaBattery.active != null, "antiaérea arranca con salva en curso")
	if is_instance_valid(salvo):
		salvo._time = salvo.warning_time - 0.05
	await tree.create_timer(3.5).timeout
	_expect(not tree.paused, "sin cine colgado tras caer la salva en la antiaérea")
	_expect(mode.air_phase and AaBattery.active != null and AaBattery.active.camera.current,
		"la cámara sigue en la batería tras la salva")
	_expect(mode._module_broken == "", "la salva no avería el tanque vacío en la antiaérea")
	var air_left_before: float = mode._air_left
	await tree.create_timer(1.0).timeout
	_expect(mode._air_left < air_left_before, "el temporizador antiaéreo avanza tras la salva")
	mode._air_left = 0.05
	await tree.create_timer(1.6).timeout
	_expect(not mode.air_phase and AaBattery.active == null, "la antiaérea termina y suelta la batería")
	_expect(mode.player.camera.current and mode.player.weapon.authorized,
		"cámara y controles de vuelta en el tanque")
	mode._pause = 0.05
	await tree.create_timer(0.6).timeout
	_expect(mode.wave == 4 and mode._wave_active, "la oleada siguiente arranca tras la antiaérea")
	mode._freeze_enemies(false)
	# Silencio del buque al perder un tramo de vida.
	var ship: Ship = mode._ship
	ship.take_hit(ship.max_health * 0.2, mode.player, ship.global_position + Vector3.UP * 3.0)
	mode._update_naval(0.01)
	_expect(mode._ship_silenced_until > mode._clock, "buque silenciado por daños")
	_expect(ship.max_health == 2400.0, "buque siempre con la misma resistencia (%.0f)" % ship.max_health)
	# Buque 3D detallado: casco y pertrechos fusionados + 4 torretas que giran,
	# construido una vez (nodos estables, sin reconstrucción por fotograma).
	_expect(ship._model.get_node_or_null("WarshipHull") != null
		and ship._model.get_node_or_null("WarshipGear") != null, "buque 3D presente")
	_expect(ship._turrets.size() == 4, "cuatro torretas dobles (%d)" % ship._turrets.size())
	ship.salvo_flash(ship.global_position + Vector3(60.0, 0.0, 120.0))
	await tree.create_timer(1.0).timeout
	_expect(absf(ship._turrets[0].rotation.y) > 0.1,
		"las torretas giran hacia la salva (%.2f rad)" % ship._turrets[0].rotation.y)
	var nodes_before: int = _count_nodes(ship)
	await tree.create_timer(2.0).timeout
	_expect(_count_nodes(ship) == nodes_before,
		"nodos del buque estables (%d -> %d)" % [nodes_before, _count_nodes(ship)])
	# Noche: focos del buque, torretas y resplandores encendidos solo de noche.
	_expect(ship._searchlights.size() == 3 and ship._searchlights[0].visible,
		"focos del buque encendidos de noche")
	var ship_spot := ship._searchlights[0].get_child(0) as SpotLight3D
	_expect(ship_spot != null and ship_spot.light_energy <= 10.0,
		"focos del buque tenues (%.0f)" % (ship_spot.light_energy if ship_spot != null else -1.0))
	# Daño por partes: torreta, chimenea, mástil y superestructura caen por
	# separado y se nota el progreso; el buque sigue a flote.
	var turret_at: Vector3 = ship.global_transform * Vector3(26.0, 6.0, 2.0)
	ship.take_hit(300.0, mode.player, turret_at)
	_expect(ship.part_health("turret_0") <= 0.0 and ship.turrets_alive() == 3,
		"torreta de proa destruida por separado (%d/4)" % ship.turrets_alive())
	ship.take_hit(250.0, mode.player, ship.global_transform * Vector3(0.2, 10.2, 2.0))
	ship.take_hit(200.0, mode.player, ship.global_transform * Vector3(14.2, 15.0, 2.0))
	ship.take_hit(450.0, mode.player, ship.global_transform * Vector3(2.0, 8.2, 3.0))
	_expect(ship.part_health("funnel_a") <= 0.0 and ship.part_health("mast_a") <= 0.0
		and ship.part_health("super") <= 0.0,
		"chimenea, mástil y superestructura destruidos por partes")
	_expect(not ship.is_destroyed and ship.parts_alive() < 12,
		"buque a flote con partes destruidas (%d/12)" % ship.parts_alive())
	_expect(ship.can_salvo(), "con torretas vivas aún puede bombardear")
	await tree.create_timer(1.2).timeout
	var ship_cam := Camera3D.new()
	arena.add_child(ship_cam)
	ship_cam.global_position = ship.global_position + Vector3(-38.0, 20.0, 105.0)
	ship_cam.look_at(ship.global_position + Vector3(0.0, 7.0, 0.0))
	ship_cam.current = true
	await tree.create_timer(0.6).timeout
	await _shot("23-buque-partes-danadas")
	ship_cam.queue_free()
	mode.player.camera.current = true
	_expect(mode._tower_lights.size() == 4 and mode._tower_lights[0].visible,
		"torretas con foco encendidas de noche")
	_expect(not mode._night_glows.is_empty() and mode._night_glows[0].visible,
		"farolas y ventanas encendidas de noche")
	await _shot("10-noche-focos-buque")
	_expect(mode._decor.get_node_or_null("PuertoReal") != null, "puerto de verdad (malla fusionada)")
	_expect(mode._hud._tank_zoom.offset_right <= -216.0,
		"barra de zoom a la izquierda del radar, sin taparlo (borde %.0f)" % mode._hud._tank_zoom.offset_right)
	mode.wave = 4
	mode._side_spawn_at = 0.0
	mode._update_side_objectives()
	mode._update_side_objectives()
	_expect(mode._side_objectives.size() >= 1,
		"objetivos secundarios activos (%d)" % mode._side_objectives.size())
	# Cada tipo de objetivo, elaborado y sin rótulo amarillo flotante.
	var shot_cam := Camera3D.new()
	arena.add_child(shot_cam)
	for kind in SurvivalMode.SIDE_KINDS:
		var probe := Destructible.new()
		probe.max_health = 260.0
		probe.position = mode.player.global_position + Vector3(0.0, 0.0, -34.0)
		probe.position.y = Terrain.height(probe.position.x, probe.position.z)
		mode.world.add_child(probe)
		mode._build_side_objective(probe, kind)
		var has_label := false
		for child in probe.get_children():
			has_label = has_label or child is Label3D
		_expect(not has_label, "objetivo %s sin rótulo flotante" % kind)
		shot_cam.global_position = probe.global_position + Vector3(15.0, 7.0, 19.0)
		shot_cam.look_at(probe.global_position + Vector3.UP * 2.5)
		shot_cam.current = true
		await tree.create_timer(0.35).timeout
		await _shot("19-objetivo-" + kind)
		probe.queue_free()
		await tree.process_frame
	shot_cam.queue_free()
	mode.player.camera.current = true
	if not mode._side_objectives.is_empty():
		var side_objective: Destructible = mode._side_objectives[0]
		_expect(side_objective.is_in_group(&"radar_marks"), "objetivo secundario marcado en el radar")
		var score_before: int = mode.score
		side_objective.take_hit(9999.0, mode.player, side_objective.global_position + Vector3.UP * 3.0)
		await tree.process_frame
		_expect(mode.score >= score_before + 400, "recompensa por objetivo secundario (+%d)" % (mode.score - score_before))
	await _shot("12-puerto-denso")
	# El buque 3D sigue recibiendo daño y hundiéndose.
	ship.take_hit(ship.max_health, mode.player, ship.global_position + Vector3.UP * 6.0)
	await tree.create_timer(1.0).timeout
	_expect(ship.is_destroyed and ship._sink >= 0.0, "buque 3D se hunde al destruirlo")
	_expect(not ship._searchlights[0].visible, "focos del buque apagados al hundirse")
	_expect(mode._ship_respawn_at - mode._clock > 590.0 and mode._ship_respawn_at - mode._clock < 605.0,
		"buque de repuesto a ~10 minutos (%.0f s)" % (mode._ship_respawn_at - mode._clock))
	await _shot("11-buque-hundiendose")
	# Amanecer progresivo tras la noche: empieza, apaga luces a mitad y acaba
	# de día sin salto brusco.
	mode._start_dawn()
	_expect(mode._dawn_phase >= 0.0 and mode._night, "empieza a amanecer tras la noche")
	mode._update_dawn(mode.DAWN_TIME * 0.6)
	_expect(mode._dawn_phase > 0.5 and not mode._headlights,
		"a mitad del amanecer se apagan faros y focos")
	mode._update_dawn(mode.DAWN_TIME)
	_expect(not mode._night, "amanecer completo: batalla de día")
	# Continuar viendo un anuncio como en main: al perder, oferta con cuenta
	# atrás de 6 s; al completarlo (aquí se simula el premio ya concedido, sin
	# anuncio real en el entorno de prueba) se reanuda la misma oleada.
	var wave_before: int = mode.wave
	mode.player.health.invulnerable = false
	mode.player.health.apply_damage(9999.0, null)
	await tree.create_timer(1.6).timeout
	_expect(mode.is_over and mode.can_continue(), "al perder se puede ofrecer continuar")
	if mode._hud._continue_overlay == null:
		# Sin SDK de anuncios en el entorno de prueba la oferta no sale sola
		# (como en main); se abre a mano solo para verificarla.
		mode._hud._show_continue_offer()
	await tree.process_frame
	_expect(mode._hud._continue_overlay != null and mode._hud._continue_timer.time_left > 4.0,
		"oferta de continuar con cuenta atrás (%.1f s)" % mode._hud._continue_timer.time_left)
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	await _shot("13-continuar-anuncio")
	mode._hud._close_continue_offer(false)
	_expect(mode.revive_after_reward(), "continuar reanuda la partida")
	_expect(not mode.is_over and mode.wave == wave_before and not mode.player.is_destroyed,
		"misma oleada tras continuar (%d)" % mode.wave)
	_expect(absf(mode.player.health.fraction() - 0.5) < 0.01,
		"tanque revivido con el 50%% de blindaje")
	_expect(not mode.can_continue(), "continuar solo una vez por partida")
	_finish()


func _count_nodes(node: Node) -> int:
	var n: int = 1
	for child in node.get_children():
		n += _count_nodes(child)
	return n


func _finish() -> void:
	print("PUERTO RESULT fallos: ", _failures)
	get_tree().quit(1 if _failures > 0 else 0)
