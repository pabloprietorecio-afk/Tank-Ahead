extends Control
## Painted metal identification clock and permanent victory mark on the debrief.
var seconds := 90
var confirmed := false

func _ready() -> void:
	custom_minimum_size = Vector2(280, 88)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var ink := Color("#f3e5b7")
	var panel := Rect2(Vector2.ZERO, size)
	draw_rect(panel, Color("#262f29"))
	draw_rect(panel.grow(-3), Color("#81816b"), false, 2)
	for x in [9, size.x - 9]:
		for y in [9, size.y - 9]:
			draw_circle(Vector2(x,y), 2.5, Color("#a49f84"))
	var font := ThemeDB.fallback_font
	if confirmed:
		# Side profile, as on a painted vehicle victory tally.
		var p := Vector2(size.x * 0.5 - 117, 18)
		draw_set_transform(p)
		draw_colored_polygon(PackedVector2Array([Vector2(1,28),Vector2(69,28),Vector2(57,42),Vector2(15,42)]), ink)
		draw_rect(Rect2(7,22,57,5), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(17,21),Vector2(21,10),Vector2(43,10),Vector2(48,21)]), ink)
		draw_rect(Rect2(43,13,35,4), ink)
		draw_line(Vector2(15,51),Vector2(60,4), Color("#d46f52"),5,true)
		draw_set_transform(Vector2.ZERO)
		draw_string(font, Vector2(size.x * 0.5 - 28,37), Loc.t("1 BAJA"), HORIZONTAL_ALIGNMENT_LEFT,-1,29,ink)
		draw_string(font, Vector2(size.x * 0.5 - 28,65), "PANZER IV", HORIZONTAL_ALIGNMENT_LEFT,-1,21,ink)
	else:
		draw_string(font, Vector2(0,24), Loc.t("IDENTIFICACIÓN"), HORIZONTAL_ALIGNMENT_CENTER,size.x,18,ink)
		var digits := "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
		for i in digits.length():
			var x := size.x * 0.5 - 83 + i * 34
			draw_rect(Rect2(x,30,31,49), Color("#131915"))
			draw_string(font, Vector2(x,69), digits[i], HORIZONTAL_ALIGNMENT_CENTER,31,38,Color("#ffc276") if seconds <= 15 else ink)
			draw_line(Vector2(x,54),Vector2(x+31,54), Color("#343831"),1)
