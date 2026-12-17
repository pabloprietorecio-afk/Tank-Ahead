extends Button

const PATH := "user://commander.jpg"
const THUMBNAILS := &"commander_thumbnails"
const DEFAULT := preload("res://assets/dossier/portrait.jpg")
const D := preload("res://ui/dossier.gd")
var photo: Texture2D = DEFAULT

func _ready() -> void:
	custom_minimum_size = Vector2(284, 348)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	flat = true
	tooltip_text = Loc.t("Cambiar foto")
	for state in ["normal","hover","pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	photo = current_photo()
	resized.connect(queue_redraw)

static func current_photo() -> Texture2D:
	if FileAccess.file_exists(PATH):
		var img := Image.load_from_file(PATH)
		if img and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return DEFAULT

static func thumbnail() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(58,71)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", D.box(Color("fff1d9"),3))
	var picture := TextureRect.new()
	picture.name = "CommanderPhoto"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = current_photo()
	picture.add_to_group(THUMBNAILS)
	frame.add_child(picture)
	return frame

func _draw() -> void:
	draw_set_transform(size/2, -0.055)
	draw_rect(Rect2(-128,-155,266,326),Color("37271966"))
	draw_rect(Rect2(-133,-163,266,326),Color("fff1d9"))
	draw_rect(Rect2(-133,-163,266,326),Color("ac9270"),false,1)
	draw_texture_rect(photo,Rect2(-123,-153,246,306),false)
	# Clip de acero superpuesto al positivo.
	var clip := PackedVector2Array([Vector2(-103,-161), Vector2(-103,-107)])
	for i in 25:
		clip.append(Vector2(-92,-107)+Vector2.from_angle(PI-i*PI/24)*11)
	clip.append(Vector2(-81,-164))
	for i in 25:
		clip.append(Vector2(-89,-164)+Vector2.from_angle(-i*PI/24)*8)
	clip.append(Vector2(-97,-119))
	draw_polyline(clip,Color("282019cc"),6,true)
	draw_polyline(clip,Color("c4b8a5"),3.4,true)
	draw_polyline(clip,Color("fffdf2"),1,true)
	# El mismo matasellos cruza el retrato y la hoja.
	draw_set_transform(size/2+Vector2(106,132),-0.21)
	var ink := Color("992e20ca")
	for radius in [51,48,33]:
		draw_arc(Vector2.ZERO,radius,0,TAU,96,ink,2,true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.from_angle(i*PI/5-PI/2)*(26 if i%2==0 else 11))
	draw_colored_polygon(star,ink)
	_arc_text("A TANK STORY", -PI/2, 36, 1, ink)
	draw_set_transform(size/2+Vector2(106,132),-0.21)
	var archive := Loc.t("ARCHIVO")
	var face := D.font(D.BOLD)
	var pixels := 12
	while pixels > 8 and face.get_string_size(archive,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > 64:
		pixels -= 1
	draw_string(face,Vector2(-32,42),archive,HORIZONTAL_ALIGNMENT_CENTER,64,pixels,ink)
	draw_set_transform(Vector2.ZERO)

func _arc_text(title: String, angle: float, radius: float, direction: int, ink: Color) -> void:
	for i in title.length():
		var a := angle + (i-(title.length()-1)*0.5)*0.228*direction
		draw_set_transform(size/2+Vector2(106,132)+Vector2.from_angle(a-0.21)*radius,a-0.21+direction*PI/2)
		draw_string(D.BOLD,Vector2(-4,0),title[i],HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)

static func save(img: Image) -> bool:
	if not img or img.is_empty():
		return false
	var w := mini(img.get_width(),int(img.get_height()*0.8))
	var h := int(w*1.25)
	if w < 8:
		return false
	var crop := img.get_region(Rect2i((img.get_width()-w)/2,(img.get_height()-h)/2,w,h))
	crop.convert(Image.FORMAT_RGB8)
	crop.resize(480,600,Image.INTERPOLATE_LANCZOS)
	crop.adjust_bcs(1.0,1.04,0.0)
	var pixels := crop.get_data()
	for i in range(0,pixels.size(),3):
		var gray := 16+int(pixels[i]*0.89)
		pixels[i] = gray
		pixels[i+1] = int(gray*0.94)
		pixels[i+2] = int(gray*0.86)
	crop.set_data(480,600,false,Image.FORMAT_RGB8,pixels)
	if crop.save_jpg(PATH+".tmp",0.92) != OK:
		return false
	return DirAccess.rename_absolute(PATH+".tmp",PATH) == OK
