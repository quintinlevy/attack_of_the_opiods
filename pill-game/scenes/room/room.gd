@tool
class_name Room
extends Node3D
## A plain room around the play area: a big box seen from the inside
## (walls, floor and ceiling in one color) with a light near the ceiling.
## Everything is built from the exports below; no child nodes to edit.

@export_group("Room")
## Inside size of the room (width, height, depth), in meters.
@export var room_size: Vector3 = Vector3(12.0, 3.2, 12.0):
	set(value):
		room_size = value
		_queue_rebuild()
## World height of the floor. The table and CPUs stand above it.
@export_range(-5.0, 5.0, 0.01) var floor_height: float = -0.8:
	set(value):
		floor_height = value
		_queue_rebuild()
@export var wall_color: Color = Color(0.9, 0.9, 0.9):
	set(value):
		wall_color = value
		_queue_rebuild()
@export_range(0.0, 1.0, 0.01) var wall_roughness: float = 0.9:
	set(value):
		wall_roughness = value
		_queue_rebuild()

@export_group("Light")
@export var light_color: Color = Color(1.0, 0.98, 0.94):
	set(value):
		light_color = value
		_queue_rebuild()
@export_range(0.0, 16.0, 0.05) var light_energy: float = 0.8:
	set(value):
		light_energy = value
		_queue_rebuild()
## Distance of the light below the ceiling.
@export_range(0.0, 3.0, 0.01) var light_drop: float = 0.3:
	set(value):
		light_drop = value
		_queue_rebuild()
@export var light_shadows: bool = false:
	set(value):
		light_shadows = value
		_queue_rebuild()
## Show a small glowing panel on the ceiling where the light is.
@export var show_light_panel: bool = true:
	set(value):
		show_light_panel = value
		_queue_rebuild()
@export var light_panel_size: Vector2 = Vector2(0.8, 0.8):
	set(value):
		light_panel_size = value
		_queue_rebuild()

var _rebuild_queued := false


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_rebuild_queued = false
	for child in get_children():
		if child.has_meta("room_generated"):
			remove_child(child)
			child.queue_free()

	var center_y := floor_height + room_size.y / 2.0

	# The box, flipped so its faces point inward.
	var box := BoxMesh.new()
	box.size = room_size
	box.flip_faces = true
	var material := StandardMaterial3D.new()
	material.albedo_color = wall_color
	material.roughness = wall_roughness
	box.material = material
	var walls := MeshInstance3D.new()
	walls.name = "Walls"
	walls.mesh = box
	walls.position = Vector3(0.0, center_y, 0.0)
	_add_generated(walls)

	var ceiling_y := floor_height + room_size.y
	var light := OmniLight3D.new()
	light.name = "CeilingLight"
	light.light_color = light_color
	light.light_energy = light_energy
	light.shadow_enabled = light_shadows
	light.omni_range = room_size.length()  # Reaches every corner.
	light.omni_attenuation = 1.0
	light.position = Vector3(0.0, ceiling_y - light_drop, 0.0)
	_add_generated(light)

	if show_light_panel:
		var panel_mesh := PlaneMesh.new()
		panel_mesh.size = light_panel_size
		panel_mesh.flip_faces = true  # Face down, toward the room.
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = light_color
		panel_mesh.material = glow
		var panel := MeshInstance3D.new()
		panel.name = "LightPanel"
		panel.mesh = panel_mesh
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.position = Vector3(0.0, ceiling_y - 0.005, 0.0)
		_add_generated(panel)


func _add_generated(node: Node3D) -> void:
	node.set_meta("room_generated", true)
	add_child(node)


func _queue_rebuild() -> void:
	if _rebuild_queued or not is_inside_tree():
		return
	_rebuild_queued = true
	rebuild.call_deferred()
