"""Девлог 9:16 «нова атака»: ДО (старий удар) → ПІСЛЯ (комбо) → повтор у сповільненні → фінальна картка.

    python tools/devlog_attack_cut.py <before.avi> <after.avi> <out_dir>   → devlog_attack_en.mp4, devlog_attack_ua.mp4
Кліпи пише tools/attack_rec.gd (однаковий сценарій до і після змін). Звук — з гри.
"""
import os, subprocess, sys
import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

FF = imageio_ffmpeg.get_ffmpeg_exe()
W, H = 720, 1280
GAME_Y, GAME_H = 380, 540
CROP = 'crop=540:405:500:290'                 # кадр 1440×810 → ділянка навколо героя й Мисливця
FONT = 'C:/Windows/Fonts/consolab.ttf'
CYAN, PINK, INK, DIM = (90, 230, 220), (255, 90, 170), (240, 240, 248), (140, 140, 160)

# (джерело, старт, тривалість, швидкість, мітка, колір мітки, підпис)
TEXT = {
    'en': {'head': 'DEVLOG · NEW COMBAT',
           'segs': [('before', 1.6, 3.8, 1.0, 'BEFORE', PINK, 'Our fox just... stood there.\nNo swing. Only a flash.'),
                    ('after', 1.6, 3.6, 1.0, 'AFTER', CYAN, 'Jab > cross > uppercut.\nA real 3-hit combo.'),
                    ('after', 2.0, 1.4, 0.35, 'SLOW-MO', CYAN, 'Windup, strike, recover -\ndamage lands when the fist does.')],
           'end': ('Built by a team of three\nin Godot.', 'Follow for the next devlog')},
    'ua': {'head': 'ДЕВЛОГ · НОВИЙ БІЙ',
           'segs': [('before', 1.6, 3.8, 1.0, 'ДО', PINK, 'Наш лис просто... стояв.\nЖодного замаху, лише спалах.'),
                    ('after', 1.6, 3.6, 1.0, 'ПІСЛЯ', CYAN, 'Джеб > крос > аперкот.\nСправжнє комбо з трьох ударів.'),
                    ('after', 2.0, 1.4, 0.35, 'СПОВІЛЬНЕНО', CYAN, 'Замах, удар, повернення -\nурон тоді, коли долітає кулак.')],
           'end': ('Робимо командою з трьох\nу Godot.', 'Підписуйся на наступний девлог')},
}


def font(sz):
    return ImageFont.truetype(FONT, sz)


def card(head, label, col, sub):
    im = Image.new('RGB', (W, H), (4, 4, 8))
    d = ImageDraw.Draw(im)
    d.text((W // 2, 90), 'CHROMA-SYNTAX', font=font(30), fill=CYAN, anchor='mm')
    d.text((W // 2, 150), head, font=font(40), fill=INK, anchor='mm')
    d.text((W // 2, 300), label, font=font(64), fill=col, anchor='mm')
    d.multiline_text((W // 2, GAME_Y + GAME_H + 110), sub, font=font(34), fill=INK, anchor='mm', align='center', spacing=12)
    return im


def end_card(head, lines):
    im = Image.new('RGB', (W, H), (4, 4, 8))
    d = ImageDraw.Draw(im)
    d.text((W // 2, 90), 'CHROMA-SYNTAX', font=font(30), fill=CYAN, anchor='mm')
    d.text((W // 2, 150), head, font=font(40), fill=INK, anchor='mm')
    d.multiline_text((W // 2, 560), lines[0], font=font(42), fill=INK, anchor='mm', align='center', spacing=14)
    d.text((W // 2, 760), lines[1], font=font(34), fill=PINK, anchor='mm')
    return im


def run(cmd):
    subprocess.run(cmd, check=True, capture_output=True)


def build(clips, out_dir, lang):
    t = TEXT[lang]
    tmp = os.path.join(out_dir, '_atk_' + lang)
    os.makedirs(tmp, exist_ok=True)
    parts = []
    for i, (src, st, dur, speed, label, col, sub) in enumerate(t['segs']):
        png = os.path.join(tmp, f'c{i}.png')
        card(t['head'], label, col, sub).save(png)
        out = os.path.join(tmp, f's{i}.mp4')
        vt = f'setpts=PTS/{speed}' if speed != 1.0 else 'null'
        at = 'atempo=0.5,atempo=0.7' if speed != 1.0 else 'anull'
        fc = (f'[1:v]trim=start={st}:duration={dur},setpts=PTS-STARTPTS,{vt},{CROP},scale={W}:{GAME_H}:flags=neighbor,'
              f'eq=brightness=0.04:gamma=1.3[g];[0:v][g]overlay=0:{GAME_Y}:shortest=1,fps=30,format=yuv420p[v];'
              f'[1:a]atrim=start={st}:duration={dur},asetpts=PTS-STARTPTS,{at},volume=6dB,alimiter=limit=0.95[a]')
        run([FF, '-y', '-loop', '1', '-i', png, '-i', clips[src], '-filter_complex', fc, '-map', '[v]', '-map', '[a]',
             '-c:v', 'libx264', '-crf', '19', '-c:a', 'aac', '-ar', '48000', '-ac', '2', out])
        parts.append(out)
    png = os.path.join(tmp, 'end.png')
    end_card(t['head'], t['end']).save(png)
    out = os.path.join(tmp, 'end.mp4')
    run([FF, '-y', '-loop', '1', '-i', png, '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-t', '2.2', '-vf', 'fps=30,format=yuv420p',
         '-c:v', 'libx264', '-crf', '19', '-c:a', 'aac', '-shortest', out])
    parts.append(out)
    lst = os.path.join(tmp, 'list.txt')
    with open(lst, 'w') as f:
        f.writelines(f"file '{p.replace(os.sep, '/')}'\n" for p in parts)
    final = os.path.join(out_dir, f'devlog_attack_{lang}.mp4')
    run([FF, '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-c:v', 'libx264', '-crf', '19', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', final])
    print('ok', final)


if __name__ == '__main__':
    clips = {'before': sys.argv[1], 'after': sys.argv[2]}
    for lang in TEXT:
        build(clips, sys.argv[3], lang)
