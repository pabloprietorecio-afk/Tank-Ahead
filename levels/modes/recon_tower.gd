extends StaticBody3D

var optics := Camera3D.new()
var magnification := 2.0
var on_vehicle := false

func _ready() -> void:
	if on_vehicle:
		optics.cull_mask = 1
		_install_optics(Vector3(0,1.20,-.35))
		return
	var timber := Color("#64513d")
	for x: float in [-1.25,1.25]:
		for z: float in [-1.25,1.25]:
			StructureFactory._box(self,Vector3(.22,8,.22),Vector3(x,4,z),timber,5)
			StructureFactory._shape(self,Vector3(.22,8,.22),Vector3(x,4,z))
		for y: float in [2,5]:
			var brace := StructureFactory._box(self,Vector3(.14,3.8,.14),Vector3(x,y,0),timber,5)
			brace.rotation.x = .70 if y == 2 else -.70
		StructureFactory._box(self,Vector3(.14,.83,2.8),Vector3(x,8.48,0),timber,5)
	for y in 20:
		StructureFactory._box(self,Vector3(.68,.075,.09),Vector3(0,.35+y*.39,1.35),timber,5)
	for x: float in [-.38,.38]:
		StructureFactory._box(self,Vector3(.1,8,.12),Vector3(x,4,1.35),timber,5)
	StructureFactory._box(self,Vector3(3,.18,3),Vector3(0,8,0),timber,5)
	StructureFactory._box(self,Vector3(2.7,.76,.14),Vector3(0,8.46,-1.25),timber,5)
	StructureFactory._cylinder(self,.10,1.42,Vector3(0,8.80,-.65),Color("#41453a"))
	for x: float in [-.13,.13]:
		var tube := StructureFactory._cylinder(self,.10,.55,Vector3(x,9.52,-.65),Color("#313830"))
		tube.rotation.x = PI/2
	_install_optics(Vector3(0,9.52,-1.02))

func _install_optics(mount: Vector3) -> void:
	add_child(optics)
	optics.position = mount
	optics.rotation.x = -.05
	optics.far = 1500
	set_zoom(magnification)
	optics.make_current()

func set_zoom(value: float) -> void:
	magnification = clampf(value,2,24)
	optics.fov = rad_to_deg(2 * atan(tan(deg_to_rad(Tank.NORMAL_FOV*.5))/magnification))

func pan(drag: Vector2, stick: Vector2, delta: float) -> void:
	var movement := (drag * .0035 + Vector2(stick.x,-stick.y)*delta*1.6) / magnification
	optics.rotation.y = clampf(optics.rotation.y - movement.x,-1.3,1.3)
	optics.rotation.x = clampf(optics.rotation.x - movement.y,-.6,.32)
