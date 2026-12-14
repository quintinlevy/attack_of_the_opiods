class_name CpuBodyLook
extends Resource
## How a CPU's body looks as its score grows. One shared file
## (data/cpu_body_look.tres) that every CpuCharacter reads.
##
## Stages, from the CPU's score:
##   DEFAULT  score below `larger_from_score`
##   LARGER   from `larger_from_score`   (belt shakes lightly)
##   LARGEST  from `largest_from_score`  (belt shakes hard, in a small space)
##   BURST    the CPU won the match (RuleSet.points_to_win): one picture,
##            no belt.
## Each stage except BURST is a body picture with a belt picture drawn on top.
## The pictures already grow, so nothing is scaled.

enum Stage { DEFAULT, LARGER, LARGEST, BURST }

@export_group("Score thresholds")
## Score at which the body becomes LARGER.
@export_range(0, 1000) var larger_from_score: int = 16
## Score at which the body becomes LARGEST.
@export_range(0, 1000) var largest_from_score: int = 31

@export_group("Pictures")
@export var default_body: Texture2D = preload("res://assets/CPU/body/default/CPU_body_default.png")
@export var default_belt: Texture2D = preload("res://assets/CPU/body/default/CPU_body_default_belts.png")
@export var larger_body: Texture2D = preload("res://assets/CPU/body/larger/CPU_body_larger.png")
@export var larger_belt: Texture2D = preload("res://assets/CPU/body/larger/CPU_body_larger_belts.png")
@export var largest_body: Texture2D = preload("res://assets/CPU/body/largest/CPU_body_largest.png")
@export var largest_belt: Texture2D = preload("res://assets/CPU/body/largest/CPU_body_largest_belts.png")
## The body shown when the CPU wins (no belt).
@export var burst_body: Texture2D = preload("res://assets/CPU/body/burst/CPU_body_burst_w_arms.png")

@export_group("Belt shake")
## How far the belt jitters at LARGER, in meters.
@export_range(0.0, 0.1, 0.0005) var larger_shake_amount: float = 0.003
## Seconds between jitter steps at LARGER (bigger = calmer).
@export_range(0.005, 1.0, 0.005) var larger_shake_step_seconds: float = 0.08
## How far the belt jitters at LARGEST, in meters (kept small).
@export_range(0.0, 0.1, 0.0005) var largest_shake_amount: float = 0.006
## Seconds between jitter steps at LARGEST (smaller = more violent).
@export_range(0.005, 1.0, 0.005) var largest_shake_step_seconds: float = 0.02
## How far in front of the body the belt is drawn, in meters (behind the head).
@export_range(0.0, 0.05, 0.0005) var belt_forward_offset: float = 0.005


## The stage for a CPU with this score (BURST is only for a match win).
@export_group("Burst cloth")
## When a body bursts, white cloth scraps fly off it. Turn off here.
@export var burst_cloth_enabled: bool = true
@export_range(0, 200) var burst_cloth_count: int = 30
## Size of one scrap, in meters (random between min and max, per side).
@export var burst_cloth_size_min: Vector2 = Vector2(0.1, 0.07)
@export var burst_cloth_size_max: Vector2 = Vector2(0.24, 0.16)
## Launch speed, in meters per second (random between min and max).
@export_range(0.0, 10.0, 0.05) var burst_cloth_speed_min: float = 1.2
@export_range(0.0, 10.0, 0.05) var burst_cloth_speed_max: float = 3.0
## Extra upward push, in meters per second.
@export_range(0.0, 10.0, 0.05) var burst_cloth_lift: float = 0.8
@export_range(0.0, 20.0, 0.1) var burst_cloth_gravity: float = 2.5
## Air drag: how fast scraps slow down (higher = floatier, cloth-like).
@export_range(0.0, 10.0, 0.1) var burst_cloth_drag: float = 1.6
## How long each scrap lives, in seconds (random between min and max).
@export_range(0.05, 10.0, 0.05) var burst_cloth_life_min: float = 0.9
@export_range(0.05, 10.0, 0.05) var burst_cloth_life_max: float = 1.6
## Spin, in turns per second (max), and how fast scraps flap.
@export_range(0.0, 10.0, 0.1) var burst_cloth_spin: float = 1.5
@export_range(0.0, 30.0, 0.5) var burst_cloth_flap_speed: float = 9.0
@export var burst_cloth_color: Color = Color(1, 1, 1, 1)
## Edge line around each scrap (like the game's black outlines), so white
## scraps show against white bodies. Alpha 0 = no edge.
@export var burst_cloth_edge_color: Color = Color(0, 0, 0, 1)
## Edge thickness compared to the scrap (0.1 = a tenth of its short side).
@export_range(0.0, 0.5, 0.01) var burst_cloth_edge: float = 0.1
## Where on the body they burst from, relative to its center (meters, +y up).
@export var burst_cloth_origin: Vector3 = Vector3(0.0, -0.1, 0.15)
## How spread out the starting points are, in meters.
@export_range(0.0, 1.0, 0.01) var burst_cloth_spread: float = 0.2


func stage_for(score: int, won_match: bool = false) -> Stage:
	if won_match:
		return Stage.BURST
	if score >= largest_from_score:
		return Stage.LARGEST
	if score >= larger_from_score:
		return Stage.LARGER
	return Stage.DEFAULT


func body_for(stage: Stage) -> Texture2D:
	match stage:
		Stage.LARGER: return larger_body
		Stage.LARGEST: return largest_body
		Stage.BURST: return burst_body
	return default_body


## The belt for a stage (null for BURST).
func belt_for(stage: Stage) -> Texture2D:
	match stage:
		Stage.LARGER: return larger_belt
		Stage.LARGEST: return largest_belt
		Stage.BURST: return null
	return default_belt
