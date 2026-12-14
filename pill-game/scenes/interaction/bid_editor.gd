class_name BidEditor
extends Node
## Lets the player build a bid on the "Current Bid" board:
##   1. look at the "Raise the bid?" sign and press select (X);
##   2. the camera zooms in on the board's pills box and the sign changes to
##      "Confirm (X) / Cancel (O)";
##   3. left/right (stick or D-pad) picks a pill color (its frame turns
##      yellowish white), up/down raises or lowers that color's count. Like the
##      2D screen, a count can't go below the current bid's count;
##   4. X confirms (the board keeps the new counts), O cancels (the board goes
##      back to the counts it had). Either way the view returns to normal.
##
## With a TableMatchView (it sets `match_view`), the editor only opens on the
## player's turn, and X places the bid in the match; an illegal bid (nothing
## raised) shows why and stays in the editor. Without one it's display only.

signal bid_confirmed(counts: Array[int])

@export var look_picker: LookPicker
@export var camera: SeatedCamera
## Field of view while editing (smaller = more zoomed in).
@export_range(5.0, 120.0, 0.5) var zoom_fov: float = 44.0
## Where the camera aims: 0 = the pills box, 1 = the sign under it.
## In between keeps both on screen.
@export_range(0.0, 1.0, 0.01) var aim_between: float = 0.35

@export_group("Stick repeat")
## How long to hold before the stick starts repeating, in seconds.
@export_range(0.05, 2.0, 0.01) var repeat_delay: float = 0.4
## Time between repeats while held, in seconds.
@export_range(0.02, 1.0, 0.01) var repeat_interval: float = 0.15

## Set by TableMatchView to connect the editor to the match.
var match_view: TableMatchView

var _editing: bool = false
var _sign: BidSign
var _board: BidBoard
## The counts when editing started: the floor for each count, and what
## Cancel goes back to.
var _start_counts: Array[int] = []
var _opened_frame: int = -1
## Held stick directions and their repeat timers: x = left/right, y = up/down.
var _held := Vector2i.ZERO
var _repeat := Vector2.ZERO


func is_editing() -> bool:
	return _editing


func _unhandled_input(event: InputEvent) -> void:
	if _editing:
		if Engine.get_process_frames() == _opened_frame:
			return
		if event.is_action_pressed("select"):
			get_viewport().set_input_as_handled()
			Sfx.play(self, &"menu_select")
			if match_view == null or match_view.player_bid(_board.get_counts()):
				_finish(true)
		elif event.is_action_pressed("back"):
			get_viewport().set_input_as_handled()
			Sfx.play(self, &"menu_back")
			_finish(false)
		return
	if not event.is_action_pressed("select") or look_picker == null or look_picker.focused == null:
		return
	if match_view != null and match_view.blocks_table_input():
		return
	if not look_picker.focused.target is BidSign:
		return
	get_viewport().set_input_as_handled()
	if match_view != null and not match_view.can_player_bid():
		match_view.show_notice("Wait for your turn to bid.")
		return
	Sfx.play(self, &"pick_target")
	_start(look_picker.focused.target as BidSign)


func _start(sign_node: BidSign) -> void:
	_sign = sign_node
	_board = get_tree().get_first_node_in_group("bid_board") as BidBoard
	if _board == null:
		push_warning("BidEditor: there is no BidBoard (whiteboard) in the scene.")
		return
	_editing = true
	_opened_frame = Engine.get_process_frames()
	_start_counts = _board.get_counts()
	_board.set_min_counts(_start_counts)
	_held = Vector2i.ZERO

	look_picker.locked = true
	look_picker.clear_focus()
	camera.look_enabled = false
	var target := _board.get_pills_box_center().lerp(_sign.global_position, aim_between)
	camera.focus_on(target, zoom_fov)

	_sign.set_confirm_mode(true)
	_board.set_selected(0)
	_board.set_editing(true)


func _finish(confirmed: bool) -> void:
	_editing = false
	_board.set_editing(false)
	_sign.set_confirm_mode(false)
	if confirmed:
		bid_confirmed.emit(_board.get_counts())
	else:
		_board.set_counts(_start_counts)
	camera.release_focus()
	camera.look_enabled = true
	look_picker.locked = false


func _process(delta: float) -> void:
	if not _editing or Engine.get_process_frames() == _opened_frame:
		return
	var x := int(Input.is_action_pressed("menu_right")) - int(Input.is_action_pressed("menu_left"))
	var y := int(Input.is_action_pressed("menu_up")) - int(Input.is_action_pressed("menu_down"))
	# Only one direction at a time: whichever axis is pushed further wins.
	var strength_x := absf(Input.get_axis("menu_left", "menu_right"))
	var strength_y := absf(Input.get_axis("menu_down", "menu_up"))
	if x != 0 and y != 0:
		if strength_x >= strength_y:
			y = 0
		else:
			x = 0
	var step_x := _repeat_step(0, x, delta)
	var step_y := _repeat_step(1, y, delta)
	if step_x != 0:
		var before := _board.get_selected()
		_board.set_selected(before + step_x)  # stops at the ends
		if _board.get_selected() != before:
			Sfx.play(self, &"menu_move")
	if step_y != 0:
		_change_count(step_y)


## Raise (+1) or lower (-1) the selected color's count, never below its
## count in the current bid.
func _change_count(amount: int) -> void:
	var index := _board.get_selected()
	var counts := _board.get_counts()
	var floor_count := _start_counts[index] if index < _start_counts.size() else 0
	var new_count := maxi(floor_count, counts[index] + amount)
	if new_count != counts[index]:
		Sfx.play(self, &"menu_move")
	counts[index] = new_count
	_board.set_counts(counts)


## Turns a held direction into steps: one on the first push, then one every
## repeat_interval after repeat_delay. `axis` 0 = x, 1 = y.
func _repeat_step(axis: int, direction: int, delta: float) -> int:
	if direction == 0:
		_held[axis] = 0
		return 0
	if direction != _held[axis]:
		_held[axis] = direction
		_repeat[axis] = repeat_delay
		return direction
	_repeat[axis] -= delta
	if _repeat[axis] <= 0.0:
		_repeat[axis] += repeat_interval
		return direction
	return 0
