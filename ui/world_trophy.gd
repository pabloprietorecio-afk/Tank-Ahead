class_name WorldTrophy
extends Control

func _init() -> void:
	custom_minimum_size = Vector2(52,52)
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 52.0
	draw_set_transform(size * 0.5 - Vector2(26,26) * scale_factor, 0, Vector2.ONE * scale_factor)
	var gold := Color("ffce66")
	var shadow := Color("b97625")
	var shine := Color("fff1b7")
	for x in [13,39]:
		draw_arc(Vector2(x,17), 9, 0, TAU, 30, gold, 3.2, true)
	draw_rect(Rect2(23,28,6,12),shadow)
	draw_rect(Rect2(24,28,2,12),shine)
	draw_rect(Rect2(17,37,18,4),gold)
	draw_rect(Rect2(12,41,28,7),shadow)
	draw_rect(Rect2(13,41,26,4),gold)
	draw_colored_polygon(PackedVector2Array([Vector2(12,6),Vector2(40,6),Vector2(38,22),Vector2(33,29),Vector2(26,32),Vector2(19,29),Vector2(14,22)]),gold)
	draw_colored_polygon(PackedVector2Array([Vector2(33,6),Vector2(40,6),Vector2(38,22),Vector2(33,29),Vector2(26,32),Vector2(31,23)]),shadow)
	draw_line(Vector2(11,6),Vector2(41,6),shine,3,true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2(26,17) + Vector2.UP.rotated(i * PI / 5) * (8 if i % 2 == 0 else 3.7))
	draw_colored_polygon(star, Color("71431a"))
