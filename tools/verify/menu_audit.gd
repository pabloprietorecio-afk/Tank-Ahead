extends Node

const HOME_KEYS := ["JUGAR", "COMPETICIÓN MUNDIAL", "MI HISTORIAL MILITAR", "TUTORIAL", "OPCIONES", "VEHÍCULOS"]
var menu: Control
var problems := PackedStringArray()
var capture_dir := ""
var screen_name := ""
var canvas := SubViewport.new()

func _ready() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		var message := "%s/%s: %s" % [Loc.language,screen_name,detail]
		if not problems.has(message):
			problems.append(message)
			push_error(message)

func settle() -> void:
	for frame in 4:
		await get_tree().process_frame

func inspect_panel(root: Node) -> void:
	var viewport := menu.get_viewport_rect().grow(1)
	for node in root.find_children("*","Control",true,false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.get_viewport() != menu.get_viewport():
			continue
		if not (control is BaseButton or control is Label or control is LineEdit):
			continue
		var area := control.get_global_rect()
		if control is Button and not control.text.is_empty() and not control.icon and control.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var font: Font = control.get_theme_font("font")
			var measured := font.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
			var available: float = control.size.x - control.get_theme_stylebox("normal").get_minimum_size().x
			check(measured <= available+2,"text cut off: "+control.text.left(60))

		var displayed := area
		var parent := control.get_parent()
		while parent is Control:
			if parent is ScrollContainer:
				if parent.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
					check(area.end.x <= parent.get_global_rect().end.x + 2, "horizontal overflow: "+str(control.get("text")).left(60))
				displayed = displayed.intersection(parent.get_global_rect())
			parent = parent.get_parent()
		if displayed.has_area():
			check(viewport.encloses(displayed), "outside screen: "+str(control.get("text")).left(60)+" "+str(displayed))

func capture(page: String) -> void:
	if capture_dir.is_empty():
		return
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var filename := "%s/%s-%s-%d.png" % [capture_dir,page,Loc.language,int(menu.get_viewport_rect().size.x)]
	check(menu.get_viewport().get_texture().get_image().save_png(filename) == OK,"saving screenshot")

func page(name_: String, action: Callable) -> void:
	screen_name = name_
	action.call()
	await settle()
	inspect_panel(menu)
	if name_ == "home":
		var paper: Rect2 = menu.menu_scroll.get_global_rect()
		var rows: Array = menu._content.get_children()
		check(rows.size() == HOME_KEYS.size(),"six home options including vehicle gallery")
		for i in mini(rows.size(),HOME_KEYS.size()):
			var button: Button = rows[i]
			check(button.text.contains(Loc.t(HOME_KEYS[i])),button.text)
			check(paper.grow(1).encloses(button.get_global_rect()),"home option clipped: "+button.text+" "+str(button.get_global_rect())+" "+str(paper))
		if Loc.language == "en":
			check(not rows.is_empty() and rows[0].text.contains("PLAY"),"English home labels")
	if name_ == "missions":
		for button: Button in menu.atlas.find_children("*", "Button", true, false):
			check(button.text != Loc.t("VEHÍCULOS"), "vehicle gallery is not a mission menu action")
	if name_ in ["fronts","missions"]:
		var atlas: Control = menu.atlas
		var desk_area: Rect2 = Rect2(atlas.global_position,atlas.size*atlas.get_global_transform().get_scale())
		for child in atlas.find_children("*","Button",true,false):
			if child.is_visible_in_tree():
				check(desk_area.grow(2).encloses(child.get_global_rect()),"atlas action outside paper: "+child.text)
	if name_ in ["home","graphics","missions","briefing","gallery"]:
		await capture(name_)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--shots"):
		capture_dir = "/tmp/ats-menu-shots"
		DirAccess.make_dir_recursive_absolute(capture_dir)
	canvas.size = Vector2i(1600,720)
	if args.has("--standard"):
		canvas.size = Vector2i(1280,720)
	elif args.has("--tablet"):
		canvas.size = Vector2i(1280,960)
	canvas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(canvas)
	menu = load("res://levels/main_menu.tscn").instantiate()
	canvas.add_child(menu)
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.mode = GameSession.Mode.STORY
	for locale in Loc.LANGUAGES:
		if not capture_dir.is_empty() and not locale in ["en","de","hi","ja"]:
			continue
		GameSettings.set_language(locale)
		menu._flag.set_code(locale)
		menu._retranslate()
		menu._build_rank_chip()
		await page("home",menu._page_mode)
		if not capture_dir.is_empty():
			if locale == "en":
				await page("gallery",menu._page_vehicles)
				await page("briefing",menu._page_briefing.bind(0))
			if locale == "de":
				await page("graphics",menu._page_graphics)
			if locale == "ja" or locale == "hi":
				await page("missions",menu._page_missions)
			continue
		await page("tutorial",menu._page_tutorial_offer)
		await page("modes",menu._page_play)
		await page("faction",menu._page_faction)
		await page("fronts",menu._page_front)
		await page("missions",menu._page_missions)
		for sheet in menu.atlas._sheet_count()-1:
			menu.atlas.turn(1)
			await settle()
			inspect_panel(menu.atlas)
		await page("briefing",menu._page_briefing.bind(0))
		await page("weather",menu._page_start)
		await page("premium",menu._page_premium.bind(4))
		await page("support",menu._page_reward_support)
		await page("settings",menu._page_options)
		await page("assists",menu._page_assists)
		await page("graphics",menu._page_graphics)
		var auto_graphics := menu._content.get_child(0) as Button
		var initial: bool = GameSettings.graphics_auto
		auto_graphics.pressed.emit()
		check(auto_graphics.text == Loc.t("GRÁFICOS AUTOMÁTICOS: %s") % Loc.t("ACTIVADOS" if not initial else "DESACTIVADOS"),"graphics toggle")
		auto_graphics.pressed.emit()
		await page("sound",menu._page_sound)
		await page("home", menu._page_mode)
		var home_vehicles := menu._content.get_child(-1) as Button
		check(home_vehicles.text.contains(Loc.t("VEHÍCULOS")), "vehicle gallery is the last home action")
		await page("gallery", func() -> void: home_vehicles.pressed.emit())
		var gallery := menu._vehicle_gallery as VehicleGallery
		check(gallery != null and gallery.is_visible_in_tree(), "home Vehicles button opens the gallery")
		if gallery != null:
			var first := gallery._index
			check(gallery._counter.visible and VehicleGallery.entries().size() == 22, "full 22-vehicle catalogue")
			gallery._following.pressed.emit()
			check(gallery._index != first, "next vehicle")
			gallery._previous.pressed.emit()
			check(gallery._index == first, "previous vehicle")
			gallery._open_projection()
			await settle()
			screen_name = "projection"
			inspect_panel(gallery)
			var projection := gallery.get_child(-1) as CanvasLayer
			var close := projection.find_children("*","Button",true,false)[0] as Button
			close.pressed.emit()
			await settle()
			(gallery.controls.get_child(-1) as Button).pressed.emit()
			await settle()
			check(menu.menu_scroll.visible and menu._vehicle_gallery == null, "close gallery returns home")
		menu._open_competition()
		await settle()
		screen_name = "competition"
		var panel := menu.get_child(-1)
		inspect_panel(panel)
		panel.queue_free()
		await settle()
		menu._open_service_record()
		await settle()
		var record := menu.get_child(-1) as ServicePanel
		record.remove_photo.show()
		for i in 6:
			screen_name = "service-%d" % i
			record._show_tab(i)
			await settle()
			inspect_panel(record)
		record.queue_free()
		await settle()
		var intro := preload("res://ui/intro/intro.tscn").instantiate()
		Intro.pick_only = true
		canvas.add_child(intro)
		await settle()
		screen_name = "language"
		check(intro._language_heading.text == Loc.t("IDIOMA") and intro.start_button.text == Loc.t("◀ VOLVER"),"language selector")
		inspect_panel(intro)
		intro.queue_free()
		await settle()
		await check_battle_menus()
		print("MENU_LOCALE ",locale," ",menu.get_viewport_rect().size)
	if problems.is_empty():
		print("MENU_AUDIT_OK")
	get_tree().quit(0 if problems.is_empty() else 1)

func check_battle_menus() -> void:
	GameSession.mode = GameSession.Mode.STORY
	GameSession.mission_index = 0
	GameSession.skip_intro = true
	var arena := preload("res://levels/arena.tscn").instantiate()
	canvas.add_child(arena)
	await settle()
	var hud: Hud = arena._hud
	hud._set_paused(true)
	screen_name = "pause"
	for i in range(-1,hud._pause_sections.size()):
		hud._show_pause_section(i)
		await settle()
		inspect_panel(hud._pause_panel)
	screen_name = "pause gallery"
	hud._show_pause_section(-1)
	var gallery := hud._history_gallery
	var pause_vehicles: Button = null
	for button: Button in hud._pause_panel.find_children("*", "Button", true, false):
		if button.text == Loc.t("HISTORIA: VEHÍCULOS DEL JUEGO"):
			pause_vehicles = button
			break
	check(pause_vehicles != null and pause_vehicles.is_visible_in_tree(), "Vehicles is available in pause")
	if pause_vehicles != null:
		pause_vehicles.pressed.emit()
		await settle()
		check(gallery.is_visible_in_tree() and gallery._counter.visible and not hud._pause_panel.visible and get_tree().paused, "pause opens the full gallery without resuming")
		(gallery.controls.get_child(-1) as Button).pressed.emit()
		await settle()
		check(hud._pause_panel.visible and get_tree().paused and not gallery.is_visible_in_tree(), "closing gallery returns to pause")
	hud._set_paused(false)
	var inspected_target := false
	for other: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if other != hud.tank and arena.is_ancestor_of(other):
			inspected_target = true
			hud.tank.aim_lock = other
			hud._show_history()
			await settle()
			check(gallery.title.text == other.stats.display_name and not gallery._counter.visible, "single target slide")
			check(gallery._viewer._projection_size != Vector3.ZERO, "target model framed")
			check(gallery.size.is_equal_approx(hud.size), "room fills the HUD")
			gallery.closed.emit()
			check(not get_tree().paused and not gallery.is_visible_in_tree(), "resume from target history")
			hud.tank.aim_lock = null
			break
	check(inspected_target, "target available for history")
	hud._open_orders()
	await settle()
	screen_name = "orders"
	inspect_panel(hud._orders_overlay)
	hud._close_orders()
	hud._on_ended(true,Loc.t("¡VICTORIA!"),"")
	hud._show_end_panel()
	await settle()
	screen_name = "results"
	inspect_panel(hud._end_panel)
	for result in hud._end_panel.get_children():
		result.free()
	arena._mode.score = 400
	arena._mode.finish(false,Loc.t("MISIÓN FRACASADA"),Loc.t("%s — TU TANQUE HA SIDO DESTRUIDO") % Loc.t(arena._mode.mission["title"]))
	hud._end_panel.hide()
	hud._show_continue_offer(arena._mode as StoryMode)
	await settle()
	screen_name = "continue"
	inspect_panel(hud._continue_overlay)
	var arcade_texts: Array[String] = []
	for label: Label in hud._continue_overlay.find_children("*", "Label", true, false):
		arcade_texts.append(label.text)
	check(Loc.t("¿CONTINUAR?") in arcade_texts and Loc.t("VER ANUNCIO PARA CONTINUAR") in arcade_texts, "arcade title and ad explanation")
	for button: Button in [hud._continue_yes, hud._continue_no]:
		var expected := Loc.t("SÍ") if button == hud._continue_yes else Loc.t("NO")
		check(button.text == expected and button.icon != null, "localized arcade action with icon: " + expected)
		var font := button.get_theme_font("font")
		var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		var used_width := text_width + button.icon.get_width() + button.get_theme_constant("h_separation") + button.get_theme_stylebox("normal").get_minimum_size().x
		check(button.size.x >= used_width - 1 and button.size.y >= 94, "arcade action and icon fit: " + expected)
	check(hud._continue_clock.seconds == 6 and hud._continue_clock.texture != null, "initial six-second counter")
	hud._continue_no.pressed.emit()
	await settle()
	check(not is_instance_valid(hud._continue_overlay) and hud._end_panel.visible, "No opens the restart menu")
	var restart_found := false
	for button: Button in hud._end_panel.find_children("*", "Button", true, false):
		restart_found = restart_found or button.text == Loc.t("REINICIAR MISIÓN")
	check(restart_found, "localized restart action")
	inspect_panel(hud._end_panel)
	get_tree().paused = false
	arena.queue_free()
	await settle()
