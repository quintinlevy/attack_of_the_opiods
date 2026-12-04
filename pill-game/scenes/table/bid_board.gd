@tool
class_name BidBoard
extends Sprite3D
## The "Current Bid" board above the "Raise the bid?" sign. Two rounded boxes:
## a title box ("Current Bid") and, under it, one column per pill color with a
## pill icon and the bid's count for that color underneath.
##
## The boxes are ordinary 2D controls drawn into a SubViewport and shown on this
## sprite, so they're easy to restyle. Call set_counts() to show a bid; for now
## nothing calls it, so every count shows 0.
##
## As a child of a BidSign it sits just above the sign and turns with it.
##
## Editing (set_editing): every pill gets a frame, dark grey normally and
## yellowish white on the selected one, so the player can pick a color and
## change its count.

@export var title: String = "Current Bid":
	set(v):
		title = v
		_queue_build()
## The pill colors come from this config (wild pills aren't bid on, so they're left out).
@export var config: GameConfig = preload("res://data/game_config.tres"):
	set(v):
		config = v
		_queue_build()
## World size of one board pixel, in meters (sets how big the whole board is).
@export_range(0.0001, 0.02, 0.00001) var meters_per_pixel: float = 0.00166:
	set(v):
		meters_per_pixel = v
		_queue_build()
## How much bigger the pills box is than normal (icons, numbers, spacing).
@export_range(0.25, 5.0, 0.05) var pills_box_scale: float = 2.0:
	set(v):
		pills_box_scale = v
		_queue_build()
## Gap between the top of the sign and the bottom of the board, in meters.
@export_range(0.0, 1.0, 0.005) var gap_above_sign: float = 0.04:
	set(v):
		gap_above_sign = v
		_queue_build()

## Renders the boxes this many times sharper (bigger texture, same size in
## the world). Raise it if the text looks blurry.
@export_range(1.0, 4.0, 0.25) var render_scale: float = 3.0:
	set(v):
		render_scale = v
		_queue_build()

@export_group("Look")
@export var background_color: Color = Color(0.08, 0.08, 0.08)
@export var border_color: Color = Color.WHITE
@export var text_color: Color = Color.WHITE
@export var border_width: int = 3
@export var corner_radius: int = 18
@export var title_font_size: int = 34
@export var count_font_size: int = 34
## Size of each pill icon, in board pixels (the colored bar, for pills
## without a picture).
@export var pill_icon_size: Vector2 = Vector2(64, 30)
## Size of each pill picture (PillType.icon), in board pixels.
@export var pill_picture_size: Vector2 = Vector2(60, 60)
## Space between the two boxes, in board pixels.
@export var box_gap: int = 10
## Space between the pill columns, in board pixels.
@export var column_gap: int = 28

@export_group("Editing frames")
## Frame around a pill that isn't selected (only while editing).
@export var frame_color: Color = Color(0.3, 0.3, 0.3)
## Frame around the selected pill.
@export var selected_frame_color: Color = Color(1.0, 0.95, 0.75)
## Frame thickness, in board pixels (before Pills Box Scale).
@export var frame_width: int = 3
## Space between a pill (and its number) and its frame, in board pixels.
@export var frame_padding: int = 6

var _viewport: SubViewport
var _count_labels: Array[Label] = []
var _frames: Array[PanelContainer] = []
var _editing: bool = false
var _selected: int = 0
## Center of the pills box, in board pixels from the top-left corner.
var _pills_box_center_px: Vector2
var _layout_size: Vector2
var _counts: Array[int] = []
var _build_queued: bool = false


func _ready() -> void:
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_build()


## Show a bid: one count per bid color, in the config's order (non-wild colors).
func set_counts(counts: Array[int]) -> void:
	_counts = counts.duplicate()
	for i in _count_labels.size():
		_count_labels[i].text = str(_counts[i]) if i < _counts.size() else "0"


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


## World position of the middle of the pills box (for the camera to zoom to).
func get_pills_box_center() -> Vector3:
	# The sprite's origin is the middle of its bottom edge.
	var local := Vector2(_pills_box_center_px.x - _layout_size.x / 2.0,
			_layout_size.y - _pills_box_center_px.y) * meters_per_pixel
	return global_transform * Vector3(local.x, local.y, 0.0)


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

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport, false, Node.INTERNAL_MODE_BACK)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", box_gap)
	_viewport.add_child(column)

	# Box 1: the title.
	var title_box := _make_box()
	title_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var title_label := _make_label(title, title_font_size)
	title_box.add_child(title_label)
	column.add_child(title_box)

	# Box 2: a pill icon and its count for each color.
	var k := pills_box_scale
	var counts_box := _make_box(k)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(column_gap * k))
	counts_box.add_child(row)
	column.add_child(counts_box)
	var types := get_bid_types()
	for i in types.size():
		var frame := PanelContainer.new()
		_frames.append(frame)
		var cell := VBoxContainer.new()
		frame.add_child(cell)
		cell.add_theme_constant_override("separation", int(6 * k))
		var icon := PillTray.make_pill_icon(types[i], pill_icon_size * k, pill_picture_size * k)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(icon)
		var count_label := _make_label(str(_counts[i]) if i < _counts.size() else "0", int(count_font_size * k))
		cell.add_child(count_label)
		_count_labels.append(count_label)
		row.add_child(frame)

	# Size the picture to its content (both boxes as wide as the wider one).
	_update_frames()
	var content_after_frames := column.get_combined_minimum_size()
	var layout_size := Vector2(ceilf(content_after_frames.x) + 4.0, ceilf(content_after_frames.y) + 4.0)
	_layout_size = layout_size
	var title_height := title_box.get_combined_minimum_size().y
	var pills_height := counts_box.get_combined_minimum_size().y
	_pills_box_center_px = Vector2(layout_size.x / 2.0, 2.0 + title_height + box_gap + pills_height / 2.0)
	column.position = Vector2(2, 2)
	column.size = layout_size - Vector2(4, 4)
	# Draw everything `render_scale` times bigger for a sharper picture.
	var pixels := Vector2i((layout_size * render_scale).ceil())
	_viewport.canvas_transform = Transform2D().scaled(Vector2.ONE * render_scale)
	_viewport.size = pixels
	texture = _viewport.get_texture()
	pixel_size = meters_per_pixel / render_scale
	centered = true
	# Origin at the bottom edge, so the board grows upward from where it's placed.
	offset = Vector2(0.0, pixels.y / 2.0)
	_place_on_sign()


## Frames keep their size whether shown or not, so nothing shifts when
## editing starts; outside editing they're just invisible.
func _update_frames() -> void:
	var k := pills_box_scale
	for i in _frames.size():
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_border_width_all(int(frame_width * k))
		style.set_corner_radius_all(int(8 * k))
		style.set_content_margin_all(frame_padding * k)
		if not _editing:
			style.border_color = Color(0, 0, 0, 0)
		elif i == _selected:
			style.border_color = selected_frame_color
		else:
			style.border_color = frame_color
		_frames[i].add_theme_stylebox_override("panel", style)


## Sit just above the parent sign, if there is one.
func _place_on_sign() -> void:
	var sign_node := get_parent() as BidSign
	if sign_node != null:
		position = Vector3(0.0, sign_node.sign_size.y / 2.0 + gap_above_sign, 0.0)


## A rounded box; `k` scales its border, corners and padding.
func _make_box(k: float = 1.0) -> PanelContainer:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(int(border_width * k))
	style.set_corner_radius_all(int(corner_radius * k))
	style.content_margin_left = 24 * k
	style.content_margin_right = 24 * k
	style.content_margin_top = 10 * k
	style.content_margin_bottom = 10 * k
	box.add_theme_stylebox_override("panel", style)
	return box


func _make_label(text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", text_color)
	return label
