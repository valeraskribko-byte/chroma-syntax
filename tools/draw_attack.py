"""Анімація удару Рейна — «перекладка» з кадру спокою (art/sprites/rein/idle.png, кадр 0).

Комбо з трьох ударів, по 3 кадри: замах → удар (рука випрямлена + шлейф) → повернення.
  0-2  джеб (передня рука, короткий)      3-5  крос (довший, з нахилом тіла)      6-8  аперкот (присід → удар угору)
Передню руку стерто й домальовано в палітрі куртки/рукавиці; тіло нахиляється зсувом рядків над поясом.

    python tools/draw_attack.py   → art/sprites/rein/attack.png (9 кадрів по 70×54), frames.json
Полотно ширше за idle на PAD з обох боків — центр тіла збігається з idle (кадр малюється по центру).
"""
import json, math, os
from PIL import Image, ImageDraw

SRC = 'art/sprites/rein/idle.png'
OUT = 'art/sprites/rein/attack.png'
FW, FH, PAD = 42, 54, 14
W = FW + PAD * 2
SHOULDER = (31, 23)          # плече передньої руки (у координатах кадру idle)
WAIST = 31                   # рядки вище — нахиляються
SLEEVE, SLEEVE_D, SLEEVE_L = (30, 40, 46, 255), (14, 18, 22, 255), (58, 78, 86, 255)
TEAL = (52, 168, 170, 255)
GLOVE, GLOVE_L, KNUCK = (40, 28, 22, 255), (92, 62, 40, 255), (168, 120, 74, 255)
OUTLINE = (8, 8, 10, 255)
SMEAR = (255, 236, 200)


def base():
    im = Image.open(SRC).convert('RGBA').crop((0, 0, FW, FH))
    px = im.load()
    for y in range(19, 38):          # стерти передню руку (поза силуетом тулуба)
        for x in range(33, FW):
            px[x, y] = (0, 0, 0, 0)
    return im


def lean(im, dx_top, dy=0):
    """Нахил: рядки над поясом зсуваються по x лінійно (голова — на dx_top); dy — присід/витягування всього тіла."""
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    for y in range(FH):
        row = im.crop((0, y, FW, y + 1))
        k = max(0.0, (WAIST - y) / WAIST)
        sx = round(dx_top * k)
        ty = y + dy if y < 44 else y              # ступні на місці; присід — тіло опускається на коліна
        if 0 <= ty < FH:
            out.alpha_composite(row, (sx, ty))
    if dy > 0:                                    # заповнити розрив над ступнями — стиснуті коліна
        for y in range(44, 44 + dy):
            out.alpha_composite(im.crop((0, 43, FW, 44)), (0, y))
    elif dy < 0:                                  # витягування — ноги довшають на -dy рядків
        for y in range(44 + dy, 44):
            out.alpha_composite(im.crop((0, 44, FW, 45)), (0, y))
    return out


def arm(d, sh, fist, elbow=None):
    """Рука: плече → лікоть → кулак. Рукав товстий біля плеча, тонший до манжети; велика рукавиця з кісточками."""
    (x0, y0), (x1, y1) = sh, fist
    ex, ey = elbow if elbow else (x0 + (x1 - x0) * 0.5, y0 + (y1 - y0) * 0.5 + 1)
    for seg, w in (([sh, (ex, ey)], 5), ([(ex, ey), fist], 4)):
        d.line(seg, fill=OUTLINE, width=w + 2)
    d.line([sh, (ex, ey)], fill=SLEEVE, width=5)
    d.line([(ex, ey), fist], fill=SLEEVE, width=4)
    d.line([(x0, y0 - 1.5), (ex, ey - 1.5)], fill=SLEEVE_L, width=1)        # світло зверху рукава
    d.line([(ex, ey + 1.5), (x1, y1 + 1)], fill=SLEEVE_D, width=1)          # тінь знизу
    d.rectangle([x0 - 2, y0 - 2, x0 + 1, y0 + 1], fill=SLEEVE_L)            # плече
    d.point((round(x0 - 1), round(y0 - 1)), fill=TEAL)
    fx, fy = round(x1), round(y1)
    d.rectangle([fx - 2, fy - 3, fx + 3, fy + 2], fill=OUTLINE)            # кулак 5×4 з обведенням
    d.rectangle([fx - 1, fy - 2, fx + 2, fy + 1], fill=GLOVE)
    d.line([(fx - 1, fy - 2), (fx + 1, fy - 2)], fill=GLOVE_L)
    d.point((fx + 2, fy - 2), fill=KNUCK)
    d.point((fx + 2, fy - 1), fill=GLOVE_L)


def ghosts(im, pts, alpha=(60, 110)):
    """Примарні кулаки вздовж шляху — читається швидкість навіть на дрібному спрайті."""
    lay = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    for k, (x, y) in enumerate(pts):
        a = alpha[k % len(alpha)]
        d.rectangle([round(x) - 1, round(y) - 2, round(x) + 2, round(y) + 1], fill=SMEAR + (a,))
    im.alpha_composite(lay)


def smear_line(im, a, b, w0=1, w1=3, alpha=170):
    """Шлейф руху: від a (прозорий, тонкий) до b (щільний, товстий)."""
    lay = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    n = 10
    for i in range(n):
        t = (i + 1) / n
        p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        r = (w0 + (w1 - w0) * t) / 2
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=SMEAR + (int(alpha * t),))
    im.alpha_composite(lay)


def smear_arc(im, c, r, a0, a1, w=3, alpha=170):
    lay = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    n = 14
    for i in range(n):
        t = (i + 1) / n
        a = math.radians(a0 + (a1 - a0) * t)
        p = (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r)
        rr = (1 + (w - 1) * t) / 2
        d.ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=SMEAR + (int(alpha * t),))
    im.alpha_composite(lay)


def frame(body_lean, dy, fist, smear=None, sh_dx=None, elbow=None):
    im = lean(base(), body_lean, dy)
    canvas = Image.new('RGBA', (W, FH), (0, 0, 0, 0))
    canvas.alpha_composite(im, (PAD, 0))
    sx = PAD + SHOULDER[0] + round(body_lean * (WAIST - SHOULDER[1]) / WAIST) + (sh_dx or 0)
    sy = SHOULDER[1] + dy
    if smear:
        smear(canvas, (sx, sy))
    el = (sx + elbow[0], sy + elbow[1]) if elbow else None
    arm(ImageDraw.Draw(canvas), (sx, sy), (sx + fist[0], sy + fist[1]), el)
    return canvas


def main():
    def jab_fx(c, s):
        smear_line(c, (s[0] + 3, s[1] - 1), (s[0] + 12, s[1] - 1), 1, 3, 150)
        ghosts(c, [(s[0] + 6, s[1] - 1), (s[0] + 10, s[1] - 1)])

    def cross_fx(c, s):
        smear_line(c, (s[0] - 1, s[1] + 2), (s[0] + 16, s[1] - 2), 1, 5, 190)
        ghosts(c, [(s[0] + 5, s[1]), (s[0] + 9, s[1] - 1), (s[0] + 13, s[1] - 2)], (50, 90, 130))

    def upper_fx(c, s):
        smear_arc(c, (s[0] + 2, s[1] - 2), 11, 95, -60, 5, 220)
        ghosts(c, [(s[0] + 8, s[1] + 6), (s[0] + 11, s[1] - 2), (s[0] + 9, s[1] - 9)], (50, 90, 130))

    frames = [
        # джеб: кулак біля підборіддя → прямий удар → повертається
        frame(-2, 0, (4, -2), elbow=(3, 4)),
        frame(3, 0, (14, -1), jab_fx, elbow=(7, 0)),
        frame(1, 0, (8, 1), elbow=(5, 2)),
        # крос: глибший замах (тіло назад), далекий удар із нахилом уперед
        frame(-3, 1, (2, 0), elbow=(2, 5)),
        frame(5, 1, (17, -2), cross_fx, elbow=(8, 0)),
        frame(3, 1, (10, 0), elbow=(6, 2)),
        # аперкот: присід, кулак унизу → вибух угору (лікоть уперед) → рука опускається
        frame(1, 3, (6, 9), elbow=(5, 4)),
        frame(3, -2, (9, -16), upper_fx, elbow=(8, -6)),
        frame(2, 0, (8, -7), elbow=(7, -1)),
    ]
    sheet = Image.new('RGBA', (W * len(frames), FH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.alpha_composite(f, (i * W, 0))
    sheet.save(OUT)
    meta_p = 'art/sprites/rein/frames.json'
    meta = json.load(open(meta_p))
    meta['attack'] = {'frames': len(frames), 'w': W, 'h': FH}
    json.dump(meta, open(meta_p, 'w'), indent=1)
    print('ok', OUT, sheet.size)


if __name__ == '__main__':
    main()
