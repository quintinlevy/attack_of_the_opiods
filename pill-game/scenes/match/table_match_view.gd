class_name TableMatchView
extends Node
## Connects the match (MatchRunner) to the 3D table and the HUD:
##   - every seat's pills follow its contender's hand (new round, abilities,
##     low-sanity pill changes); the pill tray follows the player's pills;
##   - the "Current Bid" board shows the current bid; the player bids with the
##     BidEditor (only on their turn) and uses abilities from the seat boxes
##     (SeatInteraction asks this node);
##   - a red triangle bobs over the CPU whose turn it is to bid, and stays
##     over a CPU's bid (above its bubble) while the others answer it;
##   - a CPU's bid shows in a speech bubble: each pill color it raised, with
##     the "ante up" arrow;
##   - a CPU deciding whether to believe a bid shows a speech bubble over its
##     head ("..." while thinking, with a hand on its chin), then "LIAR" or
##     "SEEMS LEGIT"; a CPU calling "LIAR!" shakes its fist over the table
##     and slams it down;
##   - when the player must answer a bid, the X / O prompt appears at the
##     bottom ("LIAR!" / "Seems Legit");
##   - when a round ends, every cup lifts and every pile shows its colors until
##     the player presses Continue; then the next round (or a new game) starts;
##   - the sanity bar shows the player's sanity.
##
## Seats and contenders: contender 0 (the player) sits at TableSeating's
## player seat, and contender k sits k seats further round the table.

@export var runner: MatchRunner
@export var seating: TableSeating
@export var bid_editor: BidEditor
@export var seat_interaction: SeatInteraction
@export var sanity_bar: ResourceBar
## Where the prompt, Continue box and notices are drawn.
@export var hud: CanvasLayer
@export var answer_prompt_scene: PackedScene = preload("res://ui/hud/answer_prompt.tscn")
@export var continue_box_scene: PackedScene = preload("res://ui/hud/continue_box.tscn")
@export var turn_marker_scene: PackedScene = preload("res://scenes/match/turn_marker.tscn")
@export var speech_bubble_scene: PackedScene = preload("res://scenes/match/speech_bubble.tscn")
## How long a CPU's "SEEMS LEGIT" bubble stays up, in seconds. ("LIAR" stays
## until Continue.)
@export_range(0.1, 10.0, 0.1) var seems_legit_bubble_seconds: float = 1.5
## Shown next to each pill color a CPU raised, in its bid bubble.
@export var raise_arrow_texture: Texture2D = preload("res://assets/anteUp_arrow_sprite.png")
## Raised colors per row in the bid bubble.
@export_range(1, 4) var raise_bubble_columns: int = 2
## Where a CPU's fist lands when it calls "LIAR!": this far in from the
## table's edge, toward the center (meters)...
@export_range(0.0, 1.0, 0.01) var fist_inset: float = 0.08
## ...and this far to the CPU's side (as you see it; + = right), so it
## doesn't cover its pills.
@export_range(-1.0, 1.0, 0.01) var fist_side_offset: float = 0.22
## Mirror the fist picture for CPUs on the player's right side.
@export var mirror_fist_on_right: bool = true

@export_group("Text")
@export var continue_text: String = "Continue (X)"
@export var new_game_text: String = "New game (X)"
## Show a line saying who called LIAR! and who scored, above Continue.
@export var show_result_text: bool = true
@export var your_turn_text: String = "Your turn: raise the bid"

@export_group("Sanity icon")
## Icon shake (pixels) at or below the RuleSet's pill_change_threshold...
@export_range(0.0, 20.0, 0.1) var sanity_shake_low: float = 1.5
## ...and at or below its blackout_threshold.
@export_range(0.0, 20.0, 0.1) var sanity_shake_critical: float = 4.0

@export_group("Notices")
## Short messages (e.g. "Not enough sanity") above the X / O prompt.
@export_range(0.1, 10.0, 0.1) var notice_seconds: float = 2.2
@export var notice_font_size: int = 22
## Distance of the notice from the bottom of the screen (above the X / O prompt).
@export var notice_bottom_margin: float = 190.0
## Show what CPUs do with sanity (e.g. "CPU 1 peeks at one of your pills").
@export var announce_cpu_abilities: bool = true

var _controller: MatchController
var _prompt: AnswerPrompt
var _continue: ContinueBox
var _marker: TurnMarker
var _notice: Label
var _notice_tween: Tween
var _matches_started: int = 0
## One speech bubble per CPU contender (made when first needed).
var _bubbles: Dictionary = {}
## The counts of the bid before the latest one (to see what was raised).
var _last_counts: Array[int] = []
## Who made the current bid (the red marker stays over them while the others
## answer, if it's a CPU).
var _bidder: Contender
## Pictures for raise bubbles, by which colors were raised.
var _raise_pictures: Dictionary = {}
## Bumped whenever a bubble changes, so an old hide timer leaves a newer
## bubble alone.
var _bubble_tokens: Dictionary = {}


func _ready() -> void:
	_prompt = answer_prompt_scene.instantiate() as AnswerPrompt
	hud.add_child(_prompt)
	_prompt.blocked = _ui_busy
	_prompt.answered.connect(_on_answered)

	_continue = continue_box_scene.instantiate() as ContinueBox
	hud.add_child(_continue)
	_continue.blocked = _ui_busy
	_continue.continued.connect(_on_continue)

	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", notice_font_size)
	_notice.add_theme_color_override("font_color", Color.WHITE)
	_notice.add_theme_color_override("font_outline_color", Color.BLACK)
	_notice.add_theme_constant_override("outline_size", 6)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice.offset_bottom = -notice_bottom_margin
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.modulate.a = 0.0
	hud.add_child(_notice)

	_marker = turn_marker_scene.instantiate() as TurnMarker
	# TableSeating clears its children when it rebuilds, so the marker lives
	# next to this node instead. Deferred: the parent is still setting up.
	get_parent().add_child.call_deferred(_marker)

	if seat_interaction != null:
		seat_interaction.match_view = self
		seat_interaction.ability_hovered.connect(_on_ability_hovered)
	if bid_editor != null:
		bid_editor.match_view = self
	runner.match_started.connect(_on_match_started)


# --- Questions and actions for SeatInteraction / BidEditor ---------------------

func get_controller() -> MatchController:
	return _controller


func get_player() -> Contender:
	return runner.get_player()


## The seat a contender sits at.
func seat_for(contender: Contender) -> Seat:
	var seats := seating.get_seats()
	var k := _controller.contenders.find(contender) if _controller != null else -1
	if k < 0 or seats.is_empty():
		return null
	return seats[(seating.player_seat_index + k) % seats.size()]


## The contender sitting at a seat (null if nobody plays there).
func contender_for(seat: Seat) -> Contender:
	if _controller == null or seat == null:
		return null
	var n := seating.get_seats().size()
	var k := (seat.index - seating.player_seat_index + n) % n
	return _controller.contenders[k] if k < _controller.contenders.size() else null


func get_ability(id: StringName) -> SanityAbility:
	if runner.config != null and runner.config.rules != null:
		for ability in runner.config.rules.abilities:
			if ability != null and ability.id == id:
				return ability
	return null


## "" if the player may use this ability on `target_seat` now, else why not.
func ability_error(id: StringName, target_seat: Seat = null) -> String:
	if _controller == null:
		return "The match hasn't started."
	if _is_round_over():
		return "The round is over."
	var ability := get_ability(id)
	if ability == null:
		return "Unknown ability."
	if not runner.is_players_turn():
		return "You can only do that on your turn."
	return _controller.get_ability_error(ability, contender_for(target_seat))


## Spend sanity on an ability. Shows why not (and returns false) if it can't.
func use_ability(id: StringName, target_seat: Seat = null) -> bool:
	var error := ability_error(id, target_seat)
	if error != "":
		show_notice(error)
		return false
	return runner.player_use_ability(get_ability(id), contender_for(target_seat))


## Which of `target_seat`'s pills the player's latest peek saw (-1 if none).
func last_peek_index(target_seat: Seat) -> int:
	var target := contender_for(target_seat)
	var peeks := _controller.get_peeks_by(get_player()) if _controller != null else []
	for i in range(peeks.size() - 1, -1, -1):
		if peeks[i].contender == target:
			return peeks[i].index
	return -1


func can_player_bid() -> bool:
	return runner.is_players_turn()


## Place the player's bid. Shows why not (and returns false) if it's illegal.
func player_bid(counts: Array[int]) -> bool:
	if not runner.is_players_turn():
		show_notice("Wait for your turn to bid.")
		return false
	if runner.player_bid(counts):
		return true
	show_notice(_controller.get_bid_error(counts))
	return false


func show_notice(text: String) -> void:
	if text == "":
		return
	_notice.text = text
	if _notice_tween != null:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_seconds)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.4)


# --- Match events ---------------------------------------------------------------

func _on_match_started(controller: MatchController) -> void:
	_controller = controller
	_matches_started += 1
	# Bubbles belong to the old match's contenders.
	for bubble in _bubbles.values():
		if is_instance_valid(bubble):
			bubble.queue_free()
	_bubbles.clear()
	_bubble_tokens.clear()
	if _matches_started > 1:
		seating.randomize_heads()  # A new game: new faces.
	controller.round_started.connect(_on_round_started)
	controller.turn_started.connect(_on_turn_started)
	controller.bid_made.connect(_on_bid_made)
	controller.response_requested.connect(_on_response_requested)
	controller.seems_legit_said.connect(_on_seems_legit_said)
	controller.ability_used.connect(_on_ability_used)
	controller.pills_shifted.connect(_on_pills_shifted)
	controller.blacked_out.connect(_on_blacked_out)
	controller.sanity_changed.connect(_on_sanity_changed)
	controller.challenge_resolved.connect(_on_challenge_resolved)
	controller.match_won.connect(_on_match_won)
	if sanity_bar != null:
		sanity_bar.max_value = controller.rules.max_sanity
		sanity_bar.value = controller.rules.starting_sanity
		sanity_bar.preview_amount = 0.0
		_update_sanity_shake(controller.rules.starting_sanity)


func _on_round_started(_round_number: int) -> void:
	_continue.hide()
	_last_counts = _controller.empty_counts()
	_bidder = null
	_hide_all_bubbles()
	_stop_all_thinking()
	_hide_all_fists()
	_sync_all_pills()
	var board := _board()
	if board != null:
		board.set_counts(_controller.empty_counts())


func _on_turn_started(contender: Contender) -> void:
	_point_at(contender)
	# The player's turn: the last CPU's bid bubble has been answered; clear it.
	if not contender.is_cpu and _bidder != null and _bidder.is_cpu:
		_hide_bubble(_bidder)
	if not contender.is_cpu and not runner.cpu_plays_for_player:
		show_notice(your_turn_text)


func _on_bid_made(bid: Bid) -> void:
	var board := _board()
	if board != null:
		board.set_counts(bid.counts)
	_hide_all_bubbles()
	var raised: Array[int] = []
	for i in bid.counts.size():
		var before := _last_counts[i] if i < _last_counts.size() else 0
		if bid.counts[i] > before:
			raised.append(i)
	_last_counts = bid.counts.duplicate()
	_bidder = bid.bidder
	if bid.bidder.is_cpu:
		_show_raise_bubble(bid.bidder, raised)
	else:
		_marker.hide_marker()


func _on_response_requested(contender: Contender) -> void:
	# Answering is shown with the speech bubble; the red marker stays over the
	# CPU whose bid is being answered.
	if contender.is_cpu:
		_show_bubble(contender, SpeechBubble.State.THINKING)
		_set_thinking(contender, true)
	elif not runner.cpu_plays_for_player:
		_prompt.show_prompt(_controller.forced_answer)


func _on_seems_legit_said(contender: Contender) -> void:
	if contender.is_cpu:
		_set_thinking(contender, false)
		_show_bubble(contender, SpeechBubble.State.SEEMS_LEGIT, seems_legit_bubble_seconds)


func _on_answered(liar: bool) -> void:
	if liar:
		runner.player_call_liar()
	else:
		runner.player_seems_legit()


func _on_ability_used(user: Contender, _ability: SanityAbility, _target: Contender, description: String) -> void:
	_sync_all_pills()
	if user.is_cpu and announce_cpu_abilities:
		show_notice(description.replace(_controller.config.player_name + "'s", "your"))


func _on_pills_shifted(contender: Contender, _count: int) -> void:
	_sync_pills(contender)
	if not contender.is_cpu:
		show_notice("Your pills shift...")


func _on_blacked_out(contender: Contender) -> void:
	show_notice("%s blacked out!" % ("You" if not contender.is_cpu else contender.display_name))


func _on_sanity_changed(contender: Contender, new_value: int) -> void:
	if not contender.is_cpu and sanity_bar != null:
		sanity_bar.set_value_animated(new_value)
		_update_sanity_shake(new_value)


## Shake the sanity icon more as sanity reaches the side-effect thresholds.
func _update_sanity_shake(sanity: int) -> void:
	var rules := _controller.rules
	if sanity <= rules.blackout_threshold:
		sanity_bar.icon_shake = sanity_shake_critical
	elif sanity <= rules.pill_change_threshold:
		sanity_bar.icon_shake = sanity_shake_low
	else:
		sanity_bar.icon_shake = 0.0


func _on_ability_hovered(id: StringName) -> void:
	if sanity_bar == null:
		return
	var ability := get_ability(id) if id != &"" else null
	sanity_bar.preview_amount = ability.cost if ability != null else 0


## Round over: lift every cup and show every pile until Continue.
func _on_challenge_resolved(result: ChallengeResult) -> void:
	_prompt.hide_prompt()
	_marker.hide_marker()
	_hide_all_bubbles()
	_stop_all_thinking()
	if result.challenger.is_cpu:
		_show_bubble(result.challenger, SpeechBubble.State.LIAR)
		_slam_fist(result.challenger)
	for contender in _controller.contenders:
		var seat := seat_for(contender)
		if seat == null:
			continue
		if result.revealed_pills.has(contender):
			var pills: Array[PillType] = []
			pills.assign(result.revealed_pills[contender])
			seat.pill_group.set_pills(pills)
		seat.pill_group.set_hidden(false)
		if seat.cup != null:
			seat.cup.set_lifted(true)
	var text := ""
	if show_result_text:
		text = "%s called LIAR! The bid was %s.\n%s %d points." % [
			_name(result.challenger), "TRUE" if result.bid_was_true else "FALSE",
			_name(result.winner) + (" score" if not result.winner.is_cpu else " scores"),
			result.points_awarded]
	_continue.show_box(text, continue_text)


func _on_match_won(winner: Contender) -> void:
	var text := "%s won the match!" % _name(winner) if show_result_text else ""
	_continue.show_box(text, new_game_text)


func _on_continue() -> void:
	_hide_all_bubbles()
	_hide_all_fists()
	var lowering: Tween = null
	for seat in seating.get_seats():
		if seat.cup != null:
			lowering = seat.cup.set_lifted(false)
	if lowering != null and lowering.is_valid():
		await lowering.finished
	for seat in seating.get_seats():
		if not seat.is_player:
			seat.pill_group.set_hidden(true)
	runner.next_round()


# --- Helpers ---------------------------------------------------------------------

func _sync_all_pills() -> void:
	if _controller == null:
		return
	for contender in _controller.contenders:
		_sync_pills(contender)


func _sync_pills(contender: Contender) -> void:
	var seat := seat_for(contender)
	if seat != null and seat.pill_group != null:
		seat.pill_group.set_pills(contender.pills)


func _point_at(contender: Contender) -> void:
	var seat := seat_for(contender)
	if contender == null or not contender.is_cpu or seat == null or seat.character == null:
		_marker.hide_marker()
		return
	_hide_bubble(contender)  # A bubble left from answering would overlap.
	_marker.show_over(_head_of(seat))


## The sprite to float things over: a CPU's head, or the whole character.
func _head_of(seat: Seat) -> Sprite3D:
	if seat.character is CpuCharacter and (seat.character as CpuCharacter).head != null:
		return (seat.character as CpuCharacter).head
	return seat.character as Sprite3D


## Show `contender`'s speech bubble; hide it after `seconds` (0 = keep it).
func _show_bubble(contender: Contender, state: SpeechBubble.State, seconds: float = 0.0) -> void:
	var seat := seat_for(contender)
	if seat == null or seat.character == null:
		return
	var bubble := _bubble_for(contender)
	bubble.show_over(_head_of(seat), state)
	var token: int = _bubble_tokens.get(contender, 0) + 1
	_bubble_tokens[contender] = token
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
		if _bubble_tokens.get(contender, 0) == token:
			_hide_bubble(contender)


## The bidder's bubble shows each pill color they raised, with an up arrow;
## the red marker floats above the bubble.
func _show_raise_bubble(bidder: Contender, raised: Array[int]) -> void:
	var seat := seat_for(bidder)
	if seat == null or seat.character == null:
		return
	var bubble := _bubble_for(bidder)
	bubble.show_picture_over(_head_of(seat), _raise_picture(raised))
	_bubble_tokens[bidder] = _bubble_tokens.get(bidder, 0) + 1
	_marker.show_above(bubble.global_position, bubble.get_top_y())


## One picture with "pill icon + up arrow" for each raised color, in rows.
func _raise_picture(raised: Array[int]) -> Texture2D:
	var key := str(raised)
	if _raise_pictures.has(key):
		return _raise_pictures[key]
	var cells: Array[Image] = []
	for index in raised:
		var pill_type: PillType = _controller.bid_types[index]
		var icon := _rgba(pill_type.icon)
		if icon == null:
			icon = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			icon.fill(pill_type.color)
		var arrow := _rgba(raise_arrow_texture)
		var cell := Image.create(icon.get_width() + (arrow.get_width() if arrow else 0),
				maxi(icon.get_height(), arrow.get_height() if arrow else 0), false, Image.FORMAT_RGBA8)
		cell.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i(0, (cell.get_height() - icon.get_height()) / 2))
		if arrow != null:
			cell.blend_rect(arrow, Rect2i(Vector2i.ZERO, arrow.get_size()),
					Vector2i(icon.get_width(), (cell.get_height() - arrow.get_height()) / 2))
		cells.append(cell)
	if cells.is_empty():
		return null
	var columns := mini(raise_bubble_columns, cells.size())
	var rows := ceili(float(cells.size()) / columns)
	var cell_size := cells[0].get_size()
	var gap := 16
	var picture := Image.create(columns * cell_size.x + (columns - 1) * gap,
			rows * cell_size.y + (rows - 1) * gap, false, Image.FORMAT_RGBA8)
	for i in cells.size():
		# Center a short last row.
		var row := i / columns
		var in_row := mini(columns, cells.size() - row * columns)
		var row_width := in_row * cell_size.x + (in_row - 1) * gap
		var x := (picture.get_width() - row_width) / 2 + (i % columns) * (cell_size.x + gap)
		picture.blend_rect(cells[i], Rect2i(Vector2i.ZERO, cell_size), Vector2i(x, row * (cell_size.y + gap)))
	picture.generate_mipmaps()
	var texture := ImageTexture.create_from_image(picture)
	_raise_pictures[key] = texture
	return texture


func _rgba(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null:
		return null
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _bubble_for(contender: Contender) -> SpeechBubble:
	var bubble: SpeechBubble = _bubbles.get(contender)
	if bubble == null or not is_instance_valid(bubble):
		bubble = speech_bubble_scene.instantiate() as SpeechBubble
		get_parent().add_child(bubble)
		_bubbles[contender] = bubble
	return bubble


func _hide_bubble(contender: Contender) -> void:
	var bubble: SpeechBubble = _bubbles.get(contender)
	if bubble != null and is_instance_valid(bubble):
		bubble.hide_bubble()
	_bubble_tokens[contender] = _bubble_tokens.get(contender, 0) + 1


func _cpu_character(contender: Contender) -> CpuCharacter:
	var seat := seat_for(contender)
	return seat.character as CpuCharacter if seat != null else null


func _set_thinking(contender: Contender, on: bool) -> void:
	var character := _cpu_character(contender)
	if character != null:
		character.show_thinking(on)


func _stop_all_thinking() -> void:
	for seat in seating.get_seats():
		if seat.character is CpuCharacter:
			(seat.character as CpuCharacter).show_thinking(false)


func _hide_all_fists() -> void:
	for seat in seating.get_seats():
		if seat.character is CpuCharacter:
			(seat.character as CpuCharacter).hide_fist()


## The CPU slams its fist on the table in front of it.
func _slam_fist(contender: Contender) -> void:
	var character := _cpu_character(contender)
	if character == null:
		return
	var center := seating.global_position
	var toward := character.global_position - center
	toward.y = 0.0
	if toward.length_squared() < 0.0001:
		return
	toward = toward.normalized()
	# "Right" as the player sees the table: the player's seat faces the
	# center along its -Z, so its +X points to the player's right.
	var player_seat := seating.get_player_seat()
	var view_right := player_seat.global_basis.x if player_seat != null else Vector3.RIGHT
	var side := toward.cross(Vector3.UP)
	if side.dot(view_right) < 0.0:
		side = -side
	var spot := center + toward * (seating.get_table_radius() - fist_inset) + side * fist_side_offset
	spot.y = seating.get_table_top()
	# CPUs on the player's right get the fist mirrored, so it faces inward.
	var on_right := toward.dot(view_right) > 0.0
	character.slam_fist(spot, on_right if mirror_fist_on_right else false)


func _hide_all_bubbles() -> void:
	for contender in _bubbles.keys():
		_hide_bubble(contender)


func _board() -> BidBoard:
	var found := seating.find_children("*", "BidBoard", true, false)
	return found[0] as BidBoard if not found.is_empty() else null


func _is_round_over() -> bool:
	return _controller.phase == MatchController.Phase.ROUND_OVER \
			or _controller.phase == MatchController.Phase.MATCH_OVER


func _name(contender: Contender) -> String:
	return "You" if not contender.is_cpu else contender.display_name


## True while a seat box, a look at pills, a swap or the bid editor has the
## controller; the prompt and Continue box wait until it's free.
func _ui_busy() -> bool:
	return (seat_interaction != null and seat_interaction.is_busy()) \
			or (bid_editor != null and bid_editor.is_editing())
