extends Node
## Mobile renderer smoke test: compare pixels from production prefab/material code
## against the same camera and background without the prefab. No UI, shadows, or outlines.
var _view: SubViewport
var _camera: Camera3D
var _failures := 0
var _cases := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("material_visibility requires a real rendering driver (use Xvfb with Vulkan Mobile).")
		get_tree().quit(1)
		return
	seed(1944)
	GameSettings.ensure_loaded()
	_view = SubViewport.new()
	_view.size = Vector2i(160, 120)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.98, 0.06, 0.89)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	environment.environment = env
	_view.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-47, -38, 0)
	_view.add_child(light)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_camera.current = true
	for quality in [0, 1, 2]:
		GameSettings.active_scenery = quality
		Scenery.apply_globals()
		await _draw("player/%d" % quality, _tank("m4_sherman", true, false), Vector3(0, 1.4, 0), 6.0)
		await _draw("enemy/%d" % quality, _tank("panzer4", false, false), Vector3(0, 1.4, 0), 6.0)
		await _draw("convoy/%d" % quality, RailConvoy.new(), Vector3(0, 2.4, 0), 10.0, true)
		await _draw("farm/%d" % quality, _walls(PropFactory.house(Vector3(7, 5, 6))), Vector3(0, 3.0, 0), 11.0)
		await _draw("facade/%d" % quality, _walls(PropFactory.townhouse(Vector3(7, 5, 6))), Vector3(0, 3.0, 0), 11.0)
		if quality > 0:
			await _draw("roof/%d" % quality, _roof(PropFactory.townhouse(Vector3(7, 5, 6))), Vector3(0, 6.0, 0), 10.0)
		await _draw("desert/%d" % quality, PropFactory.desert_house(Vector3(7, 5, 6)), Vector3(0, 3.0, 0), 11.0)
		await _draw("ruins/%d" % quality, PropFactory.bombed_house(Vector3(7, 5, 6), 2), Vector3(0, 2.5, 0), 10.0)
		await _draw("bridge/%d" % quality, PropFactory.bridge(10, 5), Vector3(0, 1, 0), 12.0)
		await _draw("fence/%d" % quality, PropFactory.fence(6), Vector3(0, 1, 0), 8.0)
	await _draw("gallery", _tank("panzer4", false, true), Vector3(0, 1.4, 0), 6.0)
	print("MATERIAL_VISIBILITY cases=%d failures=%d" % [_cases, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _tank(id: String, player: bool, gallery: bool) -> Node3D:
	var tank := Node3D.new()
	var stats := Fronts.tank(id)
	var faction := Fronts.Faction.ALLIES if player else Fronts.Faction.AXIS
	TankModel.build(tank, stats, Fronts.paint(Fronts.Id.NORMANDY, faction, stats.nation), player, gallery)
	return tank


func _walls(original: Node3D) -> Node3D:
	var visible_wall := Node3D.new()
	for child in original.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh and child.mesh.size.is_equal_approx(Vector3(7, 5, 6)):
			child.reparent(visible_wall, false)
			break
	original.free()
	return visible_wall


func _roof(original: Node3D) -> Node3D:
	var visible_roof := Node3D.new()
	var roof := original.get_node_or_null("Tejado")
	if roof != null:
		roof.reparent(visible_roof, false)
	original.free()
	return visible_roof


func _draw(label: String, subject: Node3D, focus: Vector3, size: float, only_convoy_body := false) -> void:
	_cases += 1
	_camera.size = size
	_camera.position = focus + Vector3(10, 7, 19)
	_camera.look_at(focus)
	await RenderingServer.frame_post_draw
	var empty := _view.get_texture().get_image()
	_view.add_child(subject)
	if only_convoy_body:
		for child in subject.get_children():
			if child is Node3D and not child is MeshInstance3D:
				child.hide()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var seen := _view.get_texture().get_image()
	var changed := 0
	for y in range(0, seen.get_height(), 2):
		for x in range(0, seen.get_width(), 2):
			var a := seen.get_pixel(x, y)
			var b := empty.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.25:
				changed += 1
	if changed < 80:
		_failures += 1
	print("%s %s %d" % ["VISIBLE" if changed >= 80 else "MISSING", label, changed])
	_view.remove_child(subject)
	subject.queue_free()
