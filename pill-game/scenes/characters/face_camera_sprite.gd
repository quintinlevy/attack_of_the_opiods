class_name FaceCameraSprite
extends Sprite3D
## A sprite that stands upright and turns to face the camera's POSITION
## (where the player sits), not the direction the camera is looking.
##
## Godot's built-in billboard modes match the camera's viewing angle, so a
## sprite seemed to turn whenever you looked around. This script turns the
## sprite only around its vertical axis, toward the camera itself, so looking
## around never changes which way the characters face.

## Turn this off to leave the sprite's rotation alone.
@export var face_camera: bool = true
## What to face. Leave empty to use whichever camera is currently active.
@export var target: Node3D


func _process(_delta: float) -> void:
	if not face_camera:
		return
	var look_at_node: Node3D = target if target != null else get_viewport().get_camera_3d()
	if look_at_node == null:
		return
	# Direction to the camera, flattened so the sprite never tilts up or down.
	var to_camera := look_at_node.global_position - global_position
	to_camera.y = 0.0
	if to_camera.length_squared() < 0.0001:
		return
	# A Sprite3D's picture faces its +Z side, so turn +Z toward the camera.
	global_rotation.y = atan2(to_camera.x, to_camera.z)
