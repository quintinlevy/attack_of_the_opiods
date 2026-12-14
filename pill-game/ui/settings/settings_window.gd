class_name SettingsWindow
extends PanelContainer
## The settings window: Master / Music / SFX volume sliders, a Sheriff Mode
## toggle and Go back. Controller only:
##   - up/down picks a row (repeats while held);
##   - left/right moves a slider (repeats while held) or flips the toggle;
##   - X flips the toggle or picks Go back;
##   - O closes the window.
## Values live in GameSettings. Closing frees the window and emits `closed`.

signal closed

@export_group("Text")
@export var title_text: String = "Settings"
@export var master_text: String = "Master Volume"
@export var music_text: String = "Music Volume"
@export var sfx_text: String = "SFX Volume"
@export var sheriff_text: String = "Sheriff Mode"
@export var on_text: String = "On"
@export var off_text: String = "Off"
@export var back_text: String = "Go back"

@export_group("Look")
@export var box_style: StyleBox = preload("res://ui/ui_back_style.tres")
@export var font_size: int = 22
@export var title_font_size: int = 24
@export var text_color: Color = Color.BLACK
@export var selected_text_color: Color = Color.WHITE
@export var selected_background: Color = Color(0.12, 0.12, 0.12)
@export var row_padding: Vector2 = Vector2(12, 6)
## Width of the name column and of each slider, in pixels.
@export var name_width: float = 200.0
@export var slider_width: float = 220.0
@export var slider_height: float = 10.0
@export var slider_track_color: Color = Color(0.75, 0.75, 0.75)
@export var slider_fill_color: Color = Color(0.15, 0.15, 0.15)
## The fill on the selected row (it sits on the dark bar).
@export var selected_slider_fill_color: Color = Color.WHITE

@export_group("Controls")
## How much one left/right step changes a volume (0..1).
@export_range(0.01, 0.5, 0.01) var volume_step: float = 0.05
@export_range(0.05, 2.0, 0.01) var repeat_delay: float = 0.35
@export_range(0.02, 1.0, 0.01) var repeat_interval: float = 0.06

enum Row { MASTER, MUSIC, SFX, SHERIFF, BACK }

var _rows: Array[PanelContainer] = []
var _names: Array[Label] = []
var _sliders: Dictionary = {}  # Row -> ProgressBar
var _percent: Dictionary = {}  # Row -> Label
var _sheriff_value: Label
var _selected: int = Row.MASTER
var _held := Vector2i.ZERO
var _repeat := Vector2.ZERO
var _opened_frame: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if box_style != null:
		add_theme_stylebox_override("panel", box_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var title := _label(title_text, title_font_size)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(HSeparator.new())
	for row in [Row.MASTER, Row.MUSIC, Row.SFX, Row.SHERIFF, Row.BACK]:
		column.add_child(_make_row(row))
	_opened_frame = Engine.get_process_frames()
	_refresh()


func _make_row(row: Row) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	panel.add_child(line)
	var name_label := _label(_row_text(row), font_size)
	line.add_child(name_label)
	match row:
		Row.MASTER, Row.MUSIC, Row.SFX:
			name_label.custom_minimum_size.x = name_width
			var bar := ProgressBar.new()
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.step = 0.0
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(slider_width, slider_height)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(bar)
			_sliders[row] = bar
			var percent := _label("", font_size)
			percent.custom_minimum_size.x = 56
			percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(percent)
			_percent[row] = percent
		Row.SHERIFF:
			name_label.custom_minimum_size.x = name_width
			_sheriff_value = _label("", font_size)
			line.add_child(_sheriff_value)
	_rows.append(panel)
	_names.append(name_label)
	return panel


func _row_text(row: Row) -> String:
	match row:
		Row.MASTER: return master_text
		Row.MUSIC: return music_text
		Row.SFX: return sfx_text
		Row.SHERIFF: return sheriff_text
	return back_text


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", text_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func close() -> void:
	hide()
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	if Engine.get_process_frames() == _opened_frame:
		return
	var stick := Vector2i(
			int(Input.is_action_pressed("menu_right")) - int(Input.is_action_pressed("menu_left")),
			int(Input.is_action_pressed("menu_down")) - int(Input.is_action_pressed("menu_up")))
	# Up/down: rows.
	if stick.y != _held.y:
		_held.y = stick.y
		_repeat.y = repeat_delay
		if stick.y != 0:
			_move(stick.y)
	elif stick.y != 0:
		_repeat.y -= delta
		if _repeat.y <= 0.0:
			_repeat.y += repeat_interval * 2.0
			_move(stick.y)
	# Left/right: sliders and the toggle.
	if stick.x != _held.x:
		_held.x = stick.x
		_repeat.x = repeat_delay
		if stick.x != 0:
			_adjust(stick.x)
	elif stick.x != 0 and _selected <= Row.SFX:
		_repeat.x -= delta
		if _repeat.x <= 0.0:
			_repeat.x += repeat_interval
			_adjust(stick.x)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed("select"):
		get_viewport().set_input_as_handled()
		if _selected == Row.SHERIFF or _selected == Row.BACK:
			Sfx.play(self, &"menu_select")
		match _selected:
			Row.SHERIFF:
				GameSettings.sheriff_mode = not GameSettings.sheriff_mode
				_refresh()
			Row.BACK:
				close()
	elif event.is_action_pressed("back"):
		get_viewport().set_input_as_handled()
		Sfx.play(self, &"menu_back")
		close()
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()


func _move(direction: int) -> void:
	var next := clampi(_selected + direction, 0, _rows.size() - 1)
	if next != _selected:
		_selected = next
		_refresh()
		Sfx.play(self, &"menu_move")


func _adjust(direction: int) -> void:
	match _selected:
		Row.MASTER:
			GameSettings.master_volume = _step(GameSettings.master_volume, direction)
		Row.MUSIC:
			GameSettings.music_volume = _step(GameSettings.music_volume, direction)
		Row.SFX:
			GameSettings.sfx_volume = _step(GameSettings.sfx_volume, direction)
		Row.SHERIFF:
			GameSettings.sheriff_mode = direction > 0
		_:
			return
	_refresh()
	Sfx.play(self, &"menu_move")


func _step(value: float, direction: int) -> float:
	return clampf(snappedf(value + direction * volume_step, volume_step), 0.0, 1.0)


func _refresh() -> void:
	var values := {Row.MASTER: GameSettings.master_volume,
			Row.MUSIC: GameSettings.music_volume, Row.SFX: GameSettings.sfx_volume}
	for i in _rows.size():
		var on := i == _selected
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = selected_background if on else Color(0, 0, 0, 0)
		row_style.content_margin_left = row_padding.x
		row_style.content_margin_right = row_padding.x
		row_style.content_margin_top = row_padding.y
		row_style.content_margin_bottom = row_padding.y
		_rows[i].add_theme_stylebox_override("panel", row_style)
		var color := selected_text_color if on else text_color
		_names[i].add_theme_color_override("font_color", color)
		if _sliders.has(i):
			var bar: ProgressBar = _sliders[i]
			bar.value = values[i]
			var track := StyleBoxFlat.new()
			track.bg_color = slider_track_color
			track.set_corner_radius_all(3)
			var fill := StyleBoxFlat.new()
			fill.bg_color = selected_slider_fill_color if on else slider_fill_color
			fill.set_corner_radius_all(3)
			bar.add_theme_stylebox_override("background", track)
			bar.add_theme_stylebox_override("fill", fill)
			var percent: Label = _percent[i]
			percent.text = "Off" if values[i] <= 0.001 else "%d%%" % roundi(values[i] * 100.0)
			percent.add_theme_color_override("font_color", color)
		if i == Row.SHERIFF and _sheriff_value != null:
			_sheriff_value.text = on_text if GameSettings.sheriff_mode else off_text
			_sheriff_value.add_theme_color_override("font_color", color)
