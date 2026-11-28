"""Безшовні текстури Ливарні: закіптюжена цегла, старі дошки, іржаве залізо (колір + рельєф + шорсткість, 1024²).

    python tools/tex_foundry.py     → art/tex/cat/{brick,wood,iron}_albedo/_normal/_rough.png
Шум і збереження — спільні з tools/tex_catacomb.py.
"""
import numpy as np
import tex_catacomb as tc
from tex_catacomb import N, pnoise, band, smooth, save


def brick():
    stone, ids = tc.blocks(12, 0.11, 0.16, 4, 7, 5.0)            # дрібна цегла: 12 рядів на 2 м
    r = np.random.default_rng(31)
    tint = r.uniform(0.75, 1.15, ids.max() + 1)[ids]
    hue = r.uniform(0.0, 1.0, ids.max() + 1)[ids]                 # хтось червоніший, хтось буріший
    big = pnoise(4, 2.2)
    mid = pnoise(30, 1.5)
    fine = band(160, 480)
    chips = smooth(band(40, 120), 0.7, 0.8)
    h = stone * (0.85 + 0.15 * mid) + 0.05 * fine - 0.3 * chips * stone
    red = np.array([0.5, 0.22, 0.15])
    brown = np.array([0.36, 0.22, 0.16])
    mortar = np.array([0.32, 0.29, 0.25])
    col = (red[None, None, :] * (1 - hue[..., None]) + brown * hue[..., None]) * tint[..., None] * (0.8 + 0.3 * mid[..., None])
    col = col * stone[..., None] + mortar * (1 - stone[..., None])
    soot = smooth(pnoise(3, 2.0) * 0.7 + pnoise(12, 1.6) * 0.3, 0.35, 0.75)   # кіптява — великими плямами
    col = col * (1.0 - 0.75 * soot[..., None]) * (0.7 + 0.3 * big[..., None])
    col = col * np.clip(1.0 - (1.0 - h) * 0.6, 0.3, 1.0)[..., None]
    rough = 0.9 - 0.1 * soot
    save("brick", col, h, 6.0, rough)


def wood():
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    planks = 6
    pw = N / planks
    idx = (xx // pw).astype(int)
    r = np.random.default_rng(41)
    off = r.uniform(0, N, planks + 1)[idx]
    tint = r.uniform(0.78, 1.15, planks + 1)[idx]
    edge = np.minimum(xx % pw, pw - xx % pw)
    seam = smooth(edge, 1.5, 5.0)
    # волокна: витягнутий уздовж y шум, зсунутий для кожної дошки
    grain_src = band(20, 90)
    grain = np.take_along_axis(grain_src, ((yy * 0.25 + off).astype(int) % N).astype(int), axis=0)
    grain = 0.5 + 0.5 * np.sin(xx * 0.9 + grain * 14.0)
    knots = smooth(band(6, 14), 0.86, 0.93)
    h = seam * (0.8 + 0.12 * grain) - 0.25 * knots
    base = np.array([0.36, 0.25, 0.16])
    col = base[None, None, :] * tint[..., None] * (0.75 + 0.3 * grain[..., None]) * (1.0 - 0.5 * knots[..., None])
    col = col * seam[..., None] + np.array([0.08, 0.06, 0.04]) * (1 - seam[..., None])
    soot = smooth(pnoise(4, 2.0), 0.45, 0.8)
    col = col * (1.0 - 0.6 * soot[..., None])
    rough = 0.85 + 0.1 * (1 - seam)
    save("wood", col, h, 4.0, rough)


def iron():
    big = pnoise(4, 2.0)
    mid = pnoise(20, 1.6)
    fine = band(150, 480)
    rust = smooth(big * 0.6 + mid * 0.4, 0.45, 0.7)
    pits = smooth(band(60, 160), 0.78, 0.86)
    h = 0.5 + 0.15 * mid + 0.08 * fine - 0.25 * pits * rust + 0.1 * rust
    metal = np.array([0.22, 0.22, 0.23])
    rust_c = np.array([0.38, 0.18, 0.08])
    col = metal[None, None, :] * (0.8 + 0.4 * fine[..., None]) * (1 - rust[..., None]) + rust_c * rust[..., None] * (0.7 + 0.5 * mid[..., None])
    col = col * (1.0 - 0.5 * pits[..., None])
    rough = 0.45 + 0.5 * rust
    save("iron", col, h, 5.0, rough)


if __name__ == "__main__":
    brick()
    wood()
    iron()
