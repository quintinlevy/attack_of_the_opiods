class_name ClothBurst
extends Node3D
## A one-off burst of white cloth scraps flying off a CPU's body when it
## bursts. Plain quads moved by script (works in every renderer): each is
## launched outward, slowed by drag, pulled down by gravity, tumbles and
## flaps, then shrinks away. Frees itself when done. All numbers come from
## the CpuBodyLook resource ("Burst cloth" group).

var _look: CpuBodyLook
var _pieces: Array[Dictionary] = []


## Start the burst at `origin` (world), throwing scraps away from the body
## and toward `toward` (usually the camera, so they fly at the player a bit).
func start(look: CpuBodyLook, origin: Vector3, toward: Vector3) -> void:
	_look = look
	global_position = origin
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = _scrap_picture(look)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if look.burst_cloth_color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var facing := (toward - origin)
	facing.y = 0.0
	facing = facing.normalized() if facing.length() > 0.001 else Vector3.BACK
	for i in look.burst_cloth_count:
		var quad := QuadMesh.new()
		quad.size = Vector2(
				randf_range(look.burst_cloth_size_min.x, look.burst_cloth_size_max.x),
				randf_range(look.burst_cloth_size_min.y, look.burst_cloth_size_max.y))
		quad.material = material
		var piece := MeshInstance3D.new()
		piece.mesh = quad
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		var start_offset := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.3, 0.3)) * look.burst_cloth_spread
		piece.position = start_offset
		# Outward in all directions, leaning toward the camera and up.
		# Mostly out to the sides and up (across the screen), some toward the
		# camera, none backward into the body.
		var side := facing.cross(Vector3.UP).normalized()
		var spread := Vector2(randf_range(-1, 1), randf_range(-0.5, 1)).normalized()
		var direction := (side * spread.x + Vector3.UP * spread.y + facing * randf_range(0.1, 0.7)).normalized()
		var speed := randf_range(look.burst_cloth_speed_min, look.burst_cloth_speed_max)
		_pieces.append({
			"node": piece,
			"velocity": direction * speed + Vector3.UP * look.burst_cloth_lift,
			"angle": randf() * TAU,
			"spin": randf_range(-1, 1) * look.burst_cloth_spin * TAU,
			"life": randf_range(look.burst_cloth_life_min, look.burst_cloth_life_max),
			"age": 0.0,
			"flap": randf() * TAU,
		})


## A flat scrap: cloth color with an edge line (drawn in code, no art).
func _scrap_picture(look: CpuBodyLook) -> Texture2D:
	const W := 20
	const H := 20
	var image := Image.create(W, H, false, Image.FORMAT_RGBA8)
	image.fill(look.burst_cloth_color)
	var edge := int(round(look.burst_cloth_edge * H))
	if look.burst_cloth_edge_color.a > 0.0 and edge > 0:
		for y in H:
			for x in W:
				if x < edge or y < edge or x >= W - edge or y >= H - edge:
					image.set_pixel(x, y, look.burst_cloth_edge_color)
	return ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	if _look == null:
		return
	var alive := 0
	var camera := get_viewport().get_camera_3d()
	for piece in _pieces:
		var node: MeshInstance3D = piece.node
		piece.age += delta
		if piece.age >= piece.life:
			node.visible = false
			continue
		alive += 1
		var velocity: Vector3 = piece.velocity
		velocity *= exp(-_look.burst_cloth_drag * delta)
		velocity += Vector3.DOWN * _look.burst_cloth_gravity * delta
		piece.velocity = velocity
		node.position += velocity * delta
		# Face the camera (so scraps never go edge-on and vanish), spinning
		# in the screen plane and flapping (tilting back and forth).
		piece.angle += piece.spin * delta
		piece.flap += _look.burst_cloth_flap_speed * delta
		var facing := Basis.IDENTITY
		if camera != null:
			var to_camera: Vector3 = camera.global_position - node.global_position
			if to_camera.length() > 0.001:
				facing = Basis.looking_at(-to_camera.normalized(), Vector3.UP)
		var tilt := sin(piece.flap) * deg_to_rad(55.0)
		var left: float = 1.0 - piece.age / piece.life
		var fade := clampf(left / 0.3, 0.0, 1.0)
		node.basis = (facing * Basis(Vector3.BACK, piece.angle) * Basis(Vector3.RIGHT, tilt)).scaled(Vector3(fade, fade, 1.0))
	if alive == 0:
		queue_free()
