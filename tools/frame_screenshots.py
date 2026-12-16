"""Turns raw simulator screenshots into App Store marketing images.

usage: python tools/frame_screenshots.py <raw_dir> <out_dir> <fonts_dir>
raw_dir contains <lang>/<n>.png (n = 1..6); output goes to <out_dir>/<size>/<lang>/<n>.png
for every iPhone size App Store Connect accepts (6.9", 6.5", 6.3", 6.1").
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1320, 2868
SIZES = {"6.9in": (1320, 2868), "6.5in": (1284, 2778), "6.3in": (1206, 2622), "6.1in": (1179, 2556)}
BG_TOP, BG_BOT = (22, 30, 58), (8, 11, 22)
VOLT, BLUE = (200, 255, 46), (56, 182, 255)
COLORS = [VOLT, (255, 210, 63), BLUE, (157, 123, 255), (255, 159, 28), VOLT]

CAPTIONS = {
    "en": [
        ("Walking,", "but make it a game"),
        ("Beat your friends", "every single day"),
        ("Walk Everest, Camino", "& Route 66"),
        ("See your progress", "grow"),
        ("Level up, earn badges", "keep your streak"),
        ("Unlock everything", "3 days free"),
    ],
    "nl": [
        ("Wandelen,", "maar dan als game"),
        ("Versla je vrienden", "elke dag opnieuw"),
        ("Loop de Everest, Camino", "en Route 66"),
        ("Zie je vooruitgang", "groeien"),
        ("Level up, verdien badges", "houd je streak"),
        ("Alles ontgrendelen", "3 dagen gratis"),
    ],
}


def gradient():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3)))
    return img.convert("RGBA")


def glow(img, box, color, alpha, blur):
    g = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse(box, fill=color + (alpha,))
    img.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))


def fit(draw, text, font_path, size, max_w):
    while True:
        f = ImageFont.truetype(font_path, size)
        bb = draw.textbbox((0, 0), text, font=f)
        if bb[2] - bb[0] <= max_w or size <= 40:
            return f, bb
        size -= 4


def strip_emoji(s):
    # Space Grotesk has no emoji glyphs; keep captions to plain text.
    return "".join(ch for ch in s if ord(ch) < 0x2000).strip()


def frame(raw, lines, accent, fonts):
    img = gradient()
    glow(img, (-300, -200, 900, 900), accent, 130, 220)
    glow(img, (600, 1700, 1700, 3100), BLUE, 90, 240)
    d = ImageDraw.Draw(img)
    black = os.path.join(fonts, "SpaceGrotesk-Bold.ttf")
    y = 150
    for i, line in enumerate(lines):
        text = strip_emoji(line)
        f, bb = fit(d, text, black, 104, W - 140)
        x = (W - (bb[2] - bb[0])) / 2 - bb[0]
        d.text((x, y - bb[1]), text, font=f, fill=(255, 255, 255) if i == 0 else accent)
        y += (bb[3] - bb[1]) + 34

    # Phone: screenshot with rounded corners, bezel and glow.
    shot = Image.open(raw).convert("RGBA")
    sw = 1060
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    radius = 110
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), radius=radius, fill=255)
    top = y + 70
    x = (W - sw) // 2
    bez = 22
    halo = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).rounded_rectangle((x - bez, top - bez, x + sw + bez, top + sh + bez), radius=radius + bez,
                                           fill=accent + (150,))
    img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(60)))
    ImageDraw.Draw(img).rounded_rectangle((x - bez, top - bez, x + sw + bez, top + sh + bez), radius=radius + bez,
                                          fill=(6, 8, 16, 255), outline=(255, 255, 255, 60), width=4)
    img.paste(shot, (x, top), mask)
    return img.convert("RGB")


def main():
    raw_dir, out_dir, fonts = sys.argv[1:4]
    for lang, caps in CAPTIONS.items():
        src = os.path.join(raw_dir, lang)
        if not os.path.isdir(src):
            continue
        for n, lines in enumerate(caps, start=1):
            raw = os.path.join(src, f"{n}.png")
            if not os.path.exists(raw):
                print("missing", raw)
                continue
            img = frame(raw, lines, COLORS[(n - 1) % len(COLORS)], fonts)
            for name, size in SIZES.items():
                os.makedirs(os.path.join(out_dir, name, lang), exist_ok=True)
                out = img if size == (W, H) else img.resize(size, Image.LANCZOS)
                out.save(os.path.join(out_dir, name, lang, f"{n}.png"))
            print("framed", lang, n)


if __name__ == "__main__":
    main()
