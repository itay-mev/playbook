class_name TeamHeat
extends RefCounted

const MAX_STAGE: int = 3
const STAGE_ATTRIBUTE_BONUSES: Array[float] = [0.0, 0.05, 0.10, 0.15]

var stage: int = 0


func add(amount: int = 1) -> int:
	stage = mini(MAX_STAGE, maxi(0, stage + amount))
	return stage


func scale_attribute(value: int) -> int:
	var scaled := floori(float(value) * (1.0 + STAGE_ATTRIBUTE_BONUSES[stage]) + 0.500001)
	return mini(99, scaled)
