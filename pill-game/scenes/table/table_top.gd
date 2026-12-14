@tool
class_name TableTop
extends MeshInstance3D
## A flat picture laid across the top of the table. Put it as a child of the
## table's MeshInstance3D (a CylinderMesh); it reads the cylinder's top radius
## and height so it always sits exactly on the top face. The picture is fixed
## (not changed by Sheriff Mode).

## Picture for the tabletop.
@export var texture: Texture2D = preload("res://assets/room_textures/ceiling.png"):
	set(value):
		texture = value
		_rebuild()
## How many times the picture repeats across the table's width (1 = the
## whole picture spans the table once).
@export var repeat: float = 1.0:
	set(value):
		repeat = value
		_rebuild()
## Turns the picture on the table, in degrees.
@export_range(-180.0, 180.0) var rotation_degrees_on_table: float = 0.0:
	set(value):
		rotation_degrees_on_table = value
		_rebuild()
## Color multiplied over the picture (white = unchanged).
@export var tint: Color = Color.WHITE:
	set(value):
		tint = value
		_rebuild()
@export_range(0.0, 1.0) var roughness: float = 1.0:
	set(value):
		roughness = value
		_rebuild()
## Sharp pixels (Nearest) instead of smoothed ones.
@export var pixels_crisp: bool = true:
	set(value):
		pixels_crisp = value
		_rebuild()
## How far above the cylinder's top the picture floats, in meters, so the two
## don't flicker against each other.
@export var lift: float = 0.0005:
	set(value):
		lift = value
		_rebuild()
## Number of edge pieces in the circle (more = rounder).
@export_range(8, 256) var segments: int = 96:
	set(value):
		segments = value
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var table := get_parent() as MeshInstance3D
	var cylinder := table.mesh as CylinderMesh if table != null else null
	if cylinder == null:
		push_warning("TableTop: the parent should be a MeshInstance3D with a CylinderMesh.")
		return
	var radius := cylinder.top_radius
	position = Vector3(0.0, cylinder.height / 2.0 + lift, 0.0)

	var turn := deg_to_rad(rotation_degrees_on_table)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var steps := maxi(segments, 8)
	for i in steps:
		var a0 := TAU * float(i) / steps
		var a1 := TAU * float(i + 1) / steps
		# Clockwise seen from above (Godot front faces), so the face points up.
		for point in [Vector2.ZERO, Vector2(cos(a0), sin(a0)) * radius, Vector2(cos(a1), sin(a1)) * radius]:
			verts.append(Vector3(point.x, 0.0, point.y))
			normals.append(Vector3.UP)
			var flat: Vector2 = point.rotated(turn) / (2.0 * radius)
			uvs.append((flat * repeat) + Vector2(0.5, 0.5))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var disc := ArrayMesh.new()
	disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var look := StandardMaterial3D.new()
	look.albedo_texture = texture
	look.albedo_color = tint
	look.roughness = roughness
	look.uv1_scale = Vector3.ONE
	look.texture_repeat = true
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if pixels_crisp else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	disc.surface_set_material(0, look)
	mesh = disc
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
