"""Імпорт готового спрайт-листа сіткою (суцільне тло) у кадри героя гри.

Знаходить сітку за порожніми смугами, прибирає тло, вирівнює кадри (ступні — на землю, голова — в одну
точку по горизонталі), масштабує під зріст героя в грі й шукає повний цикл (кадр, найближчий до першого).

    python tools/sheet_import.py art/source/rein_run_sheet.webp run [--loop]
"""
import sys, json
import numpy as np
from PIL import Image

DST = 'art/sprites/rein_puppet'
FW, FH, GROUND = 128, 108, 100         # як у tools/puppet_bake.py (SC=2)


def runs(m):
    r, s = [], None
    for i, v in enumerate(m):
        if v and s is None:
            s = i
        if not v and s is not None:
            r.append((s, i)); s = None
    if s is not None:
        r.append((s, len(m)))
    return [x for x in r if x[1] - x[0] > 20]   # шум стиснення — не клітинки


def biggest(mask):
    lab = np.zeros(mask.shape, int); best, bn, k = 0, 0, 0
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        k += 1; st = [(y0, x0)]; lab[y0, x0] = k; n = 0
        while st:
            y, x = st.pop(); n += 1
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < mask.shape[0] and 0 <= xx < mask.shape[1] and mask[yy, xx] and not lab[yy, xx]:
                        lab[yy, xx] = k; st.append((yy, xx))
        if n > bn:
            best, bn = k, n
    return lab == best


def hero_height():
    im = np.asarray(Image.open(f'{DST}/idle.png').convert('RGBA'))
    f = im[:, :FW, 3] > 0
    ys = np.nonzero(f.any(1))[0]
    return ys.max() - ys.min() + 1


def main(path, anim, loop):
    rgb = np.asarray(Image.open(path).convert('RGB')).astype(int)
    bg = np.median(rgb.reshape(-1, 3), 0)
    fg = np.abs(rgb - bg).sum(-1) > 20
    cols, rows = runs(fg.any(0)), runs(fg.any(1))
    cells = []
    for (y0, y1) in rows:
        for (x0, x1) in cols:
            m = biggest(fg[y0:y1, x0:x1])
            a = np.dstack([rgb[y0:y1, x0:x1], m * 255]).astype(np.uint8)
            cells.append(a)
    th = hero_height()
    hs = [np.nonzero(c[..., 3].any(1))[0] for c in cells]
    src_h = np.median([h.max() - h.min() + 1 for h in hs])
    k = th / src_h * 1.04
    frames = []
    for c in cells:
        img = Image.fromarray(c)
        img = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.BOX)
        a = np.asarray(img).copy()
        a[..., 3] = np.where(a[..., 3] > 110, 255, 0)
        ys, xs = np.nonzero(a[..., 3])
        top = ys.min()
        head = xs[ys < top + (ys.max() - top) * 0.3].mean()
        out = np.zeros((FH, FW, 4), np.uint8)
        dx = int(round(FW * 0.56 - head))
        dy = GROUND - ys.max()
        for y, x in zip(ys, xs):
            if 0 <= y + dy < FH and 0 <= x + dx < FW:
                out[y + dy, x + dx] = a[y, x]
        frames.append(out)
    n = len(frames)
    if loop:   # повний цикл: найменша різниця з першим кадром після половини руху
        diff = [np.abs(frames[0].astype(int) - f.astype(int)).sum() for f in frames]
        p = int(np.argmin(diff[6:])) + 6
        print('cycle length', p, 'of', n)
        frames = frames[:p]
    Image.fromarray(np.concatenate(frames, 1)).save(f'{DST}/{anim}.png')
    meta = json.load(open(f'{DST}/frames.json'))
    meta[anim] = {"frames": len(frames), "w": FW, "h": FH}
    json.dump(meta, open(f'{DST}/frames.json', 'w'), indent=1)
    print(anim, len(frames), 'frames, scale', round(k, 3))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], '--loop' in sys.argv)
