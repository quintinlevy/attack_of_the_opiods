class_name AnswerPrompt
extends Control
## Shown at the bottom of the screen when the player must answer a bid:
## two button pictures side by side, each with a box under it naming the
## answer ("LIAR!" under X, "Seems Legit" under O by default).
## Pressing a button emits `answered`. If a low-sanity side effect forces the
## answer, both boxes show the forced answer.

signal answered(liar: bool)

@export_group("Buttons")
## Input action and picture for "LIAR!". With no picture, a placeholder
## button is drawn.
@export var liar_action: StringName = &"select"
@export var liar_icon: Texture2D
@export var liar_glyph: String = "X"
@export var liar_text: String = "LIAR!"
## Input action and picture for "Seems Legit".
@export var seems_legit_action: StringName = &"back"
@export var seems_legit_icon: Texture2D
@export var seems_legit_glyph: String = "O"
@export var seems_legit_text: String = "Seems Legit"

@export_group("Look")
@export var icon_size: Vector2 = Vector2(64, 64)
@export var label_size: Vector2 = Vector2(180, 48)
@export var font_size: int = 24
@export var gap_between: float = 48.0
## Distance from the bottom of the screen, in pixels.
@export var bottom_margin: float = 32.0
@export var box_color: Color = Color(0.08, 0.08, 0.08, 0.92)
@export var border_color: Color = Color.WHITE
@export var text_color: Color = Color.WHITE

## Return true while another menu has the controller (the prompt then
## ignores presses). Set by TableMatchView.
var blocked: Callable

var _labels: Array[Label] = []
var _shown_frame: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(gap_between))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -bottom_margin
	add_child(row)
	row.add_child(_make_column(liar_icon, liar_glyph))
	row.add_child(_make_column(seems_legit_icon, seems_legit_glyph))
	hide()


## Show the prompt. `forced` is the MatchController's forced answer
## (NONE, SEEMS_LEGIT or LIAR).
func show_prompt(forced: MatchController.ForcedAnswer = MatchController.ForcedAnswer.NONE) -> void:
	var left := liar_text
	var right := seems_legit_text
	if forced == MatchController.ForcedAnswer.LIAR:
		right = liar_text
	elif forced == MatchController.ForcedAnswer.SEEMS_LEGIT:
		left = seems_legit_text
	_labels[0].text = left
	_labels[1].text = right
	_shown_frame = Engine.get_process_frames()
	show()


func hide_prompt() -> void:
	hide()


# _input (not _unhandled_input) so the prompt gets the press before the
# look-and-select controls do.
func _input(event: InputEvent) -> void:
	if not visible or Engine.get_process_frames() == _shown_frame:
		return
	if blocked.is_valid() and blocked.call():
		return
	if event.is_action_pressed(liar_action):
		get_viewport().set_input_as_handled()
		hide()
		answered.emit(true)
	elif event.is_action_pressed(seems_legit_action):
		get_viewport().set_input_as_handled()
		hide()
		answered.emit(false)


func _make_column(icon: Texture2D, glyph: String) -> Control:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)

	var button: Control
	if icon != null:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		button = picture
	else:
		button = Control.new()
		button.draw.connect(_draw_placeholder_button.bind(button, glyph))
	button.custom_minimum_size = icon_size
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(button)

	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = label_size
	var style := StyleBoxFlat.new()
	style.bg_color = box_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	box.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", text_color)
	box.add_child(label)
	column.add_child(box)
	_labels.append(label)
	return column


## Placeholder until a button picture is set: a dark circle with the glyph.
func _draw_placeholder_button(button: Control, glyph: String) -> void:
	var center := button.size / 2.0
	var radius := minf(button.size.x, button.size.y) / 2.0 - 2.0
	button.draw_circle(center, radius, box_color)
	button.draw_arc(center, radius, 0.0, TAU, 48, border_color, 2.0, true)
	var font := button.get_theme_default_font()
	var glyph_size := int(radius * 1.1)
	var text_size := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size)
	button.draw_string(font, center + Vector2(-text_size.x / 2.0, text_size.y * 0.3),
			glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, text_color)
