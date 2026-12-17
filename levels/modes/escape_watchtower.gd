extends StaticBody3D

var lamp := preload("res://levels/modes/patrol_lamp.gd").new()
var exposure := 0.0
var phase := 0.0
var half_sweep := 8.0
var lane := Vector2.ZERO

func _ready() -> void:
	for x: float in [-1.25,1.25]:
		for z: float in [-1.25,1.25]:
			_beam(Vector3(x,0,z),Vector3(x*.78,6,z*.78),.2)
		_beam(Vector3(x,1,-1.25),Vector3(x*.8,4.7,1.1),.13)
		_beam(Vector3(-1.25,1,x),Vector3(1.05,4.7,x*.8),.13)
	StructureFactory._box(self,Vector3(3.2,.25,3.2),Vector3.UP*5.7,Color("#776450"),4)
	StructureFactory._shape(self,Vector3(2.5,6,2.5),Vector3.UP*3)
	StructureFactory._box(self,Vector3(3.6,.18,3.6),Vector3.UP*8.15,Color("#4b5049"),3)
	for x: float in [-1.4,1.4]:
		for z: float in [-1.4,1.4]:
			_beam(Vector3(x,5.75,z),Vector3(x,8.15,z),.1)
		_beam(Vector3(x,6.6,-1.4),Vector3(x,6.6,1.4),.09)
		_beam(Vector3(-1.4,6.6,x),Vector3(1.4,6.6,x),.09)
	add_child(lamp)
	lamp.position = Vector3(0,7.15,0)
	aim(0)

func _beam(start: Vector3, end: Vector3, width: float) -> void:
	var beam := StructureFactory._box(self,Vector3(width,width,start.distance_to(end)),(start+end)*.5,Color("#645844"),4)
	var axis := (end-start).normalized()
	beam.basis = Basis.looking_at(axis, Vector3.RIGHT if absf(axis.y)>.99 else Vector3.UP)

func _physics_process(delta: float) -> void:
	aim(delta)

func aim(delta: float) -> void:
	phase += delta*.78
	lamp.look_at(Vector3(lane.x+sin(phase)*half_sweep,.9,lane.y+cos(phase)*3.2))
