class_name PcBuild
extends RefCounted
## Versión de PC (Windows y Linux, rama «pc»).
##
## Las exportaciones de escritorio llevan la etiqueta propia «desktop_build» (export_presets.cfg).
## No basta con la etiqueta «pc» de Godot, porque también la tienen las pruebas y capturas que
## se hacen en Linux en GitHub, y esas deben seguir viendo el juego de móvil. Para probar la
## versión de PC desde el editor o en esas máquinas: `godot -- --desktop`.

static var _cached: int = -1
static var _graphics: int = -1


static func active() -> bool:
	if _cached < 0:
		_cached = 1 if OS.has_feature("desktop_build") or "--desktop" in OS.get_cmdline_user_args() else 0
	return _cached == 1


## ¿Se usa el perfil gráfico de PC? En la versión de PC siempre; además, con
## `-- --pc-graphics` (capturas de comparación en GitHub, sin cambiar los controles).
static func graphics() -> bool:
	if _graphics < 0:
		_graphics = 1 if active() or "--pc-graphics" in OS.get_cmdline_user_args() else 0
	return _graphics == 1


## Aplica la pantalla completa o la ventana guardadas.
static func apply_window() -> void:
	if not active() or DisplayServer.get_name() == "headless":
		return
	GameSettings.ensure_loaded()
	var mode: int = DisplayServer.WINDOW_MODE_FULLSCREEN if GameSettings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
		if mode == DisplayServer.WINDOW_MODE_WINDOWED:
			# Ventana de 1600x900 (o lo que quepa) centrada en la pantalla.
			var screen: Rect2i = DisplayServer.screen_get_usable_rect()
			var size := Vector2i(mini(1600, screen.size.x - 80), mini(900, screen.size.y - 80))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


static func toggle_fullscreen() -> void:
	GameSettings.fullscreen = not GameSettings.fullscreen
	GameSettings.save()
	apply_window()
