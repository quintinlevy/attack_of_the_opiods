@tool
class_name ResourceBar
extends Control
## A rounded bar showing one of the player's resources (e.g. sanity), with an
## icon sitting on its left end. Drawn in code, so everything about its look
## is a setting here and it previews live in the editor.

## Distance from the screen's top-left corner, in pixels.
@export var screen_margin: Vector2 = Vector2(20, 16):
	set(v):
		screen_margin = v
		_update_size()

@export_group("Value")
@export var max_value: float = 10.0:
	set(v):
		max_value = maxf(v, 0.001)
		queue_redraw()
@export var value: float = 10.0:
	set(v):
		value = v
		queue_redraw()

@export_group("Segments")
## The part of the fill about to be spent (e.g. while an ability is
## highlighted). It's drawn as a second segment at the end of the fill, in
## preview_color, pulsing. 0 = one plain segment.
@export var preview_amount: float = 0.0:
	set(v):
		preview_amount = maxf(v, 0.0)
		queue_redraw()
@export var preview_color: Color = Color(0.92, 0.92, 0.92):
	set(v):
		preview_color = v
		queue_redraw()
## How far the icon jitters, in pixels (0 = still). TableMatchView raises it
## as sanity drops past the RuleSet's thresholds.
@export_range(0.0, 20.0, 0.1) var icon_shake: float = 0.0:
	set(v):
		icon_shake = v
		queue_redraw()
## Jitters per second while shaking.
@export_range(1.0, 60.0, 1.0) var icon_shake_rate: float = 24.0
## Pulses per second of the preview segment (0 = steady).
@export_range(0.0, 10.0, 0.1) var preview_pulse_speed: float = 1.5
## How long the fill takes to slide to a new value (set_value_animated).
@export_range(0.0, 3.0, 0.01) var change_seconds: float = 0.4

@export_group("Icon")
## The picture on the bar's left end (drawn crisp, pixel art).
@export var icon: Texture2D = preload("res://assets/CPU/sanity_icon_sprite.png"):
	set(v):
		icon = v
		queue_redraw()
@export var icon_size: Vector2 = Vector2(84, 84):
	set(v):
		icon_size = v
		_update_size()

@export_group("Bar")
## Length and thickness of the bar, in pixels (the icon overlaps its left end).
@export var bar_size: Vector2 = Vector2(380, 34):
	set(v):
		bar_size = v
		_update_size()
@export var corner_radius: int = 17:
	set(v):
		corner_radius = v
		queue_redraw()
@export var background_color: Color = Color(0.08, 0.08, 0.08, 0.85):
	set(v):
		background_color = v
		queue_redraw()
@export var border_color: Color = Color.WHITE:
	set(v):
		border_color = v
		queue_redraw()
@export var border_width: int = 2:
	set(v):
		border_width = v
		queue_redraw()
@export var fill_color: Color = Color(0.8, 0.16, 0.18):
	set(v):
		fill_color = v
		queue_redraw()
## Gap between the bar's edge and the fill, in pixels.
@export var fill_inset: float = 4.0:
	set(v):
		fill_inset = v
		queue_redraw()


var _value_tween: Tween
var _pulse_time: float = 0.0
var _shake_offset := Vector2.ZERO
var _shake_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_update_size()


## Slide the fill to `new_value` (sanity being spent or regained).
func set_value_animated(new_value: float) -> void:
	if _value_tween != null:
		_value_tween.kill()
	if change_seconds <= 0.0 or not is_inside_tree():
		value = new_value
		return
	_value_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_value_tween.tween_property(self, "value", new_value, change_seconds)


func _process(delta: float) -> void:
	if preview_amount > 0.0 and preview_pulse_speed > 0.0:
		_pulse_time += delta
		queue_redraw()
	if icon_shake > 0.0:
		_shake_timer -= delta
		if _shake_timer <= 0.0:
			_shake_timer = 1.0 / icon_shake_rate
			_shake_offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * icon_shake
			queue_redraw()
	elif _shake_offset != Vector2.ZERO:
		_shake_offset = Vector2.ZERO
		queue_redraw()


func _update_size() -> void:
	custom_minimum_size = Vector2(icon_size.x / 2.0 + bar_size.x, maxf(icon_size.y, bar_size.y))
	size = custom_minimum_size
	if is_inside_tree() and not Engine.is_editor_hint():
		position = screen_margin
	queue_redraw()


func _draw() -> void:
	var height := maxf(icon_size.y, bar_size.y)
	# The bar starts under the middle of the icon.
	var bar := Rect2(Vector2(icon_size.x / 2.0, (height - bar_size.y) / 2.0), bar_size)

	var back := StyleBoxFlat.new()
	back.bg_color = background_color
	back.border_color = border_color
	back.set_border_width_all(border_width)
	back.set_corner_radius_all(corner_radius)
	back.draw(get_canvas_item(), bar)

	var ratio := clampf(value / max_value, 0.0, 1.0)
	# Two segments at most: what stays (fill_color) and what's about to be
	# spent (preview_color), which ends where the current value ends.
	var kept_ratio := clampf((value - preview_amount) / max_value, 0.0, ratio)
	var inner := bar.grow(-fill_inset)
	# The fill starts at the bar's left end (under the icon); the amount is
	# measured past the icon, so 0 is hidden under it and every point shows.
	var start := icon_size.x / 2.0
	var radius := maxi(0, corner_radius - int(fill_inset))
	if ratio > kept_ratio:
		var pulse := 0.5 + 0.5 * cos(_pulse_time * TAU * preview_pulse_speed)
		var spend := StyleBoxFlat.new()
		spend.bg_color = preview_color.lerp(fill_color, 0.45 * (1.0 - pulse))
		spend.set_corner_radius_all(radius)
		spend.draw(get_canvas_item(), Rect2(inner.position,
				Vector2(start + (inner.size.x - start) * ratio, inner.size.y)))
	if kept_ratio > 0.0 or ratio > 0.0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = fill_color
		fill.set_corner_radius_all(radius)
		fill.draw(get_canvas_item(), Rect2(inner.position,
				Vector2(start + (inner.size.x - start) * kept_ratio, inner.size.y)))

	if icon != null:
		draw_texture_rect(icon, Rect2(Vector2(0.0, (height - icon_size.y) / 2.0) + _shake_offset, icon_size), false)
