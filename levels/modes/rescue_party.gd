extends Node3D
signal first_boarding_started(crewman: Node3D)

const Crew := preload("res://entities/rescue/crewman.gd")
const POST := Vector3(0,0,151)
const DOOR := Vector3(4,0,-94)
const SEATS := [Vector3(-.69,1.63,1.09),Vector3(-.69,1.63,1.83),Vector3(.69,1.63,1.09),Vector3(.69,1.63,1.83),Vector3(0,1.63,2.13)]
var mode: StoryMode
var crew: Array[Crew] = []
var aboard := 0
var lost := 0
var radio_called := false
var reached_beacon := false
var first_boarding := true
var danger := false
var counterattack := false
var gap := .5
var beacon: Node3D
var rally: Node3D
var last_heading := 0.0

func setup(owner_mode: StoryMode) -> void:
	mode = owner_mode
	var house := PropFactory.townhouse(Vector3(10,6.6,8),mode.front,false)
	house.position = DOOR + Vector3(2.5,0,-5)
	add_child(house)
	house.destroyed.connect(_shelter_lost)
	for at in [Vector3(-22,0,1),Vector3(17,0,13),Vector3(-22,0,25)]:
		var neighbour := PropFactory.townhouse(Vector3(8,5.8,7),mode.front)
		neighbour.position = DOOR + at
		add_child(neighbour)
	var disabled := Node3D.new()
	add_child(disabled)
	disabled.position = DOOR + Vector3(-13,.02,6)
	disabled.rotation = Vector3(.03,1.05,.10)
	var stats := Fronts.player_stats(mode.front, Fronts.Faction.ALLIES)
	TankModel.build(disabled,stats,Fronts.paint(mode.front,Fronts.Faction.ALLIES,stats.nation),false)
	# The shed track curls away from the disabled Sherman's right sprocket.
	for i in 12:
		var shoe := VectorMaterials.make_box(Vector3(.38,.095,.15),Color("#474542"),0,1)
		var z := -1.7+i*.17
		shoe.position = Vector3(1.34+.35*sin(i*.26),.035,z)
		shoe.rotation.y = .44*cos(i*.26)
		disabled.add_child(shoe)
	var solid := StaticBody3D.new()
	disabled.add_child(solid)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4,1.9,5.1)
	collider.shape = shape
	collider.position.y = .95
	solid.add_child(collider)
	beacon = _marker(DOOR,Color("#ff563f"))
	rally = _marker(POST,Color("#75ceff"))
	rally.hide()
	for i in 5:
		var man := Crew.new()
		man.index = i
		man.home = DOOR + Vector3((i-2)*.57,0,.24*(i%2))
		man.seat = Transform3D(Basis(Vector3.UP,[1.44,1.85,-1.44,-1.85,2.95][i]),SEATS[i])
		add_child(man)
		man.position = man.home
		man.rotation.y = PI
		man.phase = i*1.23
		crew.append(man)
		var hitbox := Hurtbox.new()
		hitbox.name = "Hurtbox"
		hitbox.team = GameMode.PLAYER_TEAM
		hitbox.collision_layer = Tank.LAYER_HURTBOX
		hitbox.collision_mask = 0
		man.add_child(hitbox)
		var capsule := CapsuleShape3D.new()
		capsule.radius = .22 * Crew.FIGURE_SCALE
		capsule.height = 1.65 * Crew.FIGURE_SCALE
		var shape_node := CollisionShape3D.new()
		shape_node.shape = capsule
		shape_node.position.y = .85 * Crew.FIGURE_SCALE
		hitbox.add_child(shape_node)
		hitbox.hit.connect(func(_amount: float,_source: Node) -> void:
			if man.state in [Crew.State.RUN,Crew.State.CLIMB,Crew.State.RETURN]:
				_lose(man))
		_add_grip(man.seat)

func _marker(at: Vector3, color: Color) -> Node3D:
	var marker := Node3D.new()
	add_child(marker)
	marker.position = at
	marker.add_to_group(&"radar_marks")
	marker.set_meta("radar_shape","diamond")
	marker.set_meta("radar_color",color)
	var stick := VectorMaterials.make_box(Vector3(.1,2.25,.1),Color("#514b3c"),0,1)
	stick.position.y = 1.12
	marker.add_child(stick)
	var flare := SphereMesh.new()
	flare.radius = .17
	flare.height = .34
	var light := MeshInstance3D.new()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = color
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = 3
	light.mesh = flare
	light.material_override = glow
	light.position.y = 2.3
	marker.add_child(light)
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 2
	lamp.omni_range = 6
	light.add_child(lamp)
	return marker

func _add_grip(seat: Transform3D) -> void:
	var base := Node3D.new()
	mode.player.chassis.add_child(base)
	base.transform = seat.scaled_local(Vector3.ONE * Crew.FIGURE_SCALE)
	var bar := VectorMaterials.make_box(Vector3(.47,.043,.045), Color("#585948"),0,1)
	bar.position = Vector3(0,.29,-.32)
	base.add_child(bar)
	for s in [-1,1]:
		var bracket := VectorMaterials.make_box(Vector3(.04,.31,.05),Color("#505244"),0,1)
		bracket.position = Vector3(s*.219,.14,-.32)
		base.add_child(bracket)
		var foot := VectorMaterials.make_box(Vector3(.05,.045,.36),Color("#505244"),0,1)
		foot.position = Vector3(s*.219,0,-.16)
		base.add_child(foot)

func restore_required_crew() -> void:
	for man in crew:
		if lost <= 2:
			break
		if man.state == Crew.State.LOST:
			man.state = Crew.State.SHELTER
			man.position = man.home
			man.climb = 0
			man.run_speed = 0
			man.show()
			man.get_node("Hurtbox").set_deferred("collision_layer",Tank.LAYER_HURTBOX)
			lost -= 1
	beacon.visible = aboard + lost < 5


func _shelter_lost(_shelter: Destructible) -> void:
	for man in crew:
		if man.state in [Crew.State.SHELTER,Crew.State.RETURN] and man.position.distance_to(man.home)<3:
			_lose(man)

func _lose(man: Crew) -> void:
	if mode.is_over or man.state == Crew.State.LOST:
		return
	man.state = Crew.State.LOST
	man.hide()
	man.get_node("Hurtbox").set_deferred("collision_layer",0)
	lost += 1
	if lost > 2:
		mode.finish(false,Loc.t("MISIÓN FRACASADA"),Loc.t("QUEDAN MENOS DE TRES TRIPULANTES"))

# Visibility around the hull in hull-local coordinates. When a direct path is
# blocked, choose the shorter clockwise or anticlockwise route round its corners.
const CORNERS := [Vector2(-1.55,-2.99),Vector2(1.55,-2.99),Vector2(1.55,2.99),Vector2(-1.55,2.99)]

func _clear_leg(a: Vector2, b: Vector2) -> bool:
	var start := Vector3(a.x,0,a.y)
	var end := Vector3(b.x,0,b.y)
	return AABB(Vector3(-1.39,-1,-2.85),Vector3(2.78,2,5.70)).intersects_segment(start,end) == null

func _waypoint(man: Crew, goal: Vector3) -> Vector3:
	var hull := mode.player.chassis
	var local := hull.to_local(man.position)
	var dest := hull.to_local(goal)
	var a := Vector2(local.x,local.z)
	var b := Vector2(dest.x,dest.z)
	if _clear_leg(a,b):
		return goal
	var shortest := INF
	var waypoint := goal
	for start in 4:
		var first: Vector2 = CORNERS[start]
		if a.distance_to(first)<.08 or not _clear_leg(a,first):
			continue
		for direction in [-1,1]:
			var distance := a.distance_to(first)
			var corner := first
			for n in 4:
				if _clear_leg(corner,b):
					var cost := distance+corner.distance_to(b)
					if cost < shortest:
						shortest = cost
						waypoint = hull.to_global(Vector3(first.x,0,first.y))
					break
				var next: Vector2 = CORNERS[posmod(start+(n+1)*direction,4)]
				distance += corner.distance_to(next)
				corner = next
	waypoint.y = Terrain.height(waypoint.x,waypoint.z)
	return waypoint

func _walk(man: Crew, goal: Vector3, delta: float) -> bool:
	var start := man.position
	var heading := goal - start
	var error := angle_difference(man.rotation.y,atan2(-heading.x,-heading.z))
	man.rotation.y += clampf(error,-7.0*delta,7.0*delta)
	var speed := Crew.CRUISE_SPEED * lerpf(.22,1.0,clampf(cos(error),0,1))
	man.run_speed = move_toward(man.run_speed,speed,7.0*delta)
	var next := start.move_toward(goal,man.run_speed*delta)
	man.travelled = Vector2(next.x-start.x,next.z-start.z).length()
	man.position = next
	return next.distance_to(goal) < .07

func tick(delta: float) -> void:
	var tank := mode.player
	var chassis := tank.chassis
	var distance := tank.position.distance_to(DOOR)
	var turn_rate := absf(angle_difference(last_heading,tank.rotation.y))/maxf(.001,delta)
	last_heading = tank.rotation.y
	var stopped := tank.velocity.slide(Vector3.UP).length()<.65 and turn_rate < .14
	var loading := stopped and distance < 15 and tank.position.z > DOOR.z + 1
	reached_beacon = reached_beacon or loading
	gap -= delta
	if not radio_called and distance < 165:
		radio_called = true
		_reinforce([Vector2(-54,5),Vector2(67,-25)])
		mode.message.emit(Loc.t("RADIO · HEMOS PERDIDO UNA CADENA. SOMOS CINCO. ¿NOS RECIBÍS?"),true)
	if not danger and distance < 26:
		danger = true
		_reinforce([Vector2(72,-141),Vector2(-81,-129)])
	if aboard >= 3 and not counterattack:
		counterattack = true
		_reinforce([Vector2(-85,42),Vector2(74,76)])
	if aboard >= 3 and tank.position.distance_to(POST)<10:
		mode._win(Loc.t("TRIPULACIÓN A SALVO · %d/5") % aboard)
		return
	for man in crew:
		if man.state == Crew.State.LOST:
			continue
		if man.state == Crew.State.RIDE:
			man.pose(delta,clampf(tank.velocity.length()/6 + turn_rate,0,1))
			continue
		var perch := chassis.global_transform * man.seat
		var approach := perch.origin - perch.basis.z*.98
		approach.y = Terrain.height(approach.x,approach.z)
		match man.state:
			Crew.State.SHELTER:
				if loading and gap <= 0:
					man.state = Crew.State.RUN
					man.run_speed = 0.0
					gap = 1.05
			Crew.State.RUN:
				if not loading:
					man.state = Crew.State.RETURN
				else:
					var via := _waypoint(man,approach)
					if _walk(man,via,delta) and via.distance_to(approach)<.15:
						man.state = Crew.State.CLIMB
						if first_boarding:
							first_boarding = false
							first_boarding_started.emit(man)
						man.climb_start = man.position
						man.climb = 0
			Crew.State.CLIMB:
				if not loading:
					man.state = Crew.State.RETURN
				else:
					man.climb = minf(1,man.climb+delta/1.85)
					var t := smoothstep(0,1,man.climb)
					var lift := smoothstep(0,.72,man.climb)
					var across := smoothstep(.36,1.0,man.climb)
					man.position = man.climb_start.lerp(perch.origin,across)
					man.position.y = lerpf(man.climb_start.y,perch.origin.y,lift) + .16*sin(PI*t)
					var facing := perch.basis.get_euler().y
					man.rotation.y = lerp_angle(facing+PI,facing,smoothstep(.43,.98,t))
					if man.climb >= 1:
						man.reparent(chassis)
						man.transform = man.seat
						man.state = Crew.State.RIDE
						man.get_node("Hurtbox").set_deferred("collision_layer",0)
						aboard += 1
						rally.visible = aboard >= 3
						beacon.visible = aboard + lost < 5
			Crew.State.RETURN:
				man.climb = maxf(0,man.climb-2*delta)
				var via := _waypoint(man,man.home)
				if _walk(man,via,delta) and via.distance_to(man.home)<.15:
					man.state = Crew.State.SHELTER
		man.pose(delta)


func _reinforce(points: Array) -> void:
	for point: Vector2 in points:
		mode._spawn_enemy(mode.free_point_near(point, 0, 14))
