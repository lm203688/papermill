#!/usr/bin/env python3
"""Independent verifier for Compile Errors: The Paper Mill.

Does not import the generator. Re-implements the rectangle partition check and
an exact-cover uniqueness search from scratch, then audits every campaign and
daily sheet plus content structure and reachability.
"""
import json
import sys
from datetime import date, timedelta

PATH = "data/levels.json"


def rect_mask(size, r0, c0, rw, rh):
    m = 0
    for r in range(r0, r0 + rh):
        for c in range(c0, c0 + rw):
            if not (0 <= r < size and 0 <= c < size):
                return None
            m |= 1 << (r * size + c)
    return m


def check_partition(size, clues, rects):
    """Validate a proposed partition against the puzzle rules."""
    total = (1 << (size * size)) - 1
    seen = 0
    clue_cells = {(r, c): n for r, c, n in clues}
    if len(clue_cells) != len(clues):
        return False
    for r, c, n in clues:
        if not (0 <= r < size and 0 <= c < size) or n < 1 or n > size * size:
            return False
    covered_clues = 0
    for r0, c0, rw, rh in rects:
        if rw < 1 or rh < 1:
            return False
        m = rect_mask(size, r0, c0, rw, rh)
        if m is None or (m & seen):
            return False
        seen |= m
        inside = [(r, c) for r, c in clue_cells if (m >> (r * size + c)) & 1]
        if len(inside) != 1:
            return False
        if clue_cells[inside[0]] != rw * rh:
            return False
        covered_clues += 1
    return seen == total and covered_clues == len(clues)


def independent_count(size, clues, cap=2):
    """First-uncovered-cell search over all stamp-anchored rectangles."""
    total_bits = [1 << i for i in range(size * size)]
    clue_map = {(r, c): n for r, c, n in clues}
    by_cell = [[] for _ in range(size * size)]
    for r, c, n in clues:
        for w in range(1, n + 1):
            if n % w:
                continue
            h = n // w
            if w > size or h > size:
                continue
            for r0 in range(max(0, r - h + 1), min(r, size - h) + 1):
                for c0 in range(max(0, c - w + 1), min(c, size - w) + 1):
                    found = []
                    for rr in range(r0, r0 + h):
                        for cc in range(c0, c0 + w):
                            if (rr, cc) in clue_map:
                                found.append((rr, cc))
                    if found != [(r, c)]:
                        continue
                    m = rect_mask(size, r0, c0, w, h)
                    for rr in range(r0, r0 + h):
                        for cc in range(c0, c0 + w):
                            by_cell[rr * size + cc].append(m)
    found_count = 0

    def walk(used):
        nonlocal found_count
        if found_count >= cap:
            return
        if used == (1 << (size * size)) - 1:
            found_count += 1
            return
        # Plain row-major first uncovered cell.
        idx = 0
        while idx < size * size and (used >> idx) & 1:
            idx += 1
        for m in by_cell[idx]:
            if not (m & used):
                # Delete duplicates so identical placements are not double-counted.
                pass
        done = set()
        for m in by_cell[idx]:
            if not (m & used) and m not in done:
                done.add(m)
                walk(used | m)
                if found_count >= cap:
                    return

    walk(0)
    return found_count


def audit_board(size, clues, solution, par, budget, where, errors):
    if not check_partition(size, clues, solution):
        errors.append("%s: stored partition violates rules" % where)
        return
    if par != len(solution) or budget != par + 8:
        errors.append("%s: par/budget mismatch" % where)
    if independent_count(size, clues, 2) != 1:
        errors.append("%s: not unique under independent search" % where)


def main():
    data = json.load(open(PATH, encoding="utf-8"))
    errors = []
    meta = data["meta"]
    if len(data["levels"]) != 90 or len(data["daily"]) != 366:
        errors.append("count mismatch")
    if len(data["lenses"]) != 8 or len(data["chapters"]) != 6:
        errors.append("codex/chapter mismatch")
    lens_ids = {x["id"] for x in data["lenses"]}
    reachable = set()
    clue_hist = {}
    par_hist = {}
    size_hist = {}
    seen_keys = set()
    for i, lv in enumerate(data["levels"]):
        where = "campaign %d" % (i + 1)
        if lv["id"] != i or lv["chapter"] != i // 15 or lv["slot"] != i % 15 + 1:
            errors.append("%s: id/chapter/slot mismatch" % where)
        if lv["lens"] not in lens_ids:
            errors.append("%s: unknown note id" % where)
        reachable.add(lv["lens"])
        audit_board(lv["size"], lv["clues"], lv["solution"], lv["par"], lv["budget"], where, errors)
        if not check_partition(lv["size"], lv["clues"], lv["solution"]):
            # avoid hashing impossible structure
            continue
        key = (lv["size"], tuple(map(tuple, lv["clues"])))
        if key in seen_keys:
            errors.append("%s: duplicate puzzle" % where)
        seen_keys.add(key)
        clue_hist[len(lv["clues"])] = clue_hist.get(len(lv["clues"]), 0) + 1
        par_hist[lv["par"]] = par_hist.get(lv["par"], 0) + 1
        size_hist[lv["size"]] = size_hist.get(lv["size"], 0) + 1
    # Every note reachable in the campaign, each chapter's lead note too.
    if reachable != lens_ids:
        errors.append("unreachable notes: %s" % sorted(lens_ids - reachable))
    for i, ch in enumerate(data["chapters"]):
        if ch["lens"] not in reachable:
            errors.append("chapter %d note unreachable" % (i + 1))
    # Daily coverage.
    d0 = date(2024, 1, 1)
    seen_daily = set()
    for k, day in enumerate(data["daily"]):
        d = d0 + timedelta(days=k)
        want = d.strftime("%m-%d")
        where = "daily %s" % want
        if day["key"] != want or day["date"] != "2026-" + want:
            errors.append("%s: date mismatch" % where)
        audit_board(day["size"], day["clues"], day["solution"], day["par"], day["budget"], where, errors)
        if not check_partition(day["size"], day["clues"], day["solution"]):
            continue
        key = (day["size"], tuple(map(tuple, day["clues"])))
        if key in seen_daily or key in seen_keys:
            errors.append("%s: duplicate puzzle" % where)
        seen_daily.add(key)
    if errors:
        print("VERIFY FAIL:")
        for e in errors[:30]:
            print(" -", e)
        sys.exit(1)
    print("VERIFY PASS: 90 campaign + 366 daily, all unique by independent exact cover")
    print("clue count histogram:", dict(sorted(clue_hist.items())))
    print("par histogram:", dict(sorted(par_hist.items())))
    print("size histogram:", dict(sorted(size_hist.items())))
    print("notes reachable:", len(reachable), "of", len(lens_ids))


if __name__ == "__main__":
    main()