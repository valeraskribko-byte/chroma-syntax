"""Піксельний заєць — друга форма Рейна (з його червоним шарфом). Малюється процедурно.

    python tools/draw_hare.py   → art/sprites/hare/{idle,run,jump}.png, кадр 48×32, земля y=30
У грі малюється з масштабом 0.5 (≈11 px заввишки — удвічі менший за Рейна).
"""
import math, os
import numpy as np
from PIL import Image, ImageDraw

W, H, G = 48, 32, 30
# гібрид лис-заєць: руде лисяче хутро, білі груди/морда, заячі вуха з чорними кінчиками, лисячий хвіст
FUR, SHADE, DARK = (226, 120, 48), (176, 84, 32), (96, 48, 24)
TIP = (34, 24, 22)
GLOW, TEAL, TEAL_D, CLAW = (255, 196, 40), (40, 150, 160), (22, 84, 96), (30, 22, 20)
WHITE, PINK, EYE = (244, 240, 234), (224, 160, 160), (26, 20, 24)
SCARF, SCARF_D = (196, 52, 42), (130, 30, 28)
OUT = 'art/sprites/hare'


def ell(d, cx, cy, rx, ry, col):
	d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col)


def ear(d, x, y, ang, L, col):
	dx, dy = math.cos(ang), math.sin(ang)
	nx, ny = -dy, dx
	pts = [(x + nx * 1.4, y + ny * 1.4), (x + dx * L + nx * 0.8, y + dy * L + ny * 0.8),
		(x + dx * (L + 1), y + dy * (L + 1)), (x + dx * L - nx * 0.8, y + dy * L - ny * 0.8), (x - nx * 1.4, y - ny * 1.4)]
	d.polygon(pts, fill=col)
	d.line([(x + dx * 2, y + dy * 2), (x + dx * (L - 2.5), y + dy * (L - 2.5))], fill=PINK)
	d.polygon([(x + dx * (L - 2) + nx, y + dy * (L - 2) + ny), (x + dx * (L + 1), y + dy * (L + 1)), (x + dx * (L - 2) - nx, y + dy * (L - 2) - ny)], fill=TIP)   # чорні кінчики, як у лиса


def hare(phase, mode, t=0.0):
	"""phase 0..1 — фаза галопу; mode: run / idle / jump_up / jump_down."""
	im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
	d = ImageDraw.Draw(im)
	s = math.sin(phase * math.tau)
	c = math.cos(phase * math.tau)
	if mode == "idle":
		ext, lift, crouch = -0.4, 0.0, 1.0
	elif mode == "jump_up":
		ext, lift, crouch = 1.0, 0.0, 0.0
	elif mode == "jump_down":
		ext, lift, crouch = 0.6, 0.0, 0.0
	else:
		ext, lift, crouch = s, max(0.0, c) * 2.2, 0.0
	cx = 22.0
	rx = 8.0 + 2.2 * ext
	ry = 5.2 - 0.8 * ext
	cy = G - 7.5 - lift + crouch * 1.5
	# задня лапа (дальня — темніша) і передня
	for far, col in ((True, SHADE), (False, FUR)):
		o = -0.18 if far else 0.0
		hp = phase + o
		hs, hc = math.sin(hp * math.tau), math.cos(hp * math.tau)
		hx = cx - rx * 0.55
		fx = hx - 5.5 * hs if mode == "run" else (hx - 7 if mode.startswith("jump") else hx + 1)
		fy = G - (max(0, hc) * 2.5 if mode == "run" else (3 if mode == "jump_up" else 0))
		ell(d, hx, cy + 1.5, 5.2, 4.4, col)                                   # потужне заяче стегно
		d.line([(hx, cy + 3), (fx, fy - 1)], fill=col, width=3)
		d.line([(fx - 2, fy), (fx + 5, fy)], fill=DARK if far else SHADE, width=2)   # довга заяча ступня
		d.line([(fx + 4, fy), (fx + 5.5, fy + 0.5)], fill=CLAW)                     # кігті
		ax = cx + rx * 0.55
		px = ax + 4.0 * hs if mode == "run" else (ax + 6 if mode.startswith("jump") else ax)
		py = G - (max(0, -hc) * 2.0 if mode == "run" else (4 if mode == "jump_up" else 0))
		d.line([(ax, cy + 2), (px, py)], fill=col, width=2)
	ell(d, cx, cy, rx, ry, FUR)                                                # тіло
	ell(d, cx + 1, cy + ry * 0.45, rx * 0.7, ry * 0.45, WHITE)                 # світле черевце
	d.polygon([(cx + rx * 0.2, cy - ry + 0.5), (cx + rx * 0.8, cy - ry + 1), (cx + rx * 0.7, cy + 1), (cx + rx * 0.1, cy)], fill=TEAL)   # уривок куртки
	d.line([(cx + rx * 0.15, cy), (cx + rx * 0.7, cy + 1)], fill=TEAL_D)
	# пухнастий лисячий хвіст позаду: рудий, з білим кінчиком, гойдається в такт галопу
	ta = math.radians(200 + (12 * s if mode == "run" else 0) + (8 if mode == "idle" else 0))
	bx, by = cx - rx + 1, cy - 1
	for k, (r_, col) in enumerate(((2.6, FUR), (3.0, FUR), (2.8, SHADE), (2.4, WHITE))):
		tx = bx + math.cos(ta) * (2.5 + k * 2.6); ty = by + math.sin(ta) * (2.5 + k * 2.6) - k * 0.6
		ell(d, tx, ty, r_, r_ * 0.8, col)
	hx, hy = cx + rx - 0.5, cy - ry + 0.5 + (0.5 if mode == "idle" else 0)
	twitch = 0.25 * math.sin(t * math.tau * 2) if mode == "idle" else 0.0
	sweep = -0.35 * ext if mode == "run" else 0.0
	ear(d, hx - 1.5, hy - 2.5, math.radians(-118) + sweep + twitch, 10.5, SHADE)   # дальнє вухо
	ell(d, hx, hy, 3.8, 3.4, FUR)                                              # голова
	d.polygon([(hx + 1.5, hy - 1.5), (hx + 5.6, hy + 1.0), (hx + 1.5, hy + 2.8)], fill=FUR)       # витягнута лисяча морда
	d.polygon([(hx + 1.0, hy + 0.6), (hx + 4.4, hy + 1.8), (hx + 1.2, hy + 3.0)], fill=WHITE)     # біла нижня щелепа
	d.point((hx + 5.6, hy + 0.8), fill=EYE); d.point((hx + 5.2, hy + 1.0), fill=EYE)             # чорний ніс
	ell(d, hx - 1.8, hy + 1.8, 1.6, 1.4, WHITE)                                                     # біла щока
	d.point((hx + 1.6, hy - 1.0), fill=GLOW); d.point((hx + 2.4, hy - 1.0), fill=GLOW)          # світні бурштинові очі
	d.point((hx + 2.0, hy - 1.6), fill=(255, 240, 160))
	ear(d, hx - 0.5, hy - 2.8, math.radians(-105) + sweep * 0.8, 11.5, FUR)     # ближнє вухо
	# грива-шипи вздовж хребта (мутант-перевертень)
	for k in range(5):
		bx_ = cx - rx * 0.6 + k * rx * 0.32
		by_ = cy - ry + 0.5 + abs(k - 2) * 0.4
		h_ = 2.6 - abs(k - 2) * 0.4 + (0.6 * math.sin(phase * math.tau + k) if mode == "run" else 0)
		d.polygon([(bx_ - 1.3, by_ + 0.5), (bx_ - 0.6, by_ - h_), (bx_ + 1.3, by_ + 0.5)], fill=SHADE if k % 2 else DARK)
	# червоний шарф Рейна: на шиї + кінець, що майорить позаду
	d.line([(hx - 3.5, hy + 2.2), (hx - 0.5, hy + 3.4)], fill=SCARF, width=2)
	# кінець шарфа не малюється тут — у грі це живий ланцюжок, що летить позаду (player.gd: _scarf)
	return outline(np.asarray(im).copy())


def outline(a):
	"""Тонкий темний контур — як у спрайтів Рейна."""
	solid = a[..., 3] > 0
	n = np.zeros_like(solid)
	n[1:] |= solid[:-1]; n[:-1] |= solid[1:]; n[:, 1:] |= solid[:, :-1]; n[:, :-1] |= solid[:, 1:]
	ol = n & ~solid
	a[ol] = (40, 32, 36, 255)
	return a


def sheet(frames):
	return Image.fromarray(np.concatenate(frames, 1))


def main():
	os.makedirs(OUT, exist_ok=True)
	sheet([hare(0, "run", i / 8.0) for i in range(8)])   # заглушка, перезапишемо нижче
	sheet([hare(i / 8.0, "run") for i in range(8)]).save(f'{OUT}/run.png')
	sheet([hare(0, "idle", i / 4.0) for i in range(4)]).save(f'{OUT}/idle.png')
	sheet([hare(0, "jump_up"), hare(0, "jump_down")]).save(f'{OUT}/jump.png')
	print('hare: run 8, idle 4, jump 2')


if __name__ == '__main__':
	main()
