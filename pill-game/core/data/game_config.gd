class_name GameConfig
extends Resource
## Top-level match settings. The match reads everything from here, so tuning
## the game means editing res://data/game_config.tres in the Inspector.

@export_group("Players")
@export_range(1, 8) var cpu_count: int = 2
@export var player_name: String = "You"
## %d is replaced by the CPU's number (1, 2, 3...). CpuProfile names will replace this later.
@export var cpu_name_format: String = "CPU %d"

@export_group("Pills")
## The pill colors in play. Each pill is drawn at random from this list.
@export var available_pill_types: Array[PillType] = []

@export_group("Rules")
@export var rules: RuleSet

@export_group("Debug")
## 0 = a different shuffle every run. Any other number = the exact same shuffle
## every run, which is handy for reproducing a bug.
@export var rng_seed: int = 0
