class_name PillType
extends Resource
## One kind of pill, like one face of a die in Liar's Dice.
##
## This is a Resource: a chunk of data saved as a .tres file and edited in the
## Inspector. To add a new pill color, create a new .tres from this script in
## res://data/pill_types/. No code changes needed.

## Short unique name used by code and save data, e.g. &"red".
@export var id: StringName
## Name shown to the player, e.g. "Red".
@export var display_name: String = ""
## Color used to tint the pill mesh.
@export var color: Color = Color.WHITE
## Picture used for this pill in the UI (bid board, pill tray). Without one,
## a rounded bar in `color` is drawn instead.
@export var icon: Texture2D
## Wild pills can stand in for any color, but only when the RuleSet turns wilds on.
## Bids never include a count for the wild color itself.
@export var is_wild: bool = false
