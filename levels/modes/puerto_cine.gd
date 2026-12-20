class_name PuertoCine
extends Node
## Cinemática corta de Supervivencia Puerto: la cámara va del tanque a la amenaza nueva
## (buque, jefe), la mira unos segundos con bandas de cine y título, y vuelve. Saltable
## con un toque. La partida se pausa mientras dura: nadie te dispara sin verlo.

signal finished

const SKIP_AFTER: float = 0.45

var player: Tank
var target: Node3D
var title: String = ""
var subtitle: String = ""
var duration: float = 3.2
## Factor de cercanía de la cámara (jefe: 0,55, más cerca).
var close_factor: float = 1.0

var _camera: Camera3D
var _goal: Camera3D
## Cámara que estaba en pantalla al empezar el cine: a esa se vuelve al terminar,
## no siempre a la del tanque (si el cine coincidía con la batería antiaérea,
## devolver la del tanque dejaba la pantalla en la vista equivocada).
var _return_camera: Camera3D
var _clock: float = 0.0
var _done: bool = false
var _from: Transform3D
var _overlay: CanvasLayer
var _texts: VBoxContainer


static func play(host: Node, tank: Tank, look_at: Node3D, head: String, sub: String = "", seconds: float = 3.2, close: float = 1.0) -> PuertoCine:
	var cine := PuertoCine.new()
	cine.player = tank
	cine.target = look_at
	cine.title = head
	cine.subtitle = sub
	cine.duration = seconds
	cine.close_factor = close
	host.add_child(cine)
	return cine


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if player == null or player.camera == null or target == null:
		queue_free()
		return
	_goal = player.camera
	_return_camera = get_viewport().get_camera_3d()
	if _return_camera == null:
		_return_camera = _goal
	_from = _return_camera.global_transform
	_camera = Camera3D.new()
	_camera.near = 0.5
	_camera.far = 2800.0
	_camera.cull_mask = 1 | Tank.VISUAL_LAYER_OWN
	add_child(_camera)
	_camera.global_transform = _from
	_camera.current = true
	_build_overlay()
	get_tree().paused = true
	_place(0.0)


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 22
	add_child(_overlay)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.92)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if top:
			bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
			bar.offset_bottom = 64.0
		else:
			bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			bar.offset_top = -64.0
		_overlay.add_child(bar)
	_texts = VBoxContainer.new()
	_texts.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_texts.offset_top = -210.0
	_texts.offset_bottom = -80.0
	_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_texts)
	for line: Array in [[title, 46, Color(1.0, 0.85, 0.45)], [subtitle, 24, Color(0.94, 0.94, 0.9)]]:
		if String(line[0]) == "":
			continue
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", line[1])
		label.add_theme_color_override("font_color", line[2])
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		label.add_theme_constant_override("outline_size", 8)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_texts.add_child(label)
	var hint := Label.new()
	hint.text = Loc.t("TOCA PARA SALTAR")
	hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hint.offset_left = -420.0
	hint.offset_right = -28.0
	hint.offset_top = 74.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(hint)


func _process(delta: float) -> void:
	if _done:
		return
	_clock += delta
	if _clock >= duration or not is_instance_valid(target) or not is_instance_valid(_goal):
		finish()
		return
	_place(_clock / duration)


func _place(t: float) -> void:
	var focus: Vector3 = target.global_position + Vector3.UP * 3.0
	# Ida (0-0.3), mirada con leve órbita (0.3-0.75) y vuelta a la cámara del tanque.
	var side := Vector3.RIGHT
	var to_target: Vector3 = focus - player.global_position
	if Vector2(to_target.x, to_target.z).length() > 1.0:
		var flat := Vector3(to_target.x, 0.0, to_target.z).normalized()
		side = Vector3(-flat.z, 0.0, flat.x)
	var dist: float = clampf(to_target.length() * 0.32 * close_factor, 13.0, 58.0)
	var orbit_angle: float = lerpf(-0.35, 0.35, smoothstep(0.25, 0.8, t))
	var eye: Vector3 = focus - Vector3(to_target.x, 0.0, to_target.z).normalized() * dist \
		+ side * sin(orbit_angle) * dist * 0.7 + Vector3.UP * clampf(dist * 0.32, 9.0, 30.0)
	var aim := Transform3D(Basis(), eye).looking_at(focus, Vector3.UP)
	var go: float = smoothstep(0.0, 0.3, t)
	go = go * go * (3.0 - 2.0 * go)
	var back: float = smoothstep(0.78, 1.0, t)
	back = back * back * (3.0 - 2.0 * back)
	var goal: Transform3D = _return_camera.global_transform if is_instance_valid(_return_camera) \
		else _goal.global_transform
	var pos: Vector3 = _from.origin.lerp(eye, go).lerp(goal.origin, back)
	var basis: Basis = _from.basis.slerp(aim.basis, go).slerp(goal.basis.orthonormalized(), back)
	_camera.global_transform = Transform3D(basis.orthonormalized(), pos)
	_camera.fov = lerpf(_return_camera.fov if is_instance_valid(_return_camera) else _goal.fov,
		52.0, go * (1.0 - back))
	_texts.modulate.a = smoothstep(0.12, 0.3, t) * (1.0 - smoothstep(0.8, 0.95, t))


func _input(event: InputEvent) -> void:
	if _done or _clock < SKIP_AFTER:
		return
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventKey and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(_return_camera):
		_return_camera.current = true
	elif is_instance_valid(_goal):
		_goal.current = true
	get_tree().paused = false
	finished.emit()
	queue_free()
