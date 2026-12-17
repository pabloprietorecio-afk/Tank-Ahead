extends TextureRect
## Fixed-height, cast-metal digits; switching the artwork does not change the layout.
const PLATES: Array[Texture2D] = [
	preload("res://assets/icon/continue_digit_1.svg"),
	preload("res://assets/icon/continue_digit_2.svg"),
	preload("res://assets/icon/continue_digit_3.svg"),
	preload("res://assets/icon/continue_digit_4.svg"),
	preload("res://assets/icon/continue_digit_5.svg"),
	preload("res://assets/icon/continue_digit_6.svg"),
]
var seconds: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(192, 204)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_seconds(6)


func show_seconds(remaining: int) -> void:
	var digit := clampi(remaining, 1, PLATES.size())
	if seconds == digit:
		return
	seconds = digit
	texture = PLATES[digit - 1]
