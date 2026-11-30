class_name Contender
extends RefCounted
## One seat at the table: the human player or a CPU.
##
## RefCounted = a plain object (not a Node). It never appears in the scene tree,
## so the rules can run and be tested without any 3D scene.

var id: int
var display_name: String
var is_cpu: bool
## This contender's hidden hand. Only they get to see it (until a reveal).
var pills: Array[PillType] = []
## Points won so far. First to RuleSet.points_to_win wins the match.
var score: int = 0
## Spent on abilities; low sanity causes side effects. See RuleSet "Sanity".
var sanity: int = 0


func _init(p_id: int, p_display_name: String, p_is_cpu: bool, p_sanity: int) -> void:
	id = p_id
	display_name = p_display_name
	is_cpu = p_is_cpu
	sanity = p_sanity


func pill_count() -> int:
	return pills.size()


## "Red, Red, Blue" style text, for debug printing.
func describe_pills() -> String:
	var names: PackedStringArray = []
	for pill in pills:
		names.append(pill.display_name)
	return ", ".join(names)
