class_name TitleScreen
extends Control
## The title screen: a logo at the top, a random CPU head under it, and a menu (Play, Settings, Credits)
## driven by the controller through an OptionBox. Play dips to white and
## loads the game. Settings opens the SettingsWindow; Credits shows the credits box.
## Everything is built from the exports below.

@export_group("Logo")
## The game's logo (art by the human). Empty = `logo_placeholder_text`.
@export var logo_texture: Texture2D = preload("res://assets/title_icon.png")
## Largest size the logo is drawn at, in pixels (keeps its shape; its
## see-through border is trimmed off first).
@export var logo_max_size: Vector2 = Vector2(380, 190)
## Scale the logo by whole steps (1x, 2x, 3x...) so pixel art stays even.
@export var logo_whole_steps: bool = false
@export var logo_placeholder_text: String = "PILL DICE"
@export var logo_placeholder_font_size: int = 72
@export var logo_placeholder_color: Color = Color.WHITE
## Logo pixels stay crisp (Nearest) instead of smoothed.
@export var logo_pixels_crisp: bool = true

@export_group("CPU head")
## A random CPU head is shown under the logo, from the same pool the table
## picks from (cpu_scene's head_textures).
@export var show_cpu_head: bool = true
## Hide the logo and CPU head while Settings or Credits is open, so those
## taller windows fit on screen. They come back with the main menu.
@export var hide_art_in_submenus: bool = true
@export_file("*.tscn") var cpu_scene_path: String = "res://scenes/cpu.tscn"
## How many times bigger than the picture (see-through border trimmed off).
@export_range(1, 8) var head_scale: int = 2

@export_group("Background")
@export var background_color: Color = Color(0.06, 0.06, 0.07)
## Optional picture behind everything, stretched to cover the screen.
@export var background_texture: Texture2D

@export_group("Menu")
@export var play_text: String = "Play"
@export var settings_text: String = "Settings"
@export var credits_text: String = "Credits"
## Shown in a box when Credits is picked. Kevin MacLeod's music is
## CC BY 4.0: keep this attribution (title, author, source, license, link).
@export_multiline var credits_body: String = """Credits

Game design and art: Quintin Levy

Music: Kevin MacLeod (incompetech.com)
"Killing Time" and "Carefree"
Licensed under Creative Commons: By Attribution 4.0 License
http://creativecommons.org/licenses/by/4.0/"""
@export var credits_back_text: String = "Go back"
## Space between the logo and the menu, in pixels.
@export var menu_gap: float = 20.0
@export var option_box_scene: PackedScene = preload("res://ui/option_box/option_box.tscn")
@export var settings_window_scene: PackedScene = preload("res://ui/settings/settings_window.tscn")
## The scene Play loads (a path, so the two scenes don't load each other).
@export_file("*.tscn") var game_scene_path: String = "res://scenes/main.tscn"

@export_group("Dip to white")
@export var dip_color: Color = Color.WHITE
@export_range(0.0, 5.0, 0.05) var dip_in_seconds: float = 0.6
## Fade in from white when the title screen opens (e.g. after a match).
@export var fade_in_on_open: bool = true
@export_range(0.0, 5.0, 0.05) var fade_in_seconds: float = 0.6

@export_group("Notice")
@export var notice_font_size: int = 22
@export var notice_color: Color = Color.WHITE
@export_range(0.5, 10.0, 0.1) var notice_seconds: float = 2.0

var _menu: OptionBox
var _column: VBoxContainer
var _art: Array[Control] = []
var _notice: Label
var _notice_tween: Tween
var _white: ColorRect
var _starting := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := ColorRect.new()
	background.color = background_color
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	if background_texture != null:
		var picture := TextureRect.new()
		picture.texture = background_texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(picture)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_column = VBoxContainer.new()
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", int(menu_gap))
	center.add_child(_column)
	var logo := _make_logo()
	_column.add_child(logo)
	_art.append(logo)
	var head := _make_head()
	if head != null:
		_column.add_child(head)
		_art.append(head)

	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", notice_font_size)
	_notice.add_theme_color_override("font_color", notice_color)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.anchor_left = 0.0
	_notice.anchor_right = 1.0
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.offset_top = -80.0
	_notice.offset_bottom = -40.0
	_notice.modulate.a = 0.0
	add_child(_notice)

	_open_menu()

	if fade_in_on_open and fade_in_seconds > 0.0:
		var white := _white_overlay()
		white.color.a = 1.0
		var fade := create_tween()
		fade.tween_property(white, "color:a", 0.0, fade_in_seconds)
		fade.tween_callback(func() -> void: white.visible = false)


func _make_logo() -> Control:
	if logo_texture == null:
		var label := Label.new()
		label.text = logo_placeholder_text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", logo_placeholder_font_size)
		label.add_theme_color_override("font_color", logo_placeholder_color)
		return label
	var logo := TextureRect.new()
	logo.texture = _trimmed(logo_texture)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var size := logo.texture.get_size()
	var fit := minf(logo_max_size.x / size.x, logo_max_size.y / size.y)
	if logo_whole_steps and fit >= 1.0:
		fit = floorf(fit)  # 2x, 3x... so the pixels stay even.
	logo.custom_minimum_size = size * fit
	if logo_pixels_crisp:
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return logo


## A random head from the CPU's head pool, drawn crisp under the logo.
func _make_head() -> Control:
	if not show_cpu_head or cpu_scene_path == "":
		return null
	var scene := load(cpu_scene_path) as PackedScene
	if scene == null:
		return null
	var cpu := scene.instantiate()
	var heads: Array = cpu.get("head_textures") if "head_textures" in cpu else []
	cpu.free()
	if heads.is_empty():
		return null
	var picture := TextureRect.new()
	picture.texture = _trimmed(heads.pick_random())
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = picture.texture.get_size() * head_scale
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## The picture without its see-through border, so the space around the
## logo comes from the layout, not from empty pixels.
func _trimmed(picture: Texture2D) -> Texture2D:
	var image := picture.get_image()
	if image == null:
		return picture
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	if not used.has_area() or used.size == image.get_size():
		return picture
	return ImageTexture.create_from_image(image.get_region(used))


func _open_menu() -> void:
	_show_art(true)
	_menu = option_box_scene.instantiate() as OptionBox
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(_menu)
	_menu.option_chosen.connect(_on_option_chosen)
	var options: Array[Dictionary] = [
		{"id": &"play", "text": play_text},
		{"id": &"settings", "text": settings_text},
		{"id": &"credits", "text": credits_text},
	]
	_menu.open(options)


func _on_option_chosen(id: StringName) -> void:
	match id:
		&"play":
			_start_game()
		&"settings":
			_open_settings()
		&"credits":
			_open_credits()
		OptionBox.BACK_ID:
			# Back closes an OptionBox by itself; the title menu stays.
			_open_menu.call_deferred()


## The credits box replaces the menu until X or O closes it.
func _open_credits() -> void:
	var menu := _menu
	_menu = null
	menu.close()
	_show_art(false)
	var box := option_box_scene.instantiate() as OptionBox
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(box)
	var options: Array[Dictionary] = [{"id": &"close", "text": credits_back_text}]
	box.open(options, credits_body)
	box.option_chosen.connect(func(id: StringName) -> void:
		if id != OptionBox.BACK_ID:
			box.close()
		_open_menu.call_deferred())


## The settings window replaces the menu until it closes.
func _open_settings() -> void:
	var menu := _menu
	_menu = null
	menu.close()
	_show_art(false)
	var window := settings_window_scene.instantiate() as SettingsWindow
	window.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(window)
	window.closed.connect(_open_menu.call_deferred)


func _show_art(on: bool) -> void:
	for item in _art:
		item.visible = on or not hide_art_in_submenus


func _start_game() -> void:
	if _starting:
		return
	_starting = true
	_menu.set_process(false)
	_menu.set_process_unhandled_input(false)
	var white := _white_overlay()
	var fade := create_tween()
	fade.tween_property(white, "color:a", 1.0, dip_in_seconds)
	await fade.finished
	get_tree().change_scene_to_file(game_scene_path)


func _show_notice(text: String) -> void:
	_notice.text = text
	if _notice_tween != null:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_seconds)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.4)


func _white_overlay() -> ColorRect:
	if _white == null:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_white = ColorRect.new()
		_white.color = Color(dip_color.r, dip_color.g, dip_color.b, 0.0)
		_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_white)
	_white.visible = true
	return _white
