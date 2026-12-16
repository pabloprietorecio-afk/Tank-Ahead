extends Control

const PHOTO := preload("res://assets/dossier/clipboard.jpg")
const D := preload("res://ui/dossier.gd")
var service := false
var split := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

# Crop paper to fit the sheet while preserving the photographed grain.
func _paper(rect: Rect2) -> void:
	if not rect.has_area():
		return
	var tex := Vector2(D.PAPER.get_size())
	var source := rect.size / maxf(rect.size.x / tex.x, rect.size.y / tex.y)
	draw_rect(Rect2(rect.position + Vector2(4,6), rect.size),Color("34281866"))
	draw_texture_rect_region(D.PAPER, rect, Rect2((tex-source)*0.5,source))
	draw_rect(rect,Color("9e896b"),false,1,true)

func _draw() -> void:
	if size.x < 80 or size.y < 80:
		return
	if service:
		# The portrait sits on the photographed clipboard; the record overlaps its edge.
		var left := Rect2(18,9,minf(425,size.x * 0.43),size.y - 22)
		var src := Rect2(56,194,842,1316)
		var ratio := minf(left.size.x / src.size.x, left.size.y / src.size.y)
		var card := Rect2(left.position,src.size * ratio)
		draw_texture_rect_region(PHOTO,card,src)
		var edge := minf(371,card.end.x - 26) if split else 42.0
		_paper(Rect2(edge,21,size.x-edge-26,size.y-41))
		return
