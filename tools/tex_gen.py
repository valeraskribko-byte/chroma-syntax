"""Процедурні безшовні піксель-арт текстури для 3D-міста (art/tex/*.png).

Щільність — 32 текселі на метр: рівно сітка 3D-арту (RES3D=2 × 16 px/м), тож пікселі
текстур збігаються з пікселями кадру, як у Replaced. Кожна текстура = поле тону 0..1
(безшовний шум через FFT + деталі) → обмежена палітра з упорядкованим дизерингом (Bayer 4×4).

    python tools/tex_gen.py
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "art", "tex")
RNG = np.random.default_rng(2077)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47


def noise(h, w, scale, rng=RNG):
    """Безшовний шум: білий шум, відфільтрований у частотах (обгортається по краях)."""
    f = np.fft.fft2(rng.standard_normal((h, w)))
    ky = np.fft.fftfreq(h)[:, None]
    kx = np.fft.fftfreq(w)[None, :]
    k = np.sqrt(kx * kx + ky * ky)
    f *= np.exp(-(k * scale) ** 2)
    n = np.real(np.fft.ifft2(f))
    return (n - n.mean()) / (n.std() + 1e-9)


def to_palette(v, pal, dither=0.9):
    """Тон 0..1 → індекс палітри з дизерингом → RGB."""
    h, w = v.shape
    pal = np.array([[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in pal], np.uint8)
    n = len(pal)
    t = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    idx = np.clip(np.floor(v * (n - 1) + 0.5 + t * dither), 0, n - 1).astype(int)
    return pal[idx]


def save(name, rgb):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(rgb.astype(np.uint8), "RGB").save(os.path.join(OUT, name + ".png"))
    print(name, rgb.shape[1], "x", rgb.shape[0])


def wrap_line(img, y0, x0, steps, val, rng, dy=(-1, 0, 1)):
    """Тріщина: випадкове блукання, що обгортається по краях."""
    h, w = img.shape
    y, x = y0, x0
    for _ in range(steps):
        img[y % h, x % w] = val
        x += 1
        y += rng.choice(dy)


def asphalt():
    s = 128
    v = 0.45 + 0.10 * noise(s, s, 12) + 0.06 * noise(s, s, 2.5) + 0.08 * RNG.standard_normal((s, s))
    # латки ремонту — трохи інший тон
    for _ in range(4):
        y, x = RNG.integers(0, s, 2)
        hh, ww = RNG.integers(10, 30, 2)
        ys, xs = np.ix_(np.arange(y, y + hh) % s, np.arange(x, x + ww) % s)
        v[ys, xs] -= 0.08
    # гравій — світлі цятки
    m = RNG.random((s, s)) < 0.025
    v[m] += 0.22
    for _ in range(5):
        wrap_line(v, int(RNG.integers(0, s)), int(RNG.integers(0, s)), int(RNG.integers(20, 60)), 0.05, RNG)
    save("asphalt", to_palette(np.clip(v, 0, 1), ["#14141b", "#1c1c25", "#24242f", "#2d2d39", "#373745", "#454555"]))


def concrete():
    s = 64
    v = 0.55 + 0.12 * noise(s, s, 8) + 0.05 * RNG.standard_normal((s, s))
    # потьоки донизу
    for _ in range(9):
        x = int(RNG.integers(0, s))
        L = int(RNG.integers(12, 40))
        y0 = int(RNG.integers(0, s))
        for i in range(L):
            v[(y0 + i) % s, x] -= 0.18 * (1 - i / L)
    # шов опалубки і раковини
    v[0, :] -= 0.25
    v[s // 2, :] -= 0.12
    v[RNG.random((s, s)) < 0.012] -= 0.3
    save("concrete", to_palette(np.clip(v, 0, 1), ["#1d1d24", "#2a2a33", "#383843", "#474754", "#575765", "#6a6a78"]))


def brick():
    s = 64
    v = np.zeros((s, s))
    bh, bw = 6, 16
    for row in range(s // (bh + 1) + 1):
        y0 = row * (bh + 1)
        off = (bw // 2) * (row % 2)
        for col in range(-1, s // bw + 1):
            tone = 0.5 + RNG.normal(0, 0.09) - (0.22 if RNG.random() < 0.08 else 0)
            for y in range(y0, y0 + bh):
                for x in range(col * bw + off, col * bw + off + bw - 1):
                    v[y % s, x % s] = tone
    v += 0.05 * RNG.standard_normal((s, s)) + 0.08 * noise(s, s, 6)
    # розчин — темні шви лишаються ~0
    mortar = np.zeros((s, s), bool)
    for row in range(s // (bh + 1) + 1):
        mortar[(row * (bh + 1) + bh) % s, :] = True
    v[mortar] = 0.12 + 0.05 * RNG.standard_normal(mortar.sum())
    save("brick", to_palette(np.clip(v, 0, 1), ["#170f10", "#2a1616", "#3d1f1c", "#522a23", "#66372b", "#7a4a36"]))


def metal():
    """Профнастил контейнерів: вертикальні ребра + іржа. Нейтральний — колір дає матеріал."""
    s = 64
    x = np.arange(s)
    rib = 0.5 + 0.18 * np.sin(x / 8 * 2 * np.pi)
    v = np.tile(rib, (s, 1)) + 0.06 * noise(s, s, 5) + 0.04 * RNG.standard_normal((s, s))
    rust = noise(s, s, 6) > 1.1
    v[rust] -= 0.2
    for _ in range(6):   # подряпини
        wrap_line(v, int(RNG.integers(0, s)), int(RNG.integers(0, s)), int(RNG.integers(6, 18)), 0.85, RNG, dy=(0, 0, 1))
    save("metal", to_palette(np.clip(v, 0, 1), ["#2a2a2a", "#3d3d3d", "#545454", "#6e6e6e", "#8a8a8a", "#a8a8a8"], 0.6))


def wood():
    """Ящик: дошки з щілинами й рамкою (32 = 1 м)."""
    s = 32
    v = np.zeros((s, s))
    for p in range(4):
        tone = 0.55 + RNG.normal(0, 0.07)
        v[p * 8:p * 8 + 7, :] = tone
    v += 0.06 * np.tile(np.sin(np.arange(s)[None, :] * 0.9 + RNG.random((s, 1)) * 6), 1)
    v += 0.04 * RNG.standard_normal((s, s))
    v[7::8, :] = 0.08                      # щілини
    v[:, :2] = v[:, -2:] = 0.7              # рамка
    v[:2, :] = v[-2:, :] = 0.7
    save("wood", to_palette(np.clip(v, 0, 1), ["#120d09", "#2b2016", "#3f2f1f", "#57422b", "#6e5536", "#8a6c45"]))


def rust():
    s = 32
    y = np.arange(s)[:, None]
    v = 0.5 + 0.1 * noise(s, s, 5) + 0.05 * RNG.standard_normal((s, s))
    v = v + np.where((y % 16) < 2, 0.2, 0.0)   # обручі бочки
    v[noise(s, s, 4) > 0.9] -= 0.25
    save("rust", to_palette(np.clip(v, 0, 1), ["#1a0f0a", "#33190f", "#4d2614", "#66341b", "#804626", "#9c5c34"]))


def tiles():
    """Тротуарна плитка 1×1 м зі швами."""
    s = 64
    v = 0.5 + 0.08 * noise(s, s, 7) + 0.05 * RNG.standard_normal((s, s))
    for q in range(4):
        y0, x0 = (q // 2) * 32, (q % 2) * 32
        v[y0:y0 + 32, x0:x0 + 32] += RNG.normal(0, 0.05)
    v[0::32, :] = 0.12
    v[:, 0::32] = 0.12
    save("tiles", to_palette(np.clip(v, 0, 1), ["#15151b", "#22222b", "#2e2e39", "#3b3b48", "#4a4a58"]))


def pole_metal():
    """Сталевий стовп ліхтаря: ГЛАДКА темно-зелена міська фарба (майже без зерна — не схожа на асфальт),
    стик секцій із заклепками, іржаві патьоки лише під стиком."""
    w, h = 32, 64
    rng = np.random.default_rng(71)
    v = 0.55 + 0.04 * noise(h, w, 10, rng)                     # рівна фарба, лише м'які переходи
    v[0:2, :] = 0.95                                          # стик секцій — світлий обідок
    v[2, :] = 0.15
    for x in range(3, w, 8):
        v[4, x] = 1.0                                         # заклепки
    rgb = to_palette(np.clip(v, 0, 1), ["#174a3a", "#1f5e4a", "#277459", "#318a6a", "#3ea37e", "#8fd0b4"], 0.25)
    rust_c = np.array([[124, 58, 24], [150, 76, 32], [96, 44, 18]])
    for _ in range(6):                                        # патьоки іржі з-під стику
        x = int(rng.integers(0, w)); L = int(rng.integers(5, 18))
        for i in range(L):
            if rng.random() < 0.9 - i / (L * 1.6):
                rgb[3 + i, x] = rust_c[i % 3]
    for _ in range(3):                                        # подряпини фарби
        y, x = int(rng.integers(10, h)), int(rng.integers(0, w - 3))
        rgb[y, x:x + int(rng.integers(2, 4))] = (88, 110, 100)
    rgb[44:50, :] = (210, 200, 60)                            # світловідбивна жовта смуга
    rgb[44:50, ::6] = (30, 30, 30)
    save("pole_metal", rgb)


def pole_wood():
    """Стовп ЛЕП: вибілене сонцем сіро-коричневе дерево з чіткими вертикальними волокнами, тріщини, скоби."""
    w, h = 32, 64
    rng = np.random.default_rng(72)
    x = np.arange(w)[None, :]
    v = 0.6 + 0.16 * np.sin(x * 1.1 + 1.5 * noise(h, w, 12, rng)) + 0.03 * noise(h, w, 3, rng)
    for _ in range(5):                                        # довгі тріщини вздовж волокон
        cx = int(rng.integers(0, w)); y0 = int(rng.integers(0, h)); L = int(rng.integers(18, 50))
        for i in range(L):
            v[(y0 + i) % h, (cx + (i // 16)) % w] = 0.02
    rgb = to_palette(np.clip(v, 0, 1), ["#2a2119", "#4a3b2c", "#655240", "#7d6a55", "#968470", "#ad9c88"], 0.3)
    for _ in range(5):                                        # скоби та цвяхи
        yy, xx = int(rng.integers(0, h)), int(rng.integers(0, w - 3))
        rgb[yy, xx:xx + 3] = (150, 150, 145)
    rgb[20:26, 10:20] = (60, 66, 72)                          # металева бирка
    rgb[21, 11:19] = (170, 178, 180)
    save("pole_wood", rgb)

# ------------------------------------------------------------------ декалі (RGBA): графіті, плакати, сітка
FONT = os.path.join(os.path.dirname(__file__), "..", "fonts", "PressStart2P-Regular.ttf")


def save_rgba(name, img):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))
    print(name, img.size[0], "x", img.size[1])


def _dilate(mask, r=1):
    m = mask.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            m |= np.roll(np.roll(mask, dy, 0), dx, 1)
    return m


def graffiti(name, text, fill, line, size=16, w=96, h=36, rng=RNG):
    """Тег: товсті літери + контур + тінь + патьоки фарби. 32 тексел/м → w×h ≈ 3×1.1 м."""
    font = ImageFont.truetype(FONT, size)
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    tw = d.textlength(text, font=font)
    d.text(((w - tw) / 2, (h - size) / 2 - 2), text, font=font, fill=255)
    m = np.array(im) > 100
    # нерівна «розпилена» товщина
    m = m | (_dilate(m, 1) & (rng.random(m.shape) < 0.35))
    outl = _dilate(m, 1) & ~m
    shadow = np.roll(np.roll(_dilate(m, 1), 2, 0), 2, 1) & ~_dilate(m, 1)
    rgba = np.zeros((h, w, 4), np.uint8)
    fc = np.array([int(fill[i:i + 2], 16) for i in (1, 3, 5)])
    lc = np.array([int(line[i:i + 2], 16) for i in (1, 3, 5)])
    shade = (np.arange(h)[:, None] / h) * 0.35          # фарба темніша донизу
    paint = fc[None, None, :] * (1 - np.broadcast_to(shade, (h, w))[..., None])
    rgba[m, :3] = paint[m].astype(np.uint8)
    rgba[m, 3] = 235
    rgba[outl, :3] = lc
    rgba[outl, 3] = 230
    rgba[shadow, :3] = 10
    rgba[shadow, 3] = 120
    # патьоки
    ys, xs = np.nonzero(m)
    for _ in range(max(3, len(xs) // 60)):
        k = rng.integers(0, len(xs))
        x, y = xs[k], ys[k]
        L = int(rng.integers(3, 9))
        for i in range(L):
            if y + i < h:
                rgba[y + i, x, :3] = fc * 0.7
                rgba[y + i, x, 3] = int(220 * (1 - i / L))
    save_rgba(name, Image.fromarray(rgba, "RGBA"))


def symbol_halo(name, w=40, h=40):
    """Перекреслений німб — знак тих, хто проти Церкви."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((6, 6, w - 7, h - 7), outline=(230, 200, 90, 235), width=3)
    d.ellipse((12, 12, w - 13, h - 13), outline=(230, 200, 90, 120), width=1)
    d.line((5, h - 6, w - 6, 5), fill=(210, 40, 50, 240), width=4)
    save_rgba(name, im)


def symbol_fox(name, w=36, h=36):
    """Голова лиса (знак «Тихих» / Рейна)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = (240, 130, 50, 235)
    d.polygon([(6, 4), (14, 14), (22, 14), (30, 4), (30, 18), (18, 32), (6, 18)], fill=c)
    d.polygon([(11, 20), (18, 28), (25, 20), (18, 22)], fill=(250, 240, 230, 235))
    d.point([(13, 18), (23, 18)], fill=(20, 20, 20, 255))
    save_rgba(name, im)


def poster(name, rng=RNG, w=24, h=34):
    """Плакат Церкви: пергамент, золотий німб, рядки «тексту», надірваний кут, бруд."""
    rgba = np.zeros((h, w, 4), np.uint8)
    base = np.array([196, 178, 140]) * (0.75 + 0.15 * noise(h, w, 3)[..., None].clip(-1, 1))
    rgba[..., :3] = base.clip(0, 255)
    rgba[..., 3] = 235
    im = Image.fromarray(rgba, "RGBA")
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w - 1, h - 1), outline=(120, 90, 40, 240))
    d.ellipse((w / 2 - 6, 4, w / 2 + 6, 16), outline=(200, 150, 30, 255), width=2)
    d.rectangle((w / 2 - 1, 7, w / 2, 13), fill=(200, 150, 30, 255))
    for i in range(5):
        y = 20 + i * 2.5
        d.line((3, y, w - 4 - rng.integers(0, 6), y), fill=(70, 55, 40, 230))
    a = np.array(im)
    # надірваний кут і плями бруду
    for y in range(h):
        for x in range(w):
            if x + (h - y) < 7 + rng.integers(0, 3):
                a[y, x, 3] = 0
    dirt = noise(h, w, 2.5) > 0.9
    a[dirt, :3] = (a[dirt, :3] * 0.55).astype(np.uint8)
    save_rgba(name, Image.fromarray(a, "RGBA"))


def chainlink(name, s=32):
    """Сітка-рабиця (безшовна, з прозорістю): ромби з дроту."""
    a = np.zeros((s, s, 4), np.uint8)
    for y in range(s):
        for x in range(s):
            if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                a[y, x] = (150, 155, 165, 255)
    save_rgba(name, Image.fromarray(a, "RGBA"))


def decals():
    graffiti("graf_metis", "METIS", "#e8459a", "#1b0d18")
    graffiti("graf_shift", "SHIFT", "#3fd8e8", "#0a1a20", size=16)
    graffiti("graf_nograce", "NO GRACE", "#f0d040", "#241a05", size=16, w=150, h=36)
    graffiti("graf_free", "FREE THEM", "#7dff9a", "#0b2010", size=16, w=168, h=36)
    symbol_halo("graf_halo")
    symbol_fox("graf_fox")
    poster("poster_1", np.random.default_rng(5))
    poster("poster_2", np.random.default_rng(9))
    chainlink("chainlink")


if __name__ == "__main__":
    for fn in (asphalt, concrete, brick, metal, wood, rust, tiles, pole_metal, pole_wood, decals):
        fn()
