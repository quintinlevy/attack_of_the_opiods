@tool
class_name BidBoard
extends Sprite3D
## The whiteboard that shows the current bid. It stands on the floor behind
## the table, straight across from the player (TableSeating places it, a bit
## farther away than the CPUs), and turns to face the player's camera.
##
## The picture (`whiteboard_texture`, which already says "Current Bid") is
## drawn into a SubViewport together with one column per pill color: a pill
## icon and that color's count underneath, written in `ink_color` inside
## `writing_area`. The row shrinks to fit the writing area.
##
## Editing (set_editing): every pill gets a frame, light grey normally and
## `selected_frame_color` on the selected one, so the player can pick a color
## and change its count. Small triangles sit above and below the selected
## frame (raise / lower); the lower one turns grey when the count can't go
## any lower (set_min_counts).

## The pill colors come from this config (wild pills aren't bid on, so they're left out).
@export var config: GameConfig = preload("res://data/game_config.tres"):
	set(v):
		config = v
		_queue_build()
## The whiteboard picture. Its lowest visible pixel stands on the floor.
@export var whiteboard_texture: Texture2D = preload("res://assets/white_board/white_board.png"):
	set(v):
		whiteboard_texture = v
		_queue_build()
## Where the pills are written, in pixels of the whiteboard picture
## (left, top, width, height). Leave room under it for the raise button.
@export var writing_area: Rect2 = Rect2(126, 266, 262, 86):
	set(v):
		writing_area = v
		_queue_build()
## World size of one whiteboard pixel, in meters (sets how big the board is).
@export_range(0.0001, 0.05, 0.0001) var meters_per_pixel: float = 0.0082:
	set(v):
		meters_per_pixel = v
		_queue_build()
## Renders the board this many times sharper (bigger texture, same size in
## the world). Raise it if the numbers look blurry.
@export_range(1.0, 6.0, 0.25) var render_scale: float = 4.0:
	set(v):
		render_scale = v
		_queue_build()
## Turn toward the player's camera every frame (in the game).
@export var face_camera: bool = true

@export_group("Look")
## Color of the numbers (marker ink).
@export var ink_color: Color = Color(0.08, 0.08, 0.1)
## Size of the numbers before the row is shrunk to fit the writing area.
@export var count_font_size: int = 40
## Size of each pill icon (the colored bar, for pills without a picture).
@export var pill_icon_size: Vector2 = Vector2(64, 30)
## Size of each pill picture (PillType.icon).
@export var pill_picture_size: Vector2 = Vector2(60, 60)
## Space between the pill columns.
@export var column_gap: int = 22

@export_group("Editing frames")
## Frame around a pill that isn't selected (only while editing).
@export var frame_color: Color = Color(0.78, 0.78, 0.8)
## Frame around the selected pill.
@export var selected_frame_color: Color = Color(0.8, 0.15, 0.15)
## Frame thickness.
@export var frame_width: int = 3
## Space between a pill (and its number) and its frame.
@export var frame_padding: int = 5

@export_group("Step markers")
## Shape of the small markers above and below the selected pill.
@export_enum("Rectangle", "Triangle") var step_marker_shape: int = 1:
	set(v):
		step_marker_shape = v
		_queue_build()
@export var step_marker_size: Vector2 = Vector2(22, 12):
	set(v):
		step_marker_size = v
		_queue_build()
## Space between a marker and the frame.
@export var step_marker_gap: int = 3:
	set(v):
		step_marker_gap = v
		_queue_build()
@export var step_marker_color: Color = Color(0.08, 0.08, 0.1)
## Color of a marker that can't be used (the lower one at the minimum count).
@export var step_marker_disabled_color: Color = Color(0.75, 0.75, 0.77)

var _viewport: SubViewport
var _up_markers: Array[StepMarker] = []
var _down_markers: Array[StepMarker] = []
var _min_counts: Array[int] = []
var _count_labels: Array[Label] = []
var _frames: Array[PanelContainer] = []
var _editing: bool = false
var _selected: int = 0
## Size of the whiteboard picture, in its own pixels.
var _layout_size: Vector2
var _counts: Array[int] = []
var _build_queued: bool = false


func _ready() -> void:
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_to_group("bid_board")
	_build()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not face_camera:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var to_camera := camera.global_position - global_position
	to_camera.y = 0.0
	if to_camera.length_squared() > 0.0001:
		global_rotation.y = atan2(to_camera.x, to_camera.z)


## Show a bid: one count per bid color, in the config's order (non-wild colors).
func set_counts(counts: Array[int]) -> void:
	_counts = counts.duplicate()
	for i in _count_labels.size():
		_count_labels[i].text = str(_counts[i]) if i < _counts.size() else "0"
	_update_markers()


## The lowest count each color may be lowered to while editing (in the same
## order as set_counts). The lower marker greys out at that count.
func set_min_counts(counts: Array[int]) -> void:
	_min_counts = counts.duplicate()
	_update_markers()


func get_counts() -> Array[int]:
	var counts: Array[int] = []
	for i in _count_labels.size():
		counts.append(_counts[i] if i < _counts.size() else 0)
	return counts


## Show the frames (true) or hide them (false).
func set_editing(on: bool) -> void:
	_editing = on
	_update_frames()


func get_selected() -> int:
	return _selected


func set_selected(index: int) -> void:
	_selected = clampi(index, 0, maxi(0, _count_labels.size() - 1))
	_update_frames()


## World position of the middle of the writing area (for the camera to zoom to).
func get_pills_box_center() -> Vector3:
	# The sprite's origin is the middle of its bottom edge.
	var center_px := writing_area.get_center()
	var local := Vector2(center_px.x - _layout_size.x / 2.0, _layout_size.y - center_px.y) * meters_per_pixel
	return global_transform * Vector3(local.x, local.y, 0.0)


## Stick `node` onto the board so its center sits at `picture_px` (pixels of
## the whiteboard picture), just in front of the board. It then turns with
## the board, so turn off its own facing.
func place_on_board(node: Node3D, picture_px: Vector2) -> void:
	if node.get_parent() != null:
		node.reparent(self, false)
	else:
		add_child(node)
	if _layout_size == Vector2.ZERO and whiteboard_texture != null:
		_layout_size = Vector2(whiteboard_texture.get_size())
	node.position = Vector3((picture_px.x - _layout_size.x / 2.0) * meters_per_pixel,
			(_layout_size.y - picture_px.y) * meters_per_pixel, 0.01)
	node.rotation = Vector3.ZERO


## The colors shown, left to right.
func get_bid_types() -> Array[PillType]:
	var types: Array[PillType] = []
	if config != null:
		for pill_type in config.available_pill_types:
			if pill_type != null and not pill_type.is_wild:
				types.append(pill_type)
	return types


func _queue_build() -> void:
	if _build_queued or not is_inside_tree():
		return
	_build_queued = true
	_build.call_deferred()


func _build() -> void:
	_build_queued = false
	if _viewport != null:
		remove_child(_viewport)
		_viewport.queue_free()
	_count_labels.clear()
	_frames.clear()
	_up_markers.clear()
	_down_markers.clear()

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport, false, Node.INTERNAL_MODE_BACK)

	_layout_size = Vector2(512, 512)
	if whiteboard_texture != null:
		_layout_size = Vector2(whiteboard_texture.get_size())
		var picture := TextureRect.new()
		picture.texture = whiteboard_texture
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.size = _layout_size
		_viewport.add_child(picture)

	# One column per color: marker above, the framed pill and count, marker below.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", column_gap)
	_viewport.add_child(row)
	var types := get_bid_types()
	for i in types.size():
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", step_marker_gap)
		var up := StepMarker.new(step_marker_size, step_marker_shape == 1, true)
		up.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(up)
		_up_markers.append(up)
		var frame := PanelContainer.new()
		_frames.append(frame)
		stack.add_child(frame)
		var down := StepMarker.new(step_marker_size, step_marker_shape == 1, false)
		down.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(down)
		_down_markers.append(down)
		var cell := VBoxContainer.new()
		frame.add_child(cell)
		cell.add_theme_constant_override("separation", 2)
		var icon := PillTray.make_pill_icon(types[i], pill_icon_size, pill_picture_size)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(icon)
		var count_label := _make_label(str(_counts[i]) if i < _counts.size() else "0", count_font_size)
		cell.add_child(count_label)
		_count_labels.append(count_label)
		row.add_child(stack)

	# Shrink the row to fit the writing area and center it there.
	_update_frames()
	var row_size := row.get_combined_minimum_size()
	row.size = row_size
	var fit := 1.0
	if row_size.x > 0.0 and row_size.y > 0.0:
		fit = minf(1.0, minf(writing_area.size.x / row_size.x, writing_area.size.y / row_size.y))
	row.scale = Vector2.ONE * fit
	row.position = writing_area.position + (writing_area.size - row_size * fit) / 2.0

	# Draw everything `render_scale` times bigger for a sharper picture.
	var pixels := Vector2i((_layout_size * render_scale).ceil())
	_viewport.canvas_transform = Transform2D().scaled(Vector2.ONE * render_scale)
	_viewport.size = pixels
	texture = _viewport.get_texture()
	pixel_size = meters_per_pixel / render_scale
	centered = true
	# Origin at the bottom edge, so the board stands on the spot it's placed at.
	offset = Vector2(0.0, pixels.y / 2.0)


## Frames keep their size whether shown or not, so nothing shifts when
## editing starts; outside editing they're just invisible.
func _update_frames() -> void:
	for i in _frames.size():
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_border_width_all(frame_width)
		style.set_corner_radius_all(8)
		style.set_content_margin_all(frame_padding)
		if not _editing:
			style.border_color = Color(0, 0, 0, 0)
		elif i == _selected:
			style.border_color = selected_frame_color
		else:
			style.border_color = frame_color
		_frames[i].add_theme_stylebox_override("panel", style)
	_update_markers()


## Markers show only on the selected pill while editing. They keep their
## space otherwise, so nothing shifts.
func _update_markers() -> void:
	for i in _up_markers.size():
		var shown := _editing and i == _selected
		var count := _counts[i] if i < _counts.size() else 0
		var lowest := _min_counts[i] if i < _min_counts.size() else 0
		_up_markers[i].set_look(shown, step_marker_color)
		_down_markers[i].set_look(shown,
				step_marker_disabled_color if count <= lowest else step_marker_color)


func _make_label(text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink_color)
	return label


## A small rectangle or triangle (pointing up or down) drawn above or below
## the selected pill.
class StepMarker:
	extends Control

	var _triangle: bool
	var _points_up: bool
	var _color := Color.WHITE
	var _shown := false

	func _init(marker_size: Vector2, triangle: bool, points_up: bool) -> void:
		custom_minimum_size = marker_size
		_triangle = triangle
		_points_up = points_up

	func set_look(shown: bool, color: Color) -> void:
		if shown == _shown and color == _color:
			return
		_shown = shown
		_color = color
		queue_redraw()

	func _draw() -> void:
		if not _shown:
			return
		if not _triangle:
			draw_rect(Rect2(Vector2.ZERO, size), _color)
			return
		var tip_y := 0.0 if _points_up else size.y
		var base_y := size.y if _points_up else 0.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(size.x / 2.0, tip_y), Vector2(size.x, base_y), Vector2(0.0, base_y)]), _color)
