class_name LineupFormation
extends RefCounted

# Players displaced from their primary spot fill the next spot in this order.
const SPACING_ORDER: Array[Player.Position] = [
	Player.Position.PG, Player.Position.SG, Player.Position.SF, Player.Position.PF, Player.Position.C,
]


static func spot_for(role: Player.Position, lead_role: Player.Position) -> Player.Position:
	if role == lead_role:
		return Player.Position.PG
	var index := SPACING_ORDER.find(role)
	if index < SPACING_ORDER.find(lead_role):
		return SPACING_ORDER[index + 1]
	return role
