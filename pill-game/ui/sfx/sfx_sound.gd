class_name SfxSound
extends Resource
## One sound effect and how it plays.

@export var stream: AudioStream
## Loudness, in dB (0 = as recorded, -6 = about half as loud).
@export_range(-40.0, 12.0, 0.5) var volume_db: float = 0.0
## 1 = normal, below 1 = lower and slower, above 1 = higher.
@export_range(0.1, 4.0, 0.01) var pitch: float = 1.0
## Each play picks a pitch up to this much above or below `pitch`
## (0.1 = ±10%).
@export_range(0.0, 1.0, 0.01) var pitch_variation: float = 0.0
