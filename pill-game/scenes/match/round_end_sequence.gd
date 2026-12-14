class_name RoundEndSequence
extends Node
## The end-of-round sequence that plays after the player presses Continue,
## before the next round starts. It runs these steps one after another:
##
##   1. eat_start    the winner gets ready to eat (CPU: eat head)
##   2. shake        every pill on the table shakes
##   3. fly          every pill flies into the winner and disappears
##   4. eat_end      the winner finishes eating (CPU: back to its own head)
##   5. cups_fall    the cups drop back over the (now empty) table
##
## TableMatchView makes one and calls `await play(winner)`. While it plays,
## is_playing() is true and the Continue box and other input wait.
## Timings come from `settings` (an EatAnimation resource).
##
## Done so far: a CPU winner eats (eat head, shake, fly into its mouth and
## behind its head) or the player eats (pills fly under and past the
## camera), the cups drop and rattle on landing, and the 2D tray shakes,
## shrinks and pops the new pills in, and vacuum specks rush into the eater
## from eat_start until the last pill is in (VacuumEffect).

## Emitted as each step begins (for debugging and tests).
signal step_started(step: StringName)
signal finished

var settings: EatAnimation
## Set by TableMatchView.
var match_view: TableMatchView
## Print each step to the output (handy while building the animation).
var print_steps: bool = false

var _playing: bool = false
var _vacuum: VacuumEffect


func is_playing() -> bool:
	return _playing


## Play the whole sequence for `winner` (null = nobody eats, only the cups
## drop). Await it; it returns when the table is ready for the next round.
func play(winner: Contender) -> void:
	if _playing:
		return
	_playing = true
	if settings == null or not settings.enabled:
		await _cups_fall()
	else:
		await _wait(settings.pause_before_seconds)
		if winner != null:
			await _run(&"eat_start", _eat_start.bind(winner))
			await _run(&"shake", _shake.bind(winner))
			await _run(&"fly", _fly.bind(winner))
			await _run(&"eat_end", _eat_end.bind(winner))
			await _wait(settings.pause_after_eating_seconds)
		await _run(&"cups_fall", _cups_fall)
		await _wait(settings.pause_after_cups_seconds)
	_playing = false
	finished.emit()


func _run(step: StringName, action: Callable) -> void:
	if print_steps:
		print("[RoundEndSequence] ", step)
	step_started.emit(step)
	await action.call()


# --- Steps ----------------------------------------------------------------------

## A CPU winner switches to its eat head, and the vacuum specks start
## rushing into the eater.
func _eat_start(winner: Contender) -> void:
	var cpu := _cpu_of(winner)
	if cpu != null:
		cpu.set_eating(true)
	if settings.vacuum_enabled:
		var points := _eat_points(winner)
		if not points.is_empty():
			if _vacuum == null:
				_vacuum = VacuumEffect.new()
				_vacuum.name = "Vacuum"
				_vacuum.top_level = true
				add_child(_vacuum)
			_vacuum.settings = settings
			var to_table: Vector3 = match_view.seating.global_position - points[0]
			to_table.y = 0.0
			_vacuum.start(points[0], to_table)


## Every pill on the table jitters in place for shake_seconds, and so do the
## pill icons in the bottom-left tray.
func _shake(_winner: Contender) -> void:
	var tray := get_tray()
	if tray != null:
		tray.shake_icons(settings.shake_seconds, settings.tray_shake_amount_px, settings.shake_step_seconds)
	var pills := _all_pills()
	var rest: Array[Vector3] = []
	for pill in pills:
		rest.append(pill.position)
	var elapsed := 0.0
	var step_left := 0.0
	while elapsed < settings.shake_seconds:
		var delta := get_process_delta_time()
		step_left -= delta
		if step_left <= 0.0:
			step_left = settings.shake_step_seconds
			for i in pills.size():
				if is_instance_valid(pills[i]):
					var jitter := Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1))
					pills[i].position = rest[i] + jitter * settings.shake_amount
		await get_tree().process_frame
		elapsed += delta
	for i in pills.size():
		if is_instance_valid(pills[i]):
			pills[i].position = rest[i]


## Every pill on the table flies in an arc to the winner and disappears,
## shrinking on the way, one after another (fly_stagger_seconds apart).
## A CPU: into its mouth, then behind its head. The player: to a point just
## below the camera (so the pills leave the bottom of the screen and never
## hit the view), then on behind the camera.
func _fly(winner: Contender) -> void:
	var tray := get_tray()
	if tray != null:
		tray.shrink_icons(settings.tray_shrink_seconds, settings.tray_shrink_stagger_seconds)
	var points := _eat_points(winner)
	if points.is_empty():
		await _wait(settings.fly_seconds)
		return
	var mouth: Vector3 = points[0]
	var behind: Vector3 = points[1]
	var pills := _all_pills()
	pills.shuffle()
	var last: Tween = null
	for i in pills.size():
		last = _fly_one(pills[i], mouth, behind, i * settings.fly_stagger_seconds)
	if last != null and last.is_valid():
		await last.finished
	if not pills.is_empty():
		Sfx.play(self, &"gulp")
	if _vacuum != null:
		_vacuum.stop()


## Where the winner's pills go: [mouth, behind]. A CPU: its eat mouth, then
## behind its head (away from the camera). The player: a point just below
## the camera (so the pills leave the bottom of the screen and never hit the
## view), then behind the camera. Empty if there's nowhere to go.
func _eat_points(winner: Contender) -> Array[Vector3]:
	var camera := get_viewport().get_camera_3d()
	var cpu := _cpu_of(winner)
	if cpu != null:
		var mouth := cpu.get_mouth_position()
		var away := Vector3.FORWARD
		if camera != null:
			away = (mouth - camera.global_position).normalized()
		return [mouth, mouth + away * settings.behind_head_depth]
	if winner != null and camera != null:
		# Flat direction from the camera toward the table's middle.
		var to_table := match_view.seating.global_position - camera.global_position
		to_table.y = 0.0
		to_table = to_table.normalized() if to_table.length_squared() > 0.0001 else -camera.global_basis.z
		var below := camera.global_position + Vector3.DOWN * settings.player_below_camera
		return [below + to_table * settings.player_in_front_of_camera, below - to_table * settings.player_behind_camera]
	return []


func _fly_one(pill: Pill, mouth: Vector3, behind: Vector3, delay: float) -> Tween:
	var start := pill.global_position
	var start_scale := pill.scale
	var arc_top := (start + mouth) / 2.0 + Vector3.UP * settings.fly_arc_height
	var share := settings.fly_to_mouth_share
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(t: float) -> void:
		if not is_instance_valid(pill):
			return
		if t < share:
			# Curve from the table up and into the mouth.
			var u := t / share
			pill.global_position = start.lerp(arc_top, u).lerp(arc_top.lerp(mouth, u), u)
		else:
			# Short straight dive from the mouth to behind the head.
			pill.global_position = mouth.lerp(behind, (t - share) / (1.0 - share))
		pill.scale = start_scale * lerpf(1.0, settings.end_scale, t * t)
	, 0.0, 1.0, settings.fly_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if is_instance_valid(pill):
			pill.visible = false
		Sfx.play(self, &"eat_pop"))
	return tween


## A CPU winner goes back to its own head, and its body grows to match its
## new score (or bursts, if that win ended the match).
func _eat_end(winner: Contender) -> void:
	var cpu := _cpu_of(winner)
	if cpu != null:
		cpu.set_eating(false)
		match_view.update_body(winner)


## Drop every cup back onto the table, one after another, each rattling as
## it lands. (Sequence turned off: the old smooth lowering.)
func _cups_fall() -> void:
	var last: Tween = null
	var i := 0
	for seat in match_view.seating.get_seats():
		if seat.cup == null:
			continue
		if settings == null or not settings.enabled:
			last = seat.cup.set_lifted(false)
		else:
			last = seat.cup.drop(settings.cup_fall_seconds, settings.cup_land_shake_seconds,
					settings.cup_land_shake_amount, i * settings.cup_fall_stagger_seconds)
		i += 1
	if last != null and last.is_valid():
		await last.finished


## The new round's pill icons pop into the tray one by one (call after the
## next round has dealt).
func pop_in_tray() -> void:
	var tray := get_tray()
	if tray == null:
		return
	if settings == null or not settings.enabled:
		return
	tray.pop_in(settings.tray_pop_seconds, settings.tray_pop_stagger_seconds, settings.tray_pop_overshoot)


func get_tray() -> PillTray:
	return get_tree().get_first_node_in_group("pill_tray") as PillTray


func _all_pills() -> Array[Pill]:
	var pills: Array[Pill] = []
	for seat in match_view.seating.get_seats():
		if seat.pill_group != null:
			pills.append_array(seat.pill_group.get_pills())
	return pills


func _cpu_of(contender: Contender) -> CpuCharacter:
	if contender == null or not contender.is_cpu:
		return null
	var seat := match_view.seat_for(contender)
	return seat.character as CpuCharacter if seat != null else null


func _wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
