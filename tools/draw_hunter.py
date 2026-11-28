"""Піксельний Мисливець (рівень «Костниця»): високий силует у довгому шкіряному плащі з каптуром,
респіратор із тьмяними лінзами, електричний ліхтар у задній руці, гак на ланцюгу в передній.

    python tools/draw_hunter.py   → art/sprites/hunter/{walk,idle,alert,attack,ko}.png, кадр 48×64, земля y=62
У грі малюється з масштабом 0.5 (≈24×32 px світу — на голову вищий за Рейна). Дивиться праворуч.
"""
import math, os
from PIL import Image, ImageDraw

W, H, G = 48, 64, 62
COAT, COAT_D, COAT_L = (58, 48, 42), (34, 28, 25), (86, 72, 62)
BOOT, TROU = (22, 19, 17), (40, 36, 34)
BELT, BUCKLE = (74, 54, 34), (150, 130, 90)
MASK, LENS, LENS_HI = (44, 46, 50), (70, 190, 200), (190, 250, 255)
METAL, METAL_D = (128, 132, 138), (70, 72, 78)
GLASS, GLOW = (225, 242, 255), (150, 210, 235)
OUT = 'art/sprites/hunter'


def poly(d, pts, col):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=col)


def line(d, a, b, col, w=1):
    d.line([(round(a[0]), round(a[1])), (round(b[0]), round(b[1]))], fill=col, width=w)


def lantern(d, x, y):
    line(d, (x, y - 4), (x, y - 1), METAL_D)
    d.rectangle([round(x) - 2, round(y), round(x) + 2, round(y) + 5], fill=METAL_D)
    d.rectangle([round(x) - 1, round(y) + 1, round(x) + 1, round(y) + 4], fill=GLASS)
    d.point((round(x), round(y) + 2), fill=(255, 255, 255))


def hook(d, x, y, ang):
    """Гак на короткому ланцюгу: ланки й загнутий кінець з вістрям."""
    dx, dy = math.cos(ang), math.sin(ang)
    for k in range(4):
        d.point((round(x + dx * k * 2.2), round(y + dy * k * 2.2)), fill=METAL_D if k % 2 else METAL)
    hx, hy = x + dx * 9, y + dy * 9
    d.arc([round(hx) - 3, round(hy) - 1, round(hx) + 3, round(hy) + 5], 200, 520, fill=METAL, width=1)
    d.point((round(hx) + 3, round(hy)), fill=(220, 225, 230))   # вістря блищить


def hunter(phase=0.0, mode="walk"):
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = math.sin(phase * math.tau)
    c = math.cos(phase * math.tau)
    walk = mode == "walk"
    bob = abs(s) * 1.0 if walk else 0.0
    lean = 2.0 if mode == "attack" else (1.0 if mode == "alert" else 0.0)
    cx = 22 + lean
    hip = G - 22 - bob
    # ноги: штани в чоботях, крок
    for far, sgn in ((True, -1), (False, 1)):
        sw = (s * sgn * 5.5) if walk else (sgn * 1.5)
        col = TROU if not far else (30, 27, 25)
        fx = cx + sw
        line(d, (cx + sgn * 1.5, hip), (fx, G - 3), col, 3)
        d.rectangle([round(fx) - 2, G - 4, round(fx) + 3, G], fill=BOOT)
    # плащ до колін: від широких плечей до рваного подолу, що розлітається
    sh = hip - 20
    hem = G - 15
    flare = 1.5 + (abs(s) * 2.0 if walk else 0.0)
    # задня рука з гаком — звисає позаду (або замах через плече)
    if mode == "attack":
        ang = [-2.4, -0.7, 0.6][int(phase * 3) % 3]   # замах над головою — удар уперед — після удару
        ax, ay = cx + 2 + math.cos(ang) * 8, sh + 2 + math.sin(ang) * 8
        line(d, (cx - 2, sh + 2), (ax, ay), COAT_D, 3)
        hook(d, ax, ay, ang)
    else:
        bx = cx - 8 - (s * 2.0 if walk else 0.0)
        line(d, (cx - 4, sh + 2), (bx, hip - 3), COAT_D, 3)
        hook(d, bx, hip - 2, 1.75 - (s * 0.2 if walk else 0.0))
    poly(d, [(cx - 7, sh), (cx + 6, sh), (cx + 7 + flare, hem), (cx - 9 - flare, hem)], COAT)
    poly(d, [(cx - 7, sh), (cx - 4, sh), (cx - 7 - flare, hem), (cx - 9 - flare, hem)], COAT_D)    # тінь спини
    line(d, (cx + 5, sh + 1), (cx + 6 + flare, hem - 1), COAT_L)                                    # освітлена пола
    line(d, (cx + 1, hip), (cx + 2 + flare * 0.5, hem), COAT_D)                                     # розріз поли
    for k in range(5):   # рваний поділ
        x = cx - 9 - flare + k * (16 + flare * 2) / 4
        d.point((round(x), hem + 1 + (k % 2)), fill=COAT_D)
    d.rectangle([round(cx - 6), round(hip - 3), round(cx + 5), round(hip - 2)], fill=BELT)           # пояс
    d.point((round(cx + 2), round(hip - 3)), fill=BUCKLE)
    d.rectangle([round(cx - 6), round(hip - 1), round(cx - 3), round(hip + 2)], fill=BELT)           # підсумок
    # каптур і респіратор
    hy = sh - 11
    poly(d, [(cx - 5, hy + 11), (cx - 6, hy + 3), (cx - 2, hy - 1), (cx + 4, hy), (cx + 7, hy + 4), (cx + 6, hy + 11)], COAT_D)
    poly(d, [(cx - 3, hy + 2), (cx + 3, hy + 1), (cx + 6, hy + 4), (cx + 5, hy + 9), (cx - 1, hy + 9)], (14, 12, 12))   # тінь під каптуром
    d.rectangle([round(cx + 1), round(hy + 5), round(cx + 7), round(hy + 9)], fill=MASK)             # респіратор
    d.rectangle([round(cx + 6), round(hy + 6), round(cx + 8), round(hy + 8)], fill=METAL_D)          # фільтр
    for k, lxx in enumerate((cx + 2, cx + 4)):
        d.point((round(lxx), round(hy + 4)), fill=LENS_HI if (mode == "alert" or k == 1) else LENS)
    # передня рука з ліхтарем — перед собою; насторожений — піднімає до обличчя
    if mode == "alert":
        hx, hy2 = cx + 10, sh + 2
    else:
        hx, hy2 = cx + 8 + (s * 1.5 if walk else 0.0), hip - 6 + (abs(c) if walk else 0.0)
    line(d, (cx + 3, sh + 2), (hx, hy2), COAT, 3)
    line(d, (cx + 4, sh + 2), (hx, hy2), COAT_L)
    lantern(d, hx + 1, hy2 + 3)
    return im


def ko():
    """Оглушений: лежить на боці, ліхтар випав поруч і ще світить."""
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    y = G - 4
    poly(d, [(4, y - 5), (34, y - 6), (38, y), (2, y)], COAT)
    poly(d, [(4, y - 5), (34, y - 6), (34, y - 4), (4, y - 3)], COAT_L)
    poly(d, [(34, y - 8), (42, y - 7), (43, y), (35, y)], COAT_D)                                  # каптур
    d.rectangle([40, y - 4, 44, y - 1], fill=MASK)
    d.rectangle([1, y - 2, 6, y], fill=BOOT)
    lantern(d, 14, y - 5)
    hook(d, 26, y - 2, 0.2)
    return im


def strip(frames, name):
    out = Image.new('RGBA', (W * len(frames), H), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * W, 0))
    out.save(os.path.join(OUT, name + '.png'))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    strip([hunter(i / 6.0, "walk") for i in range(6)], 'walk')
    strip([hunter(i / 2.0, "idle") for i in range(2)], 'idle')
    strip([hunter(0.0, "alert")], 'alert')
    strip([hunter(i / 3.0, "attack") for i in range(3)], 'attack')
    strip([ko()], 'ko')
    print('ok')
