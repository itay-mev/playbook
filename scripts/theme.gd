class_name PlaybookTheme
extends RefCounted
## "Arena at night" theme home (issue #166). Single source of truth for every
## color, font size, outline, corner, and motion duration the UI screens use.
## Change a constant here and every screen that uses it follows — no screen
## hard-codes a color or font. The polish tickets (#158–#165) consume this
## file; they change these variables instead of hunting literals per screen.
##
## Accent is LOCKED at #D9481C (Deep Ember), decided by Itay Dec 3
## (questionnaire Q1, swatch B). Salmon #ef987d and gold #c08a4b are retired
## as UI chrome and appear nowhere in this file or any screen.
##
## Boundary — what stays OUT of this file (and why):
## - Drawing/art colors: the menu court diagram, the clipboard's wood-grain
##   and clip drawing, the arena/court/player/broadcast art, and the preview
##   tools keep their literals. They are pictures, not UI surfaces, and art
##   stays human-gated. The GUT test for this file allows literals only inside
##   `_draw` functions and in the documented allowlist (diagram route/team
##   colors, sprite pixels, per-team jersey data, broadcast letter art).
## - Scene files: pause_overlay.tscn and the legacy main.tscn still carry
##   their own theme overrides; the in-game-chrome polish ticket (#159) reworks
##   those scenes with this theme. Only home.tscn's status label and
##   full_court_match.tscn's CoachInfo label moved here.
## - Screen-specific display sizes (draft/bracket big titles) stay local;
##   this file holds the shared role sizes.
##
## Values that moved here from screens that invented their own near-identical
## constants: Paper is the clipboard's cream (#ead7ad — the clipboard is the
## template for every panel), Ink is near-black (#17191b), Arena is the same
## near-black as the draft/bracket background. The deck viewer's paper
## (#f5ead2) and ink (#191411) and the home background (#161719) shift to
## those values; the shifts are sub-perceptual. The roster's boxes were
## recolored into the one card language by the roster polish ticket (#161);
## the hand's gray-blue disabled color is preserved as-is for now.

## Core palette — the style guide roles.
## Ink: near-black, text and outlines on paper.
const INK := Color("#17191b")
## Paper: cream, all cards/panels.
const PAPER := Color("#ead7ad")
## Deeper cream, deck rows.
const PAPER_DEEP := Color("#efe2c4")
## Mid wood tone (bench rail/legs); the court's wood role.
const WOOD := Color("#8b6549")
## Arena scarlet; the court's maroon role.
const MAROON := Color("#963e4a")
## Deep charcoal; backgrounds. Same value as INK today, separate role.
const ARENA := Color("#17191b")
## Deep Ember — LOCKED. Every primary action uses this one constant.
const ACCENT := Color("#d9481c")
## Lighter ember for primary hover states.
const ACCENT_HOVER := Color("#e85a2e")
## Dark bronze border for accent fills (submit button, progress fill).
const ACCENT_DARK := Color("#8e6237")
## Amber-orange heat signal (kept from #82).
const HEAT := Color("#f0a052")
## Amber exhaustion warning.
const WARNING := Color("#ffbb70")
## Lightish blue exhaustion ring (questionnaire Q21, Dec 3). The recovery
## portrait's ring uses the same hue; this is its theme home.
const EXHAUSTION := Color("#9bc8e0")

## Dark chrome — panels, buttons, and text on the arena.
const ARENA_PANEL := Color("#242528")
const ARENA_LINE := Color("#494446")
const ARENA_MUTED := Color("#b9aaaa")
const ARENA_HOVER := Color("#3b3031")
## Light cream text on dark surfaces. Same cream as old draft paper;
## separate role so menu text doesn't move when panel paper does.
const TEXT_ON_DARK := Color("#f4e8d5")
## Warm edge of the roster modal.
const PANEL_EDGE := Color("#6d5748")
## Dark card surface inside the roster modal.
const CARD_DARK := Color("#302a2b")
## Roster toggle button (dark brown).
const ROSTER_BUTTON := Color("#49342a")
const ROSTER_BUTTON_HOVER := Color("#624433")
const ROSTER_BUTTON_PRESSED := Color("#34251f")
## Roster player boxes. Recolored by the roster polish ticket (#161) into
## the one card language: cream tiles on the same paper as every other
## card, thick ink border. Starters sit on the lighter tile, bench on the
## deeper cream, so the two sections read apart at a glance.
const ROSTER_STARTER := Color("#f3e7c7")
const ROSTER_BENCH := Color("#efe2c4")
const ROSTER_BORDER := Color("#17191b")
## Shared menu and modal tint (near-black at 68% alpha).
const BACKDROP := Color(0.035, 0.029, 0.038, 0.68)

## Paper chrome — text, borders, and fills on cream surfaces.
## Muted text on paper.
const PAPER_MUTED := Color("#62534c")
## Tan border for paper buttons.
const PAPER_BORDER := Color("#a5805e")
## Disabled font on paper.
const PAPER_FONT_DISABLED := Color("#806958")
## Disabled fill / border / font for the submit button.
const PAPER_DISABLED := Color("#9b927f")
const PAPER_DISABLED_BORDER := Color("#786f60")
const PAPER_DISABLED_TEXT := Color("#dfd1b6")
## Play-tile fills (pressed / hover / disabled).
const PAPER_TILE := Color("#f3e7c7")
const PAPER_TILE_ALT := Color("#f0dfb7")
const PAPER_TILE_DEEP := Color("#ddc89d")
## Tile shade bases, used with alpha at the call site.
const PAPER_TILE_SHADE := Color("#e5c999")
const PAPER_TILE_HIGHLIGHT := Color("#f7ecc9")
## Popup hover fill.
const PAPER_POPUP_HOVER := Color("#f7ebcb")
## Scrollbar background / edge.
const PAPER_SCROLL := Color("#dfc398")
const PAPER_SCROLL_EDGE := Color("#c9aa7b")

## Signals.
## Hard-foul fill (brick red) / border / warm-white text.
const DANGER := Color("#934d42")
const DANGER_DARK := Color("#653c36")
const DANGER_TEXT := Color("#fff4db")
## HUD coach label (warm amber on dark, from the #135 coach identities).
const COACH_LABEL := Color(0.95, 0.72, 0.48)
## Unavailable hand item. Gray-blue, preserved as-is for now — pre-polish;
## do not spread it to new screens.
const CARD_DISABLED := Color("#adb7c1")
## Card shadow (ink at ~27% alpha).
const DRAG_SHADOW := Color(0, 0, 0, 0.45)
const SHADOW := Color("#17191b44")

## Team Roster sets the shared typeface for menus and ordinary game text.
## The live scoreboard draws LED score digits separately.
const DISPLAY_FONT: Font = preload("res://assets/fonts/VT323-Regular.ttf")
const BODY_FONT: Font = DISPLAY_FONT
const SCOREBOARD_FONT: Font = DISPLAY_FONT


## Insert after the artwork and before controls. A modal supplies its own tint.
static func add_menu_tint(parent: Control) -> ColorRect:
	var tint := ColorRect.new()
	tint.name = "MenuTint"
	tint.color = BACKDROP
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return tint


## Make VT323 the font every control gets by default (#190). A project.godot
## default_font cannot do this in 4.5: the setting only accepts a resource
## reference, and the font's imported data is not loadable yet when project
## settings are parsed, so the game falls back to the built-in font. Instead
## each scene calls this from _ready (idempotent): it points both the
## ThemeDB fallback font (used by controls with no override, and read
## directly by the court jersey numbers) and the default theme's default
## font at VT323.
static func apply_default_font() -> void:
	ThemeDB.fallback_font = DISPLAY_FONT
	ThemeDB.get_default_theme().default_font = DISPLAY_FONT


## Apply the shared face to score labels outside the live LED digits.
static func apply_scoreboard_font(control: Control) -> void:
	control.add_theme_font_override("font", SCOREBOARD_FONT)


## Shared role sizes. Screen-specific display sizes (draft/bracket big
## titles) stay local to those screens.
const FONT_TITLE := 31
const FONT_HEADING := 28
const FONT_BODY := 22
const FONT_BUTTON := 20
const FONT_LABEL := 21
const FONT_NAME := 18
const FONT_META := 17
const FONT_CAPTION := 15
const FONT_SMALL := 14
const FONT_PRIMARY_BUTTON := 24

## Construction — thick ink outlines, one corner language.
const OUTLINE_THICK := 3
const OUTLINE_MEDIUM := 2
const OUTLINE_FINE := 1
const CORNER_MODAL := 8
const CORNER_CARD := 6
const CORNER_MEDIUM := 5
const CORNER_BUTTON := 4
const CORNER_TILE := 3
const CORNER_SMALL := 2
const CORNER_PANEL := 10
const CORNER_TAB := 12

## Motion — guide range is 150–250ms, ease-out, no pulses or bounces.
## Clipboard slide duration.
const SLIDE_DURATION := 0.23
## Chain highlight border and glow fade in without changing the card layout.
const CHAIN_GLOW_DURATION := 0.2
## Standard transition duration (~130ms) for polish tickets to use.
const TRANSITION_DURATION := 0.13


## The one card language as a stylebox: cream paper, thick ink outline.
## Every panel/card on a polish screen builds from this, never its own box.
static func paper_panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(OUTLINE_THICK)
	box.set_corner_radius_all(CORNER_PANEL)
	box.content_margin_left = 16
	box.content_margin_top = 12
	box.content_margin_right = 16
	box.content_margin_bottom = 12
	return box


## Primary action button: ember fill, thick ink border, cream text.
static func primary_button_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = ACCENT
	box.border_color = INK
	box.set_border_width_all(OUTLINE_MEDIUM)
	box.set_corner_radius_all(CORNER_BUTTON)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


## Primary action button, hovered: lighter ember, same construction.
static func primary_button_hover_box() -> StyleBoxFlat:
	var box := primary_button_box()
	box.bg_color = ACCENT_HOVER
	return box


## Secondary button on paper: deep cream fill, thick ink border, ink text.
static func secondary_button_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER_DEEP
	box.border_color = INK
	box.set_border_width_all(OUTLINE_MEDIUM)
	box.set_corner_radius_all(CORNER_BUTTON)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


## Shared charcoal surfaces used by the roster and campaign overlays.
static func dark_modal_box(horizontal_margin: float = 14.0, vertical_margin: float = 12.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ARENA_PANEL
	style.border_color = PANEL_EDGE
	style.set_border_width_all(OUTLINE_MEDIUM)
	style.set_corner_radius_all(CORNER_MODAL)
	style.content_margin_left = horizontal_margin
	style.content_margin_right = horizontal_margin
	style.content_margin_top = vertical_margin
	style.content_margin_bottom = vertical_margin
	return style


static func dark_modal_tile_box(horizontal_margin: float = 12.0, vertical_margin: float = 8.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_DARK
	style.border_color = ARENA_LINE
	style.set_border_width_all(OUTLINE_FINE)
	style.set_corner_radius_all(CORNER_CARD)
	style.content_margin_left = horizontal_margin
	style.content_margin_right = horizontal_margin
	style.content_margin_top = vertical_margin
	style.content_margin_bottom = vertical_margin
	return style


static func dark_modal_button_box(fill: Color, border: Color = PANEL_EDGE) -> StyleBoxFlat:
	var box := primary_button_box()
	box.bg_color = fill
	box.border_color = border
	return box


static func dark_modal_focus_box() -> StyleBoxFlat:
	var box := dark_modal_button_box(Color.TRANSPARENT, TEXT_ON_DARK)
	box.draw_center = false
	return box


static func style_dark_modal_button(button: BaseButton, primary: bool = false) -> void:
	var fill := ACCENT if primary else ARENA
	var border := INK if primary else PANEL_EDGE
	var hover := ACCENT_HOVER if primary else ARENA_HOVER
	button.add_theme_font_override("font", DISPLAY_FONT)
	for color_name: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color_name, TEXT_ON_DARK)
	button.add_theme_color_override("font_disabled_color", ARENA_MUTED)
	button.add_theme_stylebox_override("normal", dark_modal_button_box(fill, border))
	button.add_theme_stylebox_override("hover", dark_modal_button_box(hover, border))
	button.add_theme_stylebox_override("pressed", dark_modal_button_box(fill.darkened(0.13), border))
	button.add_theme_stylebox_override("disabled", dark_modal_button_box(CARD_DARK, ARENA_LINE))
	button.add_theme_stylebox_override("focus", dark_modal_focus_box())
