extends Control

class FakeGames extends RefCounted:
	signal cloud_result(request: String, event: String, player: String, raw: String)
	signal games_result(event: String, value: String)
	var requests: Array = []

	func snapshot(request: String, prompt: bool, player: String, expected: String, data: String) -> void:
		requests.append([request, prompt, player, expected, data])

	func reply(event: String, raw := "", player := "one") -> void:
		cloud_result.emit(requests.back()[0], event, player, raw)

func _ready() -> void:
	# Use an isolated XDG_DATA_HOME. Never run on an existing save or a real account.
	if PlayLink.available() or FileAccess.file_exists(GameSession.PROGRESS_PATH) or FileAccess.file_exists(CloudSave.PATH):
		get_tree().quit(2)
		return
	var api := FakeGames.new()
	CloudSave._attach(api)
	Ranks.merits()
	ServiceRecord.record(GameSession.Mode.CTF, true, 1, 42, "A", 10, [])
	GameSession.record_ctf_win()
	assert(CloudSave.pending() and api.requests.is_empty())
	await get_tree().create_timer(0.7).timeout
	assert(api.requests.size() == 1 and not api.requests.back()[1])
	api.reply("error")
	assert(CloudSave.pending() and not CloudSave._timer.is_stopped())
	var disk := ConfigFile.new()
	assert(disk.load(CloudSave.PATH) == OK and disk.get_value("sync", "pending"))
	CloudSave._timeout()
	api.reply("preview")
	var original := PlayLink.pack()
	assert(api.requests.back().slice(1) == [false, "one", "", original])
	assert(PlayLink.unpack(original).ranks.merits == Ranks.CTF_WIN)
	# A second result during the write must not get lost.
	GameSession.mark_tutorial("completed")
	api.reply("saved")
	assert(CloudSave.pending())
	CloudSave._timeout()
	api.reply("preview", original)
	var latest := PlayLink.pack()
	assert(api.requests.back().slice(1) == [false, "one", original, latest])
	api.reply("saved")
	assert(not CloudSave.pending())
	# A second phone modified the cloud copy. Neither save can be overwritten.
	CloudSave.queue_save()
	CloudSave._timeout()
	var count := api.requests.size()
	api.reply("preview", original)
	assert(api.requests.size() == count and CloudSave._blocked and PlayLink.pack() == latest)
	CloudSave.preview()
	assert(api.requests.back()[1])
	api.reply("preview", original)
	assert(CloudSave.restore(original) and PlayLink.pack() == original)
	assert(not CloudSave.pending() and not CloudSave._blocked)
	CloudSave.set_enabled(false)
	GameSession.mark_tutorial("completed")
	assert(CloudSave._timer.is_stopped())
	CloudSave.set_enabled(true)
	CloudSave._timeout()
	api.reply("preview", "", "two")
	assert(CloudSave._blocked and api.requests.back()[4] == "")
	CloudSave.preview()
	api.reply("preview", original)
	CloudSave.save_manual(original)
	assert(api.requests.back()[4] == latest)
	api.reply("saved")
	assert(not CloudSave.pending() and not CloudSave._blocked)
	CloudSave.queue_save()
	CloudSave._timeout()
	var expired: String = api.requests.back()[0]
	CloudSave._timeout()
	CloudSave._timeout()
	api.cloud_result.emit(expired, "preview", "one", "")
	assert(CloudSave._operation == "auto_read")
	api.reply("preview", latest)
	assert(not CloudSave.pending())
	# Change between preview and commit, including a native snapshot conflict.
	CloudSave.preview()
	api.reply("preview", latest)
	CloudSave.save_manual(latest)
	api.reply("preview", original)
	assert(CloudSave._blocked)
	CloudSave.preview()
	api.reply("conflict")
	assert(CloudSave._blocked and PlayLink.pack() == latest)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := ServicePanel.open(self)
	for language in Loc.LANGUAGES:
		Loc.apply(language)
		view._show_tab(0)
		for j in 4:
			await get_tree().process_frame
		var toggles := view.body.find_children("*","CheckButton",true,false)
		assert(toggles.size() == 1)
		assert(toggles[0].text == Loc.t("Guardado automático en Google Play Games"))
		assert(view.body.size.x <= view.scroll.size.x)
		view._show_tab(5)
		await get_tree().process_frame
		assert(CloudSave.status_changed.get_connections().size() == 1)
	view._notice("OK")
	assert(view.get_child(-1) is AcceptDialog)
	view.queue_free()
	await get_tree().process_frame
	print("CLOUD_SAVE_OK")
	get_tree().quit()
