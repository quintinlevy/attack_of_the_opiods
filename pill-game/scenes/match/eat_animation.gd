class_name EatAnimation
extends Resource
## Timings and distances for the end-of-round sequence that plays after the
## player presses Continue: the round's winner eats every pill on the table,
## then the cups drop back down and the next round starts.
## One shared file (data/eat_animation.tres) so the whole sequence is tuned
## in one place. RoundEndSequence reads it.

## Turn the whole sequence off (Continue goes straight to the next round,
## with the cups dropping as before).
@export var enabled: bool = true

@export_group("Timing")
## Short pause after Continue before anything moves, in seconds.
@export_range(0.0, 3.0, 0.01) var pause_before_seconds: float = 0.15
## How long the pills shake before they fly, in seconds.
@export_range(0.0, 3.0, 0.01) var shake_seconds: float = 0.5
## How long each pill takes to fly into the eater, in seconds.
@export_range(0.05, 3.0, 0.01) var fly_seconds: float = 0.6
## Short pause after the last pill is eaten, before the cups drop, in seconds.
@export_range(0.0, 3.0, 0.01) var pause_after_eating_seconds: float = 0.2
## Short pause after the cups land, before the next round starts, in seconds.
@export_range(0.0, 3.0, 0.01) var pause_after_cups_seconds: float = 0.2

@export_group("Shake")
## How far each pill jitters while shaking, in meters.
@export_range(0.0, 0.1, 0.0005) var shake_amount: float = 0.006
## Seconds between jitter steps (smaller = faster shake).
@export_range(0.01, 0.5, 0.005) var shake_step_seconds: float = 0.03

@export_group("Fly")
## Seconds between one pill starting to fly and the next.
@export_range(0.0, 1.0, 0.005) var fly_stagger_seconds: float = 0.06
## How high the pills arc on the way to the mouth, in meters.
@export_range(0.0, 2.0, 0.01) var fly_arc_height: float = 0.25
## Share of the flight spent getting to the mouth; the rest is the short
## dive behind the head, where the pill disappears.
@export_range(0.1, 1.0, 0.01) var fly_to_mouth_share: float = 0.8
## How far behind the head's picture the pills end up, in meters (away from
## the camera), so they vanish behind the sprite.
@export_range(0.0, 1.0, 0.01) var behind_head_depth: float = 0.2
## Pill size when it reaches the end of its flight (1 = full size).
@export_range(0.0, 1.0, 0.01) var end_scale: float = 0.2

@export_group("Cups")
## How long a cup takes to fall back onto the table, in seconds.
@export_range(0.01, 2.0, 0.01) var cup_fall_seconds: float = 0.22
## Seconds between one cup falling and the next (0 = all at once).
@export_range(0.0, 1.0, 0.01) var cup_fall_stagger_seconds: float = 0.07
## How long a cup rattles after it lands, in seconds.
@export_range(0.0, 2.0, 0.01) var cup_land_shake_seconds: float = 0.3
## How far a cup rattles side to side on landing, in meters.
@export_range(0.0, 0.1, 0.001) var cup_land_shake_amount: float = 0.012

@export_group("2D tray")
## How far the bottom-left pill icons rattle while the pills shake, in pixels.
@export_range(0.0, 20.0, 0.5) var tray_shake_amount_px: float = 3.0
## How long each icon takes to shrink away once the pills start flying.
@export_range(0.01, 2.0, 0.01) var tray_shrink_seconds: float = 0.25
## Seconds between one icon shrinking and the next.
@export_range(0.0, 1.0, 0.01) var tray_shrink_stagger_seconds: float = 0.06
## How long each new icon's pop (grow past full size, settle back) takes.
@export_range(0.01, 2.0, 0.01) var tray_pop_seconds: float = 0.2
## Seconds between one new icon popping in and the next.
@export_range(0.0, 1.0, 0.01) var tray_pop_stagger_seconds: float = 0.09
## How big an icon gets at the top of its pop (1 = full size).
@export_range(1.0, 3.0, 0.05) var tray_pop_overshoot: float = 1.3

@export_group("Player eats")
## When the player wins, the pills fly to a point this far below the camera,
## in meters, so they leave the bottom of the screen instead of hitting it.
@export_range(0.0, 2.0, 0.01) var player_below_camera: float = 0.35
## How far in front of the camera (toward the table) that point is, in meters.
@export_range(-1.0, 1.0, 0.01) var player_in_front_of_camera: float = 0.12
## How far behind the camera the pills end up, in meters.
@export_range(0.0, 3.0, 0.01) var player_behind_camera: float = 0.5

@export_group("Vacuum")
## Streaks rushing into the eater while the pills shake and fly.
@export var vacuum_enabled: bool = true
## How many streaks appear per second.
@export_range(0.0, 500.0, 1.0) var vacuum_rate: float = 60.0
## How long each streak takes to reach the eater, in seconds.
@export_range(0.05, 3.0, 0.01) var vacuum_speck_seconds: float = 0.45
## Streaks start between these distances from the eater, in meters.
@export_range(0.0, 5.0, 0.01) var vacuum_radius_min: float = 0.4
@export_range(0.0, 5.0, 0.01) var vacuum_radius_max: float = 0.9
## How strongly streaks come from the table's side of the eater
## (0 = from all around).
@export_range(0.0, 5.0, 0.05) var vacuum_table_bias: float = 1.2
## Size of one streak when it appears, in meters.
@export_range(0.005, 1.0, 0.005) var vacuum_streak_length: float = 0.12
@export_range(0.001, 0.2, 0.001) var vacuum_streak_width: float = 0.014
## Streak color; alpha is how solid it gets.
@export var vacuum_color: Color = Color(0.55, 0.72, 0.98, 0.9)
