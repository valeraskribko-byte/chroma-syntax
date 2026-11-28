"""Фотореалістична ШІ-текстура → безшовна текстура для 3D-світу (art/tex/real_<name>.png).

Вирізає центральний квадрат, робить його безшовним (зсув на пів-тайла + м'яке змішування швів)
і зменшує до SIZE. Гра (Env3D._tmat) бере real_<name>.png замість піксельної <name>.png, якщо вона є.

    python tools/tex_real.py source.png asphalt
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "tex")


def seamless(a: np.ndarray) -> np.ndarray:
    """Зсув на пів-тайла: шви опиняються в центрі, там їх змішуємо з незсунутою версією."""
    h, w = a.shape[:2]
    shifted = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    y = np.abs(np.linspace(-1, 1, h))[:, None]
    x = np.abs(np.linspace(-1, 1, w))[None, :]
    # вага 1 у центрі зсунутої (де її шви далеко), 0 біля центральних швів
    wgt = np.clip(np.minimum(np.abs(np.arange(h) - h // 2)[:, None] / (h * 0.25),
                             np.abs(np.arange(w) - w // 2)[None, :] / (w * 0.25)), 0, 1)
    wgt = wgt[..., None] if a.ndim == 3 else wgt
    del x, y
    return shifted * wgt + a * (1 - wgt)


def main():
    src, name = sys.argv[1], sys.argv[2]
    im = Image.open(src).convert("RGB")
    s = min(im.size)
    l, t = (im.width - s) // 2, (im.height - s) // 2
    a = np.asarray(im.crop((l, t, l + s, t + s))).astype(np.float32)
    a = seamless(a)
    out = Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "real_%s.png" % name)
    out.save(path)
    print(path)


if __name__ == "__main__":
    main()
