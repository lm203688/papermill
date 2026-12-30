# Compile Errors: The Paper Mill - Game Design Document

## 1. Position

Book 10 of Compile Errors: Volume II. A calm, deterministic sheet-cutting logic puzzle (Shikaku family) for iPhone and iPad. Premium at USD 3.99, English only, fully offline, no ads, no in-app purchases, no accounts. Supply excludes China mainland.

## 2. Core rules

- Board: N x N paper sheet, N in {4, 5, 6, 7}.
- Each sheet carries a small set of stamped clue cells; every stamp is a positive integer.
- A cut panel is an axis-aligned rectangle of cells. The player selects two opposite corner cells: first corner, then second corner.
- A legal rectangle contains exactly one stamp, and width x height equals that stamp value.
- A legal rectangle may not overlap any previously placed panel, may not contain zero stamps, may not contain two or more stamps, and may not extend outside the sheet.
- A 1 x 1 panel is cut by tapping its lone stamp twice in a row.
- Tapping the currently selected first corner again cancels the selection, except an unplaced 1-stamp cell, where the second tap cuts the 1 x 1 panel.
- A refused cut is evaluated when the second corner is tapped and returns one of four named reasons: OUTSIDE THE SHEET, OVERLAPS A CUT, NEEDS ONE STAMP, WRONG PANEL AREA. It changes no panel and still costs one turn.
- Solved when every cell of the sheet belongs to exactly one legal placed panel.

## 3. Par, budget and ratings

- Par equals the number of stamps in the sheet, which is the number of panels in the stored answer.
- Every attempted cut (a second corner tap that defines a rectangle) costs one turn, whether placed or refused.
- Attempting a cut when the sheet is already solved is not possible; the solved overlay blocks the board.
- Budget is par + 8.
- CLEAN CUT: turns <= par.
- STEADY CUT: turns <= par + 4.
- LATE CUT: turns <= budget.
- UNDO removes the last placed panel and refunds its one turn. Refused cuts already counted are not refunded.
- RESTART returns the sheet to a clean opening with zero panels and zero turns.
- Budget exhaustion before solving sets a CUTS SPENT overlay. UNDO or RESTART remains available.

## 4. Content structure

Six galleries, 15 sheets each, 90 total:

| Gallery | Name | Sheet sizes | Cuts | Note filed at opener |
| --- | --- | --- | --- | --- |
| I | The Cooling Deck | 4x4 | 5-6 | The First Stamp |
| II | The Ink Room | 5x5 | 6-8 | The Single Stamp |
| III | The Cutter's Row | 5-6 grid | 8-9 | The Full Sheet |
| IV | The Press Hall | 6x6 | 9-11 | The Edge First |
| V | The Drying Loft | 6-7 grid | 11-12 | The Larger Sheet |
| VI | The Paper Mill | 7x7 | 12-14 | The Paper Mill |

Sheets 7 and 14 in Gallery I additionally file The Spare Corner and The Evening Press. All eight mill notes are reachable inside the campaign.

## 5. Daily sheet

- 366 keys MM-DD covering the full leap-year calendar, including 02-29.
- Sizes, stamps, stored partitions and par are generated deterministically from seed 20270101.
- Stored result keyed by full local date YYYY-MM-DD. No streak and no timer.

## 6. Generation and verification

- Generator builds each answer by recursive guillotine cuts of a full square sheet into rectangles, places one random area stamp inside each rectangle, and accepts a sheet only when an exact-cover count over all legal one-stamp rectangles finds exactly one partition.
- Independent verifier does not import the generator. It re-derives every legal rectangle from clues and sizes, runs its own exact-cover search, and checks structure, coverage, area, clue count, par/budget, date coverage and note reachability.
- Verified result: 90 campaign + 366 daily unique, 456 total.
- Campaign par histogram: {5: 4, 6: 15, 7: 6, 8: 14, 9: 11, 10: 6, 11: 16, 12: 11, 13: 4, 14: 3}.
- Campaign size histogram: {4: 15, 5: 18, 6: 35, 7: 22}.
- Note reachability: Gallery I opener first, Gallery II opener pair, Gallery III opener line, Gallery IV opener edge, Gallery V opener ridge, Gallery VI opener crown, Gallery I sheet 8 (slot 7) return, Gallery I sheet 15 (slot 14) evening.

## 7. Interface and visual language

- Walnut desk background, bright cream paper sheet, double-ring vermilion stamps, ink-navy cut lines, muted coloured panels and brass highlights.
- Each placed panel carries a distinct muted tint, a double ink border and corner tick marks; stamps remain visible above placed panels so the area can always be checked.
- The active corner shows a gold outline and corner brackets; a refused cut shows the named reason in the message strip.
- Screens: title, how to play, sheet ledger, game, mill notes, note detail, settings and daily sheet.
- All drawing is custom Godot 2D canvas code. Tones are synthesized at runtime.
- Layout reflows across 360x640, 360x780 and 480x640 capture sizes; portrait and tablet friendly.

## 8. Save data

Single local JSON at user://the_paper_mill_save.json with solved, ratings, daily, seen, settings.sound and current. Settings erase requires a second confirming tap within three seconds. No network, analytics or third-party SDK.

## 9. Fictional framing

All galleries, sheets, stamps, panels, notes and rules are original puzzle fiction. Nothing is advice about papermaking, cutting machinery, workshop practice or safety.

## 10. Postmortem and Book 11 gates

- Strength carried from Book 09: deterministic seeded content, independent verifier, pointer-driven capture and the seven-answer review-notes pattern all transferred cleanly.
- New risk caught during design: a rating that only counted legal placements would make turns <= par always true. Gate for Book 11: every costed action must be able to consume budget on failure, and the rules test must include a refusal-spam path to CUTS SPENT.
- New interaction risk: a two-tap rectangle gesture must define single-cell placement unambiguously. Gate for Book 10 QA and Book 11: the tap grammar must be documented in manual, support and review notes, and exercised by automated pointer tests for 1x1, cancel and refusal.
- Book 11 candidate must use a different puzzle family from Tents, Skyscraper, Mirror, Shikaku, Word, Path, Bridges, Sokoban, Nonogram and Slitherlink. Avoid reskinning Paper Mill's rectangle partition.
- Book 11 acceptance gates: 100 percent unique-solution verification by an independent solver; automated rules suite above 30,000 assertions; full campaign solved by pointer smoke test; three capture sizes pass pointer sanity; all pages HTTP 200 before submission; review notes under 4,000 characters with the seven standard answers and a COMPLETE recording attachment.
## 11. Cross-platform quality audit (Y8-derived, 2026-12-30)

The Y8 review-quality gates were ported to Apple/Godot as `quality-gates-from-y8.md` and screened with `godot_quality_gate.py`.

Baseline for 1.0 (already submitted; binary, screenshots and metadata stay untouched while WAITING_FOR_REVIEW):

- PASS: first frame non-black (360x640 luma 54.4, 480x640 luma 48.3, near-black ratio 0.000); 14/14 store frames, 14/14 captures in each size, 12/12 web shots are hash-unique; SHEETS/NOTES counters and Daily Sheet present; Undo and Restart available; zero TODO/placeholder and zero non-ASCII in runtime/pages.
- FAIL Q2 tap targets: all 24 `_button` rects in `scripts/main.gd` are 28-42 logical px high, below the 44 px minimum on the 360-wide base canvas (narrowest iOS 16 iPhone is 375 pt, scale 1.042). Fix the shared template for Book 11 and carry the fix into the next Paper Mill version.
- FAIL Q3 contrast: `DIM` (#917b69) peaks at 4.33:1 on `BG`, below WCAG AA 4.5:1. Suggested replacement for the next version: #a8927e (5.85:1 on BG, 4.94:1 on PANEL).
- FAIL Q5 first-run coaching: title copy explains the goal and BEGIN reaches the first sheet in one tap, but there is no automatic first-visit coach overlay. Add a one-time <=120-character rule card plus a two-corner demo in the next version.
- GAP Q9 store order: `store/iphone-01.png` is a title poster frame; next version should lead with a real in-game frame showing the board and HUD, with the poster moved to frame 2 or later.
- Optional: Undo/Restart already satisfy the rescue-tool gate; a Hint control that highlights one legal rectangle corner pair would help stuck players without auto-placing a cut.

These items are accepted as Book 11 template gates and as the Paper Mill 1.1 improvement backlog; they are not applied to the in-review 1.0 binary.
