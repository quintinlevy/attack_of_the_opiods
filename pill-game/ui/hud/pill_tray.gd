@tool
class_name PillTray
extends PanelContainer
## A rounded box in the bottom-left corner showing a small icon for each pill
## under the player's own cup (in the `Pills` row). It follows the player's
## pill group on the table, so it updates whenever those pills change.
##
## Animations for the end of a round (RoundEndSequence / TableMatchView):
## shake_icons() rattles every icon, shrink_icons() shrinks them away, and
## pop_in() makes the icons appear one after another with a little bounce.
## Each icon sits in a fixed-size holder, so moving or scaling it never
## shifts the others.

## Size of the box, in pixels.
@export var tray_size: Vector2 = Vector2(220, 64):
	set(v):
		tray_size = v
		custom_minimum_size = v
## Where the player's pills come from (the player's seat's pill group).
@export var seating: TableSeating:
	set(v):
		seating = v
		_connect_seating()
## Size of each pill icon, in pixels (the colored bar, for pills without a picture).
@export var pill_icon_size: Vector2 = Vector2(44, 22):
	set(v):
		pill_icon_size = v
		refresh()
## Size of each pill picture (PillType.icon), in pixels.
@export var pill_picture_size: Vector2 = Vector2(46, 46):
	set(v):
		pill_picture_size = v
		refresh()
## Distance from the screen's bottom-left corner, in pixels.
@export var screen_margin: Vector2 = Vector2(24, 24):
	set(v):
		screen_margin = v
		_place()


var _watched_group: PillGroup
var _anim_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("pill_tray")
	custom_minimum_size = tray_size
	_place()
	_connect_seating()


## Pin to the bottom-left corner of the screen.
func _place() -> void:
	if not is_inside_tree():
		return
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = screen_margin.x
	offset_bottom = -screen_margin.y
	offset_top = offset_bottom - tray_size.y
	offset_right = offset_left + tray_size.x


## The row the pill icons go in.
func get_pill_row() -> HBoxContainer:
	return %Pills


## Show these pills as icons, left to right (null = an empty slot).
func show_pills(types: Array[PillType]) -> void:
	if not is_inside_tree():
		return
	var row := get_pill_row()
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	if _anim_tween != null:
		_anim_tween.kill()
	for pill_type in types:
		var icon := make_pill_icon(pill_type, pill_icon_size, pill_picture_size)
		var holder := Control.new()
		holder.custom_minimum_size = icon.custom_minimum_size
		holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size = icon.custom_minimum_size
		icon.pivot_offset = icon.size / 2.0
		holder.add_child(icon)
		row.add_child(holder)


## The pill icons, left to right (each inside its holder).
func get_icons() -> Array[Control]:
	var icons: Array[Control] = []
	if not is_inside_tree():
		return icons
	for holder in get_pill_row().get_children():
		if holder.get_child_count() > 0:
			icons.append(holder.get_child(0) as Control)
	return icons


## Rattle every icon in place for `seconds`, up to `amount` pixels.
func shake_icons(seconds: float, amount: float, step_seconds: float = 0.03) -> Tween:
	if _anim_tween != null:
		_anim_tween.kill()
	var icons := get_icons()
	_anim_tween = create_tween()
	var steps := maxi(1, int(seconds / maxf(step_seconds, 0.005)))
	for i in steps:
		_anim_tween.tween_callback(func() -> void:
			for icon in icons:
				if is_instance_valid(icon):
					icon.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount)
		_anim_tween.tween_interval(seconds / steps)
	_anim_tween.tween_callback(func() -> void:
		for icon in icons:
			if is_instance_valid(icon):
				icon.position = Vector2.ZERO)
	return _anim_tween


## Shrink every icon away to nothing, `stagger` seconds apart.
func shrink_icons(seconds: float, stagger: float = 0.0) -> Tween:
	if _anim_tween != null:
		_anim_tween.kill()
	var icons := get_icons()
	_anim_tween = create_tween().set_parallel(true)
	for i in icons.size():
		icons[i].position = Vector2.ZERO
		_anim_tween.tween_property(icons[i], "scale", Vector2.ZERO, seconds) \
				.set_delay(i * stagger).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	return _anim_tween


## Make the icons appear one after another, `stagger` seconds apart: each
## grows a bit past full size (`overshoot`) and settles back.
func pop_in(seconds: float, stagger: float, overshoot: float = 1.3) -> Tween:
	if _anim_tween != null:
		_anim_tween.kill()
	var icons := get_icons()
	for icon in icons:
		icon.scale = Vector2.ZERO
		icon.position = Vector2.ZERO
	_anim_tween = create_tween().set_parallel(true)
	for i in icons.size():
		_anim_tween.tween_property(icons[i], "scale", Vector2.ONE * overshoot, seconds * 0.55) \
				.set_delay(i * stagger).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_anim_tween.tween_property(icons[i], "scale", Vector2.ONE, seconds * 0.45) \
				.set_delay(i * stagger + seconds * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_anim_tween.tween_callback(Sfx.play.bind(self, &"tray_pop")).set_delay(i * stagger)
	return _anim_tween


## Re-read the player's pills from the table.
func refresh() -> void:
	if _watched_group == null or not is_instance_valid(_watched_group):
		return
	var types: Array[PillType] = []
	for pill in _watched_group.get_pills():
		types.append(pill.pill_type)
	show_pills(types)


## Follow the player's pill group, and find it again whenever the seats are rebuilt.
func _connect_seating() -> void:
	if seating == null or not is_inside_tree():
		return
	if not seating.seats_rebuilt.is_connected(_on_seats_rebuilt):
		seating.seats_rebuilt.connect(_on_seats_rebuilt)
	_on_seats_rebuilt()


func _on_seats_rebuilt() -> void:
	if _watched_group != null and is_instance_valid(_watched_group) \
			and _watched_group.pills_rebuilt.is_connected(refresh):
		_watched_group.pills_rebuilt.disconnect(refresh)
	var seat := seating.get_player_seat() if seating != null else null
	_watched_group = seat.pill_group if seat != null else null
	if _watched_group != null:
		_watched_group.pills_rebuilt.connect(refresh)
	refresh()


## A pill picture for the UI: the type's icon if it has one (drawn crisp),
## otherwise a rounded bar in its color (grey for null).
static func make_pill_icon(pill_type: PillType, bar_size: Vector2, icon_size: Vector2) -> Control:
	if pill_type != null and pill_type.icon != null:
		var picture := TextureRect.new()
		picture.texture = pill_type.icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.custom_minimum_size = icon_size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return picture
	var bar := Panel.new()
	bar.custom_minimum_size = bar_size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = pill_type.color if pill_type != null else Color(0.25, 0.25, 0.25)
	style.set_corner_radius_all(int(minf(bar_size.x, bar_size.y) / 2.0))
	bar.add_theme_stylebox_override("panel", style)
	return bar
