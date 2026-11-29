"""Gráfico destacado: un tanque del juego en grande delante de la partida del caza al atardecer,
con una explosión a la derecha y el rótulo a la izquierda. Uso: heroe.py TANQUE.png SALIDA.png [escala] [cx]"""
import sys, cv2, numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops, ImageEnhance

SHOTS = "/home/claude/tank-ahead/shots_out/"
FONTS = "/home/claude/work/fonts/"
W, H = 2048, 1000
tank_path, out = sys.argv[1:3]
scale = float(sys.argv[3]) if len(sys.argv) > 3 else 0.64
cx = int(sys.argv[4]) if len(sys.argv) > 4 else 1130
ground = int(sys.argv[5]) if len(sys.argv) > 5 else 965

base = Image.open(SHOTS + "promo_2_caza_a.png").convert("RGB")
px = np.asarray(base)[:, :, ::-1].copy(); mk = np.zeros(px.shape[:2], np.uint8)
cv2.circle(mk, (551, 176), 40, 255, -1); px = cv2.inpaint(px, mk, 12, cv2.INPAINT_TELEA)
base = Image.fromarray(px[:, :, ::-1])

# Columna de humo detrás de la explosión, que se dobla hacia la izquierda con el viento.
smoke = Image.new("L", (W, H), 0); sd = ImageDraw.Draw(smoke)
srng = np.random.default_rng(7)
for i in range(70):
    t = i / 69.0
    x = 1810 - t * 260 + srng.uniform(-40, 40); y = 450 - t * 420
    r = 50 + t * 110 + srng.uniform(-15, 15)
    sd.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), fill=int(235 * (1.0 - t * 0.45)))
base = Image.composite(Image.new("RGB", (W, H), (34, 22, 22)), base, smoke.filter(ImageFilter.GaussianBlur(30)))
# Lo que arde en el suelo: una franja oscura de restos en el horizonte bajo la bola de fuego.
wreck = Image.new("L", (W, H), 0)
ImageDraw.Draw(wreck).ellipse((1650, 455, 1990, 505), fill=210)
base = Image.composite(Image.new("RGB", (W, H), (30, 16, 10)), base, wreck.filter(ImageFilter.GaussianBlur(10)))
# Explosión (de la toma del asalto), solo su luz, a la derecha.
boom = Image.open(SHOTS + "promo_1_asalto_d.png").convert("RGB").crop((940, 330, 1300, 560)).resize((560, 358), Image.LANCZOS)
bmask = boom.convert("L").point(lambda v: max(0, min(255, (v - 190) * 5))).filter(ImageFilter.GaussianBlur(6))
layer = Image.new("RGB", (W, H)); layer.paste(boom, (1540, 250))
lm = Image.new("L", (W, H), 0); lm.paste(bmask, (1540, 250))
base = Image.composite(ImageChops.screen(base, layer), base, lm)
# Resplandor de la explosión sobre el suelo y el aire.
glow = Image.new("L", (W, H), 0); ImageDraw.Draw(glow).ellipse((1460, 230, 2110, 600), fill=110)
base = Image.composite(ImageChops.screen(base, Image.new("RGB", (W, H), (255, 150, 60))), base, glow.filter(ImageFilter.GaussianBlur(90)))

# El carro.
tank = Image.open(tank_path).convert("RGBA")
tank = tank.crop(tank.getbbox())
tw, th = int(tank.width * scale), int(tank.height * scale)
tank = tank.resize((tw, th), Image.LANCZOS)
# Un velo cálido para que respire el mismo aire que el fondo.
rgb = tank.convert("RGB")
rgb = Image.blend(rgb, Image.new("RGB", rgb.size, (196, 120, 84)), 0.10)
rgb = ImageEnhance.Contrast(rgb).enhance(1.08)
tank = Image.merge("RGBA", (*rgb.split(), tank.split()[3]))
x0, y0 = cx - tw // 2, ground - th
# Sombra en el suelo.
sh = Image.new("L", (W, H), 0)
ImageDraw.Draw(sh).ellipse((x0 + tw * 0.02, ground - th * 0.10, x0 + tw * 1.0, ground + th * 0.07), fill=200)
base = Image.composite(Image.new("RGB", (W, H), (22, 12, 8)), base, sh.filter(ImageFilter.GaussianBlur(28)))
base = base.convert("RGBA"); base.alpha_composite(tank, (x0, y0)); base = base.convert("RGB")
# Polvo levantado por las cadenas, delante del carro (abajo).
dust = Image.new("L", (W, H), 0)
rng = np.random.default_rng(3)
dd = ImageDraw.Draw(dust)
for i in range(60):
    x = x0 + rng.uniform(0.0, 1.0) * tw; y = ground - rng.uniform(-0.02, 0.12) * th
    r = rng.uniform(30, 90)
    dd.ellipse((x - r * 1.6, y - r, x + r * 1.6, y + r), fill=int(rng.uniform(25, 60)))
base = Image.composite(Image.new("RGB", (W, H), (176, 124, 84)), base, dust.filter(ImageFilter.GaussianBlur(30)))

# Rótulo.
title = ImageFont.truetype(FONTS + "Oswald[wght].ttf", 122); title.set_variation_by_axes([700])
dates = ImageFont.truetype(FONTS + "SpecialElite-Regular.ttf", 64)
LEFT, TOP = 150, 70; lines = ["A TANK", "STORY"]
d = ImageDraw.Draw(base)
lh = title.getbbox("A")[3] + 6; width = max(d.textlength(l, font=title) for l in lines)
shade = Image.new("L", (W, H), 0)
ImageDraw.Draw(shade).rounded_rectangle((LEFT - 90, TOP - 40, LEFT + width + 50, TOP + lh * 2 + 170), 80, fill=140)
base = Image.composite(Image.new("RGB", (W, H), (20, 12, 10)), base, shade.filter(ImageFilter.GaussianBlur(55)))
g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
for i, l in enumerate(lines):
    ImageDraw.Draw(g).text((LEFT + 5, TOP + i * lh + 7), l, font=title, fill=(0, 0, 0, 210))
g = g.filter(ImageFilter.GaussianBlur(6)); base.paste(g, (0, 0), g)
d = ImageDraw.Draw(base)
for i, l in enumerate(lines):
    d.text((LEFT, TOP + i * lh), l, font=title, fill=(244, 236, 214))
b = TOP + lh * 2
d.rectangle((LEFT + 4, b + 14, LEFT + 230, b + 26), fill=(240, 196, 64))
d.text((LEFT + 4, b + 46), "1941 — 1945", font=dates, fill=(240, 196, 64))
# Viñeta suave.
v = Image.new("L", (W, H), 0); ImageDraw.Draw(v).rectangle((0, 0, W, H), fill=90)
ImageDraw.Draw(v).ellipse((-200, -250, W + 200, H + 250), fill=0)
base = Image.composite(Image.new("RGB", (W, H), (15, 8, 6)), base, v.filter(ImageFilter.GaussianBlur(120)))
base.resize((1024, 500), Image.LANCZOS).save(out)
print(out, "carro", x0, y0, tw, th)
