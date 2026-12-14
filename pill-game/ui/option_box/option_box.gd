class_name OptionBox
extends PanelContainer
## A small box of options stacked top to bottom, driven by the controller:
##   - up/down (left stick or D-pad: menu_up / menu_down) moves the selection
##     one option at a time, repeating while held, stopping at the ends;
##   - select (X) picks the selected option;
##   - back (O) closes the box, same as picking an option with id &"back".
##
## Fill it with open(); it reports picks with `option_chosen` and closes itself
## on Back. What an option DOES is up to whoever opened the box.

signal option_chosen(id: StringName)
signal closed
## The highlighted option changed (also sent when the box opens).
signal selection_changed(id: StringName)

## The id that means "close the box".
const BACK_ID := &"back"

@export_group("Stick repeat")
## How long to hold before the selection starts repeating, in seconds.
@export_range(0.05, 2.0, 0.01) var repeat_delay: float = 0.4
## Time between repeats while held, in seconds.
@export_range(0.02, 1.0, 0.01) var repeat_interval: float = 0.15

@export_group("Look")
@export var font_size: int = 22
@export var text_color: Color = Color.BLACK
## The chosen row: a dark bar with white text, so it shows on the white
## UI_back box.
@export var selected_text_color: Color = Color.WHITE
@export var selected_background: Color = Color(0.12, 0.12, 0.12)
@export var option_padding: Vector2 = Vector2(12, 4)
## The optional line above the options (see open()).
@export var title_font_size: int = 20
@export var title_color: Color = Color.BLACK

@onready var _list: VBoxContainer = %Options

var _ids: Array[StringName] = []
var _rows: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _selected: int = 0
## Which way the stick is held (-1 up, 1 down, 0 none) and when it next repeats.
var _held: int = 0
var _repeat_timer: float = 0.0
## Ignore input on the frame the box opens, so the press that opened it
## doesn't also pick an option.
var _opened_frame: int = -1


## Show these options. Each entry: {"id": StringName, "text": String}.
## A non-empty `title` is shown above them (not selectable), e.g. a score.
func open(options: Array[Dictionary], title: String = "") -> void:
	for child in _list.get_children():
		child.queue_free()
	if title != "":
		var heading := Label.new()
		heading.text = title
		heading.add_theme_font_size_override("font_size", title_font_size)
		heading.add_theme_color_override("font_color", title_color)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(heading)
		_list.add_child(HSeparator.new())
	_ids.clear()
	_rows.clear()
	_labels.clear()
	for option in options:
		var row := PanelContainer.new()
		var label := Label.new()
		label.text = option.text
		label.add_theme_font_size_override("font_size", font_size)
		row.add_child(label)
		_list.add_child(row)
		_ids.append(option.id)
		_rows.append(row)
		_labels.append(label)
	_selected = 0
	_held = 0
	_opened_frame = Engine.get_process_frames()
	_show_selection()
	show()


func close() -> void:
	hide()
	closed.emit()
	queue_free()


func get_selected_id() -> StringName:
	return _ids[_selected] if _selected < _ids.size() else &""


func _process(delta: float) -> void:
	if Engine.get_process_frames() == _opened_frame:
		return
	var direction := 0
	if Input.is_action_pressed("menu_down"):
		direction += 1
	if Input.is_action_pressed("menu_up"):
		direction -= 1
	if direction == 0:
		_held = 0
		return
	if direction != _held:
		# Just pushed (or pushed the other way): move once, then wait.
		_held = direction
		_repeat_timer = repeat_delay
		_move(direction)
		return
	_repeat_timer -= delta
	if _repeat_timer <= 0.0:
		_repeat_timer += repeat_interval
		_move(direction)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed("select"):
		get_viewport().set_input_as_handled()
		Sfx.play(self, &"menu_select")
		_pick(get_selected_id())
	elif event.is_action_pressed("back"):
		get_viewport().set_input_as_handled()
		Sfx.play(self, &"menu_back")
		_pick(BACK_ID)


func _pick(id: StringName) -> void:
	option_chosen.emit(id)
	if id == BACK_ID:
		close()


## Move the selection, stopping at the first and last option (no wrapping).
func _move(direction: int) -> void:
	var next := clampi(_selected + direction, 0, _ids.size() - 1)
	if next != _selected:
		_selected = next
		_show_selection()
		Sfx.play(self, &"menu_move")


func _show_selection() -> void:
	for i in _rows.size():
		var style := StyleBoxFlat.new()
		style.bg_color = selected_background if i == _selected else Color(0, 0, 0, 0)
		style.content_margin_left = option_padding.x
		style.content_margin_right = option_padding.x
		style.content_margin_top = option_padding.y
		style.content_margin_bottom = option_padding.y
		_rows[i].add_theme_stylebox_override("panel", style)
		_labels[i].add_theme_color_override("font_color",
				selected_text_color if i == _selected else text_color)
	selection_changed.emit(get_selected_id())
