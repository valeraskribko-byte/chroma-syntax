from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math, sys
W, H = 630, 500
bg = Image.new('RGB', (W, H)); px = bg.load()
for y in range(H):
    for x in range(W):
        t = y / H
        r = int(14 + 18 * (1 - t)); g = int(8 + 6 * (1 - t)); b = int(26 + 34 * (1 - t))
        k = max(0.0, 1 - math.hypot((x - 430) / 260, (y - 150) / 230)) ** 2
        px[x, y] = (min(r + int(120 * k), 255), min(g + int(70 * k), 255), min(b + int(150 * k), 255))
cv = bg.convert('RGBA')

def place(path, h, xy, alpha=1.0, tint=None, fade=0.0, flip=False):
    im = Image.open(path).convert('RGBA')
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    im = im.resize((int(im.width * h / im.height), h), Image.LANCZOS)
    a = im.split()[3]
    if tint:
        im = Image.blend(im, Image.new('RGBA', im.size, tint + (255,)), 0.35)
    if fade:   # м'яко розчиняємо низ, щоб бюст не обривався
        f0 = int(h * (1 - fade))
        m = Image.new('L', im.size, 255); md = ImageDraw.Draw(m)
        for y in range(f0, h):
            md.line([(0, y), (im.width, y)], fill=int(255 * (1 - (y - f0) / (h - f0)) ** 1.5))
        a = Image.composite(a, Image.new('L', im.size, 0), m)
    im.putalpha(a.point(lambda v: int(v * alpha)))
    cv.alpha_composite(im, xy)

place('art/busts/metis.png', 480, (232, -18), 0.8, (90, 50, 140), fade=0.3, flip=True)   # бог дивиться на героїв, голова цілком у кадрі
glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([370, 190, 560, 380], fill=(255, 220, 160, 70))
cv.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
place('art/busts/lira.png', 200, (420, 214), 0.9, (60, 120, 170), fade=0.35)
place('art/busts/rein.png', 400, (-70, 130))
vig = Image.new('L', (W, H), 0); vd = ImageDraw.Draw(vig)
for y in range(H):
    vd.line([(0, y), (W, y)], fill=int(235 * max(0, (y - 330) / 170) ** 1.4))
dark = Image.new('RGBA', (W, H), (6, 4, 12, 255))
cv = Image.composite(dark, cv, vig)
edge = Image.new('L', (W, H), 0)
ImageDraw.Draw(edge).rectangle([0, 0, W, H], outline=255, width=60)
cv = Image.composite(dark, cv, edge.filter(ImageFilter.GaussianBlur(40)).point(lambda v: int(v * 0.7)))
d = ImageDraw.Draw(cv)
F = ImageFont.truetype('fonts/PressStart2P-Regular.ttf', 34)
f2 = ImageFont.truetype('C:/Windows/Fonts/consolab.ttf', 19)
for o, col in [(4, (40, 10, 60)), (2, (255, 80, 170))]:
    d.text((W // 2 + o, 432 + o), 'CHROMA-SYNTAX', font=F, fill=col, anchor='mm')
d.text((W // 2, 432), 'CHROMA-SYNTAX', font=F, fill=(110, 240, 230), anchor='mm')
d.text((W // 2, 472), 'They took your sister to feed a caged god.', font=f2, fill=(235, 230, 245), anchor='mm', stroke_width=2, stroke_fill=(0, 0, 0))
cv = cv.convert('RGB')
cv.save(sys.argv[2] if len(sys.argv) > 2 else 'itch/cover_630x500.png')
cv.resize((1260, 1000), Image.LANCZOS).save(sys.argv[1])
