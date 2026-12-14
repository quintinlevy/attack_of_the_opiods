class_name ScoreBox
extends PanelContainer
## A rounded box in the bottom-right corner showing the player's score.

## %d = score, %d = points needed to win.
@export var score_text: String = "Score: %d / %d"
@export var font_size: int = 26
@export var text_color: Color = Color.BLACK
## Distance from the screen's bottom-right corner, in pixels.
@export var screen_margin: Vector2 = Vector2(24, 24)
@export var box_min_size: Vector2 = Vector2(200, 64)

var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = box_min_size
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", text_color)
	add_child(_label)
	set_score(0, 0)


func set_score(score: int, points_to_win: int) -> void:
	_label.text = score_text % [score, points_to_win]
	_place.call_deferred()


## Pin to the bottom-right corner.
func _place() -> void:
	reset_size()
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_right = -screen_margin.x
	offset_bottom = -screen_margin.y
	offset_left = offset_right - size.x
	offset_top = offset_bottom - size.y
