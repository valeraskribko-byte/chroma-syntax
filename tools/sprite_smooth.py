"""Робить цикл анімації плавним: вирівнює кадри по голові й впорядковує їх у найплавніший цикл.

ШІ-кадри бігу приходять у випадковому порядку й з «гулянням» тіла на кілька пікселів —
у грі герой тремтить і смикається. Інструмент:
  1. стабілізує: зсуває кожен кадр по горизонталі, щоб голова не «гуляла» вперед-назад;
  2. впорядковує: шукає порядок кадрів із найменшою різницею між сусідніми (цикл, 2-opt).
Оригінал зберігається поруч як <anim>_raw.png.

    python tools/sprite_smooth.py art/sprites/rein run 12
"""
import sys, os, itertools
import numpy as np
from PIL import Image


def frames_of(im, n):
    fw = im.width // n
    return [np.asarray(im.crop((i * fw, 0, (i + 1) * fw, im.height))).copy() for i in range(n)]


def head_anchor(f):
    a = f[..., 3] > 0
    ys, xs = np.nonzero(a)
    top = ys.min()
    band = a[top:top + 8]                       # верхні 8 рядків — голова з вухами
    by, bx = np.nonzero(band)
    return bx.mean(), top


def shift(f, dx, dy):
    out = np.zeros_like(f)
    h, w = f.shape[:2]
    xs0, xd0 = (0, dx) if dx >= 0 else (-dx, 0)
    ys0, yd0 = (0, dy) if dy >= 0 else (-dy, 0)
    cw, ch = w - abs(dx), h - abs(dy)
    out[yd0:yd0 + ch, xd0:xd0 + cw] = f[ys0:ys0 + ch, xs0:xs0 + cw]
    return out


def dist(a, b):
    ma, mb = a[..., 3] > 0, b[..., 3] > 0
    return float((ma != mb).sum()) + float(np.abs(a[..., :3].astype(int) - b[..., :3].astype(int)).sum() / 255.0 * 0.15)


def cycle_len(order, D):
    return sum(D[order[i]][order[(i + 1) % len(order)]] for i in range(len(order)))


def best_cycle(D):
    n = len(D)
    best = None
    for start in range(n):   # жадібно з кожного старту
        order, left = [start], set(range(n)) - {start}
        while left:
            nx = min(left, key=lambda j: D[order[-1]][j])
            order.append(nx)
            left.remove(nx)
        improved = True
        while improved:          # 2-opt
            improved = False
            for i, j in itertools.combinations(range(1, n), 2):
                cand = order[:i] + order[i:j + 1][::-1] + order[j + 1:]
                if cycle_len(cand, D) < cycle_len(order, D) - 1e-6:
                    order, improved = cand, True
        if best is None or cycle_len(order, D) < cycle_len(best, D):
            best = order
    return best


def main(folder, anim, n):
    path = os.path.join(folder, f'{anim}.png')
    raw = os.path.join(folder, f'{anim}_raw.png')
    src = Image.open(raw if os.path.exists(raw) else path).convert('RGBA')
    if not os.path.exists(raw):
        src.save(raw)
    fr = frames_of(src, n)
    anchors = [head_anchor(f) for f in fr]
    mx = np.median([a[0] for a in anchors])
    my = int(np.median([a[1] for a in anchors]))
    # лише по горизонталі: ступні вже стоять на одній лінії, а підйом голови в кроці — природний
    fr = [shift(f, int(round(mx - a[0])), 0) for f, a in zip(fr, anchors)]
    D = [[dist(a, b) for b in fr] for a in fr]
    before = cycle_len(list(range(n)), D)
    order = best_cycle(D)
    after = cycle_len(order, D)
    fw, h = fr[0].shape[1], fr[0].shape[0]
    out = Image.new('RGBA', (fw * n, h))
    for k, i in enumerate(order):
        out.paste(Image.fromarray(fr[i]), (k * fw, 0))
    out.save(path)
    print(f'{anim}: порядок {order}; стрибки між кадрами {before:.0f} -> {after:.0f}; голова вирівняна ({mx:.1f}, {my})')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]))
