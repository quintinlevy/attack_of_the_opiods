class_name PeekAbility
extends SanityAbility
## Secretly look at one random pill of an opponent. Only the peeker learns
## the color; everyone else only sees that a Peek happened.


func apply(m: MatchController, user: Contender, target: Contender) -> String:
	if target.pills.is_empty():
		return "%s peeks at %s, but there's nothing to see." % [user.display_name, target.display_name]
	var index := m.random_int(0, target.pills.size() - 1)
	m.reveal_pill(user, target, index)
	return "%s peeks at one of %s's pills." % [user.display_name, target.display_name]
