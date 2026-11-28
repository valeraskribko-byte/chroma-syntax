"""Мах руки в циклі бігу: передня рука вирізається з кадру й повертається навколо плеча в такт кроку.

    python tools/arm_swing.py art/sprites/rein/run_12_orig.png art/sprites/rein/run_12.png 12 [амплітуда°]
Далі — tools/sprite_tween.py для проміжних кадрів.
"""
import sys, math
import numpy as np
from PIL import Image

SS = 4


def stabilize(fr):
	cx = []
	for f in fr:
		ys, xs = np.nonzero(f[..., 3] > 0); t, H = ys.min(), ys.max()
		cx.append(xs[(ys > t + (H - t) * 0.2) & (ys < t + (H - t) * 0.6)].mean())
	m = np.mean(cx); out = []
	for f, c in zip(fr, cx):
		dx = int(round(m - c)); g = np.zeros_like(f); w = f.shape[1]
		if dx >= 0: g[:, dx:] = f[:, :w - dx]
		else: g[:, :dx] = f[:, -dx:]
		out.append(g)
	return out


def swing(f, ang):
	a = f[..., 3] > 0
	ys, xs = np.nonzero(a); t, H = ys.min(), ys.max(); h = H - t
	band = (ys > t + h * 0.2) & (ys < t + h * 0.6)
	tx = xs[band].mean()
	sx, sy = tx + 3.0, t + h * 0.37          # плече
	yy, xx = np.mgrid[0:f.shape[0], 0:f.shape[1]]
	arm = a & (xx >= sx - 1) & (yy >= sy - 4) & (yy <= t + h * 0.62) & (yy >= t + h * 0.3)
	base = f.copy(); base[arm] = 0
	# поворот вирізаної руки навколо плеча (зворотне відображення, з запасом)
	H2, W2 = f.shape[0] * SS, f.shape[1] * SS
	gy, gx = np.mgrid[0:H2, 0:W2]
	px = (gx + 0.5) / SS - sx; py = (gy + 0.5) / SS - sy
	c, s = math.cos(-ang), math.sin(-ang)
	sxp = np.floor(c * px - s * py + sx).astype(int); syp = np.floor(s * px + c * py + sy).astype(int)
	ok = (sxp >= 0) & (sxp < f.shape[1]) & (syp >= 0) & (syp < f.shape[0])
	hit = np.zeros(ok.shape, bool); hit[ok] = arm[syp[ok], sxp[ok]]
	big = np.zeros((H2, W2, 4), np.uint8); big[hit] = f[syp[hit], sxp[hit]]
	cnt = (big[..., 3] > 0).reshape(f.shape[0], SS, f.shape[1], SS).sum((1, 3))
	mid = big[SS // 2::SS, SS // 2::SS]
	keep = (cnt >= SS * SS // 3) & (mid[..., 3] > 0)
	out = base.copy(); out[keep] = mid[keep]   # рука — поверх тулуба
	# суглоб плеча кольором рукава: рука не відривається від тулуба при повороті
	sleeve = np.median(f[arm][:, :3], 0) if arm.any() else np.array([40, 40, 50])
	d = np.hypot(xx - sx, yy - (sy + 1.5))
	cap = d < 3.2
	out[cap & (out[..., 3] == 0)] = np.append(sleeve, 255).astype(np.uint8)
	return patch(out)


def patch(img, it=2):
	"""Латання щілин: прозорий піксель із ≥3 непрозорими сусідами заповнюється їхнім середнім."""
	for _ in range(it):
		a = img[..., 3] > 0
		acc = np.zeros(img.shape[:2] + (3,), float); cnt = np.zeros(img.shape[:2])
		for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			sa = np.roll(a, (dy, dx), (0, 1))
			acc += np.roll(img[..., :3].astype(float), (dy, dx), (0, 1)) * sa[..., None]; cnt += sa
		fill = ~a & (cnt >= 3)
		img[fill, :3] = (acc[fill] / cnt[fill][:, None]).astype(np.uint8); img[fill, 3] = 255
	return img


def main(src, dst, n, amp):
	im = np.asarray(Image.open(src).convert('RGBA')); fw = im.shape[1] // n
	fr = stabilize([im[:, i * fw:(i + 1) * fw] for i in range(n)])
	out = [swing(f, math.radians(amp) * math.sin(i / n * math.tau)) for i, f in enumerate(fr)]
	Image.fromarray(np.concatenate(out, 1)).save(dst)
	print('arm swing ok', n, 'frames, ±%d°' % amp)


if __name__ == '__main__':
	main(sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]) if len(sys.argv) > 4 else 35)
