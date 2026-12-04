class_name Crosshair
extends Control
## A small dot in the middle of the screen, showing where the camera aims.
## Fills the screen but ignores the mouse, so it never blocks other UI.

@export var dot_radius: float = 3.0:
	set(value):
		dot_radius = value
		queue_redraw()
@export var dot_color: Color = Color.WHITE:
	set(value):
		dot_color = value
		queue_redraw()
## A faint dark ring so the dot stays visible on white things (like the cups).
@export var outline_width: float = 1.0:
	set(value):
		outline_width = value
		queue_redraw()
@export var outline_color: Color = Color(0.0, 0.0, 0.0, 0.6):
	set(value):
		outline_color = value
		queue_redraw()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var center := size / 2.0
	if outline_width > 0.0:
		draw_circle(center, dot_radius + outline_width, outline_color)
	draw_circle(center, dot_radius, dot_color)
