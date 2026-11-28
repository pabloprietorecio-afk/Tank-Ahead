"""Gráfico destacado de Google Play (1024x500) a partir de una toma de 2048x1000 sin interfaz.

Uso: python3 feature.py toma.png salida.png CARPETA_FUENTES
Rótulo «A TANK STORY» en dos líneas (Oswald Bold, crema) con «1941 — 1945» (Special Elite, amarillo) y la raya
amarilla de la pantalla de carga, a la izquierda y lejos de los bordes (zonas de recorte).
Solo lleva la marca y unas fechas: vale para todos los idiomas.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

CREAM = (244, 236, 214)
ACCENT = (240, 196, 64)
LEFT = 150
TOP = 70
SIZE = int(os.environ.get("FEATURE_SIZE", "122"))
LINES = ["A TANK", "STORY"]
GAP = 6

shot, out, fonts = sys.argv[1:4]
base = Image.open(shot).convert("RGB")
assert base.size == (2048, 1000), base.size
# FEATURE_ERASE="x,y,r": borra del cielo un círculo (la luna, que choca con el rótulo).
if os.environ.get("FEATURE_ERASE"):
    import cv2
    import numpy as np
    x, y, r = (int(v) for v in os.environ["FEATURE_ERASE"].split(","))
    pixels = np.asarray(base)[:, :, ::-1].copy()
    mask = np.zeros(pixels.shape[:2], np.uint8)
    cv2.circle(mask, (x, y), r, 255, -1)
    pixels = cv2.inpaint(pixels, mask, 12, cv2.INPAINT_TELEA)
    soft = Image.fromarray(pixels[:, :, ::-1]).filter(ImageFilter.GaussianBlur(4))
    blend = Image.new("L", base.size, 0)
    ImageDraw.Draw(blend).ellipse((x - r - 6, y - r - 6, x + r + 6, y + r + 6), fill=255)
    base = Image.composite(soft, Image.fromarray(pixels[:, :, ::-1]), blend.filter(ImageFilter.GaussianBlur(3)))
title = ImageFont.truetype(os.path.join(fonts, "Oswald[wght].ttf"), SIZE)
title.set_variation_by_axes([700])
dates = ImageFont.truetype(os.path.join(fonts, "SpecialElite-Regular.ttf"), 64)
draw = ImageDraw.Draw(base)
width = max(draw.textlength(line, font=title) for line in LINES)
line_h = title.getbbox("A")[3] + GAP
# Sombra suave detrás del rótulo para que se lea sobre el cielo (sin llegar al centro).
shade = Image.new("L", base.size, 0)
ImageDraw.Draw(shade).rounded_rectangle((LEFT - 90, TOP - 40, LEFT + width + 60, TOP + line_h * 2 + 170), 80, fill=140)
shade = shade.filter(ImageFilter.GaussianBlur(55))
base = Image.composite(Image.new("RGB", base.size, (20, 12, 10)), base, shade)
glow = Image.new("RGBA", base.size, (0, 0, 0, 0))
for i, line in enumerate(LINES):
    ImageDraw.Draw(glow).text((LEFT + 5, TOP + i * line_h + 7), line, font=title, fill=(0, 0, 0, 210))
glow = glow.filter(ImageFilter.GaussianBlur(6))
base.paste(glow, (0, 0), glow)
draw = ImageDraw.Draw(base)
for i, line in enumerate(LINES):
    draw.text((LEFT, TOP + i * line_h), line, font=title, fill=CREAM)
bottom = TOP + line_h * 2
draw.rectangle((LEFT + 4, bottom + 14, LEFT + 230, bottom + 26), fill=ACCENT)
draw.text((LEFT + 4, bottom + 46), "1941 — 1945", font=dates, fill=ACCENT)
print("rótulo hasta x =", LEFT + width, "de 2048; abajo hasta y =", bottom + 46 + 64)
base.resize((1024, 500), Image.LANCZOS).save(out)
print(out)
