@tool
class_name TableSeating
extends Node3D
## Arranges the seats evenly around the table: one for the player and one per
## CPU. Each seat gets a pill group on the table in front of it, a cup standing
## between those pills and the player's camera, CPU seats get a character
## sprite, and the player's camera is moved to the player's seat.
##
## Nothing is placed by hand: change a setting in the Inspector and everything
## is re-laid out, in the editor too (@tool). The seats are generated children
## and are not saved into the scene file.
##
## Place this node at the table's center (same X/Z as the Table).

signal seats_rebuilt

@export_group("Seats")
## Total seats: the player plus every CPU.
@export_range(2, 8) var seat_count: int = 3:
	set(value):
		seat_count = value
		_queue_rebuild()
## Which seat is the player's. The player's seat is always at the front (+Z).
@export_range(0, 7) var player_seat_index: int = 0:
	set(value):
		player_seat_index = value
		_queue_rebuild()
## How far each seat is from the table center.
@export_range(0.1, 10.0, 0.01) var seat_radius: float = 1.12:
	set(value):
		seat_radius = value
		_queue_rebuild()

@export_group("Table")
## The table mesh. Its size is read from its CylinderMesh, so the table's
## dimensions are never typed in twice.
@export var table: MeshInstance3D:
	set(value):
		table = value
		_queue_rebuild()
## Only used if no table is set (or it isn't a cylinder).
@export var fallback_table_radius: float = 1.0
@export var fallback_table_top: float = 0.16
## Table thickness used when there is no CylinderMesh table.
@export var fallback_table_height: float = 0.31

@export_group("Pills")
@export var pill_scene: PackedScene:
	set(value):
		pill_scene = value
		_queue_rebuild()
## Pills shown per seat (the game logic will drive this later).
@export_range(0, 20) var pills_per_seat: int = 3:
	set(value):
		pills_per_seat = value
		_queue_rebuild()
## How far in from the table's edge each seat's pills sit.
@export_range(0.0, 2.0, 0.01) var pill_inset: float = 0.2:
	set(value):
		pill_inset = value
		_queue_rebuild()
@export var pill_layout: PillGroup.Layout = PillGroup.Layout.ROW:
	set(value):
		pill_layout = value
		_queue_rebuild()
@export_range(0.0, 1.0, 0.005) var pill_spacing: float = 0.044:
	set(value):
		pill_spacing = value
		_queue_rebuild()
## Colors for the preview pills. Defaults to the game config's colors.
@export var config: GameConfig = preload("res://data/game_config.tres"):
	set(value):
		config = value
		_queue_rebuild()

@export_group("Cups")
## Stand a cup in front of each seat's pills, hiding them from the player.
@export var cups_enabled: bool = true:
	set(value):
		cups_enabled = value
		_queue_rebuild()
## The cup picture. Leave empty to use the Cup's placeholder (white Godot icon).
@export var cup_texture: Texture2D:
	set(value):
		cup_texture = value
		_queue_rebuild()
## Cup height in meters; the width follows the picture's shape.
@export_range(0.01, 2.0, 0.005) var cup_height: float = 0.25:
	set(value):
		cup_height = value
		_queue_rebuild()
## How far the cup stands from the center of the pills, toward the player.
@export_range(0.0, 1.0, 0.005) var cup_gap: float = 0.08:
	set(value):
		cup_gap = value
		_queue_rebuild()
## How high the player's own cup lifts at the end of a round, in meters.
## Lower than the CPUs' cups (Cup.lift_height) so it doesn't block the view.
@export_range(0.0, 2.0, 0.01) var player_cup_lift_height: float = 0.1:
	set(value):
		player_cup_lift_height = value
		_queue_rebuild()
## Moves each CPU's pills and cup this far toward the player's camera, in
## meters, so they sit a little closer on the table.
@export_range(0.0, 1.0, 0.005) var cpu_cup_toward_player: float = 0.1:
	set(value):
		cpu_cup_toward_player = value
		_queue_rebuild()
## 0 = the picture's own colors, 1 = shifted to white (placeholder look).
@export_range(0.0, 1.0, 0.01) var cup_whiten: float = 0.0:
	set(value):
		cup_whiten = value
		_queue_rebuild()

@export_group("Bid sign")
## The "Raise the bid?" sign, placed at the far end of the table from the player.
@export var bid_sign_scene: PackedScene:
	set(value):
		bid_sign_scene = value
		_queue_rebuild()
## How far in from the table's edge the sign stands.
@export_range(0.0, 2.0, 0.01) var bid_sign_inset: float = 0.15:
	set(value):
		bid_sign_inset = value
		_queue_rebuild()
## Height of the sign's center above the table top, in meters.
@export_range(0.0, 3.0, 0.01) var bid_sign_height: float = 0.3:
	set(value):
		bid_sign_height = value
		_queue_rebuild()

@export_group("Bid board")
## The whiteboard showing the current bid. It stands on the floor straight
## across from the player, a little behind the CPUs.
@export var bid_board_scene: PackedScene = preload("res://scenes/table/bid_board.tscn"):
	set(value):
		bid_board_scene = value
		_queue_rebuild()
## Distance from the table's center to the whiteboard, in meters.
@export_range(0.0, 10.0, 0.01) var bid_board_distance: float = 1.45:
	set(value):
		bid_board_distance = value
		_queue_rebuild()
## World height of the floor the whiteboard stands on (match the Room's floor).
@export_range(-5.0, 5.0, 0.01) var bid_board_floor_y: float = -0.8:
	set(value):
		bid_board_floor_y = value
		_queue_rebuild()

@export_group("Characters")
## The CPU character scene (a sprite).
@export var character_scene: PackedScene:
	set(value):
		character_scene = value
		_queue_rebuild()
## Stand each character so the bottom of its sprite lines up with the bottom
## of the table (plus character_feet_offset). Off: use character_height.
@export var character_feet_at_table_bottom: bool = true:
	set(value):
		character_feet_at_table_bottom = value
		_queue_rebuild()
## Moves the sprite's bottom up (+) or down (-) from the table's bottom.
@export_range(-2.0, 2.0, 0.01) var character_feet_offset: float = -0.3:
	set(value):
		character_feet_offset = value
		_queue_rebuild()
## Height of the character's center above the floor, used when
## character_feet_at_table_bottom is off.
@export_range(0.0, 5.0, 0.01) var character_height: float = 0.9:
	set(value):
		character_height = value
		_queue_rebuild()
## Extra distance behind the seat, so big sprites don't overlap the table.
@export_range(0.0, 5.0, 0.01) var character_setback: float = 0.6:
	set(value):
		character_setback = value
		_queue_rebuild()

@export_group("Player")
## The player's camera; it's moved to the player's seat.
@export var player_camera: Camera3D:
	set(value):
		player_camera = value
		_queue_rebuild()
## Eye height above the floor.
@export_range(0.0, 5.0, 0.01) var camera_height: float = 0.54:
	set(value):
		camera_height = value
		_queue_rebuild()

var _seats: Array[Seat] = []
var _rebuild_queued: bool = false


func _ready() -> void:
	rebuild()


func get_seats() -> Array[Seat]:
	return _seats


func get_seat(index: int) -> Seat:
	return _seats[index] if index >= 0 and index < _seats.size() else null


func get_player_seat() -> Seat:
	return get_seat(player_seat_index)


func rebuild() -> void:
	_rebuild_queued = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_seats.clear()

	var table_radius := _table_radius()
	var table_top := _table_top()
	for i in seat_count:
		var seat := Seat.new()
		seat.name = "Seat%d" % i
		seat.index = i
		seat.is_player = i == player_seat_index
		add_child(seat)
		_seats.append(seat)

		# Evenly spaced around the circle, counted from the player's seat at +Z.
		var angle := TAU * (i - player_seat_index) / seat_count
		seat.position = Vector3(sin(angle), 0.0, cos(angle)) * seat_radius
		# Turning by `angle` makes the seat's -Z axis point at the table center.
		seat.basis = Basis(Vector3.UP, angle)

		# Pills: on the table top, between the seat and the center.
		var group := PillGroup.new()
		group.name = "PillGroup"
		group.layout = pill_layout
		group.spacing = pill_spacing
		group.pill_count = pills_per_seat
		group.scatter_seed = i
		if config != null:
			group.pill_types = config.available_pill_types
		group.pill_scene = pill_scene
		# CPU pills are grey (hidden) unless the player peeks at one.
		group.set_hidden(not seat.is_player)
		group.position = Vector3(0.0, table_top - global_position.y,
				-(seat_radius - table_radius + pill_inset))
		seat.add_child(group)
		seat.pill_group = group

		if seat.is_player:
			var anchor := Marker3D.new()
			anchor.name = "CameraAnchor"
			anchor.position = Vector3(0.0, camera_height - global_position.y, 0.0)
			seat.add_child(anchor)
			seat.camera_anchor = anchor
		elif character_scene != null:
			var character := character_scene.instantiate() as Node3D
			seat.add_child(character)
			character.position = Vector3(0.0, _character_center_y(character) - global_position.y, character_setback)
			seat.character = character

	randomize_heads()
	_place_cups()
	_place_bid_sign(table_radius, table_top)
	_place_bid_board()
	_place_camera()
	seats_rebuilt.emit()


## Give every CPU a random head, never the same head twice while there are
## enough heads to go round. Call this whenever a new game starts.
func randomize_heads() -> void:
	var characters: Array[CpuCharacter] = []
	for seat in _seats:
		if seat.character is CpuCharacter:
			characters.append(seat.character as CpuCharacter)
	if characters.is_empty() or Engine.is_editor_hint():
		return  # In the editor, CPUs keep the head set in cpu.tscn.
	var heads := characters[0].head_textures.duplicate()
	heads.shuffle()
	for i in characters.size():
		if not heads.is_empty():
			characters[i].set_head(heads[i % heads.size()])


## Stand a cup between each pill pile and the player's eyes, facing the player.
## Done after every seat exists, because it needs the player's camera anchor.
func _place_cups() -> void:
	if not cups_enabled:
		return
	var player_seat := get_player_seat()
	if player_seat == null or player_seat.camera_anchor == null:
		return
	var eye := player_seat.camera_anchor.global_position
	for seat in _seats:
		var pile := seat.pill_group
		if pile == null:
			continue
		var cup := Cup.new()
		cup.name = "Cup"
		if cup_texture != null:
			cup.cup_texture = cup_texture
		cup.cup_height = cup_height
		cup.whiten = cup_whiten
		if seat.is_player:
			cup.lift_height = player_cup_lift_height
		seat.add_child(cup)
		seat.cup = cup
		# Flat direction from the pills toward the player's eyes.
		var to_eye := eye - pile.global_position
		to_eye.y = 0.0
		if to_eye.length_squared() < 0.0001:
			to_eye = seat.global_basis.z  # straight back toward the seat
		to_eye = to_eye.normalized()
		if not seat.is_player:
			pile.global_position += to_eye * cpu_cup_toward_player
		# Turn the pile to face the player too, so its row stays side-on to
		# the player's view and the whole row fits behind the cup.
		pile.global_rotation = Vector3(0.0, atan2(to_eye.x, to_eye.z), 0.0)
		cup.global_position = pile.global_position + to_eye * cup_gap
		# A sprite's picture faces its +Z side, so turn +Z toward the player.
		cup.global_rotation = Vector3(0.0, atan2(to_eye.x, to_eye.z), 0.0)


## The sign stands on the table's far edge, straight across from the player.
func _place_bid_sign(table_radius: float, table_top: float) -> void:
	if bid_sign_scene == null:
		return
	var sign_node := bid_sign_scene.instantiate() as Node3D
	sign_node.name = "BidSign"
	add_child(sign_node)
	var across := Vector3(0.0, 0.0, -1.0)  # the player always sits at +Z
	sign_node.position = across * (table_radius - bid_sign_inset)
	sign_node.global_position.y = table_top + bid_sign_height
	# Facing +Z = facing the player's seat (in the game it keeps turning
	# toward the camera).
	sign_node.rotation.y = 0.0


## The whiteboard stands on the floor straight across from the player.
func _place_bid_board() -> void:
	if bid_board_scene == null:
		return
	var board := bid_board_scene.instantiate() as Node3D
	board.name = "BidBoard"
	add_child(board)
	var across := Vector3(0.0, 0.0, -1.0)  # the player always sits at +Z
	board.position = across * bid_board_distance
	board.global_position.y = bid_board_floor_y
	board.rotation.y = 0.0
	# A picture button (the default) goes onto the whiteboard and turns with it.
	var sign_node := get_node_or_null("BidSign") as BidSign
	if sign_node != null and sign_node.button_texture != null and board is BidBoard:
		sign_node.face_camera = false
		sign_node.pixel_size = (board as BidBoard).meters_per_pixel / maxi(1, sign_node.button_upscale)
		(board as BidBoard).place_on_board(sign_node, sign_node.button_center_px)


## Move the player's camera to the player's seat, looking at the table center.
func _place_camera() -> void:
	var seat := get_player_seat()
	if player_camera == null or seat == null or seat.camera_anchor == null:
		return
	# In the editor the camera's script isn't running (it's not a @tool
	# script), so just move it there; in the game, let it re-center itself.
	if not Engine.is_editor_hint() and player_camera.has_method("place_at"):
		player_camera.place_at(seat.camera_anchor.global_transform)
	else:
		player_camera.global_transform = seat.camera_anchor.global_transform


func _table_radius() -> float:
	if table != null and table.mesh is CylinderMesh:
		return (table.mesh as CylinderMesh).top_radius * table.scale.x
	return fallback_table_radius


## Height of the table's top surface, in world space.
func get_table_top() -> float:
	return _table_top()


## The table's radius, in meters.
func get_table_radius() -> float:
	return _table_radius()


## Height of the table's top surface, in world space.
func _table_top() -> float:
	if table != null and table.mesh is CylinderMesh and table.is_inside_tree():
		return table.global_position.y + (table.mesh as CylinderMesh).height / 2.0 * table.scale.y
	return fallback_table_top


## World height for a character's center: either character_height, or so that
## the bottom of its sprite meets the bottom of the table.
func _character_center_y(character: Node3D) -> float:
	if not character_feet_at_table_bottom or not character is SpriteBase3D:
		return character_height
	var sprite := character as SpriteBase3D
	# Sprite rect in pixels, y pointing down; its lowest edge is the rect's end.
	var bottom := -sprite.get_item_rect().end.y * sprite.pixel_size * sprite.scale.y
	return _table_bottom() + character_feet_offset - bottom


## Height of the table's bottom surface, in world space.
func _table_bottom() -> float:
	if table != null and table.mesh is CylinderMesh and table.is_inside_tree():
		return table.global_position.y - (table.mesh as CylinderMesh).height / 2.0 * table.scale.y
	return fallback_table_top - fallback_table_height


func _queue_rebuild() -> void:
	if _rebuild_queued or not is_inside_tree():
		return
	_rebuild_queued = true
	rebuild.call_deferred()
