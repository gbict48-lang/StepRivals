"""Renders the 16 Game Center achievement images (512x512, RGB) for App Store Connect.
usage: python tools/make_badges.py <out_dir> [emoji_font]   (default emoji font: Windows Segoe UI Emoji)"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

BADGES = [  # id, emoji, colour (same order/colours as BadgeDef.all)
    ("first_goal", "🏁", (200, 255, 46)), ("steps_10k", "👟", (56, 182, 255)), ("steps_20k", "🔥", (255, 159, 28)),
    ("steps_30k", "⚡", (255, 92, 108)), ("streak_3", "🌱", (200, 255, 46)), ("streak_7", "📅", (56, 182, 255)),
    ("streak_30", "💪", (157, 123, 255)), ("streak_100", "👑", (255, 210, 63)), ("total_100k", "🚶", (56, 182, 255)),
    ("total_1m", "⭐", (255, 210, 63)), ("early_bird", "🌅", (255, 159, 28)), ("night_owl", "🦉", (157, 123, 255)),
    ("weekend_warrior", "🏃", (255, 92, 108)), ("journey_done", "\U0001F5FA", (200, 255, 46)), ("rival_win", "🏆", (255, 210, 63)),
    ("chest_gold", "🎁", (255, 210, 63)),
]
out = sys.argv[1]
emoji_font = sys.argv[2] if len(sys.argv) > 2 else "C:/Windows/Fonts/seguiemj.ttf"
os.makedirs(out, exist_ok=True)
S = 512
for bid, emoji, col in BADGES:
    img = Image.new("RGBA", (S, S), (10, 14, 26, 255))
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse((40, 40, S - 40, S - 40), fill=col + (110,))
    img.alpha_composite(g.filter(ImageFilter.GaussianBlur(40)))
    d = ImageDraw.Draw(img)
    d.ellipse((56, 56, S - 56, S - 56), fill=(27, 36, 64, 255), outline=col + (255,), width=22)
    f = ImageFont.truetype(emoji_font, 109)  # Segoe emoji renders at fixed sizes; scale after
    layer = Image.new("RGBA", (200, 200), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((100, 100), emoji, font=f, anchor="mm", embedded_color=True)
    layer = layer.resize((340, 340), Image.LANCZOS)
    img.alpha_composite(layer, ((S - 340) // 2, (S - 340) // 2))
    img.convert("RGB").save(os.path.join(out, f"steprivals.ach.{bid}.png"))
print("saved", len(BADGES), "badges to", out)
