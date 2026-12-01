extends RefCounted
## Perspective from a fixed elevated near sideline, in authored replay court units.

const COURT_CENTER := Vector2(468.0, 208.0)
const FRAME_CENTER := Vector2(468.0, 220.0)
const PITCH := deg_to_rad(42.0)
const DISTANCE := 1450.0
const ZOOM := 0.94
const RIM_HEIGHT := 52.0
const HAND_HEIGHT := 18.0


static func project(floor_point: Vector2, height: float = 0.0) -> Vector2:
	var offset := floor_point - COURT_CENTER
	var scale := scale_at(floor_point, height)
	var vertical := offset.y * sin(PITCH) - height * cos(PITCH)
	return FRAME_CENTER + Vector2(offset.x, vertical) * scale


static func scale_at(floor_point: Vector2, height: float = 0.0) -> float:
	return DISTANCE * ZOOM / (DISTANCE - depth(floor_point, height))


static func depth(floor_point: Vector2, height: float = 0.0) -> float:
	return (floor_point.y - COURT_CENTER.y) * cos(PITCH) + height * sin(PITCH)
