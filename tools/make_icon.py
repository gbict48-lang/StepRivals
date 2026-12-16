"""Generates the 1024x1024 StepRivals app icon (no alpha, as App Store requires).

Volt style: midnight navy, a glowing blue->lime progress ring (almost closed: "one more walk"),
a lightning bolt and the name in Space Grotesk Bold so it reads on the home screen.

usage: python tools/make_icon.py <out.png> [fonts_dir]
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
out = sys.argv[1]
fonts = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "StepRivals", "Resources", "Fonts")
BOLD = os.path.join(fonts, "SpaceGrotesk-Bold.ttf")

BG_TOP, BG_BOT = (22, 30, 58), (8, 11, 22)
BLUE, VOLT, VIOLET, WHITE, TRACK = (56, 182, 255), (200, 255, 46), (157, 123, 255), (255, 255, 255), (36, 46, 80)

img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
for y in range(S):
    t = y / (S - 1)
    d.line([(0, y), (S, y)], fill=tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3)))
img = img.convert("RGBA")


def glow(box, color, alpha, blur):
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse(box, fill=color + (alpha,))
    img.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur)))


glow((-250, -250, 520, 520), BLUE, 120, 160)
glow((520, 520, 1280, 1280), VOLT, 70, 170)
glow((600, -200, 1200, 400), VIOLET, 70, 160)

CX, CY, R, W = S / 2, S / 2, 380, 92
box = (CX - R, CY - R, CX + R, CY + R)
# Track
ImageDraw.Draw(img).ellipse(box, outline=TRACK + (255,), width=W)

# Gradient arc 0..315 degrees, drawn as many small segments (start at 12 o'clock).
SWEEP = 315
arc = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ad = ImageDraw.Draw(arc)
steps = 360
for i in range(steps):
    a0 = -90 + SWEEP * i / steps
    a1 = -90 + SWEEP * (i + 1.6) / steps
    t = min(1, i / (steps * 0.7))
    col = tuple(int(BLUE[k] + (VOLT[k] - BLUE[k]) * t) for k in range(3))
    ad.arc(box, a0, a1, fill=col + (255,), width=W)
# Round caps
for ang, col in ((-90, BLUE), (-90 + SWEEP, VOLT)):
    rad = math.radians(ang)
    x, y = CX + (R - W / 2) * math.cos(rad), CY + (R - W / 2) * math.sin(rad)
    ad.ellipse((x - W / 2, y - W / 2, x + W / 2, y + W / 2), fill=col + (255,))
glow_layer = arc.filter(ImageFilter.GaussianBlur(28))
img.alpha_composite(glow_layer)
img.alpha_composite(arc)

# Lightning bolt
bolt = [(0.10, -1.0), (-0.55, 0.12), (-0.05, 0.12), (-0.18, 1.0), (0.55, -0.20), (0.05, -0.20), (0.22, -1.0)]
sc, bx, by = 118, CX, CY - 132
pts = [(bx + x * sc * 0.9, by + y * sc) for x, y in bolt]
bl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(bl).polygon(pts, fill=VOLT + (255,))
img.alpha_composite(bl.filter(ImageFilter.GaussianBlur(18)))
img.alpha_composite(bl)


def text(s, size, cy, color):
    f = ImageFont.truetype(BOLD, size)
    probe = ImageDraw.Draw(img).textbbox((0, 0), s, font=f)
    while probe[2] - probe[0] > 560:
        size -= 4
        f = ImageFont.truetype(BOLD, size)
        probe = ImageDraw.Draw(img).textbbox((0, 0), s, font=f)
    tw, th = probe[2] - probe[0], probe[3] - probe[1]
    x, y = (S - tw) / 2 - probe[0], cy - th / 2 - probe[1]
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((x, y + 8), s, font=f, fill=(0, 0, 0, 140))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    ImageDraw.Draw(img).text((x, y), s, font=f, fill=color + (255,))


text("STEP", 150, CY + 62, WHITE)
text("RIVALS", 150, CY + 196, VOLT)

img.convert("RGB").save(out, "PNG")
print("saved", out)
