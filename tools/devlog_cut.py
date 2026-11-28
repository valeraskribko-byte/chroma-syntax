"""Універсальний девлог 9:16: послідовність геймплейних кліпів із міткою зверху й підписом знизу + фінальна картка.

    python tools/devlog_cut.py <spec.json> <out.mp4>
spec: {"head": "...", "end": ["рядок", "заклик"], "crop": "crop=...", "segs": [
        {"clip": "a.avi", "start": 1.0, "dur": 3.5, "speed": 1.0, "label": "AFTER", "color": "cyan", "sub": "..."}]}
Кліпи пишуть tools/*_rec.gd (Godot --write-movie), звук — з гри.
"""
import json, os, subprocess, sys
import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

FF = imageio_ffmpeg.get_ffmpeg_exe()
W, H = 720, 1280
GAME_Y, GAME_H = 380, 540
FONT = 'C:/Windows/Fonts/consolab.ttf'
COL = {'cyan': (90, 230, 220), 'pink': (255, 90, 170), 'ink': (240, 240, 248)}


def font(sz):
    return ImageFont.truetype(FONT, sz)


def card(head, label=None, col='cyan', sub='', end=None):
    im = Image.new('RGB', (W, H), (4, 4, 8))
    d = ImageDraw.Draw(im)
    d.text((W // 2, 90), 'CHROMA-SYNTAX', font=font(30), fill=COL['cyan'], anchor='mm')
    d.text((W // 2, 150), head, font=font(40), fill=COL['ink'], anchor='mm')
    if label:
        d.text((W // 2, 300), label, font=font(60), fill=COL[col], anchor='mm')
    if sub:
        d.multiline_text((W // 2, GAME_Y + GAME_H + 110), sub, font=font(34), fill=COL['ink'], anchor='mm', align='center', spacing=12)
    if end:
        d.multiline_text((W // 2, 560), end[0], font=font(42), fill=COL['ink'], anchor='mm', align='center', spacing=14)
        d.text((W // 2, 780), end[1], font=font(34), fill=COL['pink'], anchor='mm')
    return im


def run(cmd):
    subprocess.run(cmd, check=True, capture_output=True)


def main():
    spec = json.load(open(sys.argv[1], encoding='utf-8'))
    final = sys.argv[2]
    base = os.path.dirname(os.path.abspath(sys.argv[1]))
    tmp = os.path.join(base, '_' + os.path.splitext(os.path.basename(final))[0])
    os.makedirs(tmp, exist_ok=True)
    crop = spec.get('crop', 'crop=1080:810:180:0')
    parts = []
    for i, s in enumerate(spec['segs']):
        png = os.path.join(tmp, f'c{i}.png')
        card(spec['head'], s['label'], s.get('color', 'cyan'), s['sub']).save(png)
        out = os.path.join(tmp, f's{i}.mp4')
        sp = s.get('speed', 1.0)
        vt = f'setpts=PTS/{sp}' if sp != 1.0 else 'null'
        at = f'atempo={max(0.5, sp)}' if sp != 1.0 else 'anull'
        fc = (f"[1:v]trim=start={s['start']}:duration={s['dur']},setpts=PTS-STARTPTS,{vt},{crop},scale={W}:{GAME_H}:flags=neighbor,"
              f"eq=brightness=0.04:gamma=1.3[g];[0:v][g]overlay=0:{GAME_Y}:shortest=1,fps=30,format=yuv420p[v];"
              f"[1:a]atrim=start={s['start']}:duration={s['dur']},asetpts=PTS-STARTPTS,{at},volume=6dB,alimiter=limit=0.95[a]")
        run([FF, '-y', '-loop', '1', '-i', png, '-i', os.path.join(base, s['clip']), '-filter_complex', fc, '-map', '[v]', '-map', '[a]',
             '-c:v', 'libx264', '-crf', '19', '-c:a', 'aac', '-ar', '48000', '-ac', '2', out])
        parts.append(out)
    png = os.path.join(tmp, 'end.png')
    card(spec['head'], end=spec['end']).save(png)
    out = os.path.join(tmp, 'end.mp4')
    run([FF, '-y', '-loop', '1', '-i', png, '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-t', '2.2', '-vf', 'fps=30,format=yuv420p',
         '-c:v', 'libx264', '-crf', '19', '-c:a', 'aac', '-shortest', out])
    parts.append(out)
    lst = os.path.join(tmp, 'list.txt')
    with open(lst, 'w') as f:
        f.writelines(f"file '{p.replace(os.sep, '/')}'\n" for p in parts)
    run([FF, '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-c:v', 'libx264', '-crf', '19', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', final])
    print('ok', final)


if __name__ == '__main__':
    main()
