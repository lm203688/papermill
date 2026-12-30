#!/usr/bin/env python3
"""Build docs/contact_sheet.png from the 14 captures at 360x640."""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_DIR = os.path.join(ROOT, "assets", "fonts")
F_BOLD = os.path.join(FONT_DIR, "Lato-Bold.ttf")
F_REG = os.path.join(FONT_DIR, "Lato-Regular.ttf")

BG = (27, 17, 11)
TEXT = (245, 234, 213)
GOLD = (232, 176, 96)
MUTED = (196, 173, 150)

SHOTS = [
    ("01_title.png", "01 / TITLE"),
    ("02_sheet_01_fresh.png", "02 / SHEET 01 FRESH"),
    ("03_sheet_05_mid.png", "03 / SHEET 05 MIDWAY"),
    ("04_sheet_05_solved.png", "04 / CLEAN CUT"),
    ("05_sheet_16_gallery2.png", "05 / GALLERY II: SHEET 16"),
    ("06_sheet_46_gallery4.png", "06 / GALLERY IV: SHEET 46"),
    ("07_sheet_90_final.png", "07 / FINAL SHEET 90"),
    ("08_ledger_gallery3.png", "08 / THE SHEET LEDGER"),
    ("09_notes_p1.png", "09 / MILL NOTES I"),
    ("10_notes_p2.png", "10 / MILL NOTES II"),
    ("11_note_sheet.png", "11 / MILL NOTE FILE"),
    ("12_manual.png", "12 / HOW TO PLAY"),
    ("13_daily.png", "13 / DAILY SHEET 30 DEC"),
    ("14_settings.png", "14 / SETTINGS"),
]

COLS = 4
CELL_W, CELL_H = 360, 640
PAD = 26
CAP_H = 54


def main():
    rows = (len(SHOTS) + COLS - 1) // COLS
    head_h = 118
    W = PAD + COLS * (CELL_W + PAD)
    H = head_h + rows * (CELL_H + CAP_H + PAD) + PAD
    sheet = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(sheet)
    fb = ImageFont.truetype(F_BOLD, 34)
    fr = ImageFont.truetype(F_REG, 20)
    title = "COMPILE ERRORS: THE PAPER MILL  /  CAPTURE SHEET"
    tw = d.textlength(title, font=fb)
    d.text(((W - tw) / 2, 32), title, font=fb, fill=TEXT)
    sub = "14 captures at 360x640  /  Godot 4.8  /  90 sheets + 366 daily sheets  /  English only"
    sw = d.textlength(sub, font=fr)
    d.text(((W - sw) / 2, 78), sub, font=fr, fill=GOLD)
    for i, (name, cap) in enumerate(SHOTS):
        r, c = divmod(i, COLS)
        x = PAD + c * (CELL_W + PAD)
        y = head_h + r * (CELL_H + CAP_H + PAD)
        im = Image.open(os.path.join(ROOT, "shots", name)).convert("RGB")
        sheet.paste(im, (x, y))
        d.rectangle([x - 1, y - 1, x + CELL_W, y + CELL_H], outline=(130, 96, 67))
        cw = d.textlength(cap, font=fr)
        d.text((x + (CELL_W - cw) / 2, y + CELL_H + 14), cap, font=fr, fill=MUTED)
    out = os.path.join(ROOT, "docs", "contact_sheet.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sheet.save(out)
    print("wrote", out, sheet.size)


if __name__ == "__main__":
    main()