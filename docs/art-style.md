# Playbook art style

Playbook uses an elevated sideline view of warm hardwood in a low-lit gym. The players, ball, court lines and coaching information should read in that order of attention within their own areas. At match distance, use pose, team color and ball position before facial detail. Authored coaching diagrams use the same visual language on warm paper.

## Palette

| Role | Colors and use |
| --- | --- |
| Shared ink and lettering | Silhouettes `#191D2A`, warm ivory numbers and light lettering `#FFF4DB`. Use a dark local edge where a light object crosses maple or paper. |
| Home kit | Shade `#244575`, blue `#3C69B6`, light `#6094D9`, trim `#ACD8F8`, team shoe `#D4E5F3`. |
| Away kit | Shade `#792C45`, red `#B84953`, light `#E8796B`, trim `#FFB69C`, team shoe `#F2D9CB`. |
| Socks | Use a neutral cloth pair `#A89D91` and `#E9E1D1`, with a muted team stripe when the style calls for one. Keep the dark shoe collar visible between sock and shoe upper. |
| Ball and carrier | Ball seam `#482331`, orange body `#EC783D`, light `#FFAB53`, highlight `#FFDC91`, shade `#BE4F34`. Gold `#FFE084` is reserved for the on-court carrier cue. |
| Arena | Maple shade `#D9AA7E`, base `#DFB285`, light `#E6BD92`, seams `#B98561`, court lines `#FFF2CF`. Use muted red `#793D49` and charcoal `#211C26` on the apron and surrounding structure. |
| Crowd and furniture | Use two or three muted values, such as `#40343E`, `#59444B` and `#725756`. Use the darkest group for the nearest seats and behind the baskets, with small accents at aisle edges only. |
| Clipboard | Cream paper `#EAD7AD`, warm ink `#493730`, offense blue `#315775`, defense red `#934D42` and secondary gold `#C08A4B`. Paper grain, clip and table stay low contrast. |

Skin and hair colors are independent catalog swatches. Preserve the outline across every skin tone, hairstyle and shoe color. A possession cue or a highlighted coaching control should use an accompanying shape or label.

## Grid, lighting and players

- Review at the 1152 × 648 design viewport and at 960 × 540. Draw the live player on a 32 × 36 transparent grid with the ground registration at (16, 31). Each source pixel is square. Projection can scale the whole sprite by depth. Keep its anchor fixed through facing, build and pose changes.
- Use one upper-left light direction. Build shapes from connected pixels, with a dark outline and at most a base, shade and small light cluster for each material. Reserve transparency for the silhouette and separate ground shadow. Keep anti-aliased vector line rendering for interface elements and use hard edges for sprite pixels.
- Read head, jersey shoulders, bent arms, split shorts, then legs and shoes. A shaved head uses the scalp as drawn. Close crop hugs the scalp, high fade raises the top and exposes the sides, curls have a round irregular edge, coils make short repeated peaks, and braids have separated rows and ends. Keep the face and nape visible and allow the hair only a small overhang above the scalp.
- Use exposed skin, then cuff, dark shoe collar, and shoe upper in that order. Ankle socks show a short cuff, crew socks extend farther up the shin, striped socks add a thin team stripe to the crew cuff, and no-show leaves the ankle exposed.
- Keep the upright 3 × 5 jersey glyphs within the chest at one source pixel per glyph pixel. Space two digits by one source pixel. The jersey itself supplies the backing. Reflect body shapes for the opposite facing while keeping digits upright.
- Keep the established skin, hair style, hair color, build, socks and shoe IDs in saved profiles. Preview actual match art in Starting Five. Use the live pose and ball ownership data in a match. Animate the two arms and planted feet as a team-neutral pose, independent of the jersey.

## Arena and diagrams

- Build the floor from staggered maple boards and broad stepped value changes. Confine strong light to the playing surface and keep court markings continuous. A rim, net and backboard should read against both maple and the stands. Use enough dark contour on the ball to retain its seam and silhouette.
- Group spectators in rows and seating blocks with dark gaps and recognizable aisles. Small head and shoulder clusters are enough to suggest people. Keep benches, ads and rails subdued around the playable area.
- Keep X and O marks readable without color. Give each authored path a clear start and endpoint. Distinguish a move, a pass and a screen with line or endpoint shapes. Ball markers, labels and symbols belong to the play. Clip hardware and a table edge may frame the paper and should stay outside its active diagram area.
- Use labels and controls that remain readable at the smaller viewport. Keep enough contrast between text, button states and the surface that carries them.

## Modals and player cards

- Use the in-match Team Roster and Timeout/Substitution modals as the visual reference for all new and refreshed modals. Reuse their opaque charcoal panel, warm brown edge, rounded corners, cream VT323 lettering and dimmed arena backdrop. Keep the arena legible around the panel.
- Event popups share that modal shell. Use dark warm player tiles with muted outlines, Deep Ember for the primary action and selected cards, and the Roster and Timeout treatments for secondary controls. Use the existing theme values and panel styles in [PlaybookTheme](../scripts/theme.gd) and [RosterRecoveryOverlay](../scripts/presentation/roster_recovery_overlay.gd).
- The approved editable event popup sources are committed under [docs/art-source/act-events](art-source/act-events/); Training Camp remains a design source until its behavior is implemented in #195.
- Include a pixel-art profile portrait anywhere a card represents a player, including Draft, Roster, Timeout/Substitution, Free Agent, Trade and Tryouts. Render the player's existing appearance with the shared portrait treatment, using the same skin, hair and outline at every entry point. Reuse the framing and integer pixel scaling from the relevant Draft or Roster card. Keep the name, position and rating readable alongside the portrait.

## Review and updates

1. Update the relevant rule here when a palette, proportion, lighting or mark convention changes. Keep the [player template](player-style.md), [appearance catalog guide](player-variations.md) and [arena preview](arena-preview.md) aligned with the affected rules. Refer to the labeled historical previews for their original grids.
2. Review a contact sheet at source size, at match scale on both teams, and with the ball over the court. Compare the same pose and profile at both review sizes. Include light and dark skins, each haircut and cuff, one and two digits, and both facings.
3. For production sprite requests, attach this sheet, the corresponding grid and pose template, and an approved reference to every prompt. Clean indexed pixels and registration in Aseprite, then get human review of the sheet and the in-game crop before importing production art under `assets/sprites/`. Code-drawn previews are available for iteration.
4. Keep each new visual design in a layered, editable Aseprite file. Commit the approved source with the design and pair runtime exports with their source using the [Aseprite art pipeline](art-pipeline.md). Keep PNG previews available for review.
