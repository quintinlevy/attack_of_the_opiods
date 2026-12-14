@tool
class_name BidSign
extends Sprite3D
## The "Raise the bid?" button: look at it and press X to raise the bid.
##
## With a `button_texture` (the default, assets/white_board/white_board_raise_button.png)
## it shows that picture, cropped to its visible pixels. TableSeating then
## sticks it onto the whiteboard (BidBoard.place_on_board), where it turns with
## the board. While the player edits a bid, the picture is swapped for
## `confirm_text` written in ink on the board.
##
## Without a texture it draws its own rounded sign with `text`, standing on
## the table opposite the player and turning to face the camera.

## The button picture. Leave empty to draw a plain sign instead.
@export var button_texture: Texture2D = preload("res://assets/white_board/white_board_raise_button.png"):
	set(v):
		button_texture = v
		_apply()
## Color of `confirm_text` when it's written on the whiteboard.
@export var ink_color: Color = Color(0.08, 0.08, 0.1):
	set(v):
		ink_color = v
		_apply()
## Fills the see-through inside of the button picture with this color, so
## the look-at outline only goes around the button. Alpha 0 = leave it.
@export var button_fill_color: Color = Color(0.96, 0.96, 0.96):
	set(v):
		button_fill_color = v
		_apply()
## The button picture is blown up this many times (hard pixel edges) and
## then drawn smoothly, the same way the whiteboard is drawn, so it looks
## as sharp as the board instead of blurry or jagged.
@export_range(1, 8) var button_upscale: int = 4:
	set(v):
		button_upscale = v
		_apply()
## Height of the confirm text on the whiteboard, in meters per line.
@export_range(0.01, 1.0, 0.005) var board_text_height: float = 0.1:
	set(v):
		board_text_height = v
		_apply()
## Where the picture's center was in the full (uncropped) picture, in pixels.
## Set when the picture is cropped; BidBoard uses it to place the button.
var button_center_px: Vector2

@export var text: String = "Raise the bid?":
	set(v):
		text = v
		_apply()
## Shown instead of `text` while the player is editing a bid.
@export_multiline var confirm_text: String = "Confirm (X)\nCancel (O)":
	set(v):
		confirm_text = v
		_apply()
## On the whiteboard, while editing: each word with its button picture after
## it ("Confirm" + X, "Cancel" + O), one per line.
@export var confirm_word: String = "Confirm":
	set(v):
		confirm_word = v
		_apply()
@export var cancel_word: String = "Cancel":
	set(v):
		cancel_word = v
		_apply()
@export var confirm_icon: Texture2D = preload("res://assets/X_button_sprite.png"):
	set(v):
		confirm_icon = v
		_apply()
@export var cancel_icon: Texture2D = preload("res://assets/O_button_sprite.png"):
	set(v):
		cancel_icon = v
		_apply()
## Button picture height compared to one line of text (1 = same height).
@export_range(0.2, 3.0, 0.05) var icon_scale: float = 1.0:
	set(v):
		icon_scale = v
		_apply()
## Space between a word and its button picture, in meters.
@export_range(0.0, 0.2, 0.005) var icon_gap: float = 0.02:
	set(v):
		icon_gap = v
		_apply()
## Size of the sign, in meters.
@export var sign_size: Vector2 = Vector2(0.65, 0.2):
	set(v):
		sign_size = v
		_apply()
## Corner roundness, as a fraction of the sign's height (0.5 = fully round ends).
@export_range(0.0, 0.5, 0.01) var corner_roundness: float = 0.3:
	set(v):
		corner_roundness = v
		_apply()
@export var background_color: Color = Color(0.08, 0.08, 0.08):
	set(v):
		background_color = v
		_apply()
@export var border_color: Color = Color.WHITE:
	set(v):
		border_color = v
		_apply()
## Border thickness, as a fraction of the sign's height.
@export_range(0.0, 0.3, 0.005) var border_fraction: float = 0.04:
	set(v):
		border_fraction = v
		_apply()
@export var text_color: Color = Color.WHITE:
	set(v):
		text_color = v
		_apply()
## Text height, as a fraction of the sign's height.
@export_range(0.05, 1.0, 0.01) var text_fraction: float = 0.34:
	set(v):
		text_fraction = v
		_apply()
## Picture resolution of the generated sign.
@export_range(64, 2048) var pixels_per_meter: int = 800:
	set(v):
		pixels_per_meter = v
		_apply()
## Turn toward the player's camera every frame (in the game).
@export var face_camera: bool = true

var _label: Label3D
## Words + button pictures shown on the whiteboard while editing.
var _confirm_row: Node3D
var _confirm_mode: bool = false


## Switch between "Raise the bid?" (false) and "Confirm (X) / Cancel (O)" (true).
func set_confirm_mode(on: bool) -> void:
	_confirm_mode = on
	_apply()


func _ready() -> void:
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_apply()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not face_camera:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var to_camera := camera.global_position - global_position
	to_camera.y = 0.0
	if to_camera.length_squared() > 0.0001:
		global_rotation.y = atan2(to_camera.x, to_camera.z)


func _apply() -> void:
	if not is_inside_tree():
		return
	if button_texture != null:
		_apply_button()
		return
	var px := Vector2i(maxi(4, int(sign_size.x * pixels_per_meter)), maxi(4, int(sign_size.y * pixels_per_meter)))
	texture = ImageTexture.create_from_image(_rounded_rect(px))
	pixel_size = 1.0 / pixels_per_meter
	if _label == null:
		_label = Label3D.new()
		_label.name = "Text"
		add_child(_label, false, Node.INTERNAL_MODE_BACK)
	_label.visible = true
	_label.text = confirm_text if _confirm_mode else text
	_label.modulate = text_color
	_label.outline_size = 0
	_label.double_sided = true
	_label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	_label.font_size = 64
	_label.pixel_size = sign_size.y * text_fraction / 64.0
	_label.position = Vector3(0.0, 0.0, 0.002)  # just in front of the sign


## Show the button picture (cropped), or the confirm text while editing.
func _apply_button() -> void:
	var image := button_texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	if image != null:
		var used := image.get_used_rect()
		button_center_px = Vector2(used.get_center())
		var cropped := image.get_region(used) if used.has_area() else image
		if button_fill_color.a > 0.0:
			_fill_inside(cropped, button_fill_color)
		if button_upscale > 1:
			cropped.resize(cropped.get_width() * button_upscale, cropped.get_height() * button_upscale,
					Image.INTERPOLATE_NEAREST)
		texture = ImageTexture.create_from_image(cropped)
	else:
		texture = button_texture
		button_center_px = button_texture.get_size() / 2.0
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	centered = true
	# Hide the picture (not the node) while editing, so the text stays.
	modulate = Color(1, 1, 1, 0) if _confirm_mode else Color.WHITE
	if _label == null:
		_label = Label3D.new()
		_label.name = "Text"
		add_child(_label, false, Node.INTERNAL_MODE_BACK)
	var use_icons := confirm_icon != null and cancel_icon != null
	_label.visible = _confirm_mode and not use_icons
	_build_confirm_row()
	_confirm_row.visible = _confirm_mode and use_icons
	_label.text = confirm_text
	_label.modulate = ink_color
	_label.outline_size = 0
	_label.double_sided = true
	_label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_label.font_size = 64
	_label.pixel_size = board_text_height / 64.0
	_label.position = Vector3(0.0, 0.0, 0.002)


## "Confirm [X]" over "Cancel [O]", centered on the button, in ink.
func _build_confirm_row() -> void:
	if _confirm_row != null:
		_confirm_row.queue_free()
	_confirm_row = Node3D.new()
	_confirm_row.name = "ConfirmRow"
	add_child(_confirm_row, false, Node.INTERNAL_MODE_BACK)
	_confirm_row.position = Vector3(0.0, 0.0, 0.002)
	var line := board_text_height
	_add_word_line(confirm_word, confirm_icon, line * 0.5)
	_add_word_line(cancel_word, cancel_icon, -line * 0.5)
	_place_confirm_row.call_deferred()


func _add_word_line(word: String, icon: Texture2D, y: float) -> void:
	var label := Label3D.new()
	label.text = word
	label.modulate = ink_color
	label.outline_size = 0
	label.double_sided = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.font_size = 64
	label.pixel_size = board_text_height / 64.0
	label.position = Vector3(0.0, y, 0.0)
	_confirm_row.add_child(label)
	var picture := Sprite3D.new()
	picture.texture = icon
	var icon_height := board_text_height * icon_scale
	picture.pixel_size = icon_height / float(icon.get_height())
	picture.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	picture.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.double_sided = true
	picture.shaded = false
	picture.position = Vector3(0.0, y, 0.0)
	_confirm_row.add_child(picture)


## Line the words up on their right edge with the pictures in one column
## after them, the whole block centered on the button. Needs the words' real
## widths, known once the labels have drawn their text.
func _place_confirm_row() -> void:
	if _confirm_row == null or not is_instance_valid(_confirm_row):
		return
	var labels: Array[Label3D] = []
	var pictures: Array[Sprite3D] = []
	for child in _confirm_row.get_children():
		if child is Label3D:
			labels.append(child)
		elif child is Sprite3D:
			pictures.append(child)
	var widest := 0.0
	for label in labels:
		widest = maxf(widest, label.get_aabb().size.x)
	var icon_height := board_text_height * icon_scale
	var left := -(widest + icon_gap + icon_height) / 2.0
	for label in labels:
		label.position.x = left + widest - label.get_aabb().size.x / 2.0
	for picture in pictures:
		picture.position.x = left + widest + icon_gap + icon_height / 2.0


## Paint every see-through pixel that can't be reached from the picture's
## edge (the inside of the button's outline) with `color`.
func _fill_inside(image: Image, color: Color) -> void:
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	var outside := PackedByteArray()
	outside.resize(w * h)
	var queue: Array[Vector2i] = []
	for x in w:
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in h:
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var i := p.y * w + p.x
		if outside[i] == 1 or image.get_pixelv(p).a > 0.5:
			continue
		outside[i] = 1
		queue.append(p + Vector2i.RIGHT)
		queue.append(p + Vector2i.LEFT)
		queue.append(p + Vector2i.DOWN)
		queue.append(p + Vector2i.UP)
	for y in h:
		for x in w:
			if outside[y * w + x] == 0 and image.get_pixel(x, y).a <= 0.5:
				image.set_pixel(x, y, color)


## A filled rounded rectangle with a border, as an image.
func _rounded_rect(px: Vector2i) -> Image:
	var image := Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
	var radius := corner_roundness * px.y
	var border := border_fraction * px.y
	var half := Vector2(px) / 2.0
	for y in px.y:
		for x in px.x:
			# Distance outside a rounded box (negative = inside).
			var p := (Vector2(x, y) + Vector2(0.5, 0.5) - half).abs() - (half - Vector2(radius, radius))
			var outside := Vector2(maxf(p.x, 0.0), maxf(p.y, 0.0)).length() + minf(maxf(p.x, p.y), 0.0) - radius
			if outside > 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
			elif outside > -border:
				image.set_pixel(x, y, border_color)
			else:
				image.set_pixel(x, y, background_color)
	return image
