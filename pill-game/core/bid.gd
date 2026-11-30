class_name Bid
extends RefCounted
## A claim about the whole table, with one count per pill color:
## "there are at least counts[0] of pill_types[0], AND at least counts[1] of
## pill_types[1], ..." counting everyone's hands.
##
## Example with colors (Red, Blue, Green, Yellow): counts = [0, 2, 3, 0]
## means "at least 2 Blue and at least 3 Green".

## The colors you can bid on, in a fixed order. counts[i] goes with pill_types[i].
var pill_types: Array[PillType] = []
var counts: Array[int] = []
var bidder: Contender


func _init(p_pill_types: Array[PillType], p_counts: Array[int], p_bidder: Contender) -> void:
	pill_types = p_pill_types
	# duplicate() so later changes to the caller's array can't alter this bid.
	counts = p_counts.duplicate()
	bidder = p_bidder


## Sum of all counts, i.e. how many pills the bid claims in total.
func total() -> int:
	var sum := 0
	for count in counts:
		sum += count
	return sum


## "2 Blue + 3 Green" style text. Colors with a count of 0 are left out.
func describe() -> String:
	var parts: PackedStringArray = []
	for i in counts.size():
		if counts[i] > 0:
			parts.append("%d %s" % [counts[i], pill_types[i].display_name])
	return " + ".join(parts) if not parts.is_empty() else "(nothing)"
