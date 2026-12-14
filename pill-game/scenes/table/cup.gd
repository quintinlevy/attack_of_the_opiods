@tool
class_name Cup
extends Sprite3D
## The cup in front of a seat's pills. It's an upright sprite standing on the
## table between the player's camera and the pill pile, so the pills behind it
## can't be seen. TableSeating creates one per seat and turns it to face the
## player's seat. It outlines itself when the player looks at it (Highlightable).
##
## The picture is assets/game_cup_sprite.png (pixel art, drawn crisp).

## The cup picture. Its bottom edge sits on the table.
@export var cup_texture: Texture2D = preload("res://assets/game_cup_sprite.png"):
	set(value):
		cup_texture = value
		_apply()
## Height of the cup in meters. The width follows the picture's shape.
@export_range(0.01, 2.0, 0.005) var cup_height: float = 0.3:
	set(value):
		cup_height = value
		_apply()
## How high the cup rises when lifted (to show the pills under it), in meters.
@export_range(0.0, 2.0, 0.01) var lift_height: float = 0.3
## How long lifting or lowering takes, in seconds.
@export_range(0.0, 3.0, 0.01) var lift_seconds: float = 0.35
## How long the cup takes to slide to another cup's spot when swapping.
@export_range(0.0, 5.0, 0.01) var slide_seconds: float = 0.8
## How high the cup hops on the way while sliding (0 = flat along the table).
@export_range(0.0, 1.0, 0.005) var slide_arc_height: float = 0.04
## 0 = the picture's own colors, 1 = shifted to white (placeholder look).
@export_range(0.0, 1.0, 0.01) var whiten: float = 0.0:
	set(value):
		whiten = value
		_apply()


func _ready() -> void:
	# Cut out the transparent parts cleanly, so nothing behind them is hidden.
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Pixel art: keep the pixels crisp.
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_apply()
	# The player can look at cups (outline when focused). Not in the editor,
	# where it would only add an outline material to the preview.
	if not Engine.is_editor_hint():
		var highlight := Highlightable.new()
		highlight.name = "Highlightable"
		add_child(highlight)


func _apply() -> void:
	if cup_texture == null:
		texture = null
		return
	texture = _whitened(cup_texture) if whiten > 0.0 else cup_texture
	var size := cup_texture.get_size()
	pixel_size = cup_height / maxf(1.0, size.y)
	centered = true
	# Lift by half the picture so its bottom edge rests on this node's origin.
	offset = Vector2(0.0, size.y / 2.0)


## A copy of the picture with its colors pushed toward white. Light and dark
## areas stay a little different so the shape still reads.
func _whitened(source: Texture2D) -> Texture2D:
	var image := source.get_image()
	if image == null:
		return source
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			var grey := 0.6 + 0.4 * c.get_luminance()
			image.set_pixel(x, y, c.lerp(Color(grey, grey, grey, c.a), whiten))
	return ImageTexture.create_from_image(image)


var _rest_y: float = NAN
var _lift_tween: Tween


## Raise the cup (true) or put it back down (false), smoothly. Returns the
## tween, so callers can wait for it: `await cup.set_lifted(false).finished`.
func set_lifted(lifted: bool) -> Tween:
	if is_nan(_rest_y):
		_rest_y = position.y
	if _lift_tween != null:
		_lift_tween.kill()
	_lift_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_lift_tween.tween_property(self, "position:y", _rest_y + (lift_height if lifted else 0.0), lift_seconds)
	return _lift_tween


## Drop a lifted cup: it falls back down (speeding up, like it's dropped),
## then rattles side to side on landing, settling over `shake_seconds`.
## `delay` waits before falling. Returns the tween to wait for.
func drop(fall_seconds: float, shake_seconds: float, shake_amount: float, delay: float = 0.0) -> Tween:
	if is_nan(_rest_y):
		_rest_y = position.y
	if _lift_tween != null:
		_lift_tween.kill()
	var rest := Vector3(position.x, _rest_y, position.z)
	var side := basis.x.normalized()
	_lift_tween = create_tween()
	if delay > 0.0:
		_lift_tween.tween_interval(delay)
	_lift_tween.tween_property(self, "position:y", _rest_y, fall_seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_lift_tween.tween_callback(Sfx.play.bind(self, &"cup_land"))
	if shake_seconds > 0.0 and shake_amount > 0.0:
		# Side to side, getting smaller, then back exactly to rest.
		_lift_tween.tween_method(func(t: float) -> void:
			position = rest + side * sin(t * TAU * 4.0) * shake_amount * (1.0 - t),
			0.0, 1.0, shake_seconds)
	_lift_tween.tween_callback(func() -> void: position = rest)
	return _lift_tween


var _slide_home: Vector3


## Slide smoothly to `target` (a world position, usually another cup's spot).
## Wait for the returned tween, then call snap_home() to jump back.
func slide_to(target: Vector3) -> Tween:
	_slide_home = global_position
	var start := global_position
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(t: float) -> void:
		global_position = start.lerp(target, t) + Vector3.UP * sin(t * PI) * slide_arc_height,
		0.0, 1.0, slide_seconds)
	return tween


## Jump straight back to where the last slide_to() started.
func snap_home() -> void:
	global_position = _slide_home
