@tool
class_name BidSign
extends Sprite3D
## A small sign standing on the table, opposite the player, that says
## "Raise the bid?". It will become something you look at and select to raise
## your bet; for now it only shows (and outlines when you look at it).
## TableSeating places it. It always turns to face the player's camera.

@export var text: String = "Raise the bid?":
	set(v):
		text = v
		_apply()
## Shown instead of `text` while the player is editing a bid.
@export_multiline var confirm_text: String = "Confirm (X)\nCancel (O)":
	set(v):
		confirm_text = v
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
	var px := Vector2i(maxi(4, int(sign_size.x * pixels_per_meter)), maxi(4, int(sign_size.y * pixels_per_meter)))
	texture = ImageTexture.create_from_image(_rounded_rect(px))
	pixel_size = 1.0 / pixels_per_meter
	if _label == null:
		_label = Label3D.new()
		_label.name = "Text"
		add_child(_label, false, Node.INTERNAL_MODE_BACK)
	_label.text = confirm_text if _confirm_mode else text
	_label.modulate = text_color
	_label.outline_size = 0
	_label.double_sided = true
	_label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	_label.font_size = 64
	_label.pixel_size = sign_size.y * text_fraction / 64.0
	_label.position = Vector3(0.0, 0.0, 0.002)  # just in front of the sign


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
