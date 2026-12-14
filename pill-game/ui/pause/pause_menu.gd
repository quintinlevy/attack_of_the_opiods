class_name PauseMenu
extends Control
## The Start-button menu during play: Go back, Settings, Quit to title.
## Start opens it (when `can_open` allows); O or Go back closes it. Settings
## opens a SettingsWindow; closing that comes back to this menu. The game
## isn't paused: whoever owns this turns off the camera and table input
## while `is_open()`.

signal opened
signal closed
signal quit_to_title
## The settings window was closed (settings may have changed).
signal settings_closed

@export var title_text: String = "Paused"
@export var back_text: String = "Go back"
@export var settings_text: String = "Settings"
@export var quit_text: String = "Quit to title"
@export var option_box_scene: PackedScene = preload("res://ui/option_box/option_box.tscn")
@export var settings_window_scene: PackedScene = preload("res://ui/settings/settings_window.tscn")
## Darkens the game behind the menu (alpha 0 = no darkening).
@export var backdrop_color: Color = Color(0, 0, 0, 0.35)

## Asked when Start is pressed; return false to ignore it (e.g. while another
## box has the controller).
var can_open: Callable

var _box: OptionBox
var _settings: SettingsWindow
var _backdrop: ColorRect
var _open := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop = ColorRect.new()
	_backdrop.color = backdrop_color
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	add_child(_backdrop)


func is_open() -> bool:
	return _open


func is_settings_open() -> bool:
	return _settings != null


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	get_viewport().set_input_as_handled()
	if _open:
		if _settings == null:
			close()
		return
	if can_open.is_valid() and not can_open.call():
		return
	open()


func open() -> void:
	if _open:
		return
	_open = true
	_backdrop.visible = true
	_show_menu()
	opened.emit()


func close() -> void:
	if not _open:
		return
	_open = false
	if _box != null and is_instance_valid(_box):
		var box := _box
		_box = null
		box.close()
	if _settings != null and is_instance_valid(_settings):
		_settings.queue_free()
	_settings = null
	_backdrop.visible = false
	closed.emit()


func _show_menu() -> void:
	_box = option_box_scene.instantiate() as OptionBox
	add_child(_box)
	_box.option_chosen.connect(_on_option_chosen)
	var options: Array[Dictionary] = [
		{"id": &"resume", "text": back_text},
		{"id": &"settings", "text": settings_text},
		{"id": &"quit", "text": quit_text},
	]
	_box.open(options, title_text)
	_box.reset_size()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)


func _on_option_chosen(id: StringName) -> void:
	match id:
		&"resume":
			close()
		OptionBox.BACK_ID:
			_box = null  # Back already closes the box itself.
			close()
		&"settings":
			var box := _box
			_box = null
			box.close()
			_settings = settings_window_scene.instantiate() as SettingsWindow
			add_child(_settings)
			_settings.reset_size()
			_settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
			_settings.closed.connect(_on_settings_closed)
		&"quit":
			close()
			quit_to_title.emit()


func _on_settings_closed() -> void:
	_settings = null
	settings_closed.emit()
	if _open:
		_show_menu.call_deferred()
