class_name VehicleGallery
extends Control
## La diapositiva usa las coordenadas de la fotografía. Al cambiar de formato,
## la tela, el vehículo y la tipografía reciben la misma transformación.

signal closed

const ROOM := preload("res://assets/campaign_art/officers_projection.webp")
const Dossier := preload("res://ui/dossier.gd")
const INK := Color("302e28")

var stage := TextureRect.new()
var model_mount := MarginContainer.new()
var title := Label.new()
var history := Label.new()
var figures := Label.new()
var controls := HBoxContainer.new()
var history_scroll := ScrollContainer.new()
var _viewer := TankViewer.new()
var _previous: Button
var _following: Button
var _counter := Label.new()
var _index := 0

static var _entries: Array[Dictionary] = []


## Todos los vehículos, sin repetir, con el frente y bando en que aparecen (para su pintura).
static func entries() -> Array[Dictionary]:
	if _entries.is_empty():
		var seen: Dictionary = {}
		for faction in [Fronts.Faction.ALLIES, Fronts.Faction.AXIS]:
			for front in [Fronts.Id.NORMANDY, Fronts.Id.AFRICA, Fronts.Id.KURSK]:
				for id: String in Fronts.ROSTERS[front][faction]:
					if not seen.has(id):
						seen[id] = true
						_entries.append({"id": id, "front": front, "faction": faction})
	return _entries


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	var surround := ColorRect.new()
	surround.color = Color("191815")
	surround.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(surround)
	surround.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.texture = ROOM
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	stage.size = ROOM.get_size()
	add_child(stage)

	var heading := Label.new()
	heading.text = Loc.t("SALA DE OFICIALES")
	_place_text(heading, Rect2(349, 141, 660, 34), 25)
	heading.add_theme_font_override("font", Dossier.font(Dossier.TYPE))
	_place_text(_counter, Rect2(1006, 141, 175, 34), 24)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rule(Vector2(350, 187), 832)
	_place_text(title, Rect2(347, 201, 830, 64), 43)
	title.add_theme_font_override("font", Dossier.font(Dossier.BOLD))

	stage.add_child(history_scroll)
	history_scroll.position = Vector2(350, 271)
	history_scroll.size = Vector2(465, 264)
	history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	history_scroll.follow_focus = true
	history_scroll.add_child(history)
	history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	history.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	history.size_flags_horizontal = SIZE_EXPAND_FILL
	history.add_theme_color_override("font_color", INK)
	history.add_theme_constant_override("line_spacing", 0)

	stage.add_child(model_mount)
	model_mount.position = Vector2(813, 207)
	model_mount.size = Vector2(391, 329)
	_viewer.project_on_canvas()
	model_mount.add_child(_viewer)
	# La vara y la mano están delante de la tela: recomponer esa silueta de la foto.
	var pointer := Polygon2D.new()
	pointer.polygon = PackedVector2Array([
		Vector2(990,377), Vector2(1147,456), Vector2(1168,455), Vector2(1183,464),
		Vector2(1210,469), Vector2(1210,507), Vector2(1186,499), Vector2(1186,483),
		Vector2(1170,484), Vector2(1157,480), Vector2(1148,472), Vector2(1148,466),
		Vector2(1141,466), Vector2(1140,459), Vector2(990,380)])
	pointer.texture = ROOM
	pointer.uv = pointer.polygon
	pointer.antialiased = true
	stage.add_child(pointer)
	_rule(Vector2(350, 545), 810)
	_place_text(figures, Rect2(354, 550, 801, 41), 24)

	add_child(controls)
	controls.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	controls.offset_left = 14
	controls.offset_right = -14
	controls.offset_top = -80
	controls.offset_bottom = -18
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 10)
	controls.mouse_filter = MOUSE_FILTER_IGNORE
	_previous = _make_button(Loc.t("◀ ANTERIOR"))
	_previous.pressed.connect(func() -> void: show_index(_index - 1))
	controls.add_child(_previous)
	_following = _make_button(Loc.t("SIGUIENTE ▶"))
	_following.pressed.connect(func() -> void: show_index(_index + 1))
	controls.add_child(_following)
	var expand := _make_button(Loc.t("PANTALLA COMPLETA"))
	expand.pressed.connect(_open_projection)
	controls.add_child(expand)
	var close := _make_button(Loc.t("CERRAR"))
	close.pressed.connect(func() -> void: closed.emit())
	controls.add_child(close)
	resized.connect(_layout_room)


func _place_text(label: Label, rect: Rect2, pixels: int) -> void:
	stage.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = MOUSE_FILTER_IGNORE


func _rule(at: Vector2, width: float) -> void:
	var line := ColorRect.new()
	line.color = Color("5954478f")
	line.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(line)
	line.position = at
	line.size = Vector2(width, 2)


func _layout_room() -> void:
	var source := ROOM.get_size()
	var cover := maxf(size.x / source.x, size.y / source.y)
	# Conservar al instructor en tabletas y la tela entera en móviles muy anchos.
	var factor := minf(cover, minf(size.x / 1420.0, size.y / 700.0))
	stage.scale = Vector2.ONE * factor
	var margin := (size - source * factor) * 0.5
	stage.position = Vector2(margin.x, maxf(margin.y, -44.0 * factor))


## Mantiene el modelo y su orientación al ampliar y al volver a la ficha.
func _open_projection() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var backdrop := ColorRect.new()
	backdrop.color = Color("e4dfd0")
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mount := MarginContainer.new()
	backdrop.add_child(mount)
	mount.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		mount.add_theme_constant_override("margin_" + side, 22)
	_viewer.reparent(mount, false)
	var close := _make_button(Loc.t("CERRAR"))
	backdrop.add_child(close)
	close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	close.position += Vector2(-24, 24)
	close.pressed.connect(func() -> void:
		_viewer.reparent(model_mount, false)
		layer.queue_free())


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(170, 56)
	button.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed"]:
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("24231fee") if state == "normal" else Color("4a463c")
		skin.border_color = Color("aaa086")
		skin.set_border_width_all(1)
		skin.set_corner_radius_all(3)
		skin.content_margin_left = 20
		skin.content_margin_right = 20
		button.add_theme_stylebox_override(state, skin)
	return button


## Muestra un vehículo concreto (el objetivo fijado), sin botones de pasar.
func show_stats(stats: TankStats, paint: Dictionary, browsing: bool = false) -> void:
	var description := Loc.t(stats.history) if not stats.history.is_empty() else Loc.t(stats.description)
	var values := [roundi(stats.max_armor), roundi(stats.damage), roundi(stats.max_speed * 3.6)]
	title.text = stats.display_name
	history.text = description
	# Reservar el ancho de la barra evita que aparezca/desaparezca al ajustar la letra.
	history.size.x = history_scroll.size.x - history_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	for pixels in range(25, 19, -1):
		history.add_theme_font_size_override("font_size", pixels)
		if history.get_minimum_size().y <= history_scroll.size.y:
			break
	history_scroll.scroll_vertical = 0
	figures.text = Loc.t("BLINDAJE %d   ATAQUE %d   VELOCIDAD %d km/h") % values
	_viewer.show_tank(stats, paint)
	_previous.visible = browsing
	_following.visible = browsing
	_counter.visible = browsing


## Galería: el vehículo número `index` (da la vuelta al llegar a los extremos).
func show_index(index: int) -> void:
	var list: Array[Dictionary] = entries()
	_index = wrapi(index, 0, list.size())
	var entry: Dictionary = list[_index]
	var stats: TankStats = Fronts.tank(entry["id"])
	show_stats(stats, Fronts.paint(entry["front"], entry["faction"], stats.nation), true)
	_counter.text = "%d / %d" % [_index + 1, list.size()]
