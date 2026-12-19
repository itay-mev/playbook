class_name PossessionPips
extends Control
## Possession pips for the broadcast scoreboard (#159, Q6).
##
## One circle per possession in the quarter (5 in regulation, 3 in
## overtime), counting down as possessions are used: filled cream circles are
## the possessions remaining, hollow circles are the ones already used.
## Just circles — no "1 of 5" text.

const IconArt := preload("res://scripts/presentation/icon_art.gd")

const PIP_RADIUS := 7.0
const PIP_PITCH := 20.0
const PIP_OUTLINE_WIDTH := 2.0

@onready var _icon_sheet := IconArt.load_texture()

var remaining := 0
var total := 0


## Possessions still to play in the period, including the current one:
## at the start of a 5-possession quarter all 5 remain; once the first is
## used the current possession is the second, so 4 remain.
static func remaining_possessions(current_possession: int, possessions_in_period: int) -> int:
	return clampi(possessions_in_period - current_possession + 1, 0, possessions_in_period)


func set_possessions(remaining_count: int, total_count: int) -> void:
	total = maxi(total_count, 0)
	remaining = clampi(remaining_count, 0, total)
	custom_minimum_size = Vector2(maxf(total * PIP_PITCH - (PIP_PITCH - PIP_RADIUS * 2.0), 0.0), PIP_RADIUS * 2.0)
	queue_redraw()


func _draw() -> void:
	if total <= 0:
		return
	var row_width := total * PIP_PITCH - (PIP_PITCH - PIP_RADIUS * 2.0)
	var start_x := (size.x - row_width) * 0.5 + PIP_RADIUS
	var center_y := size.y * 0.5
	for index in total:
		var center := Vector2(start_x + index * PIP_PITCH, center_y)
		var region := IconArt.PIP_FILLED if index < remaining else IconArt.PIP_SPENT
		if IconArt.draw_mark(self, _icon_sheet, region, center):
			continue
		if index < remaining:
			draw_circle(center, PIP_RADIUS, PlaybookTheme.TEXT_ON_DARK)
		else:
			draw_arc(center, PIP_RADIUS, 0.0, TAU, 24, PlaybookTheme.TEXT_ON_DARK, PIP_OUTLINE_WIDTH, true)
