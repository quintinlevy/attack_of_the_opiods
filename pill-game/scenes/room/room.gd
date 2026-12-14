@tool
class_name Room
extends Node3D
## A plain room around the play area: a big box seen from the inside
## (walls, floor and ceiling in one color, each can show a picture) with a light near the ceiling,
## dust drifting down through the air, and a ring of fog along the walls.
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
@export var wall_color: Color = Color(0.4, 0.4, 0.4):
	set(value):
		wall_color = value
		_queue_rebuild()
@export_range(0.0, 1.0, 0.01) var wall_roughness: float = 0.9:
	set(value):
		wall_roughness = value
		_queue_rebuild()

@export_group("Surface pictures")
## Each picture covers one whole surface of the room (stretched to fit).
## Leave one empty for the plain wall_color there.
## Floor (room_size x by z). The top of the picture is the far side of the
## room, behind the CPUs.
@export var floor_texture: Texture2D = preload("res://assets/room_textures/floor.png"):
	set(value):
		floor_texture = value
		_queue_rebuild()
## Ceiling (room_size x by z). Reads upright when you lean your head back
## from your seat: the top of the picture is above and behind you.
@export var ceiling_texture: Texture2D = preload("res://assets/room_textures/ceiling.png"):
	set(value):
		ceiling_texture = value
		_queue_rebuild()
## The wall in front of the player, behind the CPUs and the whiteboard.
@export var wall_forward_texture: Texture2D = preload("res://assets/room_textures/wall_forward.png"):
	set(value):
		wall_forward_texture = value
		_queue_rebuild()
## The wall on the player's left.
@export var wall_left_texture: Texture2D = preload("res://assets/room_textures/wall_other.png"):
	set(value):
		wall_left_texture = value
		_queue_rebuild()
## The wall on the player's right.
@export var wall_right_texture: Texture2D = preload("res://assets/room_textures/wall_other.png"):
	set(value):
		wall_right_texture = value
		_queue_rebuild()
## The wall behind the player.
@export var wall_back_texture: Texture2D = preload("res://assets/room_textures/wall_other.png"):
	set(value):
		wall_back_texture = value
		_queue_rebuild()
## Multiplies the floor picture's colors. White = the picture as drawn.
@export var floor_tint: Color = Color.WHITE:
	set(value):
		floor_tint = value
		_queue_rebuild()
## Multiplies the ceiling picture's colors.
@export var ceiling_tint: Color = Color.WHITE:
	set(value):
		ceiling_tint = value
		_queue_rebuild()
## Multiplies all four wall pictures' colors.
@export var walls_tint: Color = Color.WHITE:
	set(value):
		walls_tint = value
		_queue_rebuild()
## Crisp pixels (Nearest) instead of smoothed (Linear).
@export var surface_pixels_crisp: bool = true:
	set(value):
		surface_pixels_crisp = value
		_queue_rebuild()

@export_group("Sheriff Mode pictures")
## Used instead of the pictures above while Sheriff Mode is on
## (set_sheriff). Empty = keep the normal picture for that surface.
@export var sheriff_floor_texture: Texture2D = preload("res://assets/room_textures/sherriff_alts/floor_sherriff.png")
@export var sheriff_ceiling_texture: Texture2D = preload("res://assets/room_textures/sherriff_alts/ceiling_sherriff.png")
@export var sheriff_wall_forward_texture: Texture2D = preload("res://assets/room_textures/sherriff_alts/wall_front_sherriff.png")
@export var sheriff_wall_left_texture: Texture2D = preload("res://assets/room_textures/sherriff_alts/wall_other_sherriff.png")
@export var sheriff_wall_right_texture: Texture2D = preload("res://assets/room_textures/sherriff_alts/wall_other_sherriff.png")
@export var sheriff_wall_back_texture: Texture2D = preload("res://assets/room_textures/sherriff_alts/wall_other_sherriff.png")
## Preview Sheriff Mode in the editor (in game, TableMatchView sets it).
@export var sheriff_mode: bool = false:
	set(value):
		sheriff_mode = value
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

@export_group("Dust")
## Specks of dust drifting slowly down through the air around the table.
@export var dust_enabled: bool = false:
	set(value):
		dust_enabled = value
		_queue_rebuild()
## How many specks are in the air at once.
@export_range(0, 5000) var dust_amount: int = 700:
	set(value):
		dust_amount = value
		_queue_rebuild()
## Size of the box the dust fills (width, height, depth), centered over the
## room's middle and sitting on the floor.
@export var dust_area: Vector3 = Vector3(4.0, 2.6, 4.0):
	set(value):
		dust_area = value
		_queue_rebuild()
## Falling speed, in meters per second.
@export_range(0.0, 1.0, 0.005) var dust_fall_speed: float = 0.04:
	set(value):
		dust_fall_speed = value
		_queue_rebuild()
## Sideways wandering, in meters per second.
@export_range(0.0, 1.0, 0.005) var dust_drift: float = 0.03:
	set(value):
		dust_drift = value
		_queue_rebuild()
## Diameter of a speck, in meters.
@export_range(0.001, 0.1, 0.001) var dust_size: float = 0.02:
	set(value):
		dust_size = value
		_queue_rebuild()
@export var dust_color: Color = Color(0.85, 0.8, 0.7, 0.9):
	set(value):
		dust_color = value
		_queue_rebuild()

@export_group("Fog")
## Soft puffs of fog drifting in a ring around the edge of the room,
## between the table and the walls.
@export var fog_enabled: bool = false:
	set(value):
		fog_enabled = value
		_queue_rebuild()
## How many puffs are in the ring at once.
@export_range(0, 2000) var fog_amount: int = 450:
	set(value):
		fog_amount = value
		_queue_rebuild()
## Distance from the room's middle to the inner edge of the fog ring, in meters.
## Keep it past the CPUs so the fog never covers the table.
@export_range(0.0, 20.0, 0.05) var fog_inner_radius: float = 2.6:
	set(value):
		fog_inner_radius = value
		_queue_rebuild()
## Distance from the room's middle to the outer edge of the fog ring.
@export_range(0.0, 20.0, 0.05) var fog_outer_radius: float = 5.6:
	set(value):
		fog_outer_radius = value
		_queue_rebuild()
## How high the fog reaches above the floor, in meters.
@export_range(0.0, 10.0, 0.05) var fog_height: float = 2.6:
	set(value):
		fog_height = value
		_queue_rebuild()
## Width of one puff, in meters.
@export_range(0.1, 10.0, 0.05) var fog_puff_size: float = 3.0:
	set(value):
		fog_puff_size = value
		_queue_rebuild()
## Color of the fog. Alpha is how thick a single puff is.
@export var fog_color: Color = Color(0.55, 0.55, 0.57, 0.6):
	set(value):
		fog_color = value
		_queue_rebuild()
## How fast the puffs wander, in meters per second.
@export_range(0.0, 1.0, 0.005) var fog_drift: float = 0.06:
	set(value):
		fog_drift = value
		_queue_rebuild()
## Seconds a puff lives before fading out and another fades in.
@export_range(1.0, 120.0, 0.5) var fog_puff_seconds: float = 18.0:
	set(value):
		fog_puff_seconds = value
		_queue_rebuild()
## Fade puffs where they touch the floor or walls. Needs the Forward+ or
## Mobile renderer; in Compatibility it hides the fog entirely.
@export var fog_soft_edges: bool = false:
	set(value):
		fog_soft_edges = value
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
	_add_surfaces(center_y, ceiling_y)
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


	if dust_enabled and dust_amount > 0:
		_add_generated(_make_dust())

	if fog_enabled and fog_amount > 0:
		_add_generated(_make_fog())


## The surface pictures, each 2 mm in front of the box so it shows. Each
## basis is (picture right, picture up, facing into the room). The player
## sits at +z looking toward -z.
func _add_surfaces(center_y: float, ceiling_y: float) -> void:
	const INSET := 0.002
	var half := room_size / 2.0
	var wide := Vector2(room_size.x, room_size.y)  # Forward and back walls.
	var deep := Vector2(room_size.z, room_size.y)  # Left and right walls.
	var flat := Vector2(room_size.x, room_size.z)  # Floor and ceiling.
	var surfaces := [
		["Floor", _pick(floor_texture, sheriff_floor_texture), floor_tint, flat,
				Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP),
				Vector3(0.0, floor_height + INSET, 0.0)],
		["Ceiling", _pick(ceiling_texture, sheriff_ceiling_texture), ceiling_tint, flat,
				Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN),
				Vector3(0.0, ceiling_y - INSET, 0.0)],
		["WallForward", _pick(wall_forward_texture, sheriff_wall_forward_texture), walls_tint, wide,
				Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK),
				Vector3(0.0, center_y, -half.z + INSET)],
		["WallBack", _pick(wall_back_texture, sheriff_wall_back_texture), walls_tint, wide,
				Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD),
				Vector3(0.0, center_y, half.z - INSET)],
		["WallLeft", _pick(wall_left_texture, sheriff_wall_left_texture), walls_tint, deep,
				Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
				Vector3(-half.x + INSET, center_y, 0.0)],
		["WallRight", _pick(wall_right_texture, sheriff_wall_right_texture), walls_tint, deep,
				Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT),
				Vector3(half.x - INSET, center_y, 0.0)],
	]
	for s: Array in surfaces:
		if s[1] != null:
			_add_generated(_make_surface(s[0], s[1], s[2], s[3], Transform3D(s[4], s[5])))


## Turn Sheriff Mode on or off: the room is rebuilt with the matching pictures.
func set_sheriff(on: bool) -> void:
	if sheriff_mode != on:
		sheriff_mode = on
		rebuild()


func _pick(normal: Texture2D, sheriff: Texture2D) -> Texture2D:
	return sheriff if sheriff_mode and sheriff != null else normal


## A flat picture, size x by y meters, placed by `place` (its front faces
## the place's +z).
func _make_surface(surface_name: String, texture: Texture2D, tint: Color, size: Vector2, place: Transform3D) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var look := StandardMaterial3D.new()
	look.albedo_texture = texture
	look.albedo_color = tint
	look.roughness = wall_roughness
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if surface_pixels_crisp else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = look
	var surface := MeshInstance3D.new()
	surface.name = surface_name
	surface.mesh = quad
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.transform = place
	return surface


func _make_dust() -> GPUParticles3D:
	var lifetime := dust_area.y / maxf(dust_fall_speed, 0.001)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = dust_area / 2.0
	process.direction = Vector3.DOWN
	process.spread = 25.0
	process.gravity = Vector3.ZERO
	process.initial_velocity_min = dust_fall_speed * 0.6
	process.initial_velocity_max = dust_fall_speed * 1.4
	process.turbulence_enabled = dust_drift > 0.0
	process.turbulence_noise_strength = 1.0
	process.turbulence_noise_scale = 4.0
	process.turbulence_influence_min = dust_drift
	process.turbulence_influence_max = dust_drift * 2.0
	process.scale_min = 0.5
	process.scale_max = 1.2
	# Fade in and out so specks don't pop.
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.1, Color.WHITE)
	fade.add_point(0.9, Color.WHITE)
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * dust_size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = dust_color
	look.albedo_texture = _soft_dot()
	quad.material = look

	var dust := GPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = dust_amount
	dust.lifetime = lifetime
	dust.preprocess = lifetime  # The air is already full of dust at the start.
	dust.process_material = process
	dust.draw_pass_1 = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.visibility_aabb = AABB(-dust_area, dust_area * 2.0)
	dust.position = Vector3(0.0, floor_height + dust_area.y / 2.0, 0.0)
	return dust


func _make_fog() -> GPUParticles3D:
	var outer := maxf(fog_outer_radius, fog_inner_radius)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = outer
	process.emission_ring_inner_radius = fog_inner_radius
	process.emission_ring_height = fog_height
	process.direction = Vector3(1, 0, 0)
	process.spread = 180.0
	process.flatness = 1.0  # Drift sideways only.
	process.gravity = Vector3.ZERO
	process.initial_velocity_min = fog_drift * 0.3
	process.initial_velocity_max = fog_drift
	process.angle_min = 0.0
	process.angle_max = 360.0
	process.angular_velocity_min = -4.0
	process.angular_velocity_max = 4.0
	process.scale_min = 0.7
	process.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color.WHITE)
	fade.add_point(0.7, Color.WHITE)
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * fog_puff_size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.vertex_color_use_as_albedo = true
	look.albedo_color = fog_color
	look.albedo_texture = _soft_dot(64, 2.2)
	# Optionally fade where a puff meets the floor or a wall, so no hard lines show.
	look.proximity_fade_enabled = fog_soft_edges
	look.proximity_fade_distance = 0.6
	look.disable_receive_shadows = true
	quad.material = look

	var fog := GPUParticles3D.new()
	fog.name = "Fog"
	fog.amount = fog_amount
	fog.lifetime = fog_puff_seconds
	fog.preprocess = fog_puff_seconds
	fog.randomness = 0.5
	fog.process_material = process
	fog.draw_pass_1 = quad
	fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach := outer + fog_puff_size
	fog.visibility_aabb = AABB(Vector3(-reach, -fog_height, -reach), Vector3(reach * 2.0, fog_height * 2.0 + fog_puff_size, reach * 2.0))
	fog.position = Vector3(0.0, floor_height + fog_height / 2.0, 0.0)
	return fog


## A small round dot with soft edges.
func _soft_dot(size: int = 32, falloff: float = 1.5) -> Texture2D:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - size / 2.0, y + 0.5 - size / 2.0).length() / (size / 2.0)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** falloff))
	return ImageTexture.create_from_image(image)


func _add_generated(node: Node3D) -> void:
	node.set_meta("room_generated", true)
	add_child(node)


func _queue_rebuild() -> void:
	if _rebuild_queued or not is_inside_tree():
		return
	_rebuild_queued = true
	rebuild.call_deferred()
