extends Node

var _click := AudioStreamPlayer.new()

## El destello es hijo del botón. Sigue su transformación y nunca intercepta el toque.
func _ready() -> void:
	AudioSetup.ensure()
	_click.stream = preload("res://assets/audio/menu_click.wav")
	_click.bus = AudioSetup.SFX
	_click.volume_db = -11.0
	_click.max_polyphony = 3
	_click.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_click)
	get_tree().node_added.connect(_observe)


func _observe(node: Node) -> void:
	if node is BaseButton and not node.button_down.is_connected(flash.bind(node)):
		node.button_down.connect(flash.bind(node))
		node.pressed.connect(play_click)
	elif node is PopupMenu and not node.id_pressed.is_connected(play_click.unbind(1)):
		node.id_pressed.connect(play_click.unbind(1))


func play_click() -> void:
	_click.play()


func flash(button: BaseButton) -> void:
	if button.disabled or not button.is_visible_in_tree():
		return
	var light := ColorRect.new()
	light.color = Color(1.0, 0.84, 0.46, 0.35)
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.show_behind_parent = false
	button.add_child(light, false, Node.INTERNAL_MODE_BACK)
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := light.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(light, "modulate:a", 0.0, 0.22)
	tween.tween_callback(light.queue_free)
