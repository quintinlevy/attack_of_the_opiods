class_name SanityAbility
extends Resource
## Something a contender can spend sanity on during their bidding turn.
##
## This is a base class: each ability (Peek, Re-roll, Swap) is a small script
## that extends it and overrides apply(). Each one also has a .tres file in
## res://data/sanity/ where its name and cost are edited in the Inspector.
## To add a new ability: write a new script extending SanityAbility, make a
## .tres from it, and add it to RuleSet.abilities.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Sanity spent to use this ability.
@export_range(0, 100) var cost: int = 1
## True if the ability is aimed at an opponent (Peek, Swap).
@export var needs_target: bool = false


## Do the ability's effect. MatchController has already checked the cost and
## the target, and taken the sanity. Return a short line for the log that is
## safe for everyone to read.
func apply(_m: MatchController, _user: Contender, _target: Contender) -> String:
	return ""
