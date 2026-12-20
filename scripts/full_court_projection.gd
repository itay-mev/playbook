extends RefCounted
## Maps the authored routes to an elevated camera on the near sideline.

const FRAME_SIZE := Vector2(606.0, 458.0)
const FRAME_CENTER := Vector2(303.0, 246.0)
const FLOOR := Rect2(-47, -25, 94, 50)
const PITCH := deg_to_rad(47.0)
const DISTANCE := 174.0
const PIXELS_PER_FOOT := 4.85
const PAN_FEET := 6.8

var attack_direction := -1.0


static func to_floor(world_point: Vector2) -> Vector2:
	var offset := world_point - CourtView.MIDCOURT
	var feet := offset / CourtGeometry.SCALE
	return Vector2(feet.y, -feet.x)


func project(floor_point: Vector2, height: float = 0.0) -> Vector2:
	var lateral := floor_point.x - attack_direction * PAN_FEET
	var vertical := floor_point.y * sin(PITCH) - height * cos(PITCH)
	return FRAME_CENTER + Vector2(lateral, vertical) * PIXELS_PER_FOOT * scale_at(floor_point, height)


func scale_at(floor_point: Vector2, height: float = 0.0) -> float:
	return DISTANCE / (DISTANCE - depth(floor_point, height))


func depth(floor_point: Vector2, height: float = 0.0) -> float:
	return floor_point.y * cos(PITCH) + height * sin(PITCH)
