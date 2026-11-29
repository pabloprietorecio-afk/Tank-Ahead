class_name ControlsPanel
extends VBoxContainer
## Versión de PC: lista de teclas cambiables (PcControls). Se pulsa la tecla de una acción y luego
## la tecla nueva; Esc cancela. Si la tecla ya era de otra acción, se intercambian. Va en el menú
## principal (OPCIONES → CONTROLES) y en el menú de pausa.

## Tamaños: en la pausa caben holgados; en el menú principal, más justos (columna de 620).
var font_size: int = 20
var key_width: float = 130.0
var label_width: float = 250.0
var row_height: float = 38.0
## Fila de abajo: RESTABLECER y, si quien lo pone quiere, su botón VOLVER al lado.
var footer: HBoxContainer

var _buttons: Dictionary = {}
var _waiting: StringName = &""
var _note: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 8)
	PcControls.ensure_loaded()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	for entry: Array in PcControls.ACTIONS:
		var label := Label.new()
		label.text = Loc.t(entry[1])
		label.custom_minimum_size.x = label_width
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", font_size)
		grid.add_child(label)
		var button := Button.new()
		button.custom_minimum_size = Vector2(key_width, row_height)
		button.add_theme_font_size_override("font_size", font_size)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_wait_for.bind(entry[0]))
		grid.add_child(button)
		_buttons[entry[0]] = button
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 2.0 * (label_width + key_width) + 30.0
	_note.add_theme_font_size_override("font_size", font_size - 2)
	_note.add_theme_color_override("font_color", Color(0.82, 0.84, 0.78))
	add_child(_note)
	footer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	add_child(footer)
	var reset := Button.new()
	reset.text = Loc.t("RESTABLECER TECLAS")
	reset.add_theme_font_size_override("font_size", font_size)
	reset.custom_minimum_size = Vector2(0.0, row_height + 8.0)
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void:
		_waiting = &""
		PcControls.reset()
		_refresh(Loc.t("Teclas de entrada restablecidas.")))
	footer.add_child(reset)
	_refresh("")


func _default_note() -> String:
	return Loc.t("Pulsa una tecla de la lista y luego la nueva (Esc cancela). Ratón: torreta, clic dispara, clic derecho prismáticos.")


func _refresh(note: String) -> void:
	for action: StringName in _buttons:
		var button: Button = _buttons[action]
		button.text = Loc.t("PULSA UNA TECLA…") if action == _waiting else PcControls.name_of(action)
		button.modulate = Color(1.0, 0.85, 0.3) if action == _waiting else Color.WHITE
	_note.text = note if note != "" else _default_note()


func _wait_for(action: StringName) -> void:
	_waiting = &"" if _waiting == action else action
	_refresh("")


func is_waiting() -> bool:
	return _waiting != &""


## La tecla nueva se recoge antes que nada (para que no haga además su acción en la partida).
func _input(event: InputEvent) -> void:
	if _waiting == &"" or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	var code: int = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	var action: StringName = _waiting
	_waiting = &""
	if code == KEY_ESCAPE:
		_refresh("")
		return
	if code == KEY_F11:
		_refresh(Loc.t("F11 es la de pantalla completa y no se puede usar."))
		return
	var swapped: StringName = PcControls.bind(action, code)
	var note: String = ""
	if swapped != &"":
		note = Loc.t("%s ya era de «%s»: esa acción pasa a %s.") % [PcControls.key_name(code), Loc.t(_label_of(swapped)), PcControls.name_of(swapped)]
	_refresh(note)


func _label_of(action: StringName) -> String:
	for entry: Array in PcControls.ACTIONS:
		if entry[0] == action:
			return entry[1]
	return String(action)
