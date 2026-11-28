"""Домальовує проміжні кадри між кадрами циклу (оптичний потік OpenCV) — анімація стає плавнішою.

Між кожною парою сусідніх кадрів (і останнім → першим) — N нових: обидва кадри «дотягуються» потоком до
моменту t і змішуються; потім прозорість — поріг, кольори — найближчі з палітри оригіналу (чистий піксель-арт).

    python tools/sprite_tween.py art/sprites/rein/run.png 12 3      → run.png (48 кадрів), оригінал → run_12.png
"""
import sys, os
import numpy as np
import cv2
from PIL import Image

UP = 4   # потік рахуємо на збільшених кадрах — точніший на дрібному піксель-арті


def flow(a, b):
	ga = cv2.cvtColor(a, cv2.COLOR_RGBA2GRAY)
	gb = cv2.cvtColor(b, cv2.COLOR_RGBA2GRAY)
	ga = np.maximum(ga, (a[..., 3] > 0) * 40).astype(np.uint8)   # силует теж «видно» потоку
	gb = np.maximum(gb, (b[..., 3] > 0) * 40).astype(np.uint8)
	return cv2.calcOpticalFlowFarneback(ga, gb, None, 0.5, 4, 15, 5, 7, 1.5, 0)


def warp(img, fl, t):
	h, w = img.shape[:2]
	gx, gy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
	return cv2.remap(img, gx - fl[..., 0] * t, gy - fl[..., 1] * t, cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)


def main(path, n, k):
	src = path.replace('.png', f'_{n}.png')
	if not os.path.exists(src):
		os.replace(path, src)
	im = np.asarray(Image.open(src).convert('RGBA'))
	fw = im.shape[1] // n
	frames = [im[:, i * fw:(i + 1) * fw] for i in range(n)]
	pal = im[im[..., 3] > 0][:, :3].astype(int)
	pal = np.unique(pal, axis=0)
	big = lambda f: cv2.resize(f, (f.shape[1] * UP, f.shape[0] * UP), interpolation=cv2.INTER_NEAREST)
	out = []
	for i in range(n):
		a, b = frames[i], frames[(i + 1) % n]
		out.append(a)
		A, B = big(a), big(b)
		fab, fba = flow(A, B), flow(B, A)
		for j in range(1, k + 1):
			t = j / (k + 1)
			wa = warp(A, fab, t).astype(float)
			wb = warp(B, fba, 1 - t).astype(float)
			m = wa * (1 - t) + wb * t
			m = cv2.resize(m.astype(np.uint8), (fw, im.shape[0]), interpolation=cv2.INTER_AREA).astype(int)
			alpha = m[..., 3] > 120
			res = np.zeros_like(a)
			cols = m[alpha][:, :3]
			if len(cols):
				d = ((cols[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
				res[alpha, :3] = pal[d.argmin(1)]
				res[alpha, 3] = 255
			out.append(res)
	Image.fromarray(np.concatenate(out, 1)).save(path)
	print(f'{path}: {n} -> {len(out)} кадрів')


if __name__ == '__main__':
	main(sys.argv[1], int(sys.argv[2]), int(sys.argv[3]))
