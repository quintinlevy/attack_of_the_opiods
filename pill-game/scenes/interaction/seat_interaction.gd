class_name SeatInteraction
extends Node
## Lets the player select a seat by looking at it and pressing select (X):
##   - a CPU, or that CPU's cup (both mean the same CPU), opens a box beside
##     the CPU with: Peek at a pill, Swap pill cups, Back;
##   - your own cup opens a box over it with: Reroll all pills, Look at pills, Back.
## While a box is open the camera can't turn, the selection stays outlined,
## and the stick moves through the options instead. Back (or O) closes it.
##
## "Look at pills" lifts your cup and zooms the camera in on your pills, with a
## "Done" box; Done (or O) lowers the cup and gives the camera back.
## "Peek at a pill" on a CPU does the same with that CPU's cup and pills, but
## only one random pill shows its color (the rest stay grey): the pill turns
## to its color under the cup, then the cup lifts; X or O lowers the cup and
## only then does the pill turn grey again. This only runs for the player's
## own peeks: CPUs peeking never touch the table.
## "Swap pill cups" on a CPU: both piles disappear, your cup and that CPU's
## cup slide to each other's spot, the piles trade places (your pills become
## theirs and theirs become yours, so the pill tray updates), the cups snap
## back to their own spots and the piles reappear. Only the player's swaps
## animate.
## "Reroll all pills" spends the sanity and your pills change (no animation).
##
## With a TableMatchView (it sets `match_view`), Peek, Swap and Reroll go
## through the match: they work only on your turn with enough sanity (else a
## notice says why), the sanity is spent, and the peeked pill is the one the
## match picked. Without one they're display only.

## Emitted when the player picks an option other than Back. Game actions will
## hook in here later.
signal option_chosen(seat: Seat, id: StringName)
## The highlighted option in a seat box changed: an ability id (peek, swap,
## reroll) or &"" for anything else / no box. Used to preview its sanity cost.
signal ability_hovered(id: StringName)

const ABILITY_IDS: Array[StringName] = [&"peek", &"swap", &"reroll"]

@export var look_picker: LookPicker
@export var camera: SeatedCamera
## Where the box is shown (a CanvasLayer, so it's drawn over the 3D view).
@export var hud: CanvasLayer
@export var option_box_scene: PackedScene = preload("res://ui/option_box/option_box.tscn")
## Abilities (and their costs) come from this config's rules.
@export var config: GameConfig = preload("res://data/game_config.tres")

@export_group("Option text")
## %d is replaced by the ability's cost from its .tres file.
@export var peek_text: String = "Peek at a pill (%d)"
@export var swap_text: String = "Swap pill cups (%d)"
@export var reroll_text: String = "Reroll all pills (%d)"
@export var look_text: String = "Look at pills"
@export var back_text: String = "Back"
@export var done_text: String = "Done"
## Title above a seat's options: name, score, points needed to win.
@export var score_text: String = "%s: %d / %d points"

@export_group("Placement")
## Gap between the CPU and its box, in pixels.
@export var box_gap_px: float = 24.0
## Keep the box at least this far from the screen edges, in pixels.
@export var screen_margin_px: float = 16.0
## Where the "Done" box goes while looking at your pills, as a fraction of the
## screen (0.5, 0.85 = centered, near the bottom).
@export var done_box_screen_point: Vector2 = Vector2(0.5, 0.85)

@export_group("Swap")
## Pause after the cups snap back, before the pills reappear, in seconds.
@export_range(0.0, 3.0, 0.01) var swap_reveal_delay: float = 0.1

@export_group("Zoom")
## Darken the screen edges while zoomed in on pills (own or peeked).
@export var darken_edges_when_zoomed: bool = true
## CanvasLayer order for the dark edges: above the 3D view, below the HUD (1).
@export var vignette_layer: int = 0
## Field of view when looking at your own pills (0 = the camera's Focus Fov).
@export_range(0.0, 120.0, 0.5) var own_pills_fov: float = 0.0
## Field of view when peeking at a CPU's pills, which are farther away.
@export_range(0.0, 120.0, 0.5) var peek_fov: float = 14.0

## Set by TableMatchView to connect the options to the match.
var match_view: TableMatchView

var _box: OptionBox
var _seat: Seat
## True while looking at pills (cup lifted, camera zoomed in): your own, or
## a CPU's when peeking.
var _inspecting: bool = false
var _peeking: bool = false
## Set while swapping one box for another, so closing the first doesn't
## give the camera back.
var _switching: bool = false
## True while the swap animation plays (no input until it's done).
var _swapping: bool = false
var _vignette: Vignette


func is_open() -> bool:
	return _box != null


## True while a box is open, pills are being looked at or a swap is playing.
func is_busy() -> bool:
	return _box != null or _inspecting or _swapping


func _unhandled_input(event: InputEvent) -> void:
	if _box != null or _swapping or not event.is_action_pressed("select"):
		return
	if match_view != null and match_view.blocks_table_input():
		return  # Nothing to open while the winner eats, or after the match.
	var focused := look_picker.focused if look_picker != null else null
	if focused == null or focused.seat == null:
		return
	get_viewport().set_input_as_handled()
	Sfx.play(self, &"pick_target")
	_open_for(focused.seat)


func _open_for(seat: Seat) -> void:
	_seat = seat
	_show_box(_options_for(seat), _title_for(seat))

	# Freeze the view and keep the whole seat (CPU and cup) outlined.
	camera.look_enabled = false
	look_picker.locked = true
	for item in seat.get_highlightables():
		item.set_highlighted(true)

	_box.position = _box_position(seat, _box.size)


## Make a box with these options (sized to its text; the caller places it).
func _show_box(options: Array[Dictionary], title: String = "") -> void:
	_box = option_box_scene.instantiate() as OptionBox
	hud.add_child(_box)
	_box.option_chosen.connect(_on_option_chosen)
	_box.selection_changed.connect(_on_selection_changed)
	_box.closed.connect(_on_box_closed)
	_box.open(options, title)
	_box.reset_size()


## The dark screen edges (made on first use, on their own CanvasLayer).
func _get_vignette() -> Vignette:
	if _vignette == null:
		var layer := CanvasLayer.new()
		layer.name = "ZoomVignette"
		layer.layer = vignette_layer
		add_child(layer)
		_vignette = Vignette.new()
		layer.add_child(_vignette)
	return _vignette


## The line above a seat's options: whose seat it is and their score.
func _title_for(seat: Seat) -> String:
	if match_view == null:
		return ""
	var contender := match_view.contender_for(seat)
	if contender == null:
		return ""
	var target := match_view.get_controller().rules.points_to_win
	var who := "You" if seat.is_player else contender.display_name
	return score_text % [who, contender.score, target]


## "Look at pills" (your cup) or "Peek at a pill" (a CPU's cup, `peek` = true):
## lift the cup, zoom in on the pills, and offer "Done". When peeking, only one
## random pill shows its color.
func _start_inspecting(peek: bool = false, peek_index: int = -1) -> void:
	_switching = true
	_box.close()
	_switching = false
	_inspecting = true
	for item in _seat.get_highlightables():
		item.set_highlighted(false)
	# Peeking: the pill shows its color while still under the cup, then the
	# cup lifts to reveal it.
	_peeking = peek
	var pill_total := _seat.pill_group.get_pills().size()
	if peek and pill_total > 0:
		if peek_index < 0 or peek_index >= pill_total:
			peek_index = randi() % pill_total
		_seat.pill_group.reveal_only(peek_index)
	if _seat.cup != null:
		_seat.cup.set_lifted(true)
	Sfx.play(self, &"peek_slide")
	camera.focus_on(_seat.pill_group.global_position, peek_fov if peek else own_pills_fov)
	if darken_edges_when_zoomed:
		_get_vignette().set_active(true)
	var done: Array[Dictionary] = [{"id": OptionBox.BACK_ID, "text": done_text}]
	_show_box(done)
	var screen := hud.get_viewport().get_visible_rect().size
	_box.position = screen * done_box_screen_point - _box.size / 2.0


func _options_for(seat: Seat) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if seat.is_player:
		options.append({"id": &"reroll", "text": _with_cost(reroll_text, &"reroll")})
		options.append({"id": &"look", "text": look_text})
	else:
		options.append({"id": &"peek", "text": _with_cost(peek_text, &"peek")})
		options.append({"id": &"swap", "text": _with_cost(swap_text, &"swap")})
	options.append({"id": OptionBox.BACK_ID, "text": back_text})
	return options


## Fill in the ability's cost, read from its .tres file.
func _with_cost(text: String, ability_id: StringName) -> String:
	if config != null and config.rules != null:
		for ability in config.rules.abilities:
			if ability != null and ability.id == ability_id:
				return text % ability.cost
	push_warning("SeatInteraction: no ability with id '%s' in the rules." % ability_id)
	return text.replace("%d", "?")


## Beside a CPU (to its right, or left if there's no room), or centered over
## the player's own cup.
func _box_position(seat: Seat, box_size: Vector2) -> Vector2:
	var screen := hud.get_viewport().get_visible_rect().size
	var anchor := _anchor_rect(seat)
	var pos: Vector2
	if seat.is_player:
		pos = anchor.get_center() - box_size / 2.0
	else:
		pos = Vector2(anchor.end.x + box_gap_px, anchor.get_center().y - box_size.y / 2.0)
		if pos.x + box_size.x > screen.x - screen_margin_px:
			pos.x = anchor.position.x - box_gap_px - box_size.x
	var low := Vector2.ONE * screen_margin_px
	var high := (screen - box_size - low).max(low)
	return pos.clamp(low, high)


## What the box is placed next to: the CPU itself, or the player's cup.
func _anchor_rect(seat: Seat) -> Rect2:
	var owner_node: Node = seat.cup if seat.is_player or seat.character == null else seat.character
	for child in owner_node.get_children():
		if child is Highlightable:
			return (child as Highlightable).get_screen_rect(camera)
	return Rect2(camera.unproject_position(seat.global_position), Vector2.ZERO)


func _on_option_chosen(id: StringName) -> void:
	if id == OptionBox.BACK_ID:
		return  # The box closes itself.
	if id == &"look" and _seat.is_player:
		_start_inspecting()
		return
	if id == &"peek" and not _seat.is_player:
		if match_view == null:
			_start_inspecting(true)
		elif match_view.use_ability(&"peek", _seat):
			_start_inspecting(true, match_view.last_peek_index(_seat))
		return
	if id == &"swap" and not _seat.is_player:
		if match_view != null:
			var error := match_view.ability_error(&"swap", _seat)
			if error != "":
				match_view.show_notice(error)
				return
		_start_swap()
		return
	if id == &"reroll" and _seat.is_player and match_view != null:
		if match_view.use_ability(&"reroll"):
			_box.close()
		return
	print("Selected '%s' at seat %d (no effect yet)." % [id, _seat.index])
	option_chosen.emit(_seat, id)


## Swap the player's pills with the selected CPU's, with the cup animation.
func _start_swap() -> void:
	var target := _seat
	var player := _player_seat(target)
	_switching = true
	_box.close()
	_switching = false
	for item in target.get_highlightables():
		item.set_highlighted(false)
	if player == null:
		push_warning("SeatInteraction: no player seat to swap with.")
		_give_back_control()
		return
	_swapping = true
	if match_view != null:
		# The match trades the hands; the table follows it (TableMatchView).
		await swap_piles(player, target, func() -> void: match_view.use_ability(&"swap", target))
	else:
		await swap_piles(player, target)
	_swapping = false
	option_chosen.emit(target, &"swap")
	_give_back_control()


## Hide both piles, slide each cup to the other's spot, trade the piles, snap
## the cups home and show the piles again. Await it to know when it's done.
## `trade` does the actual trade instead (e.g. the match swapping hands);
## by default the two piles swap colors here.
func swap_piles(a: Seat, b: Seat, trade: Callable = Callable()) -> void:
	a.pill_group.visible = false
	b.pill_group.visible = false
	var slides: Array[Tween] = []
	if a.cup != null and b.cup != null:
		var a_spot := a.cup.global_position
		var b_spot := b.cup.global_position
		slides.append(a.cup.slide_to(b_spot))
		slides.append(b.cup.slide_to(a_spot))
	for slide in slides:
		if slide.is_valid() and slide.is_running():
			await slide.finished
	if trade.is_valid():
		trade.call()
	else:
		var a_types := a.pill_group.get_types()
		a.pill_group.set_pills(b.pill_group.get_types())
		b.pill_group.set_pills(a_types)
	if a.cup != null and b.cup != null:
		a.cup.snap_home()
		b.cup.snap_home()
	if swap_reveal_delay > 0.0:
		await get_tree().create_timer(swap_reveal_delay).timeout
	a.pill_group.visible = true
	b.pill_group.visible = true


## The player's seat, found among `seat`'s sibling seats.
func _player_seat(seat: Seat) -> Seat:
	for node in seat.get_parent().get_children():
		if node is Seat and (node as Seat).is_player:
			return node as Seat
	return null


## Turn a peeked pile grey again once its cup is back down.
func _regrey_after(seat: Seat, lowering: Tween) -> void:
	if lowering != null and lowering.is_valid():
		await lowering.finished
	seat.pill_group.restore_visibility()


func _on_selection_changed(id: StringName) -> void:
	ability_hovered.emit(id if id in ABILITY_IDS else &"")


func _on_box_closed() -> void:
	_box = null
	ability_hovered.emit(&"")
	if _switching:
		return
	if _inspecting:
		_inspecting = false
		if _vignette != null:
			_vignette.set_active(false)
		var seat := _seat
		var lowering: Tween = seat.cup.set_lifted(false) if seat.cup != null else null
		camera.release_focus()
		if _peeking:
			_peeking = false
			_regrey_after(seat, lowering)
	if _swapping:
		return  # _start_swap gives control back when the animation ends.
	_give_back_control()


## Give control back to the camera. The picker starts fresh, so the seat is
## no longer "selected"; it's outlined again only while the dot is on it.
func _give_back_control() -> void:
	look_picker.locked = false
	look_picker.clear_focus()
	camera.look_enabled = true
	_seat = null
