"""Прибирає намальовану ШІ «стіну» (сіра вертикальна смуга) з кадру чіпляння за стіну.

    python tools/sprite_wall_fix.py art/sprites/rein/misc.png 4 2
"""
import sys

import numpy as np
from PIL import Image

p, n, k = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
im = np.array(Image.open(p).convert("RGBA"))
fw = im.shape[1] // n
f = im[:, k * fw:(k + 1) * fw]
rgb = f[..., :3].astype(float) / 255
mx, mn = rgb.max(-1), rgb.min(-1)
sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
op = f[..., 3] > 0
grey = (sat < 0.28) & (mx > 0.28) & op
cols = [x for x in range(f.shape[1]) if grey[:, x].sum() > f.shape[0] * 0.35]
if cols:
    x0 = min(cols) - 1
    f[:, x0:, 3] = 0
    a = f[..., 3] > 0
    nb = sum(np.roll(np.roll(a, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) - a
    iso = a & (nb <= 2)
    iso[:, :x0 - 4] = False
    f[iso, 3] = 0
    im[:, k * fw:(k + 1) * fw] = f
    Image.fromarray(im, "RGBA").save(p)
print("стіна:", cols)
