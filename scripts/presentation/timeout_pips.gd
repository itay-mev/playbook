extends Control

const PIP_SPACING := 22.0

var remaining := 0:
	set(value):
		remaining = value
		queue_redraw()


func _draw() -> void:
	var first := size * 0.5 - Vector2((remaining - 1) * PIP_SPACING * 0.5, 0)
	for index in remaining:
		var center := first + Vector2(index * PIP_SPACING, 0)
		draw_rect(Rect2(center - Vector2(10, 6), Vector2(20, 12)), PlaybookTheme.PAPER)
		draw_set_transform(center)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5, -1), Vector2(8, -4), Vector2(8, -1),
			Vector2(2, 1), Vector2(0, 4), Vector2(-5, 4),
		]), Color.BLACK)
		draw_circle(Vector2(-4, 1), 4, Color.BLACK)
		draw_rect(Rect2(-4, -1, 3, 2), PlaybookTheme.PAPER)
	draw_set_transform(Vector2.ZERO)
