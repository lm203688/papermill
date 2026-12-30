extends SceneTree
## Deterministic screenshot and pointer-hit driver for Compile Errors: The Paper Mill.
## Run: PM_SHOT_DIR=shots godot --path . --resolution 360x640 --script scripts/capture_shots.gd

const E = preload("res://scripts/engine.gd")

var main: Control
var out_dir := ""
var tag := ""
var pointer_ok := false


func _initialize() -> void:
	out_dir = OS.get_environment("PM_SHOT_DIR")
	if out_dir == "":
		out_dir = "res://shots"
	tag = OS.get_environment("PM_SHOT_TAG")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _shot(file_name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_root().get_texture().get_image()
	var path := out_dir.path_join(file_name)
	var err := img.save_png(path)
	print("SHOT ", tag, " ", file_name, " ", img.get_width(), "x", img.get_height(), " err=", err)


func _reset_progress(sound_on: bool = false) -> void:
	main.progress = {"solved": {}, "ratings": {}, "daily": {}, "seen": {},
		"settings": {"sound": sound_on}, "current": 0}
	main._normalize_progress()


func _pointer_cell(idx: int) -> void:
	for h in main.cell_hits:
		if int(h["idx"]) == idx:
			main._pointer_down((h["rect"] as Rect2).get_center())
			return


func _solution_arrays(lv: Dictionary) -> Array:
	var out: Array = []
	for p in lv.get("solution", []):
		var a: Array = p
		out.append([int(a[0]), int(a[1]), int(a[2]), int(a[3])])
	return out


func _tap_rect(rect: Array) -> void:
	var n: int = int(main.level.get("size", 4))
	var r0: int = int(rect[0])
	var c0: int = int(rect[1])
	var w: int = int(rect[2])
	var h: int = int(rect[3])
	_pointer_cell(r0 * n + c0)
	_pointer_cell((r0 + h - 1) * n + (c0 + w - 1))


func _place_partial(count: int, select_next: bool = false) -> void:
	var sol: Array = _solution_arrays(main.level)
	for i in range(min(count, sol.size())):
		if main.solved:
			break
		_tap_rect(sol[i])
	if select_next and not main.solved and count < sol.size():
		var nxt: Array = sol[count]
		var n: int = int(main.level.get("size", 4))
		for h in main.cell_hits:
			if int(h["idx"]) == int(nxt[0]) * n + int(nxt[1]):
				main._pointer_down((h["rect"] as Rect2).get_center())
				break


func _solve_pointer(with_frames: bool = false) -> void:
	for rect in _solution_arrays(main.level):
		if main.solved:
			break
		_tap_rect(rect)
		if with_frames:
			await _frames(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	get_root().add_child(main)
	await _frames(3)
	main.today_override = "2026-12-30"
	_reset_progress(false)
	main._go_title()
	main.clock_t = 0.85
	await _frames(2)
	await _shot("01_title.png")

	# Sheet 1 fresh: clean 4x4 with small stamped clues.
	main._start_level(0, true)
	await _frames(3)
	await _shot("02_sheet_01_fresh.png")

	# Sheet 5 midway: three panels cut, next corner selected.
	main._start_level(4, true)
	await _frames(3)
	_place_partial(3, true)
	main.tap_pulse_t = 0.0
	await _frames(3)
	await _shot("03_sheet_05_mid.png")

	# Finish sheet 5 from fresh through pointer taps for a par-clean result.
	main._start_level(4, true)
	await _frames(2)
	await _solve_pointer()
	var solved_ptr: bool = bool(main.solved) and str(main.stored_rating) == E.RATING_CLEAN
	main.tap_pulse_t = 0.0
	await _frames(3)
	await _shot("04_sheet_05_solved.png")

	# Pointer sanity on sheet 2: place the first correct panel, then UNDO restores a fresh sheet.
	main._start_level(1, true)
	await _frames(3)
	var sol1: Array = _solution_arrays(main.level)
	_tap_rect(sol1[0])
	var turn_ok: bool = main.turns_used == 1 and main.placements.size() == 1 and not main.solved
	main._pointer_down((main.buttons["undo"] as Rect2).get_center())
	var undo_ok: bool = main.turns_used == 0 and main.placements.is_empty()
	print("POINTER ", tag, " solve=", solved_ptr, " turn=", turn_ok, " undo=", undo_ok)
	pointer_ok = solved_ptr and turn_ok and undo_ok

	# Gallery II opener, sheet 16, 5x5 partly cut.
	main._start_level(15, true)
	await _frames(3)
	_place_partial(3, false)
	main.tap_pulse_t = 0.0
	await _frames(3)
	await _shot("05_sheet_16_gallery2.png")

	# Gallery IV opener, sheet 46, 6x6 partly cut.
	main._start_level(45, true)
	await _frames(3)
	_place_partial(4, true)
	main.tap_pulse_t = 0.0
	await _frames(3)
	await _shot("06_sheet_46_gallery4.png")

	# Final sheet 90 fresh, 7x7.
	main._start_level(89, true)
	await _frames(3)
	await _shot("07_sheet_90_final.png")

	# Ledger with believable progress in gallery III.
	_reset_progress(false)
	for i in [0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11]:
		main.progress["solved"][str(i)] = true
		main.progress["ratings"][str(i)] = E.RATING_CLEAN if i % 3 != 1 else E.RATING_STEADY
	for i in [15, 16, 18, 19, 20, 22, 24, 25, 27, 28]:
		main.progress["solved"][str(i)] = true
		main.progress["ratings"][str(i)] = E.RATING_CLEAN if i % 4 != 2 else E.RATING_STEADY
	for i in [30, 31, 32, 34, 35, 37]:
		main.progress["solved"][str(i)] = true
		main.progress["ratings"][str(i)] = E.RATING_CLEAN if i != 32 else E.RATING_LATE
	main._go_ledger(2)
	await _frames(3)
	await _shot("08_ledger_gallery3.png")

	# Mill notes page 1: six visible files, return and evening locked.
	_reset_progress(false)
	for lid in ["first", "pair", "line", "edge", "ridge", "crown"]:
		main.progress["seen"][lid] = true
	main._go_codex(0)
	await _frames(3)
	await _shot("09_notes_p1.png")

	# Mill notes page 2: return and evening still locked.
	main._go_codex(1)
	await _frames(3)
	await _shot("10_notes_p2.png")

	# Note file: THE LARGER SHEET.
	main._go_detail(4)
	await _frames(3)
	await _shot("11_note_sheet.png")

	# Manual.
	main._go_manual("title")
	await _frames(3)
	await _shot("12_manual.png")

	# Daily sheet for 30 Dec 2026, partly cut.
	main._go_title()
	main._start_daily()
	await _frames(2)
	_place_partial(3, true)
	main.tap_pulse_t = 0.0
	await _frames(3)
	await _shot("13_daily.png")

	# Settings.
	main.progress["settings"]["sound"] = true
	main._go_settings()
	await _frames(3)
	await _shot("14_settings.png")

	# Clean demo save.
	_reset_progress(true)
	main._write_save()
	await _frames(1)
	print("CAPTURE DONE ", tag, " pointer_ok=", pointer_ok)
	quit(0 if pointer_ok else 2)