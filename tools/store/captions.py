#!/usr/bin/env python3
"""Rótulos de las capturas de la ficha de Google Play, en los diez idiomas del juego.

Toma las capturas del juego (1920x1080, tools/verify/shots.gd con SHOTS_ONLY=promo) y les pone
arriba a la izquierda la marca «A TANK STORY» a máquina y un rótulo grande, sobre un degradado
que lo deja leer. Sigue las indicaciones de Google para las capturas de juegos: imagen real del
juego, 16:9 y 1920x1080 como mínimo, rótulos localizados que no pasan del 20 % de la imagen y sin
«el mejor», precios ni llamadas a la acción.

Uso: captions.py CARPETA_CAPTURAS CARPETA_SALIDA CARPETA_FUENTES
  CARPETA_CAPTURAS  promo_1_asalto.png ... promo_8_galeria.png (las tomas elegidas); si existe
                    promo_<escena>_<idioma del juego>.png, se usa para ese idioma
  CARPETA_FUENTES   Oswald[wght].ttf y NotoSansDevanagari[wdth,wght].ttf (Google Fonts, OFL)
Saca CARPETA_SALIDA/<idioma>/<n>.jpg.
"""

import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SCENES = ["1_asalto", "2_caza", "3_bombardeo", "4_ciudad", "5_derribo", "6_desierto", "7_kursk", "8_galeria"]

# Idioma del juego de cada ficha (la galería de vehículos se captura en cada idioma:
# promo_8_galeria_<idioma del juego>.png; el resto, con el HUD en español).
GAME_LANG = {"es-ES": "es", "en-US": "en", "fr-FR": "fr", "it-IT": "it", "de-DE": "de", "pt-BR": "pt",
             "ru-RU": "ru", "ja-JP": "ja", "hi-IN": "hi", "id": "id"}

# Rótulo de cada escena por idioma (código de idioma de la ficha de Play).
TEXT = {
    "es-ES": ["ELIGE BANDO Y ENTRA EN COMBATE", "CAZAS EN VUELO RASANTE", "PIDE APOYO AÉREO", "COMBATE ENTRE LAS CASAS",
              "EL CIELO TAMBIÉN ARDE", "NORMANDÍA, ÁFRICA Y KURSK", "LLUVIA, NIEVE, NIEBLA Y ATARDECER", "22 TANQUES HISTÓRICOS"],
    "en-US": ["PICK A SIDE AND JOIN THE FIGHT", "LOW-FLYING FIGHTER ATTACKS", "CALL IN AIR STRIKES", "FIGHT THROUGH THE STREETS",
              "THE SKY IS ON FIRE TOO", "NORMANDY, NORTH AFRICA AND KURSK", "RAIN, SNOW, FOG AND SUNSET", "22 HISTORICAL TANKS"],
    "fr-FR": ["CHOISISSEZ VOTRE CAMP ET COMBATTEZ", "CHASSEURS EN RASE-MOTTES", "APPELEZ L'APPUI AÉRIEN", "COMBATS DE RUE",
              "LE CIEL S'EMBRASE AUSSI", "NORMANDIE, AFRIQUE DU NORD ET KOURSK", "PLUIE, NEIGE, BROUILLARD ET CRÉPUSCULE", "22 CHARS HISTORIQUES"],
    "it-IT": ["SCEGLI LA TUA PARTE E COMBATTI", "CACCIA IN VOLO RADENTE", "CHIAMA IL SUPPORTO AEREO", "COMBATTI TRA LE CASE",
              "ANCHE IL CIELO BRUCIA", "NORMANDIA, AFRICA E KURSK", "PIOGGIA, NEVE, NEBBIA E TRAMONTO", "22 CARRI ARMATI STORICI"],
    "de-DE": ["WÄHLE DEINE SEITE UND KÄMPFE", "TIEFFLIEGER IM ANFLUG", "FORDERE LUFTUNTERSTÜTZUNG AN", "KAMPF ZWISCHEN DEN HÄUSERN",
              "AUCH DER HIMMEL BRENNT", "NORMANDIE, NORDAFRIKA UND KURSK", "REGEN, SCHNEE, NEBEL UND ABENDROT", "22 HISTORISCHE PANZER"],
    "pt-BR": ["ESCOLHA SEU LADO E LUTE", "CAÇAS EM VOO RASANTE", "PEÇA APOIO AÉREO", "COMBATA ENTRE AS CASAS",
              "O CÉU TAMBÉM ARDE", "NORMANDIA, ÁFRICA E KURSK", "CHUVA, NEVE, NEBLINA E PÔR DO SOL", "22 TANQUES HISTÓRICOS"],
    "ru-RU": ["ВЫБЕРИТЕ СТОРОНУ И В БОЙ", "ИСТРЕБИТЕЛИ НА БРЕЮЩЕМ ПОЛЁТЕ", "ВЫЗЫВАЙТЕ АВИАУДАР", "БОЙ НА УЛИЦАХ",
              "НЕБО ТОЖЕ ГОРИТ", "НОРМАНДИЯ, АФРИКА И КУРСК", "ДОЖДЬ, СНЕГ, ТУМАН И ЗАКАТ", "22 ИСТОРИЧЕСКИХ ТАНКА"],
    "ja-JP": ["陣営を選んで出撃せよ", "低空から迫る戦闘機", "航空支援を要請せよ", "市街地で戦え",
              "空もまた燃えている", "ノルマンディー、北アフリカ、クルスク", "雨、雪、霧、そして夕焼け", "22両の歴史的戦車"],
    "hi-IN": ["अपना पक्ष चुनें और युद्ध में उतरें", "नीची उड़ान भरते लड़ाकू विमान", "हवाई हमला बुलाएँ", "गलियों में लड़ाई",
              "आसमान भी जल रहा है", "नॉरमैंडी, अफ़्रीका और कुर्स्क", "बारिश, बर्फ़, कोहरा और सूर्यास्त", "22 ऐतिहासिक टैंक"],
    "id": ["PILIH PIHAKMU DAN BERTEMPUR", "PESAWAT TEMPUR TERBANG RENDAH", "PANGGIL SERANGAN UDARA", "BERTEMPUR DI ANTARA RUMAH",
           "LANGIT PUN TERBAKAR", "NORMANDIA, AFRIKA, DAN KURSK", "HUJAN, SALJU, KABUT, DAN SENJA", "22 TANK BERSEJARAH"],
}

CREAM = (240, 232, 210)
ACCENT = (255, 214, 77)
# Hueco del rótulo: arriba a la izquierda, por encima de los botones de órdenes del HUD (que
# empiezan hacia los 390 px de alto): el rótulo acaba antes de los 340.
BOTTOM_LIMIT = 340
LEFT = 70
TOP = 34
MAX_WIDTH = 1060
MAX_LINES = 2


def font_for(lang, fonts, size):
    if lang == "ja-JP":
        return ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc", size, index=0)
    if lang == "hi-IN":
        font = ImageFont.truetype(os.path.join(fonts, "NotoSansDevanagari[wdth,wght].ttf"), size)
        font.set_variation_by_axes([800, 100])  # peso, anchura
        return font
    font = ImageFont.truetype(os.path.join(fonts, "Oswald[wght].ttf"), size)
    font.set_variation_by_axes([700])
    return font


def wrap(draw, text, font):
    """Reparte el rótulo en como mucho dos renglones que quepan en MAX_WIDTH."""
    if draw.textlength(text, font=font) <= MAX_WIDTH:
        return [text]
    words = text.split(" ")
    if len(words) == 1:
        # Japonés: sin espacios; se corta por la coma o por la mitad.
        cut = text.find("、")
        cut = cut + 1 if 0 < cut < len(text) - 1 else len(text) // 2
        return [text[:cut], text[cut:]]
    best = None
    for i in range(1, len(words)):
        lines = [" ".join(words[:i]), " ".join(words[i:])]
        widest = max(draw.textlength(line, font=font) for line in lines)
        if best is None or widest < best[0]:
            best = (widest, lines)
    return best[1]


# Escenas con poco hueco arriba (la galería ocupa casi toda la pantalla): rótulo más pequeño, en
# un renglón y más arriba.
TIGHT = {"8_galeria": {"size": 60, "lines": 1, "top": 14}}


def caption(shot, text, lang, fonts, scene=""):
    image = shot.convert("RGBA")
    width, height = image.size
    draw = ImageDraw.Draw(image)
    tight = TIGHT.get(scene, {})
    size = tight.get("size", 84)
    max_lines = tight.get("lines", MAX_LINES)
    top = tight.get("top", TOP)
    while True:
        font = font_for(lang, fonts, size)
        lines = wrap(draw, text, font) if max_lines > 1 else [text]
        if len(lines) <= max_lines and all(draw.textlength(line, font=font) <= MAX_WIDTH for line in lines):
            break
        size -= 4
    brand = ImageFont.truetype(os.path.join(fonts, "SpecialElite-Regular.ttf"), 34)
    ascent, descent = font.getmetrics()
    line_height = int((ascent + descent) * (1.0 if lang in ("ja-JP", "hi-IN") else 0.92))
    block_height = 54 + line_height * len(lines)
    # Degradado oscuro detrás del rótulo, que se desvanece hacia la derecha y hacia abajo.
    shade = Image.new("L", (width, height), 0)
    sd = ImageDraw.Draw(shade)
    reach_x = LEFT + max(draw.textlength(line, font=font) for line in lines) + 260
    reach_y = top + block_height + 90
    sd.rectangle((0, 0, reach_x, reach_y), fill=200)
    shade = shade.filter(ImageFilter.GaussianBlur(110))
    dark = Image.new("RGBA", (width, height), (8, 8, 6, 255))
    dark.putalpha(shade.point(lambda v: int(v * 0.82)))
    image = Image.alpha_composite(image, dark)
    draw = ImageDraw.Draw(image)
    draw.text((LEFT + 2, top), "A TANK STORY", font=brand, fill=ACCENT)
    y = top + 50
    for line in lines:
        # Sombra suave y el texto.
        glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        ImageDraw.Draw(glow).text((LEFT + 3, y + 4), line, font=font, fill=(0, 0, 0, 200))
        image = Image.alpha_composite(image, glow.filter(ImageFilter.GaussianBlur(6)))
        draw = ImageDraw.Draw(image)
        draw.text((LEFT, y), line, font=font, fill=CREAM)
        y += line_height
    # Raya amarilla bajo el rótulo, como la barra de la pantalla de carga.
    draw.rectangle((LEFT + 2, y + 14, LEFT + 150, y + 20), fill=ACCENT)
    if y + 20 > BOTTOM_LIMIT:
        print(f"AVISO {lang}: el rótulo «{text}» baja hasta {y + 20} px")
    text_area = (max(draw.textlength(line, font=font) for line in lines) + 10) * (y + 20 - top)
    return image.convert("RGB"), text_area / (width * height)


def main():
    shots, out, fonts = sys.argv[1:4]
    worst = 0.0
    for lang, texts in TEXT.items():
        os.makedirs(os.path.join(out, lang), exist_ok=True)
        for n, scene in enumerate(SCENES):
            path = os.path.join(shots, f"promo_{scene}_{GAME_LANG[lang]}.png")
            if not os.path.exists(path):
                path = os.path.join(shots, f"promo_{scene}.png")
            shot = Image.open(path)
            final, share = caption(shot, texts[n], lang, fonts, scene)
            worst = max(worst, share)
            final.save(os.path.join(out, lang, f"{n + 1}.jpg"), quality=90, optimize=True)
    print(f"rótulo más grande: {worst * 100:.1f} % de la imagen (Google pide no pasar del 20 %)")


if __name__ == "__main__":
    main()
