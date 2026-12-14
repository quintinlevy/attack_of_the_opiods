class_name GameSettings
extends RefCounted
## The player's settings for this run of the game (kept while scenes change).
## Nothing reads them yet: volumes and Sheriff Mode get hooked up later.
## Volumes go from 0 (off) to 1 (full).

static var master_volume: float = 1.0
static var music_volume: float = 1.0
static var sfx_volume: float = 1.0
## What it does is still to be decided by the human. Default off.
static var sheriff_mode: bool = false
