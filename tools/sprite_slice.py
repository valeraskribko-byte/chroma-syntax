"""Нарізка ШІ-спрайт-листа на кадри анімацій.

Лист: фігурки на чистому зеленому (#00FF00), рядки = анімації. Скрипт вирізає фон,
знаходить фігурки (зв'язні плями) у кожному рядку зліва направо, вирівнює їх по ногах
(низ-центр) у кадри однакового розміру й зменшує до висоти TARGET_H (піксель-арт, NEAREST).

    python tools/sprite_slice.py sheet.png art/sprites/rein idle:4 run:8 jump:4 misc:4
Результат: art/sprites/rein/<анім>.png — горизонтальна стрічка кадрів + frames.json.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

TARGET_H = 52        # висота персонажа в кадрі, px (2 px арту на світовий піксель → ≈26 світових)


def key_green(a):
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    green = (g > 120) & (g > r * 1.35) & (g > b * 1.35)
    alpha = np.where(green, 0, 255).astype(np.uint8)
    # прибрати зелену облямівку на краях
    spill = (g > r) & (g > b) & ~green
    a = a.copy()
    a[spill, 1] = np.maximum(a[spill, 0], a[spill, 2])
    return np.dstack([a[..., :3], alpha])


def bands(on, min_gap, min_len):
    """Суцільні відрізки True з розривами ≥ min_gap; коротші за min_len відкидаються."""
    out, start, gap = [], None, 0
    for i, v in enumerate(list(on) + [False] * (min_gap + 1)):
        if v:
            if start is None:
                start = i
            gap = 0
            end = i + 1
        elif start is not None:
            gap += 1
            if gap > min_gap:
                if end - start >= min_len:
                    out.append((start, end))
                start = None
    return out


def align(frames):
    """Зсув кожного кадру по X, за якого його силует найкраще накриває перший кадр
    (низ-центр). Тулуб стоїть на місці — не «їздить» туди-сюди через хвіст/шарф."""
    ref = frames[0]
    H = max(f.height for f in frames)
    W = max(f.width for f in frames) * 2

    def mask_at(f, dx):
        m = np.zeros((H, W), bool)
        x = (W - f.width) // 2 + dx
        m[H - f.height:, x:x + f.width] = np.array(f)[..., 3] > 0
        return m

    rm = mask_at(ref, 0)
    # вага: нижні 70% (ноги+тулуб) важливіші за вуха, шарф і хвіст угорі
    wgt = np.linspace(0.3, 1.0, H)[:, None]
    offs = [0]
    for f in frames[1:]:
        best, bo = -1.0, 0
        for dx in range(-f.width // 3, f.width // 3 + 1):
            sc = ((mask_at(f, dx) & rm) * wgt).sum()
            if sc > best:
                best, bo = sc, dx
        offs.append(bo)
    return offs


def blobs(mask, min_px):
    """Зв'язні плями (8-сусідство) без scipy: заливка зі стеком. Повертає bbox-и."""
    h, w = mask.shape
    seen = np.zeros_like(mask, bool)
    out = []
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]:
            continue
        stack = [(y0, x0)]
        seen[y0, x0] = True
        n = 0
        y1 = y2 = y0
        x1 = x2 = x0
        while stack:
            y, x = stack.pop()
            n += 1
            y1, y2, x1, x2 = min(y1, y), max(y2, y), min(x1, x), max(x2, x)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        stack.append((yy, xx))
        if n >= min_px:
            out.append((x1, y1, x2 + 1, y2 + 1))
    return out


def merge_close(boxes, gap):
    """Злити плями, що перекриваються по X (шарф/хвіст окремо від тіла) в одну фігурку."""
    boxes = sorted(boxes)
    merged = []
    for b in boxes:
        if merged and b[0] <= merged[-1][2] + gap:
            m = merged[-1]
            merged[-1] = (min(m[0], b[0]), min(m[1], b[1]), max(m[2], b[2]), max(m[3], b[3]))
        else:
            merged.append(b)
    return merged


def main():
    global TARGET_H
    src, out_dir = sys.argv[1], sys.argv[2]
    rest = sys.argv[3:]
    # height=N — висота медіанного кадру ПЕРШОГО ряду (щоб окремий лист бігу мав той самий
    # масштаб, що й наявні кадри: біг у листі Рейна ≈45 px при стійці 52 px)
    for r in [r for r in rest if r.startswith("height=")]:
        TARGET_H = int(r.split("=")[1])
        rest.remove(r)
    anims = [(a.split(":")[0], int(a.split(":")[1])) for a in rest]
    im = np.array(Image.open(src).convert("RGB"))
    rgba = key_green(im)
    mask = rgba[..., 3] > 0
    H, W = mask.shape
    # прибрати дрібне сміття (пил ривка, іскри) з проєкцій
    clean = mask.copy()
    rows_b = bands(clean.sum(axis=1) > 2, min_gap=6, min_len=H // 40)
    print("рядів:", len(rows_b))
    rows = []
    for y1, y2 in rows_b:
        cols = bands(clean[y1:y2].sum(axis=0) > 1, min_gap=4, min_len=W // 80)
        boxes = []
        for x1, x2 in cols:
            sub = clean[y1:y2, x1:x2]
            ys = np.nonzero(sub.any(axis=1))[0]
            boxes.append((x1, y1 + ys[0], x2, y1 + ys[-1] + 1))
        rows.append([0, boxes])
    print("кадрів у рядах:", [len(r[1]) for r in rows])
    if len(rows) != len(anims):
        print("УВАГА: кількість рядів не збігається з анімаціями", len(rows), len(anims))
    # спільний масштаб: за висотою стоячої (idle) фігурки
    ref_h = np.median([b[3] - b[1] for b in rows[0][1]])
    k = TARGET_H / ref_h
    os.makedirs(out_dir, exist_ok=True)
    meta = {}
    for (name, n), (_, boxes) in zip(anims, rows):
        boxes = sorted(boxes)[:n]
        frames = []
        for b in boxes:
            crop = Image.fromarray(rgba[b[1]:b[3], b[0]:b[2]], "RGBA")
            nw, nh = max(1, round(crop.width * k)), max(1, round(crop.height * k))
            frames.append(crop.resize((nw, nh), Image.BOX))
        for j, f in enumerate(frames):
            a = np.array(f)
            a[..., 3] = np.where(a[..., 3] > 110, 255, 0)      # жорсткий край — піксель-арт
            frames[j] = Image.fromarray(a, "RGBA")
        offs = align(frames)
        pad = max(abs(o) for o in offs)
        fw = max(f.width for f in frames) + 2 * pad + 2
        fh = max(f.height for f in frames) + 2
        strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            x = i * fw + (fw - f.width) // 2 + offs[i]
            strip.paste(f, (x, fh - f.height - 1))             # низ — ноги на одній лінії
        strip.save(os.path.join(out_dir, name + ".png"))
        meta[name] = {"frames": len(frames), "w": fw, "h": fh}
        print(name, len(frames), "кадрів", fw, "x", fh)
    jp = os.path.join(out_dir, "frames.json")
    if os.path.exists(jp):
        with open(jp, encoding="utf-8") as fp:
            old = json.load(fp)
        old.update(meta)
        meta = old
    with open(jp, "w", encoding="utf-8") as fp:
        json.dump(meta, fp, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
