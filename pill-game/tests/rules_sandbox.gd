extends Node
## Test bench for the match rules. Open tests/rules_sandbox.tscn, press F6
## (Run Current Scene) and read the Output panel at the bottom of the editor.
##
## Part 1 checks specific rules and prints PASS / FAIL.
## Part 2 plays a whole match where every seat (even "You") is run by CpuBrain,
## or by random moves if use_cpu_brain is off.

@export var config: GameConfig = preload("res://data/game_config.tres")
## With use_cpu_brain off: chance each answerer says "Liar".
@export_range(0.0, 1.0) var liar_chance: float = 0.2
## On: every seat in the auto-played match uses CpuBrain (the real CPU logic).
## Off: random stand-in moves, which explore weirder bids.
@export var use_cpu_brain: bool = true
## Safety net so a rules bug can't freeze the editor in an endless loop.
@export var max_turns: int = 1000

var _match: MatchController
var _fail_count: int = 0
var _brain := CpuBrain.new()


func _ready() -> void:
	_run_rule_checks()
	_run_sanity_checks()
	if _fail_count == 0:
		print("All rule checks passed.")
	else:
		print("%d rule check(s) FAILED. See the red errors above." % _fail_count)
	_play_auto_match()


# --- Part 1: rule checks ------------------------------------------------------

func _run_rule_checks() -> void:
	print("=== Rule checks ===")
	var m := MatchController.new(config)
	m.start_match()

	_check(m.contenders.size() == config.cpu_count + 1, "One player + %d CPUs seated" % config.cpu_count)
	var start_size := m.rules.starting_hand_size
	_check(m.total_pills_in_play() == (config.cpu_count + 1) * start_size, "Everyone starts with %d pills" % start_size)
	_check(m.bid_types.size() >= 2, "At least two colors to bid on (%d)" % m.bid_types.size())
	_check(not m.can_call_liar(), "Can't call Liar before anyone bids")

	# Bids are one count per color. _counts() builds one from a short list, e.g. [0, 2].
	var seat := m.contenders
	_check(not m.make_bid(_counts(m, [])), "An all-zero bid is rejected")
	_check(m.make_bid(_counts(m, [0, 1])), "Opening bid %s accepted" % m.current_bid.describe())

	# After a bid, everyone else answers in turn order before anyone bids again.
	_check(m.phase == MatchController.Phase.RESPONDING, "After a bid, the others must answer it")
	_check(m.get_current_responder() == seat[1], "Seat after the bidder answers first")
	_check(not m.get_challenge_priority().has(m.current_bid.bidder), "The bidder doesn't answer their own bid")
	_check(not m.make_bid(_counts(m, [0, 2])), "No bidding while answers are pending")
	m.say_seems_legit()
	_check(m.get_current_responder() == seat[2 % seat.size()], "Then the next seat answers")
	_everyone_says_legit(m)
	_check(m.phase == MatchController.Phase.BIDDING and m.get_current_contender() == seat[1], "All said Seems Legit: the seat after the bidder bids")

	_check(not m.make_bid(_counts(m, [0, 1])), "Repeating the same bid is rejected")
	_check(not m.make_bid(_counts(m, [1, 0])), "Lowering a color is rejected, even while raising another")
	_check(m.make_bid(_counts(m, [1, 1])), "Raising one color accepted: %s" % m.current_bid.describe())
	_everyone_says_legit(m)
	_check(m.make_bid(_counts(m, [2, 2])), "Raising two colors at once accepted: %s" % m.current_bid.describe())

	# The first answerer passes, so the challenge comes from the second one.
	var bid := m.current_bid
	if seat.size() >= 3:
		m.say_seems_legit()
	# Work out the answer ourselves: count what's missing per color, and let
	# each wild (if wilds are on) cover one missing pill.
	var missing := 0
	for i in m.bid_types.size():
		missing += maxi(0, bid.counts[i] - m.count_of(m.bid_types[i]))
	var bid_true := missing <= m.count_wilds()
	var challenger := m.get_current_responder()
	var winner_expected: Contender = bid.bidder if bid_true else challenger
	var points_expected := m.total_pills_in_play() if m.rules.scoring_mode == RuleSet.ScoringMode.PILLS_ON_TABLE else 1
	var result := m.call_liar()
	_check(result != null, "Liar call accepted")
	_check(result.challenger == challenger, "The answerer who said LIAR is the challenger (%s)" % challenger.display_name)
	_check(result.bid_was_true == bid_true, "Bid is true only if every color holds (real: %s)" % str(result.actual_counts))
	_check(result.winner == winner_expected, "The right contender won the challenge (%s)" % result.winner.display_name)
	_check(result.winner.score == points_expected, "Winner scored %d point(s)" % points_expected)
	_check(result.loser.score == 0, "Loser scored nothing")
	_check(m.phase == MatchController.Phase.ROUND_OVER, "Round is over after the challenge")
	_check(not m.make_bid(_counts(m, [3, 3])), "No bidding until the next round starts")
	m.start_next_round()
	_check(m.get_current_contender() == result.loser, "Loser starts the next round")
	_check(m.current_bid == null, "Next round starts with no bid")

	# Hand growth: starting size, +1 per threshold reached, never above the cap.
	var size := start_size
	_check(m._hand_size_for_score(0) == size, "Score 0 -> %d pills" % size)
	for threshold in m.rules.hand_growth_thresholds:
		size = mini(size + 1, m.rules.max_hand_size)
		_check(m._hand_size_for_score(threshold) == size, "Score %d -> %d pills" % [threshold, size])
	_check(m._hand_size_for_score(9999) <= m.rules.max_hand_size, "Hands never exceed %d pills" % m.rules.max_hand_size)

	# A bid claiming every pill: after everyone says Seems Legit, the next bidder
	# may call Liar on their turn, or still raise past the total.
	m.make_bid(_counts(m, [m.total_pills_in_play()]))
	_everyone_says_legit(m)
	_check(m.can_call_liar(), "Bid claiming every pill: next bidder may call Liar on their turn")
	_check(_brain.choose_bid(m, m.get_current_contender()).is_empty(), "A CPU won't raise past the total (it calls Liar)")
	_check(m.make_bid(_counts(m, [m.total_pills_in_play() + 1])), "A player may still raise past the total")
	_check(m.call_liar() != null and m.last_result.bid_was_true == false, "A bid claiming more pills than exist is always a lie")


# --- Sanity checks ------------------------------------------------------------

func _run_sanity_checks() -> void:
	print("=== Sanity checks ===")
	var m := MatchController.new(config)
	# Use a private copy of the rules with side effects switched off, so these
	# checks aren't disturbed by random pill changes or blackouts.
	m.rules = config.rules.duplicate()
	m.rules.pill_change_chance = 0.0
	m.rules.blackout_chance = 0.0
	m.rules.forced_answer_chance = 0.0
	m.start_match()
	var me := m.get_current_contender()
	var opponent := m.contenders[1]
	_check(me.sanity == m.rules.starting_sanity, "Everyone starts with %d sanity" % m.rules.starting_sanity)

	var peek := _ability(m, &"peek")
	var reroll := _ability(m, &"reroll")
	var swap := _ability(m, &"swap")
	_check(peek != null and reroll != null and swap != null, "Peek, Re-roll and Swap are in the rules")
	if peek == null or reroll == null or swap == null:
		return

	_check(not m.use_ability(peek, null), "Peek needs an opponent")
	_check(not m.use_ability(peek, me), "You can't Peek at yourself")
	var before := me.sanity
	_check(m.use_ability(peek, opponent), "Peek at %s accepted" % opponent.display_name)
	_check(me.sanity == before - peek.cost, "Peek cost %d sanity" % peek.cost)
	_check(m.get_peeks_by(me).size() == 1 and m.get_peeks_by(me)[0].contender == opponent, "The peeker knows the pill")
	_check(m.get_peeks_by(opponent).is_empty() and m.get_peeks_by(m.contenders[2 % m.contenders.size()]).is_empty(), "Nobody else learns the peeked pill")

	var hand_size := me.pill_count()
	_check(m.use_ability(reroll), "Re-roll accepted")
	_check(me.pill_count() == hand_size, "Re-roll keeps the same number of pills")

	m.change_sanity(me, 100)
	_check(me.sanity == m.rules.max_sanity, "Sanity never goes above %d" % m.rules.max_sanity)
	var my_hand := me.pills
	var their_hand := opponent.pills
	_check(m.use_ability(swap, opponent), "Swap accepted")
	_check(me.pills == their_hand and opponent.pills == my_hand, "Swap exchanges the two hands")
	_check(m.revealed.is_empty() or m.revealed[0].contender == me, "Peeked info follows the pills in a swap")

	m.change_sanity(me, -100)
	_check(me.sanity == 0, "Sanity never goes below 0")
	_check(not m.use_ability(peek, opponent), "Can't spend sanity you don't have")

	m.make_bid(_counts(m, [1]))
	_check(m.get_ability_error(peek, opponent) != "", "Abilities only on your bidding turn")
	_everyone_says_legit(m)
	m.make_bid(_counts(m, [1, 1]))
	var sanity_before: Array[int] = []
	for contender in m.contenders:
		sanity_before.append(contender.sanity)
	var result := m.call_liar()
	for i in m.contenders.size():
		var contender := m.contenders[i]
		var regain := m.rules.sanity_regain_winner if contender == result.winner else m.rules.sanity_regain_others
		var expected := mini(sanity_before[i] + regain, m.rules.max_sanity)
		_check(contender.sanity == expected, "%s regains sanity at round end (%d -> %d)" % [contender.display_name, sanity_before[i], expected])

	# Side effects, with their chances forced to 100%.
	m.start_next_round()
	m.rules.pill_change_chance = 1.0
	m.rules.blackout_chance = 1.0
	m.rules.forced_answer_chance = 1.0
	for contender in m.contenders:
		m.change_sanity(contender, -100)
	var shifted: Array[int] = []
	m.pills_shifted.connect(func(_c: Contender, n: int) -> void: shifted.append(n))
	var blackouts: Array[Contender] = []
	m.blacked_out.connect(func(c: Contender) -> void: blackouts.append(c))
	m.make_bid(_counts(m, [1]))
	_check(m.forced_answer != MatchController.ForcedAnswer.NONE, "At low sanity, an answer can be forced")
	if m.forced_answer == MatchController.ForcedAnswer.LIAR:
		_check(not m.can_say_seems_legit(), "Forced LIAR!: Seems Legit isn't allowed")
	else:
		_check(not m.can_call_liar(), "Forced Seems Legit: LIAR! isn't allowed")
	m.rules.forced_answer_chance = 0.0
	m.forced_answer = MatchController.ForcedAnswer.NONE
	_everyone_says_legit(m)
	_check(blackouts.size() == m.contenders.size() - 1, "At low sanity, players black out and lose their turn (%d skipped)" % blackouts.size())
	_check(not shifted.is_empty() and shifted[0] > 0, "At low sanity, pills change color at the start of the turn")


func _ability(m: MatchController, id: StringName) -> SanityAbility:
	for ability in m.rules.abilities:
		if ability.id == id:
			return ability
	return null


func _everyone_says_legit(m: MatchController) -> void:
	while m.phase == MatchController.Phase.RESPONDING:
		m.say_seems_legit()


## Build a full counts array: `first` fills the first colors, the rest are 0.
func _counts(m: MatchController, first: Array) -> Array[int]:
	var counts := m.empty_counts()
	for i in mini(first.size(), counts.size()):
		counts[i] = first[i]
	return counts




func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS  " + label)
	else:
		_fail_count += 1
		push_error("FAIL  " + label)


# --- Part 2: a full auto-played match -----------------------------------------

func _play_auto_match() -> void:
	print("\n=== Auto-played match ===")
	_match = MatchController.new(config)
	_match.round_started.connect(_on_round_started)
	_match.bid_made.connect(_on_bid_made)
	_match.challenge_resolved.connect(_on_challenge_resolved)
	_match.points_scored.connect(_on_points_scored)
	_match.hand_size_changed.connect(_on_hand_size_changed)
	_match.match_won.connect(_on_match_won)
	_match.ability_used.connect(func(_u: Contender, _a: SanityAbility, _t: Contender, text: String) -> void: print("  * " + text))
	_match.pills_shifted.connect(func(c: Contender, n: int) -> void: print("  * %s: %d pill(s) changed color" % [c.display_name, n]))
	_match.blacked_out.connect(func(c: Contender) -> void: print("  * %s blacks out!" % c.display_name))
	_match.answer_forced.connect(func(c: Contender, _f: MatchController.ForcedAnswer) -> void: print("  * %s's answer is forced" % c.display_name))
	_match.start_match()

	var turns := 0
	while _match.phase != MatchController.Phase.MATCH_OVER and turns < max_turns:
		turns += 1
		if _match.phase == MatchController.Phase.ROUND_OVER:
			_match.start_next_round()
		else:
			_take_stand_in_turn()
	if _match.phase != MatchController.Phase.MATCH_OVER:
		push_error("Match didn't finish within %d turns. Something is wrong with the rules." % max_turns)


## One step of the match: either the current responder answers the bid, or
## the current bidder bids. With use_cpu_brain off, moves are random.
func _take_stand_in_turn() -> void:
	if _match.phase == MatchController.Phase.RESPONDING:
		var responder := _match.get_current_responder()
		var liar := _brain.wants_to_call_liar(_match, responder) if use_cpu_brain else randf() < liar_chance
		if _match.forced_answer != MatchController.ForcedAnswer.NONE:
			liar = _match.forced_answer == MatchController.ForcedAnswer.LIAR
		if liar:
			_match.call_liar()
		else:
			print("  %s: Seems legit." % responder.display_name)
			_match.say_seems_legit()
		return

	var counts: Array[int] = []
	if use_cpu_brain:
		var plan := _brain.choose_ability(_match, _match.get_current_contender())
		if not plan.is_empty():
			_match.use_ability(plan.ability, plan.target)
		counts = _brain.choose_bid(_match, _match.get_current_contender())
	else:
		counts = _match.empty_counts() if _match.current_bid == null else _match.current_bid.counts.duplicate()
		for step in randi_range(1, 2):
			counts[randi() % counts.size()] += 1
	if counts.is_empty() or not _match.make_bid(counts):
		_match.call_liar()  # No raise possible, so Liar is forced.


func _on_round_started(round_number: int) -> void:
	print("\n--- Round %d (%d pills on the table) ---" % [round_number, _match.total_pills_in_play()])
	for contender in _match.contenders:
		print("  %s: %s" % [contender.display_name, contender.describe_pills()])


func _on_bid_made(bid: Bid) -> void:
	print("  %s -> bid %s" % [bid.bidder.display_name, bid.describe()])


func _on_challenge_resolved(result: ChallengeResult) -> void:
	var actual := Bid.new(_match.bid_types, result.actual_counts, null)
	print("  %s -> LIAR on %s! Really on the table: %s, so the bid was %s." % [
		result.challenger.display_name,
		result.bid.describe(),
		actual.describe(),
		"TRUE" if result.bid_was_true else "FALSE",
	])


func _on_points_scored(contender: Contender, points: int) -> void:
	var scores: PackedStringArray = []
	for c in _match.contenders:
		scores.append("%s %d (sanity %d)" % [c.display_name, c.score, c.sanity])
	print("  %s scores %d. Scores: %s" % [contender.display_name, points, ", ".join(scores)])


func _on_hand_size_changed(new_size: int) -> void:
	print("  ** A score threshold was passed: hands grow to %d pills next round **" % new_size)


func _on_match_won(winner: Contender) -> void:
	print("\n=== %s wins after %d rounds ===" % [winner.display_name, _match.round_number])
