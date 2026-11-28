"""Піксельний щур-мутант із труб (рівень «Труби»): великий, як собака, горбатий, з червоними очима.

    python tools/draw_rat.py   → art/sprites/rat/{run,idle,bite,dead}.png, кадр 48×24, земля y=22
У грі малюється з масштабом 0.5 (як Рейн): ≈24×12 px світу. Дивиться праворуч.
"""
import math, os
from PIL import Image, ImageDraw

W, H, G = 48, 24, 22
FUR, FUR_D, FUR_L = (74, 62, 56), (44, 36, 33), (112, 96, 84)   # сіро-буре хутро, тінь, відблиск на хребті
BELLY = (98, 84, 74)
SKIN, SKIN_D = (196, 140, 128), (150, 98, 90)                    # голий хвіст, лапи, вуха, ніс
EYE, EYE_HOT = (255, 48, 32), (255, 190, 150)
CLAW, TOOTH, MOUTH = (30, 24, 22), (236, 226, 200), (60, 18, 18)
OUT = 'art/sprites/rat'


def ell(d, cx, cy, rx, ry, col):
	d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col)


def tail(d, x, y, phase, length=17):
	"""Голий хвіст: товстий біля тіла, тоншає, хвилясто хитається."""
	pts = []
	for i in range(length):
		t = i / (length - 1)
		pts.append((x - i * 1.05, y + 1.5 * t + math.sin(phase * math.tau + t * 3.2) * 1.6 * t))
	for i in range(len(pts) - 1):
		w = 2 if i < 6 else 1
		d.line([pts[i], pts[i + 1]], fill=SKIN_D if i < 4 else SKIN, width=w)


def leg(d, x, y_hip, swing, far):
	col = FUR_D if far else FUR
	fx = x + swing * 3.6
	lift = max(0.0, -swing) * 1.5 if far is not None else 0.0
	d.line([(x, y_hip), (fx, G - 1 - lift)], fill=col, width=2)
	d.line([(fx, G - lift), (fx + 2, G - lift)], fill=SKIN_D)   # ступня
	d.point((fx + 3, G - lift), fill=CLAW)


def rat(phase=0.0, mode="run"):
	im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
	d = ImageDraw.Draw(im)
	s = math.sin(phase * math.tau)
	bob = abs(s) * 1.0 if mode == "run" else (0.5 + 0.5 * math.sin(phase * math.tau)) * 0.6
	lunge = 3.0 if mode == "bite" else 0.0
	stretch = 1.0 + (0.12 * math.cos(phase * math.tau * 2) if mode == "run" else 0.0)
	cx, cy = 22.0 + lunge * 0.5, G - 9.0 - bob
	# дальні лапи (темніші) — під тілом
	sw = s if mode == "run" else 0.0
	leg(d, cx - 6, cy + 2, -sw, True)
	leg(d, cx + 6, cy + 2, sw, True)
	tail(d, cx - 10, cy + 1, phase)
	# тулуб: горбата спина, світліше черево
	ell(d, cx, cy, 11 * stretch, 5, FUR)
	ell(d, cx - 3, cy - 2.2, 7.5, 4.8, FUR)               # горб — вигнута спина
	ell(d, cx + 1, cy + 2.4, 8 * stretch, 2.2, BELLY)
	ell(d, cx - 3, cy + 3.2, 6, 1.2, FUR_D)               # тінь під черевом
	for i in range(-9, 6):                                 # відблиск на хребті (контурне світло)
		y = cy - 5.2 - (math.cos((i + 3) / 8.0) - 0.6) * 1.8
		d.point((cx + i, round(y)), fill=FUR_L)
	for x0, y0 in ((-7, -3), (-2, -5), (3, -2), (-5, 1), (6, -1)):   # скуйовджене хутро — короткі косі пасма
		d.line([(cx + x0, cy + y0), (cx + x0 - 2, cy + y0 + 1)], fill=FUR_D)
	# голова: клин уперед, ніс, вухо, око
	hx, hy = cx + 11 + lunge * 0.4, cy + 0.5 + (1.0 if mode == "bite" else 0.0)   # голова нижче хребта — хижа постава
	d.polygon([(hx - 4, hy - 4), (hx + 3, hy - 2.5), (hx + 8, hy + 0.5), (hx + 7, hy + 2), (hx - 3, hy + 3.5)], fill=FUR)
	d.line([(hx - 3, hy + 3), (hx + 6, hy + 2)], fill=FUR_D)
	ell(d, hx + 8, hy + 0.8, 1.2, 1.0, SKIN)               # ніс
	ell(d, hx - 2, hy - 4.5, 2.2, 2.4, SKIN_D)             # вухо
	ell(d, hx - 2, hy - 4.5, 1.2, 1.4, SKIN)
	d.point((hx + 1, hy - 1), fill=EYE)                    # червоне око з гарячою серединкою
	d.point((hx + 2, hy - 1), fill=EYE)
	d.point((hx + 1, hy - 2), fill=EYE_HOT)
	for k in range(3):                                     # вуса
		d.point((hx + 9 + k, hy - 0.5 + k * 0.6), fill=FUR_L)
	if mode == "bite":                                     # розкрита паща з різцями
		d.polygon([(hx + 2, hy + 2), (hx + 8, hy + 1.5), (hx + 6, hy + 4.5)], fill=MOUTH)
		d.point((hx + 7, hy + 2), fill=TOOTH)
		d.point((hx + 6, hy + 3), fill=TOOTH)
	# ближні лапи — поверх тіла
	leg(d, cx - 5, cy + 3, sw * -0.8 + 0.6 * math.cos(phase * math.tau), False)
	leg(d, cx + 7, cy + 3, sw * 0.8, False)
	return im


def dead():
	"""Збитий щур на спині: лапи догори, хвіст обм'як."""
	im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
	d = ImageDraw.Draw(im)
	cx, cy = 22, G - 4
	ell(d, cx, cy, 11, 4, FUR)
	ell(d, cx, cy - 1.5, 8, 2, BELLY)
	for x in (cx - 6, cx - 2, cx + 3, cx + 7):              # лапи догори, ростуть із черева
		d.line([(x, cy - 3), (x + 1, cy - 7)], fill=FUR_L, width=1)
		d.line([(x + 1, cy - 8), (x + 2, cy - 8)], fill=SKIN_D)
	ell(d, cx + 12, cy + 1, 4, 2.5, FUR)
	d.point((cx + 13, cy), fill=(70, 20, 16))
	d.line([(cx - 11, cy + 1), (cx - 26, cy + 2)], fill=SKIN, width=1)
	return im


def strip(frames, name):
	out = Image.new('RGBA', (W * len(frames), H), (0, 0, 0, 0))
	for i, f in enumerate(frames):
		out.paste(f, (i * W, 0))
	out.save(os.path.join(OUT, name + '.png'))


if __name__ == '__main__':
	os.makedirs(OUT, exist_ok=True)
	strip([rat(i / 6.0, "run") for i in range(6)], 'run')
	strip([rat(i / 2.0, "idle") for i in range(2)], 'idle')
	strip([rat(0.25, "bite"), rat(0.5, "bite")], 'bite')
	strip([dead()], 'dead')
	print('ok')
