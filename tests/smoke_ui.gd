extends SceneTree
## Headless full-flow UI smoke test for Compile Errors: The Paper Mill.
## Run: godot --headless --path . --quit-after 5000 --script tests/smoke_ui.gd

const E = preload("res://scripts/engine.gd")

var main: Control
var fails := 0
var checks := 0


func _ck(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", msg)


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _reset(sound: bool = false) -> void:
	main.progress = {"solved": {}, "ratings": {}, "daily": {}, "seen": {},
		"settings": {"sound": sound}, "current": 0}
	main._normalize_progress()


func _center_of(idx: int) -> Vector2:
	for h in main.cell_hits:
		if int(h["idx"]) == idx:
			return (h["rect"] as Rect2).get_center()
	return Vector2(-1, -1)


func _tap_cell(idx: int) -> void:
	var c := _center_of(idx)
	_ck(c.x >= 0.0, "cell %d has hit rect" % idx)
	main._pointer_down(c)


func _solution_arrays(lv: Dictionary) -> Array:
	var out: Array = []
	for p in lv.get("solution", []):
		var a: Array = p
		out.append([int(a[0]), int(a[1]), int(a[2]), int(a[3])])
	return out


func _solve_by_pointer(with_frames: bool = false) -> void:
	var lv: Dictionary = main.level
	var n: int = int(lv.get("size", 4))
	var sol: Array = _solution_arrays(lv)
	for p in sol:
		if main.solved:
			break
		var a: Array = p
		var r0: int = int(a[0])
		var c0: int = int(a[1])
		var w: int = int(a[2])
		var h: int = int(a[3])
		_tap_cell(r0 * n + c0)
		if with_frames:
			await _frames(1)
		_tap_cell((r0 + h - 1) * n + (c0 + w - 1))
		if with_frames:
			await _frames(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	get_root().add_child(main)
	await _frames(3)

	main.today_override = "2026-12-30"
	_reset(false)
	_ck(main.screen == "title", "boot to title")
	_ck(main.font_display != null and main.font_bold != null and main.font_body != null and main.font_mono != null, "fonts loaded")
	_ck(main.levels.size() == 90 and main.daily.size() == 366 and main.daily_by_key.size() == 366, "data loaded")
	_ck(main.lenses.size() == 8 and main.chapters.size() == 6 and main.lens_by_id.size() == 8, "notes and chapters loaded")
	_ck(main.buttons.has("begin") and main.buttons.has("daily") and main.buttons.has("codex") and main.buttons.has("manual") and main.buttons.has("settings"), "title buttons registered")

	# Title -> manual -> back.
	main._pointer_down((main.buttons["manual"] as Rect2).get_center())
	await _frames(2)
	_ck(main.screen == "manual" and main.buttons.has("manual_back") and main.buttons.has("manual_start"), "manual opens with back and start")
	main._on_button("manual_back")
	await _frames(1)
	_ck(main.screen == "title", "manual back returns title")

	# Begin starts sheet 1 fresh.
	main._on_button("begin")
	await _frames(3)
	_ck(main.screen == "game" and not main.is_daily and main.level_index == 0, "begin starts sheet 1")
	_ck(not main.solved and not main.failed and main.turns_used == 0 and main.history.is_empty(), "initial sheet fresh")
	_ck(main.cell_hits.size() == 16, "4x4 sheet exposes 16 cell hit zones")
	_ck(main.buttons.has("undo") and main.buttons.has("restart") and main.buttons.has("manual_game"), "game controls registered")

	# Corner select and cancel.
	main._tap_at(3)
	_ck(main.selected_idx == 3 and main.turns_used == 0, "first corner selects with no turn")
	main._tap_at(3)
	_ck(main.selected_idx == -1 and main.turns_used == 0, "non-one corner tap clears selection")

	# Refused cut costs one turn and one mistake; restart resets.
	main._tap_at(3)
	main._tap_at(2)
	_ck(main.turns_used == 1 and main.mistakes_used == 1 and main.placements.is_empty(), "refused cut consumes one turn")
	_ck(main.selected_idx == 3, "first corner stays after refused cut")
	main._tap_at(3)
	_ck(main.selected_idx == -1, "selected corner can be cleared")
	main._on_button("restart")
	_ck(main.turns_used == 0 and main.mistakes_used == 0 and main.placements.is_empty(), "restart clears refused cuts")

	# A one-square panel is cut by tapping its lone stamp twice.
	main._tap_at(0)
	main._tap_at(0)
	_ck(main.placements.size() == 1 and main.turns_used == 1, "one-square panel placed by double tap")
	_ck(main.placements[0] == [0, 0, 1, 1], "one-square panel geometry")
	main._on_button("undo")
	_ck(main.placements.is_empty() and main.turns_used == 0 and main.history.is_empty(), "undo lifts the panel and its turn")

	# Wrong valid shape in a fresh copy wastes a turn and blocks the sheet until undone.
	var alt_done := false
	var lv0: Dictionary = main.level
	var n0: int = int(lv0.get("size", 4))
	for r1 in range(n0):
		for c1 in range(n0):
			for r2 in range(r1, n0):
				for c2 in range(c1, n0):
					if alt_done:
						continue
					var chk: Dictionary = E.validate_rect(lv0, [], r1, c1, r2, c2)
					if bool(chk["ok"]):
						var rc: Array = chk["rect"]
						if not _in_solution(rc, _solution_arrays(lv0)):
							main._tap_at(r1 * n0 + c1)
							main._tap_at(r2 * n0 + c2)
							alt_done = true
							_ck(main.placements.size() == 1 and main.turns_used == 1, "wrong legal shape is placed and costs a turn")
							main._on_button("undo")
							_ck(main.placements.is_empty() and main.turns_used == 0, "undo lifts wrong legal shape")
	if alt_done:
		_ck(main.mistakes_used == 0, "wrong legal shape is not a refused cut")
	else:
		_ck(true, "no alternative legal shape on sheet 1")

	# Solve sheet 1 through real pointer hit zones.
	var par0: int = int(lv0.get("par", 1))
	await _solve_by_pointer(true)
	_ck(main.solved, "sheet 1 solved via pointer cells")
	_ck(main.turns_used == par0 and main.mistakes_used == 0, "sheet 1 uses par turns with no refused cuts")
	_ck(main.run_rating == E.RATING_CLEAN and main.stored_rating == E.RATING_CLEAN, "clean cut recorded")
	_ck(bool(main.progress["solved"].get("0", false)), "sheet 1 saved solved")
	_ck(str(main.progress["ratings"].get("0", "")) == E.RATING_CLEAN, "sheet 1 rating saved")
	_ck(bool(main.progress["seen"].get("first", false)), "sheet 1 unlocks first note")
	_ck(main.buttons.has("next") and main.buttons.has("replay") and main.buttons.has("pass_done"), "solved overlay controls registered")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(main.SAVE_PATH))
	_ck(typeof(saved) == TYPE_DICTIONARY and saved["solved"].has("0"), "save file contains sheet 1")
	# Input locks after solve.
	var locked_turns: int = main.turns_used
	var locked_n: int = main.placements.size()
	main._tap_at(3)
	main._on_button("undo")
	_ck(main.placements.size() == locked_n and main.turns_used == locked_turns, "solved sheet ignores taps and undo")
	main._on_button("next")
	await _frames(3)
	_ck(main.level_index == 1 and not main.solved and main.turns_used == 0, "next advances to sheet 2")

	# Reopen solved sheet 1 shows solution and rating.
	main._start_level(0)
	await _frames(2)
	_ck(main.solved and main.stored_rating == E.RATING_CLEAN and main.turns_used == par0, "reopened solved sheet shows solution")
	_ck(main.placements == _solution_arrays(main.level), "reopened sheet equals stored solution")
	main._on_button("replay")
	await _frames(1)
	_ck(not main.solved and main.turns_used == 0 and main.history.is_empty(), "replay restarts a solved sheet")

	# Budget exhaustion through repeated refused cuts; undo recovers a turn if a panel exists.
	main._start_level(0, true)
	await _frames(2)
	var burn_lv: Dictionary = main.level
	var budget: int = int(burn_lv.get("budget", 13))
	main._tap_at(0)
	main._tap_at(0)
	_ck(main.placements.size() == 1 and main.turns_used == 1, "burn sheet has one placed panel")
	var guard := 0
	while main.turns_used < budget and guard < 40:
		if main.selected_idx < 0:
			main._tap_at(3)
		main._tap_at(2)
		guard += 1
	_ck(main.failed and not main.solved and main.turns_used == budget, "budget exhaustion fails the sheet")
	var locked_turns2: int = main.turns_used
	main._tap_at(3)
	_ck(main.turns_used == locked_turns2, "failed sheet ignores taps")
	main._on_button("undo")
	_ck(not main.failed and main.turns_used == budget - 1 and main.placements.is_empty(), "undo recovers one turn from a spent sheet")
	main._on_button("restart")
	_ck(not main.failed and main.turns_used == 0 and main.mistakes_used == 0 and main.placements.is_empty(), "restart recovers a fresh sheet")

	# Daily sheet for 30 Dec 2026.
	_reset(false)
	main._on_button("daily")
	await _frames(3)
	_ck(main.screen == "game" and main.is_daily and str(main.level.get("key", "")) == "12-30", "daily starts 12-30 sheet")
	await _solve_by_pointer(true)
	_ck(main.solved and str(main.progress["daily"].get("2026-12-30", "")) == main.run_rating, "daily solved and stamped")
	main._on_button("next")
	await _frames(2)
	_ck(main.screen == "title", "daily next returns title")
	main._on_button("daily")
	await _frames(2)
	_ck(main.screen == "game" and main.is_daily and main.solved, "completed daily reopens solved")
	main._on_button("to_title")
	await _frames(1)

	# Solve one sheet per gallery to unlock six notes and sweep all board sizes.
	for ch in range(6):
		var idx := ch * 15
		main._start_level(idx, true)
		await _frames(2)
		_ck(main.cell_hits.size() == int(main.level.get("size", 4)) * int(main.level.get("size", 4)), "gallery %d hit zones match board" % ch)
		await _solve_by_pointer(false)
		_ck(main.solved and main.run_rating == E.RATING_CLEAN, "gallery %d opener solved clean" % ch)
	var seen_n := 0
	for l in main.lenses:
		if bool(main.progress["seen"].get(str((l as Dictionary).get("id", "")), false)):
			seen_n += 1
	_ck(seen_n == 6, "six gallery openers unlock six distinct notes")

	# Ledger navigation and continue.
	main._go_ledger(0)
	await _frames(2)
	_ck(main.screen == "ledger" and main.chapter_view == 0, "ledger opens")
	_ck(main.buttons.has("ch_prev") and main.buttons.has("ch_next") and main.buttons.has("lvl:0"), "ledger controls registered")
	main._on_button("ch_next")
	_ck(main.chapter_view == 1, "ledger next gallery")
	main._on_button("continue")
	await _frames(2)
	_ck(main.screen == "game" and main.level_index == 16, "continue skips solved gallery opener")

	# Notes pages, locked and unlocked detail.
	main._go_codex(0)
	await _frames(2)
	_ck(main.screen == "codex" and main.buttons.has("lens:0") and not main.buttons.has("lens:4"), "notes page 1 shows unlocked page-1 notes")
	main._on_button("codex_next")
	await _frames(1)
	_ck(main.codex_page == 1 and main.buttons.has("lens:4") and main.buttons.has("lens:7") and not main.buttons.has("lens:5") and not main.buttons.has("lens:6"), "notes page 2 shows unlocked ridge and crown notes but hides locked return and evening")
	main._on_button("lens:4")
	await _frames(1)
	_ck(main.screen == "detail" and main.codex_detail == 4, "unlocked ridge note opens detail")
	main._on_button("detail_back2")
	await _frames(1)
	_ck(main.screen == "codex", "detail back returns notes")
	main._on_button("codex_prev")
	await _frames(1)
	main._on_button("lens:0")
	await _frames(1)
	_ck(main.screen == "detail" and main.codex_detail == 0, "note 1 detail opens")
	main._on_button("detail_back")
	await _frames(1)
	main._on_button("to_title")
	await _frames(1)
	_ck(main.screen == "title", "notes return title")

	# Settings: sound toggle persisted; erase arms then clears.
	main._on_button("settings")
	await _frames(2)
	_ck(main.screen == "settings", "settings opens")
	var before_sound: bool = main._sound_on()
	main._on_button("sound")
	_ck(main._sound_on() != before_sound, "sound toggles")
	var raw_after_sound = JSON.parse_string(FileAccess.get_file_as_string(main.SAVE_PATH))
	_ck(typeof(raw_after_sound) == TYPE_DICTIONARY and bool(raw_after_sound["settings"]["sound"]) == main._sound_on(), "sound setting persisted")
	main._on_button("erase")
	_ck(main.reset_armed_t > 0.0 and main.progress["solved"].size() > 0, "first erase arms without clearing")
	main._on_button("erase")
	await _frames(2)
	_ck(main.screen == "title" and main.progress["solved"].is_empty() and main.progress["seen"].is_empty(), "second erase clears progress and returns title")

	# Full 90-sheet UI sweep through pointer taps.
	_reset(false)
	for i in range(main.levels.size()):
		main._start_level(i, true)
		await _frames(1)
		await _solve_by_pointer(false)
		if not (main.solved and main.run_rating == E.RATING_CLEAN):
			_ck(false, "sheet %d sweep failed (solved=%s rating=%s)" % [i, str(main.solved), main.run_rating])
	_ck(E.count_solved(main.levels, main.progress["solved"]) == 90, "all 90 sheets solved in UI sweep")
	_ck(main.progress["seen"].size() == 8, "UI sweep unlocks all 8 notes")

	print("SMOKE %s %d checks, %d fails" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)


func _in_solution(rc: Array, sol: Array) -> bool:
	for p in sol:
		if p == rc:
			return true
	return false