class_name Highlightable
extends Node
## Makes its parent Sprite3D something the player can look at: when the
## camera's LookPicker picks it, a white outline is drawn around the sprite.
##
## Add it as a child of any Sprite3D (CPU characters have one in cpu.tscn, and
## every Cup makes its own). Other systems can later ask the LookPicker what's
## focused and read `target` to know what it is.

## Emitted when the player starts or stops looking at this.
signal highlight_changed(highlighted: bool)

const GROUP := &"highlightable"
const OUTLINE_SHADER := preload("res://scenes/highlight/sprite_outline.gdshader")
## Used instead for sprites set to Nearest filtering (pixel art), so they stay crisp.
const OUTLINE_SHADER_NEAREST := preload("res://scenes/highlight/sprite_outline_nearest.gdshader")

## Turn off to make this impossible to look at (e.g. while hidden).
@export var enabled: bool = true
@export var outline_color: Color = Color(1.0, 0.969, 0.671)  # #FFF7AB, pale yellow
## Outline thickness in pixels of the sprite's picture.
@export_range(0.0, 32.0, 0.5) var outline_width_px: float = 4.0
## How easy this is to aim at: 1 = the sprite's real size, more = easier.
@export_range(0.1, 3.0, 0.05) var aim_size_scale: float = 1.0

## The sprite this belongs to (the parent).
var target: Sprite3D
## The seat this belongs to (found automatically), so a CPU's cup and the
## CPU itself count as the same thing. Null if it isn't part of a seat.
var seat: Seat
var highlighted: bool = false

var _material: ShaderMaterial
var _last_texture: Texture2D
var _last_size: Vector2


func _ready() -> void:
	target = get_parent() as Sprite3D
	if target == null:
		push_warning("Highlightable must be a child of a Sprite3D.")
		return
	add_to_group(GROUP)
	var node := get_parent()
	while node != null and not node is Seat:
		node = node.get_parent()
	seat = node as Seat
	_material = ShaderMaterial.new()
	var nearest := target.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST \
			or target.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_material.shader = OUTLINE_SHADER_NEAREST if nearest else OUTLINE_SHADER
	target.material_override = _material
	_sync()


func _process(_delta: float) -> void:
	# The sprite's picture or size may change (a Cup rebuilds its texture).
	if target != null and (target.texture != _last_texture or _sprite_size() != _last_size):
		_sync()


func set_highlighted(value: bool) -> void:
	if value == highlighted or _material == null:
		return
	highlighted = value
	_material.set_shader_parameter("outline_on", value)
	highlight_changed.emit(value)


## Center of the sprite in world space (what the camera aims at).
func get_aim_point() -> Vector3:
	return target.global_transform * target.get_aabb().get_center()


## The sprite's outline on screen, as seen by `camera` (for placing UI next to it).
func get_screen_rect(camera: Camera3D) -> Rect2:
	var box := target.get_aabb()
	var rect := Rect2()
	for i in 8:
		var point := camera.unproject_position(target.global_transform * box.get_endpoint(i))
		rect = Rect2(point, Vector2.ZERO) if i == 0 else rect.expand(point)
	return rect


## Rough radius used for aiming, in meters.
func get_aim_radius() -> float:
	var size := _sprite_size() * target.global_basis.get_scale().x
	return 0.5 * minf(size.x, size.y) * aim_size_scale


## How far (in degrees) the view ray from `eye` along `forward` misses this
## sprite's rectangle: 0 when the ray hits it anywhere, edges and corners
## included. Works for any shape of rectangle (wide signs, tall characters).
func get_aim_miss_degrees(eye: Vector3, forward: Vector3) -> float:
	var box := target.get_aabb()
	var center := box.get_center()
	var half := Vector2(box.size.x, box.size.y) / 2.0 * aim_size_scale
	# Work in the sprite's own space, where its picture lies flat at z = center.z.
	var to_local := target.global_transform.affine_inverse()
	var local_eye := to_local * eye
	var local_dir := (to_local.basis * forward).normalized()
	var nearest_local := center
	if absf(local_dir.z) > 0.0001:
		var t := (center.z - local_eye.z) / local_dir.z
		if t > 0.0:
			var hit := local_eye + local_dir * t
			# The closest point of the rectangle to where the ray crosses its plane.
			nearest_local = Vector3(
					clampf(hit.x, center.x - half.x, center.x + half.x),
					clampf(hit.y, center.y - half.y, center.y + half.y),
					center.z)
	var nearest := target.global_transform * nearest_local
	return rad_to_deg(forward.angle_to(nearest - eye))


func can_be_picked() -> bool:
	return enabled and target != null and target.is_visible_in_tree() and target.texture != null


func _sprite_size() -> Vector2:
	if target.texture == null:
		return Vector2.ONE
	return target.texture.get_size() * target.pixel_size


func _sync() -> void:
	_last_texture = target.texture
	_last_size = _sprite_size()
	var texel_meters := target.pixel_size
	_material.set_shader_parameter("sprite_texture", target.texture)
	_material.set_shader_parameter("quad_size", _last_size)
	_material.set_shader_parameter("pad", outline_width_px * texel_meters)
	_material.set_shader_parameter("outline_texels", outline_width_px)
	_material.set_shader_parameter("outline_color", outline_color)
	_material.set_shader_parameter("outline_on", highlighted)
