extends Node
## Dibuja el icono del juego (el carro de la pantalla de carga) y guarda todo lo que piden Android
## y Google Play. Uso:
##   ICON_OUT=/ruta ICON_STYLE=atardecer godot --path . res://tools/icon/make_icon.tscn
## ICON_STYLE: «atardecer_carga» (por defecto), «atardecer», «atardecer_blanco» o «carga» (ver icon_art.gd). Saca:
##   foreground_432.png  capa delantera del icono adaptable (el carro, fondo transparente)
##   background_432.png  capa de fondo del icono adaptable
##   monochrome_432.png  silueta blanca para los iconos temáticos (Android 13+)
##   icon_192.png        icono clásico (lanzadores sin iconos adaptables)
##   icon_512.png        icono de la ficha de Google Play y del proyecto

## Lado de dibujo: 3 veces la capa de 432 px, para reducir con suavizado.
const SIDE: int = 1296


func _ready() -> void:
	var out: String = OS.get_environment("ICON_OUT")
	var style: String = OS.get_environment("ICON_STYLE") if OS.get_environment("ICON_STYLE") != "" else "atardecer_carga"
	var back: Image = await _render(["backdrop"], style)
	var front: Image = await _render(["tank"], style)
	var whole: Image = await _render(["backdrop", "tank"], style)
	_sized(front, 432).save_png(out + "/foreground_432.png")
	_sized(back, 432).save_png(out + "/background_432.png")
	var mono: Image = _sized(front, 432)
	for y in mono.get_height():
		for x in mono.get_width():
			mono.set_pixel(x, y, Color(1.0, 1.0, 1.0, mono.get_pixel(x, y).a))
	mono.save_png(out + "/monochrome_432.png")
	# Lo que se ve de un icono adaptable: los 72 dp del centro de sus 108.
	var visible: Image = whole.get_region(Rect2i(SIDE / 6, SIDE / 6, SIDE * 2 / 3, SIDE * 2 / 3))
	_sized(visible, 192).save_png(out + "/icon_192.png")
	_sized(visible, 512).save_png(out + "/icon_512.png")
	get_tree().quit()


func _render(parts: Array, style: String) -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(SIDE, SIDE)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	for part: String in parts:
		var art := preload("res://tools/icon/icon_art.gd").new()
		art.part = part
		art.style = style
		art.size = Vector2(SIDE, SIDE)
		view.add_child(art)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	view.queue_free()
	return image


func _sized(image: Image, side: int) -> Image:
	var copy: Image = image.duplicate()
	copy.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return copy
