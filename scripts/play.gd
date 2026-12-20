class_name Play
extends Resource

enum Resolution { SHOT, SETUP }
enum CourtRoles { LEGACY, HANDLER, SCREEN, PASS, SCREEN_TO_SHOOTER, RESET }
enum PassLane { NONE, HELP_OUTLET, RETURN_TO_DRIVER, PERIMETER, POST_ENTRY }
enum Motion { NONE, DRIVE, CORNER, RUNOUT, TRAIL, HANDOFF, POP, POST_ENTRY, FADEAWAY, REVERSE, LOGO }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var resolution: Resolution = Resolution.SHOT
@export_range(1, 3) var call_cost: int = 1:
	set(value):
		call_cost = clampi(value, 1, 3)
## Resource field goals carry a real release. Setup and synthetic cards can
## still specify a fixed value when they have no court route.
@export var release_feet := Vector2.INF
@export_range(1, 3) var points: int = 2:
	get:
		return CourtGeometry.points(release_feet) if release_feet.is_finite() else points
	set(value):
		points = clampi(value, 1, 3)
@export_range(0.0, 1.0) var make_chance: float = 1.0
## Which attribute prices this shot. Setup plays never read it.
@export var shot_stat: PlayerStats.Stat = PlayerStats.Stat.CLOSE_SHOT
@export var tags: Array[StringName] = []
## Traits that can provide the extra authorization to call this play.
@export var trait_unlock_ids: Array[StringName] = []
## Role whose player must carry an unlocking trait; empty means the acting player.
@export var trait_unlock_role: StringName = &"actor"
@export var previous_play_tag: StringName
@export_range(0.0, 1.0) var chain_make_bonus: float = 0.0
@export var is_heat_check: bool = false
## Deep/logo attempts use the same release geometry as ordinary shots.
@export var is_deep_range: bool = false
## Future deep-shot options may require a Gunner; shipped Logo Three remains open.
@export var requires_gunner_for_deep_range: bool = false
## A made flashy play awards one team-heat point, capped once per event.
@export var grants_team_heat_on_make: bool = false
## A resolved call queues one extra Play Call on that side's next possession.
@export var grants_next_possession_call: bool = false
## Named trait special whose preview and resolution include bespoke rules.
@export var special_effect: StringName = &""
## `card`, `reaction`, and `passive` have different availability surfaces.
@export_enum("card", "reaction", "passive") var special_mode: String = "card"

@export var court_roles: CourtRoles = CourtRoles.LEGACY
@export var required_phases: Array[PossessionContext.Phase] = []
@export var pass_lane: PassLane = PassLane.NONE
@export var requires_transition: bool = false
## A successful outlet setup lets its receiver make the transition call.
@export var grants_transition_after_setup: bool = false
@export var motion: Motion = Motion.NONE
## Presentation-only shot movement for the resolution animation. When set,
## the court plays this motion for the shot instead of `motion` (which also
## feeds gameplay rules like drive fouls, drive skills, and turnover
## protection). Lets a special play read as a drive finish without becoming
## a drive for the rules.
@export var shot_motion: Motion = Motion.NONE
## INACTIVE leaves the court phase as it is. Only resolved setups change the phase.
@export var setup_phase: PossessionContext.Phase = PossessionContext.Phase.INACTIVE


func supports_partner() -> bool:
	return court_roles in [CourtRoles.SCREEN, CourtRoles.SCREEN_TO_SHOOTER] or (
		court_roles == CourtRoles.LEGACY and &"pick_and_roll" in tags
	)
