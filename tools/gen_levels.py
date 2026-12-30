#!/usr/bin/env python3
"""Deterministic generator for Compile Errors: The Paper Mill.

Shikaku puzzle. A sheet is an n x n grid with stamped clue numbers. The solver
must cut the whole sheet into axis-aligned rectangles so that every rectangle
contains exactly one clue and its area equals that clue. Every puzzle is kept
only when exhaustive exact-cover search finds exactly one complete partition.
"""
import json
import random
import sys
from datetime import date, timedelta

SEED = 20270101
OUT = "data/levels.json"


def split_tiling(rng, w, h, pieces):
    """Return a guillotine partition into exactly `pieces` rectangles."""
    rects = [(0, 0, w, h)]
    while len(rects) < pieces:
        # Prefer splitting larger rectangles, with randomness among them.
        weights = [(rw * rh) ** 2 for _, _, rw, rh in rects]
        idx = rng.choices(range(len(rects)), weights=weights, k=1)[0]
        r0, c0, rw, rh = rects.pop(idx)
        opts = []
        for cut in range(1, rw):
            opts.append((0, cut, (r0, c0, cut, rh), (r0, c0 + cut, rw - cut, rh)))
        for cut in range(1, rh):
            opts.append((1, cut, (r0, c0, rw, cut), (r0 + cut, c0, rw, rh - cut)))
        if not opts:
            rects.append((r0, c0, rw, rh))
            break
        a, b = rng.choice(opts)[2:]
        rects.extend([a, b])
    return rects


def candidates_for(size, clues):
    """All rectangle candidates holding exactly one clue with matching area."""
    clue_at = {(r, c): n for r, c, n in clues}
    out = []
    for i, (r, c, n) in enumerate(clues):
        for rw in range(1, n + 1):
            if n % rw:
                continue
            rh = n // rw
            if rw > size or rh > size:
                continue
            for c0 in range(c - rw + 1, c + 1):
                if c0 < 0 or c0 + rw > size:
                    continue
                for r0 in range(r - rh + 1, r + 1):
                    if r0 < 0 or r0 + rh > size:
                        continue
                    mask = 0
                    cnt = 0
                    for rr in range(r0, r0 + rh):
                        for cc in range(c0, c0 + rw):
                            mask |= 1 << (rr * size + cc)
                            if (rr, cc) in clue_at:
                                cnt += 1
                    if cnt == 1:
                        out.append((i, r0, c0, rw, rh, mask))
    return out


def solve_count(size, clues, cap=2):
    """Count complete partitions up to cap using an exact-cover search."""
    total = (1 << (size * size)) - 1
    cands = candidates_for(size, clues)
    by_cell = [[] for _ in range(size * size)]
    for cand in cands:
        _, r0, c0, rw, rh, mask = cand
        for rr in range(r0, r0 + rh):
            for cc in range(c0, c0 + rw):
                by_cell[rr * size + cc].append(cand)
    found = []

    def rec(covered, chosen):
        if len(found) >= cap:
            return
        if covered == total:
            found.append([(r0, c0, rw, rh) for _, r0, c0, rw, rh, _ in chosen])
            return
        # Pick the uncovered cell with the fewest currently usable candidates.
        best_opts = None
        for i in range(size * size):
            if (covered >> i) & 1:
                continue
            opts = [cd for cd in by_cell[i] if not (cd[5] & covered)]
            if not opts:
                return
            if best_opts is None or len(opts) < len(best_opts):
                best_opts = opts
                if len(best_opts) == 1:
                    break
        for cd in best_opts:
            rec(covered | cd[5], chosen + [cd])
            if len(found) >= cap:
                return

    rec(0, [])
    return found


def make_puzzle(rng, size, pieces, forbidden=set(), max_tries=12000):
    for attempt in range(max_tries):
        rects = split_tiling(rng, size, size, pieces)
        if len(rects) != pieces:
            continue
        # Avoid too many trivial single-cell cuts; keep large pieces readable.
        tiny = sum(1 for r0, c0, rw, rh in rects if rw * rh == 1)
        if tiny > max(1, pieces // 5):
            continue
        clues = []
        sol = []
        ok = True
        for r0, c0, rw, rh in rects:
            # Favour interior cells for clues when available; random otherwise.
            cells = [(r, c) for r in range(r0, r0 + rh) for c in range(c0, c0 + rw)]
            r, c = rng.choice(cells)
            clues.append((r, c, rw * rh))
            sol.append((r0, c0, rw, rh))
        if len({(r, c) for r, c, _ in clues}) != pieces:
            continue
        key = (size, tuple(sorted(clues)))
        if key in forbidden:
            continue
        # Try a few clue placements inside the same tiling before discarding it.
        for _ in range(5):
            sols = solve_count(size, clues, 2)
            if len(sols) == 1:
                good = sols[0]
                if sorted(good) == sorted(sol):
                    return {"size": size,
                            "clues": sorted([[r, c, n] for r, c, n in clues]),
                            "solution": sorted([[r0, c0, rw, rh] for r0, c0, rw, rh in sol]),
                            "par": pieces}
            # Re-place clues within the same solution rectangles.
            clues = []
            for r0, c0, rw, rh in rects:
                r = rng.randrange(r0, r0 + rh)
                c = rng.randrange(c0, c0 + rw)
                clues.append((r, c, rw * rh))
            key = (size, tuple(sorted(clues)))
            if key in forbidden:
                continue
    raise RuntimeError("no unique candidate for size=%d pieces=%d" % (size, pieces))


def main():
    rng = random.Random(SEED)
    chapter_defs = [
        ("THE COOLING DECK", "Four by four. One stamp per panel.", "first",
         [(4, 5)] * 4 + [(4, 6)] * 11),
        ("THE INK ROOM", "Five by five. Count the squares.", "pair",
         [(5, 6)] * 4 + [(5, 7)] * 6 + [(5, 8)] * 5),
        ("THE CUTTER'S ROW", "Read each stamp before cutting.", "line",
         [(5, 8)] * 3 + [(6, 8)] * 6 + [(6, 9)] * 6),
        ("THE PRESS HALL", "Six by six. Edges narrow the sheet.", "edge",
         [(6, 9)] * 5 + [(6, 10)] * 6 + [(6, 11)] * 4),
        ("THE DRYING LOFT", "A longer sheet. Fewer easy corners.", "ridge",
         [(6, 11)] * 8 + [(7, 11)] * 4 + [(7, 12)] * 3),
        ("THE PAPER MILL", "Every panel once. Every stamp counted.", "crown",
         [(7, 12)] * 8 + [(7, 13)] * 4 + [(7, 14)] * 3),
    ]
    lens_defs = [
        ("first", "THE FIRST STAMP", "FIRST", "MILL NOTE 01",
         "Every stamp names the area of one panel.",
         "A panel is a rectangle of whole squares. Multiply its width by its height to get its area, and match that number to the single stamp inside it."),
        ("pair", "THE SINGLE STAMP", "PAIR", "MILL NOTE 02",
         "One stamp per panel, one panel per stamp.",
         "A cut panel may contain exactly one stamped number, and every stamped number belongs to exactly one panel. A rectangle swallowing two stamps is never a legal cut."),
        ("line", "THE FULL SHEET", "LINE", "MILL NOTE 03",
         "Every square of paper is used exactly once.",
         "There are no offcuts. The finished sheet is tiled edge to edge by the chosen rectangles. If even one square is left uncovered, the sheet is not finished."),
        ("edge", "THE EDGE FIRST", "EDGE", "MILL NOTE 04",
         "Begin where the paper's edge limits a panel.",
         "A stamp near a corner has only a few rectangles that fit around it. Start there. When a cut is placed, the remaining free cells show which other panels can still exist."),
        ("ridge", "THE LARGER SHEET", "RIDGE", "MILL NOTE 05",
         "A big number is a large panel, not a large guess.",
         "On the wider sheet, list the shape options for a large stamp: one wide strip, a square block, or a tall strip. Taps that would overlap a placed panel are refused, so you can test a shape safely."),
        ("return", "THE SPARE CORNER", "RETURN", "MILL NOTE 06",
         "If a free region fits only one stamp, cut it now.",
         "Look at isolated pockets of uncovered paper between placed panels. A pocket whose cells can only belong to one nearby stamp resolves itself. Place that panel and the surrounding cuts fall into line."),
        ("evening", "THE EVENING PRESS", "EVENING", "MILL NOTE 07",
         "Undo is free. A wrong cut is not a failure.",
         "If a valid rectangle leaves a region that no remaining stamp can fill, tap UNDO and lift it. A cut counts as a turn only when it is a legal rectangle; refused taps never cost you anything."),
        ("crown", "THE PAPER MILL", "CROWN", "MILL NOTE 08",
         "One stamp, one panel, one whole sheet.",
         "The final sheets combine all three rules: exact area, exactly one stamp, and no gaps or overlaps. Every sheet in this book has exactly one complete partition."),
    ]
    chapters = [{"id": i, "name": a, "subtitle": b, "lens": c, "count": 15}
                for i, (a, b, c, _) in enumerate(chapter_defs)]
    levels = []
    seen = set()
    for ci, (name, subtitle, lens, specs) in enumerate(chapter_defs):
        for slot, (n, k) in enumerate(specs, 1):
            pz = make_puzzle(rng, n, k, forbidden=seen)
            key = (pz["size"], tuple(map(tuple, pz["clues"])))
            seen.add(key)
            note_lens = lens
            if ci == 0 and slot == 7:
                note_lens = "return"
            elif ci == 0 and slot == 14:
                note_lens = "evening"
            lv = {"id": len(levels), "chapter": ci, "slot": slot, "lens": note_lens,
                  "size": pz["size"], "clues": pz["clues"], "solution": pz["solution"],
                  "par": pz["par"], "budget": pz["par"] + 8}
            levels.append(lv)
            print("sheet %02d ch%d slot%02d %dx%d cuts=%d" % (lv["id"] + 1, ci + 1, slot, n, n, k), flush=True)
    daily = []
    d0 = date(2024, 1, 1)
    for k in range(366):
        d = d0 + timedelta(days=k)
        key = d.strftime("%m-%d")
        size, pieces = [(4, 6), (5, 7), (6, 9)][k % 3]
        pz = make_puzzle(rng, size, pieces, forbidden=seen)
        keyt = (pz["size"], tuple(map(tuple, pz["clues"])))
        seen.add(keyt)
        daily.append({"key": key, "date": "2026-" + key, "size": pz["size"],
                      "clues": pz["clues"], "solution": pz["solution"],
                      "par": pz["par"], "budget": pz["par"] + 8})
        if (k + 1) % 50 == 0:
            print("daily", k + 1, flush=True)
    data = {
        "meta": {"title": "Compile Errors: The Paper Mill", "seed": SEED,
                 "campaign": len(levels), "daily": len(daily),
                 "uniqueness": "exact-cover partition search capped at two solutions"},
        "lenses": [{"id": a, "name": b, "tag": c, "lab": d, "note": e, "body": f}
                   for a, b, c, d, e, f in lens_defs],
        "chapters": chapters,
        "levels": levels,
        "daily": daily,
    }
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(data, fh, separators=(",", ":"), ensure_ascii=True)
    print("WROTE", OUT, len(levels), "campaign", len(daily), "daily")


if __name__ == "__main__":
    main()