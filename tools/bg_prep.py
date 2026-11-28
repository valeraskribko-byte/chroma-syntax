"""Готує ШІ-панораму вулиці для фону: зменшує, трохи знебарвлює й робить прозорі краї,
щоб сусідні панорами плавно перетікали одна в одну (art/bg/street_N.png).

    python tools/bg_prep.py input.png art/bg/street_1.png
"""
import sys

import numpy as np
from PIL import Image

H = 1344         # повна 2K-висота: фон малюється в роздільності екрана
FADE = 0.0       # частка ширини з кожного боку, що плавно зникає (0 — дзеркальні стики, без швів)


def prep(src: str, dst: str) -> None:
    im = Image.open(src).convert("RGB")
    im = im.resize((round(im.width * H / im.height), H), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32) / 255.0
    grey = a.mean(axis=2, keepdims=True)
    a = grey + (a - grey) * 0.85                       # трохи приглушити, як у Replaced
    w = a.shape[1]
    f = int(w * FADE)
    if f == 0:
        a = np.dstack([a, np.ones(a.shape[:2] + (1,), np.float32)])
        Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8), "RGBA").save(dst)
        print(dst, im.size)
        return
    alpha = np.ones(w, np.float32)
    ramp = np.linspace(0.0, 1.0, f) ** 1.5
    alpha[:f] = ramp
    alpha[-f:] = ramp[::-1]
    rgba = np.dstack([a, np.broadcast_to(alpha[None, :, None], a.shape[:2] + (1,))])
    Image.fromarray((rgba.clip(0, 1) * 255).astype(np.uint8), "RGBA").save(dst)
    print(dst, im.size)


if __name__ == "__main__":
    prep(sys.argv[1], sys.argv[2])
