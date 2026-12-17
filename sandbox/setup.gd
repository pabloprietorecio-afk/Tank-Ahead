extends Control

const TYPES := ["assault", "recon", "night_route", "rail_escort", "infiltration", "rescue"]
const NAMES := ["Batalla libre", "Ojos en la torre", "Ruta nocturna", "Escolta del tren", "Bajo otra bandera", "Rescate"]
const MAP_NAMES := {"bocage":"Prados con setos", "bocage_dense":"Setos densos", "plain":"Llanura", "ridge":"Colinas", "desert":"Desierto", "wadi":"Rambla seca", "oasis":"Oasis", "steppe":"Estepa", "defences":"Defensas", "woods":"Bosque", "rails":"Vía férrea"}
const ART := [preload("res://assets/campaign_art/normandy.webp"), preload("res://assets/campaign_art/africa.webp"), preload("res://assets/campaign_art/kursk.webp")]
static var front := 0
static var operation := 0
static var faction := 0
static var difficulty := 1
static var map_index := 0
static var tank_index := 1
static var ally_count := 1
static var enemy_count := 3
static var deployment := 0
var grid := GridContainer.new()
var brief := Label.new()
var art := TextureRect.new()

func _ready() -> void:
	GameSettings.ensure_loaded()
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color(.43,.45,.40)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(edge, 32)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.055,.078,.066,.94)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side, 24)
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_theme_constant_override("separation", 14)
	var title := Label.new()
	title.text = "A Tank Story  /  Batalla personalizada"
	title.add_theme_font_override("font", preload("res://assets/fonts/SpecialElite-Regular.ttf"))
	title.add_theme_font_size_override("font_size", 36)
	title.modulate = Color("#eedbb0")
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",24)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.add_theme_font_size_override("font_size",21)
	column.add_child(brief)
	var start := Button.new()
	start.text = "Comenzar"
	start.custom_minimum_size.y = 60
	start.add_theme_font_size_override("font_size",26)
	column.add_child(start)
	start.pressed.connect(func():
		start.disabled = true
		_launch())
	_refresh()

func _field(label: String, items: Array, selected: int, change: Callable) -> void:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(cell)
	var caption := Label.new()
	caption.text = label
	cell.add_child(caption)
	var pick := OptionButton.new()
	pick.custom_minimum_size.y = 54
	for item in items:
		pick.add_item(str(item))
	pick.select(selected)
	cell.add_child(pick)
	pick.item_selected.connect(change)

func _refresh() -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	art.texture = ART[front]
	_field("Frente", Fronts.NAMES, front, func(i): front = i; map_index = 0; tank_index = 1; _refresh())
	_field("Operación", NAMES, operation, func(i): operation = i; _refresh())
	_field("Dificultad", GameSettings.DIFFICULTY_NAMES, difficulty, func(i): difficulty = i)
	if operation != 0:
		brief.text = _special()["briefing"]
		return
	_field("Bando", Fronts.FACTION_NAMES, faction, func(i): faction = i; tank_index = 1; _refresh())
	var tanks := []
	for id in Fronts.ROSTERS[front][faction]:
		tanks.append(Fronts.tank(id).display_name)
	_field("Tu blindado", tanks, tank_index, func(i): tank_index = i)
	var maps := []
	for key in Layouts.OPEN[front]:
		if key != "":
			maps.append(MAP_NAMES[key])
	_field("Terreno", maps, map_index, func(i): map_index = i)
	_field("Aliados que te acompañan", [0,1,2,3], ally_count, func(i): ally_count = i)
	_field("Enemigos en total", [1,2,3,4,5,6,7,8], enemy_count - 1, func(i): enemy_count = i+1)
	_field("Entrada del enemigo", ["Variable","Norte","Sur"], deployment, func(i): deployment = i)
	brief.text = "Elimina los blindados enemigos. Tú puedes decidir con qué fuerzas y en qué terreno."

func _special() -> Dictionary:
	for entry in Campaign.missions(Fronts.Faction.ALLIES, front):
		if entry.type == TYPES[operation]:
			return entry.duplicate(true)
	return {}

func _launch() -> void:
	GameSession.mode = GameSession.Mode.STORY
	GameSession.front_choice = front
	GameSession.faction = faction if operation == 0 else Fronts.Faction.ALLIES
	GameSettings.difficulty = difficulty
	GameSession.tank_choice = ""
	if operation == 0:
		GameSession.tank_choice = Fronts.ROSTERS[front][faction][tank_index]
		GameSession.sandbox_mission = {"front":front,"type":"assault","title":"Batalla libre","map":Layouts.OPEN[front][map_index],"allies":ally_count,"count":enemy_count,"entry":deployment}
	else:
		GameSession.sandbox_mission = _special()
	GameSession.mission_index = 0
	Loading.open(get_tree(), "res://levels/arena.tscn", GameSession.sandbox_mission.title)
