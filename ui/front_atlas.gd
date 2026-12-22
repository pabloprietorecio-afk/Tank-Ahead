extends Control
signal selected(choice: int)
signal back

const ART := preload("res://ui/dossier.gd")
const CHECKED := preload("res://assets/campaign_art/checked.svg")
const UNCHECKED := preload("res://assets/campaign_art/unchecked.svg")
const ROW_LEFT := 12
const ICON_GAP := 5
const ROW_FONT_SIZE := 24

# Trazos de bolígrafo: forma y presión ligeramente distintas en cada estrella.
class MissionInk extends Control:
	const PEN := Color("9b3024e8")
	const MARKER := Color(0.608,0.188,0.141,0.70)
	const STAR_STEP := 21.0
	const STAR_GAP := 11.0
	const STAR_PATH := [
		Vector2(0,-8), Vector2(2.4,-2.8), Vector2(8,-2.4), Vector2(4,1.8),
		Vector2(5.2,7.1), Vector2(0.1,4.4), Vector2(-4.9,7.5), Vector2(-3.9,1.7),
		Vector2(-8,-2.1), Vector2(-2.2,-2.7), Vector2(0.4,-8.3),
	]
	var caption: Label
	var prefix_width: float
	var star_count: int
	var row_seed: int

	func _draw() -> void:
		if caption == null:
			return
		var face := caption.get_theme_font("font")
		var title_length := minf(caption.size.x,face.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x)
		var start := caption.position.x + prefix_width + 1.0
		var finish := caption.position.x + title_length
		if finish <= start:
			return
		var y := (size.y * 0.5) - 0.5
		var points := PackedVector2Array()
		for i in range(13):
			var t := float(i) / 12.0
			points.append(Vector2(lerpf(start,finish,t),y+lerpf(1.7,-1.7,t)+sin(t*11.0+row_seed*0.8)*0.63))
		# Una sola pasada: la opacidad no se acumula en el centro del trazo.
		draw_polyline(points,MARKER,2.85,true)
		for i in range(star_count):
			var star := PackedVector2Array()
			var angle: float = [-0.17,0.10,-0.06][(row_seed+i)%3]
			var at := Vector2(finish+STAR_GAP+8.0+STAR_STEP*i,y+sin(row_seed+i)*1.45)
			for j in range(STAR_PATH.size()):
				var local: Vector2 = STAR_PATH[j]
				local.y += sin((row_seed+i+1)*(j+1))*0.37
				star.append(local.rotated(angle)+at)
			draw_polyline(star,PEN,1.63,true)

const MAPS := [
	preload("res://assets/campaign_art/map_normandy.webp"),
	preload("res://assets/campaign_art/map_africa.webp"),
	preload("res://assets/campaign_art/map_kursk.webp")
]
const SATELLITES := [
	preload("res://assets/campaign_art/satellite_normandy.webp"),
	preload("res://assets/campaign_art/satellite_africa.webp"),
	preload("res://assets/campaign_art/satellite_kursk.webp")
]
const HEIGHTS := [
	preload("res://assets/campaign_art/height_normandy.png"),
	preload("res://assets/campaign_art/height_africa.png"),
	preload("res://assets/campaign_art/height_kursk.png")
]
var index := 0
var missions: Array[int] = []
var counter := Label.new()
const ROWS_PER_SHEET := 6
var mission_rows := VBoxContainer.new()
var sheet_index := 0
var satellite: TextureRect
var confirm: Button
var title := Label.new()
var vehicle := Label.new()
var page := TextureRect.new()
var relief := SubViewport.new()
var terrain := ShaderMaterial.new()
var active_pointer := -2
var origin := Vector2.ZERO
var tap_candidate := false
var pressed_row: CheckBox
var motion: Tween

func _ready() -> void:
	size = Vector2(881,457)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for label in [title,vehicle,counter]:
		add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font",ART.font(ART.TYPE))
		label.add_theme_color_override("font_color",ART.INK)
	title.position = Vector2(190,0)
	title.size = Vector2(501,50)
	ART.style_heading(title)
	var rule := ART.heading_rule(8)
	add_child(rule)
	rule.position = Vector2(378,48)
	rule.size = Vector2(124,8)
	page.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)
	page.position = Vector2(47,95)
	page.size = Vector2(786,249)
	vehicle.position = Vector2(215,350)
	vehicle.size = Vector2(450,45)
	vehicle.add_theme_font_size_override("font_size",22)
	counter.position = Vector2(300,54)
	counter.size = Vector2(280,36)
	counter.add_theme_font_size_override("font_size",24)
	counter.add_theme_color_override("font_color",ART.RED)
	_button("◀",Vector2(110,0),Vector2(82,76),func(): turn(-1))
	_button("▶",Vector2(692,0),Vector2(82,76),func(): turn(1))
	mission_rows.mouse_filter = MOUSE_FILTER_IGNORE
	mission_rows.position = Vector2(53,96)
	mission_rows.size = Vector2(776,300)
	mission_rows.add_theme_constant_override("separation",1)
	add_child(mission_rows)
	sheet_index = floori(float(index)/ROWS_PER_SHEET)
	_button(Loc.t("◀ VOLVER"),Vector2(55,401),Vector2(240,52),func(): back.emit())
	confirm = _button(Loc.t("SELECCIONAR" if missions.is_empty() else "CONTINUAR") + "  ›",Vector2(556,401),Vector2(272,52),func(): selected.emit(index if missions.is_empty() else missions[index]))
	relief.size = Vector2i(516,372)
	add_child(relief)
	if missions.is_empty():
		relief.disable_3d = true
		satellite = TextureRect.new()
		satellite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		satellite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		satellite.size = Vector2(relief.size)
		relief.add_child(satellite)
	else:
		_build_relief()
	_display()

func _button(caption: String, at: Vector2, dimensions: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = at
	button.size = dimensions
	button.flat = true
	button.begin_bulk_theme_override()
	button.add_theme_font_override("font",ART.font(ART.PEN))
	button.add_theme_font_size_override("font_size",45 if caption in ["◀","▶"] else 34)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,ART.INK)
	button.add_theme_color_override("font_disabled_color",ART.FADED)
	button.end_bulk_theme_override()
	button.pressed.connect(callback)
	add_child(button)
	return button

func _build_relief() -> void:
	relief.own_world_3d = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("26372e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	var world := WorldEnvironment.new()
	world.environment = env
	relief.add_child(world)
	var sun := DirectionalLight3D.new()
	relief.add_child(sun)
	sun.rotation_degrees = Vector3(-34,-50,0)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(10,5.6)
	mesh.subdivide_width = 100
	mesh.subdivide_depth = 48
	var land := MeshInstance3D.new()
	land.mesh = mesh
	terrain.shader = preload("res://shaders/front_relief.gdshader")
	land.material_override = terrain
	relief.add_child(land)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.35
	relief.add_child(camera)
	camera.position = Vector3(1.7,8.5,8)
	camera.look_at(Vector3(0,0.4,0))

func _display() -> void:
	var front := index if missions.is_empty() else GameSession.front_choice
	title.text = Loc.t(Fronts.NAMES[front]) + ("  ·  " + Loc.t("¡FRENTE COMPLETADO!") if GameSession.front_completed(front) else "")
	page.visible = missions.is_empty()
	vehicle.visible = missions.is_empty()
	mission_rows.visible = not missions.is_empty()
	var maps: Texture2D = MAPS[front]
	if missions.is_empty():
		page.texture = maps
		satellite.texture = SATELLITES[front]
		vehicle.text = Fronts.tank(Fronts.PLAYER_TANK[front][GameSession.faction]).display_name
		counter.text = "%d / %d" % [index+1,MAPS.size()]
	else:
		terrain.set_shader_parameter("cartography",maps)
		terrain.set_shader_parameter("elevation",HEIGHTS[front])
		counter.text = "%d / %d" % [sheet_index+1,_sheet_count()]
		_list_missions()
	relief.render_target_update_mode = SubViewport.UPDATE_ONCE

func _sheet_count() -> int:
	return ceili(float(missions.size())/ROWS_PER_SHEET)

func _list_missions() -> void:
	for child in mission_rows.get_children():
		mission_rows.remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	var campaign := GameSession.missions()
	var progress := ConfigFile.new()
	progress.load(GameSession.PROGRESS_PATH)
	for slot in range(sheet_index*ROWS_PER_SHEET,mini((sheet_index+1)*ROWS_PER_SHEET,missions.size())):
		var id := missions[slot]
		var row := CheckBox.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.button_group = group
		row.button_pressed = slot == index
		row.custom_minimum_size = Vector2(760,49)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var completed := GameSession.mission_completed(id,progress)
		var mark := ""
		if GameSession.mission_locked(id):
			mark = "★ "
		elif not GameSession.test_missions_only() and not GameSession.mission_available(id,progress):
			mark = "🔒 "
		var crown := "♛ " if campaign[id].get("type") == "front_boss" else ""
		var caption := "%s%s%d. %s" % [mark,crown,slot+1,Loc.t(campaign[id].title)]
		var stars := GameSession.mission_stars(id,progress) if completed else 0
		row.accessibility_name = caption
		if completed:
			row.accessibility_name += " · " + Loc.t("¡MISIÓN CUMPLIDA!")
			if stars > 0:
				row.accessibility_name += " · %d/3" % stars
		row.begin_bulk_theme_override()
		row.add_theme_constant_override("h_separation",ICON_GAP)
		for state in ["normal","pressed","hover","hover_pressed","focus"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("9c6a3422") if state != "normal" else Color.TRANSPARENT
			box.border_color = Color("67432361")
			box.border_width_bottom = 1
			box.content_margin_left = ROW_LEFT
			row.add_theme_stylebox_override(state,box)
		row.add_theme_icon_override("radio_checked",CHECKED)
		row.add_theme_icon_override("radio_unchecked",UNCHECKED)
		row.end_bulk_theme_override()
		mission_rows.add_child(row)
		_mission_caption(row,caption,mark,id,completed,stars)
		row.pressed.connect(func():
			index = slot
			_update_confirm())
	_update_confirm()


func _mission_caption(row: CheckBox, text: String, prefix: String, id: int, completed: bool, stars: int) -> void:
	var face := ART.font(ART.TYPE)
	var caption := Label.new()
	caption.name = "MissionCaption"
	caption.text = text
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.add_theme_font_override("font",face)
	caption.add_theme_font_size_override("font_size",ROW_FONT_SIZE)
	caption.add_theme_color_override("font_color",ART.INK)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_left = ROW_LEFT+UNCHECKED.get_width()+ICON_GAP
	caption.offset_right = -12.0
	if completed:
		if stars > 0:
			caption.offset_right -= MissionInk.STAR_GAP+MissionInk.STAR_STEP*stars
		var pen := MissionInk.new()
		pen.name = "CompletionInk"
		pen.mouse_filter = MOUSE_FILTER_IGNORE
		pen.caption = caption
		pen.prefix_width = face.get_string_size(prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,ROW_FONT_SIZE).x
		pen.star_count = stars
		pen.row_seed = id
		row.add_child(pen)
		pen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caption.resized.connect(pen.queue_redraw)


func _update_confirm() -> void:
	var id := missions[index]
	var premium := GameSession.mission_locked(id)
	confirm.text = Loc.t("NIVEL PREMIUM" if premium else "CONTINUAR")+"  ›"
	confirm.disabled = floori(float(index)/ROWS_PER_SHEET) != sheet_index or not (premium or GameSession.test_missions_only() or GameSession.mission_available(id))

func turn(direction: int) -> void:
	active_pointer = -2
	pressed_row = null
	if missions.is_empty():
		index = wrapi(index+direction,0,MAPS.size())
	else:
		sheet_index = wrapi(sheet_index+direction,0,_sheet_count())
	_display()
	if motion:
		motion.kill()
	motion = create_tween()
	var sheet: Control = page if missions.is_empty() else mission_rows
	var x := 47.0 if missions.is_empty() else 53.0
	motion.tween_property(sheet,"position:x",x,0.17).from(x+direction*24.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _row_at(point: Vector2) -> CheckBox:
	if mission_rows.visible:
		for row: CheckBox in mission_rows.get_children():
			if row.get_rect().has_point(point-mission_rows.position):
				return row
	return null

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var pointer := -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer = event.index
	elif not (event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)):
		return
	var point: Vector2 = event.position
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if pointer == active_pointer and origin.distance_to(point) > 14.0:
			tap_candidate = false
		return
	if event.pressed and not event.canceled:
		if active_pointer == -2:
			active_pointer = pointer
			origin = point
			tap_candidate = true
			pressed_row = _row_at(point)
			if pressed_row != null:
				PressFeedback.flash(pressed_row)
	elif pointer == active_pointer:
		active_pointer = -2
		var distance := point-origin
		var row := pressed_row
		pressed_row = null
		if not event.canceled:
			if absf(distance.x) > 46 and absf(distance.x) > 1.4*absf(distance.y):
				turn(-1 if distance.x > 0 else 1)
			elif tap_candidate and distance.length() <= 14 and is_instance_valid(row) and _row_at(point) == row:
				row.button_pressed = true
				PressFeedback.play_click()
				index = sheet_index*ROWS_PER_SHEET+row.get_index()
				_update_confirm()
	accept_event()
