class_name Vignette
extends ColorRect
## Fades the edges of the screen to black (or `tint`). Used while zoomed in
## on pills (looking at your own, or peeking at a CPU's). Put it on a
## CanvasLayer below the HUD so boxes and the pill tray stay bright.

@export var tint: Color = Color.BLACK:
	set(v):
		tint = v
		_apply()
## Where darkening starts / is full, from the center (1 = edge middle).
@export_range(0.0, 2.0, 0.01) var inner_radius: float = 0.55:
	set(v):
		inner_radius = v
		_apply()
@export_range(0.0, 2.0, 0.01) var outer_radius: float = 1.3:
	set(v):
		outer_radius = v
		_apply()
## How dark the edges get when fully on (0..1).
@export_range(0.0, 1.0, 0.01) var strength: float = 1.0
@export_range(0.0, 3.0, 0.01) var fade_seconds: float = 0.35

var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color.WHITE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://ui/hud/vignette.gdshader")
	material = shader_material
	_apply()
	_set_amount(0.0)


## Fade the dark edges in (true) or out (false).
func set_active(on: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_amount, _amount(), strength if on else 0.0, fade_seconds)


## Fade the edges to `value` (0 = off, 1 = full) over fade_seconds.
func fade_to(value: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_amount, _amount(), value, fade_seconds)


func _amount() -> float:
	var shader_material := material as ShaderMaterial
	return shader_material.get_shader_parameter("amount") if shader_material else 0.0


func _set_amount(value: float) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material != null:
		shader_material.set_shader_parameter("amount", value)
	visible = value > 0.001


func _apply() -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	shader_material.set_shader_parameter("tint", tint)
	shader_material.set_shader_parameter("inner_radius", inner_radius)
	shader_material.set_shader_parameter("outer_radius", outer_radius)
