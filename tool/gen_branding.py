"""Generează imaginile de branding SeVinde în assets/branding/.

Rulare: python3 tool/gen_branding.py <cale Geist-Bold.ttf>
(Geist Bold static; se poate obține din fontul variabil Geist cu fontTools
`instantiateVariableFont(f, {'wght': 700})`.)
Necesită Pillow.
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

GREEN = (0x0B, 0x7A, 0x55, 255)
WHITE = (255, 255, 255, 255)
OUT = Path(__file__).resolve().parent.parent / "assets" / "branding"
FONT = sys.argv[1] if len(sys.argv) > 1 else "Geist-Bold.ttf"
SS = 4  # supersampling


def draw_s(img, cx, cy, glyph_h, color=WHITE):
    """Desenează „s” cu înălțimea glifului = glyph_h, centrat optic în (cx, cy)."""
    d = ImageDraw.Draw(img)
    # dimensiunea fontului din raportul înălțime glif / font size
    probe = ImageFont.truetype(FONT, 1000)
    l, t, r, b = probe.getbbox("s")
    size = int(1000 * glyph_h / (b - t))
    font = ImageFont.truetype(FONT, size)
    l, t, r, b = font.getbbox("s")
    d.text((cx - (l + r) / 2, cy - (t + b) / 2), "s", font=font, fill=color)


def canvas(n, bg=(0, 0, 0, 0)):
    return Image.new("RGBA", (n * SS, n * SS), bg)


def save(img, n, name, rgb=False):
    img = img.resize((n, n), Image.LANCZOS)
    if rgb:
        img = img.convert("RGB")
    img.save(OUT / name)
    print("wrote", OUT / name)


def rounded_square(img, n, color=GREEN, radius_ratio=9 / 28):
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, n * SS - 1, n * SS - 1), radius=int(n * SS * radius_ratio), fill=color)


# Proporția din logo-ul din aplicație: font 16/28 din latura pătratului.
# „s” Geist Bold are înălțimea glifului ≈ 0.55 × font size → ≈ 0.31 din latură.
# Pentru iconiță mărim ușor (lizibil la 29–40 px): glif ≈ 0.42 din latură
# (≈ 0.75 × latura font size, adică litera „ocupă” ~60 % din înălțime ca bloc tipografic).
GLYPH = 0.42

OUT.mkdir(parents=True, exist_ok=True)

# 1) icon.png – 1024, pătrat plin (iOS/Android aplică singure masca rotunjită), fără alfa.
n = 1024
img = canvas(n, GREEN)
draw_s(img, n * SS / 2, n * SS / 2, n * SS * GLYPH)
save(img, n, "icon.png", rgb=True)

# 2) icon_rounded.png – varianta cu colțuri rotunjite (web, materiale de prezentare).
img = canvas(n)
rounded_square(img, n, radius_ratio=0.225)
draw_s(img, n * SS / 2, n * SS / 2, n * SS * GLYPH)
save(img, n, "icon_rounded.png")

# 3) icon_foreground.png – adaptive Android (108 dp; zona vizibilă 72 dp = 2/3).
img = canvas(n)
draw_s(img, n * SS / 2, n * SS / 2, n * SS * GLYPH * 72 / 108)
save(img, n, "icon_foreground.png")

# 4) splash.png – „s” alb pe transparent (fundal verde din config).
n = 768
img = canvas(n)
draw_s(img, n * SS / 2, n * SS / 2, n * SS * 0.36)
save(img, n, "splash.png")

# 5) splash_dark.png – în tema întunecată: logo-ul complet (pătrat verde + „s”).
img = canvas(n)
pad = int(n * SS * 0.18)
inner = Image.new("RGBA", (n * SS - 2 * pad, n * SS - 2 * pad), (0, 0, 0, 0))
m = inner.size[0]
ImageDraw.Draw(inner).rounded_rectangle((0, 0, m - 1, m - 1), radius=int(m * 9 / 28), fill=GREEN)
draw_s(inner, m / 2, m / 2, m * 0.36)
img.alpha_composite(inner, (pad, pad))
save(img, n, "splash_dark.png")

# 6) Android 12+: 1152×1152, conținutul în cercul central de 768 px.
n = 1152
img = canvas(n)
draw_s(img, n * SS / 2, n * SS / 2, n * SS * 0.4 * 768 / 1152)
save(img, n, "splash_android12.png")

img = canvas(n)
m = int(n * SS * 0.42)
inner = Image.new("RGBA", (m, m), (0, 0, 0, 0))
ImageDraw.Draw(inner).rounded_rectangle((0, 0, m - 1, m - 1), radius=int(m * 9 / 28), fill=GREEN)
draw_s(inner, m / 2, m / 2, m * 0.36)
img.alpha_composite(inner, ((n * SS - m) // 2, (n * SS - m) // 2))
save(img, n, "splash_android12_dark.png")
