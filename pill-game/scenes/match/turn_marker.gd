class_name TurnMarker
extends Node3D
## A red triangle pointing down that floats over a CPU's head while it's that
## CPU's turn, bobbing gently up and down. The triangle picture is drawn in
## code from the settings below. TableMatchView moves it with show_over().

@export var color: Color = Color(0.9, 0.08, 0.08)
## Size of the triangle in meters (width, height).
@export var marker_size: Vector2 = Vector2(0.16, 0.13)
## Gap between the top of the head and the triangle's point, in meters.
@export_range(0.0, 1.0, 0.005) var gap_above_head: float = 0.05
## How far the triangle bobs up and down, in meters.
@export_range(0.0, 0.5, 0.005) var bob_height: float = 0.03
## Bobs per second.
@export_range(0.0, 10.0, 0.05) var bob_speed: float = 1.2
## Resolution of the drawn triangle, in pixels across.
@export_range(8, 512) var texture_width: int = 96

var _sprite: Sprite3D
var _base := Vector3.ZERO
var _time: float = 0.0
## Cached opaque top row per texture (pixels from the top of the picture).
static var _top_rows: Dictionary = {}


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.name = "Triangle"
	_sprite.texture = _make_triangle()
	_sprite.pixel_size = marker_size.x / float(texture_width)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sprite)
	hide()


## Float over the top of `sprite`'s visible pixels (for a CPU, its head).
func show_over(sprite: Sprite3D) -> void:
	if sprite == null:
		hide_marker()
		return
	show_above(sprite.global_position, visible_top(sprite))


## Float over the point (x, z of `at`) with the triangle's tip just above `top`.
func show_above(at: Vector3, top: float) -> void:
	_base = Vector3(at.x, top + gap_above_head + marker_size.y / 2.0, at.z)
	_time = 0.0
	global_position = _base
	show()


func hide_marker() -> void:
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	global_position = _base + Vector3.UP * sin(_time * TAU * bob_speed) * bob_height


## World height of the top of `sprite`'s visible pixels (a centered sprite).
## Also used by SpeechBubble.
static func visible_top(sprite: Sprite3D) -> float:
	var top := sprite.global_position.y
	if sprite.texture != null:
		var height := float(sprite.texture.get_height())
		top += (height / 2.0 - _opaque_top_row(sprite.texture)) * sprite.pixel_size \
				* sprite.global_basis.get_scale().y
	return top


## The first row of the picture with any visible pixel (cached per picture).
static func _opaque_top_row(texture: Texture2D) -> float:
	if _top_rows.has(texture):
		return _top_rows[texture]
	var row := 0.0
	var image := texture.get_image()
	if image != null:
		if image.is_compressed():
			image.decompress()
		row = float(image.get_used_rect().position.y)
	_top_rows[texture] = row
	return row


## A filled triangle, point at the bottom, with soft (anti-aliased) edges.
func _make_triangle() -> Texture2D:
	var w := texture_width
	var h := maxi(2, int(round(w * marker_size.y / maxf(marker_size.x, 0.001))))
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var samples := 4
	for y in h:
		for x in w:
			var inside := 0
			for sy in samples:
				for sx in samples:
					var px := (x + (sx + 0.5) / samples) / w  # 0..1
					var py := (y + (sy + 0.5) / samples) / h  # 0 = top
					# Half-width shrinks from 0.5 at the top to 0 at the point.
					if absf(px - 0.5) <= 0.5 * (1.0 - py):
						inside += 1
			if inside > 0:
				image.set_pixel(x, y, Color(color.r, color.g, color.b, color.a * inside / float(samples * samples)))
	return ImageTexture.create_from_image(image)
