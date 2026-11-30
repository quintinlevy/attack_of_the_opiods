class_name MatchController
extends RefCounted
## The referee. Holds the state of one match and enforces the rules.
##
## It has no nodes, no 3D and no UI. Other code drives it by calling
## make_bid() / call_liar() / start_next_round(), and finds out what happened by
## connecting to its signals. That keeps the rules testable on their own and lets
## the 3D table, a HUD, or a test script all use the same referee.
##
## Flow of a match:
##   start_match()  -> round 1 starts, contender 0 (the human) bids first
##   make_bid(counts) -> phase becomes RESPONDING. `counts` has one number per
##                     bid color (see bid_types), e.g. [0, 2, 3, 0]
##   RESPONDING: every other contender answers the bid, one at a time, in turn
##                     order starting with the seat after the bidder:
##     say_seems_legit() -> the next contender answers. If everyone says it,
##                     the seat after the bidder makes the next bid (BIDDING).
##     call_liar()    -> reveal; the winner of the challenge scores points and
##                     the phase becomes ROUND_OVER (or MATCH_OVER if they
##                     reached RuleSet.points_to_win)
##   start_next_round() -> everyone gets a fresh hand (bigger, if a score
##                     threshold was passed) and the loser bids first
##
## Sanity: during their bidding turn, a contender may spend sanity on abilities
## (use_ability). Low sanity causes side effects at the start of a bidding turn
## (pills changing color, blacking out) and when answering a bid (a forced
## answer). Everyone regains some sanity at the end of each round.
##
## Special case: if a bid already claims every pill on the table and everyone
## still says "Seems Legit", the next bidder may call "Liar" on their turn
## instead of bidding. (Bids may claim more pills than exist; they're just
## guaranteed lies. CpuBrain never makes them, the human player may.)

## BIDDING: get_current_contender() must bid.
## RESPONDING: get_current_responder() must say "Seems Legit" or "Liar".
enum Phase { NOT_STARTED, BIDDING, RESPONDING, ROUND_OVER, MATCH_OVER }
## A low-sanity side effect can force a responder's answer.
enum ForcedAnswer { NONE, SEEMS_LEGIT, LIAR }

signal round_started(round_number: int)
signal turn_started(contender: Contender)
signal bid_made(bid: Bid)
## It's `contender`'s turn to answer the current bid (Seems Legit or Liar).
signal response_requested(contender: Contender)
signal seems_legit_said(contender: Contender)
signal sanity_changed(contender: Contender, new_value: int)
## `description` is a public, log-ready line. It never contains private info
## such as the color a Peek saw (see pill_peeked for that).
signal ability_used(user: Contender, ability: SanityAbility, target: Contender, description: String)
## Side effect: `count` of this contender's pills changed color.
signal pills_shifted(contender: Contender, count: int)
## Side effect: this contender blacked out and loses their bidding turn.
signal blacked_out(contender: Contender)
## PRIVATE: `viewer` saw that one of `target`'s pills is `pill`. Only show this
## to the viewer (e.g. the HUD shows it only when the viewer is the human).
signal pill_peeked(viewer: Contender, target: Contender, pill: PillType)
## Side effect: this contender's answer to the current bid is forced.
signal answer_forced(contender: Contender, forced: ForcedAnswer)
signal challenge_resolved(result: ChallengeResult)
signal points_scored(contender: Contender, points: int)
## Emitted when a score threshold is passed. The new size applies from the next round.
signal hand_size_changed(new_size: int)
signal match_won(winner: Contender)

var config: GameConfig
var rules: RuleSet
## The colors a bid has a count for, in a fixed order: every available pill
## type except wilds. Bid.counts[i] goes with bid_types[i].
var bid_types: Array[PillType] = []
## Seat order. Index 0 is always the human player.
var contenders: Array[Contender] = []
## null until someone opens the round with a bid.
var current_bid: Bid = null
## Index into `contenders` of whoever's turn it is to bid.
var current_index: int = 0
var round_number: int = 0
## How many pills each contender is dealt per round. Grows with the scores.
var hand_size: int = 0
var phase: Phase = Phase.NOT_STARTED
var winner: Contender = null
## The most recent "Liar" call, kept so the UI can show the reveal.
var last_result: ChallengeResult = null

## Pills seen with Peek this round. PRIVATE: only the "viewer" knows each one.
## Each entry is {"viewer": Contender, "contender": Contender, "index": int,
## "pill": PillType} where "pill" is the color at the moment of the peek (it can
## go stale if the pill changes). Use get_peeks_by() to read one player's.
var revealed: Array[Dictionary] = []
## Forced answer for the current responder (NONE most of the time).
var forced_answer: ForcedAnswer = ForcedAnswer.NONE

var _rng := RandomNumberGenerator.new()
## Who still has to answer the current bid, in order. Front = answering now.
var _responders: Array[Contender] = []


func _init(p_config: GameConfig) -> void:
	config = p_config
	# Fall back to default rules so a config without a RuleSet still works.
	rules = config.rules if config.rules != null else RuleSet.new()
	if config.rng_seed != 0:
		_rng.seed = config.rng_seed
	else:
		_rng.randomize()
	for pill_type in config.available_pill_types:
		if not pill_type.is_wild:
			bid_types.append(pill_type)


# --- Starting -----------------------------------------------------------------

func start_match() -> void:
	assert(not config.available_pill_types.is_empty(), "GameConfig has no available_pill_types.")
	contenders.clear()
	contenders.append(Contender.new(0, config.player_name, false, rules.starting_sanity))
	for i in config.cpu_count:
		var cpu_name: String = config.cpu_name_format % (i + 1)
		contenders.append(Contender.new(i + 1, cpu_name, true, rules.starting_sanity))
	hand_size = rules.starting_hand_size
	round_number = 0
	winner = null
	last_result = null
	_begin_round(0)


## Call this after a challenge (phase == ROUND_OVER) once the UI has finished
## showing the reveal. It's a separate step on purpose so the game can pause.
func start_next_round() -> void:
	if phase != Phase.ROUND_OVER:
		return
	_begin_round(contenders.find(last_result.loser))


## Every round, every contender gets a brand-new random hand.
func _begin_round(starting_index: int) -> void:
	round_number += 1
	current_bid = null
	revealed.clear()
	for contender in contenders:
		contender.pills = _draw_pills(hand_size)
	round_started.emit(round_number)
	_start_turn(starting_index)


## Hand the bidding turn to contenders[index], applying low-sanity side
## effects first. A contender who blacks out is skipped and the next seat
## gets the turn (at most one full lap, so someone always gets to bid).
func _start_turn(index: int) -> void:
	phase = Phase.BIDDING
	for skipped in contenders.size():
		current_index = index
		var contender := contenders[index]
		_maybe_shift_pills(contender)
		var is_last_chance := skipped == contenders.size() - 1
		if not is_last_chance and contender.sanity <= rules.blackout_threshold \
				and _rng.randf() < rules.blackout_chance:
			blacked_out.emit(contender)
			index = (index + 1) % contenders.size()
			continue
		break
	turn_started.emit(get_current_contender())


## Side effect: at low sanity, each pill may turn into a different color.
func _maybe_shift_pills(contender: Contender) -> void:
	if contender.sanity > rules.pill_change_threshold:
		return
	var types := config.available_pill_types
	if types.size() < 2:
		return
	var changed := 0
	for i in contender.pills.size():
		if _rng.randf() < rules.pill_change_chance:
			var new_pill := contender.pills[i]
			while new_pill == contender.pills[i]:
				new_pill = types[_rng.randi_range(0, types.size() - 1)]
			contender.pills[i] = new_pill
			changed += 1
	if changed > 0:
		pills_shifted.emit(contender, changed)


# --- Questions other code can ask ---------------------------------------------

func get_current_contender() -> Contender:
	return contenders[current_index]


func get_leading_score() -> int:
	var best := 0
	for contender in contenders:
		best = maxi(best, contender.score)
	return best


func total_pills_in_play() -> int:
	var total := 0
	for contender in contenders:
		total += contender.pill_count()
	return total


## How many pills of exactly this color are on the whole table right now.
func count_of(pill_type: PillType) -> int:
	var total := 0
	for contender in contenders:
		for pill in contender.pills:
			if pill.id == pill_type.id:
				total += 1
	return total


## How many wild pills are on the table (always 0 when wilds are turned off).
func count_wilds() -> int:
	if not rules.wilds_enabled:
		return 0
	var total := 0
	for contender in contenders:
		for pill in contender.pills:
			if pill.is_wild:
				total += 1
	return total


## A count of 0 for every bid color. Handy starting point for building a bid.
func empty_counts() -> Array[int]:
	var counts: Array[int] = []
	counts.resize(bid_types.size())
	counts.fill(0)
	return counts


## Returns "" if the current contender may make this bid, otherwise a short
## reason. The HUD can show the reason to the player.
func get_bid_error(counts: Array[int]) -> String:
	if phase == Phase.RESPONDING:
		return "Wait until everyone has answered the last bid."
	if phase != Phase.BIDDING:
		return "No round in progress."
	if counts.size() != bid_types.size():
		return "A bid needs one count per color (%d)." % bid_types.size()
	var claimed := 0
	for count in counts:
		if count < 0:
			return "Counts can't be negative."
		claimed += count
	if claimed < 1:
		return "Bid at least 1 pill."
	if current_bid == null:
		return ""  # Any opening bid within those limits is fine.

	# A raise may never lower a color, and must raise at least one color.
	var raised_any := false
	for i in counts.size():
		if counts[i] < current_bid.counts[i]:
			return "You can't lower %s below %d." % [bid_types[i].display_name, current_bid.counts[i]]
		if counts[i] > current_bid.counts[i]:
			raised_any = true
	if not raised_any:
		return "Raise at least one color above %s." % current_bid.describe()
	return ""


func is_valid_bid(counts: Array[int]) -> bool:
	return get_bid_error(counts) == ""


## Whoever must answer the current bid right now (null outside RESPONDING).
func get_current_responder() -> Contender:
	if phase != Phase.RESPONDING or _responders.is_empty():
		return null
	return _responders[0]


## Answer order for the current bid: everyone except the bidder, in turn order
## starting with the seat after the bidder. Earlier seats get first chance to
## call "Liar".
func get_challenge_priority() -> Array[Contender]:
	var order: Array[Contender] = []
	if current_bid == null:
		return order
	var bidder_index := contenders.find(current_bid.bidder)
	for step in range(1, contenders.size()):
		order.append(contenders[(bidder_index + step) % contenders.size()])
	return order


## True when the current bid claims at least as many pills as are on the
## table, so any further raise would claim pills that can't exist.
func bid_claims_every_pill() -> bool:
	return current_bid != null and current_bid.total() >= total_pills_in_play()


## Can call_liar() be used right now? Yes while answering a bid. During
## BIDDING only when the current bid already claims every pill on the table.
func can_call_liar() -> bool:
	if current_bid == null:
		return false
	if phase == Phase.RESPONDING:
		return forced_answer != ForcedAnswer.SEEMS_LEGIT
	return phase == Phase.BIDDING and bid_claims_every_pill() \
			and get_current_contender() != current_bid.bidder


## Can the current responder say "Seems Legit"? (Not if LIAR! was forced.)
func can_say_seems_legit() -> bool:
	return phase == Phase.RESPONDING and forced_answer != ForcedAnswer.LIAR


## Returns "" if the current bidder may use `ability` on `target` right now,
## otherwise a short reason.
func get_ability_error(ability: SanityAbility, target: Contender = null) -> String:
	if phase != Phase.BIDDING:
		return "Abilities can only be used on your bidding turn."
	var user := get_current_contender()
	if user.sanity < ability.cost:
		return "Not enough sanity (%d needed)." % ability.cost
	if ability.needs_target and (target == null or target == user):
		return "Pick an opponent."
	return ""


# --- Actions ------------------------------------------------------------------

## The current contender raises. Returns false (and changes nothing) if the
## bid isn't legal; use get_bid_error() to find out why.
func make_bid(counts: Array[int]) -> bool:
	if not is_valid_bid(counts):
		return false
	current_bid = Bid.new(bid_types, counts, get_current_contender())
	bid_made.emit(current_bid)
	# Everyone else now answers the bid, in priority order.
	_responders = get_challenge_priority()
	phase = Phase.RESPONDING
	_request_response()
	return true


## The current bidder spends sanity on an ability. Returns false (and changes
## nothing) if it isn't allowed; get_ability_error() says why.
func use_ability(ability: SanityAbility, target: Contender = null) -> bool:
	if get_ability_error(ability, target) != "":
		return false
	var user := get_current_contender()
	change_sanity(user, -ability.cost)
	var description := ability.apply(self, user, target)
	ability_used.emit(user, ability, target, description)
	return true


## The current responder believes the bid. Moves on to the next responder, or,
## once everyone has said it, to the next bidder.
func say_seems_legit() -> void:
	if phase != Phase.RESPONDING:
		return
	if not can_say_seems_legit():
		return
	var responder: Contender = _responders.pop_front()
	seems_legit_said.emit(responder)
	if not _responders.is_empty():
		_request_response()
		return
	_start_turn((contenders.find(current_bid.bidder) + 1) % contenders.size())


## Ask the next responder for an answer, rolling for a forced answer first.
func _request_response() -> void:
	var responder := _responders[0]
	forced_answer = ForcedAnswer.NONE
	if responder.sanity <= rules.forced_answer_threshold and _rng.randf() < rules.forced_answer_chance:
		forced_answer = ForcedAnswer.LIAR if _rng.randf() < 0.5 else ForcedAnswer.SEEMS_LEGIT
		answer_forced.emit(responder, forced_answer)
	response_requested.emit(responder)


## Call "Liar" on the current bid. The caller is the current responder (or,
## in the forced case, the current bidder). Returns the result, or null if
## calling isn't allowed right now.
func call_liar() -> ChallengeResult:
	if not can_call_liar():
		return null
	var challenger := get_current_responder() if phase == Phase.RESPONDING else get_current_contender()
	_responders.clear()
	forced_answer = ForcedAnswer.NONE
	# Set right away so anything reacting to the signals below sees the round as over.
	phase = Phase.ROUND_OVER

	var result := ChallengeResult.new()
	result.bid = current_bid
	result.challenger = challenger
	# Snapshot every hand for the reveal.
	for contender in contenders:
		result.revealed_pills[contender] = contender.pills.duplicate()

	# The bid is true only if EVERY color has at least its claimed count.
	# With wilds on, each wild pill can make up for one missing pill of any color.
	var shortfall := 0
	for i in bid_types.size():
		var actual := count_of(bid_types[i])
		result.actual_counts.append(actual)
		shortfall += maxi(0, current_bid.counts[i] - actual)
	result.wilds_used = mini(shortfall, count_wilds())
	result.bid_was_true = shortfall <= count_wilds()
	if result.bid_was_true:
		result.winner = current_bid.bidder
		result.loser = result.challenger
	else:
		result.winner = result.challenger
		result.loser = current_bid.bidder

	result.points_awarded = _points_for_round()
	result.winner.score += result.points_awarded

	# End of round: everyone regains some sanity (the winner a bit less).
	for contender in contenders:
		var regain := rules.sanity_regain_winner if contender == result.winner else rules.sanity_regain_others
		change_sanity(contender, regain)

	last_result = result
	phase = Phase.ROUND_OVER
	challenge_resolved.emit(result)
	points_scored.emit(result.winner, result.points_awarded)

	if result.winner.score >= rules.points_to_win:
		winner = result.winner
		phase = Phase.MATCH_OVER
		match_won.emit(winner)
		return result

	var new_size := _hand_size_for_score(get_leading_score())
	if new_size != hand_size:
		hand_size = new_size
		hand_size_changed.emit(hand_size)
	return result


# --- Tools for sanity abilities -------------------------------------------------

## Add (or, with a negative amount, remove) sanity, kept between 0 and max.
func change_sanity(contender: Contender, amount: int) -> void:
	var new_value := clampi(contender.sanity + amount, 0, rules.max_sanity)
	if new_value != contender.sanity:
		contender.sanity = new_value
		sanity_changed.emit(contender, new_value)


## Random whole number from `from` to `to` (inclusive), from the match's RNG
## so a fixed rng_seed replays the same way.
func random_int(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## Privately show `viewer` one of `target`'s pills. Returns that pill.
func reveal_pill(viewer: Contender, target: Contender, index: int) -> PillType:
	var pill := target.pills[index]
	revealed.append({"viewer": viewer, "contender": target, "index": index, "pill": pill})
	pill_peeked.emit(viewer, target, pill)
	return pill


## The peeks `viewer` has made this round (see `revealed` for the entry format).
func get_peeks_by(viewer: Contender) -> Array[Dictionary]:
	var peeks: Array[Dictionary] = []
	for entry in revealed:
		if entry.viewer == viewer:
			peeks.append(entry)
	return peeks


## Give `contender` a fresh random hand of the same size.
func reroll_hand(contender: Contender) -> void:
	contender.pills = _draw_pills(contender.pill_count())
	_forget_reveals(contender)


func swap_hands(a: Contender, b: Contender) -> void:
	var temp := a.pills
	a.pills = b.pills
	b.pills = temp
	# Peeked info followed the pills to their new owner.
	for entry in revealed:
		if entry.contender == a:
			entry.contender = b
		elif entry.contender == b:
			entry.contender = a


## Old peeks at this hand no longer apply once it's been replaced.
func _forget_reveals(contender: Contender) -> void:
	revealed.assign(revealed.filter(func(entry: Dictionary) -> bool: return entry.contender != contender))


# --- Helpers ------------------------------------------------------------------

func _points_for_round() -> int:
	match rules.scoring_mode:
		RuleSet.ScoringMode.PILLS_ON_TABLE:
			return total_pills_in_play()
		_:
			return 1


## Starting size, +1 for every threshold the leading score has reached, capped.
func _hand_size_for_score(score: int) -> int:
	var size := rules.starting_hand_size
	for threshold in rules.hand_growth_thresholds:
		if score >= threshold:
			size += 1
	return mini(size, rules.max_hand_size)


## Draw `count` random pills from the configured types, sorted in the same
## order as available_pill_types so a hand reads nicely.
func _draw_pills(count: int) -> Array[PillType]:
	var types := config.available_pill_types
	var hand: Array[PillType] = []
	for i in count:
		hand.append(types[_rng.randi_range(0, types.size() - 1)])
	hand.sort_custom(func(a: PillType, b: PillType) -> bool:
		return types.find(a) < types.find(b))
	return hand
