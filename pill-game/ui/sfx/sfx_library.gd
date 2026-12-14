class_name SfxLibrary
extends Resource
## Every sound effect in the game, by what it's for. The resource is
## data/sfx_library.tres; swap files or tweak loudness/pitch there.

## Moving the selection in any menu (title, pause, settings, seat boxes,
## the bid editor).
@export var menu_move: SfxSound
## Picking something in a menu with X.
@export var menu_select: SfxSound
## Each new pill popping into the HUD pill tray.
@export var tray_pop: SfxSound
## Each pill as it's eaten at the end of a round.
@export var eat_pop: SfxSound
## After the last pill is eaten.
@export var gulp: SfxSound
## A CPU's fist landing on the table ("LIAR!").
@export var fist_thump: SfxSound
## A CPU's body bursting.
@export var burst: SfxSound
## The cup lifting when the player looks at their own pills or peeks.
@export var peek_slide: SfxSound
## Leaving a menu with O (low Click).
@export var menu_back: SfxSound
## Picking a highlighted thing on the table with X (a CPU, a cup, the raise
## button).
@export var pick_target: SfxSound
## Anyone (player or CPU) saying "Seems legit" (Grunt, pitched up).
@export var grunt_legit: SfxSound
## Anyone (player or CPU) calling "LIAR!" (Grunt, pitched down).
@export var grunt_liar: SfxSound
## Each cup landing on the table (Desk_thump, quiet and pitched up; -16.5 dB
## is about 15% of full volume).
@export var cup_land: SfxSound
