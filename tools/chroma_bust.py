# Вирізає зелений фон (#00FF00) з AI-арту персонажа → прозорий PNG-бюст + квадратний портрет.
#   python3 -I tools/chroma_bust.py <in.png> <name> [project_dir]
# → art/busts/<name>.png (повний бюст, обрізаний по контуру), art/portraits/<name>.png (обличчя 128×128)
import sys, os
import numpy as np
from PIL import Image
from scipy import ndimage

src, name = sys.argv[1], sys.argv[2]
root = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
green = g - np.maximum(r, b)                  # «зеленість» пікселя
strong = green > 70
# фон — лише зелене, що з'єднане з краєм кадру (іскри й неон усередині персонажа не чіпаємо)
lab, n = ndimage.label(strong)
edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
bg = np.isin(lab, list(edge))
# замкнені «дірки» (між пальцями, у шарфі): чисто зелені області будь-де
pure = (g > 150) & (r < 130) & (b < 130) & (green > 90)
pl, pn = ndimage.label(pure)
if pn:
    sizes = ndimage.sum(pure, pl, range(1, pn + 1))
    big = np.isin(pl, [i + 1 for i, sz in enumerate(sizes) if sz >= 4])
    bg |= big
bg = ndimage.binary_dilation(bg, iterations=1)
# м'який край: альфа за зеленістю в смузі довкола фону
near = ndimage.binary_dilation(bg, iterations=3) & ~bg
alpha = np.ones_like(g)
alpha[bg] = 0.0
soft = np.clip(1.0 - (green - 15.0) / 90.0, 0.0, 1.0)
alpha[near] = np.minimum(alpha[near], soft[near])
# прибираємо зелений відсвіт на контурі
spill = (alpha < 1.0) | near
mx = np.maximum(r, b)
g2 = np.where(spill & (g > mx), mx, g)
out = np.dstack([r, g2, b, alpha * 255.0]).clip(0, 255).astype(np.uint8)
img = Image.fromarray(out, "RGBA")
bbox = img.getbbox()
img = img.crop(bbox)
os.makedirs(os.path.join(root, "art", "busts"), exist_ok=True)
os.makedirs(os.path.join(root, "art", "portraits"), exist_ok=True)
img.save(os.path.join(root, "art", "busts", name + ".png"))
# портрет: квадрат довкола голови (верхня частина фігури)
w, h = img.size
a = np.asarray(img)[..., 3]
rows = np.where(a.max(axis=1) > 0)[0]
top = rows[0]
side = int(min(w, h) * 0.55)
cols = np.where(a[top:top + side].max(axis=0) > 0)[0]
cx = int((cols[0] + cols[-1]) / 2) if len(cols) else w // 2
x0 = max(0, min(w - side, cx - side // 2))
face = img.crop((x0, top, x0 + side, top + side)).resize((128, 128), Image.LANCZOS)
face.save(os.path.join(root, "art", "portraits", name + ".png"))
print(name, "bust", img.size, "portrait 128x128")
