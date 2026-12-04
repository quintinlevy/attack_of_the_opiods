class_name MatchRunner
extends Node
## Runs a match: owns the MatchController (the referee), plays the CPUs with a
## short pause before each move, and takes the player's actions.
##
## Any screen (the 2D play test, the 3D table, a HUD) uses the same runner, so
## how a match flows is written once. A screen:
##   1. connects to `match_started` and, in its handler, connects to whichever
##      MatchController signals it wants to show (they fire right after);
##   2. calls the player_* methods when the player acts;
##   3. asks `match_controller` (or the helpers here) what's going on.
## The runner never draws anything.

## Emitted with a fresh MatchController just BEFORE its first round starts,
## so listeners can connect to its signals and not miss round 1.
signal match_started(controller: MatchController)

@export var config: GameConfig = preload("res://data/game_config.tres")
## Start a match as soon as the scene starts. Turn off to call start_match() yourself.
@export var auto_start: bool = true
## Pause before each CPU bid, so you can follow what's happening.
@export_range(0.0, 10.0, 0.05) var cpu_think_seconds: float = 0.9
## Pause before each CPU answers a bid ("Seems Legit" or "LIAR!").
@export_range(0.0, 10.0, 0.05) var cpu_response_seconds: float = 1.5

@export_group("Debug")
## Let the CPU brain play your seat too, so a whole match runs by itself.
## Handy while a screen has no controls for the player yet.
@export var cpu_plays_for_player: bool = false
## After a round ends, start the next one by itself after this many seconds
## (0 = wait for next_round()).
@export_range(0.0, 30.0, 0.1) var auto_next_round_seconds: float = 0.0
## Print every event to the Output panel.
@export var print_events: bool = false

## The current match's referee. Null until the first match starts.
var match_controller: MatchController

var _brain := CpuBrain.new()


func _ready() -> void:
	if auto_start:
		# Deferred so screens' _ready (which may connect to match_started) runs first.
		start_match.call_deferred()


## Start a new match, discarding any match in progress.
func start_match() -> void:
	match_controller = MatchController.new(config)
	match_controller.turn_started.connect(_on_turn_started)
	match_controller.response_requested.connect(_on_response_requested)
	match_controller.challenge_resolved.connect(_on_challenge_resolved)
	if print_events:
		_connect_printing(match_controller)
	match_started.emit(match_controller)
	match_controller.start_match()


## Start the next round, or a new match if the last one is over.
func next_round() -> void:
	if match_controller == null or match_controller.phase == MatchController.Phase.MATCH_OVER:
		start_match()
	elif match_controller.phase == MatchController.Phase.ROUND_OVER:
		match_controller.start_next_round()


# --- Asking about the player ---------------------------------------------------

## The human's contender (the first non-CPU one).
func get_player() -> Contender:
	if match_controller == null:
		return null
	for contender in match_controller.contenders:
		if not contender.is_cpu:
			return contender
	return null


## True when it's the player's turn to bid.
func is_players_turn() -> bool:
	return match_controller != null \
			and match_controller.phase == MatchController.Phase.BIDDING \
			and _is_player(match_controller.get_current_contender())


## True when the player must answer the current bid.
func is_players_answer() -> bool:
	return match_controller != null and _is_player(match_controller.get_current_responder())


# --- Player actions -------------------------------------------------------------
# Each returns false (and does nothing) if the player can't do that right now.

func player_bid(counts: Array[int]) -> bool:
	if not is_players_turn():
		return false
	return match_controller.make_bid(counts)


func player_use_ability(ability: SanityAbility, target: Contender = null) -> bool:
	if not is_players_turn():
		return false
	return match_controller.use_ability(ability, target)


## "Seems Legit". If the player's answer was forced, the forced answer is given
## instead, whichever button they pressed.
func player_seems_legit() -> bool:
	if not is_players_answer():
		return false
	if match_controller.forced_answer == MatchController.ForcedAnswer.LIAR:
		match_controller.call_liar()
	else:
		match_controller.say_seems_legit()
	return true


## "LIAR!": answering a bid, or on the player's own turn when the bid already
## claims every pill on the table. Forced answers apply as above.
func player_call_liar() -> bool:
	if is_players_answer():
		if match_controller.forced_answer == MatchController.ForcedAnswer.SEEMS_LEGIT:
			match_controller.say_seems_legit()
		else:
			match_controller.call_liar()
		return true
	if is_players_turn() and match_controller.can_call_liar():
		match_controller.call_liar()
		return true
	return false


# --- CPU play -------------------------------------------------------------------

func _on_turn_started(contender: Contender) -> void:
	if _cpu_controls(contender):
		_run_cpu_turn(contender)


func _on_response_requested(contender: Contender) -> void:
	if _cpu_controls(contender):
		_run_cpu_response(contender)


func _on_challenge_resolved(_result: ChallengeResult) -> void:
	if auto_next_round_seconds <= 0.0:
		return
	var controller := match_controller
	await get_tree().create_timer(auto_next_round_seconds).timeout
	if controller == match_controller:
		next_round()


## Wait a moment, then let the CPU brain pick a bid (maybe spending sanity first).
func _run_cpu_turn(cpu: Contender) -> void:
	var controller := match_controller
	await get_tree().create_timer(cpu_think_seconds).timeout
	# Things may have changed while we waited (e.g. a new match was started).
	if not _still_bidding(controller, cpu):
		return
	var plan := _brain.choose_ability(controller, cpu)
	if not plan.is_empty():
		controller.use_ability(plan.ability, plan.target)
		# Pause again so the ability can be seen before the bid.
		await get_tree().create_timer(cpu_think_seconds).timeout
		if not _still_bidding(controller, cpu):
			return
	var counts := _brain.choose_bid(controller, cpu)
	if counts.is_empty() or not controller.make_bid(counts):
		controller.call_liar()  # Every raise would claim more pills than exist.


## Wait a moment, then let the CPU brain answer the bid.
func _run_cpu_response(cpu: Contender) -> void:
	var controller := match_controller
	await get_tree().create_timer(cpu_response_seconds).timeout
	if controller != match_controller or controller.get_current_responder() != cpu:
		return
	if controller.forced_answer == MatchController.ForcedAnswer.LIAR:
		controller.call_liar()
	elif controller.forced_answer == MatchController.ForcedAnswer.SEEMS_LEGIT:
		controller.say_seems_legit()
	elif _brain.wants_to_call_liar(controller, cpu):
		controller.call_liar()
	else:
		controller.say_seems_legit()


func _still_bidding(controller: MatchController, cpu: Contender) -> bool:
	return controller == match_controller \
			and controller.phase == MatchController.Phase.BIDDING \
			and controller.get_current_contender() == cpu


func _cpu_controls(contender: Contender) -> bool:
	return contender != null and (contender.is_cpu or cpu_plays_for_player)


func _is_player(contender: Contender) -> bool:
	return contender != null and not contender.is_cpu


# --- Debug printing -------------------------------------------------------------

func _connect_printing(c: MatchController) -> void:
	c.round_started.connect(func(n: int) -> void:
		print("--- Round %d: %d pills each ---" % [n, c.hand_size]))
	c.bid_made.connect(func(bid: Bid) -> void:
		print("%s bids %s" % [bid.bidder.display_name, bid.describe()]))
	c.seems_legit_said.connect(func(who: Contender) -> void:
		print("  %s: \"Seems legit.\"" % who.display_name))
	c.ability_used.connect(func(_u: Contender, _a: SanityAbility, _t: Contender, text: String) -> void:
		print("* " + text))
	c.blacked_out.connect(func(who: Contender) -> void:
		print("* %s blacks out and loses their turn!" % who.display_name))
	c.pills_shifted.connect(func(who: Contender, n: int) -> void:
		print("* %s's pills shift (%d changed)." % [who.display_name, n]))
	c.challenge_resolved.connect(func(r: ChallengeResult) -> void:
		print("  %s: \"LIAR!\"  The bid was %s." % [r.challenger.display_name,
				"TRUE" if r.bid_was_true else "FALSE"]))
	c.points_scored.connect(func(who: Contender, points: int) -> void:
		print("%s scores %d (total %d)." % [who.display_name, points, who.score]))
	c.match_won.connect(func(who: Contender) -> void:
		print("=== %s wins the match! ===" % who.display_name))
