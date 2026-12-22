class_name RankPanel
extends RefCounted
## Lo que se ve de la graduación del jugador (Ranks):
## - chip(): la chapa del menú principal, con la divisa, el nombre de la graduación y la barra
##   de méritos hasta el siguiente ascenso; al tocarla, el escalafón entero;
## - show_ladder(): el escalafón, con cómo se ganan los méritos;
## - show_promotion(): el aviso de ascenso al acabar una partida (con la radio dando la
##   enhorabuena).

const GOLD := Color(0.95, 0.8, 0.4)
const TEXT := Color(0.9, 0.9, 0.84)
const MUTED := Color(0.62, 0.66, 0.6)


## Chapa del menú principal.
static func chip() -> Button:
	var index: int = Ranks.rank()
	var points: int = Ranks.merits()
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(356.0, 86.0)
	button.add_theme_stylebox_override("normal", _box(Color(0.06, 0.07, 0.05, 0.72)))
	button.add_theme_stylebox_override("hover", _box(Color(0.1, 0.12, 0.08, 0.8)))
	button.add_theme_stylebox_override("pressed", _box(Color(0.14, 0.16, 0.1, 0.85)))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10.0
	row.offset_right = -12.0
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.add_child(ServicePanel.Portrait.thumbnail())
	var badge := RankBadge.create(index, 54.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	column.add_child(_label(Ranks.name_of(index), 18 if index > 10 else 23, GOLD))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 10.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _bar(Color(0.2, 0.22, 0.18)))
	bar.add_theme_stylebox_override("fill", _bar(GOLD))
	var low: int = Ranks.MERITS[index]
	var high: int = Ranks.next_threshold(index)
	bar.max_value = maxf(high - low, 1.0)
	bar.value = clampf(points - low, 0.0, bar.max_value) if index < Ranks.TOP else bar.max_value
	column.add_child(bar)
	var detail: String
	if index >= Ranks.TOP:
		detail = Loc.t("%d MÉRITOS · GRADUACIÓN MÁXIMA") % points
	elif index >= 10 and points >= high:
		detail = Loc.t("MEDALLAS") + "  %d / %d" % [ServiceRecord.medals(ServiceRecord.data()).size(), Ranks.REQUIRED[index - 9]]
	elif index == 9 and points >= Ranks.MERITS[10]:
		detail = Loc.t("CORONEL: GANA LAS %d MISIONES") % Ranks.ALL_MISSIONS
	else:
		detail = Loc.t("%d / %d MÉRITOS") % [points, high]
	column.add_child(_label(detail, 15, MUTED))
	button.pressed.connect(func() -> void:
		var host: Node = button.get_tree().current_scene
		if host is Control:
			show_ladder(host))
	return button


static func show_ladder(host: Control) -> Control:
	return ServicePanel.open(host)


## Si se acaba de ascender, lo anuncia encima de `host` (y la radio da la enhorabuena).
static func show_pending_promotion(host: Control) -> bool:
	var index: int = Ranks.take_pending()
	if host == null or not host.is_inside_tree() or (index < 0 and ServiceRecord.awards.is_empty()):
		return false
	show_promotion(host, index)
	return true


static func show_promotion(host: Control, index: int) -> Control:
	var medals := ServiceRecord.awards.duplicate()
	ServiceRecord.awards.clear()
	return _present_award(host,index,medals)


static func preview_medal(host: Control) -> void:
	var medals: Array[int] = [ServiceRecord.RESCUE_MEDAL]
	_present_award(host,-1,medals)


static func _present_award(host: Control, index: int, medals: Array[int]) -> Control:
	var layer := _cover(host)
	layer.color = Color("26201a")
	const Art := preload("res://ui/campaign_art.gd")
	var picture := Art.photo(Art.CASE,Rect2(0,180,864,1170))
	layer.add_child(picture)
	picture.anchor_right = 0.48
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(column)
	column.anchor_left = 0.50
	column.offset_right = -24
	var caption := Loc.t("¡ASCENSO!") if index >= 0 else Loc.t("CONDECORACIÓN")
	var title := _label(caption, 54, GOLD, true)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04))
	title.add_theme_constant_override("outline_size", 10)
	column.add_child(title)
	preload("res://ui/dossier.gd").style_heading(title, title.get_theme_font_size("font_size"))
	column.add_child(preload("res://ui/dossier.gd").heading_rule())
	var badge := RankBadge.create(index if index >= 0 else 11 + medals[0] % 5, 120)
	if index < 0:
		badge.ribbon = ServiceRecord.ribbon_of(medals[0])
	picture.add_child(badge)
	var place := func() -> void:
		var ratio := minf(picture.size.x / 864.0, picture.size.y / 1170.0)
		badge.size = Vector2.ONE * 195 * ratio
		badge.custom_minimum_size = Vector2.ZERO
		badge.pivot_offset = badge.size * 0.5
		badge.position = picture.size * 0.5 + Vector2(16,202) * ratio - badge.size * 0.5
	picture.resized.connect(place)
	place.call()
	if index >= 0:
		column.add_child(_label(Loc.t("AHORA ERES %s") % Ranks.name_of(index), 34, TEXT, true))
	if not medals.is_empty():
		var names := PackedStringArray()
		for id in medals:
			names.append(ServiceRecord.title(id))
		var list := _label("  ·  ".join(names), 23, GOLD, true)
		list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(list)
	column.add_child(_label(Loc.t("TUS MÉRITOS: %d") % Ranks.merits(), 20, MUTED, true))
	column.add_child(_label(Loc.t("TOCA PARA CONTINUAR"), 16, MUTED, true))
	# La chapa entra creciendo, como si la prendieran en la guerrera.
	layer.modulate.a = 0.0
	badge.rotation_degrees = -10.0
	badge.scale = Vector2(0.3, 0.3)
	var tween := layer.create_tween().set_parallel(true)
	tween.tween_property(layer, "modulate:a", 1.0, 0.35)
	tween.tween_property(badge, "scale", Vector2(1.0,0.82), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if index >= 0:
		host.get_tree().call_group(&"voice", &"say", "promotion", VoiceManager.Priority.CRITICAL)
	# Se va sola a los 7 s.
	var closer := layer.create_tween()
	closer.tween_interval(7.0)
	closer.tween_callback(layer.queue_free)
	return layer


## Capa oscura a pantalla completa encima de todo `host`, que se cierra al tocarla.
static func _cover(host: Control) -> Control:
	var layer := ColorRect.new()
	layer.color = Color(0.0, 0.0, 0.0, 0.62)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			layer.queue_free())
	host.add_child(layer)
	return layer


static func _label(text: String, font_size: int, color: Color, centred: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centred:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func _box(color: Color, pad: float = 8.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Color(0.78, 0.62, 0.3, 0.7)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad
	box.content_margin_bottom = pad
	return box


static func _bar(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box
