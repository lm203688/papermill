extends RefCounted
## Pure rules for Compile Errors: The Paper Mill.
## A sheet is an n x n grid. Stamped clues name the area of the single panel
## that must cover them. A legal cut is an axis-aligned rectangle inside the
## sheet, contains exactly one stamp, has area equal to that stamp, and does
## not overlap any earlier cut. The sheet is complete when every cell is
## covered by a set of legal cuts.

const RATING_CLEAN := "CLEAN CUT"
const RATING_STEADY := "STEADY CUT"
const RATING_LATE := "LATE CUT"


static func sheet_size(level: Dictionary) -> int:
	return int(level.get("size", 4))


static func stamp_at(level: Dictionary, r: int, c: int) -> int:
	for s in level.get("clues", []):
		var a: Array = s
		if int(a[0]) == r and int(a[1]) == c:
			return int(a[2])
	return 0


static func stamp_grid(level: Dictionary) -> Array:
	var n := sheet_size(level)
	var out: Array = []
	out.resize(n * n)
	for i in range(out.size()):
		out[i] = 0
	for s in level.get("clues", []):
		var a: Array = s
		out[int(a[0]) * n + int(a[1])] = int(a[2])
	return out


static func normalize_rect(r1: int, c1: int, r2: int, c2: int) -> Array:
	var r0: int = min(r1, r2)
	var c0: int = min(c1, c2)
	var r3: int = max(r1, r2)
	var c3: int = max(c1, c2)
	return [r0, c0, c3 - c0 + 1, r3 - r0 + 1]


static func rect_mask(r0: int, c0: int, w: int, h: int, n: int) -> int:
	var mask := 0
	for r in range(r0, r0 + h):
		for c in range(c0, c0 + w):
			if r >= 0 and r < n and c >= 0 and c < n:
				mask |= 1 << (r * n + c)
	return mask


static func placement_mask(placements: Array, n: int) -> int:
	var mask := 0
	for p in placements:
		var a: Array = p
		mask |= rect_mask(int(a[0]), int(a[1]), int(a[2]), int(a[3]), n)
	return mask


static func validate_rect(level: Dictionary, placements: Array, r1: int, c1: int, r2: int, c2: int) -> Dictionary:
	var n := sheet_size(level)
	if r1 < 0 or c1 < 0 or r2 < 0 or c2 < 0 or r1 >= n or c1 >= n or r2 >= n or c2 >= n:
		return {"ok": false, "reason": "OUTSIDE THE SHEET", "rect": []}
	var rect := normalize_rect(r1, c1, r2, c2)
	var r0: int = int(rect[0])
	var c0: int = int(rect[1])
	var w: int = int(rect[2])
	var h: int = int(rect[3])
	var used := placement_mask(placements, n)
	var mask := rect_mask(r0, c0, w, h, n)
	if (mask & used) != 0:
		return {"ok": false, "reason": "OVERLAPS A CUT", "rect": rect}
	var stamps := 0
	var value := 0
	for r in range(r0, r0 + h):
		for c in range(c0, c0 + w):
			var v := stamp_at(level, r, c)
			if v > 0:
				stamps += 1
				value = v
	if stamps != 1:
		return {"ok": false, "reason": "NEEDS ONE STAMP", "rect": rect}
	if w * h != value:
		return {"ok": false, "reason": "WRONG PANEL AREA", "rect": rect}
	return {"ok": true, "reason": "", "rect": rect}


static func place(level: Dictionary, placements: Array, r1: int, c1: int, r2: int, c2: int) -> Dictionary:
	var check := validate_rect(level, placements, r1, c1, r2, c2)
	if not bool(check["ok"]):
		return check
	var next: Array = []
	for p in placements:
		next.append(p)
	next.append(check["rect"])
	return {"ok": true, "reason": "", "rect": check["rect"], "placements": next}


static func undo(placements: Array) -> Array:
	var next: Array = []
	for i in range(placements.size() - 1):
		next.append(placements[i])
	return next


static func is_legal_set(level: Dictionary, placements: Array) -> bool:
	var n := sheet_size(level)
	var built: Array = []
	for p in placements:
		var a: Array = p
		if a.size() != 4:
			return false
		var r0 := int(a[0])
		var c0 := int(a[1])
		var w := int(a[2])
		var h := int(a[3])
		if w < 1 or h < 1 or r0 < 0 or c0 < 0 or r0 + h > n or c0 + w > n:
			return false
		var check := validate_rect(level, built, r0, c0, r0 + h - 1, c0 + w - 1)
		if not bool(check["ok"]):
			return false
		built.append([r0, c0, w, h])
	return true


static func is_complete(level: Dictionary, placements: Array) -> bool:
	var n := sheet_size(level)
	if placements.size() != level.get("clues", []).size():
		return false
	if not is_legal_set(level, placements):
		return false
	var full: int = ((1 << (n * n)) - 1)
	return placement_mask(placements, n) == full


static func is_solved(level: Dictionary, placements: Array) -> bool:
	return is_complete(level, placements)


static func owner_grid(level: Dictionary, placements: Array) -> Array:
	var n := sheet_size(level)
	var out: Array = []
	out.resize(n * n)
	for i in range(out.size()):
		out[i] = -1
	for pi in range(placements.size()):
		var a: Array = placements[pi]
		var r0 := int(a[0])
		var c0 := int(a[1])
		var w := int(a[2])
		var h := int(a[3])
		for r in range(r0, r0 + h):
			for c in range(c0, c0 + w):
				out[r * n + c] = pi
	return out


static func covered_count(level: Dictionary, placements: Array) -> int:
	var n := sheet_size(level)
	var mask := placement_mask(placements, n)
	var k := 0
	for i in range(n * n):
		if ((mask >> i) & 1) != 0:
			k += 1
	return k


static func rating_for(turns: int, par: int) -> String:
	if turns <= par:
		return RATING_CLEAN
	if turns <= par + 4:
		return RATING_STEADY
	return RATING_LATE


static func rating_rank(r: String) -> int:
	if r == RATING_CLEAN:
		return 3
	if r == RATING_STEADY:
		return 2
	if r == RATING_LATE:
		return 1
	return 0


static func first_unsolved(levels: Array, solved: Dictionary) -> int:
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		if not bool(solved.get(str(int(lv.get("id", i))), false)):
			return i
	return 0


static func first_unsolved_in_chapter(levels: Array, solved: Dictionary, chapter: int) -> int:
	var first_in_ch := -1
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		if int(lv.get("chapter", -1)) != chapter:
			continue
		if first_in_ch < 0:
			first_in_ch = i
		if not bool(solved.get(str(int(lv.get("id", i))), false)):
			return i
	return first_in_ch if first_in_ch >= 0 else 0


static func count_solved(levels: Array, solved: Dictionary) -> int:
	var n := 0
	for lv in levels:
		if bool(solved.get(str(int((lv as Dictionary).get("id", -1))), false)):
			n += 1
	return n


static func level_by_id(levels: Array, id: int) -> int:
	for i in range(levels.size()):
		if int((levels[i] as Dictionary).get("id", -1)) == id:
			return i
	return -1