extends SceneTree
## Rules, content and invariant tests for Compile Errors: The Paper Mill.
## Run: godot --headless --path . --script tests/test_rules.gd

const E = preload("res://scripts/engine.gd")
const DATA_PATH := "res://data/levels.json"

var checks := 0
var fails := 0


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails <= 60:
			printerr("FAIL ", label)


func _finish() -> void:
	if fails == 0:
		print("RULES PASS %d checks, 0 fails" % checks)
		quit(0)
	else:
		printerr("RULES FAIL %d checks, %d fails" % [checks, fails])
		quit(1)


func _solution_as_arrays(lv: Dictionary) -> Array:
	var out: Array = []
	for p in lv.get("solution", []):
		var a: Array = p
		out.append([int(a[0]), int(a[1]), int(a[2]), int(a[3])])
	return out


func _check_level(lv: Dictionary, label: String) -> void:
	var n: int = int(lv.get("size", 0))
	var par: int = int(lv.get("par", -1))
	var budget: int = int(lv.get("budget", -1))
	check(n >= 4 and n <= 7, label + " size 4..7")
	check(par >= 5, label + " par positive")
	check(budget == par + 8, label + " budget par + 8")
	var clues: Array = lv.get("clues", [])
	var sol: Array = _solution_as_arrays(lv)
	check(clues.size() == par, label + " one clue per panel")
	check(sol.size() == par, label + " solution panel count equals par")
	check(not E.is_complete(lv, []), label + " opening sheet unsolved")
	check(E.is_legal_set(lv, sol), label + " stored solution is a legal set of cuts")
	check(E.is_complete(lv, sol), label + " stored solution completes sheet")
	check(E.is_solved(lv, sol), label + " is_solved agrees")
	check(E.covered_count(lv, sol) == n * n, label + " solution covers every cell")
	check(E.placement_mask(sol, n) == (1 << (n * n)) - 1, label + " full bitmask")
	var owners: Array = E.owner_grid(lv, sol)
	check(owners.size() == n * n, label + " owner grid size")
	var owner_ok := true
	for v in owners:
		if int(v) < 0:
			owner_ok = false
	check(owner_ok, label + " every cell has an owner")
	var seen_cells := {}
	for s in clues:
		var a: Array = s
		var r: int = int(a[0])
		var c: int = int(a[1])
		var val: int = int(a[2])
		check(r >= 0 and r < n and c >= 0 and c < n, label + " clue in bounds")
		check(val >= 1 and val <= n * n, label + " clue area range")
		check(not seen_cells.has(r * n + c), label + " clue cell unique")
		seen_cells[r * n + c] = true
		check(E.stamp_at(lv, r, c) == val, label + " stamp_at returns clue")
	var built: Array = []
	for p in sol:
		var b: Array = p
		var r0: int = int(b[0])
		var c0: int = int(b[1])
		var w: int = int(b[2])
		var h: int = int(b[3])
		check(r0 >= 0 and c0 >= 0 and w >= 1 and h >= 1, label + " rect positive")
		check(r0 + h <= n and c0 + w <= n, label + " rect inside sheet")
		var chk: Dictionary = E.validate_rect(lv, built, r0, c0, r0 + h - 1, c0 + w - 1)
		check(bool(chk["ok"]), label + " each stored rect legal in order")
		check(chk.get("rect", []) == [r0, c0, w, h], label + " rect normalizes same")
		built.append([r0, c0, w, h])
	# Removing any one panel leaves the sheet incomplete.
	for k in range(sol.size()):
		var cut: Array = []
		for j in range(sol.size()):
			if j != k:
				cut.append(sol[j])
		check(not E.is_complete(lv, cut), label + " removing panel %d breaks completion" % k)
	# Clone independence and damage detection.
	var damaged: Array = sol.duplicate(true)
	var d0: Array = damaged[0]
	d0[2] = int(d0[2]) + 1
	check(not E.is_legal_set(lv, damaged), label + " widened rect is not legal")
	# Rating thresholds.
	check(E.rating_for(par, par) == E.RATING_CLEAN, label + " rating clean")
	check(E.rating_for(par + 1, par) == E.RATING_STEADY, label + " rating steady +1")
	check(E.rating_for(par + 4, par) == E.RATING_STEADY, label + " rating steady +4")
	check(E.rating_for(par + 5, par) == E.RATING_LATE, label + " rating late +5")


func _initialize() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		check(false, "levels.json exists")
		_finish()
		return
	var data = JSON.parse_string(f.get_as_text())
	check(typeof(data) == TYPE_DICTIONARY, "data is dictionary")
	if typeof(data) != TYPE_DICTIONARY:
		_finish()
		return
	# Toy 4x4 sheet with three stamps:
	# left strip (2 wide x 4 tall = 8), top-right 2x2 (4), bottom-right 2x2 (4).
	var toy := {"size": 4, "clues": [[1, 0, 8], [0, 3, 4], [3, 2, 4]],
		"solution": [[0, 0, 2, 4], [0, 2, 2, 2], [2, 2, 2, 2]], "par": 3, "budget": 11}
	var toy_sol: Array = _solution_as_arrays(toy)
	check(E.stamp_at(toy, 1, 0) == 8 and E.stamp_at(toy, 3, 2) == 4 and E.stamp_at(toy, 0, 0) == 0, "toy stamp lookup")
	var sg: Array = E.stamp_grid(toy)
	check(sg.size() == 16 and int(sg[4]) == 8 and int(sg[3]) == 4 and int(sg[14]) == 4 and int(sg[0]) == 0, "toy stamp grid")
	check(E.normalize_rect(3, 2, 2, 2) == [2, 2, 1, 2], "normalize reversed corners")
	check(E.validate_rect(toy, [], 1, 0, 0, 0)["reason"] == "WRONG PANEL AREA", "wrong area rejected")
	check(E.validate_rect(toy, [], 0, 0, 0, 0)["reason"] == "NEEDS ONE STAMP", "empty rect needs one stamp")
	check(E.validate_rect(toy, [], 0, 0, 1, 3)["reason"] == "NEEDS ONE STAMP", "two stamps rejected")
	check(E.validate_rect(toy, [], 0, 0, 0, 4)["reason"] == "OUTSIDE THE SHEET", "out of bounds rejected")
	var top_row := E.validate_rect(toy, [], 0, 0, 0, 3)
	check(bool(top_row["ok"]) and top_row["rect"] == [0, 0, 4, 1], "single-stamp strip is a legal shape")
	var with_strip: Array = [top_row["rect"]]
	check(E.validate_rect(toy, with_strip, 0, 2, 1, 3)["reason"] == "OVERLAPS A CUT", "overlap rejected")
	check(E.validate_rect(toy, with_strip, 2, 2, 3, 3)["ok"], "non-overlapping wrong panel is still legal")
	var first: Dictionary = E.place(toy, [], 0, 0, 1, 1)
	check(not bool(first["ok"]), "wrong area not placed")
	var placed1: Dictionary = E.place(toy, [], 0, 0, 3, 1)
	check(bool(placed1["ok"]) and placed1["placements"] == [[0, 0, 2, 4]], "left strip placed")
	var placed2: Dictionary = E.place(toy, placed1["placements"], 0, 2, 1, 3)
	check(bool(placed2["ok"]) and placed2["placements"].size() == 2, "top-right panel placed")
	check(not E.is_complete(toy, placed2["placements"]), "two panels leave a gap")
	var placed3: Dictionary = E.place(toy, placed2["placements"], 2, 2, 3, 3)
	check(bool(placed3["ok"]) and E.is_complete(toy, placed3["placements"]), "third panel completes toy")
	check(E.is_solved(toy, placed3["placements"]), "toy solved")
	check(E.undo(placed3["placements"]) == placed2["placements"], "undo helper drops last panel")
	check(not E.is_complete(toy, E.undo(placed3["placements"])), "undo leaves incomplete toy")
	check(str(E.rating_for(3, 3)) == E.RATING_CLEAN and str(E.rating_for(8, 3)) == E.RATING_LATE, "toy rating thresholds")
	# Data shape.
	var levels: Array = data.get("levels", [])
	var daily: Array = data.get("daily", [])
	var lenses: Array = data.get("lenses", [])
	var chapters: Array = data.get("chapters", [])
	check(levels.size() == 90, "90 campaign sheets")
	check(daily.size() == 366, "366 daily sheets")
	check(lenses.size() == 8, "8 mill notes")
	check(chapters.size() == 6, "6 galleries")
	var lens_ids := {}
	for l in lenses:
		lens_ids[str((l as Dictionary).get("id", ""))] = true
	for ch in range(6):
		var cnt := 0
		for lv in levels:
			if int((lv as Dictionary).get("chapter", -1)) == ch:
				cnt += 1
		check(cnt == 15, "gallery %d has 15 sheets" % ch)
	var keys := {}
	var seen_lenses := {}
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		_check_level(lv, "C%d" % i)
		check(int(lv.get("id", -1)) == i, "C%d id sequential" % i)
		var lid := str(lv.get("lens", ""))
		check(lens_ids.has(lid), "C%d note exists" % i)
		seen_lenses[lid] = true
	for lv in daily:
		var key := str((lv as Dictionary).get("key", ""))
		check(not keys.has(key), "daily key unique " + key)
		keys[key] = true
		_check_level(lv, "D" + key)
	check(keys.size() == 366 and keys.has("01-01") and keys.has("02-29") and keys.has("12-31"), "daily keys cover leap year")
	check(seen_lenses.size() == 8, "campaign files all eight notes")
	# Helpers.
	var solved_map := {"0": true, "1": true, "15": true}
	check(E.count_solved(levels, solved_map) == 3, "count solved")
	check(E.first_unsolved(levels, solved_map) == 2, "first unsolved")
	check(E.first_unsolved_in_chapter(levels, solved_map, 1) == 16, "first unsolved in gallery II")
	check(E.level_by_id(levels, 44) == 44 and E.level_by_id(levels, 999) == -1, "level_by_id")
	check(E.rating_rank(E.RATING_CLEAN) > E.rating_rank(E.RATING_STEADY), "rank clean > steady")
	check(E.rating_rank(E.RATING_STEADY) > E.rating_rank(E.RATING_LATE), "rank steady > late")
	check(E.rating_rank("") == 0, "rank empty")
	_finish()