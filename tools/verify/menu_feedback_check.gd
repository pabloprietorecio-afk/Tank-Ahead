extends Control

func _ready() -> void:
	run.call_deferred()

func tap_action(button: BaseButton, down: bool) -> void:
	var evt := InputEventAction.new()
	evt.action = &"ui_accept"
	evt.pressed = down
	button.grab_focus()
	get_viewport().push_input(evt)

func run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var button := Button.new()
	button.text = "Aceptar"
	add_child(button)
	var picker := OptionButton.new()
	picker.add_item("ES",1)
	picker.add_item("EN",2)
	add_child(picker)
	await get_tree().process_frame
	var click: AudioStreamPlayer = PressFeedback._click
	assert(click.stream.get_length() > .02 and click.stream.get_length() < .12)
	assert(click.bus == AudioSetup.SFX)
	tap_action(button,true)
	assert(not click.playing)
	tap_action(button,false)
	assert(click.playing)
	click.stop()
	button.disabled = true
	tap_action(button,true)
	tap_action(button,false)
	assert(not click.playing)
	get_tree().paused = true
	picker.get_popup().id_pressed.emit(2)
	assert(click.playing)
	get_tree().paused = false
	click.stop()
	var atlas := preload("res://ui/front_atlas.gd").new()
	atlas.missions.assign([0,1,2])
	add_child(atlas)
	await get_tree().process_frame
	var at := atlas.mission_rows.position+(atlas.mission_rows.get_child(1) as Control).get_rect().get_center()
	for down in [true,false]:
		var evt := InputEventMouseButton.new()
		evt.button_index = MOUSE_BUTTON_LEFT
		evt.pressed = down
		evt.position = at
		atlas._gui_input(evt)
		assert(click.playing == (not down))
	assert(atlas.index == 1)
	click.stop()
	for down in [true,false]:
		var evt := InputEventMouseButton.new()
		evt.button_index = MOUSE_BUTTON_LEFT
		evt.pressed = down
		evt.position = at if down else at+Vector2(-58,0)
		atlas._gui_input(evt)
	assert(not click.playing)
	print("PASS committed menu press, disabled control, paused popup, atlas tap and swipe")
	get_tree().quit()
