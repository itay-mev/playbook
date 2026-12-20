class_name PlayAnimationStep
extends Resource

enum Primitive { CUT, SCREEN, ROLL, DRIVE, KICK }

@export var primitive: Primitive = Primitive.CUT
@export var actor_role: StringName
@export var destination_feet: Vector2
var destination: Vector2:
	get:
		return CourtGeometry.world(destination_feet)
@export var receiver_role: StringName
@export_range(0.01, 10.0) var duration: float = 0.25
