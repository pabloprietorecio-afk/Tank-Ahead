extends Node3D
## Rescue crew animation, with a skinned field uniform on the lead crewman.
enum State { SHELTER, RUN, CLIMB, RETURN, RIDE, LOST }
const FIGURE_SCALE := 0.795
const STANCE := 0.35
const STRIDE_LENGTH := 2.12
const CRUISE_SPEED := 3.42
const THIGH := .45
const SHIN := .44
const UPPER_ARM := .25
const FOREARM := .23
var run_speed := 0.0

var gait_cycle := 0.0
var travelled := 0.0
const LEAD_UNIFORM := preload("res://entities/rescue/field_uniform.glb")
var uniform_rig: Skeleton3D
var uniform_drivers: Array[Node3D] = []

var state := State.SHELTER
var index := 0
var officer_uniform := false
var home: Vector3
var seat: Transform3D
var phase := 0.0
var climb := 0.0
var climb_start: Vector3
var hips := Node3D.new()
var chest := Node3D.new()
var head := Node3D.new()
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var boots: Array[Node3D] = []
var sleeves: Array[Node3D] = []
var forearms: Array[Node3D] = []
var hands: Array[Node3D] = []
static var meshes := {}
static var material: ShaderMaterial

# Each ring describes height, horizontal radius and depth. Colours are baked
# into the vertices so the arena sun lights the fabric and helmet together.
var surface: SurfaceTool
func ring_shape(origin: Vector3, rings: Array, tint: Color, sides := 12) -> void:
	for row in range(rings.size()-1):
		for n in sides:
			for corner in [[0,0],[1,0],[0,1],[1,0],[1,1],[0,1]]:
				var band: Vector3 = rings[row + corner[1]]
				var angle := TAU * (n + int(corner[0])) / sides
				var pos := Vector3(cos(angle)*band.y, band.x, sin(angle)*band.z)
				surface.set_color(tint.darkened(0.055 * (1.0-cos(angle*2.0))).srgb_to_linear())
				surface.add_vertex(origin + pos)

func oval(origin: Vector3, radii: Vector3, color: Color) -> void:
	var rings := []
	for i in 9:
		var a := PI*i/8.0
		rings.append(Vector3(-cos(a)*radii.y, maxf(0.001,sin(a)*radii.x), maxf(0.001,sin(a)*radii.z)))
	ring_shape(origin,rings,color)

# Bevelled fabric panels, with a square face and folded edges.
func panel(origin: Vector3, width: float, height: float, depth: float, tint: Color) -> void:
	var rings := [Vector3(-height*.5,width*.58,depth*.73),Vector3(-height*.39,width*.70,depth),
		Vector3(height*.46,width*.70,depth),Vector3(height*.50,width*.62,depth*.8)]
	ring_shape(origin,rings,tint,8)

# Stitch, webbing and folded collar pieces stay in the same mesh as the jacket.
func strip(a: Vector3, b: Vector3, width: Vector3, color: Color) -> void:
	cloth_triangle(a-width,a+width,b-width,color)
	cloth_triangle(b-width,a+width,b+width,color)

func cloth_triangle(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var vertices := [a,b,c] if (b-a).cross(c-a).z > 0 else [a,c,b]
	for point: Vector3 in vertices:
		surface.set_color(color.srgb_to_linear())
		surface.add_vertex(point)

func collar(side: float, color: Color) -> void:
	var a := Vector3(side*.064,.430,-.05)
	var b := Vector3(side*.139,.360,-.103)
	var c := Vector3(side*.064,.304,-.153)
	var d := Vector3(side*.024,.371,-.127)
	cloth_triangle(a,b,d,color)
	cloth_triangle(d,b,c,color)
	strip(b,c,Vector3(.003,.002,-.002),color.lightened(.14))

# Face sections have independent jaw, cheek, brow and skull depths. A flat
# facial plane leaves room for the lips, eyes and bridge instead of a ball nose.
func face(skin: Color) -> void:
	var levels := [
		Vector4(.030,.038,.045,.048),Vector4(.052,.058,.075,.061),
		Vector4(.081,.078,.082,.070),Vector4(.107,.086,.080,.077),
		Vector4(.142,.094,.092,.084),Vector4(.164,.096,.083,.090),
		Vector4(.183,.098,.090,.095),Vector4(.215,.096,.086,.098),
		Vector4(.249,.082,.074,.089),Vector4(.272,.053,.048,.062)]
	for row in range(levels.size()-1):
		for n in 24:
			for corner in [[0,0],[1,0],[0,1],[1,0],[1,1],[0,1]]:
				var band: Vector4 = levels[row+int(corner[1])]
				var angle := TAU*(n+int(corner[0]))/24
				var facing := maxf(-sin(angle),0)
				var depth := -band.z*pow(facing,.62) if facing>0 else band.w*sin(angle)
				var stubble := .16*(1.0-smoothstep(.072,.130,band.x))*facing
				surface.set_color(skin.darkened(stubble).srgb_to_linear())
				surface.add_vertex(Vector3(cos(angle)*band.y,band.x,depth))

func joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node

func dress(node: Node3D, part: String) -> void:
	var key := "%s/%d/%s" % [part,index,officer_uniform]
	if not meshes.has(key):
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var jacket := Color(["#827c55","#716e4b","#928765","#797956","#83765a"][index])
		var skin := Color(["#ba8d70","#ab795e","#b28769","#956c53","#c09779"][index])
		var khaki := Color("#645f49")
		var leather := Color("#473b2f")
		match part:
			"pelvis":
				ring_shape(Vector3.ZERO,[Vector3(-.105,.116,.085),Vector3(-.07,.166,.113),Vector3(.00,.176,.13),Vector3(.045,.152,.111)],khaki)
			"body":
				if index != 0:
					ring_shape(Vector3.ZERO,[Vector3(-.06,.16,.12),Vector3(.02,.191,.144),Vector3(.10,.177,.125),Vector3(.27,.216,.147),Vector3(.37,.198,.123),Vector3(.42,.095,.086)],jacket)
				ring_shape(Vector3.ZERO,[Vector3(-.025,.186,.139),Vector3(.022,.194,.151)],leather)
				for s in [-1,1]:
					panel(Vector3(s*.108,.231,-.124),.113,.117,.027,jacket.darkened(.20))
					panel(Vector3(s*.108,.278,-.143),.119,.043,.018,jacket.lightened(.03))
					oval(Vector3(s*.108,.265,-.160),Vector3(.009,.009,.006),leather)
					collar(s,jacket.darkened(.19))
					strip(Vector3(s*.188,.328,-.050),Vector3(s*.164,.094,-.081),Vector3(.002,0,.002),jacket.darkened(.23))
					strip(Vector3(s*.08,.139,-.120),Vector3(s*.146,.159,-.094),Vector3(0,.004,.002),jacket.darkened(.17))
				panel(Vector3(0,.008,-.15),.066,.043,.015,Color("#80765b"))
				for s in [-1,1]:
					panel(Vector3(s*.15,.045,.089),.094,.10,.045,khaki.darkened(.12))
					panel(Vector3(s*.15,.079,.124),.104,.035,.018,leather)
				strip(Vector3(0,.042,-.145),Vector3(0,.351,-.134),Vector3(.012,0,0),jacket.darkened(.20))
				strip(Vector3(0,.060,-.148),Vector3(0,.339,-.140),Vector3(.003,0,0),Color("#8c846b"))
				panel(Vector3(.011,.324,-.147),.013,.028,.007,leather)
			"head":
				oval(Vector3(0,.005,0),Vector3(.072,.10,.072),skin.darkened(.10))
				face(skin)
				for side in [-1,1]:
					oval(Vector3(side*.094,.140,.004),Vector3(.020,.030,.015),skin.darkened(.13))
					var eye := Vector3(side*.040,.163,-.083)
					oval(eye,Vector3(.021,.007,.008),skin.darkened(.29))
					oval(eye+Vector3(0,-.001,-.003),Vector3(.015,.003,.005),Color("#a99b85"))
					oval(eye+Vector3(0,-.001,-.008),Vector3(.006,.004,.003),Color("#42382d"))
					strip(Vector3(side*.016,.178,-.088),Vector3(side*.064,.176,-.081),Vector3(0,.004,.002),leather)
					oval(Vector3(side*.022,.121,-.089),Vector3(.014,.009,.012),skin.darkened(.09))
				ring_shape(Vector3(0,.123,-.089),[Vector3(-.007,.014,.009),Vector3(.001,.022,.021),Vector3(.015,.016,.024),Vector3(.039,.011,.012),Vector3(.057,.009,.005)],skin)
				oval(Vector3(0,.092,-.082),Vector3(.029,.006,.007),skin.darkened(.31))
				oval(Vector3(0,.086,-.080),Vector3(.024,.005,.006),skin.darkened(.11))
				if officer_uniform:
					ring_shape(Vector3(0,.198,0),[Vector3(0,.108,.107),Vector3(.034,.12,.12),Vector3(.076,.141,.137),Vector3(.092,.116,.11)],Color("#505543"),24)
					oval(Vector3(0,.210,-.095),Vector3(.105,.014,.078),Color("#34352f"))
					ring_shape(Vector3(0,.224,0),[Vector3(0,.12,.122),Vector3(.009,.124,.125)],Color("#cba563"),24)
				else:
					var shell := Color(["#50563f","#585942","#535941","#575442","#4d5342"][index])
					var pad := Color("#4c4031")
					ring_shape(Vector3(0,.184,.004),[Vector3(.003,.112,.115),Vector3(.014,.119,.122),Vector3(.064,.112,.120),Vector3(.100,.098,.102),Vector3(.127,.064,.067),Vector3(.141,.002,.003)],shell,24)
					for side in [-1,1]:
						oval(Vector3(side*.102,.159,.010),Vector3(.024,.066,.059),pad)
						oval(Vector3(side*.120,.158,.010),Vector3(.012,.036,.034),shell.darkened(.16))
						strip(Vector3(side*.110,.145,-.027),Vector3(side*.049,.055,-.052),Vector3(0,0,.007),pad)
					ring_shape(Vector3(0,.183,.002),[Vector3(.021,.119,.124),Vector3(.038,.118,.123)],pad)
					if index in [0,3]:
						for side in [-1,1]:
							var lens := Vector3(side*.050,.226,-.108)
							oval(lens,Vector3(.049,.030,.013),pad.darkened(.26))
							oval(lens+Vector3(0,.002,-.009),Vector3(.040,.021,.009),Color("#465756"))
							strip(lens+Vector3(-.021,.009,-.017),lens+Vector3(.012,.012,-.018),Vector3(0,.002,0),Color("#838d7c"))

			"thigh":
				ring_shape(Vector3.ZERO,[Vector3(-.416,.062,.060),Vector3(-.371,.077,.083),Vector3(-.315,.073,.078),Vector3(-.224,.086,.096),Vector3(-.114,.105,.113),Vector3(-.03,.099,.098),Vector3(.034,.076,.073)],khaki)
			"shin":
				oval(Vector3(0,-.008,-.02),Vector3(.077,.078,.073),khaki)
				ring_shape(Vector3.ZERO,[Vector3(-.40,.048,.048),Vector3(-.34,.052,.054),Vector3(-.23,.060,.068),Vector3(-.145,.077,.085),Vector3(-.081,.072,.077),Vector3(-.021,.067,.068)],khaki)
				ring_shape(Vector3.ZERO,[Vector3(-.40,.053,.054),Vector3(-.34,.060,.063),Vector3(-.257,.065,.067),Vector3(-.248,.064,.066)],khaki.darkened(.23))
			"sleeve","forearm":
				var proximal := part == "sleeve"
				var length := UPPER_ARM if proximal else FOREARM
				var w := .078 if proximal else .063
				var cloth := jacket
				ring_shape(Vector3.ZERO,[Vector3(-length-.015,w*.66,w*.68),Vector3(-length+.035,w*.87,w*.88),Vector3(-length+.072,w*.76,w*.79),Vector3(-length*.45,w,w*.98),Vector3(-.027,w*1.03,w),Vector3(.032,w*.69,w*.68),Vector3(.052,.002,.002)],cloth)
				if not proximal:
					ring_shape(Vector3.ZERO,[Vector3(-length,w*.76,w*.78),Vector3(-length+.052,w*.85,w*.86)],jacket.darkened(.22))
			"boot":
				oval(Vector3(0,-.021,-.054),Vector3(.075,.067,.136),leather)
				oval(Vector3(0,-.074,-.056),Vector3(.078,.021,.140),leather.darkened(.37))
			"hand":
				oval(Vector3(0,-.030,-.012),Vector3(.045,.054,.032),skin)
				for n in 4:
					oval(Vector3((n-1.5)*.019,-.070,-.029),Vector3(.012,.026,.018),skin.darkened(.045*n))
				oval(Vector3(.032,-.026,-.036),Vector3(.020,.038,.019),skin.darkened(.07))
		surface.generate_normals()
		surface.index()
		meshes[key] = surface.commit()
		surface = null
	var piece := MeshInstance3D.new()
	piece.mesh = meshes[key]
	if part == "thigh":
		piece.scale.y = THIGH / .41
	elif part == "shin":
		piece.scale.y = SHIN / .40
	piece.material_override = material
	node.add_child(piece)

func _ready() -> void:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://shaders/rescue_uniform.gdshader")
	add_child(hips)
	hips.scale = Vector3.ONE * FIGURE_SCALE
	if index != 0:
		dress(hips,"pelvis")
	hips.add_child(chest)
	dress(chest,"body")
	chest.add_child(head)
	head.position.y = .405
	head.scale = Vector3(.94,1.0,.95)
	dress(head,"head")
	for s in [-1,1]:
		var hip := joint(hips,Vector3(s*.106,0,0))
		var knee := joint(hip,Vector3.DOWN*THIGH)
		var ankle := joint(knee,Vector3.DOWN*SHIN)
		var shoulder := joint(chest,Vector3(s*.197,.317,0))
		var elbow := joint(shoulder,Vector3.DOWN*UPPER_ARM)
		var wrist := joint(elbow,Vector3.DOWN*FOREARM)
		thighs.append(hip); shins.append(knee); boots.append(ankle)
		sleeves.append(shoulder); forearms.append(elbow); hands.append(wrist)
		if index != 0:
			dress(hip,"thigh")
			dress(knee,"shin")
			dress(shoulder,"sleeve")
			dress(elbow,"forearm")
		dress(ankle,"boot")
		dress(wrist,"hand")
	if index == 0:
		var uniform := LEAD_UNIFORM.instantiate()
		hips.add_child(uniform)
		var fabric := uniform.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		fabric.material_override = material
		uniform_rig = uniform.find_children("*","Skeleton3D",true,false)[0]
		var by_name := {"Pelvis": null, "Spine": chest,
			"HipL": thighs[0], "KneeL": shins[0], "ShoulderL": sleeves[0], "ElbowL": forearms[0],
			"HipR": thighs[1], "KneeR": shins[1], "ShoulderR": sleeves[1], "ElbowR": forearms[1]}
		for bone in uniform_rig.get_bone_count():
			uniform_drivers.append(by_name[uniform_rig.get_bone_name(bone)])
	pose(0)

# Two segments in the local sagittal plane. Both hands stay at their own
# rail coordinates even as the rider absorbs movement through the hips.
func reach(upper: Node3D, lower: Node3D, goal: Vector3, a: float, b: float, bend: float) -> void:
	var d := clampf(Vector2(goal.z,goal.y).length(),absf(a-b)+.001,a+b-.001)
	var elbow := acos(clampf((d*d-a*a-b*b)/(2*a*b),-1,1))*bend
	upper.rotation.x = atan2(-goal.z,-goal.y)-atan2(b*sin(elbow),a+b*cos(elbow))
	lower.rotation.x = elbow

# x = boot pitch, y = ankle height, z = travel relative to the hip.
# Match swing velocity to the speed of the grounded ankle at BOTH contacts.
func _ankle_path(step: float, stride: float, pace: float) -> Vector3:
	var half_span := stride * STANCE * .5 / FIGURE_SCALE
	if step < STANCE:
		var support := step / STANCE
		var push := smoothstep(.55,1,support)
		var pitch := .10*(1.0-smoothstep(0,.27,support)) - .48*push
		return Vector3(pitch,.091+.067*push,lerpf(-half_span,half_span,support))
	var u := (step-STANCE)/(1.0-STANCE)
	var tangent := stride*(1.0-STANCE)/FIGURE_SCALE
	var z := lerpf(half_span,-half_span,smoothstep(0,1,u)) + tangent*u*(1-u)*(1-2*u)
	var lift := (.15+.23*pace)*pow(sin(PI*pow(u,.80)),1.6)
	var y := .091 + .067*(1.0-smoothstep(0,.35,u)) + lift
	return Vector3(lerpf(-.48,.10,smoothstep(.35,1,u))-.28*sin(PI*u),y,z)


func _reachable_hip(ankle: Vector3) -> float:
	var length := THIGH + SHIN - .005
	return ankle.y + sqrt(maxf(0,length*length-ankle.z*ankle.z))


func pose(dt: float, motion := 0.0) -> void:
	var running := state in [State.RUN, State.RETURN]
	phase += dt * 3.2
	var pace := clampf(run_speed / CRUISE_SPEED, 0.0, 1.0) if running else 0.0
	var stride_length := lerpf(.76, STRIDE_LENGTH, pace)
	gait_cycle = fposmod(gait_cycle + travelled / stride_length, 1.0)
	travelled = 0.0
	var gait := gait_cycle * TAU
	var mount := smoothstep(.18,.95,climb) if state == State.CLIMB else float(state == State.RIDE)
	var left_ankle := Vector3.ZERO
	var right_ankle := Vector3.ZERO
	var hip_height := .968
	if running:
		left_ankle = _ankle_path(gait_cycle,stride_length,pace)
		right_ankle = _ankle_path(fposmod(gait_cycle+.5,1.0),stride_length,pace)
		var bounce := .032*pace*cos(2.0*(gait - STANCE*PI))
		hip_height = minf(.884-bounce,minf(_reachable_hip(left_ankle),_reachable_hip(right_ankle)))
	var braced := motion * sin(phase+index)
	hips.position.y = FIGURE_SCALE * lerpf(hip_height,.104 + .013*braced,mount)
	hips.rotation.y = .10*cos(gait) if running else 0.0
	chest.rotation.y = -.24*cos(gait) if running else mount*.055*sin(index)
	chest.rotation.x = lerpf(-.09-.115*pace if running else -.07,-.24+.035*braced,mount)
	head.rotation.y = .13*cos(gait) if running else .10*sin(phase*.42+index)
	head.rotation.x = .13 if running else .08*mount
	# Shift the centre of mass onto the planted foot. The shoulders and
	# head counterbalance the pelvis instead of rocking as one rigid unit.
	hips.position.x = -.019*sin(gait) if running else 0.0
	hips.rotation.z = .047*sin(gait) if running else 0.0
	chest.rotation.z = -.081*sin(gait) if running else .035*braced
	head.rotation.z = -.65*(hips.rotation.z+chest.rotation.z)
	for i in 2:
		var rest_thigh := .15
		var rest_shin := -.30
		var foot_pitch := 0.0
		if running:
			var ankle_goal := left_ankle if i == 0 else right_ankle
			foot_pitch = ankle_goal.x
			reach(thighs[i],shins[i],Vector3(0,ankle_goal.y-hip_height,ankle_goal.z),THIGH,SHIN,-1)
			rest_thigh = thighs[i].rotation.x
			rest_shin = shins[i].rotation.x
		var tucked := (i+index)%2==0
		var riding_thigh := deg_to_rad(90.0 if tucked else 69.0)
		var riding_shin := deg_to_rad(-117.0 if tucked else -84.0)
		thighs[i].rotation.x = lerpf(rest_thigh,riding_thigh,mount)
		thighs[i].rotation.z = (.15 if i==1 else -.15)*mount
		shins[i].rotation.x = lerpf(rest_shin,riding_shin,mount)
		boots[i].rotation.x = foot_pitch-thighs[i].rotation.x-shins[i].rotation.x
		sleeves[i].rotation.x = -.57*pace*cos(gait+i*PI+.40)-.06 if running else .05
		forearms[i].rotation.x = 1.24+.20*cos(gait+i*PI+.40) if running else .51
		if state == State.CLIMB and climb < .72:
			var step := sin(PI*clampf((climb-i*.16)/.65,0,1))
			thighs[i].rotation.x += .90*step
			shins[i].rotation.x -= .98*step
			sleeves[i].rotation.x += 2.25*step
		if mount > .01:
			var goal := chest.to_local(to_global(Vector3(sleeves[i].position.x,.34,-.32)*FIGURE_SCALE)) - sleeves[i].position
			var prev := sleeves[i].rotation.x
			var prev_elbow := forearms[i].rotation.x
			reach(sleeves[i],forearms[i],goal,UPPER_ARM,FOREARM,1)
			sleeves[i].rotation.x = lerpf(prev,sleeves[i].rotation.x,mount)
			forearms[i].rotation.x = lerpf(prev_elbow,forearms[i].rotation.x,mount)
	# The rig is parented to the animated pelvis. Joint rotations come from
	# the same poses that place the boots and hold the hands on the rail.
	if uniform_rig:
		for bone in uniform_drivers.size():
			var joint_driver := uniform_drivers[bone]
			if joint_driver:
				uniform_rig.set_bone_pose_rotation(bone,joint_driver.quaternion)
