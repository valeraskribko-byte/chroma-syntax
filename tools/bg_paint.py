"""Процедурні фони локацій (art/bg/scene_<name>.png) — коли ШІ-генерація недоступна.

Кожен фон — кінематографічний «матовий живопис» шарами, як у 2.5D-платформерах:
небо з м'яким сяйвом → далекий силует міста у світлому серпанку → середній план локації
(свої форми: халупи, крани, звалище, вода...) → темний ближній план. Далі = світліше й
забарвленіше (повітряна перспектива), ближче = темніше й контрастніше. Вогні мають ореол.

    python tools/bg_paint.py            # усі
    python tools/bg_paint.py canal      # один
"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 3136, 1344
GROUND = int(H * 0.94)   # низ панорами ховається під тротуаром


def rgb(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


class Painter:
    def __init__(self, seed, sky_top, sky_glow, haze, glow_x=0.5, glow_y=0.55, glow_r=0.6):
        self.r = random.Random(seed)
        self.haze = rgb(haze)
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        t = (yy / H)[..., None]
        top, gl = rgb(sky_top), rgb(sky_glow)
        img = top * (1 - t) ** 1.6 + gl * 0.55 * (1 - (1 - t) ** 1.6)
        d = np.sqrt(((xx - W * glow_x) / (W * glow_r)) ** 2 + ((yy - H * glow_y) / (H * glow_r * 0.9)) ** 2)
        img = img + gl[None, None, :] * np.clip(1 - d, 0, 1)[..., None] ** 2 * 1.1
        self.img = np.clip(img, 0, 1.5)
        self.lights = Image.new('RGB', (W, H))   # вогні — окремо, потім з ореолом

    # силует шару: маска (L) і колір; depth 0 = найдальший (світлий серпанок), 1 = ближній (темний)
    def layer(self, mask: Image.Image, base, depth, blur=0.0):
        if blur:
            mask = mask.filter(ImageFilter.GaussianBlur(blur))
        m = np.asarray(mask, np.float32)[..., None] / 255.0
        col = rgb(base) if isinstance(base, str) else base
        hz = 0.82 * (1 - depth) ** 1.3
        c = col * (1 - hz) + self.haze * hz
        # серпанок густішає донизу шару (туман лежить низько)
        yy = np.linspace(0, 1, H, dtype=np.float32)[:, None, None]
        c = c * (1 - 0.25 * (1 - depth) * yy) + self.haze * 0.25 * (1 - depth) * yy
        self.img = self.img * (1 - m) + c * m

    def light(self, xy, r, col, a=1.0):
        d = ImageDraw.Draw(self.lights)
        c = tuple(int(255 * min(1, v * a)) for v in rgb(col))
        x, y = xy
        d.ellipse([x - r, y - r, x + r, y + r], fill=c)

    def rect_light(self, box, col, a=1.0):
        d = ImageDraw.Draw(self.lights)
        d.rectangle(box, fill=tuple(int(255 * min(1, v * a)) for v in rgb(col)))

    def windows(self, box, col, density=0.3, size=(6, 9), gap=(16, 22), a=0.8, depth=0.5):
        x0, y0, x1, y1 = box
        for y in range(int(y0) + 10, int(y1) - 10, gap[1]):
            for x in range(int(x0) + 6, int(x1) - 6, gap[0]):
                if self.r.random() < density:
                    self.rect_light([x, y, x + size[0], y + size[1]], col, a * (0.45 + 0.55 * depth) * self.r.uniform(0.5, 1))

    def finish(self, path, rain=False, grain=0.025):
        L = np.asarray(self.lights, np.float32) / 255.0
        halo = np.asarray(self.lights.filter(ImageFilter.GaussianBlur(14)), np.float32) / 255.0
        wide = np.asarray(self.lights.filter(ImageFilter.GaussianBlur(60)), np.float32) / 255.0
        img = self.img + L + halo * 1.4 + wide * 1.2
        if rain:
            rl = Image.new('L', (W, H))
            d = ImageDraw.Draw(rl)
            for _ in range(2600):
                x, y = self.r.uniform(0, W), self.r.uniform(0, H)
                ln = self.r.uniform(20, 60)
                d.line([x, y, x - ln * 0.12, y + ln], fill=int(self.r.uniform(25, 70)), width=1)
            img = img + (np.asarray(rl, np.float32)[..., None] / 255.0) * (self.haze * 1.6 + 0.1)
        img = img + np.random.default_rng(1).normal(0, grain, img.shape).astype(np.float32)
        img = 1 - np.exp(-img * 1.25)   # м'який тонмапінг: яскраве не «рве»
        Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(path)
        print('saved', path)


def mask():
    return Image.new('L', (W, H))


def skyline(p, depth, y_base, hmin, hmax, wmin, wmax, col, win=None, density=0.25, spires=0.1):
    m = mask(); d = ImageDraw.Draw(m)
    boxes = []
    x = -20
    while x < W + 20:
        w = p.r.uniform(wmin, wmax); h = p.r.uniform(hmin, hmax)
        d.rectangle([x, y_base - h, x + w, H], fill=255)
        if p.r.random() < spires:
            d.polygon([(x + w * 0.3, y_base - h), (x + w * 0.5, y_base - h - h * 0.35), (x + w * 0.7, y_base - h)], fill=255)
        boxes.append((x, y_base - h, x + w, y_base))
        x += w + p.r.uniform(0, wmin * 0.3)
    p.layer(m, col, depth, blur=1.5 * (1 - depth))
    if win:
        for b in boxes:
            p.windows(b, win, density, depth=depth, size=(max(2, int(6 * depth + 2)),) * 1 + (max(3, int(9 * depth + 3)),), gap=(int(10 + 10 * depth), int(14 + 12 * depth)))
    return boxes


def cathedral(p, cx, base, scale, col, depth, glow):
    m = mask(); d = ImageDraw.Draw(m)
    s = scale
    d.rectangle([cx - 120 * s, base - 380 * s, cx + 120 * s, H], fill=255)
    for k in (-1, 1):
        d.rectangle([cx + k * 150 * s - 40 * s, base - 520 * s, cx + k * 150 * s + 40 * s, H], fill=255)
        d.polygon([(cx + k * 150 * s - 40 * s, base - 520 * s), (cx + k * 150 * s, base - 700 * s), (cx + k * 150 * s + 40 * s, base - 520 * s)], fill=255)
    d.polygon([(cx - 60 * s, base - 380 * s), (cx, base - 900 * s), (cx + 60 * s, base - 380 * s)], fill=255)
    p.layer(m, col, depth, blur=2)
    p.light((cx, base - 560 * s), 26 * s, glow, 0.9)
    for k in range(-2, 3):
        p.rect_light([cx + k * 40 * s - 8 * s, base - 300 * s, cx + k * 40 * s + 8 * s, base - 160 * s], glow, 0.55)


def ground(p, col='#07070a', depth=1.0):
    m = mask(); ImageDraw.Draw(m).rectangle([0, GROUND - 6, W, H], fill=255)
    p.layer(m, col, depth)


# ------------------------------------------------------------------ локації
def slums(path):
    p = Painter(11, '#120a08', '#ff7a2a', '#7a3a1c', 0.62, 0.5, 0.55)
    skyline(p, 0.0, GROUND - 260, 250, 620, 60, 160, '#3a2018', '#ffb070', 0.08)
    cathedral(p, W * 0.62, GROUND - 240, 1.0, '#2a160e', 0.15, '#ffd890')
    # гора халуп: шари ящиків, що громадяться до центру
    for layer_i, (dep, hgt) in enumerate([(0.45, 520), (0.7, 380), (0.9, 230)]):
        m = mask(); d = ImageDraw.Draw(m)
        boxes = []
        x = -40
        while x < W + 40:
            hill = hgt * (0.55 + 0.45 * math.sin(x / W * math.pi * (1.3 + layer_i * 0.4) + layer_i))
            y = GROUND
            while y > GROUND - hill:
                w = p.r.uniform(50, 120) * (0.7 + dep * 0.5); h = p.r.uniform(30, 55) * (0.7 + dep * 0.5)
                dx = p.r.uniform(-15, 15)
                d.rectangle([x + dx, y - h, x + dx + w, y], fill=255)
                d.polygon([(x + dx - 6, y - h), (x + dx + w + 6, y - h - p.r.uniform(-8, 10)), (x + dx + w + 6, y - h + 4), (x + dx - 6, y - h + 6)], fill=255)
                boxes.append((x + dx, y - h, x + dx + w, y))
                y -= h * p.r.uniform(0.85, 1.0)
            x += p.r.uniform(40, 90) * (0.7 + dep * 0.5)
        p.layer(m, ['#2a1a12', '#1a100c', '#0c0807'][layer_i], dep, blur=1.0 - dep)
        for b in boxes:
            if p.r.random() < 0.18:
                cx_, cy_ = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
                p.rect_light([cx_ - 5, cy_ - 4, cx_ + 5, cy_ + 5], '#ffb060', 0.5 + 0.4 * dep)
        for _ in range(int(14 * dep)):   # вогнища
            x = p.r.uniform(0, W)
            p.light((x, GROUND - p.r.uniform(10, hgt * 0.8)), p.r.uniform(5, 10), '#ff8a30', 0.9)
    ground(p, '#0a0706')
    p.finish(path, rain=False)


def neon_strip(path):
    p = Painter(12, '#120616', '#ff3aa0', '#6a2050', 0.5, 0.45, 0.55)
    skyline(p, 0.0, GROUND - 200, 400, 900, 80, 180, '#301030', '#ff9ad0', 0.1)
    boxes = skyline(p, 0.55, GROUND, 380, 820, 110, 220, '#1a0a1c', '#ffd0a0', 0.18)
    neon = ['#ff3aa0', '#30f0e0', '#a060ff', '#ffcf4a', '#ff5a30']
    for b in boxes:
        for _ in range(p.r.randint(1, 4)):
            c = p.r.choice(neon)
            x = p.r.uniform(b[0] + 8, b[2] - 20)
            y = p.r.uniform(b[1] + 30, GROUND - 200)
            if p.r.random() < 0.6:
                p.rect_light([x, y, x + 9, y + p.r.uniform(90, 260)], c, 0.95)     # вертикальна вивіска
            else:
                p.rect_light([x, y, x + p.r.uniform(60, 140), y + 8], c, 0.95)
    bx = W * 0.58
    p.rect_light([bx, GROUND - 760, bx + 420, GROUND - 520], '#ff5ab4', 0.55)            # білборд
    p.rect_light([bx + 20, GROUND - 740, bx + 400, GROUND - 540], '#ffb0e0', 0.35)
    skyline(p, 0.95, GROUND, 120, 260, 140, 300, '#07040a', '#ff6ab0', 0.1)
    ground(p, '#060408')
    p.finish(path, rain=True)


def market(path):
    p = Painter(13, '#140a10', '#ff8a6a', '#6a3038', 0.45, 0.5, 0.55)
    skyline(p, 0.0, GROUND - 250, 300, 600, 90, 200, '#3a2024', '#ffc0a0', 0.08)
    # купол церкви
    m = mask(); d = ImageDraw.Draw(m)
    cx = W * 0.4
    d.ellipse([cx - 230, GROUND - 900, cx + 230, GROUND - 440], fill=255)
    d.rectangle([cx - 250, GROUND - 680, cx + 250, H], fill=255)
    d.rectangle([cx - 10, GROUND - 1010, cx + 10, GROUND - 880], fill=255)
    p.layer(m, '#2a3a34', 0.3, blur=1.5)
    p.light((cx, GROUND - 1015), 10, '#ffe0a0', 0.8)
    # аркада з арками
    m = mask(); d = ImageDraw.Draw(m)
    d.rectangle([0, GROUND - 420, W, H], fill=255)
    m2 = mask(); d2 = ImageDraw.Draw(m2)
    for x in range(0, W, 170):
        d2.rectangle([x + 30, GROUND - 330, x + 140, GROUND], fill=255)
        d2.ellipse([x + 30, GROUND - 385, x + 140, GROUND - 275], fill=255)
    m = Image.fromarray(np.clip(np.asarray(m, np.int16) - np.asarray(m2, np.int16), 0, 255).astype(np.uint8))
    p.layer(m, '#2a1a1c', 0.55, blur=0.8)
    for x in range(0, W, 170):
        p.rect_light([x + 50, GROUND - 300, x + 120, GROUND - 120], '#ffb070', 0.18)
    # ятки з тентами
    cols = ['#5a1a20', '#1a4a50', '#5a4a18']
    m = mask(); d = ImageDraw.Draw(m)
    x = -30
    while x < W:
        w = p.r.uniform(160, 260); top = GROUND - p.r.uniform(170, 230)
        d.polygon([(x, top + 40), (x + w * 0.5, top), (x + w, top + 40), (x + w, top + 60), (x, top + 60)], fill=255)
        d.rectangle([x + 8, top + 60, x + 14, GROUND], fill=255)
        d.rectangle([x + w - 14, top + 60, x + w - 8, GROUND], fill=255)
        d.rectangle([x + 20, GROUND - 70, x + w - 20, GROUND], fill=255)
        p.rect_light([x + 20, top + 64, x + w - 20, GROUND - 74], '#ffa060', 0.12)
        x += w + p.r.uniform(10, 40)
    p.layer(m, '#120a0a', 0.9)
    # гірлянди
    for k in range(9):
        x0 = p.r.uniform(-100, W); span = p.r.uniform(400, 800); y0 = GROUND - p.r.uniform(380, 560)
        for i in range(26):
            t = i / 25
            p.light((x0 + span * t, y0 + 70 * 4 * t * (1 - t)), 4, p.r.choice(['#ffcf6a', '#ff6ab0', '#ffe0a0']), 0.9)
    ground(p)
    p.finish(path)


def construction(path):
    p = Painter(14, '#140a06', '#ff7a2a', '#8a4a20', 0.66, 0.62, 0.5)
    p.light((W * 0.66, H * 0.6), 70, '#ffd090', 1.0)   # низьке сонце в смозі
    skyline(p, 0.0, GROUND - 160, 200, 520, 70, 160, '#5a3018', None)
    # каркас мегабуду: поверхи-плити й колони
    m = mask(); d = ImageDraw.Draw(m)
    x0, x1, top = W * 0.08, W * 0.52, GROUND - 1050
    for y in range(int(top), GROUND, 70):
        d.rectangle([x0, y, x1 - (y - top) * 0.0, y + 10], fill=255)
    for x in np.arange(x0, x1, 90):
        d.rectangle([x, top + p.r.uniform(0, 160), x + 10, GROUND], fill=255)
    p.layer(m, '#20140c', 0.5, blur=0.6)
    p.windows((x0, top, x1, GROUND), '#ffe0a0', 0.04, depth=0.5)
    # крани
    for cx, h, jib in ((W * 0.6, 1150, 700), (W * 0.86, 900, -520)):
        m = mask(); d = ImageDraw.Draw(m)
        d.rectangle([cx - 16, GROUND - h, cx + 16, H], fill=255)
        for y in range(int(GROUND - h), GROUND, 40):
            d.line([cx - 16, y, cx + 16, y + 40], fill=255, width=3)
        jx = cx + jib
        d.rectangle([min(cx, jx) - 60, GROUND - h - 30, max(cx, jx) + 60, GROUND - h], fill=255)
        d.line([cx, GROUND - h - 120, jx, GROUND - h - 30], fill=255, width=4)
        d.rectangle([cx - 8, GROUND - h - 120, cx + 8, GROUND - h], fill=255)
        d.line([jx * 0.6 + cx * 0.4, GROUND - h, jx * 0.6 + cx * 0.4, GROUND - h + 380], fill=255, width=2)
        p.layer(m, '#120a06', 0.75)
        p.light((cx, GROUND - h - 124), 6, '#ff3020', 1.0)
    # риштування з сіткою
    m = mask(); d = ImageDraw.Draw(m)
    for x in np.arange(0, W, 60):
        d.rectangle([x, GROUND - 420, x + 4, GROUND], fill=255)
    for y in range(GROUND - 420, GROUND, 70):
        d.rectangle([0, y, W, y + 5], fill=255)
    p.layer(m, '#0a0806', 0.92)
    for _ in range(8):
        x = p.r.uniform(0, W)
        p.light((x, GROUND - p.r.uniform(300, 500)), 9, '#fff4d0', 0.9)
    ground(p, '#0a0705')
    p.finish(path)


def canal(path):
    p = Painter(15, '#060a14', '#4aa0ff', '#203a5a', 0.5, 0.42, 0.6)
    water = int(H * 0.62)
    skyline(p, 0.0, water - 140, 380, 820, 70, 160, '#1a2a44', '#a0d0ff', 0.1)
    boxes = skyline(p, 0.5, water, 160, 380, 120, 260, '#101824', '#ffc070', 0.3, spires=0.2)
    # набережна
    m = mask(); ImageDraw.Draw(m).rectangle([0, water - 24, W, water + 6], fill=255)
    p.layer(m, '#0c1018', 0.6)
    # арковий міст
    m = mask(); d = ImageDraw.Draw(m)
    bx0, bx1 = W * 0.18, W * 0.5
    d.rectangle([bx0, water - 120, bx1, water - 96], fill=255)
    for k in range(4):
        ax = bx0 + (bx1 - bx0) * k / 3
        d.rectangle([ax - 14, water - 100, ax + 14, water + 10], fill=255)
    p.layer(m, '#0a0e16', 0.7)
    for k in range(9):
        p.light((bx0 + (bx1 - bx0) * k / 8, water - 132), 5, '#ffd090', 0.9)
    # вода: віддзеркалення верхньої частини, темніше, з брижами
    top = p.img[water - (H - water):water][::-1].copy()
    L = np.asarray(p.lights, np.float32)[water - (H - water):water][::-1] / 255.0
    refl = top * 0.28 + L * 0.5
    rows = refl.shape[0]
    for y in range(rows):
        sh = int(8 * math.sin(y * 0.35) + 4 * math.sin(y * 1.7))
        refl[y] = np.roll(refl[y], sh, axis=0) * (1 - y / rows * 0.6)
    p.img[water:water + rows] = refl + rgb('#03060c') * 0.6
    # світлові доріжки
    for b in boxes[::3]:
        x = (b[0] + b[2]) / 2
        for y in range(water + 10, H, 9):
            if p.r.random() < 0.6:
                w = p.r.uniform(6, 30) * (1 - (y - water) / (H - water)) + 3
                p.rect_light([x - w, y, x + w, y + 2], '#ffb060', 0.35)
    p.finish(path, grain=0.02)


def junkyard(path):
    p = Painter(16, '#120806', '#ff6a2a', '#6a3418', 0.75, 0.5, 0.5)
    skyline(p, 0.0, GROUND - 200, 120, 300, 80, 200, '#3a2014', None)
    # нафтопереробка з факелами
    m = mask(); d = ImageDraw.Draw(m)
    for k in range(6):
        x = W * 0.62 + k * 110
        hgt = p.r.uniform(380, 640)
        d.rectangle([x, GROUND - 180 - hgt, x + 22, H], fill=255)
        if k % 2 == 0:
            p.light((x + 11, GROUND - 200 - hgt), 18, '#ffa040', 1.0)
            p.light((x + 11, GROUND - 230 - hgt), 10, '#ffe0a0', 1.0)
    d.rectangle([W * 0.6, GROUND - 360, W * 0.95, H], fill=255)
    p.layer(m, '#2a160c', 0.3)
    p.windows((W * 0.6, GROUND - 360, W * 0.95, GROUND), '#ffb060', 0.12, depth=0.3)
    # гори брухту (купи з випадкових коробок-машин)
    for dep, hgt, col in ((0.5, 520, '#24140c'), (0.75, 360, '#160c08'), (0.95, 200, '#080605')):
        m = mask(); d = ImageDraw.Draw(m)
        for _ in range(int(900 * dep)):
            x = p.r.uniform(-50, W + 50)
            envelope = hgt * (0.5 + 0.5 * math.sin(x / W * 5.0 + dep * 7)) ** 1.5
            y = GROUND - p.r.uniform(0, envelope)
            w, h = p.r.uniform(40, 110) * (0.6 + dep * 0.5), p.r.uniform(18, 40) * (0.6 + dep * 0.5)
            a = p.r.uniform(-0.4, 0.4)
            pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
            d.polygon([(x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a)) for px, py in pts], fill=255)
        p.layer(m, col, dep, blur=0.8 * (1 - dep))
    # кран-магніт
    m = mask(); d = ImageDraw.Draw(m)
    cx = W * 0.3
    d.rectangle([cx - 20, GROUND - 700, cx + 20, H], fill=255)
    d.line([cx, GROUND - 700, cx + 480, GROUND - 820], fill=255, width=22)
    d.line([cx + 470, GROUND - 815, cx + 470, GROUND - 560], fill=255, width=3)
    d.ellipse([cx + 420, GROUND - 590, cx + 520, GROUND - 540], fill=255)
    p.layer(m, '#0c0806', 0.85)
    for _ in range(6):
        p.light((p.r.uniform(0, W * 0.55), GROUND - p.r.uniform(20, 120)), 8, '#ff8030', 0.8)
    ground(p, '#080605')
    p.finish(path)


def rooftop(path):
    p = Painter(17, '#1a0610', '#ff4a5a', '#7a2a3a', 0.55, 0.62, 0.65)
    # хмари, підсвічені знизу
    cl = mask(); d = ImageDraw.Draw(cl)
    for _ in range(140):
        x, y = p.r.uniform(-200, W), p.r.uniform(0, H * 0.45)
        rx, ry = p.r.uniform(120, 420), p.r.uniform(30, 90)
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=int(p.r.uniform(60, 140)))
    cl = cl.filter(ImageFilter.GaussianBlur(30))
    c = np.asarray(cl, np.float32)[..., None] / 255.0
    p.img = p.img * (1 - c * 0.6) + rgb('#ff7a7a') * c * 0.5
    skyline(p, 0.0, GROUND - 300, 220, 560, 70, 170, '#5a2030', '#ffb0b0', 0.12, spires=0.3)
    skyline(p, 0.35, GROUND - 200, 80, 220, 120, 260, '#2a1018', '#ffc080', 0.15)
    # дахи з баштами й антенами
    m = mask(); d = ImageDraw.Draw(m)
    x = -40
    while x < W:
        w = p.r.uniform(200, 420); h = p.r.uniform(40, 160)
        d.rectangle([x, GROUND - h, x + w, H], fill=255)
        r = p.r.random()
        if r < 0.3:
            tx = x + w * 0.5
            d.rectangle([tx - 50, GROUND - h - 50, tx - 44, GROUND - h], fill=255)
            d.rectangle([tx + 44, GROUND - h - 50, tx + 50, GROUND - h], fill=255)
            d.rectangle([tx - 55, GROUND - h - 140, tx + 55, GROUND - h - 50], fill=255)
            d.polygon([(tx - 60, GROUND - h - 140), (tx, GROUND - h - 175), (tx + 60, GROUND - h - 140)], fill=255)
        elif r < 0.6:
            ax = x + p.r.uniform(20, w - 20)
            d.rectangle([ax, GROUND - h - 220, ax + 4, GROUND - h], fill=255)
            p.light((ax + 2, GROUND - h - 222), 4, '#ff2020', 1.0)
        else:
            d.rectangle([x + 30, GROUND - h - 60, x + 60, GROUND - h], fill=255)   # димар
        x += w + p.r.uniform(0, 40)
    p.layer(m, '#0c0608', 0.85)
    ground(p, '#080506')
    p.finish(path)


def depot(path):
    p = Painter(18, '#120c06', '#ffa040', '#6a4a24', 0.4, 0.5, 0.6)
    skyline(p, 0.0, GROUND - 240, 280, 620, 80, 180, '#3a2a18', '#ffd0a0', 0.08)
    # цехи депо з арковими вікнами
    m = mask(); d = ImageDraw.Draw(m)
    for hx in (W * 0.05, W * 0.55):
        d.rectangle([hx, GROUND - 420, hx + W * 0.38, H], fill=255)
        d.polygon([(hx - 10, GROUND - 420), (hx + W * 0.19, GROUND - 520), (hx + W * 0.38 + 10, GROUND - 420)], fill=255)
    p.layer(m, '#20160e', 0.5)
    for hx in (W * 0.05, W * 0.55):
        for k in range(9):
            wx = hx + 40 + k * (W * 0.38 - 80) / 8
            p.rect_light([wx - 22, GROUND - 330, wx + 22, GROUND - 160], '#ffc070', 0.45)
            p.light((wx, GROUND - 330), 22, '#ffc070', 0.45)
    # трамваї
    m = mask(); d = ImageDraw.Draw(m)
    x = 20
    while x < W:
        w = p.r.uniform(320, 460)
        d.rounded_rectangle([x, GROUND - 150, x + w, GROUND - 20], radius=18, fill=255)
        for k in range(int(w / 50)):
            p.rect_light([x + 20 + k * 50, GROUND - 130, x + 50 + k * 50, GROUND - 95], '#ffd9a0', 0.55)
        x += w + p.r.uniform(60, 200)
    p.layer(m, '#140c08', 0.8)
    # контактна мережа й щогли прожекторів
    d = ImageDraw.Draw(m := mask())
    for gx in np.arange(0, W, 380):
        d.rectangle([gx, GROUND - 330, gx + 10, H], fill=255)
        d.rectangle([gx - 120, GROUND - 330, gx + 130, GROUND - 320], fill=255)
    for y in (GROUND - 300, GROUND - 270):
        d.line([0, y, W, y], fill=255, width=2)
    for mx in (W * 0.3, W * 0.78):
        d.rectangle([mx, GROUND - 900, mx + 14, H], fill=255)
        p.light((mx + 7, GROUND - 905), 16, '#fff0c0', 1.0)
    p.layer(m, '#080604', 0.95)
    ground(p, '#080604')
    p.finish(path)


SCENES = {"slums": slums, "neon_strip": neon_strip, "market": market, "construction": construction,
          "canal": canal, "junkyard": junkyard, "rooftop": rooftop, "depot": depot}

if __name__ == '__main__':
    names = sys.argv[1:] or list(SCENES)
    for n in names:
        SCENES[n](f'art/bg/scene_{n}.png')
