class_name Sfx
extends RefCounted
## Plays sound effects from the SfxLibrary: Sfx.play(self, &"tray_pop").
## Volume follows Settings (Master × SFX; 0 = silent). Each sound gets its
## own short-lived player under the root, so it keeps playing through scene
## changes and overlapping sounds don't cut each other off.

const LIBRARY_PATH := "res://data/sfx_library.tres"

static var _library: SfxLibrary


## Play the sound named `id` (a SfxLibrary property). `pitch_scale` and
## `volume_offset_db` adjust it on top of the library's settings.
static func play(from: Node, id: StringName, pitch_scale: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	if _library == null:
		_library = load(LIBRARY_PATH) as SfxLibrary
	if _library == null or not id in _library:
		return
	var sound := _library.get(id) as SfxSound
	if sound == null or sound.stream == null:
		return
	var level := GameSettings.master_volume * GameSettings.sfx_volume
	if level <= 0.0001:
		return
	var player := AudioStreamPlayer.new()
	player.stream = sound.stream
	player.volume_db = sound.volume_db + volume_offset_db + linear_to_db(level)
	var wobble := randf_range(-sound.pitch_variation, sound.pitch_variation)
	player.pitch_scale = maxf(0.05, sound.pitch * pitch_scale * (1.0 + wobble))
	from.get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
