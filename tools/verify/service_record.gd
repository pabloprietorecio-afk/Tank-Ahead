extends Node

class AndroidPhotoProbe extends RefCounted:
	signal portrait_result(encoded: String)
	func has_java_method(method: StringName) -> bool:
		return method == &"pickPortrait"

class PlayProbe:
	var unlocked := []
	var scores := {}
	var requested_board := ""
	var request := ""
	func login() -> void:
		pass
	func loadWeekly(id: String, token: String) -> void:
		requested_board = id
		request = token
	func unlock(id: String) -> void:
		unlocked.append(id)
	func submit(id: String, value: int) -> void:
		scores[id] = value

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# Use an isolated XDG_DATA_HOME. Never replace a user's save.
	if FileAccess.file_exists(GameSession.PROGRESS_PATH) or FileAccess.file_exists(ServicePanel.Portrait.PATH):
		get_tree().quit(2)
		return
	var cfg := ConfigFile.new()
	cfg.set_value("campaign","f0_c0", 8)
	cfg.set_value("survival","best_wave", 6)
	cfg.save(GameSession.PROGRESS_PATH)
	assert(Ranks.merits() == 860)
	assert(Ranks.rank_for(20000, 47, 40) == 9)
	assert(Ranks.rank_for(20000, 48, 0) == 10)
	assert(Ranks.rank_for(20000, 48, 29) == 14)
	assert(Ranks.rank_for(20000, 48, 30) == 15)
	var d := ServiceRecord.data()
	assert(d.missions == 8 and d.wave == 6 and d.games == 0)
	for i in 12:
		ServiceRecord.record(GameSession.Mode.CTF, true, 2, 60, "A", 10, ServiceRecord.medals(ServiceRecord.data()))
	assert(ServiceRecord.week_at(284399) + 1 == ServiceRecord.week_at(284400))
	assert(ServiceRecord.seconds_left(284399) == 1)
	assert(ServiceRecord.seconds_left(284400) == 604800)
	ServiceRecord.begin_challenge()
	GameSession.resolve_front()
	var survival := SurvivalMode.new()
	GameSettings.ensure_loaded()
	var saved_level := GameSettings.difficulty
	for wave in range(1, 31):
		var expected := survival.wave_composition(wave)
		for level in 4:
			GameSettings.difficulty = level
			assert(GameSettings.effective_difficulty() == 2 and GameSettings.batch_extra() == 1)
			assert(survival.wave_composition(wave) == expected)
	survival.free()
	ServiceRecord.challenge = 0
	assert(GameSettings.effective_difficulty() == 3)
	GameSettings.difficulty = saved_level
	ServiceRecord.begin_challenge()
	for score in [70,20]:
		PlayLink.competing = score == 20
		ServiceRecord.record(GameSession.Mode.SURVIVAL, false, 0, 60, "B", score, [])
	d = ServiceRecord.data()
	assert(d.games == 14 and d.wins == 12 and d.streak == 12 and d.flags == 24)
	assert(d.best == 70 and d.weeks == 1 and d.history.size() == 10)
	assert(d.missions == 8 and Ranks.merits() == 860)
	var probe := PlayProbe.new()
	PlayLink.publish(probe)
	assert(PlayLink.ACHIEVEMENTS.size() == 40 and probe.scores.size() == 6)
	var all_ids := {}
	for id in PlayLink.ACHIEVEMENTS.values() + PlayLink.BOARDS.values():
		assert(not all_ids.has(id))
		all_ids[id] = true
	for i in 40:
		assert(probe.unlocked.has(PlayLink.ACHIEVEMENTS[i]) == ServiceRecord.medals(d).has(i))
	assert(probe.scores[PlayLink.BOARDS.weekly] == 20)
	PlayLink.competing = false
	var offline := PlayProbe.new()
	PlayLink.publish(offline)
	assert(not offline.scores.has(PlayLink.BOARDS.weekly))
	assert(probe.scores[PlayLink.BOARDS.merits] == 860)
	assert(probe.scores[PlayLink.BOARDS.flags] == 24)
	var raw := PlayLink.pack()
	assert(not PlayLink.restore("{}"))
	assert(PlayLink.unpack(raw.replace('"games":14', '"games":-1')).is_empty())
	Ranks.add(100)
	assert(PlayLink.restore(raw))
	assert(Ranks.merits() == 860 and ServiceRecord.data().games == 14)
	assert(PlayLink.pack() == raw)
	var host := Control.new()
	add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_check_weekly_list(host, probe)
	var plugin := AndroidPhotoProbe.new()
	assert(not plugin.has_method("pickPortrait"))
	assert(ServicePanel._can_pick_photo(plugin))
	assert(not ServicePanel._can_pick_photo(null))
	assert(not ServicePanel._can_pick_photo(offline))
	var chip := RankPanel.chip()
	host.add_child(chip)
	var thumbnail := chip.find_child("CommanderPhoto",true,false) as TextureRect
	assert(thumbnail.texture == ServicePanel.Portrait.DEFAULT)
	var sample := Image.create(960,720,false,Image.FORMAT_RGB8)
	sample.fill(Color.BLUE)
	sample.fill_rect(Rect2i(190,0,580,720),Color.RED)
	var file := ServicePanel.open(host)
	file._photo_result(Marshalls.raw_to_base64(sample.save_jpg_to_buffer()))
	assert(FileAccess.file_exists(ServicePanel.Portrait.PATH))
	assert(thumbnail.texture != ServicePanel.Portrait.DEFAULT)
	assert(thumbnail.texture.get_size() == Vector2(480,600))
	file.queue_free()
	await get_tree().process_frame
	file = ServicePanel.open(host)
	var saved := Image.load_from_file(ServicePanel.Portrait.PATH)
	assert(saved.get_size() == Vector2i(480,600))
	assert(saved.get_pixel(0,0).r > saved.get_pixel(0,0).b)
	assert(sample.get_pixel(0,0) == Color.BLUE)
	assert(not ServicePanel.Portrait.save(null))
	assert(PlayLink.pack() == raw)
	assert(ServicePanel.Portrait.current_photo().get_size() == Vector2(480,600))
	file._remove_photo()
	assert(thumbnail.texture == ServicePanel.Portrait.DEFAULT)
	assert(not FileAccess.file_exists(ServicePanel.Portrait.PATH))
	assert(PlayLink.pack() == raw)
	file.queue_free()
	await get_tree().process_frame
	for language in ["es","en"]:
		Loc.language = language
		var view := ServicePanel.open(host)
		for index in 5:
			view._show_tab(index)
			await get_tree().process_frame
			await get_tree().process_frame
			assert(view.body.get_child_count() > 0)
			assert(view.size.x <= host.size.x)
		view.queue_free()
		await get_tree().process_frame
	print("SERVICE_RECORD_OK")
	get_tree().quit()

func _check_weekly_list(host: Control, probe: PlayProbe) -> void:
	var view := WorldCompetition.new()
	host.add_child(view)
	view._games = probe
	view._busy(false)
	view._request("weekly")
	view._result("ready", "")
	assert(probe.requested_board == PlayLink.BOARDS.weekly)
	view._weekly_scores("expired", "[]")
	assert(view._scores == null and view._pending == "loading_scores")
	view._weekly_scores(probe.request, '[["1","選手","6.380"],["2","Pilot","500"]]')
	var rows := view._scores.get_child(0)
	assert(rows.get_child_count() == 2 and not view._menu.visible)
	assert(rows.get_child(0).get_child(1).text == "選手")
	assert(rows.get_child(0).get_child(2).text == "6.380")
	view._back()
	assert(view._menu.visible)
	view._request("weekly")
	view._result("ready", "")
	view._weekly_scores(probe.request, "[]")
	assert(view._scores != null and not view._status.text.is_empty())
	var empty_message := view._status.text
	view._back()
	view._request("weekly")
	view._result("ready", "")
	view._weekly_scores(probe.request, "")
	assert(view._scores == null and view._status.text != empty_message and view._pending.is_empty())
	view.free()
