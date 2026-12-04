@tool
class_name Seat
extends Node3D
## One place at the table, created by TableSeating. Its -Z axis faces the
## table center. It holds:
##   - pill_group: the pills in front of this seat
##   - character: the CPU sprite (null for the player's seat)
##   - camera_anchor: where the player's eyes are (player's seat only)
##   - cup: the cup hiding this seat's pills from the player's camera

var index: int = 0
var is_player: bool = false
var pill_group: PillGroup
var character: Node3D
var camera_anchor: Marker3D
var cup: Cup


## Everything at this seat the player can look at and select: the cup and
## the character. Selecting any of them means selecting this seat.
func get_highlightables() -> Array[Highlightable]:
	var found: Array[Highlightable] = []
	for owner_node: Node in [cup, character]:
		if owner_node == null:
			continue
		# Anywhere under it (a CPU's head is a child of its body).
		for child in owner_node.find_children("*", "Highlightable", true, false):
			found.append(child as Highlightable)
	return found
