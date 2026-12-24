extends Control
## Reference layout in the photograph's coordinate system (800 units wide).
const DESK := preload("res://assets/dossier/mission_desk.jpg")
var surface := Control.new()
var viewer := TankViewer.new()
var region := Rect2(0,0,800,360)

func setup(whole_table: bool) -> void:
	if not whole_table:
		region = Rect2(478,0,322,305)
	add_child(surface)
	var art := TextureRect.new()
	var crop := AtlasTexture.new()
	crop.atlas = DESK
	crop.region = Rect2(region.position * DESK.get_width()/800.0, region.size * DESK.get_width()/800.0)
	art.texture = crop
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(art)
	art.size = region.size * 2
	surface.add_child(viewer)
	viewer.custom_minimum_size = Vector2.ZERO
	viewer.size = Vector2(348,216)
	viewer.position = (Vector2(537,67)-region.position)*2
	viewer.static_preview = OS.get_name() == "Android" and GameSettings.graphics_auto and GameSettings.performance_tier < PerformanceProfile.UPPER
	viewer.auto_rotate = not viewer.static_preview
	var material_crt := ShaderMaterial.new()
	material_crt.shader = preload("res://shaders/desk_crt.gdshader")
	viewer.material = material_crt
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var design := region.size * 2
	var factor := minf(size.x/design.x,size.y/design.y)
	surface.scale = Vector2.ONE * factor
	surface.position = (size-design*factor)*0.5
