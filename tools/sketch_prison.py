"""Олівцевий ескіз локації «Тюрма» (найнижчий ярус світу — середньовічна кладка, але сучасні кабелі).

    python tools/sketch_prison.py → art/source/concept/prison_sketch.png
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1800, 900
FLOOR = 720
r = random.Random(7)
from PIL import ImageFont
FONT = ImageFont.truetype('C:/Windows/Fonts/arial.ttf', 18)
img = Image.new('L', (W, H), 236)
d = ImageDraw.Draw(img)
acc = Image.new('RGBA', (W, H), (0, 0, 0, 0))   # кольорові акценти: електричний слід сестри
da = ImageDraw.Draw(acc)


def pen(x0, y0, x1, y1, tone=60, strokes=2, jit=1.6, w=1):
	for _ in range(strokes):
		pts = []
		n = max(2, int(math.hypot(x1 - x0, y1 - y0) / 24))
		for i in range(n + 1):
			t = i / n
			pts.append((x0 + (x1 - x0) * t + r.uniform(-jit, jit), y0 + (y1 - y0) * t + r.uniform(-jit, jit)))
		d.line(pts, fill=tone + r.randint(-15, 25), width=w)


def rect(x0, y0, x1, y1, tone=70):
	pen(x0, y0, x1, y0, tone); pen(x1, y0, x1, y1, tone); pen(x1, y1, x0, y1, tone); pen(x0, y1, x0, y0, tone)


def hatch(x0, y0, x1, y1, step=7, tone=140, ang=1.0):
	for k in range(int(-(y1 - y0)), int(x1 - x0), step):
		a = (x0 + k, y1); b = (x0 + k + (y1 - y0) * ang, y0)
		ax, bx = max(x0, min(x1, a[0])), max(x0, min(x1, b[0]))
		if ax != bx:
			pen(ax, a[1] - (ax - a[0]) / ang, bx, b[1] + (b[0] - bx) / ang, tone, 1, 0.8)


def arch(cx, top, wd, ht, tone=50):
	pts = [(cx - wd / 2 + math.cos(a) * 0 + wd / 2 * math.cos(math.pi - a) + wd / 2 - wd / 2, 0) for a in []]
	for s in range(3):
		pp = []
		for i in range(25):
			a = math.pi * i / 24
			pp.append((cx - math.cos(a) * wd / 2 + r.uniform(-1.5, 1.5), top + wd / 2 - math.sin(a) * wd / 2 + r.uniform(-1.5, 1.5)))
		d.line(pp, fill=tone + r.randint(-10, 20), width=1)
	pen(cx - wd / 2, top + wd / 2, cx - wd / 2, top + ht, tone, 3)
	pen(cx + wd / 2, top + wd / 2, cx + wd / 2, top + ht, tone, 3)


# --- кам'яна кладка задньої стіни
for row, y in enumerate(range(90, FLOOR, 44)):
	x = -r.randint(0, 80)
	while x < W:
		bw = r.randint(70, 130)
		rect(x + 2, y + 2, x + bw - 2, y + 42, 150)
		if r.random() < 0.25:
			hatch(x + 4, y + 4, x + bw - 4, y + 40, 9, 185)
		x += bw
# стеля: дерев'яні балки
for x in range(-40, W, 230):
	rect(x, 40, x + 70, 95, 70); hatch(x, 40, x + 70, 95, 6, 120)
pen(0, 95, W, 95, 40, 3)
# підлога: плити
pen(0, FLOOR, W, FLOOR, 30, 4, 1.0, 2)
for x in range(0, W, 120):
	pen(x + r.randint(-10, 10), FLOOR, x - 60, H, 120, 1)
for y in (770, 830):
	pen(0, y, W, y + r.randint(-6, 6), 140, 1)

# --- 6 камер з арками й ґратами
CELLS = [(150, "rein"), (440, "oven"), (730, "empty"), (1020, "sister"), (1310, "empty"), (1600, "broken")]
for cx, who in CELLS:
	top, ht, wd = 230, FLOOR - 230, 230
	arch(cx, top, wd, ht, 35)
	# темрява всередині
	hatch(cx - wd / 2 + 6, top + wd / 2, cx + wd / 2 - 6, FLOOR - 4, 5, 110)
	hatch(cx - wd / 2 + 6, top + wd / 2, cx + wd / 2 - 6, FLOOR - 4, 9, 150, -1.0)
	# ґрати
	if who != "broken":
		for bx in range(int(cx - wd / 2 + 14), int(cx + wd / 2), 20):
			yt = top + wd / 2 - math.sqrt(max(0, (wd / 2) ** 2 - (bx - cx) ** 2)) + 6
			pen(bx, yt, bx, FLOOR, 20, 2, 0.8, 2)
		for yb in (top + wd / 2 + 40, FLOOR - 160):
			pen(cx - wd / 2, yb, cx + wd / 2, yb, 25, 2, 1.0, 2)
		# сучасний замок: коробка з індикатором і кабель
		rect(cx + wd / 2 - 28, 470, cx + wd / 2 - 6, 505, 30)
		da.ellipse([cx + wd / 2 - 21, 478, cx + wd / 2 - 13, 486], fill=(255, 60, 40, 220))
	else:   # виламані ґрати
		for k, bx in enumerate(range(int(cx - wd / 2 + 14), int(cx + wd / 2), 20)):
			pen(bx, 560 + k * 9, bx + 40 - k * 6, FLOOR, 30, 2, 1.2, 2)
	# підписи
	d.text((cx - 60, 200), {"rein": "РЕЙН", "oven": "БРАТ ОВЕН", "sister": "КАМЕРА СЕСТРИ", "empty": "", "broken": "ВИХІД"}[who], fill=60, font=FONT)

# Рейн: сидить у кутку камери (лис, шарф)
def fox(x, y, s=1.0):
	pen(x, y, x + 40 * s, y - 70 * s, 25, 3); pen(x + 40 * s, y - 70 * s, x + 70 * s, y - 60 * s, 25, 3)
	d.ellipse([x + 30 * s, y - 110 * s, x + 70 * s, y - 70 * s], outline=30)
	d.polygon([(x + 36 * s, y - 104 * s), (x + 42 * s, y - 130 * s), (x + 52 * s, y - 106 * s)], outline=30)
	d.polygon([(x + 56 * s, y - 104 * s), (x + 66 * s, y - 128 * s), (x + 70 * s, y - 100 * s)], outline=30)
	pen(x + 68 * s, y - 88 * s, x + 88 * s, y - 84 * s, 30, 2)
	pen(x + 30 * s, y - 70 * s, x - 30 * s, y - 60 * s, 60, 3, 3)       # шарф
	pen(x, y, x - 50 * s, y - 20 * s, 40, 3, 4)                          # хвіст
	pen(x + 10, y, x + 60 * s, y, 30, 2)
fox(110, FLOOR - 4)
# Овен: у каптурі, сидить біля ґрат
pen(420, FLOOR, 410, 560, 25, 3); pen(410, 560, 470, 560, 25, 3); pen(470, 560, 470, FLOOR, 25, 3)
d.ellipse([418, 510, 462, 556], outline=25); d.arc([410, 498, 470, 560], 180, 360, fill=25, width=3)
# слід сестри: електричний відбиток долоні й тріщини струму на стіні камери
cx = 1020
da.ellipse([cx - 40, 400, cx + 40, 480], fill=(80, 220, 255, 60))
for k in range(5):
	ang = -1.2 + k * 0.45
	da.line([(cx, 440), (cx + math.cos(ang) * 38, 440 + math.sin(ang) * 38)], fill=(130, 240, 255, 220), width=3)
for _ in range(9):
	x0, y0 = cx + r.uniform(-30, 30), 440 + r.uniform(-20, 20)
	pts = [(x0, y0)]
	for _ in range(5):
		x0 += r.uniform(-25, 25); y0 += r.uniform(-25, 25); pts.append((x0, y0))
	da.line(pts, fill=(150, 235, 255, 200), width=1)
d.text((cx - 100, 495), "електричний слід = записка", fill=70, font=FONT)

# --- сучасна техніка поверх середньовіччя: джгути кабелів під стелею, спуски до замків
for k, y0 in enumerate((112, 124, 134)):
	pts = []
	for x in range(0, W + 40, 40):
		pts.append((x, y0 + 10 * math.sin(x / 140 + k) + r.uniform(-1, 1)))
	d.line(pts, fill=30 + k * 15, width=3)
for cx, who in CELLS:
	if who != "broken":
		pen(cx + 98, 130, cx + 98, 470, 35, 2, 1.0, 2)
# смолоскипи між камерами + підвісні сучасні лампи на кабелі
for x in (295, 585, 875, 1165, 1455):
	rect(x - 6, 330, x + 6, 380, 30)
	da.polygon([(x - 8, 330), (x, 296), (x + 8, 330)], fill=(255, 150, 40, 170))
	pen(x + 60, 130, x + 60, 260, 40, 1)
	rect(x + 48, 260, x + 72, 274, 30)
	da.ellipse([x + 40, 266, x + 80, 300], fill=(255, 235, 170, 70))
# генератор у кінці коридору (вибух відмикає камери; за ним чути «бога в реакторі»)
gx = 1720
rect(gx - 70, 480, gx + 60, FLOOR, 25); hatch(gx - 70, 480, gx + 60, FLOOR, 5, 110)
for k in range(3):
	pen(gx - 50 + k * 35, 480, gx - 50 + k * 35, 400, 35, 2, 1.0, 3)
for _ in range(14):
	da.line([(gx, 470), (gx + r.uniform(-90, 90), 470 + r.uniform(-90, 30))], fill=(255, 200, 80, 200), width=2)
d.text((gx - 150, 380), "ГЕНЕРАТОР → вибух", fill=50, font=FONT)
# робітник лагодить щит (стелс-оглушення ззаду), охоронець із ліхтарем
pen(880, FLOOR, 870, 640, 30, 3); d.ellipse([856, 610, 884, 640], outline=30); pen(870, 650, 905, 600, 30, 2)
rect(900, 560, 940, 640, 40)
d.text((800, 742), "робітник лагодить щит", fill=60, font=FONT)
pen(1250, FLOOR, 1250, 600, 25, 3); d.ellipse([1236, 570, 1264, 600], outline=25); pen(1250, 620, 1215, 650, 25, 2)
da.polygon([(1212, 650), (1100, 600), (1100, 700)], fill=(255, 230, 150, 40))
d.text((1200, 742), "охоронець", fill=60, font=FONT)

# папір: зерно й легке розмиття — як олівець
noise = np.random.default_rng(3).normal(0, 6, (H, W))
arr = np.clip(np.asarray(img, float) + noise, 0, 255).astype(np.uint8)
paper = Image.fromarray(arr).filter(ImageFilter.GaussianBlur(0.5)).convert('RGBA')
paper.alpha_composite(acc.filter(ImageFilter.GaussianBlur(1.2)))
dd = ImageDraw.Draw(paper)
dd.text((20, 12), "ТЮРМА · найнижчий ярус світу: середньовічна кладка + сучасні кабелі (ескіз стилю)", fill=(60, 60, 60, 255), font=FONT)
os.makedirs('art/source/concept', exist_ok=True)
paper.convert('RGB').save('art/source/concept/prison_sketch.png')
print('ok')
