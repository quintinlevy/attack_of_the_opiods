@tool
class_name Pill
extends MeshInstance3D
## One pill on the table. Visual only: it knows its PillType so it can color
## itself, but it holds no game logic.

## Color shown when the pill is hidden (e.g. an opponent's pill before a reveal).
@export var hidden_color: Color = Color(0.25, 0.25, 0.25)

## Look for a pill shown in its color (colored glass). Leave empty for a
## plain flat color.
@export var glass_shader: Shader = preload("res://scenes/pills/pill_glass.gdshader")
## Look used instead of `hidden_color` while `static_on` (TV static).
@export var static_shader: Shader = preload("res://scenes/pills/pill_static.gdshader")

var pill_type: PillType
var is_hidden: bool = false
## While hidden, show TV static instead of plain grey (used during a peek).
var static_on: bool = false


## Show this pill as `type` (its color comes from the PillType resource).
func apply_type(type: PillType) -> void:
	pill_type = type
	_update_look()


## Hidden pills are drawn in `hidden_color` so their real color can't be seen.
func set_hidden(hidden: bool) -> void:
	is_hidden = hidden
	_update_look()


## Hidden pills show TV static instead of plain grey while this is on.
func set_static(on: bool) -> void:
	static_on = on
	_update_look()


func _update_look() -> void:
	if is_hidden and static_on and static_shader != null:
		var static_material := ShaderMaterial.new()
		static_material.shader = static_shader
		static_material.set_shader_parameter("base_color", hidden_color)
		material_override = static_material
		set_instance_shader_parameter("seed", randf())
		return
	if not is_hidden and pill_type != null and glass_shader != null:
		var glass := ShaderMaterial.new()
		glass.shader = glass_shader
		glass.set_shader_parameter("glass_color", pill_type.color)
		material_override = glass
		return
	# Each pill gets its own small material so pills can differ in color.
	var material := StandardMaterial3D.new()
	if is_hidden or pill_type == null:
		material.albedo_color = hidden_color
	else:
		material.albedo_color = pill_type.color
	material_override = material
