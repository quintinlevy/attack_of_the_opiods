class_name LookPicker
extends Node
## Works out what the player is looking at: the Highlightable closest to the
## center of the camera's view, if it's within a small aim cone. That one gets
## its outline turned on, along with anything linked to it (a CPU and its
## cup light up together). Put this under the player's Camera3D.
##
## No collision shapes needed. Instead of a thin ray, the cone (plus each
## object's size) makes it forgiving to aim with a controller stick.

signal focus_changed(focused: Highlightable)

## The camera to aim from. Leave empty to use the parent.
@export var camera: Camera3D
## How far off an object's edge the center of the view can be and still count
## as looking at it, in degrees (0 = the dot must be right on it).
@export_range(0.0, 45.0, 0.5) var aim_cone_degrees: float = 2.0
## Ignore anything farther than this, in meters.
@export_range(0.1, 100.0, 0.1) var max_distance: float = 10.0

## What the player is looking at right now (null = nothing).
var focused: Highlightable
## While true, the focus doesn't change (e.g. while an option box is open).
var locked: bool = false
## Optional check, asked every frame: while it returns false nothing can be
## looked at (no outline, nothing to pick), e.g. outside the player's turn.
var allowed: Callable


func _ready() -> void:
	if camera == null:
		camera = get_parent() as Camera3D


func _process(_delta: float) -> void:
	if camera == null or locked:
		return
	if allowed.is_valid() and not allowed.call():
		if focused != null:
			clear_focus()
			focus_changed.emit(null)
		return
	var best := _pick()
	if best == focused:
		return
	if focused != null and is_instance_valid(focused):
		_set_group_highlight(focused, false)
	focused = best
	if focused != null:
		_set_group_highlight(focused, true)
	focus_changed.emit(focused)


## Drop the current focus (and its outline); the next frame picks again.
func clear_focus() -> void:
	if focused != null and is_instance_valid(focused):
		_set_group_highlight(focused, false)
	focused = null


## Everything that counts as the same thing as `item`: for a seat, both the
## CPU and its cup, so looking at either one outlines both.
func get_group(item: Highlightable) -> Array[Highlightable]:
	if item.seat != null:
		var group := item.seat.get_highlightables()
		if item in group:
			return group
	var single: Array[Highlightable] = [item]
	return single


func _set_group_highlight(item: Highlightable, on: bool) -> void:
	for member in get_group(item):
		if is_instance_valid(member):
			member.set_highlighted(on)


func _pick() -> Highlightable:
	var eye := camera.global_position
	var forward := -camera.global_basis.z.normalized()
	var best: Highlightable = null
	var best_score := INF
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(Highlightable.GROUP):
		var item := node as Highlightable
		if item == null or not item.can_be_picked():
			continue
		var to_item := item.get_aim_point() - eye
		var distance := to_item.length()
		if distance < 0.001 or distance > max_distance:
			continue
		# How far the view center misses the object's rectangle (0 = on it).
		# Ties (several objects under the dot) go to the nearest one.
		var score := item.get_aim_miss_degrees(eye, forward)
		if score > aim_cone_degrees:
			continue
		var better := score < best_score - 0.01 \
				or (absf(score - best_score) <= 0.01 and distance < best_distance)
		if better:
			best_score = score
			best_distance = distance
			best = item
	return best
