extends GutTest
## Theme home (#166): palette, typography, and construction live in
## PlaybookTheme (scripts/theme.gd). UI screens must not hard-code colors or
## fonts — changing one theme variable changes every screen that uses it.

## Shipped UI screens covered by the literal rule. Art files (court/arena/
## player/broadcast drawing, preview tools) and scene files are out of scope:
## their colors are pictures, not UI surfaces — see PlaybookTheme's header.
const UI_FILES: Array[String] = [
	"res://scripts/home.gd",
	"res://scripts/main.gd",
	"res://scripts/full_court_match.gd",
	"res://scripts/presentation/pause_overlay.gd",
	"res://scripts/presentation/coaching_clipboard.gd",
	"res://scripts/presentation/roster_panel.gd",
	"res://scripts/presentation/deck_viewer.gd",
	"res://scripts/presentation/roster_recovery_overlay.gd",
	"res://scripts/presentation/end_of_quarter_card.gd",
	"res://scripts/presentation/play_call_indicator.gd",
	"res://scenes/campaign_draft.gd",
	"res://scenes/campaign_bracket.gd",
	"res://scripts/presentation/play_diagram.gd",
	"res://scripts/menu_diagram.gd",
]

## The only non-draw color literals allowed in the UI files: the play
## diagram's route/team colors are drawing content, not UI theme, and the
## play-call basketball's missing piece and torn edge are its picture
## (issue #187) — the rest of the ball reads from PlaybookTheme.
const ALLOWED_LITERAL_LINES: Array[String] = [
	"res://scripts/presentation/play_diagram.gd|const LINE",
	"res://scripts/presentation/play_diagram.gd|const DEFENSE",
	"res://scripts/presentation/play_diagram.gd|const OFFENSE",
	"res://scripts/presentation/play_call_indicator.gd|const MISSING",
	"res://scripts/presentation/play_call_indicator.gd|const TORN_EDGE",
]


func test_accent_is_locked_deep_ember() -> void:
	assert_eq(PlaybookTheme.ACCENT, Color("#d9481c"))
	assert_ne(PlaybookTheme.ACCENT, Color("#ef987d"))
	assert_ne(PlaybookTheme.ACCENT, Color("#c08a4b"))


func test_core_palette_values() -> void:
	assert_eq(PlaybookTheme.INK, Color("#17191b"))
	assert_eq(PlaybookTheme.PAPER, Color("#ead7ad"))
	assert_eq(PlaybookTheme.ARENA, Color("#17191b"))
	assert_eq(PlaybookTheme.ACCENT_HOVER, Color("#e85a2e"))
	assert_eq(PlaybookTheme.HEAT, Color("#f0a052"))
	assert_eq(PlaybookTheme.WARNING, Color("#ffbb70"))
	assert_eq(PlaybookTheme.EXHAUSTION, Color("#9bc8e0"))
	assert_eq(PlaybookTheme.ROSTER_STARTER, Color("#f3e7c7"))
	assert_eq(PlaybookTheme.ROSTER_BENCH, Color("#efe2c4"))
	assert_eq(PlaybookTheme.ROSTER_BORDER, Color("#17191b"))
	assert_eq(PlaybookTheme.TEXT_ON_DARK, Color("#f4e8d5"))
	assert_eq(PlaybookTheme.ARENA_PANEL, Color("#242528"))
	assert_eq(PlaybookTheme.BACKDROP, Color(0.035, 0.029, 0.038, 0.68))


func test_fonts_are_the_approved_pixel_faces() -> void:
	# The art pass landed in issue #190 (Itay picked pairing C Dec 3):
	# VT323 is the display/body face for ALL UI text, Wallpoet is the
	# scoreboard face. Press Start 2P (fails at body size) and Silkscreen
	# (no lowercase glyphs) were rejected — neither may appear here.
	assert_not_null(PlaybookTheme.DISPLAY_FONT)
	assert_not_null(PlaybookTheme.BODY_FONT)
	assert_not_null(PlaybookTheme.SCOREBOARD_FONT)
	assert_eq(PlaybookTheme.DISPLAY_FONT.resource_path, "res://assets/fonts/VT323-Regular.ttf")
	assert_eq(PlaybookTheme.BODY_FONT.resource_path, "res://assets/fonts/VT323-Regular.ttf")
	assert_eq(PlaybookTheme.SCOREBOARD_FONT.resource_path, "res://assets/fonts/Wallpoet-Regular.ttf")
	assert_ne(PlaybookTheme.DISPLAY_FONT, PlaybookTheme.SCOREBOARD_FONT)
	assert_true(PlaybookTheme.FONT_TITLE > PlaybookTheme.FONT_HEADING)
	assert_true(PlaybookTheme.FONT_HEADING > PlaybookTheme.FONT_BODY)
	assert_true(PlaybookTheme.FONT_BODY > PlaybookTheme.FONT_BUTTON)
	assert_true(PlaybookTheme.FONT_BUTTON > PlaybookTheme.FONT_META)
	assert_true(PlaybookTheme.FONT_META > PlaybookTheme.FONT_CAPTION)


func test_construction_values_follow_guide() -> void:
	# Thick ink outlines; guide motion is 150-250ms, ease-out.
	assert_eq(PlaybookTheme.OUTLINE_THICK, 3)
	assert_eq(PlaybookTheme.OUTLINE_MEDIUM, 2)
	assert_eq(PlaybookTheme.OUTLINE_FINE, 1)
	assert_eq(PlaybookTheme.CORNER_MODAL, 8)
	assert_true(PlaybookTheme.SLIDE_DURATION >= 0.15)
	assert_true(PlaybookTheme.SLIDE_DURATION <= 0.25)
	assert_almost_eq(PlaybookTheme.TRANSITION_DURATION, 0.13, 0.001)


func test_no_color_or_font_literals_outside_theme_home() -> void:
	var hex_color := RegEx.new()
	hex_color.compile("Color\\s*\\(\\s*\"#[0-9a-fA-F]{3,8}\"")
	var float_color := RegEx.new()
	float_color.compile("Color\\s*\\(\\s*[0-9]")
	var color8 := RegEx.new()
	color8.compile("Color8\\s*\\(")
	var offenders := PackedStringArray()
	for path in UI_FILES:
		var file := FileAccess.open(path, FileAccess.READ)
		assert_not_null(file, "UI file missing: %s" % path)
		if file == null:
			continue
		var in_draw := false
		var line_number := 0
		while not file.eof_reached():
			var line := file.get_line()
			line_number += 1
			var stripped := line.strip_edges()
			if stripped.begins_with("func "):
				in_draw = stripped.begins_with("func _draw") \
					or stripped.begins_with("func draw")
			if in_draw:
				continue
			if _is_allowed_literal_line(path, stripped):
				continue
			if hex_color.search(line) != null or float_color.search(line) != null \
				or color8.search(line) != null:
				offenders.append("%s:%d: %s" % [path, line_number, stripped])
			if ".ttf" in line or ".otf" in line:
				offenders.append("%s:%d: font file reference: %s" % [path, line_number, stripped])
		file.close()
	assert_eq(offenders, PackedStringArray(),
		"Color/font literals outside PlaybookTheme:\n" + "\n".join(offenders))


func _is_allowed_literal_line(path: String, stripped_line: String) -> bool:
	for allowed in ALLOWED_LITERAL_LINES:
		var parts := allowed.split("|")
		if parts[0] == path and stripped_line.begins_with(parts[1]):
			return true
	return false
