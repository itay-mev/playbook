class_name PlayerSkill
extends Resource
## Optional player skill. Gameplay data is kept separate from positional abilities.

enum SkillId {
	SNIPER, SLASHER, POST_TECHNICIAN, BRICK_WALL, DIMER, ANKLE_BREAKER,
	CLUTCH, BOARD_CRASHER, CLAMPS, ERASER, DEADEYE, RELOCATOR,
}

const CATALOG: Array[Dictionary] = [
	{"name": "Sniper", "icon": "◎", "copy": "Catch-and-shoot threes fall more often."},
	{"name": "Slasher", "icon": "↗", "copy": "Finishes at the rim through contact."},
	{"name": "Post Technician", "icon": "▣", "copy": "Owns the block. Post moves are money."},
	{"name": "Brick Wall", "icon": "▤", "copy": "Sets bone-crushing screens. The roll is always open."},
	{"name": "Dimer", "icon": "➜", "copy": "Hits shooters in rhythm. Every dime is on time."},
	{"name": "Ankle Breaker", "icon": "〰", "copy": "Breaks defenders down off the dribble."},
	{"name": "Clutch", "icon": "★", "copy": "Wants the last shot. Gets it."},
	{"name": "Board Crasher", "icon": "▾", "copy": "Lives on the offensive glass."},
	{"name": "Clamps", "icon": "⌁", "copy": "Guards 94 feet. Shooters hate him."},
	{"name": "Eraser", "icon": "◉", "copy": "Erases shots at the rim."},
	{"name": "Deadeye", "icon": "⊕", "copy": "A hand in his face changes nothing."},
	{"name": "Relocator", "icon": "⌖", "copy": "Always finds the open spot."},
]

@export var skill_id: SkillId = SkillId.SNIPER
@export var is_plus: bool = false


static func create(id: int, plus: bool = false) -> PlayerSkill:
	var skill := PlayerSkill.new()
	skill.skill_id = clampi(id, 0, CATALOG.size() - 1)
	skill.is_plus = plus
	return skill


func display_name() -> String:
	return str(CATALOG[skill_id].name) + ("+" if is_plus else "")


func icon() -> String:
	return str(CATALOG[skill_id].icon)


func card_copy() -> String:
	return str(CATALOG[skill_id].copy)
