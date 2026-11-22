#!/usr/bin/env python3
"""Convierte las texturas CC0 de ambientCG (rama «assets-raw») en las del juego (assets/textures).

Uso: python3 tools/assets_fetch/make_textures.py CARPETA_ASSETS_RAW

- Suelo: no se usa el color de la foto, sino su DETALLE (la foto dividida por su propio color
  medio desenfocado). El shader del terreno lo multiplica por los colores de cada frente, así que
  cada frente conserva su paleta (y la nieve, la lluvia, la playa...) con grano fotográfico.
  Se guarda a la mitad (x0,5) para que quepa el rango 0..2 en 0..1.
- Normales: las de la foto (formato OpenGL, como Godot), reducidas.
- Corteza: color de la foto tal cual.
- Hojas: atlas 2x2 de ramilletes compuestos con la hoja Leaf001 (anverso y reverso), con alfa.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageFilter

RAW = sys.argv[1] if len(sys.argv) > 1 else "../assets-raw"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")
os.makedirs(OUT, exist_ok=True)


def raw(asset: str, kind: str) -> Image.Image:
    return Image.open(os.path.join(RAW, asset, f"{asset}_1K-JPG_{kind}.jpg"))


def seamless_blur(img: Image.Image, radius: float) -> Image.Image:
    """Desenfoque que respeta la repetición: se desenfoca un mosaico 3x3 y se toma el centro."""
    w, h = img.size
    tile = Image.new(img.mode, (w * 3, h * 3))
    for i in range(3):
        for j in range(3):
            tile.paste(img, (i * w, j * h))
    tile = tile.filter(ImageFilter.GaussianBlur(radius))
    return tile.crop((w, h, w * 2, h * 2))


def detail(asset: str, name: str, size: int, contrast: float = 1.0) -> None:
    color = raw(asset, "Color").convert("RGB").resize((size, size), Image.LANCZOS)
    low = seamless_blur(color, size / 10.0)
    c = np.asarray(color, dtype=np.float32) + 1.0
    m = np.asarray(low, dtype=np.float32) + 1.0
    # Cada canal respecto a la luminancia media del entorno: queda el grano y el matiz local,
    # sin el tono general de la foto.
    lum = m.mean(axis=2, keepdims=True)
    d = c / lum
    d = d / d.reshape(-1, 3).mean(axis=0)  # media 1 en cada canal
    d = 1.0 + (d - 1.0) * contrast
    out = np.clip(d * 0.5, 0.0, 1.0)
    Image.fromarray((out * 255.0 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), quality=92)
    print(name, "media", out.reshape(-1, 3).mean(axis=0) * 2.0)


def normal(asset: str, name: str, size: int) -> None:
    raw(asset, "NormalGL").convert("RGB").resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name), quality=92)
    print(name)


def color(asset: str, name: str, size: int) -> None:
    raw(asset, "Color").convert("RGB").resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name), quality=92)
    print(name)


def leaf_sprites() -> list:
    """Las dos hojas de Leaf001 (anverso a la izquierda, reverso a la derecha) recortadas."""
    col = raw("Leaf001", "Color").convert("RGB")
    alpha = raw("Leaf001", "Opacity").convert("L")
    rgba = col.copy()
    rgba.putalpha(alpha)
    w, h = rgba.size
    sprites = []
    for half in (0, 1):
        part = rgba.crop((half * w // 2, 0, (half + 1) * w // 2, h))
        box = part.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
        sprites.append(part.crop(box))
    return sprites


def leaf_atlas(name: str, cell: int = 512, seed: int = 7) -> None:
    """Cuatro ramilletes distintos: ramitas que salen del centro con hojas alternas."""
    rng = random.Random(seed)
    front, back = leaf_sprites()
    atlas = Image.new("RGBA", (cell * 2, cell * 2), (0, 0, 0, 0))
    for k in range(4):
        layer = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
        # Hojas de detrás (más oscuras) primero y las de delante después.
        leaves = []
        twigs = rng.randint(8, 11)
        for t in range(twigs):
            ang = rng.uniform(0, math.tau)
            length = rng.uniform(0.3, 0.42) * cell
            for s in range(rng.randint(7, 10)):
                f = (s + 1) / 10.5
                px = cell / 2 + math.cos(ang) * length * f + rng.uniform(-6, 6)
                py = cell / 2 + math.sin(ang) * length * f + rng.uniform(-6, 6)
                side = 1 if s % 2 else -1
                leaf_ang = math.degrees(ang) + side * rng.uniform(25, 60)
                leaves.append((rng.random(), px, py, leaf_ang, rng.uniform(0.11, 0.16) * cell))
        # Relleno del centro.
        for _ in range(30):
            r = math.sqrt(rng.random()) * 0.3 * cell
            a = rng.uniform(0, math.tau)
            leaves.append((rng.random(), cell / 2 + math.cos(a) * r, cell / 2 + math.sin(a) * r, rng.uniform(0, 360), rng.uniform(0.11, 0.15) * cell))
        leaves.sort()
        for depth, px, py, ang, size in leaves:
            sprite = back if rng.random() < 0.22 else front
            scale = size / max(sprite.size)
            sp = sprite.resize((max(1, int(sprite.size[0] * scale)), max(1, int(sprite.size[1] * scale))), Image.LANCZOS)
            # La foto tiene el rabillo abajo: se gira para que la hoja apunte hacia fuera.
            sp = sp.rotate(-ang - 90.0, resample=Image.BICUBIC, expand=True)
            arr = np.asarray(sp, dtype=np.float32)
            shade = 0.62 + 0.38 * depth + rng.uniform(-0.06, 0.06)
            hue = np.array([rng.uniform(0.92, 1.04), rng.uniform(0.96, 1.04), rng.uniform(0.85, 1.0)], dtype=np.float32)
            arr[..., :3] = np.clip(arr[..., :3] * shade * hue, 0, 255)
            sp = Image.fromarray(arr.astype(np.uint8), "RGBA")
            layer.alpha_composite(sp, (int(px - sp.size[0] / 2), int(py - sp.size[1] / 2)))
        # Que nada toque el borde de la celda (con mipmaps se colaría la vecina).
        mask = Image.new("L", (cell, cell), 0)
        margin = 6
        mask.paste(255, (margin, margin, cell - margin, cell - margin))
        a = np.minimum(np.asarray(layer.getchannel("A")), np.asarray(mask))
        layer.putalpha(Image.fromarray(a))
        atlas.paste(layer, ((k % 2) * cell, (k // 2) * cell))
    # Color en lo transparente = color medio de las hojas (evita halos oscuros con el filtrado).
    arr = np.asarray(atlas, dtype=np.float32)
    solid = arr[..., 3] > 128
    mean = arr[solid][:, :3].mean(axis=0)
    bleed = np.asarray(atlas.filter(ImageFilter.MaxFilter(5)), dtype=np.float32)
    rgb = np.where(arr[..., 3:4] > 8, arr[..., :3], np.where(bleed[..., 3:4] > 8, bleed[..., :3], mean))
    out = np.concatenate([rgb, arr[..., 3:4]], axis=2)
    Image.fromarray(out.astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print(name, "color medio", mean / 255.0)


def wheat_atlas(name: str, cell: int = 256, seed: int = 23) -> None:
    """Cuatro matas de trigo maduro (2x2): tallos finos que suben desde abajo, cada uno con su
    espiga de granos y sus barbas. Dibujado (no hay foto CC0 de espigas con alfa); los dorados,
    con variación de tallo a tallo."""
    from PIL import ImageDraw
    rng = random.Random(seed)
    scale = 4  # se dibuja a 4x y se reduce, para que las barbas finas queden suaves
    big = cell * scale
    atlas = Image.new("RGBA", (cell * 2, cell * 2), (0, 0, 0, 0))
    for k in range(4):
        layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        stalks = rng.randint(9, 13)
        order = sorted(rng.random() for _ in range(stalks))
        for depth in order:
            x0 = rng.uniform(0.15, 0.85) * big
            lean = rng.uniform(-0.12, 0.12) * big
            top = rng.uniform(0.04, 0.3) * big
            bend = rng.uniform(-0.05, 0.05) * big
            tone = 0.62 + depth * 0.38
            straw = tuple(int(c * tone) for c in (rng.randint(190, 215), rng.randint(160, 180), rng.randint(85, 105)))
            # Tallo: curva suave de abajo a la espiga.
            pts = []
            for i in range(13):
                t = i / 12
                pts.append((x0 + lean * t + bend * math.sin(t * math.pi), big - 1 - (big - 1 - top - 0.24 * big) * t))
            d.line(pts, fill=straw + (255,), width=int(3.2 * scale))
            # Espiga: granos en dos filas alternas, de abajo arriba, algo inclinada.
            ex, ey = pts[-1]
            ear_len = rng.uniform(0.2, 0.26) * big
            tilt = math.atan2(pts[-1][0] - pts[-3][0], -(pts[-1][1] - pts[-3][1])) + rng.uniform(-0.15, 0.15)
            ux, uy = math.sin(tilt), -math.cos(tilt)
            grains = 11
            gold = tuple(int(c * tone) for c in (rng.randint(215, 238), rng.randint(178, 200), rng.randint(95, 120)))
            for g in range(grains):
                t = g / (grains - 1)
                cxg = ex + ux * ear_len * t
                cyg = ey + uy * ear_len * t
                side = -1 if g % 2 else 1
                off = 2.6 * scale * side * (1.0 - t * 0.35)
                gx, gy = cxg - uy * off, cyg + ux * off
                r = 3.4 * scale * (1.0 - t * 0.3)
                d.ellipse((gx - r, gy - r * 1.5, gx + r, gy + r * 1.5), fill=tuple(int(c * (0.85 + 0.15 * (g % 3) / 2)) for c in gold) + (255,))
                # Barba: un hilo largo hacia arriba y afuera.
                awn = rng.uniform(0.07, 0.12) * big
                ax, ay = gx + (ux * 0.9 - uy * side * 0.35) * awn, gy + (uy * 0.9 + ux * side * 0.35) * awn
                d.line([(gx, gy), (ax, ay)], fill=tuple(int(c * 0.95) for c in gold) + (200,), width=max(1, int(0.9 * scale)))
        small = layer.resize((cell, cell), Image.LANCZOS)
        # Margen para que los mipmaps no mezclen celdas.
        a = np.asarray(small.getchannel("A")).copy()
        a[:3, :] = 0
        a[-2:, :] = np.minimum(a[-2:, :], 255)
        a[:, :3] = 0
        a[:, -3:] = 0
        small.putalpha(Image.fromarray(a))
        atlas.paste(small, ((k % 2) * cell, (k // 2) * cell))
    arr = np.asarray(atlas, dtype=np.float32)
    solid = arr[..., 3] > 128
    mean = arr[solid][:, :3].mean(axis=0)
    bleed = np.asarray(atlas.filter(ImageFilter.MaxFilter(5)), dtype=np.float32)
    rgb = np.where(arr[..., 3:4] > 8, arr[..., :3], np.where(bleed[..., 3:4] > 8, bleed[..., :3], mean))
    Image.fromarray(np.concatenate([rgb, arr[..., 3:4]], axis=2).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print(name, "color medio", mean / 255.0)


def palm_frond(name: str, w: int = 256, h: int = 1024, seed: int = 11) -> None:
    """Hoja de palmera: raquis en el centro (de abajo arriba) y foliolos estrechos a los dos
    lados, que se acortan hacia la punta. El color de cada foliolo sale de la foto Leaf001."""
    from PIL import ImageDraw
    rng = random.Random(seed)
    leaf = raw("Leaf001", "Color").convert("RGB")
    lw, lh = leaf.size
    # La mitad izquierda de la foto es el anverso: de ahí se toma el verde con sus nervios.
    swatch = leaf.crop((lw * 0.12, lh * 0.25, lw * 0.38, lh * 0.75)).resize((w, h), Image.LANCZOS)
    mask = Image.new("L", (w, h), 0)
    shade = Image.new("L", (w, h), 0)
    dm = ImageDraw.Draw(mask)
    ds = ImageDraw.Draw(shade)
    cx = w / 2
    # Raquis.
    dm.polygon([(cx - 5, h - 1), (cx + 5, h - 1), (cx + 1.5, 8), (cx - 1.5, 8)], fill=255)
    ds.polygon([(cx - 5, h - 1), (cx + 5, h - 1), (cx + 1.5, 8), (cx - 1.5, 8)], fill=150)
    y = h - 60.0
    i = 0
    while y > 24:
        t = 1.0 - y / h  # 0 en la base, 1 en la punta
        length = (w * 0.5 - 8) * (0.55 + 0.45 * math.sin(min(t * 1.4, 1.0) * math.pi * 0.5)) * (1.0 - t * 0.75)
        for side in (-1, 1):
            ang = math.radians(rng.uniform(52, 68))
            base = (cx + side * 3, y)
            tip = (cx + side * (3 + math.sin(ang) * length), y - math.cos(ang) * length)
            nx, ny = -(tip[1] - base[1]), (tip[0] - base[0])
            nl = math.hypot(nx, ny) or 1.0
            wid = rng.uniform(5.0, 7.0) * (1.0 - t * 0.5)
            nx, ny = nx / nl * wid, ny / nl * wid
            mid = ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2)
            poly = [base, (mid[0] + nx, mid[1] + ny), tip, (mid[0] - nx, mid[1] - ny)]
            dm.polygon(poly, fill=255)
            ds.polygon(poly, fill=int(rng.uniform(170, 255)))
        y -= rng.uniform(12.0, 16.0)
        i += 1
    rgb = np.asarray(swatch, dtype=np.float32) * (np.asarray(shade, dtype=np.float32)[..., None] / 255.0)
    rgb *= np.array([0.95, 1.0, 0.82], dtype=np.float32)
    a = np.asarray(mask, dtype=np.uint8)
    mean = rgb[a > 128].mean(axis=0)
    rgb = np.where(a[..., None] > 8, rgb, mean)
    out = np.concatenate([np.clip(rgb, 0, 255), a[..., None].astype(np.float32)], axis=2)
    Image.fromarray(out.astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print(name)


detail("Grass004", "ground_grass.jpg", 1024, 1.15)
detail("Ground003", "ground_dirt.jpg", 1024, 1.0)
detail("Gravel022", "ground_gravel.jpg", 512, 0.9)
color("Bark001", "bark.jpg", 512)
normal("Bark001", "bark_n.jpg", 512)
leaf_atlas("leaves_atlas.png")
palm_frond("palm_frond.png")
wheat_atlas("wheat_atlas.png")
# Objetos del escenario (surface_box y textured_fill): detalle a mezclar con su color de siempre.
detail("Bricks085", "photo_brick.jpg", 512, 1.0)
detail("Bricks113A", "photo_stone.jpg", 512, 1.0)
detail("Concrete034", "photo_concrete.jpg", 512, 1.4)
detail("Plaster007", "photo_plaster.jpg", 512, 0.8)
detail("Planks012", "photo_wood.jpg", 512, 1.0)
detail("Rock030", "photo_rock.jpg", 512, 1.2)
detail("RoofingTiles006", "photo_roof.jpg", 512, 1.0)
detail("RoofingTiles001", "photo_slate.jpg", 512, 1.0)
# Espuma de mar: solo su luminancia (blanco = espuma), con contraste.
foam = raw("Foam002", "Color").convert("L").resize((512, 512), Image.LANCZOS)
f = np.asarray(foam, dtype=np.float32) / 255.0
f = np.clip((f - 0.18) / 0.62, 0.0, 1.0)
Image.fromarray((f * 255.0).astype(np.uint8)).save(os.path.join(OUT, "photo_foam.jpg"), quality=92)
print("photo_foam.jpg")
with open(os.path.join(OUT, "LICENSE.txt"), "w") as f:
    f.write(
        "Texturas hechas a partir de fotos de ambientCG (https://ambientcg.com): Grass004, Ground003,\n"
        "Gravel022, Bark001, Leaf001, Bricks085, Bricks113A, Concrete034, Plaster007, Planks012, Rock030,\n"
        "RoofingTiles006, RoofingTiles001 y Foam002. Licencia CC0 1.0 Universal (dominio público): no exige créditos.\n"
        "Las genera tools/assets_fetch/make_textures.py.\n"
    )
