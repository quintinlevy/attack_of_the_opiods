class_name AnswerPrompt
extends Control
## Shown at the bottom of the screen when the player must answer a bid:
## two button pictures side by side, each with the answer's picture under it
## ("SEEMS LEGIT" under Square, "LIAR" under Triangle by default; the same
## pictures the CPUs use in their speech bubbles). Pressing a button emits
## `answered`. The answers have their own buttons, so X / O stay free for
## looking at pills or opening a seat's box while the prompt is up.
## If a low-sanity side effect forces the answer, both show the forced answer.

signal answered(liar: bool)

@export_group("Seems Legit")
## Input action, button picture and answer picture for "Seems Legit". With no
## button picture a placeholder circle is drawn with the glyph inside; the
## glyphs "square", "triangle", "cross" and "circle" are drawn as shapes.
## With no answer picture, a box with the text.
@export var seems_legit_action: StringName = &"answer_seems_legit"
@export var seems_legit_icon: Texture2D
@export var seems_legit_glyph: String = "square"
@export var seems_legit_label: Texture2D
@export var seems_legit_text: String = "Seems Legit"

@export_group("LIAR!")
@export var liar_action: StringName = &"answer_liar"
@export var liar_icon: Texture2D
@export var liar_glyph: String = "triangle"
@export var liar_label: Texture2D
@export var liar_text: String = "LIAR!"

@export_group("Look")
## Put "Seems Legit" on the left (and "LIAR!" on the right).
@export var seems_legit_on_left: bool = true
@export var icon_size: Vector2 = Vector2(64, 64)
## Size of the answer picture (or text box) under each button.
@export var label_size: Vector2 = Vector2(200, 100)
@export var font_size: int = 24
@export var gap_between: float = 48.0
## Distance from the bottom of the screen, in pixels.
@export var bottom_margin: float = 24.0
## The box picture (UI_back, stretched to fit). Empty = the old flat box
## in box_color / border_color.
@export var box_style: StyleBox = preload("res://ui/ui_back_style.tres")
@export var box_color: Color = Color(0.08, 0.08, 0.08, 0.92)
@export var border_color: Color = Color.WHITE
@export var text_color: Color = Color.BLACK
## Placeholder button look (used when a button has no picture).
@export var button_face_color: Color = Color.WHITE
@export var button_rim_color: Color = Color(0.1, 0.1, 0.12)
@export var glyph_color: Color = Color(0.05, 0.05, 0.05)

## Return true while another menu has the controller (the prompt then
## ignores presses). Set by TableMatchView.
var blocked: Callable

## Per column: {"liar": bool, "picture": TextureRect, "label": Label, "box": Control}
var _columns: Array[Dictionary] = []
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
	var order := [false, true] if seems_legit_on_left else [true, false]
	for liar in order:
		row.add_child(_make_column(liar))
	hide()


## Show the prompt. `forced` is the MatchController's forced answer
## (NONE, SEEMS_LEGIT or LIAR).
func show_prompt(forced: MatchController.ForcedAnswer = MatchController.ForcedAnswer.NONE) -> void:
	for column in _columns:
		var shows_liar: bool = column.liar
		if forced == MatchController.ForcedAnswer.LIAR:
			shows_liar = true
		elif forced == MatchController.ForcedAnswer.SEEMS_LEGIT:
			shows_liar = false
		_set_answer(column, shows_liar)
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


func _make_column(liar: bool) -> Control:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)

	var icon: Texture2D = liar_icon if liar else seems_legit_icon
	var glyph: String = liar_glyph if liar else seems_legit_glyph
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

	# The answer: its picture, or a text box if it has none.
	var answer_picture := TextureRect.new()
	answer_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# The answer art is centered in a square picture with empty space above
	# and below; "covered" fills the 2:1 box and trims that space.
	answer_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	answer_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	answer_picture.custom_minimum_size = label_size
	answer_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(answer_picture)

	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(label_size.x, 48)
	var style: StyleBox
	if box_style != null:
		style = box_style.duplicate()
	else:
		var flat := StyleBoxFlat.new()
		flat.bg_color = box_color
		flat.border_color = border_color
		flat.set_border_width_all(2)
		flat.set_corner_radius_all(8)
		style = flat
	box.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", text_color)
	box.add_child(label)
	column.add_child(box)

	var entry := {"liar": liar, "picture": answer_picture, "label": label, "box": box}
	_columns.append(entry)
	_set_answer(entry, liar)
	return column


func _set_answer(column: Dictionary, liar: bool) -> void:
	var picture: Texture2D = liar_label if liar else seems_legit_label
	(column.picture as TextureRect).texture = picture
	(column.picture as TextureRect).visible = picture != null
	(column.label as Label).text = liar_text if liar else seems_legit_text
	(column.box as Control).visible = picture == null


## Placeholder until a button picture is set: a white circle (like the X / O
## button art) with the glyph: a PlayStation shape, or text.
func _draw_placeholder_button(button: Control, glyph: String) -> void:
	var center := button.size / 2.0
	var radius := minf(button.size.x, button.size.y) / 2.0 - 2.0
	button.draw_circle(center, radius, button_face_color)
	button.draw_arc(center, radius, 0.0, TAU, 48, button_rim_color, 3.0, true)
	var r := radius * 0.48
	var width := maxf(2.0, radius * 0.14)
	match glyph:
		"triangle":
			var points := PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.95, r * 0.7),
					center + Vector2(-r * 0.95, r * 0.7), center + Vector2(0, -r)])
			button.draw_polyline(points, glyph_color, width, true)
			return
		"square":
			var half := r * 0.75
			button.draw_rect(Rect2(center - Vector2(half, half), Vector2(half, half) * 2.0), glyph_color, false, width)
			return
		"circle":
			button.draw_arc(center, r * 0.8, 0.0, TAU, 40, glyph_color, width, true)
			return
		"cross":
			var d := r * 0.75
			button.draw_line(center + Vector2(-d, -d), center + Vector2(d, d), glyph_color, width, true)
			button.draw_line(center + Vector2(d, -d), center + Vector2(-d, d), glyph_color, width, true)
			return
	var font := button.get_theme_default_font()
	var glyph_size := int(radius * 1.1)
	var text_size := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size)
	button.draw_string(font, center + Vector2(-text_size.x / 2.0, text_size.y * 0.3),
			glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, glyph_color)
