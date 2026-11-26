extends Node
## Prueba del modo online (no va en el APK): dos copias del juego sin pantalla entran en la misma sala del
## servidor (en local, con `wrangler dev`, o el desplegado) y juegan una partida corta.
##   ONLINE_ROLE=a  crea la sala, se acerca al otro, le apunta y le dispara.
##   ONLINE_ROLE=b  entra con el código y se queda quieto.
## Con ONLINE_BOT=1 la sala se crea con el bot de prueba del servidor (basta una copia, con ONLINE_ROLE=a).
## Variables: ONLINE_CODE (código), TANK_ONLINE_SERVER (ws://127.0.0.1:8787 en local), ONLINE_SCENERY (calidad del
## paisaje, 0-2: el campo debe salir igual con cualquiera), ONLINE_TIME (segundos de partida).
## Imprime líneas «ONLINE ...» y termina con «ONLINE DONE».

## La prueba cuelga de la raíz: la escena de arranque se va al cargar la arena.
func _ready() -> void:
	var runner := Runner.new()
	runner.name = "OnlineRunner"
	get_tree().root.add_child.call_deferred(runner)


class Runner extends Node:
	var role: String = "a"
	var mode: OnlineMode
	var player: Tank


	func _ready() -> void:
		_run.call_deferred()


	func _run() -> void:
		role = OS.get_environment("ONLINE_ROLE")
		if role == "":
			role = "a"
		var code: String = OS.get_environment("ONLINE_CODE")
		if code == "":
			code = "TEST"
		GameSettings.ensure_loaded()
		if OS.get_environment("ONLINE_SCENERY") != "":
			GameSettings.scenery = int(OS.get_environment("ONLINE_SCENERY"))
		GameSession.skip_intro = true
		var client: NetClient = NetClient.join(get_tree(), code, Fronts.Id.NORMANDY, Fronts.Faction.ALLIES, OS.get_environment("ONLINE_BOT") == "1")
		var outcome: Array = []
		client.joined.connect(func(hello: Dictionary) -> void: outcome.append(hello))
		client.failed.connect(func(reason: String) -> void: outcome.append(reason))
		while outcome.is_empty():
			await get_tree().process_frame
		if outcome[0] is String:
			print("ONLINE FALLO no se pudo entrar: ", outcome[0])
			_quit()
			return
		var hello: Dictionary = outcome[0]
		print("ONLINE hola %s: id %d, bando %d, frente %d, semilla %d" % [role, hello["id"], hello["bando"], hello["frente"], hello["semilla"]])
		GameSession.mode = GameSession.Mode.ONLINE
		GameSession.front_choice = int(hello["frente"])
		GameSession.faction = int(hello["bando"])
		GameSession.online_seed = int(hello["semilla"])
		# Como el menú: entra por la pantalla de carga.
		Loading.open(get_tree(), "res://levels/arena.tscn", "")
		var waited: float = 0.0
		while mode == null or mode.player == null or mode.map_hash == "":
			await get_tree().process_frame
			waited += get_process_delta_time()
			for node in get_tree().get_nodes_in_group(&"game_mode"):
				if node is OnlineMode:
					mode = node
			if waited > 90.0:
				print("ONLINE FALLO la arena no arrancó")
				_quit()
				return
		player = mode.player
		print("ONLINE mapa %s: %s (trazado «%s»)" % [role, mode.map_hash, mode.map_layout()])
		# Sin mando: la prueba conduce el tanque.
		var input: Node = get_tree().current_scene.get_node_or_null("PlayerInputSource")
		if input != null:
			input.process_mode = Node.PROCESS_MODE_DISABLED
		var total: float = float(OS.get_environment("ONLINE_TIME")) if OS.get_environment("ONLINE_TIME") != "" else 30.0
		if role == "a":
			await _attack(total)
		else:
			await _wait_and_watch(total)
		print("ONLINE ping %s: último %d, media %d, máx %d ms" % [role, mode.client.rtt_last, mode.client.rtt_avg, mode.client.rtt_max])
		for line in mode.objective_lines():
			print("ONLINE marcador %s: %s" % [role, line])
		print("ONLINE fin %s: bajas %d, muertes %d, blindaje %d" % [role, mode.kills, mode.deaths, roundi(player.health.current)])
		_quit()


	func _other() -> OnlineMode.Remote:
		for r: OnlineMode.Remote in mode.remotes.values():
			return r
		return null


	func _attack(total: float) -> void:
		var time: float = 0.0
		var placed: bool = false
		var shots: int = 0
		var reload: float = 0.0
		var shot_dir: String = OS.get_environment("ONLINE_SHOTS")
		var shot_times: Array[float] = [0.5, 2.0, 4.0]
		var shots_taken: int = 0
		while time < total:
			await get_tree().physics_frame
			var dt: float = get_physics_process_delta_time()
			var r: OnlineMode.Remote = _other()
			# El reloj de la prueba corre desde que se ve al otro (que puede tardar en cargar).
			if placed:
				time += dt
			if r == null or not r.seen or r.dead:
				continue
			if not placed:
				# Se planta a unos 30 m del otro, dentro de su línea de salida (despejada de decorado).
				placed = true
				var at: Vector3 = r.tank.global_position + Vector3(22.0, 0.0, 18.0)
				at.y = 0.2 + Terrain.height(at.x, at.z)
				player.global_position = at
				print("ONLINE a se acerca a %s (el otro está en %s)" % [at, r.tank.global_position])
				continue
			if shot_dir != "" and shots_taken < shot_times.size() and time >= shot_times[shots_taken]:
				await _snap(shot_dir, shots_taken, r.tank)
				shots_taken += 1
			player.turret_controller.aim_at(r.tank.global_position + Vector3.UP * 1.2)
			reload -= dt
			if reload <= 0.0 and player.turret_controller.is_aligned(0.03) and shots < 12:
				if player.weapon.fire():
					shots += 1
					reload = 1.4
			# Al final, un paseo para que el otro vea moverse este tanque.
			player.drive_input = Vector2(0.3, 0.6) if time > total * 0.6 else Vector2.ZERO
		print("ONLINE a disparos: %d" % shots)


	func _wait_and_watch(total: float) -> void:
		var time: float = 0.0
		var start_health: float = player.health.current
		var first_seen: Vector3 = Vector3.INF
		var travelled: float = 0.0
		var last: Vector3 = Vector3.INF
		var seen_remote: OnlineMode.Remote = null
		# ONLINE_SHOTS=carpeta: capturas de lo que ve este móvil del tanque del otro (necesita pantalla).
		var shot_dir: String = OS.get_environment("ONLINE_SHOTS")
		var shot_times: Array[float] = [8.0, 12.0, 15.5, 21.0, 24.0]
		var shots_taken: int = 0
		# (Las funciones anónimas copian los números: la cuenta va en una lista.)
		var hits: Array[int] = [0]
		player.health.damaged.connect(func(_amount: float, _source: Node) -> void: hits[0] += 1)
		while time < total:
			await get_tree().process_frame
			time += get_process_delta_time()
			player.drive_input = Vector2.ZERO
			var r: OnlineMode.Remote = _other()
			if r == null or not r.seen or r.dead:
				continue
			seen_remote = r
			var at: Vector3 = r.tank.global_position
			if shot_dir != "" and shots_taken < shot_times.size() and time >= shot_times[shots_taken]:
				await _snap(shot_dir, shots_taken, r.tank)
				shots_taken += 1
			if first_seen == Vector3.INF:
				first_seen = at
			if last != Vector3.INF:
				travelled += at.distance_to(last)
			last = at
		var r: OnlineMode.Remote = seen_remote
		print("ONLINE b ve al otro: %s, recorrido visto %.1f m, estados %d, perdidos %d, mapa del otro %s" % [
			"sí" if r != null and r.seen else "no", travelled, r.got if r != null else 0, r.lost if r != null else 0, r.map_hash if r != null else "-"])
		print("ONLINE b impactos recibidos: %d (blindaje %d → %d, muertes %d)" % [hits[0], roundi(start_health), roundi(player.health.current), mode.deaths])


	func _snap(dir: String, index: int, target: Tank) -> void:
		var camera := Camera3D.new()
		camera.far = 700.0
		camera.fov = 50.0
		get_tree().current_scene.add_child(camera)
		var mine: Vector3 = player.global_position
		var eye: Vector3 = mine + (mine - target.global_position).normalized() * 9.0 + Vector3.UP * 5.0
		camera.look_at_from_position(eye, target.global_position + Vector3.UP * 1.5, Vector3.UP)
		camera.current = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(dir)
		get_viewport().get_texture().get_image().save_png("%s/online_%d.png" % [dir, index])
		print("ONLINE captura %s/online_%d.png" % [dir, index])
		camera.current = false
		player.camera.current = true
		camera.queue_free()


	func _quit() -> void:
		print("ONLINE DONE")
		NetClient.leave()
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()
