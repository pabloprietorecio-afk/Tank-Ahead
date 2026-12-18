extends Node
## Exercise the same harbor mission, objectives, collision and sink path as the game.

func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var africa := not "--normandy" in OS.get_cmdline_user_args()
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES if africa else Fronts.Faction.AXIS
	GameSession.front_choice = Fronts.Id.AFRICA if africa else Fronts.Id.NORMANDY
	GameSession.skip_intro = true
	GameSession.debug_seed = 69
	Loc.apply("es")
	var missions := GameSession.missions()
	GameSession.mission_index = missions.find_custom(func(m: Dictionary) -> bool: return m.get("target", "") == "port")
	if not _expect(GameSession.mission_index >= 0, "missing port mission"):
		return
	var tree := get_tree()
	tree.current_scene = null
	Loading.open(tree, "res://levels/arena.tscn", "Puerto")
	while tree.current_scene == null or Loading.current != null or tree.paused or not tree.current_scene._mounted:
		await tree.process_frame
	var arena := tree.current_scene
	var mode: StoryMode = arena._mode
	if not _expect(mode.initial_targets == 7 and mode.remaining == 7, "seven original objectives"):
		return
	var candidate: Destructible = mode._objectives[0]
	var ship := candidate as Ship
	if not _expect(ship != null and ship.kind == Ship.Kind.MERCHANT and ship.objective_name == "MERCANTE", "merchant is first objective"):
		return
	var hull := ship._model.get_node("MerchantHull") as MeshInstance3D
	var gear := ship._model.get_node("MerchantDeckGear") as MeshInstance3D
	var box := hull.get_aabb()
	if not _expect(hull.mesh.get_surface_count() == 1 and gear.mesh.get_surface_count() == 1 and box.size.x > 51.5 and box.size.z < 9.0, "tapered low hull and batched deck"):
		return
	if not _expect(ship.health == 260.0 and ship.is_in_group("radar_marks") and not ship.sailing, "unchanged health, radar, and moored state"):
		return
	await tree.physics_frame
	var shot_from := ship.global_position + Vector3(0, 2.20, 9.0)
	var hit := ship.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(shot_from, shot_from + Vector3(0, 0, -13.0), ship.collision_layer))
	if not _expect(hit.get("collider") == ship, "incoming hit reaches the cargo hull"):
		return
	var bow_from := ship.global_position + Vector3(24.2, 1.7, 9.0)
	var bow := ship.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(bow_from, bow_from + Vector3(0, 0, -13.0), ship.collision_layer))
	if not _expect(bow.get("collider") == ship and absf(bow.position.z - ship.global_position.z) < 2.4, "bow collider follows hull taper"):
		return
	var water := ship.get_parent().get_node("AguaDarsena") as MeshInstance3D
	var bank := StoryMode.TARGET_CENTER.z + HarborScenery.QUAY_FACE
	var sea_reach: float = -Backdrop.SHORE
	if not _expect(is_equal_approx(water.global_position.y, HarborScenery.WATERLINE)
			and water.global_position.z - (water.mesh as PlaneMesh).size.y / 2.0 < sea_reach
			and is_equal_approx(water.global_position.z + (water.mesh as PlaneMesh).size.y / 2.0, bank), "basin joins sea and quay"):
		return
	if not _expect(Water.deep_at(0, -180) and not Water.deep_at(0, -100)
			and not Water.deep_at(60, -180), "basin span and dry apron"):
		return
	var dry := Vector3(0, 0.9, bank + 4)
	var across := dry + Vector3(0, 0, -9)
	var world := ship.get_world_3d().direct_space_state
	var physical_water := world.intersect_ray(PhysicsRayQueryParameters3D.create(dry, across, Tank.LAYER_WATER))
	if not _expect(physical_water.get("collider") == ship.get_parent().get_node("DarsenaNoNavegable"), "water blocks tank and nav layer"):
		return
	var cannon_water := world.intersect_ray(PhysicsRayQueryParameters3D.create(dry, across, Tank.LAYER_WORLD))
	if not _expect(cannon_water.is_empty(), "water does not block the projectile world layer"):
		return
	for p in mode._objectives.slice(1, 4):
		if not _expect(not Water.deep_at(p.global_position.x, p.global_position.z), "cranes and warehouse on dry apron"):
			return
	print("HARBOR_ACCESS_OK ", "AFRICA" if africa else "NORMANDY")
	if not _expect(is_instance_valid(ship._moorings) and ship._moorings.visible
			and ship._moorings.get_child_count() == 1 and ship._moorings.get_child(0) is MeshInstance3D,
			"two ropes batched without collision"):
		return
	var path := OS.get_environment("MERCHANT_SCREEN")
	if not path.is_empty():
		var camera := Camera3D.new()
		ship.get_parent().add_child(camera)
		camera.global_position = ship.global_position + Vector3(41.0, 15.0, 42.0)
		camera.look_at(ship.global_position + Vector3(-2, 1.0, 3.0))
		camera.fov = 52.0
		camera.make_current()
		arena._hud.hide()
		for layer: CanvasLayer in arena.find_children("*", "CanvasLayer", true, false):
			layer.hide()
		for i in 4:
			await RenderingServer.frame_post_draw
		if not _expect(get_viewport().get_texture().get_image().save_png(path) == OK, "actual game capture"):
			return
	var starting_y := ship._model.position.y
	ship.take_hit(70.0, mode.player, hit.position)
	if not _expect(mode.remaining == 7 and ship.health == 190.0, "nonlethal hit preserves objective"):
		return
	ship.take_hit(190.0, mode.player, hit.position)
	if not _expect(mode.remaining == 6 and ship.collision_layer == 0 and not ship.is_in_group("radar_marks"), "sinking completes only the merchant objective"):
		return
	if not _expect(not ship._moorings.visible, "mooring lines released when sinking begins"):
		return
	ship.take_hit(1000.0, mode.player, hit.position)
	if not _expect(mode.remaining == 6, "duplicate hits cannot complete the objective twice"):
		return
	ship._go_down(10.0)
	if not _expect(ship._model.position.y < starting_y - 4.0 and absf(ship._model.rotation.x) > 0.30, "freighter heels and sinks instead of collapsing"):
		return
	ship._go_down(7.5)
	await tree.process_frame
	await tree.process_frame
	if not _expect(not is_instance_valid(ship), "freighter removed after sinking"):
		return
	print("MERCHANT_PORT_OK ", "AFRICA" if africa else "NORMANDY", ": hull and bow collision, seven objectives, radar, and sinking")
	tree.quit(0)


func _expect(condition: bool, label: String) -> bool:
	if not condition:
		push_error("MERCHANT_PORT_FAIL " + label)
		get_tree().quit(4)
	return condition
