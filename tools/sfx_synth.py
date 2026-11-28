# Синтез звукових ефектів CHROMA-SYNTAX (без чужих семплів).
#   python3 tools/sfx_synth.py            → audio/sfx/*.wav (44.1 кГц, 16 біт, стерео)
#   python3 tools/sfx_synth.py boom zap   → лише вказані
# Потрібно: numpy, scipy.
import os, sys
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "sfx")
rng = np.random.default_rng(7)


# ---------------------------------------------------------------- примітиви
def t_(d):
    return np.arange(int(d * SR)) / SR


def env(n, a=0.002, d=None, curve=4.0, hold=0.0):
    """Атака + експоненційне згасання. n — кількість семплів."""
    x = np.ones(n)
    na = max(1, int(a * SR))
    x[:na] = np.linspace(0, 1, na) ** 0.7
    nh = int(hold * SR)
    rest = n - na - nh
    if rest > 0:
        x[na + nh:] = np.exp(-curve * np.linspace(0, 1, rest)) if d is None else np.exp(-np.arange(rest) / (d * SR))
    return x


def sweep(f0, f1, d, shape="exp"):
    n = int(d * SR)
    k = np.linspace(0, 1, n)
    f = f0 * (f1 / f0) ** k if shape == "exp" else f0 + (f1 - f0) * k
    return np.cumsum(f) / SR  # фаза в обертах


def sine(ph):
    return np.sin(2 * np.pi * ph)


def saw(ph):
    return 2 * (ph % 1.0) - 1


def square(ph, duty=0.5):
    return np.where(ph % 1.0 < duty, 1.0, -1.0)


def tri(ph):
    return 2 * np.abs(2 * (ph % 1.0) - 1) - 1


def noise(d):
    return rng.uniform(-1, 1, int(d * SR))


def brown(d):
    x = np.cumsum(rng.normal(0, 1, int(d * SR)))
    x = signal.lfilter([1, -1], [1, -0.995], x)
    return x / (np.abs(x).max() + 1e-9)


def bq(x, kind, f, q=0.707):
    """Біквад-фільтр зі сталою частотою."""
    f = np.clip(f, 20, SR * 0.45)
    if kind == "lp":
        b, a = signal.butter(2, f / (SR / 2), "low")
    elif kind == "hp":
        b, a = signal.butter(2, f / (SR / 2), "high")
    else:  # bp
        bw = f / q
        lo, hi = max(20, f - bw / 2), min(SR * 0.45, f + bw / 2)
        b, a = signal.butter(2, [lo / (SR / 2), hi / (SR / 2)], "band")
    return signal.lfilter(b, a, x)


def sweep_filter(x, kind, f0, f1, q=0.707, blocks=96):
    """Фільтр із частотою, що змінюється (поблочно з переходом стану)."""
    n = len(x)
    out = np.zeros(n)
    edges = np.linspace(0, n, blocks + 1).astype(int)
    zi = None
    for i in range(blocks):
        k = i / max(1, blocks - 1)
        f = f0 * (f1 / f0) ** k
        f = float(np.clip(f, 30, SR * 0.44))
        if kind == "bp":
            b, a = signal.iirpeak(f / (SR / 2), q)
        else:
            b, a = signal.butter(2, f / (SR / 2), "low" if kind == "lp" else "high")
        if zi is None:
            zi = signal.lfilter_zi(b, a) * 0
        seg = x[edges[i]:edges[i + 1]]
        out[edges[i]:edges[i + 1]], zi = signal.lfilter(b, a, seg, zi=zi)
    return out


def drive(x, k=2.0):
    return np.tanh(k * x) / np.tanh(k)


def crush(x, bits=6, hold=4):
    q = 2 ** bits
    y = np.round(x * q) / q
    return np.repeat(y[::hold], hold)[:len(x)]


def pad(x, d):
    n = int(d * SR)
    return np.pad(x, (0, max(0, n - len(x))))[:max(n, len(x))]


def mix(*parts):
    n = max(len(p) for p in parts)
    return sum(np.pad(p, (0, n - len(p))) for p in parts)


def at(x, sec, total=None):
    """Зсунути звук на sec секунд."""
    y = np.concatenate([np.zeros(int(sec * SR)), x])
    return pad(y, total) if total else y


def reverb(x, size=1.2, wet=0.25, damp=3500, pre=0.012):
    """Стерео-реверб: згортка з розпадним декорельованим шумом."""
    n = int(size * SR)
    irs = []
    for ch in range(2):
        ir = rng.normal(0, 1, n) * np.exp(-np.linspace(0, 6.5, n))
        ir = bq(ir, "lp", damp)
        ir = np.concatenate([np.zeros(int(pre * SR)), ir])
        irs.append(ir / np.sqrt(np.sum(ir ** 2)))
    dry = np.stack([x, x])
    tail = np.stack([signal.fftconvolve(x, ir)[:len(x) + n] for ir in irs])
    out = np.zeros((2, len(x) + n + int(pre * SR)))
    out[:, :len(x)] += dry * (1 - wet * 0.5)
    out[:, :tail.shape[1]] += tail * wet
    return out


def stereo(x, width=0.0, pan=0.0):
    """Моно → стерео; width — коротка затримка правого каналу (Хаас)."""
    d = int(width * SR)
    l = np.concatenate([x, np.zeros(d)])
    r = np.concatenate([np.zeros(d), x])
    gl, gr = np.sqrt(0.5 * (1 - pan)), np.sqrt(0.5 * (1 + pan))
    return np.stack([l * gl * 1.414, r * gr * 1.414])


def finish(st, peak=0.85, fade=0.01):
    if st.ndim == 1:
        st = np.stack([st, st])
    # обрізаємо тишу в кінці
    lvl = np.abs(st).max(axis=0)
    idx = np.where(lvl > 1e-4 * (lvl.max() + 1e-9))[0]
    if len(idx):
        st = st[:, :idx[-1] + 1]
    st = st - st.mean(axis=1, keepdims=True) * 0  # без DC-корекції — фільтри вже без постійної
    nf = min(st.shape[1], int(fade * SR))
    st[:, -nf:] *= np.linspace(1, 0, nf)
    st[:, :32] *= np.linspace(0, 1, 32)
    m = np.abs(st).max() + 1e-9
    return st / m * peak


# ---------------------------------------------------------------- звуки
S = {}


def snd(name):
    def deco(fn):
        S[name] = fn
        return fn
    return deco


@snd("jump")
def _():
    d = 0.2
    body = square(sweep(260, 620, d), 0.25) * env(int(d * SR), 0.002, curve=7)
    body = bq(body, "lp", 2600)
    air = sweep_filter(noise(d), "bp", 500, 3200, q=1.2) * env(int(d * SR), 0.01, curve=5) * 0.6
    return finish(reverb(mix(body * 0.55, air), 0.35, 0.12), 0.6)


@snd("djump")
def _():
    d = 0.24
    a = square(sweep(420, 980, d), 0.25) * env(int(d * SR), 0.002, curve=7)
    b = sine(sweep(1600, 2600, d)) * env(int(d * SR), 0.001, curve=10) * 0.3
    air = sweep_filter(noise(d), "bp", 900, 5000, q=1.4) * env(int(d * SR), 0.005, curve=5) * 0.5
    return finish(reverb(bq(mix(a * 0.5, b, air), "lp", 5000), 0.5, 0.18), 0.6)


@snd("walljump")
def _():
    d = 0.22
    thud = sine(sweep(160, 60, 0.12)) * env(int(0.12 * SR), 0.001, curve=9)
    tick = bq(noise(0.03), "bp", 2200, 2) * env(int(0.03 * SR), 0.0005, curve=8)
    air = sweep_filter(noise(d), "bp", 700, 2800, q=1.2) * env(int(d * SR), 0.01, curve=5) * 0.5
    return finish(reverb(mix(thud, tick * 0.6, air), 0.35, 0.12), 0.6)


@snd("land")
def _():
    thud = sine(sweep(120, 45, 0.14)) * env(int(0.14 * SR), 0.001, curve=8)
    grit = bq(noise(0.06), "lp", 1400) * env(int(0.06 * SR), 0.001, curve=7) * 0.5
    return finish(mix(thud, grit), 0.45)


@snd("splash")
def _():
    d = 0.6
    hit = sweep_filter(noise(d), "lp", 5200, 700, q=0.9) * env(int(d * SR), 0.002, curve=5)        # удар об воду, шум сідає
    body = sine(sweep(220, 70, 0.18)) * env(int(0.18 * SR), 0.001, curve=7) * 0.6                 # глухий «плюх»
    bub = np.zeros(int(d * SR))
    for _ in range(7):                                                                              # бульбашки, що здіймаються
        s0 = int(rng.uniform(0.06, 0.4) * SR)
        f = rng.uniform(500, 1100)
        b = sine(sweep(f, f * 1.8, 0.05)) * env(int(0.05 * SR), 0.001, curve=6) * rng.uniform(0.15, 0.35)
        bub[s0:s0 + len(b)] += b[:len(bub) - s0]
    return finish(reverb(stereo(mix(hit * 0.8, body, bub), 0.01)[0], 0.9, 0.3), 0.6)


@snd("dash")
def _():
    d = 0.32
    sw = sweep_filter(noise(d), "bp", 3800, 500, q=2.0) * env(int(d * SR), 0.02, curve=4)
    zz = saw(sweep(90, 340, d)) * env(int(d * SR), 0.005, curve=5)
    zz = sweep_filter(zz, "lp", 3000, 400)
    return finish(reverb(stereo(mix(sw, zz * 0.45), 0.004)[0], 0.4, 0.15), 0.7)


@snd("menu")
def _():
    d = 0.09
    a = sine(sweep(1320, 1320, d)) * env(int(d * SR), 0.001, curve=12)
    b = sine(sweep(1980, 1980, d)) * env(int(d * SR), 0.001, curve=16) * 0.4
    c = bq(noise(0.01), "hp", 4000) * env(int(0.01 * SR), 0.0003, curve=6) * 0.3
    return finish(reverb(mix(a, b, c), 0.4, 0.15, 6000), 0.45)


@snd("tick")
def _():
    a = sine(sweep(2600, 2200, 0.03)) * env(int(0.03 * SR), 0.0005, curve=14)
    c = bq(noise(0.012), "bp", 5000, 1.5) * env(int(0.012 * SR), 0.0002, curve=6)
    return finish(mix(a * 0.6, c), 0.32)


@snd("key")
def _():
    # механічна клавіша: натиск + відскок
    def click(f):
        return bq(noise(0.018), "bp", f, 3) * env(int(0.018 * SR), 0.0002, curve=9)
    body = sine(sweep(420, 300, 0.04)) * env(int(0.04 * SR), 0.0005, curve=10) * 0.35
    return finish(mix(click(3800), at(click(2600) * 0.5, 0.028), body), 0.4)


@snd("shift")
def _():
    # «біти зсуваються»: швидке арпеджіо FM-блипів + суб-удар
    notes = [659, 880, 1175, 1568]
    parts = []
    for i, f in enumerate(notes):
        d = 0.09
        tt = t_(d)
        mod = sine(tt * f * 2.0) * 1.6 * env(len(tt), 0.001, curve=6)
        car = np.sin(2 * np.pi * f * tt + mod) * env(len(tt), 0.001, curve=9)
        parts.append(at(car * (0.7 + 0.1 * i), 0.045 * i))
    sub = sine(sweep(110, 55, 0.25)) * env(int(0.25 * SR), 0.003, curve=6) * 0.8
    sh = sweep_filter(noise(0.3), "bp", 1200, 7000, q=3) * env(int(0.3 * SR), 0.02, curve=5) * 0.25
    return finish(reverb(stereo(mix(*parts, sub, sh), 0.006)[0], 0.8, 0.22), 0.75)


@snd("link")
def _():
    d = 0.45
    zap = np.sin(2 * np.pi * sweep(380, 1900, d) + 2.5 * sine(t_(d) * 37)) * env(int(d * SR), 0.004, curve=4)
    zap = bq(zap, "lp", 6000)
    shimmer = sum(sine(t_(d) * f) * env(int(d * SR), 0.05, curve=3) for f in (2637, 3136, 3951)) * 0.12
    crack = bq(noise(0.04), "hp", 3000) * env(int(0.04 * SR), 0.0005, curve=6) * 0.5
    return finish(reverb(stereo(mix(zap * 0.6, shimmer, crack), 0.008)[0], 1.0, 0.28), 0.7)


@snd("deny")
def _():
    out = []
    for i in range(2):
        d = 0.11
        b = mix(square(sweep(118, 112, d)), saw(sweep(176, 168, d)) * 0.6) * env(int(d * SR), 0.003, hold=0.06, curve=8)
        out.append(at(bq(drive(b, 2.5), "lp", 1800), 0.14 * i))
    return finish(reverb(mix(*out), 0.3, 0.1), 0.42)


@snd("open")
def _():
    d = 1.0
    hiss = bq(noise(0.7), "hp", 2500) * env(int(0.7 * SR), 0.005, curve=5) * 0.5
    motor = saw(sweep(70, 120, 0.8)) * env(int(0.8 * SR), 0.06, hold=0.3, curve=5)
    motor = bq(motor, "lp", 600) * 0.6
    servo = sine(sweep(420, 640, 0.7)) * env(int(0.7 * SR), 0.05, hold=0.25, curve=6) * 0.18
    clunk = mix(sine(sweep(140, 60, 0.18)) * env(int(0.18 * SR), 0.001, curve=7),
                bq(noise(0.05), "bp", 1200, 2) * env(int(0.05 * SR), 0.0005, curve=7) * 0.6)
    chime = mix(sine(t_(0.5) * 988) * env(int(0.5 * SR), 0.002, curve=6), at(sine(t_(0.5) * 1319) * env(int(0.5 * SR), 0.002, curve=6), 0.08)) * 0.18
    return finish(reverb(mix(hiss, motor, servo, at(clunk, 0.78), at(chime, 0.82)), 1.0, 0.2), 0.75)


@snd("segfault")
def _():
    d = 0.6
    tt = t_(d)
    g = saw(sweep(220, 70, d)) * (square(tt * 23) * 0.5 + 0.5)
    g = crush(g, 4, 9) * env(len(tt), 0.002, curve=3)
    crunch = bq(noise(0.25), "bp", 900, 1.5) * env(int(0.25 * SR), 0.001, curve=6)
    stutter = np.concatenate([crush(noise(0.03), 3, 5) * 0.6, np.zeros(int(0.04 * SR))] * 4)
    return finish(reverb(mix(drive(g, 2) * 0.7, crunch * 0.7, stutter * 0.4), 0.7, 0.2), 0.8)


@snd("boom")
def _():
    d = 2.6
    sub = sine(sweep(95, 28, 1.4)) * env(int(1.4 * SR), 0.002, curve=4)
    body = sweep_filter(noise(d), "lp", 5000, 120) * env(int(d * SR), 0.001, curve=5)
    rumble = bq(brown(d), "lp", 180) * env(int(d * SR), 0.05, curve=3) * 1.2
    crack = bq(noise(0.06), "hp", 1500) * env(int(0.06 * SR), 0.0003, curve=5)
    # уламки — дрібні клацання
    deb = np.zeros(int(d * SR))
    for _ in range(26):
        s = int(rng.uniform(0.15, 1.6) * SR)
        c = bq(noise(0.012), "bp", rng.uniform(1500, 5000), 3) * env(int(0.012 * SR), 0.0002, curve=8) * rng.uniform(0.1, 0.35)
        deb[s:s + len(c)] += c[:len(deb) - s]
    x = mix(drive(sub * 1.1, 1.5), body * 0.8, rumble, crack * 0.7, deb)
    return finish(reverb(x, 2.4, 0.35, 2500), 0.95)


@snd("underflow")
def _():
    d = 1.5
    tt = t_(d)
    a = saw(sweep(480, 38, d)) * (1 + 0.4 * sine(tt * sweep(14, 3, d)[-1] / d * 0 + tt * 9))
    a = sweep_filter(a, "lp", 4000, 200) * env(len(tt), 0.005, hold=0.2, curve=3)
    b = sine(sweep(240, 30, d)) * env(len(tt), 0.005, hold=0.2, curve=3) * 0.7
    return finish(reverb(mix(a * 0.6, b), 1.4, 0.3), 0.8)


@snd("death")
def _():
    notes = [880, 660, 494, 370, 277]
    parts = []
    for i, f in enumerate(notes):
        d = 0.12
        p = square(sweep(f, f * 0.94, d), 0.3) * env(int(d * SR), 0.001, curve=7)
        parts.append(at(p * (1 - 0.1 * i), 0.07 * i))
    x = crush(bq(mix(*parts), "lp", 3500), 5, 3)
    sparkle = sweep_filter(noise(0.6), "bp", 6000, 1500, q=4) * env(int(0.6 * SR), 0.01, curve=4) * 0.3
    sub = sine(sweep(160, 40, 0.4)) * env(int(0.4 * SR), 0.002, curve=6) * 0.6
    return finish(reverb(mix(x * 0.7, sparkle, sub), 0.9, 0.25), 0.75)


@snd("respawn")
def _():
    d = 0.9
    rise = sum(sine(sweep(f, f * 2, d)) for f in (330, 495, 660)) * env(int(d * SR), 0.25, curve=5) / 3
    sh = sweep_filter(noise(d), "bp", 800, 8000, q=5) * env(int(d * SR), 0.3, curve=4) * 0.35
    land = sine(sweep(220, 90, 0.2)) * env(int(0.2 * SR), 0.001, curve=7) * 0.6
    return finish(reverb(stereo(mix(rise, sh, at(land, 0.55)), 0.01)[0], 1.2, 0.3), 0.65)


@snd("charge")
def _():
    d = 1.0
    tt = t_(d)
    whine = saw(sweep(180, 1400, d)) * env(len(tt), 0.2, hold=0.6, curve=2)
    whine = sweep_filter(whine, "lp", 600, 6000) * 0.4
    arcs = np.zeros(len(tt))
    for _ in range(14):
        s = int(rng.uniform(0.1, 0.95) * SR)
        c = bq(noise(0.025), "hp", 2500) * env(int(0.025 * SR), 0.0003, curve=5) * rng.uniform(0.2, 0.5)
        arcs[s:s + len(c)] += c[:len(arcs) - s]
    hum = sine(tt * 60) * 0.3 * np.linspace(0.2, 1, len(tt))
    return finish(reverb(mix(whine, arcs, hum), 0.6, 0.15), 0.7)


@snd("win")
def _():
    chord = [523.25, 659.25, 783.99, 1046.5]
    parts = []
    for i, f in enumerate(chord):
        d = 1.6 - 0.1 * i
        tt = t_(d)
        v = (saw(tt * f) * 0.4 + sine(tt * f * 2) * 0.3 + saw(tt * f * 1.005) * 0.3)
        v = bq(v, "lp", 3200) * env(len(tt), 0.01, curve=3.2)
        parts.append(at(v, 0.09 * i))
    bell = sine(t_(1.2) * 2093) * env(int(1.2 * SR), 0.001, curve=6) * 0.25
    return finish(reverb(stereo(mix(*parts, at(bell, 0.36)), 0.012)[0], 1.8, 0.35), 0.8)


@snd("start")
def _():
    d = 0.6
    rise = sweep_filter(saw(sweep(110, 440, d)), "lp", 300, 5000) * env(int(d * SR), 0.2, curve=2)
    hit_t = t_(0.9)
    hit = sum(saw(hit_t * f) for f in (220, 277.2, 329.6, 440)) / 4
    hit = bq(hit, "lp", 2800) * env(len(hit_t), 0.003, curve=4)
    return finish(reverb(mix(rise * 0.5, at(hit, 0.55)), 1.5, 0.3), 0.8)


@snd("zone")
def _():
    def ding(f):
        tt = t_(0.7)
        return (sine(tt * f) + sine(tt * f * 2.01) * 0.25 + sine(tt * f * 3.02) * 0.08) * env(len(tt), 0.002, curve=5)
    x = mix(ding(880), at(ding(1318.5), 0.13))
    echo = at(x * 0.3, 0.22)
    return finish(reverb(mix(x, echo), 1.4, 0.3), 0.6)


@snd("thunder")
def _():
    d = 4.0
    crack = sweep_filter(noise(0.35), "hp", 4000, 600) * env(int(0.35 * SR), 0.0005, curve=6)
    rumble = bq(brown(d), "lp", 220)
    rumble *= env(len(rumble), 0.08, curve=2.6) * (0.6 + 0.4 * np.abs(bq(rng.normal(0, 1, len(rumble)), "lp", 3)) * 8).clip(0, 1.4)
    mid = bq(noise(d), "lp", 700) * env(int(d * SR), 0.02, curve=4) * 0.4
    return finish(reverb(mix(crack * 0.9, rumble * 1.3, mid), 2.5, 0.35, 1800), 0.95)


@snd("zap")
def _():
    d = 0.4
    tt = t_(d)
    buzz = square(tt * 95) * (rng.uniform(0.4, 1, len(tt)))
    buzz = bq(buzz, "bp", 1400, 0.8)
    crackle = np.zeros(len(tt))
    for _ in range(30):
        s = int(rng.uniform(0, d * 0.85) * SR)
        c = bq(noise(0.006), "hp", 3000) * rng.uniform(0.3, 1)
        crackle[s:s + len(c)] += c[:len(crackle) - s]
    hit = sweep_filter(noise(d), "bp", 6000, 900, q=3) * env(len(tt), 0.001, curve=5)
    x = mix(drive(buzz, 3) * 0.45, crackle * 0.5, hit * 0.7) * env(len(tt), 0.001, curve=4)
    return finish(reverb(x, 0.5, 0.15), 0.75)


@snd("alarm")
def _():
    d = 1.0
    tt = t_(d)
    f = np.where((tt % 0.25) < 0.125, 880, 660)
    ph = np.cumsum(f) / SR
    x = mix(square(ph, 0.4) * 0.5, saw(ph * 1.003) * 0.4)
    x = bq(x, "lp", 2400) * env(len(tt), 0.01, hold=0.7, curve=6)
    return finish(reverb(x, 1.2, 0.3), 0.55)


@snd("acid")
def _():
    d = 0.5
    x = np.zeros(int(d * SR))
    for _ in range(60):
        s = int(rng.uniform(0, d * 0.9) * SR)
        c = bq(noise(0.004), "hp", rng.uniform(3000, 8000)) * rng.uniform(0.2, 1)
        x[s:s + len(c)] += c[:len(x) - s]
    fizz = bq(noise(d), "hp", 5000) * env(int(d * SR), 0.05, curve=3) * 0.3
    return finish(mix(x, fizz), 0.45)


@snd("bot")
def _():
    parts = []
    for i, (f0, f1) in enumerate([(600, 900), (900, 520)]):
        d = 0.07
        tt = t_(d)
        mod = sine(tt * 230) * 3
        parts.append(at(np.sin(2 * np.pi * sweep(f0, f1, d) + mod) * env(len(tt), 0.002, curve=5), 0.085 * i))
    x = crush(mix(*parts), 6, 2)
    return finish(reverb(bq(x, "lp", 4000), 0.4, 0.15), 0.5)


@snd("launch")
def _():
    d = 0.5
    spring = np.sin(2 * np.pi * sweep(140, 520, 0.25)) * env(int(0.25 * SR), 0.001, curve=5)
    clank = mix(bq(noise(0.03), "bp", 1800, 3) * env(int(0.03 * SR), 0.0003, curve=8),
                sine(t_(0.12) * 310) * env(int(0.12 * SR), 0.001, curve=8) * 0.5)
    whoosh = sweep_filter(noise(d), "bp", 400, 3500, q=1.5) * env(int(d * SR), 0.03, curve=3) * 0.7
    return finish(reverb(mix(clank, spring * 0.6, whoosh), 0.6, 0.18), 0.75)


@snd("phase")
def _():
    d = 0.55
    tt = t_(d)
    swell = sum(sine(tt * f + 0.3 * sine(tt * 6)) for f in (311, 466, 622)) / 3
    swell *= np.linspace(0, 1, len(tt)) ** 2 * env(len(tt), 0.001, curve=0.01)
    cut = np.ones(len(tt)); cut[-int(0.03 * SR):] = np.linspace(1, 0, int(0.03 * SR))
    glass = bq(noise(0.2), "bp", 5200, 6) * env(int(0.2 * SR), 0.001, curve=6) * 0.5
    return finish(reverb(stereo(mix(swell * cut, at(glass, d - 0.04)), 0.01)[0], 1.0, 0.3), 0.6)


@snd("gravity")
def _():
    d = 0.9
    tt = t_(d)
    wob = np.sin(2 * np.pi * sweep(70, 260, d) + 4 * sine(tt * 7))
    wob = sweep_filter(saw(sweep(70, 260, d)) * 0.5 + wob * 0.5, "lp", 300, 2500) * env(len(tt), 0.05, curve=3)
    air = sweep_filter(noise(d), "bp", 3000, 300, q=2) * env(len(tt), 0.1, curve=3) * 0.4
    return finish(reverb(stereo(mix(wob, air), 0.012)[0], 1.2, 0.3), 0.75)


@snd("surge_in")
def _():
    # тіло розсипається на струм: стрибок угору + тріск + засмоктування в дріт
    d = 0.6
    zap = np.sin(2 * np.pi * sweep(300, 2400, 0.35) + 3 * sine(t_(0.35) * 60)) * env(int(0.35 * SR), 0.003, curve=4)
    crackle = np.zeros(int(d * SR))
    for _ in range(24):
        s0 = int(rng.uniform(0, 0.4) * SR)
        c = bq(noise(0.005), "hp", 3500) * rng.uniform(0.3, 1)
        crackle[s0:s0 + len(c)] += c[:len(crackle) - s0]
    suck = sweep_filter(noise(d), "bp", 600, 6000, q=4) * np.linspace(0, 1, int(d * SR)) ** 2 * 0.5
    return finish(reverb(stereo(mix(zap * 0.6, crackle * 0.5, suck), 0.006)[0], 0.8, 0.25), 0.7)


@snd("surge_out")
def _():
    d = 0.5
    pop = sine(sweep(1800, 220, 0.25)) * env(int(0.25 * SR), 0.001, curve=5)
    thud = sine(sweep(140, 60, 0.15)) * env(int(0.15 * SR), 0.001, curve=7) * 0.7
    fizz = bq(noise(d), "hp", 4000) * env(int(d * SR), 0.002, curve=6) * 0.35
    return finish(reverb(stereo(mix(pop * 0.7, thud, fizz), 0.008)[0], 0.7, 0.22), 0.7)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or list(S)
    for nme in names:
        st = S[nme]()
        st = np.clip(st, -1, 1)
        wavfile.write(os.path.join(OUT, nme + ".wav"), SR, (st.T * 32767).astype(np.int16))
        print(f"{nme:10s} {st.shape[1] / SR:5.2f} s")
