extends Control
## Bare-bones 2D screen for playing a full match against the CPUs.
## Temporary: later the game is shown on the 3D table with a controller HUD.
##
## Every widget is built in code (in _build_ui) so the .tscn stays a single node.
## Buttons use Godot's focus system, so this works with the mouse, the keyboard
## (arrow keys + Enter) or a PlayStation controller (D-pad + X) through the
## built-in ui_* actions. Buttons that can't be used right now can't be
## selected either.

##
## The screen never decides rules itself. It asks MatchController (is this bid
## legal? whose answer is it?), tells it what the player did, and redraws when the
## controller's signals say something happened.

@export var config: GameConfig = preload("res://data/game_config.tres")
## Pause before each CPU bid, so you can follow what's happening.
@export var cpu_think_seconds: float = 0.9
## Pause before each CPU answers a bid ("Seems Legit" or "LIAR!").
@export var cpu_response_seconds: float = 0.6
## How many recent events the log keeps on screen.
@export var log_line_count: int = 12
@export var swatch_size: Vector2 = Vector2(22, 22)
## Color for CPU pills that are still hidden.
@export var hidden_pill_color: Color = Color(0.3, 0.3, 0.3)

var _match: MatchController
var _brain := CpuBrain.new()
## The bid the player is putting together with the + and - buttons.
var _draft: Array[int] = []
var _log: PackedStringArray = []

# Widgets, created in _build_ui().
var _status_label: Label
var _scores_label: Label
var _table_box: VBoxContainer
var _bid_label: Label
var _builder_box: VBoxContainer
var _count_labels: Array[Label] = []
var _minus_buttons: Array[Button] = []
var _plus_buttons: Array[Button] = []
var _error_label: Label
var _bid_button: Button
var _abilities_box: HFlowContainer
## One entry per ability button: {"button": Button, "ability": SanityAbility, "target": Contender}
var _ability_buttons: Array[Dictionary] = []
var _legit_button: Button
var _liar_button: Button
var _next_button: Button
var _log_label: Label


func _ready() -> void:
	_build_ui()
	_start_match()


# --- Match wiring -------------------------------------------------------------

func _start_match() -> void:
	_match = MatchController.new(config)
	_match.round_started.connect(_on_round_started)
	_match.turn_started.connect(_on_turn_started)
	_match.bid_made.connect(_on_bid_made)
	_match.response_requested.connect(_on_response_requested)
	_match.seems_legit_said.connect(_on_seems_legit_said)
	_match.sanity_changed.connect(func(_c: Contender, _v: int) -> void: _refresh())
	_match.ability_used.connect(_on_ability_used)
	_match.pills_shifted.connect(_on_pills_shifted)
	_match.blacked_out.connect(_on_blacked_out)
	_match.pill_peeked.connect(_on_pill_peeked)
	_match.answer_forced.connect(_on_answer_forced)
	_match.challenge_resolved.connect(_on_challenge_resolved)
	_match.points_scored.connect(_on_points_scored)
	_match.hand_size_changed.connect(_on_hand_size_changed)
	_match.match_won.connect(_on_match_won)
	_log.clear()
	_build_bid_builder()
	_match.start_match()
	# Ability buttons name the opponents, who exist once the match has started.
	_build_ability_buttons()
	_refresh()


func _on_round_started(round_number: int) -> void:
	_add_log("--- Round %d: %d pills each ---" % [round_number, _match.hand_size])


func _on_turn_started(contender: Contender) -> void:
	_reset_draft()
	_refresh()
	if contender.is_cpu:
		_run_cpu_turn(contender)
	elif not _plus_buttons.is_empty():
		_plus_buttons[0].grab_focus()


## Someone must answer the bid. CPUs think for a moment; for you, the
## Seems Legit / LIAR! buttons light up.
func _on_response_requested(contender: Contender) -> void:
	_refresh()
	if contender.is_cpu:
		_run_cpu_response(contender)
	else:
		_legit_button.grab_focus()


func _on_ability_used(user: Contender, ability: SanityAbility, target: Contender, description: String) -> void:
	if ability is PeekAbility:
		# Reworded so it reads naturally when you're involved ("You peek", "your pills").
		var who := "You peek" if not user.is_cpu else "%s peeks" % user.display_name
		var whose := "your" if not target.is_cpu else "%s's" % target.display_name
		description = "%s at one of %s pills." % [who, whose]
	_add_log("* " + description)
	_refresh()


## Only your own peeks are shown; CPUs' peeks stay secret.
func _on_pill_peeked(viewer: Contender, target: Contender, pill: PillType) -> void:
	if not viewer.is_cpu:
		# Deferred so it lands in the log just after the "You peek..." line.
		_add_log.call_deferred("  (only you see this) One of %s's pills is %s." % [target.display_name, pill.display_name])


func _on_pills_shifted(contender: Contender, count: int) -> void:
	if contender.is_cpu:
		_add_log("* %s stares at their pills... something changed." % contender.display_name)
	else:
		_add_log("* Your pills blur and shift! %d changed color." % count)
	_refresh()


func _on_blacked_out(contender: Contender) -> void:
	_add_log("* %s blacks out and loses their turn!" % contender.display_name)


func _on_answer_forced(contender: Contender, forced: MatchController.ForcedAnswer) -> void:
	var answer := "LIAR!" if forced == MatchController.ForcedAnswer.LIAR else "Seems Legit"
	if contender.is_cpu:
		_add_log("* %s's mind slips..." % contender.display_name)
	else:
		_add_log("* Your mind slips: all you can say is \"%s\"" % answer)


func _on_seems_legit_said(contender: Contender) -> void:
	_add_log("  %s: \"Seems legit.\"" % contender.display_name)


func _on_bid_made(bid: Bid) -> void:
	_add_log("%s bid %s" % [bid.bidder.display_name, bid.describe()])


func _on_challenge_resolved(result: ChallengeResult) -> void:
	var actual := Bid.new(_match.bid_types, result.actual_counts, null)
	_add_log("  %s: \"LIAR!\"" % result.challenger.display_name)
	var wild_note := " (+%d wild)" % result.wilds_used if result.wilds_used > 0 else ""
	_add_log("Really on the table: %s%s. The bid was %s." % [
		actual.describe(), wild_note, "TRUE" if result.bid_was_true else "FALSE"])
	_refresh()
	_next_button.grab_focus()


func _on_points_scored(contender: Contender, points: int) -> void:
	_add_log("%s scored %d." % [contender.display_name, points])


func _on_hand_size_changed(new_size: int) -> void:
	_add_log("Hands grow to %d pills next round!" % new_size)


func _on_match_won(winner: Contender) -> void:
	_add_log("=== %s won the match! ===" % winner.display_name)
	_refresh()
	_next_button.grab_focus()


## Wait a moment, then let the CPU brain pick a bid.
func _run_cpu_turn(cpu: Contender) -> void:
	var match_at_start := _match
	await get_tree().create_timer(cpu_think_seconds).timeout
	# Things may have changed while we waited (e.g. a new match was started).
	if _match != match_at_start or _match.phase != MatchController.Phase.BIDDING \
			or _match.get_current_contender() != cpu:
		return
	# Maybe spend sanity first, then pause again so you can see what happened.
	var plan := _brain.choose_ability(_match, cpu)
	if not plan.is_empty():
		_match.use_ability(plan.ability, plan.target)
		await get_tree().create_timer(cpu_think_seconds).timeout
		if _match != match_at_start or _match.phase != MatchController.Phase.BIDDING \
				or _match.get_current_contender() != cpu:
			return
	var counts := _brain.choose_bid(_match, cpu)
	if counts.is_empty() or not _match.make_bid(counts):
		_match.call_liar()  # Every raise would claim more pills than exist.


## Wait a moment, then let the CPU brain answer the bid.
func _run_cpu_response(cpu: Contender) -> void:
	var match_at_start := _match
	await get_tree().create_timer(cpu_response_seconds).timeout
	if _match != match_at_start or _match.get_current_responder() != cpu:
		return
	if _match.forced_answer == MatchController.ForcedAnswer.LIAR:
		_match.call_liar()
	elif _match.forced_answer == MatchController.ForcedAnswer.SEEMS_LEGIT:
		_match.say_seems_legit()
	elif _brain.wants_to_call_liar(_match, cpu):
		_match.call_liar()
	else:
		_match.say_seems_legit()


# --- Player actions -----------------------------------------------------------

func _reset_draft() -> void:
	# Start from the current bid, since a raise can't go below it.
	_draft = _match.empty_counts() if _match.current_bid == null else _match.current_bid.counts.duplicate()


func _change_draft(index: int, amount: int) -> void:
	var floor_count := 0 if _match.current_bid == null else _match.current_bid.counts[index]
	_draft[index] = maxi(floor_count, _draft[index] + amount)
	_refresh()


func _on_bid_pressed() -> void:
	_match.make_bid(_draft)


## If your answer was forced, both buttons say the same thing and do the same thing.
func _on_legit_pressed() -> void:
	if _match.forced_answer == MatchController.ForcedAnswer.LIAR:
		_match.call_liar()
	else:
		_match.say_seems_legit()


func _on_liar_pressed() -> void:
	if _match.phase == MatchController.Phase.RESPONDING \
			and _match.forced_answer == MatchController.ForcedAnswer.SEEMS_LEGIT:
		_match.say_seems_legit()
	else:
		_match.call_liar()


func _on_ability_pressed(ability: SanityAbility, target: Contender) -> void:
	_match.use_ability(ability, target)


func _on_next_pressed() -> void:
	if _match.phase == MatchController.Phase.MATCH_OVER:
		_start_match()
	else:
		_match.start_next_round()


# --- Drawing ------------------------------------------------------------------

## Redraw everything from the match state. Cheap enough to call after any change.
func _refresh() -> void:
	var current := _match.get_current_contender()
	var responder := _match.get_current_responder()
	var players_turn := _match.phase == MatchController.Phase.BIDDING and not current.is_cpu
	var players_answer := responder != null and not responder.is_cpu
	var revealed := _match.phase == MatchController.Phase.ROUND_OVER \
			or _match.phase == MatchController.Phase.MATCH_OVER

	match _match.phase:
		MatchController.Phase.BIDDING:
			_status_label.text = "Round %d  |  Your bid" % _match.round_number if players_turn \
					else "Round %d  |  %s is bidding..." % [_match.round_number, current.display_name]
		MatchController.Phase.RESPONDING:
			_status_label.text = "Round %d  |  Your answer: Seems Legit or LIAR?" % _match.round_number if players_answer \
					else "Round %d  |  %s is deciding..." % [_match.round_number, responder.display_name]
		MatchController.Phase.ROUND_OVER:
			_status_label.text = "Round %d  |  Reveal" % _match.round_number
		MatchController.Phase.MATCH_OVER:
			_status_label.text = "%s wins!" % _match.winner.display_name

	var scores: PackedStringArray = []
	for contender in _match.contenders:
		scores.append("%s: %d" % [contender.display_name, contender.score])
	_scores_label.text = "Scores (first to %d):  %s" % [_match.rules.points_to_win, "   ".join(scores)]

	# One row per contender. CPU pills stay grey until the reveal.
	for child in _table_box.get_children():
		child.queue_free()
	for contender in _match.contenders:
		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%s  (sanity %d)" % [contender.display_name, contender.sanity]
		name_label.custom_minimum_size.x = 170
		row.add_child(name_label)
		for i in contender.pills.size():
			var color := contender.pills[i].color
			if contender.is_cpu and not revealed:
				# Hidden, unless YOU peeked at this pill (as it looked back then).
				color = hidden_pill_color
				for entry in _match.get_peeks_by(_match.contenders[0]):
					if entry.contender == contender and entry.index == i:
						color = entry.pill.color
			row.add_child(_make_swatch(color))
		_table_box.add_child(row)

	_bid_label.text = "Current bid: " + \
			(_match.current_bid.describe() + " (by %s)" % _match.current_bid.bidder.display_name
			if _match.current_bid != null else "none yet")

	for i in _draft.size():
		_count_labels[i].text = str(_draft[i])
		var floor_count := 0 if _match.current_bid == null else _match.current_bid.counts[i]
		_set_available(_minus_buttons[i], players_turn and _draft[i] > floor_count)
		_set_available(_plus_buttons[i], players_turn)

	var bid_error := _match.get_bid_error(_draft) if players_turn else ""
	_error_label.text = bid_error
	_set_available(_bid_button, players_turn and bid_error == "")
	for entry in _ability_buttons:
		_set_available(entry.button, players_turn and _match.get_ability_error(entry.ability, entry.target) == "")

	_set_available(_legit_button, players_answer)
	# A forced answer shows the same choice on both buttons.
	var legit_word := "Seems Legit"
	var liar_word := "LIAR!"
	if players_answer and _match.forced_answer == MatchController.ForcedAnswer.LIAR:
		legit_word = "LIAR!"
	elif players_answer and _match.forced_answer == MatchController.ForcedAnswer.SEEMS_LEGIT:
		liar_word = "Seems Legit"
	_legit_button.text = legit_word
	_liar_button.text = liar_word
	# LIAR! is for answering a bid, or on your own turn when the bid already
	# claims every pill on the table (you may also raise past it instead).
	_set_available(_liar_button, players_answer or (players_turn and _match.can_call_liar()))
	_next_button.visible = revealed
	_set_available(_next_button, revealed)
	_next_button.text = "New match" if _match.phase == MatchController.Phase.MATCH_OVER else "Next round"
	_ensure_focus()


## Enable/disable a button. Disabled buttons also can't be selected, so the
## controller's D-pad skips over them.
func _set_available(button: Button, available: bool) -> void:
	button.disabled = not available
	button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE


## If nothing usable is selected (e.g. the selected button just became
## unavailable), select the most useful available button instead.
func _ensure_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is BaseButton and not (focused as BaseButton).disabled and focused.is_visible_in_tree():
		return
	var candidates: Array[Button] = [_next_button, _legit_button, _liar_button]
	candidates.append_array(_plus_buttons)
	candidates.append(_bid_button)
	for entry in _ability_buttons:
		candidates.append(entry.button)
	for button in candidates:
		if not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
			return


func _add_log(line: String) -> void:
	_log.append(line)
	while _log.size() > log_line_count:
		_log.remove_at(0)
	_log_label.text = "\n".join(_log)


func _make_swatch(color: Color) -> ColorRect:
	var swatch := ColorRect.new()
	swatch.color = color
	swatch.custom_minimum_size = swatch_size
	return swatch


# --- Building the widgets -----------------------------------------------------

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	margin.add_child(columns)

	# Left column: state of the table and the bid controls.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 24)
	left.add_child(_status_label)
	_scores_label = Label.new()
	left.add_child(_scores_label)
	_table_box = VBoxContainer.new()
	left.add_child(_table_box)
	_bid_label = Label.new()
	_bid_label.add_theme_font_size_override("font_size", 20)
	left.add_child(_bid_label)

	var builder_title := Label.new()
	builder_title.text = "Your bid (raise at least one color, never lower one):"
	left.add_child(builder_title)
	_builder_box = VBoxContainer.new()
	left.add_child(_builder_box)

	var abilities_title := Label.new()
	abilities_title.text = "Spend sanity (on your bidding turn, before you bid):"
	left.add_child(abilities_title)
	_abilities_box = HFlowContainer.new()
	left.add_child(_abilities_box)

	_error_label = Label.new()
	_error_label.modulate = Color(1, 0.55, 0.55)
	left.add_child(_error_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	left.add_child(buttons)
	_bid_button = _make_button("Place bid", _on_bid_pressed)
	buttons.add_child(_bid_button)
	_legit_button = _make_button("Seems Legit", _on_legit_pressed)
	buttons.add_child(_legit_button)
	_liar_button = _make_button("LIAR!", _on_liar_pressed)
	buttons.add_child(_liar_button)
	_next_button = _make_button("Next round", _on_next_pressed)
	buttons.add_child(_next_button)

	# Right column: event log.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	var log_title := Label.new()
	log_title.text = "Log"
	right.add_child(log_title)
	_log_label = Label.new()
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_log_label)


## One row per bid color: swatch, name, [-], count, [+].
## Rebuilt per match in case the config's colors changed.
func _build_bid_builder() -> void:
	for child in _builder_box.get_children():
		child.queue_free()
	_count_labels.clear()
	_minus_buttons.clear()
	_plus_buttons.clear()
	for i in _match.bid_types.size():
		var pill_type := _match.bid_types[i]
		var row := HBoxContainer.new()
		row.add_child(_make_swatch(pill_type.color))
		var name_label := Label.new()
		name_label.text = pill_type.display_name
		name_label.custom_minimum_size.x = 70
		row.add_child(name_label)
		var minus := _make_button(" - ", _change_draft.bind(i, -1))
		row.add_child(minus)
		var count_label := Label.new()
		count_label.custom_minimum_size.x = 30
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count_label)
		var plus := _make_button(" + ", _change_draft.bind(i, 1))
		row.add_child(plus)
		_builder_box.add_child(row)
		_minus_buttons.append(minus)
		_count_labels.append(count_label)
		_plus_buttons.append(plus)


## One button per ability, or per (ability, opponent) for targeted abilities,
## e.g. "Peek CPU 1 (3)". Simple to reach with a controller's D-pad.
func _build_ability_buttons() -> void:
	for child in _abilities_box.get_children():
		child.queue_free()
	_ability_buttons.clear()
	for ability in _match.rules.abilities:
		var targets: Array[Contender] = [null]
		if ability.needs_target:
			targets.assign(_match.contenders.filter(func(c: Contender) -> bool: return c.is_cpu))
		for target in targets:
			var button := Button.new()
			if target == null:
				button.text = "%s (%d)" % [ability.display_name, ability.cost]
			else:
				button.text = "%s %s (%d)" % [ability.display_name, target.display_name, ability.cost]
			button.tooltip_text = ability.description
			button.pressed.connect(_on_ability_pressed.bind(ability, target))
			_abilities_box.add_child(button)
			_ability_buttons.append({"button": button, "ability": ability, "target": target})


func _make_button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	return button
