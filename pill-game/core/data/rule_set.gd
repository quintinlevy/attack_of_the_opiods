class_name RuleSet
extends Resource
## All the rule options for a match, in one Resource.
##
## Only the core logic (MatchController) reads this. Make a copy of the .tres to
## try a different rule variant without touching code.

## Bids always have one count per color. A raise may never lower a color's
## count and must raise at least one. That rule is fixed, so it has no setting.

@export_group("Wilds")
## When on, pills whose PillType has is_wild = true can each stand in for one
## missing pill of any color when a bid is checked.
## The wild PillType must also be listed in GameConfig.available_pill_types.
@export var wilds_enabled: bool = false

## How many points the winner of a challenge gets.
enum ScoringMode {
	## Always 1 point.
	ONE_POINT,
	## One point per pill on the table that round (3 players x 3 pills = 9 points).
	PILLS_ON_TABLE,
}

@export_group("Scoring")
@export var scoring_mode: ScoringMode = ScoringMode.PILLS_ON_TABLE
## First contender to reach this many points wins the match.
@export_range(1, 1000) var points_to_win: int = 30

@export_group("Sanity")
## Every contender starts the match with this much sanity.
@export_range(0, 100) var starting_sanity: int = 10
## Sanity can never go above this.
@export_range(1, 100) var max_sanity: int = 10
## Sanity regained at the end of each round by the winner of the challenge...
@export_range(0, 100) var sanity_regain_winner: int = 1
## ...and by everyone else (including the loser).
@export_range(0, 100) var sanity_regain_others: int = 2
## What players can spend sanity on. Each is a .tres in res://data/sanity/,
## where its cost can be edited.
@export var abilities: Array[SanityAbility] = []

@export_subgroup("Side effects")
## At or below this sanity, each of your pills may change color at the start
## of your bidding turn.
@export var pill_change_threshold: int = 4
## Chance (0 to 1) for EACH pill to change, when the above applies.
@export_range(0.0, 1.0) var pill_change_chance: float = 0.25
## At or below this sanity, you may black out and lose your bidding turn.
@export var blackout_threshold: int = 2
@export_range(0.0, 1.0) var blackout_chance: float = 0.4
## At or below this sanity, your answer to a bid may be forced on you
## (both choices become "Seems Legit", or both become "LIAR!").
@export var forced_answer_threshold: int = 2
@export_range(0.0, 1.0) var forced_answer_chance: float = 0.1

@export_group("Hand size")
## Pills each contender holds at the start of the match.
@export_range(1, 20) var starting_hand_size: int = 3
## Hands never grow past this.
@export_range(1, 20) var max_hand_size: int = 5
## Each time the leading score reaches one of these, every hand grows by 1 pill
## (from the next round on). Keep them in increasing order.
@export var hand_growth_thresholds: Array[int] = [8, 16]
