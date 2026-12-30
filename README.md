# Compile Errors: The Paper Mill

Book 10 of Compile Errors: Volume II. A calm sheet-cutting Shikaku puzzle for iPhone and iPad, built with Godot 4.8.

## What it is

Each sheet is an N x N paper grid with stamped numbers. Cut the sheet into axis-aligned rectangles so that every rectangle contains exactly one stamp, the rectangle area equals that stamp, and no two rectangles overlap or leave a gap. Tap one corner cell then the opposite corner to cut; tap a lone 1-stamp twice for a one-square panel. Close the sheet when every cell is covered.

- 90 campaign sheets across six galleries of 15, on 4x4, 5x5, 6x6 and 7x7 boards.
- 366 seeded daily sheets, one per calendar date including 29 February.
- 8 mill notes, all reachable through campaign progress.
- Par is the number of stamps (panels) on the sheet; budget is par plus eight.
- Every attempted cut costs a turn, including refused cuts. UNDO refunds a placed panel's turn only.
- Clear at par for CLEAN CUT, within four extra turns for STEADY CUT, otherwise LATE CUT.
- Offline, English only, no ads, no accounts, no in-app purchases.

## Project layout

- `scripts/engine.gd` - pure rules and rating helpers.
- `scripts/main.gd` - custom-drawn Godot UI, save file, audio synthesis and navigation.
- `scripts/capture_shots.gd` - deterministic pointer-driven screenshot capture.
- `data/levels.json` - 90 campaign sheets, 366 daily sheets, 8 notes, 6 galleries.
- `tools/gen_levels.py` - deterministic generator using recursive guillotine partitions and exact-cover uniqueness.
- `tools/verify_levels.py` - independent exact-cover checker that does not import the generator.
- `tools/make_icon.py` - 1024x1024 opaque icon renderer.
- `tools/make_store_shots.py` - 8 iPhone and 6 iPad App Store frames.
- `tools/make_web_shots.py` - 12 JPEG gallery images for GitHub Pages.
- `tools/make_contact_sheet.py` - contact sheet of the 14 standard captures.
- `tools/check_pages.py` - pages, assets, ASCII guard and export-preset validation.

## Reproduce

```powershell
$PY='C:\Users\xing\AppData\Local\Doubao\User Data\sandbox_runtime\bases\443d029cf52a32ab98529bf54f395ce1\python\python.exe'
& $PY tools/gen_levels.py
& $PY tools/verify_levels.py
& $PY tools/make_icon.py
& $PY tools/make_store_shots.py
& $PY tools/make_web_shots.py
& $PY tools/make_contact_sheet.py
& $PY tools/check_pages.py
```

Godot checks:

```powershell
godot --headless --path . --script tests/test_rules.gd
godot --headless --path . --script tests/smoke_ui.gd
```

Screenshot capture uses `PM_SHOT_DIR` and `PM_SHOT_TAG`, at 360x640, 360x780 and 480x640.

## Shipping identity

- App Store name: Compile Errors: The Paper Mill
- Bundle ID: com.lixing.compileerrorsthepapermill
- SKU: papermill-ios-001
- Price: USD 3.99
- Pages: https://lm203688.github.io/papermill/
- Privacy: https://lm203688.github.io/papermill/privacy.html
- Support: https://lm203688.github.io/papermill/support.html
- Save file: user://the_paper_mill_save.json
- Supply: all territories except China mainland

App Apple ID and submission state are recorded in RELEASE_STATUS.md once assigned.