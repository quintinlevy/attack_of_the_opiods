class_name ContinueBox
extends Control
## A box in the middle of the screen shown when a round ends: an optional
## line saying what happened, and "Continue (X)". Pressing the button emits
## `continued`.

signal continued

@export var continue_action: StringName = &"select"
@export var font_size: int = 26
@export var result_font_size: int = 20
@export var box_min_size: Vector2 = Vector2(280, 0)
## The box picture (UI_back, stretched to fit). Empty = the old flat box
## in box_color / border_color.
@export var box_style: StyleBox = preload("res://ui/ui_back_style.tres")
@export var box_color: Color = Color(0.08, 0.08, 0.08, 0.92)
@export var border_color: Color = Color.WHITE
@export var text_color: Color = Color.BLACK

## Return true while another menu has the controller. Set by TableMatchView.
var blocked: Callable

var _result: Label
var _button: Label
var _shown_frame: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = box_min_size
	var style: StyleBox
	if box_style != null:
		style = box_style.duplicate()
		style.set_content_margin_all(16)
	else:
		var flat := StyleBoxFlat.new()
		flat.bg_color = box_color
		flat.border_color = border_color
		flat.set_border_width_all(2)
		flat.set_corner_radius_all(10)
		flat.set_content_margin_all(16)
		style = flat
	box.add_theme_stylebox_override("panel", style)
	center.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	box.add_child(column)
	_result = _make_label(result_font_size)
	column.add_child(_result)
	_button = _make_label(font_size)
	column.add_child(_button)
	hide()


## Show the box. An empty `result_text` hides the result line.
func show_box(result_text: String, button_text: String) -> void:
	_result.text = result_text
	_result.visible = result_text != ""
	_button.text = button_text
	_shown_frame = Engine.get_process_frames()
	show()


func set_button_text(text: String) -> void:
	_button.text = text


func _input(event: InputEvent) -> void:
	if not visible or Engine.get_process_frames() == _shown_frame:
		return
	if blocked.is_valid() and blocked.call():
		return
	if event.is_action_pressed(continue_action):
		get_viewport().set_input_as_handled()
		hide()
		continued.emit()


func _make_label(size_px: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", text_color)
	return label
