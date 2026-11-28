"""Олівцевий план-розріз великої локації «Тюрма» (ярус 1). 1 px ескізу = 2 px світу гри.

    python tools/sketch_prison_map.py → art/source/concept/prison_map.png
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 2600, 1250
r = random.Random(11)
F = ImageFont.truetype('C:/Windows/Fonts/arial.ttf', 20)
FS = ImageFont.truetype('C:/Windows/Fonts/arial.ttf', 15)
img = Image.new('L', (W, H), 236)
d = ImageDraw.Draw(img)
acc = Image.new('RGBA', (W, H), (0, 0, 0, 0))
da = ImageDraw.Draw(acc)


def pen(x0, y0, x1, y1, tone=60, strokes=2, jit=1.4, w=1):
	for _ in range(strokes):
		n = max(2, int(math.hypot(x1 - x0, y1 - y0) / 22))
		pts = [(x0 + (x1 - x0) * i / n + r.uniform(-jit, jit), y0 + (y1 - y0) * i / n + r.uniform(-jit, jit)) for i in range(n + 1)]
		d.line(pts, fill=max(0, tone + r.randint(-12, 22)), width=w)


def box(x0, y0, x1, y1, tone=50, w=1):
	pen(x0, y0, x1, y0, tone, 2, 1.4, w); pen(x1, y0, x1, y1, tone, 2, 1.4, w); pen(x1, y1, x0, y1, tone, 2, 1.4, w); pen(x0, y1, x0, y0, tone, 2, 1.4, w)


def hatch(x0, y0, x1, y1, step=8, tone=160):
	for k in range(int(x0 - (y1 - y0)), int(x1), step):
		a = max(x0, k); b = min(x1, k + (y1 - y0))
		if b > a:
			pen(a, y1 - (a - k), b, y1 - (b - k), tone, 1, 0.7)


def slab(x0, x1, y, t=14):   # плита поверху (камінь)
	box(x0, y, x1, y + t, 40, 2); hatch(x0, y, x1, y + t, 6, 120)


def label(x, y, s, big=False):
	d.text((x, y), s, fill=45, font=F if big else FS)


def cells(x0, y_floor, n, h=150, wd=110, tag=None):
	for i in range(n):
		cx = x0 + i * (wd + 20) + wd / 2
		top = y_floor - h
		pp = [(cx - math.cos(math.pi * k / 16) * wd / 2, top + wd / 2 - math.sin(math.pi * k / 16) * wd / 2) for k in range(17)]
		d.line(pp, fill=40, width=2)
		pen(cx - wd / 2, top + wd / 2, cx - wd / 2, y_floor, 40, 2, 1, 2); pen(cx + wd / 2, top + wd / 2, cx + wd / 2, y_floor, 40, 2, 1, 2)
		hatch(cx - wd / 2 + 3, top + wd / 2, cx + wd / 2 - 3, y_floor, 6, 150)
		for bx in range(int(cx - wd / 2 + 10), int(cx + wd / 2), 13):
			pen(bx, top + wd / 2 - 20 * math.cos((bx - cx) / wd * math.pi) + 6, bx, y_floor, 25, 1, 0.6, 2)
		da.ellipse([cx + wd / 2 - 12, y_floor - 75, cx + wd / 2 - 4, y_floor - 67], fill=(255, 60, 40, 220))   # електрозамок
		if tag and i in tag:
			label(cx - 40, top - 22, tag[i])


def stairs(x0, y_bot, x1, y_top, steps=10):
	for i in range(steps):
		x = x0 + (x1 - x0) * i / steps; y = y_bot - (y_bot - y_top) * (i + 1) / steps
		pen(x, y, x + (x1 - x0) / steps, y, 40, 1); pen(x, y, x, y + (y_bot - y_top) / steps, 40, 1)
	pen(x0, y_bot, x1, y_top, 90, 1)


def socket(x, y):
	box(x - 9, y - 12, x + 9, y + 12, 30)
	da.rectangle([x - 6, y - 8, x + 6, y + 8], fill=(80, 220, 255, 150))
	label(x - 22, y + 16, "розетка")


def trace(x, y):   # електричний слід сестри
	da.ellipse([x - 26, y - 26, x + 26, y + 26], fill=(80, 220, 255, 70))
	for _ in range(7):
		x0, y0 = x + r.uniform(-15, 15), y + r.uniform(-15, 15); pts = [(x0, y0)]
		for _ in range(4):
			x0 += r.uniform(-16, 16); y0 += r.uniform(-16, 16); pts.append((x0, y0))
		da.line(pts, fill=(140, 235, 255, 210), width=2)


def person(x, y, tone=30, s=1.0):
	d.ellipse([x - 9 * s, y - 64 * s, x + 9 * s, y - 46 * s], outline=tone, width=2)
	pen(x, y - 46 * s, x, y - 20 * s, tone, 2, 0.6, 2); pen(x, y - 20 * s, x - 9 * s, y, tone, 1, 0.6, 2); pen(x, y - 20 * s, x + 9 * s, y, tone, 1, 0.6, 2)


# ---------------- каркас: 3 поверхи + підвал (поверхи: y 330 / 650 / 960, підвал 1150)
Y3, Y2, Y1, YB = 340, 660, 970, 1160
pen(20, 60, W - 20, 60, 30, 3, 1.2, 3)                  # дах
pen(20, 60, 20, YB + 40, 30, 3, 1.2, 3); pen(W - 20, 60, W - 20, YB + 40, 30, 3, 1.2, 3)
for y, a, b in ((Y3, 20, 1700), (Y2, 20, 2050), (Y1, 20, W - 20)):
	slab(a, b, y)
slab(20, W - 20, YB)
# кабелі під кожною стелею (техніка — як на верхньому ярусі)
for y in (80, Y3 + 22, Y2 + 22, Y1 + 22):
	for k in range(3):
		pts = [(x, y + k * 7 + 5 * math.sin(x / 160 + k)) for x in range(20, W - 20, 40)]
		d.line(pts, fill=40 + k * 15, width=2)

# ---------------- ПОВЕРХ 1 (низ): блок камер Рейна — 2 яруси галерей
label(500, Y1 - 120, "БЛОК КАМЕР «А»", True); label(500, Y1 - 95, "дві галереї, 6 камер")
cells(60, Y1, 3, h=140, tag={0: "РЕЙН (старт)", 1: "БРАТ ОВЕН", 2: ""})
slab(40, 470, Y1 - 165, 8)                              # галерея над камерами
for x in range(40, 470, 30):
	pen(x, Y1 - 165, x, Y1 - 195, 60, 1)
pen(40, Y1 - 195, 470, Y1 - 195, 60, 2)
cells(60, Y1 - 165, 3, h=125, tag={0: "", 1: "КАМЕРА СЕСТРИ", 2: "виламана"})
trace(205, Y1 - 240)
label(150, Y1 - 330 + 40, "")
stairs(480, Y1, 600, Y1 - 165)
label(470, Y1 - 210, "сходи на галерею")
# коридор поверху 1 → майстерня з робітником
label(640, Y2 + 40, "МАЙСТЕРНЯ", True)
box(700, Y1 - 120, 760, Y1, 40); hatch(700, Y1 - 120, 760, Y1, 6)          # щит
person(800, Y1, 30); label(770, Y1 - 160, "робітник лагодить щит (стелс → оглушити)")
socket(900, Y1 - 60)
# пральня з прибиральником
label(1000, Y2 + 40, "ПРАЛЬНЯ", True)
for x in (1020, 1100, 1180):
	d.ellipse([x, Y1 - 70, x + 60, Y1 - 10], outline=40, width=2); box(x - 5, Y1 - 80, x + 65, Y1, 50)
person(1290, Y1, 30); pen(1300, Y1 - 25, 1330, Y1, 40, 1, 0.5, 2); label(1250, Y1 - 160, "прибиральник з мопом")
# вентиляційна шахта — лише для зайця (малий розмір)
box(1380, Y1 - 28, 1700, Y1 - 6, 30); hatch(1380, Y1 - 28, 1700, Y1 - 6, 5, 110)
label(1400, Y1 - 60, "низька вентшахта — пролізе тільки заєць")
# генераторна зала (на два поверхи) — вибух на старті, гул «бога в реакторі»
label(1780, Y1 - 300, "ГЕНЕРАТОРНА ЗАЛА", True)
box(1800, Y1 - 260, 2050, Y1, 25, 2); hatch(1800, Y1 - 260, 2050, Y1, 5, 110)
for k in range(4):
	pen(1830 + k * 60, Y1 - 260, 1830 + k * 60, Y2 + 30, 35, 2, 1, 3)
for _ in range(16):
	da.line([(1925, Y1 - 270), (1925 + r.uniform(-160, 160), Y1 - 270 + r.uniform(-140, 40))], fill=(255, 200, 80, 200), width=2)
label(1800, Y1 - 240, "вибух відмикає замки камер"); label(1800, Y1 - 220, "голос бога з реактора")
socket(2120, Y1 - 60)
# вихід на наступний ярус — ліфт
box(2420, 80, 2560, Y1, 30, 2)
for y in range(120, Y1, 60):
	pen(2420, y, 2560, y + 40, 120, 1)
label(2400, Y1 - 30, "ЛІФТ ВГОРУ → ярус 2", True)

# ---------------- ПОВЕРХ 2: вартова, архів, кабінет начальника
label(40, Y3 + 40, "ПОВЕРХ 2 · ВАРТОВА · АРХІВ", True)
for x in range(80, 520, 70):
	box(x, Y2 - 110, x + 50, Y2, 50)                    # шафки
label(90, Y2 - 140, "шафки вартових")
person(700, Y2, 25); da.polygon([(690, Y2 - 40), (560, Y2 - 80), (560, Y2)], fill=(255, 230, 150, 50))
label(620, Y2 - 160, "охоронець із ліхтарем (патруль)")
for x in range(860, 1300, 60):
	box(x, Y2 - 150, x + 40, Y2, 70); hatch(x, Y2 - 150, x + 40, Y2, 9)   # стелажі архіву
label(880, Y2 - 180, "архів (записки, документи)")
trace(1380, Y2 - 80)
label(1340, Y2 - 30, "слід сестри")
stairs(1500, Y2, 1660, Y3)
stairs(1660, Y1, 1500, Y2)
socket(1720, Y2 - 60)

# ---------------- ПОВЕРХ 3: кабінет начальника, дах
label(40, 100, "ПОВЕРХ 3 · КАБІНЕТ НАЧАЛЬНИКА · ГОРИЩЕ", True)
box(120, Y3 - 160, 520, Y3, 40); label(140, Y3 - 190, "кабінет: ключ-карта до ліфта")
for x in range(600, 1600, 120):
	pen(x, 60, x + 60, Y3, 120, 1)                       # крокви горища
label(700, 160, "горище: балки, кабелі — верхній шлях (паркур)")

# ---------------- ПІДВАЛ: кабельні тунелі, вода
label(40, Y1 + 50, "ПІДВАЛ · КАБЕЛЬНІ ТУНЕЛІ · СТОКИ", True)
for x in range(60, W - 60, 180):
	d.arc([x, Y1 + 30, x + 160, YB + 110], 180, 360, fill=50, width=2)
da.rectangle([300, YB - 30, 900, YB], fill=(90, 140, 200, 70))
label(320, YB - 60, "затоплений тунель під струмом")
trace(1500, YB - 70)
pen(1240, Y1, 1240, YB, 40, 2); label(1250, Y1 + 90, "люк у підвал")

# маршрут гравця (пунктир)
route = [(120, Y1 - 10), (600, Y1 - 165), (300, Y1 - 175), (600, Y1 - 10), (900, Y1 - 10), (1240, Y1 - 10), (1240, YB - 10),
	(1700, YB - 10), (1660, Y1 - 10), (1580, Y2 - 10), (700, Y2 - 10), (1580, Y2 - 10), (1600, Y3 - 10), (300, Y3 - 10),
	(1600, Y3 - 10), (1925, Y1 - 10), (2490, Y1 - 10)]
for (x0, y0), (x1, y1) in zip(route, route[1:]):
	n = int(math.hypot(x1 - x0, y1 - y0) / 18)
	for i in range(0, n, 2):
		t0, t1 = i / n, min(1, (i + 1) / n)
		da.line([(x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0), (x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1)], fill=(220, 60, 60, 200), width=3)
label(1900, 100, "червоний пунктир — основний маршрут", True)

noise = np.random.default_rng(5).normal(0, 6, (H, W))
paper = Image.fromarray(np.clip(np.asarray(img, float) + noise, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.5)).convert('RGBA')
paper.alpha_composite(acc.filter(ImageFilter.GaussianBlur(1.0)))
ImageDraw.Draw(paper).text((1300, 18), "ТЮРМА · ярус 1 (найдавніший) · план-розріз · ≈5200 × 2400 px світу гри", fill=(50, 50, 50, 255), font=F)
os.makedirs('art/source/concept', exist_ok=True)
paper.convert('RGB').save('art/source/concept/prison_map.png')
print('ok')
