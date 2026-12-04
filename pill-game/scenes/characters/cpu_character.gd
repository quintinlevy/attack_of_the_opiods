class_name CpuCharacter
extends FaceCameraSprite
## A CPU at the table: this sprite is the body (the same for every CPU) and
## the child "Head" sprite sits on top of it, a little in front so the camera
## always sees the head over the body. Both pictures are 256x256 and line up
## when drawn at the same spot.
##
## TableSeating gives each CPU a random head from `head_textures` when a game
## starts (randomize_heads), with no repeats while there are enough heads.

## Every head a CPU can get.
@export var head_textures: Array[Texture2D] = []
## How far in front of the body the head is drawn, in meters.
@export_range(0.0, 0.1, 0.001) var head_forward_offset: float = 0.01

@export_group("Thinking hand")
## Shown in front of the face while the CPU decides whether to believe a bid,
## like a hand on the chin.
@export var point_texture: Texture2D = preload("res://assets/point_sprite.png")
## Where the hand sits, from the head's center in meters (+x = the CPU's
## right as you see it, +y = up, +z = toward you).
@export var point_offset: Vector3 = Vector3(0.17, 0.02, 0.03)

@export_group("Fist slam")
## Shown when this CPU calls "LIAR!": it shakes over the table, then slams down.
@export var fist_texture: Texture2D = preload("res://assets/fist_sprite.png")
## How high above the table the fist starts, in meters (to its bottom edge).
@export_range(0.0, 2.0, 0.01) var fist_raise_height: float = 0.3
@export_range(0.0, 5.0, 0.05) var fist_shake_seconds: float = 1.0
## How far the fist jitters while shaking, in meters.
@export_range(0.0, 0.2, 0.002) var fist_shake_amount: float = 0.012
## How long the fall onto the table takes, in seconds.
@export_range(0.01, 2.0, 0.01) var fist_drop_seconds: float = 0.12
## Small rebound after hitting the table, in meters.
@export_range(0.0, 0.2, 0.002) var fist_bounce_height: float = 0.02

@export_group("Hands")
## Pixel size for both hand pictures (the body and head use 0.0075).
@export_range(0.0005, 0.05, 0.0005) var hand_pixel_size: float = 0.0055

@onready var head: Sprite3D = $Head

var _point: Sprite3D
var _fist: Sprite3D
var _fist_tween: Tween


func _ready() -> void:
	head.position = Vector3(0.0, 0.0, head_forward_offset)
	_point = _make_hand("PointHand", point_texture)
	_fist = _make_hand("Fist", fist_texture)


## Show or hide the hand on the chin.
func show_thinking(on: bool) -> void:
	if _point == null:
		return
	_point.position = head.position + point_offset
	_point.visible = on


## Show the fist above `table_point` (a spot on the table's top surface),
## shake it for fist_shake_seconds, then slam it down onto the table.
## It stays there until hide_fist(). `mirrored` flips the picture left-right.
func slam_fist(table_point: Vector3, mirrored: bool = false) -> void:
	if _fist == null:
		return
	_fist.flip_h = mirrored
	if _fist_tween != null:
		_fist_tween.kill()
	# Rest the fist's lowest visible pixel on the table.
	var landed := table_point + Vector3.UP * _bottom_to_center(_fist)
	var raised := landed + Vector3.UP * fist_raise_height
	_fist.global_position = raised
	_fist.visible = true
	_fist_tween = create_tween()
	var shakes := maxi(1, int(fist_shake_seconds / 0.04))
	for i in shakes:
		var jitter := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * fist_shake_amount
		_fist_tween.tween_property(_fist, "global_position", raised + jitter, fist_shake_seconds / shakes)
	_fist_tween.tween_property(_fist, "global_position", landed, fist_drop_seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if fist_bounce_height > 0.0:
		_fist_tween.tween_property(_fist, "global_position", landed + Vector3.UP * fist_bounce_height, 0.06) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fist_tween.tween_property(_fist, "global_position", landed, 0.06) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func hide_fist() -> void:
	if _fist_tween != null:
		_fist_tween.kill()
	if _fist != null:
		_fist.visible = false


func _make_hand(hand_name: String, texture: Texture2D) -> Sprite3D:
	var hand := Sprite3D.new()
	hand.name = hand_name
	hand.texture = texture
	hand.pixel_size = hand_pixel_size
	hand.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hand.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.visible = false
	add_child(hand)
	return hand


## Distance from a centered sprite's center down to its lowest visible pixel.
func _bottom_to_center(sprite: Sprite3D) -> float:
	if sprite.texture == null:
		return 0.0
	var image := sprite.texture.get_image()
	var bottom := float(sprite.texture.get_height())
	if image != null:
		if image.is_compressed():
			image.decompress()
		bottom = float(image.get_used_rect().end.y)
	return (bottom - sprite.texture.get_height() / 2.0) * sprite.pixel_size


## Show this head.
func set_head(texture: Texture2D) -> void:
	if head == null:
		head = $Head
	head.texture = texture


## Pick a random head from head_textures.
func randomize_head() -> void:
	if not head_textures.is_empty():
		set_head(head_textures[randi() % head_textures.size()])
