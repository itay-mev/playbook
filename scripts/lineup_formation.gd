class_name LineupFormation
extends RefCounted

# Rim-relative feet, indexed by Player.Position. Both teams use these anchors
# when possession changes. Keep the post players inside the lane.
const OFFENSE: Array[Vector2] = [
	Vector2(0, 28), Vector2(16, 20), Vector2(-17, 19), Vector2(-7, 12), Vector2(7, 7),
]
const DEFENSE: Array[Vector2] = [
	Vector2(-3, 23), Vector2(12, 17), Vector2(-13, 16), Vector2(-4, 9), Vector2(4, 4),
]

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
