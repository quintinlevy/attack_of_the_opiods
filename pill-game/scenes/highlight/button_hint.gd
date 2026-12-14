class_name ButtonHint
extends Sprite3D
## A small X button picture floating above whatever the player is looking at
## and can pick: above a CPU's head (looking at the CPU or its cup), above the
## player's own cup, and above the raise button. Hidden when nothing is
## focused or `show_when` says no. Follows its anchor every frame (heads
## jitter), always faces the camera and draws on top.

## The button picture (art by the human).
@export var button_texture: Texture2D = preload("res://assets/X_button_sprite.png")
## Size of the picture on screen: its height as if it were 1 m away, in
## meters. It stays this size on screen however far the thing is.
@export_range(0.005, 0.5, 0.005) var hint_height: float = 0.08
## Space between the top of the anchor picture and the bottom of the hint,
## in meters.
@export_range(-0.5, 0.5, 0.005) var gap: float = 0.03
## The raise button sits right under the bid counts, so its hint goes to the
## right of it instead of above (false = above, like the others).
@export var raise_button_hint_beside: bool = true

## The LookPicker whose focus this follows.
var look_picker: LookPicker
## Optional check: while it returns false the hint stays hidden.
var show_when: Callable

var _anchor: Sprite3D
var _empty_rows: Dictionary = {}  # Texture2D -> int


func _ready() -> void:
	texture = button_texture
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fixed_size = true
	no_depth_test = true
	render_priority = 10
	shaded = false
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if button_texture != null:
		pixel_size = hint_height / float(button_texture.get_height())
	offset = Vector2(0.0, button_texture.get_height() / 2.0) if button_texture != null else Vector2.ZERO
	visible = false


func _process(_delta: float) -> void:
	var focused: Highlightable = look_picker.focused if look_picker != null else null
	_anchor = _anchor_for(focused) if focused != null and is_instance_valid(focused) else null
	var on: bool = _anchor != null and _anchor.is_visible_in_tree() \
			and (not show_when.is_valid() or show_when.call())
	visible = on
	if on:
		if raise_button_hint_beside and focused.target is BidSign:
			global_position = _right_of(_anchor) + _anchor.global_basis.x.normalized() * gap
			offset = Vector2(button_texture.get_width() / 2.0, 0.0) if button_texture != null else Vector2.ZERO
		else:
			global_position = _top_of(_anchor) + Vector3.UP * gap
			offset = Vector2(0.0, button_texture.get_height() / 2.0) if button_texture != null else Vector2.ZERO


## The picture the hint sits above: a CPU's head for a CPU seat, the cup for
## the player's seat, otherwise the focused picture itself (the raise button).
func _anchor_for(item: Highlightable) -> Sprite3D:
	if item.seat != null:
		if item.seat.character is CpuCharacter:
			return (item.seat.character as CpuCharacter).head
		if item.seat.cup != null:
			return item.seat.cup
	return item.target


## World position of the top middle of a sprite's visible pixels.
func _top_of(sprite: Sprite3D) -> Vector3:
	var box := sprite.get_aabb()
	var top := box.end.y - _empty_rows_on_top(sprite.texture) * sprite.pixel_size
	return sprite.global_transform * Vector3(box.get_center().x, top, 0.0)


## World position of the middle of a sprite's right edge.
func _right_of(sprite: Sprite3D) -> Vector3:
	var box := sprite.get_aabb()
	return sprite.global_transform * Vector3(box.end.x, box.get_center().y, 0.0)


## Fully see-through rows above a picture's pixels (worked out once per picture).
func _empty_rows_on_top(picture: Texture2D) -> int:
	if picture == null:
		return 0
	if not _empty_rows.has(picture):
		var image := picture.get_image()
		_empty_rows[picture] = image.get_used_rect().position.y if image != null else 0
	return _empty_rows[picture]
