class_name VacuumEffect
extends Node3D
## Kirby-style suction: while running, short soft streaks keep appearing
## around `target` (mostly on the table's side) and rush into it, speeding up
## and shrinking, each one stretched along its path like a gust of air.
## RoundEndSequence makes one per eat and calls start() / stop().
## Built from plain sprites and tweens, so it looks the same in every renderer.

var settings: EatAnimation

var _target: Vector3
var _toward_table: Vector3 = Vector3.FORWARD
var _running: bool = false
var _spawn_debt: float = 0.0
var _texture: Texture2D
var _alive: int = 0
var _streaks: Array[MeshInstance3D] = []


## Start sucking toward `target`. `toward_table` is the flat direction from
## the target to the table, so the specks come from the table's side.
func start(target: Vector3, toward_table: Vector3) -> void:
	_target = target
	_toward_table = toward_table.normalized() if toward_table.length_squared() > 0.0001 else Vector3.FORWARD
	_running = true
	_spawn_debt = 0.0


## Stop making new specks; the ones in the air finish their flight.
func stop() -> void:
	_running = false


## True while specks are still flying.
func is_busy() -> bool:
	return _running or _alive > 0


func _process(delta: float) -> void:
	_aim_streaks()
	if not _running or settings == null or settings.vacuum_rate <= 0.0:
		return
	_spawn_debt += delta * settings.vacuum_rate
	while _spawn_debt >= 1.0:
		_spawn_debt -= 1.0
		_spawn_one()


func _spawn_one() -> void:
	# A random direction, pulled toward the table's side of the target.
	var dir := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1))
	dir = (dir.normalized() + _toward_table * settings.vacuum_table_bias).normalized()
	var start := _target + dir * randf_range(settings.vacuum_radius_min, settings.vacuum_radius_max)

	var quad := QuadMesh.new()
	quad.size = Vector2(settings.vacuum_streak_length, settings.vacuum_streak_width)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.albedo_texture = _streak_texture()
	look.albedo_color = Color(settings.vacuum_color, 0.0)
	quad.material = look
	var streak := MeshInstance3D.new()
	streak.mesh = quad
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streak)
	streak.global_position = start
	_streaks.append(streak)
	_alive += 1
	_aim(streak)

	var life := settings.vacuum_speck_seconds * randf_range(0.8, 1.2)
	var tween := streak.create_tween().set_parallel(true)
	tween.tween_property(streak, "global_position", _target, life) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(look, "albedo_color:a", settings.vacuum_color.a, life * 0.3)
	tween.tween_property(streak, "scale", Vector3(1.0, 0.4, 1.0) * 0.4, life) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		_alive -= 1
		_streaks.erase(streak)
		streak.queue_free())


## Turn every streak so its length points at the target and its face at
## the camera.
func _aim_streaks() -> void:
	for streak in _streaks:
		if is_instance_valid(streak):
			_aim(streak)


func _aim(streak: MeshInstance3D) -> void:
	var camera := get_viewport().get_camera_3d()
	var along := _target - streak.global_position
	if along.length_squared() < 0.000001 or camera == null:
		return
	along = along.normalized()
	var to_camera := (camera.global_position - streak.global_position).normalized()
	var up := to_camera.cross(along)
	if up.length_squared() < 0.000001:
		return
	up = up.normalized()
	var facing := along.cross(up).normalized()
	var keep_scale := streak.scale
	streak.global_basis = Basis(along, up, facing)
	streak.scale = keep_scale


## A soft streak: bright in the middle, fading at the ends and edges. Made once.
func _streak_texture() -> Texture2D:
	if _texture == null:
		var w := 64
		var h := 16
		var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var u := absf((x + 0.5) / w * 2.0 - 1.0)
				var v := absf((y + 0.5) / h * 2.0 - 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - u * u) * (1.0 - v * v), 0.0, 1.0)))
		_texture = ImageTexture.create_from_image(image)
	return _texture
