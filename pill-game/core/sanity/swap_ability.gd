class_name SwapAbility
extends SanityAbility
## Swap your whole hand with an opponent's hand.


func apply(m: MatchController, user: Contender, target: Contender) -> String:
	m.swap_hands(user, target)
	return "%s swaps hands with %s!" % [user.display_name, target.display_name]
