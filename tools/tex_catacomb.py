"""Безшовні текстури катакомб (Костниця): колір + рельєф (normal map) + шорсткість, 1024×1024.

    python tools/tex_catacomb.py     → art/tex/cat/<name>_albedo.png, _normal.png, _rough.png

wall  — грубі вапнякові блоки на розчині, сколи, вологі патьоки, бруд у западинах (тайл 2 м)
floor — стерті плити з тріщинами, бруд і мул у швах, пил, дрібне каміння (тайл 2 м)
vault — груба штукатурка склепіння: горби, сітка тріщин, кіптява й водяні плями (тайл 2 м)
dirt  — земля з камінцями (тайл 1 м)
Безшовність: увесь шум — періодичний (фільтрований у частотній області), блоки загортаються по краях.
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "tex", "cat")
rng = np.random.default_rng(23)


def pnoise(scale, power=2.0, seed=None):
    """Періодичний шум: білий шум, відфільтрований 1/f^power, нормований у 0..1. scale — найбільша хвиля (у тайлах)."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((N, N))
    fx = np.fft.fftfreq(N)[:, None]
    fy = np.fft.fftfreq(N)[None, :]
    f = np.sqrt(fx * fx + fy * fy) * N
    filt = 1.0 / np.maximum(f, scale) ** power
    n = np.real(np.fft.ifft2(np.fft.fft2(w) * filt))
    n -= n.min()
    return n / n.max()


def band(lo, hi):
    """Шум лише в смузі частот (lo..hi хвиль на тайл)."""
    w = rng.standard_normal((N, N))
    fx = np.fft.fftfreq(N)[:, None]
    fy = np.fft.fftfreq(N)[None, :]
    f = np.sqrt(fx * fx + fy * fy) * N
    m = ((f >= lo) & (f <= hi)).astype(float)
    n = np.real(np.fft.ifft2(np.fft.fft2(w) * m))
    n -= n.min()
    return n / n.max()


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], axis=-1)   # OpenGL (Y угору) — як чекає Godot
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return (n * 0.5 + 0.5)


def blocks(rows, wmin, wmax, gap, bevel, warp=14.0):
    """Кладка з нерівних каменів: висота рядів різна, ширина wmin..wmax (частка тайла), краї хвилясті
    (зсув координат періодичним шумом). → висота каменю (з виступами окремих блоків), id блоку."""
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    wx = (xx + (pnoise(10, 1.8) - 0.5) * warp * 2) % N
    wy = (yy + (pnoise(10, 1.8) - 0.5) * warp * 2) % N
    hs = rng.uniform(0.7, 1.3, rows)
    hs = (hs / hs.sum() * N)
    edge = np.zeros((N, N))
    ids = np.zeros((N, N), dtype=int)
    lift = np.zeros((N, N))
    bid = 0
    y0 = 0.0
    for r in range(rows):
        rh = hs[r]
        x = rng.uniform(0, N)
        total = 0.0
        while total < N - 1:
            w = rng.uniform(wmin, wmax) * N
            if total + w > N - wmin * N * 0.6:
                w = N - total
            bid += 1
            dxl = (wx - x) % N
            m = (dxl < w) & (wy >= y0) & (wy < y0 + rh)
            d = np.minimum(np.minimum(dxl, w - dxl), np.minimum(wy - y0, y0 + rh - wy))
            edge[m] = d[m]
            ids[m] = bid
            lift[m] = rng.uniform(-0.12, 0.12)    # окремі камені виступають або запали
            x += w
            total += w
        y0 += rh
    stone = smooth(edge, gap, gap + bevel)
    return stone * (1.0 + lift), ids


def cracks(density_scale, thresh):
    """Рідкісні тріщини: тонкі гребені шуму, лише там, де їх «дозволяє» маска."""
    ridge = 1.0 - np.abs(band(3, 9) - 0.5) * 2.0
    mask = smooth(pnoise(2, 2.0), 0.55, 0.7)
    fine = 1.0 - np.abs(band(10, 26) - 0.5) * 2.0
    return np.clip(smooth(ridge, thresh, 0.998) + 0.5 * smooth(fine, thresh + 0.004, 0.999) * mask, 0, 1) * mask


def save(name, albedo, height, strength, rough):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(albedo, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_albedo.png"))
    Image.fromarray((normal_from_height(height, strength) * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_normal.png"))
    Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_rough.png"))
    print(name, "ok")


def wall():
    stone, ids = blocks(5, 0.16, 0.42, 6, 22, 16.0)
    tint = np.random.default_rng(5).uniform(0.85, 1.12, ids.max() + 1)[ids]
    big = pnoise(4, 2.2)
    mid = pnoise(24, 1.6)
    fine = band(120, 400)
    chips = smooth(band(30, 90), 0.62, 0.75)            # сколи — вибоїни в камені
    h = stone * (0.75 + 0.25 * big) + 0.12 * mid + 0.05 * fine - 0.35 * chips * stone
    stain = smooth(pnoise(3, 2.0) * 0.6 + pnoise(16, 1.4) * 0.4, 0.5, 0.75)
    drip = smooth(band(2, 6) * 0.5 + np.tile(band(10, 30)[0:1, :], (N, 1)) * 0.5, 0.55, 0.8)   # вертикальні патьоки (сталі вздовж y)
    base = np.array([0.46, 0.42, 0.36])
    mortar = np.array([0.2, 0.18, 0.15])
    col = base[None, None, :] * (tint[..., None] * (0.8 + 0.35 * mid[..., None]) + 0.08 * fine[..., None] - 0.18)
    col = col * stone[..., None] + mortar * (1 - stone[..., None])
    grime = np.clip(1.0 - (1.0 - h) * 0.7, 0.25, 1.0)       # бруд у западинах
    col = col * grime[..., None]
    col = col * (1.0 - 0.4 * stain[..., None]) * (1.0 - 0.3 * drip[..., None])
    rough = 0.9 - 0.35 * stain * drip - 0.1 * stain
    save("wall", col, h, 6.0, rough)


def floor():
    stone, ids = blocks(3, 0.26, 0.52, 7, 30, 10.0)
    tint = np.random.default_rng(9).uniform(0.82, 1.1, ids.max() + 1)[ids]
    big = pnoise(3, 2.2)
    mid = pnoise(20, 1.5)
    fine = band(150, 450)
    crack = cracks(1, 0.986)                                              # рідкісні тріщини в плитах
    wear = pnoise(6, 2.0)
    h = stone * (0.7 + 0.3 * wear) + 0.08 * mid + 0.04 * fine - 0.4 * crack * stone
    mud = smooth(pnoise(5, 2.0) * 0.7 + mid * 0.3, 0.55, 0.72)            # мул і бруд
    joint_dirt = 1.0 - stone
    dust = smooth(band(200, 500), 0.7, 0.9) * 0.25
    pebbles = smooth(band(60, 140), 0.8, 0.86)
    h = np.maximum(h, 0.55 * pebbles)
    base = np.array([0.42, 0.39, 0.34])
    dirt = np.array([0.17, 0.13, 0.09])
    col = base[None, None, :] * (tint[..., None] * (0.82 + 0.3 * mid[..., None]))
    k = np.clip(joint_dirt + mud * 0.85 + crack * 0.8, 0, 1)[..., None]
    col = col * (1 - k) + dirt * k
    col = col + dust[..., None] * 0.18
    col = col * (0.75 + 0.25 * big[..., None])
    rough = np.clip(0.88 - 0.45 * mud, 0, 1)                              # мул вологий — блищить
    save("floor", col, h, 5.0, rough)


def vault():
    big = pnoise(4, 2.3)
    mid = pnoise(18, 1.7)
    fine = band(140, 450)
    crk = cracks(1, 0.984)
    patches = smooth(pnoise(6, 2.0), 0.62, 0.7)                           # обсипана штукатурка — під нею камінь
    h = 0.6 * big + 0.25 * mid + 0.06 * fine - 0.5 * crk - 0.25 * patches
    soot = smooth(pnoise(3, 2.0), 0.4, 0.8)
    water = smooth(pnoise(5, 1.8), 0.6, 0.8)
    plaster = np.array([0.42, 0.38, 0.32])
    stone_c = np.array([0.3, 0.27, 0.23])
    col = plaster[None, None, :] * (0.8 + 0.3 * mid[..., None]) * (1 - patches[..., None]) + stone_c * patches[..., None]
    col = col * (1.0 - 0.55 * soot[..., None]) * (1.0 - 0.3 * water[..., None])
    col = col * (1.0 - 0.75 * crk[..., None])
    rough = 0.92 - 0.3 * water
    save("vault", col, h, 5.0, rough)


def dirt():
    big = pnoise(3, 2.0)
    mid = pnoise(14, 1.6)
    fine = band(160, 500)
    pebbles = smooth(band(40, 110), 0.78, 0.86)
    roots = smooth(1.0 - np.abs(band(8, 22) - 0.5) * 2.0, 0.975, 0.995)
    h = 0.5 * big + 0.3 * mid + 0.1 * fine + 0.6 * pebbles + 0.15 * roots
    earth = np.array([0.24, 0.19, 0.14])
    peb = np.array([0.42, 0.39, 0.35])
    col = earth[None, None, :] * (0.75 + 0.45 * mid[..., None]) * (1 - pebbles[..., None]) + peb * pebbles[..., None]
    col = col * (1 - 0.4 * roots[..., None])
    rough = 0.95 - 0.2 * pebbles
    save("dirt", col, h, 7.0, rough)


if __name__ == "__main__":
    wall()
    floor()
    vault()
    dirt()
