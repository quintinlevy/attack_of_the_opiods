class_name ChallengeResult
extends RefCounted
## Everything that happened when someone called "Liar".
## The UI / 3D scene uses this to show the reveal.

## The bid that was challenged.
var bid: Bid
## Who called "Liar".
var challenger: Contender
## How many of each color were really on the table, in the same order as
## bid.counts (wilds not included; see wilds_used).
var actual_counts: Array[int] = []
## How many wild pills were needed to cover missing pills (0 when wilds are off).
var wilds_used: int = 0
## True only if every color in the bid held up.
var bid_was_true: bool = false
## The bidder if the bid was true, otherwise the challenger.
var winner: Contender
## The other one of the two.
var loser: Contender
## Points the winner just scored.
var points_awarded: int = 0
## Every contender's hand at the moment of the reveal.
## Key: Contender. Value: Array[PillType].
var revealed_pills: Dictionary = {}
