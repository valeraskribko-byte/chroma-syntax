"""Девлог «до/після» 9:16: зверху скрин «ДО» (знімок до правки), знизу кліп «ПІСЛЯ» з гри (зі звуком).

    python tools/devlog_ba.py <spec.json> <out.mp4>
spec: {"head": "...", "before": "BEFORE", "after": "AFTER", "end": ["рядок", "заклик"],
       "segs": [{"img": "78.png", "clip": "hatch.avi", "start": 1.0, "dur": 3.5, "cap": "підпис"}]}
Шляхи в spec — відносно теки spec. Кліпи пишуть tools/*_rec.gd (Godot --write-movie).
"""
import json, os, subprocess, sys
import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

FF = imageio_ffmpeg.get_ffmpeg_exe()
W, H = 720, 1280
BOX = (720, 405)
Y_BEFORE, Y_AFTER = 300, 790
CYAN, PINK, INK, DIM = (90, 230, 220), (255, 90, 170), (240, 240, 248), (140, 140, 160)
FONT = 'C:/Windows/Fonts/consolab.ttf'


def font(sz):
    return ImageFont.truetype(FONT, sz)


def fit(im, box):
    im = im.convert('RGB')
    k = min(box[0] / im.width, box[1] / im.height)
    im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
    out = Image.new('RGB', box, (6, 6, 10))
    out.paste(im, ((box[0] - im.width) // 2, (box[1] - im.height) // 2))
    return out


def card(spec, before, caption, end=None):
    c = Image.new('RGB', (W, H), (4, 4, 8))
    d = ImageDraw.Draw(c)
    d.text((W // 2, 70), 'CHROMA-SYNTAX', font=font(30), fill=CYAN, anchor='mm')
    d.text((W // 2, 125), spec['head'], font=font(36), fill=INK, anchor='mm')
    if end:
        d.multiline_text((W // 2, 560), end[0], font=font(40), fill=INK, anchor='mm', align='center', spacing=14)
        d.text((W // 2, 760), end[1], font=font(32), fill=PINK, anchor='mm')
        return c
    d.multiline_text((W // 2, 215), caption, font=font(30), fill=INK, anchor='mm', align='center', spacing=10)
    d.text((24, Y_BEFORE - 34), spec.get('before', 'BEFORE'), font=font(28), fill=PINK)
    c.paste(fit(before, BOX), (0, Y_BEFORE))
    d.text((24, Y_AFTER - 34), spec.get('after', 'AFTER'), font=font(28), fill=CYAN)
    return c


def run(cmd):
    subprocess.run(cmd, check=True, capture_output=True)


def main():
    spec = json.load(open(sys.argv[1], encoding='utf-8'))
    final = sys.argv[2]
    base = os.path.dirname(os.path.abspath(sys.argv[1]))
    tmp = os.path.join(base, '_' + os.path.splitext(os.path.basename(final))[0])
    os.makedirs(tmp, exist_ok=True)
    parts = []
    for i, s in enumerate(spec['segs']):
        png = os.path.join(tmp, f'c{i}.png')
        card(spec, Image.open(os.path.join(base, s['img'])), s['cap']).save(png)
        out = os.path.join(tmp, f's{i}.mp4')
        fc = (f"[1:v]trim=start={s['start']}:duration={s['dur']},setpts=PTS-STARTPTS,crop=1080:810:180:0,scale={BOX[0]}:{BOX[1]},"
              f"eq=brightness=0.04:gamma=1.3[g];[0:v][g]overlay=0:{Y_AFTER}:shortest=1,fps=30,format=yuv420p[v];"
              f"[1:a]atrim=start={s['start']}:duration={s['dur']},asetpts=PTS-STARTPTS,volume=6dB,alimiter=limit=0.95[a]")
        run([FF, '-y', '-loop', '1', '-i', png, '-i', os.path.join(base, s['clip']), '-filter_complex', fc, '-map', '[v]', '-map', '[a]',
             '-c:v', 'libx264', '-crf', '19', '-c:a', 'aac', '-ar', '48000', '-ac', '2', out])
        parts.append(out)
    png = os.path.join(tmp, 'end.png')
    card(spec, None, '', spec['end']).save(png)
    out = os.path.join(tmp, 'end.mp4')
    run([FF, '-y', '-loop', '1', '-i', png, '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-t', '2.4', '-vf', 'fps=30,format=yuv420p',
         '-c:v', 'libx264', '-crf', '19', '-c:a', 'aac', '-shortest', out])
    parts.append(out)
    lst = os.path.join(tmp, 'list.txt')
    with open(lst, 'w') as f:
        f.writelines(f"file '{p.replace(os.sep, '/')}'\n" for p in parts)
    run([FF, '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-c:v', 'libx264', '-crf', '19', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', final])
    print('ok', final)


if __name__ == '__main__':
    main()
