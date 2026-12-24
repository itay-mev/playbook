class_name CourtGeometry
extends RefCounted
## Feet relative to the attacking rim. X runs across the lane, Y toward half court.
## Keep the rim registered to the arena's existing 94 x 50 floor.

const ARC := 23.75
const CORNER := 22.0
const JOIN := sqrt(ARC * ARC - CORNER * CORNER)
const LANE_WIDTH := 16.0
const FOUL_LINE := 19.0
const RESTRICTED := 4.0
const CENTER_RADIUS := 6.0
const SCALE := Vector2(14.0, 540.0 / 47.0)
const RIM := Vector2(390, 95)
const TOP := Vector2(0, 25)
const FINISH := Vector2(2, 3)
const BASELINE_DEPTH := (RIM.y - 40.0) / SCALE.y
# One float32 step at the far baseline after a change of ends.
const BASELINE_TOLERANCE := 0.000008


static func on_floor(feet: Vector2) -> bool:
	return absf(feet.x) <= 25.0 and feet.y >= -BASELINE_DEPTH - BASELINE_TOLERANCE \
		and feet.y <= 94.0 - BASELINE_DEPTH + BASELINE_TOLERANCE


## Rotate around midcourt without going through a camera projection.
static func other_end(feet: Vector2) -> Vector2:
	return Vector2(0, 94.0 - 2.0 * BASELINE_DEPTH) - feet


static func world(feet: Vector2) -> Vector2:
	return RIM + feet * SCALE


static func in_lane(feet: Vector2) -> bool:
	var from_baseline := feet.y + BASELINE_DEPTH
	return absf(feet.x) <= LANE_WIDTH / 2 and from_baseline >= 0 and from_baseline <= FOUL_LINE


static func points(feet: Vector2) -> int:
	# The line itself belongs to the two-point area.
	if feet.y <= JOIN:
		return 3 if absf(feet.x) > CORNER else 2
	# Allow one float32 rounding step when constructing points on the arc.
	return 3 if feet.length() > ARC + 0.000002 else 2


static func quality_adjustment(feet: Vector2) -> float:
	# Shorter corner attempts reward spacing. A long two sacrifices a point
	# for almost the same distance as a wing three.
	if points(feet) == 2:
		return -0.12 if feet.length() >= 20.0 else 0.0
	if feet.y <= JOIN:
		return 0.04
	return 0.0
