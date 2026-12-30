#!/usr/bin/env python3
"""Draw the 1024x1024 opaque app icon for Compile Errors: The Paper Mill."""
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "icon.png"
WEB_OUT = ROOT / "web" / "icon.png"
FONTS = ROOT / "assets" / "fonts"

S = 2
W = H = 1024 * S


def sc(*vals):
    return [v * S for v in vals]


def rot(ctr, x, y, ang):
    return ((ctr[0] + x * math.cos(ang) - y * math.sin(ang)) * S,
            (ctr[1] + x * math.sin(ang) + y * math.cos(ang)) * S)


BG_TOP = (25, 15, 10)
BG_BOT = (67, 42, 26)
img = Image.new("RGB", (W, H), BG_TOP)
d = ImageDraw.Draw(img)
for y in range(H):
    t = y / (H - 1)
    d.line([(0, y), (W, y)], fill=(
        int(BG_TOP[0] + (BG_BOT[0] - BG_TOP[0]) * t),
        int(BG_TOP[1] + (BG_BOT[1] - BG_TOP[1]) * t),
        int(BG_TOP[2] + (BG_BOT[2] - BG_TOP[2]) * t),
    ))
img = img.convert("RGBA")

# Warm radial halo and desk line texture.
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse(sc(-160, -220, 900, 720), fill=(255, 195, 105, 84))
gd.ellipse(sc(560, 520, 1320, 1210), fill=(190, 68, 45, 54))
gd.ellipse(sc(170, 540, 630, 1010), fill=(255, 224, 160, 30))
glow = glow.filter(ImageFilter.GaussianBlur(95 * S))
img = Image.alpha_composite(img, glow)
d = ImageDraw.Draw(img)
for x in range(0, W + 1, 108 * S):
    d.line([(x, 0), (x, H)], fill=(255, 205, 130, 14), width=2 * S)
for y in range(0, H + 1, 108 * S):
    d.line([(0, y), (W, y)], fill=(255, 205, 130, 12), width=2 * S)

# Soft dark medallion ring behind the sheet.
cx, cy = 512 * S, 444 * S
R = 372 * S
sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
sd = ImageDraw.Draw(sh)
sd.ellipse([cx - R - 20 * S, cy - R + 20 * S, cx + R + 20 * S, cy + R + 50 * S], fill=(0, 0, 0, 200))
sh = sh.filter(ImageFilter.GaussianBlur(34 * S))
img = Image.alpha_composite(img, sh)
d = ImageDraw.Draw(img)
d.ellipse([cx - R - 12 * S, cy - R - 12 * S, cx + R + 12 * S, cy + R + 12 * S], fill=(84, 55, 32, 255))
d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(187, 137, 80, 255))
d.ellipse([cx - R + 10 * S, cy - R + 10 * S, cx + R - 10 * S, cy + R - 10 * S], fill=(246, 207, 140, 255))
d.ellipse([cx - R + 20 * S, cy - R + 20 * S, cx + R - 20 * S, cy + R - 20 * S], fill=(167, 113, 62, 255))
d.ellipse([cx - R + 30 * S, cy - R + 30 * S, cx + R - 30 * S, cy + R - 30 * S], fill=(42, 27, 19, 255))
for k in range(36):
    ang = k * math.tau / 36.0
    r1, r2 = R - 4 * S, R + 9 * S
    col = (96, 63, 33, 255) if k % 6 else (255, 230, 174, 255)
    d.line([(cx + math.cos(ang) * r1, cy + math.sin(ang) * r1),
            (cx + math.cos(ang) * r2, cy + math.sin(ang) * r2)],
           fill=col, width=3 * S if k % 3 else 5 * S)

# Rotated cream paper sheet.
ang = math.radians(-7.0)
ctr = (512.0, 448.0)
sheet_w, sheet_h = 482.0, 570.0
half_w, half_h = sheet_w * 0.5, sheet_h * 0.5
corners = [
    rot(ctr, -half_w, -half_h, ang),
    rot(ctr, half_w * 0.84, -half_h, ang),
    rot(ctr, half_w, -half_h * 0.84, ang),
    rot(ctr, half_w, half_h, ang),
    rot(ctr, -half_w, half_h, ang),
]
shadow_pts = [(p[0] + 14 * S, p[1] + 20 * S) for p in corners]
shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(shadow).polygon(shadow_pts, fill=(0, 0, 0, 190))
shadow = shadow.filter(ImageFilter.GaussianBlur(16 * S))
img = Image.alpha_composite(img, shadow)
d = ImageDraw.Draw(img)
d.polygon(corners, fill=(244, 231, 203, 255))
# Folded corner.
fold = [
    rot(ctr, half_w * 0.84, -half_h, ang),
    rot(ctr, half_w * 0.84, -half_h * 0.84, ang),
    rot(ctr, half_w, -half_h * 0.84, ang),
]
d.polygon(fold, fill=(207, 184, 145, 255))
d.line([fold[0], fold[1], fold[2]], fill=(69, 79, 88, 255), width=3 * S)
# Paper fibres.
for k in range(1, 12):
    yy = -half_h + sheet_h * k / 12.0
    d.line([rot(ctr, -half_w + 8, yy, ang), rot(ctr, half_w - 8, yy, ang)], fill=(255, 249, 232, 74), width=2 * S)

# Grid region inside sheet.
gx0, gy0 = -half_w + 28.0, -half_h + 30.0
gw, gh = sheet_w - 56.0, sheet_h - 62.0
panels = [
    (0.00, 0.00, 0.50, 0.42, (104, 158, 158, 170), "6"),
    (0.50, 0.00, 0.50, 0.24, (214, 166, 92, 170), "3"),
    (0.50, 0.24, 0.24, 0.18, (192, 128, 112, 170), "2"),
    (0.74, 0.24, 0.26, 0.48, (137, 160, 119, 170), "4"),
    (0.00, 0.42, 0.32, 0.58, (160, 138, 175, 170), "4"),
    (0.32, 0.42, 0.42, 0.30, (204, 146, 88, 170), "2"),
    (0.32, 0.72, 0.68, 0.28, (125, 151, 177, 170), "2"),
]
for (px, py, pw, ph, col, num) in panels:
    pts = [
        rot(ctr, gx0 + gw * px + 4, gy0 + gh * py + 4, ang),
        rot(ctr, gx0 + gw * (px + pw) - 4, gy0 + gh * py + 4, ang),
        rot(ctr, gx0 + gw * (px + pw) - 4, gy0 + gh * (py + ph) - 4, ang),
        rot(ctr, gx0 + gw * px + 4, gy0 + gh * (py + ph) - 4, ang),
    ]
    d.polygon(pts, fill=col)
    d.line(pts + [pts[0]], fill=(38, 49, 60, 235), width=5 * S, joint="curve")
    ctr_p = rot(ctr, gx0 + gw * (px + pw * 0.5), gy0 + gh * (py + ph * 0.5), ang)
    rr = 36 * S
    d.ellipse([ctr_p[0] - rr, ctr_p[1] - rr, ctr_p[0] + rr, ctr_p[1] + rr], outline=(156, 52, 39, 235), width=4 * S)
    d.ellipse([ctr_p[0] - rr * 0.80, ctr_p[1] - rr * 0.80, ctr_p[0] + rr * 0.80, ctr_p[1] + rr * 0.80], outline=(156, 52, 39, 120), width=2 * S)
    ft = ImageFont.truetype(str(FONTS / "Lato-Black.ttf"), int(42 * S))
    d.text((ctr_p[0], ctr_p[1] - 2 * S), num, font=ft, fill=(138, 45, 34, 245), anchor="mm")
# Outer paper edge.
d.line(corners + [corners[0]], fill=(58, 48, 44, 255), width=4 * S, joint="curve")

# Wax seal lower right with a tiny four-point spark.
seal = rot(ctr, half_w * 0.66, half_h * 0.70, ang)
sr = 50 * S
d.ellipse([seal[0] - sr + 3 * S, seal[1] - sr + 5 * S, seal[0] + sr + 3 * S, seal[1] + sr + 5 * S], fill=(0, 0, 0, 120))
d.ellipse([seal[0] - sr, seal[1] - sr, seal[0] + sr, seal[1] + sr], fill=(166, 60, 44, 255))
d.ellipse([seal[0] - sr + 10 * S, seal[1] - sr + 10 * S, seal[0] + sr - 10 * S, seal[1] + sr - 10 * S], outline=(247, 207, 136, 215), width=3 * S)
for k in range(4):
    a = k * math.pi / 2
    d.line([seal, (seal[0] + math.cos(a) * 20 * S, seal[1] + math.sin(a) * 20 * S)], fill=(255, 225, 163, 240), width=4 * S)
d.ellipse([seal[0] - 7 * S, seal[1] - 7 * S, seal[0] + 7 * S, seal[1] + 7 * S], fill=(255, 225, 163, 255))

# Floating gold corner studs.
for bx, by in [(124, 232), (900, 244), (136, 712), (892, 684)]:
    px, py = bx * S, by * S
    d.ellipse([px - 15 * S, py - 15 * S, px + 15 * S, py + 15 * S], fill=(32, 21, 14, 255), outline=(235, 178, 94, 255), width=4 * S)
    d.ellipse([px - 5 * S, py - 5 * S, px + 5 * S, py + 5 * S], fill=(255, 225, 160, 255))

# Titles.
font_kick = ImageFont.truetype(str(FONTS / "ShareTechMono-Regular.ttf"), 33 * S)
font_title = ImageFont.truetype(str(FONTS / "Lato-Black.ttf"), 88 * S)
font_sub = ImageFont.truetype(str(FONTS / "ShareTechMono-Regular.ttf"), 27 * S)
d.text((W // 2, 68 * S), "COMPILE ERRORS  /  VOLUME II", font=font_kick, fill=(239, 205, 152, 255), anchor="mm")
d.text((W // 2, 852 * S), "THE PAPER MILL", font=font_title, fill=(247, 203, 124, 255), anchor="mm")
d.rectangle([W // 2 - 236 * S, 921 * S, W // 2 + 236 * S, 929 * S], fill=(196, 138, 78, 255))
d.text((W // 2, 965 * S), "ONE STAMP PER PANEL", font=font_sub, fill=(209, 183, 151, 255), anchor="mm")

out = img.convert("RGB").resize((1024, 1024), Image.LANCZOS)
out.save(OUT, "PNG")
out.resize((512, 512), Image.LANCZOS).save(WEB_OUT, "PNG")
print("wrote", OUT, out.size, out.mode, "and", WEB_OUT)