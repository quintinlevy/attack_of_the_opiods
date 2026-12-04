@tool
class_name PillGroup
extends Node3D
## Lays out a set of pills around this node's origin. This is the ONLY way pills
## get positioned: change a setting in the Inspector and the pills rearrange
## immediately, in the editor too (@tool).
##
## The pills are generated children: they are rebuilt from these settings and
## are not saved into the scene file.

## Emitted whenever the pills are recreated (new hand, new layout, ...).
signal pills_rebuilt

enum Layout {
	## A straight line along this node's X axis.
	ROW,
	## Rows of `columns` pills.
	GRID,
	## Evenly spaced on a ring of `radius`.
	CIRCLE,
	## Random spots inside `radius`, the same every time for a given seed.
	SCATTER,
}

enum Assignment {
	## Random colors from pill_types (repeatable via scatter_seed).
	RANDOM,
	## pill_types in order, repeating.
	IN_ORDER,
	## Exactly the pills given to set_pills() by the game logic.
	FROM_DATA,
}

@export_group("Pills")
@export_range(0, 50) var pill_count: int = 3:
	set(value):
		pill_count = value
		_queue_rebuild()
## The visual pill scene (res://scenes/pills/pill.tscn).
@export var pill_scene: PackedScene:
	set(value):
		pill_scene = value
		_queue_rebuild()
## The colors to use for RANDOM and IN_ORDER.
@export var pill_types: Array[PillType] = []:
	set(value):
		pill_types = value
		_queue_rebuild()
@export var assignment: Assignment = Assignment.RANDOM:
	set(value):
		assignment = value
		_queue_rebuild()

@export_group("Layout")
@export var layout: Layout = Layout.ROW:
	set(value):
		layout = value
		_queue_rebuild()
## Distance between pill centers (ROW and GRID; also the minimum gap in SCATTER).
@export_range(0.0, 1.0, 0.005) var spacing: float = 0.08:
	set(value):
		spacing = value
		_queue_rebuild()
## Ring radius (CIRCLE) or area radius (SCATTER).
@export_range(0.0, 2.0, 0.005) var radius: float = 0.12:
	set(value):
		radius = value
		_queue_rebuild()
## Pills per row (GRID).
@export_range(1, 20) var columns: int = 3:
	set(value):
		columns = value
		_queue_rebuild()
## Changes the SCATTER positions and RANDOM colors, but keeps them stable
## between rebuilds so the layout doesn't jump around.
@export var scatter_seed: int = 0:
	set(value):
		scatter_seed = value
		_queue_rebuild()
## How high the pill's center sits above this node, so it rests on the surface
## instead of sinking into it. Roughly the pill's radius.
@export_range(0.0, 0.5, 0.001) var rest_height: float = 0.025:
	set(value):
		rest_height = value
		_queue_rebuild()

var _data_types: Array[PillType] = []
var _hidden: bool = false
var _rebuild_queued: bool = false


func _ready() -> void:
	rebuild()


## Game logic: show exactly these pills (switches assignment to FROM_DATA).
func set_pills(types: Array[PillType]) -> void:
	_data_types = types.duplicate()
	assignment = Assignment.FROM_DATA
	pill_count = types.size()
	rebuild()


## Show every pill face-down (hidden color) or face-up.
func set_hidden(hidden: bool) -> void:
	_hidden = hidden
	for pill in get_pills():
		pill.set_hidden(hidden)


## Show only the pill at `index` in its color; every other pill goes grey,
## with TV static on it if `with_static`. Undo with restore_visibility().
func reveal_only(index: int, with_static: bool = true) -> void:
	var pills := get_pills()
	for i in pills.size():
		pills[i].set_hidden(i != index)
		pills[i].set_static(with_static and i != index)


## Put every pill back to the group's normal hidden / shown state (no static).
func restore_visibility() -> void:
	for pill in get_pills():
		pill.static_on = false
	set_hidden(_hidden)


## The colors of the pills shown now, in order (handy for swapping piles).
func get_types() -> Array[PillType]:
	var types: Array[PillType] = []
	for pill in get_pills():
		types.append(pill.pill_type)
	return types


func get_pills() -> Array[Pill]:
	var pills: Array[Pill] = []
	for child in get_children():
		if child is Pill:
			pills.append(child)
	return pills


## Throw away the current pills and create new ones from the settings.
func rebuild() -> void:
	_rebuild_queued = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if pill_scene == null:
		pills_rebuilt.emit()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(scatter_seed)
	var positions := _layout_positions(rng)
	for i in pill_count:
		var pill := pill_scene.instantiate() as Pill
		if pill == null:
			push_warning("PillGroup: pill_scene's root must use the Pill script.")
			return
		add_child(pill)
		pill.position = positions[i] + Vector3.UP * rest_height
		# Lie the capsule down (it's upright by default), then turn it around
		# the vertical axis: across the row normally, randomly when scattered.
		var turn := rng.randf() * TAU if layout == Layout.SCATTER else 0.0
		pill.basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI / 2.0)
		pill.apply_type(_type_for(i, rng))
		pill.set_hidden(_hidden)
	pills_rebuilt.emit()


func _type_for(index: int, rng: RandomNumberGenerator) -> PillType:
	match assignment:
		Assignment.FROM_DATA:
			return _data_types[index] if index < _data_types.size() else null
		Assignment.IN_ORDER:
			return pill_types[index % pill_types.size()] if not pill_types.is_empty() else null
		_:
			return pill_types[rng.randi_range(0, pill_types.size() - 1)] if not pill_types.is_empty() else null


## Positions centered on this node, in its own space (flat on the XZ plane).
func _layout_positions(rng: RandomNumberGenerator) -> Array[Vector3]:
	var points: Array[Vector3] = []
	match layout:
		Layout.ROW:
			for i in pill_count:
				points.append(Vector3((i - (pill_count - 1) / 2.0) * spacing, 0.0, 0.0))
		Layout.GRID:
			var cols := maxi(1, columns)
			var rows := ceili(float(pill_count) / cols)
			for i in pill_count:
				var col := i % cols
				var row := i / cols
				# Center each row on its own length, so a short last row is centered too.
				var in_this_row := mini(cols, pill_count - row * cols)
				points.append(Vector3((col - (in_this_row - 1) / 2.0) * spacing, 0.0,
						(row - (rows - 1) / 2.0) * spacing))
		Layout.CIRCLE:
			for i in pill_count:
				if pill_count == 1:
					points.append(Vector3.ZERO)
				else:
					var angle := TAU * i / pill_count
					points.append(Vector3(sin(angle) * radius, 0.0, cos(angle) * radius))
		Layout.SCATTER:
			for i in pill_count:
				# Try a few random spots and keep the first that isn't too close
				# to the others (gives up gracefully if the area is too crowded).
				var best := Vector3.ZERO
				for attempt in 30:
					var angle := rng.randf() * TAU
					var dist := sqrt(rng.randf()) * radius  # sqrt = even spread over the disk
					best = Vector3(sin(angle) * dist, 0.0, cos(angle) * dist)
					var clear := true
					for other in points:
						if other.distance_to(best) < spacing:
							clear = false
							break
					if clear:
						break
				points.append(best)
	return points


## Several settings may change at once (e.g. while the scene loads), so wait
## until the end of the frame and rebuild only once.
func _queue_rebuild() -> void:
	if _rebuild_queued or not is_inside_tree():
		return
	_rebuild_queued = true
	_rebuild_if_still_queued.call_deferred()


## Skip the queued rebuild if rebuild() already ran in the meantime (e.g.
## set_pills changes several settings and then rebuilds at once). Otherwise
## the pills would be recreated a second time, undoing a peek's reveal.
func _rebuild_if_still_queued() -> void:
	if _rebuild_queued:
		rebuild()
