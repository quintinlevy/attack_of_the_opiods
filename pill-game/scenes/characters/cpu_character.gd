class_name CpuCharacter
extends FaceCameraSprite
## A CPU at the table: this sprite is the body (the same for every CPU) and
## the child "Head" sprite sits on top of it, a little in front so the camera
## always sees the head over the body. Both pictures are 256x256 and line up
## when drawn at the same spot.
##
## TableSeating gives each CPU a random head from `head_textures` when a game
## starts (randomize_heads), with no repeats while there are enough heads.
##
## The body grows with the CPU's score (set_body_stage, pictures and score
## thresholds in `body_look`): a body picture with a belt picture on top,
## the belt shaking at the bigger stages, and one "burst" picture on a win.

## Every head a CPU can get.
@export var head_textures: Array[Texture2D] = []
## How far in front of the body the head is drawn, in meters.
@export_range(0.0, 0.1, 0.001) var head_forward_offset: float = 0.01

## Body pictures and score thresholds for the growing body.
@export var body_look: CpuBodyLook = preload("res://data/cpu_body_look.tres")

@export_group("Idle jitter")
## The head shakes with a small, soft, random jitter so the CPUs feel alive
## (nervous). Every CPU has its own random number generator, seeded
## differently, so no two heads move together.
@export var idle_jitter_enabled: bool = true
## How far the head can be pushed from its rest spot, in meters (x and y).
@export_range(0.0, 0.1, 0.001) var idle_jitter_distance: float = 0.01
## How far the head can tilt, in degrees.
@export_range(0.0, 20.0, 0.1) var idle_jitter_tilt_degrees: float = 1.5
## Shortest and longest time before the head picks a new random spot, in
## seconds. Each wait is picked at random between the two.
@export_range(0.01, 2.0, 0.01) var idle_jitter_min_seconds: float = 0.2
@export_range(0.01, 2.0, 0.01) var idle_jitter_max_seconds: float = 0.5
## How quickly the head moves toward each new spot. Lower = softer.
@export_range(0.1, 60.0, 0.1) var idle_jitter_smoothing: float = 6.0

@export_group("Eating")
## Head shown while this CPU eats the pills after winning a round.
@export var eat_head_texture: Texture2D = preload("res://assets/CPU/CPU_head_eat_sprite.png")
## Middle of the open mouth in the eat head picture, in its pixels. The pills
## fly through this point.
@export var eat_mouth_px: Vector2 = Vector2(128, 90)

## Head every CPU wears in Sheriff Mode (see set_sheriff).
@export var sheriff_head_texture: Texture2D = preload("res://assets/CPU/CPU_head_sherriff_sprite.png")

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
var _head_rest: Vector3
var _belt: Sprite3D
var _body_stage: CpuBodyLook.Stage = CpuBodyLook.Stage.DEFAULT
var _belt_wait: float = 0.0
## This CPU's own head (from head_textures), whatever is shown right now.
var _base_head: Texture2D
var _eating := false
var _sheriff := false
var _rng := RandomNumberGenerator.new()
var _jitter_wait: float = 0.0
var _jitter_offset := Vector3.ZERO
var _jitter_tilt: float = 0.0


func _ready() -> void:
	head.position = Vector3(0.0, 0.0, head_forward_offset)
	_head_rest = head.position
	_belt = Sprite3D.new()
	_belt.name = "Belt"
	_belt.pixel_size = pixel_size
	_belt.alpha_cut = alpha_cut
	_belt.texture_filter = texture_filter
	_belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_belt)
	set_body_stage(CpuBodyLook.Stage.DEFAULT)
	_point = _make_hand("PointHand", point_texture)
	_fist = _make_hand("Fist", fist_texture)
	_rng.randomize()
	_jitter_wait = _rng.randf_range(0.0, idle_jitter_max_seconds)


func _process(delta: float) -> void:
	super(delta)
	_shake_belt(delta)
	if not idle_jitter_enabled:
		head.position = _head_rest
		head.rotation.z = 0.0
		return
	_jitter_wait -= delta
	if _jitter_wait <= 0.0:
		_jitter_wait = _rng.randf_range(idle_jitter_min_seconds, maxf(idle_jitter_min_seconds, idle_jitter_max_seconds))
		_jitter_offset = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), 0.0) * idle_jitter_distance
		_jitter_tilt = deg_to_rad(_rng.randf_range(-1.0, 1.0) * idle_jitter_tilt_degrees)
	var weight := 1.0 - exp(-idle_jitter_smoothing * delta)
	head.position = head.position.lerp(_head_rest + _jitter_offset, weight)
	head.rotation.z = lerpf(head.rotation.z, _jitter_tilt, weight)


## Show the body for this stage (and its belt, if it has one).
func set_body_stage(stage: CpuBodyLook.Stage) -> void:
	var bursting := stage == CpuBodyLook.Stage.BURST and _body_stage != CpuBodyLook.Stage.BURST
	_body_stage = stage
	if bursting and is_inside_tree():
		Sfx.play(self, &"burst")
		_burst_cloth()
	if body_look == null:
		return
	var body := body_look.body_for(stage)
	if body != null:
		texture = body
	if _belt != null:
		_belt.texture = body_look.belt_for(stage)
		_belt.visible = _belt.texture != null
		_belt.position = Vector3(0.0, 0.0, body_look.belt_forward_offset)


## White cloth scraps fly off the body (CpuBodyLook "Burst cloth").
func _burst_cloth() -> void:
	if body_look == null or not body_look.burst_cloth_enabled or body_look.burst_cloth_count <= 0:
		return
	var burst := ClothBurst.new()
	burst.name = "ClothBurst"
	# Not a child of the CPU, so the scraps fly freely and outlive body changes.
	var holder := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	holder.add_child(burst)
	var camera := get_viewport().get_camera_3d()
	var origin := global_transform * body_look.burst_cloth_origin
	burst.start(body_look, origin, camera.global_position if camera != null else origin + Vector3.BACK)


func get_body_stage() -> CpuBodyLook.Stage:
	return _body_stage


## The belt sits still at DEFAULT, jitters lightly at LARGER and hard (but
## only a little way) at LARGEST.
func _shake_belt(delta: float) -> void:
	if _belt == null or body_look == null or not _belt.visible:
		return
	var amount := 0.0
	var step := 0.1
	match _body_stage:
		CpuBodyLook.Stage.LARGER:
			amount = body_look.larger_shake_amount
			step = body_look.larger_shake_step_seconds
		CpuBodyLook.Stage.LARGEST:
			amount = body_look.largest_shake_amount
			step = body_look.largest_shake_step_seconds
	var rest := Vector3(0.0, 0.0, body_look.belt_forward_offset)
	if amount <= 0.0:
		_belt.position = rest
		return
	_belt_wait -= delta
	if _belt_wait <= 0.0:
		_belt_wait = step
		_belt.position = rest + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * amount


## Switch to the eat head (true) or back to this CPU's own head (false).
func set_eating(on: bool) -> void:
	_eating = on
	_refresh_head()


func is_eating() -> bool:
	return _eating


## Sheriff Mode: every CPU wears sheriff_head_texture instead of its own head
## (the eat head still shows while eating). Off = back to its own head.
func set_sheriff(on: bool) -> void:
	_sheriff = on
	_refresh_head()


func is_sheriff() -> bool:
	return _sheriff


## Show the right head: eating > sheriff > this CPU's own head.
func _refresh_head() -> void:
	if head == null:
		head = $Head
	if _base_head == null:
		_base_head = head.texture
	if _eating and eat_head_texture != null:
		head.texture = eat_head_texture
	elif _sheriff and sheriff_head_texture != null:
		head.texture = sheriff_head_texture
	else:
		head.texture = _base_head


## World position of the eat head's mouth (eat_mouth_px), where the pills go in.
func get_mouth_position() -> Vector3:
	var size := Vector2(256, 256)
	if head.texture != null:
		size = head.texture.get_size()
	var local := Vector3((eat_mouth_px.x - size.x / 2.0) * head.pixel_size,
			(size.y / 2.0 - eat_mouth_px.y) * head.pixel_size, 0.0)
	return head.global_transform * local


## Show or hide the hand on the chin.
func show_thinking(on: bool) -> void:
	if _point == null:
		return
	_point.position = _head_rest + point_offset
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
	_fist_tween.tween_callback(Sfx.play.bind(self, &"fist_thump"))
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


## Make this the CPU's own head (shown unless eating or in Sheriff Mode).
func set_head(texture: Texture2D) -> void:
	_base_head = texture
	_refresh_head()


## Pick a random head from head_textures.
func randomize_head() -> void:
	if not head_textures.is_empty():
		set_head(head_textures[randi() % head_textures.size()])
