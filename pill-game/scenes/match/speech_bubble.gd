class_name SpeechBubble
extends FaceCameraSprite
## A speech bubble over a CPU's head while it decides whether to believe a
## bid: "..." while thinking, then "LIAR" or "SEEMS LEGIT". The bubble
## (assets/speech_bubble.png) turns to face the player, and the picture
## inside it is a child sprite just in front of it. TableMatchView creates one
## per CPU and calls show_over().

enum State { THINKING, LIAR, SEEMS_LEGIT }

@export var bubble_texture: Texture2D = preload("res://assets/speech_bubble.png")
@export var thinking_texture: Texture2D = preload("res://assets/bubble_thinking.png")
@export var liar_texture: Texture2D = preload("res://assets/bubble_LIAR.png")
@export var seems_legit_texture: Texture2D = preload("res://assets/bubble_Legit.png")
## Height of the whole bubble picture, in meters. The picture inside uses the
## same pixel size, so the art keeps its proportions.
@export_range(0.05, 3.0, 0.01) var bubble_height: float = 0.5
## Gap between the top of the head and the tip of the bubble's tail, meters.
@export_range(-1.0, 1.0, 0.005) var gap_above_head: float = 0.02
## Where the picture sits inside the bubble, in bubble pixels from its center
## (+y = up). Default: the middle of the bubble's body, above the tail.
@export var content_offset_px: Vector2 = Vector2(0, 1)
## How far in front of the bubble the picture is drawn, in meters.
@export_range(0.0, 0.1, 0.001) var content_forward: float = 0.01
## Room for a custom picture (show_picture_over) inside the bubble's body,
## in bubble pixels.
@export var content_fit_px: Vector2 = Vector2(136, 92)

var _content: Sprite3D


func _ready() -> void:
	texture = bubble_texture
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content = Sprite3D.new()
	_content.name = "Content"
	_content.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_content.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_content.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_content)
	_apply_size()
	hide()


## Show the bubble with `state` above the visible top of `head`.
func show_over(head: Sprite3D, state: State) -> void:
	_apply_size()
	_content.texture = _texture_for(state)
	_content.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_place_over(head)


## Show the bubble with any picture inside (e.g. a bid raise), shrunk to fit
## inside content_fit_px (bubble pixels).
func show_picture_over(head: Sprite3D, picture: Texture2D) -> void:
	_apply_size()
	_content.texture = picture
	if picture != null:
		var fit := minf(content_fit_px.x / picture.get_width(), content_fit_px.y / picture.get_height())
		_content.pixel_size = pixel_size * minf(fit, 1.0)
	# Shrunk-down art looks better smoothed.
	_content.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_place_over(head)


## World height of the bubble's top edge.
func get_top_y() -> float:
	if bubble_texture == null:
		return global_position.y
	var used := _used_rect(bubble_texture)
	return global_position.y + (bubble_texture.get_height() / 2.0 - used.position.y) * pixel_size


func _place_over(head: Sprite3D) -> void:
	# Rest the tail's tip (the bubble's lowest visible pixel) just above the head.
	var below_center := 0.0
	if bubble_texture != null:
		var used := _used_rect(bubble_texture)
		below_center = (used.end.y - bubble_texture.get_height() / 2.0) * pixel_size
	global_position = Vector3(head.global_position.x,
			TurnMarker.visible_top(head) + gap_above_head + below_center,
			head.global_position.z)
	show()


func hide_bubble() -> void:
	hide()


func _apply_size() -> void:
	if bubble_texture == null or _content == null:
		return
	pixel_size = bubble_height / float(bubble_texture.get_height())
	_content.pixel_size = pixel_size
	_content.position = Vector3(content_offset_px.x * pixel_size,
			content_offset_px.y * pixel_size, content_forward)


func _texture_for(state: State) -> Texture2D:
	match state:
		State.LIAR:
			return liar_texture
		State.SEEMS_LEGIT:
			return seems_legit_texture
		_:
			return thinking_texture


static func _used_rect(tex: Texture2D) -> Rect2i:
	var image := tex.get_image()
	if image == null:
		return Rect2i(Vector2i.ZERO, Vector2i(tex.get_width(), tex.get_height()))
	if image.is_compressed():
		image.decompress()
	return image.get_used_rect()
