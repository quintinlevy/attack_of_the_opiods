class_name SeatedCamera
extends Camera3D
## First-person camera for a seated player. You can't move, only look around:
## turn left/right (yaw) and look up/down (pitch), within limits.
##
## Input comes from the Input Map actions look_left / look_right / look_up /
## look_down (left stick on the controller), never from raw buttons.
##
## "Straight ahead" is however the camera is placed and rotated in the editor.
## The yaw limits are measured from there, so if the seat moves or turns, the
## limits move with it.

@export_group("Look speed")
## Degrees per second when the stick is pushed all the way left/right.
@export_range(0.0, 720.0) var yaw_speed_degrees: float = 120.0
## Degrees per second when the stick is pushed all the way up/down.
@export_range(0.0, 720.0) var pitch_speed_degrees: float = 90.0
## Push up to look down, like a flight stick.
@export var invert_y: bool = false
## How far the stick must move before the camera reacts (0 = any movement).
@export_range(0.0, 0.9) var deadzone: float = 0.15

@export_group("Limits")
## How far you can turn left or right from straight ahead, in degrees.
@export_range(0.0, 180.0) var max_yaw_degrees: float = 60.0
## How far you can look up, in degrees.
@export_range(0.0, 89.0) var max_pitch_up_degrees: float = 35.0
## How far you can look down (e.g. at your own pills), in degrees.
@export_range(0.0, 89.0) var max_pitch_down_degrees: float = 40.0

@export_group("Start")
## Where you're looking when the scene starts. Negative pitch = looking down.
@export var start_yaw_degrees: float = 0.0
@export var start_pitch_degrees: float = -20.0

@export_group("Edge resistance")
## Resistance felt while turning AWAY from center, growing toward the limits.
## 0 = none (full speed everywhere). 0.85 = only 15% speed right at the limit.
## Turning back toward center never has resistance.
@export_range(0.0, 1.0) var edge_resistance: float = 0.85
## How the resistance builds up. 1 = evenly from the center out;
## 2 or more = barely noticeable near center, ramping up close to the limits.
@export_range(0.5, 5.0) var resistance_curve: float = 3.0

@export_group("Focus")
## Field of view while zoomed in on something (see focus_on), in degrees.
@export_range(5.0, 120.0, 0.5) var focus_fov: float = 30.0
## How quickly the zoom happens. Higher = faster.
@export_range(0.5, 30.0, 0.1) var zoom_speed: float = 8.0

@export_group("Feel")
## How quickly the view catches up to the stick. Higher = snappier,
## 0 = no smoothing at all.
@export_range(0.0, 60.0) var smoothing: float = 12.0

## Set false to ignore the stick (e.g. while an option box is open). The view
## stays where it is.
var look_enabled: bool = true

## True while locked onto a point by focus_on(). The stick does nothing and
## the look limits don't apply.
var is_focused: bool = false
## The view and field of view to go back to after release_focus().
var _saved_yaw: float
var _saved_pitch: float
var _normal_fov: float
var _target_fov: float

## The direction set up in the editor; yaw is measured relative to it.
var _base_yaw: float
## Where the stick wants to look (degrees).
var _target_yaw: float
var _target_pitch: float
## Where we're looking right now (degrees). Eases toward the target.
var _yaw: float
var _pitch: float


func _ready() -> void:
	_base_yaw = rotation.y
	_target_yaw = clampf(start_yaw_degrees, -max_yaw_degrees, max_yaw_degrees)
	_target_pitch = clampf(start_pitch_degrees, -max_pitch_down_degrees, max_pitch_up_degrees)
	_yaw = _target_yaw
	_pitch = _target_pitch
	_normal_fov = fov
	_target_fov = fov
	_apply_rotation()


## Move the camera to a new seat (used by TableSeating). "Straight ahead"
## becomes the direction of `seat_transform`, and the current look offsets are kept.
func place_at(seat_transform: Transform3D) -> void:
	global_transform = seat_transform
	_base_yaw = rotation.y
	_apply_rotation()


## Turn to look straight at `point` (world space) and zoom in. The stick is
## ignored until release_focus().
## `zoom_fov` overrides focus_fov for this focus (0 or less = use focus_fov).
func focus_on(point: Vector3, zoom_fov: float = 0.0) -> void:
	if not is_focused:
		_saved_yaw = _target_yaw
		_saved_pitch = _target_pitch
	is_focused = true
	var to_point := point - global_position
	var flat := Vector2(to_point.x, to_point.z).length()
	# A camera looks down its -Z axis, so yaw = atan2(-x, -z).
	var world_yaw := atan2(-to_point.x, -to_point.z)
	_target_yaw = rad_to_deg(wrapf(world_yaw - _base_yaw, -PI, PI))
	_target_pitch = rad_to_deg(atan2(to_point.y, flat))
	_target_fov = zoom_fov if zoom_fov > 0.0 else focus_fov


## Zoom back out and return to where you were looking before focus_on().
func release_focus() -> void:
	if not is_focused:
		return
	is_focused = false
	_target_yaw = _saved_yaw
	_target_pitch = _saved_pitch
	_target_fov = _normal_fov


func _process(delta: float) -> void:
	# get_vector turns the four actions into one 2D stick value (-1..1 each way)
	# and applies the deadzone for us.
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down", deadzone)
	if not look_enabled or is_focused:
		look = Vector2.ZERO
	if invert_y:
		look.y = -look.y

	var center_yaw := clampf(start_yaw_degrees, -max_yaw_degrees, max_yaw_degrees)
	var center_pitch := clampf(start_pitch_degrees, -max_pitch_down_degrees, max_pitch_up_degrees)

	# Stick right = turn right. In Godot, turning right is a NEGATIVE y rotation.
	var yaw_step := -look.x * yaw_speed_degrees * delta
	# Stick down (positive y) = look down = negative pitch.
	var pitch_step := -look.y * pitch_speed_degrees * delta
	yaw_step *= _resistance(_target_yaw - center_yaw, yaw_step, max_yaw_degrees)
	var pitch_room := max_pitch_up_degrees if _target_pitch >= center_pitch else max_pitch_down_degrees
	pitch_step *= _resistance(_target_pitch - center_pitch, pitch_step, pitch_room)
	_target_yaw += yaw_step
	_target_pitch += pitch_step
	if not is_focused:
		_target_yaw = clampf(_target_yaw, -max_yaw_degrees, max_yaw_degrees)
		_target_pitch = clampf(_target_pitch, -max_pitch_down_degrees, max_pitch_up_degrees)

	fov = lerpf(fov, _target_fov, 1.0 - exp(-zoom_speed * delta))

	if smoothing <= 0.0:
		_yaw = _target_yaw
		_pitch = _target_pitch
	else:
		# Frame-rate independent easing toward the target.
		var weight := 1.0 - exp(-smoothing * delta)
		_yaw = lerpf(_yaw, _target_yaw, weight)
		_pitch = lerpf(_pitch, _target_pitch, weight)
	_apply_rotation()


## Speed multiplier (0..1) for a step of `step` degrees when we're `offset`
## degrees from center and the limit on that side is `limit` degrees away.
## Moving back toward center is always full speed.
func _resistance(offset: float, step: float, limit: float) -> float:
	var moving_away := signf(step) == signf(offset) and offset != 0.0
	if not moving_away or limit <= 0.0:
		return 1.0
	var distance := clampf(absf(offset) / limit, 0.0, 1.0)
	return 1.0 - edge_resistance * pow(distance, resistance_curve)


func _apply_rotation() -> void:
	rotation = Vector3(deg_to_rad(_pitch), _base_yaw + deg_to_rad(_yaw), 0.0)
