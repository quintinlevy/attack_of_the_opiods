class_name CpuBrain
extends RefCounted
## A very simple CPU decision-maker, so there's someone to play against.
## It plays fair: it only looks at its own pills and the public bid.
##
## How it thinks:
##   1. Guess how many of each color are on the table: its own pills, plus any
##      pills it saw with its own Peeks, plus an equal share of the rest.
##   2. When answering someone's bid: if it claims clearly more than that
##      guess, say "Liar", otherwise "Seems Legit".
##   3. When opening a round: bid its best color at roughly the count it
##      expects (scaled by opening_boldness), so a bigger table means a bigger
##      opening bid. E.g. 3 players x 3 pills: usually 2, not 1.
##      When raising: raise the one color that keeps the bid most believable
##      (sometimes it bluffs with a random raise instead).
##   Sanity: before bidding it sometimes Peeks at an opponent, but only if that
##   keeps its sanity above the level where side effects start.
##
## Placeholder: later, CpuProfile resources will set these numbers per CPU so
## each opponent has its own personality.

## How many pills a bid may exceed the CPU's guess before it calls "Liar".
## Higher = more trusting, lower = more suspicious.
var trust_margin: float = 0.5
## Chance (0 to 1) to make a random legal raise instead of the most believable one.
var bluff_chance: float = 0.15
## Chance (0 to 1) to use Peek on its bidding turn, when it can afford it safely.
var peek_chance: float = 0.35
## Opening bid = expected count of its best color x this, +/- a little
## randomness. 1.0 = bid exactly what it expects; lower = more cautious.
var opening_boldness: float = 0.7
## Random spread (in pills) added to the opening bid before rounding.
var opening_jitter: float = 0.4

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Sanity: pick an ability to use before bidding. Returns {} for none, or
## {"ability": SanityAbility, "target": Contender}. Only Peek for now, and only
## when the CPU stays above the side-effect threshold afterwards.
func choose_ability(m: MatchController, me: Contender) -> Dictionary:
	if _rng.randf() >= peek_chance:
		return {}
	for ability in m.rules.abilities:
		if ability.id != &"peek":
			continue
		if me.sanity - ability.cost <= m.rules.pill_change_threshold:
			return {}
		var opponents: Array[Contender] = []
		for contender in m.contenders:
			if contender != me:
				opponents.append(contender)
		var target := opponents[_rng.randi_range(0, opponents.size() - 1)]
		if m.get_ability_error(ability, target) == "":
			return {"ability": ability, "target": target}
	return {}


## Step 2: does `me` call "Liar" on the current bid? (false = "Seems Legit")
func wants_to_call_liar(m: MatchController, me: Contender) -> bool:
	if m.current_bid == null or m.current_bid.bidder == me:
		return false
	return _doubt(m.current_bid.counts, _expected_counts(m, me), _expected_wilds(m, me)) > trust_margin


## Step 3: the counts `me` bids. CPUs never claim more pills than exist on the
## table; if every raise would, this returns an EMPTY array, meaning "Liar".
func choose_bid(m: MatchController, me: Contender) -> Array[int]:
	var expected := _expected_counts(m, me)
	var expected_wilds := _expected_wilds(m, me)
	if m.current_bid == null:
		return _choose_opening(m, expected)
	var base: Array[int] = m.empty_counts() if m.current_bid == null else m.current_bid.counts.duplicate()
	var options: Array = []  # each entry is an Array[int]
	var best: Array[int] = []
	var best_doubt := INF
	for i in base.size():
		var candidate: Array[int] = base.duplicate()
		candidate[i] += 1
		if not m.is_valid_bid(candidate) or _total(candidate) > m.total_pills_in_play():
			continue
		options.append(candidate)
		# Mostly care about believability; break ties by preferring the color
		# with the most room left (usually the one the CPU holds most of).
		var room := expected[i] - candidate[i]
		var doubt := _doubt(candidate, expected, expected_wilds) - room * 0.01
		if doubt < best_doubt:
			best_doubt = doubt
			best = candidate

	if options.is_empty():
		return best  # Empty: no raise possible.
	if _rng.randf() < bluff_chance:
		var bluff: Array[int] = options[_rng.randi_range(0, options.size() - 1)]
		return bluff
	return best


func _total(counts: Array[int]) -> int:
	var sum := 0
	for count in counts:
		sum += count
	return sum


## Opening bid: pick the color it expects most of (ties broken randomly) and
## bid close to that expected count, never less than 1.
func _choose_opening(m: MatchController, expected: Array[float]) -> Array[int]:
	var best_index := 0
	var best_expected := -1.0
	for i in expected.size():
		var score := expected[i] + _rng.randf() * 0.01  # tiny random tie-break
		if score > best_expected:
			best_expected = score
			best_index = i
	var amount := roundi(expected[best_index] * opening_boldness + _rng.randf_range(-opening_jitter, opening_jitter))
	var counts := m.empty_counts()
	counts[best_index] = clampi(amount, 1, m.total_pills_in_play())
	return counts


## Step 1: for each bid color: own count + other players' pills it Peeked at +
## a fair share of the pills still hidden.
func _expected_counts(m: MatchController, me: Contender) -> Array[float]:
	var known: Array[PillType] = _known_other_pills(m, me)
	var unseen := m.total_pills_in_play() - me.pill_count() - known.size()
	var share := float(unseen) / m.config.available_pill_types.size()
	var expected: Array[float] = []
	for pill_type in m.bid_types:
		expected.append(me.pills.count(pill_type) + known.count(pill_type) + share)
	return expected


## Pills of OTHER contenders that this CPU saw with its own Peeks this round.
func _known_other_pills(m: MatchController, me: Contender) -> Array[PillType]:
	var known: Array[PillType] = []
	for entry in m.get_peeks_by(me):
		if entry.contender != me:
			known.append(entry.pill)
	return known


func _expected_wilds(m: MatchController, me: Contender) -> float:
	if not m.rules.wilds_enabled:
		return 0.0
	var own := 0
	for pill in me.pills:
		if pill.is_wild:
			own += 1
	var unseen := m.total_pills_in_play() - me.pill_count()
	return own + float(unseen) / m.config.available_pill_types.size()


## How many pills short the CPU thinks a bid is (0 = seems true).
func _doubt(counts: Array[int], expected: Array[float], expected_wilds: float) -> float:
	var missing := 0.0
	for i in counts.size():
		missing += maxf(0.0, counts[i] - expected[i])
	return maxf(0.0, missing - expected_wilds)
