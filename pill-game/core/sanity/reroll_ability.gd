class_name RerollAbility
extends SanityAbility
## Re-roll all of your own pills (same number of pills, new random colors).


func apply(m: MatchController, user: Contender, _target: Contender) -> String:
	m.reroll_hand(user)
	return "%s re-rolls their pills." % user.display_name
