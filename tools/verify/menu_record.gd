extends Node

func _ready() -> void:
	GameSettings.ensure_loaded()
	var menu = load("res://levels/main_menu.tscn").instantiate()
	add_child(menu)
	for code in Loc.LANGUAGES:
		GameSettings.set_language(code)
		menu._page_mode()
		for i in 5:
			await get_tree().process_frame
		var photo := menu._rank_chip.find_child("CommanderPhoto",true,false) as TextureRect
		assert(photo and photo.size.x >= 50 and photo.size.y >= 60)
		assert(menu._rank_chip.get_global_rect().encloses(photo.get_global_rect()))
		assert(not menu._rank_chip.get_global_rect().intersects(menu._title.get_global_rect()))
		assert(not menu._rank_chip.get_global_rect().intersects(menu._flag.get_global_rect()))
		var world: Button = menu._content.get_child(1)
		assert(world.text.begins_with(Loc.t("COMPETICIÓN MUNDIAL")))
		assert(world.get_global_rect().encloses(world.get_child(0).get_global_rect()))
		world.pressed.emit()
		var competition = menu.get_child(-1)
		assert(competition is WorldCompetition)
		for j in 3:
			await get_tree().process_frame
		assert(competition.get_viewport_rect().encloses(competition.get_child(0).get_global_rect()))
		assert(competition._online_buttons.size() == 5)
		assert(competition._online_buttons[0].disabled == not PlayLink.available())
		competition.queue_free()
		await get_tree().process_frame
		var b: Button = menu._content.get_child(2)
		var badge: Control = b.get_child(0)
		print(code, " ", menu.needed_height(), " ", b.text.get_slice("\n", 0))
		assert(menu.needed_height() <= 720.0)
		assert(menu._content.get_child_count() == 6)
		for card in menu._content.get_children():
			assert(menu.get_viewport_rect().encloses(card.get_global_rect()))
			assert(not menu._rank_chip.get_global_rect().intersects(card.get_global_rect()))
		assert(b.text.begins_with(Loc.t("MI HISTORIAL MILITAR")))
		assert(b.get_global_rect().encloses(badge.get_global_rect()))
		b.pressed.emit()
		var view = menu.get_child(-1)
		assert(view is ServicePanel and view.tabs.get_child_count() == 5)
		assert(view.tabs.get_child(0).text == Loc.t("EXPEDIENTE"))
		assert(PlayLink.rank_text("17").contains("17"))
		for i in 40:
			assert(ServiceRecord.title(i).begins_with(Loc.t(ServiceRecord.TITLES[int(i / 5.0)])))
		for i in 16:
			assert(Ranks.name_of(i) == Loc.tc(Ranks.NAMES[i], "rango"))
		for tab_index in 6:
			view._show_tab(tab_index)
			for frame in 4:
				await get_tree().process_frame
			assert(view.get_viewport_rect().encloses(view.tabs.get_global_rect()))
			assert(view.body.size.x <= view.scroll.size.x)
		view.queue_free()
		await get_tree().process_frame
	menu.queue_free()
	for i in 6:
		await get_tree().process_frame
	print("MENU_RECORD_OK")
	get_tree().quit()
