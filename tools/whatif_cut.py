"""Шорт «А що якщо…» 9:16 / 15 с із геймплейного кліпу: заголовок угорі, гра посередині, підписи за часом.

    python tools/whatif_cut.py <clip.avi> <out_dir>   → whatif_niche_en.mp4, whatif_niche_ua.mp4
"""
import os, subprocess, sys
import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

FF = imageio_ffmpeg.get_ffmpeg_exe()
W, H, DUR = 720, 1280, 15.0
GAME_Y, GAME_H = 380, 540                     # гра: центр кадру 960×720 → 720×540
FONT = 'C:/Windows/Fonts/consolab.ttf'
CYAN, PINK, INK = (90, 230, 220), (255, 90, 170), (240, 240, 248)

TEXT = {
    'en': {'top': ('WHAT IF...', 'you hide from the Hunter\nin a wall niche?'),
           'subs': [(0.4, 4.0, 'Crouch in the niche.\nDon\'t move.'),
                    (4.0, 7.6, 'He walks right past you...'),
                    (7.6, 10.4, 'Now he can\'t see you.\nStep out behind him.'),
                    (10.4, 12.8, 'One hit.\nSilent knockout.'),
                    (12.8, DUR, 'Would you risk it?')]},
    'ua': {'top': ('А ЩО ЯКЩО...', 'сховатися від Мисливця\nу ніші в стіні?'),
           'subs': [(0.4, 4.0, 'Присядь у ніші.\nНе рухайся.'),
                    (4.0, 7.6, 'Він проходить повз...'),
                    (7.6, 10.4, 'Тепер він тебе не бачить.\nВийди ззаду.'),
                    (10.4, 12.8, 'Один удар.\nТихий нокаут.'),
                    (12.8, DUR, 'А ти б ризикнув?')]},
}


def font(sz):
    return ImageFont.truetype(FONT, sz)


def base(top):
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.text((W // 2, 150), top[0], font=font(64), fill=PINK, anchor='mm')
    d.multiline_text((W // 2, 260), top[1], font=font(36), fill=INK, anchor='mm', align='center', spacing=10)
    d.text((W // 2, 1200), 'CHROMA-SYNTAX', font=font(26), fill=CYAN, anchor='mm')
    return im


def sub(text):
    im = Image.new('RGBA', (W, 200), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.multiline_text((W // 2, 100), text, font=font(40), fill=INK, anchor='mm', align='center', spacing=12,
                     stroke_width=3, stroke_fill=(0, 0, 0))
    return im


def build(clip, out_dir, lang):
    t = TEXT[lang]
    tmp = os.path.join(out_dir, '_' + lang)
    os.makedirs(tmp, exist_ok=True)
    base(t['top']).save(os.path.join(tmp, 'base.png'))
    inputs = ['-i', clip, '-loop', '1', '-i', os.path.join(tmp, 'base.png')]
    fc = [f'[0:v]crop=ih*4/3:ih:(iw-ih*4/3)/2:0,scale={W}:{GAME_H}:flags=neighbor,eq=brightness=0.04:gamma=1.35,'
          f'tpad=stop_mode=clone:stop_duration=3[g]',
          f'color=c=black:s={W}x{H}:d={DUR}[bg]',
          f'[bg][g]overlay=0:{GAME_Y}:shortest=0[v0]',
          '[v0][1:v]overlay=0:0[v1]',
          '[0:a]volume=6dB,alimiter=limit=0.95,apad[a]']   # звук гри, тиша до кінця 15 с
    last = 'v1'
    for i, (a, b, s) in enumerate(t['subs']):
        p = os.path.join(tmp, f'sub{i}.png')
        sub(s).save(p)
        inputs += ['-loop', '1', '-i', p]
        nxt = f'v{i + 2}'
        fc.append(f"[{last}][{i + 2}:v]overlay=0:{GAME_Y + GAME_H + 30}:enable='between(t,{a},{b})'[{nxt}]")
        last = nxt
    out = os.path.join(out_dir, f'whatif_niche_{lang}.mp4')
    subprocess.run([FF, '-y', *inputs, '-filter_complex', ';'.join(fc), '-map', f'[{last}]', '-map', '[a]', '-t', str(DUR),
                    '-r', '30', '-c:a', 'aac', '-b:a', '160k', '-c:v', 'libx264', '-crf', '19', '-pix_fmt', 'yuv420p', out], check=True, capture_output=True)
    print('ok', out)


if __name__ == '__main__':
    for lang in TEXT:
        build(sys.argv[1], sys.argv[2], lang)
