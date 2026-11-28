"""Органічні моделі черепів і кісток для Костниці: SDF-форми → marching cubes → glTF (art/models/bones.glb).

    python tools/bones_gen.py         (потрібно: numpy, scikit-image, fast-simplification)

10 черепів (skull_00..09), 10 кісток (bone_00..09) і торець кістки для кістяних стін (bone_end).
Затінення западин (очниці, ніс, щілини між зубами) запікається у кольори вершин — без текстур.
Осі: x — праворуч, y — угору, z — уперед (обличчя черепа дивиться в +z). Одиниці — метри.
"""
import json, os, struct
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "models", "bones.glb")
rng = np.random.default_rng(11)


# ------------------------------------------------------------------ SDF-примітиви (p: (..., 3))
def V(*a):
    return np.array(a, dtype=np.float64)


def sphere(p, c, r):
    return np.linalg.norm(p - c, axis=-1) - r


def ellipsoid(p, c, r):
    q = (p - c) / r
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / r, axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def capsule(p, a, b, r):
    pa = p - a
    ba = b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0.0, 1.0)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - r


def cone_capsule(p, a, b, ra, rb):
    """Капсула, що тоншає від ra до rb (стовбур кістки)."""
    pa = p - a
    ba = b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0.0, 1.0)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)


def rbox(p, c, b, r):
    q = np.abs(p - c) - b
    return np.linalg.norm(np.maximum(q, 0.0), axis=-1) + np.minimum(np.max(q, axis=-1), 0.0) - r


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def smax(a, b, k):   # згладжене віднімання: smax(форма, -вирізка)
    return -smin(-a, -b, k)


def rot_x(p, c, ang):
    q = p - c
    ca, sa = np.cos(ang), np.sin(ang)
    y = q[..., 1] * ca - q[..., 2] * sa
    z = q[..., 1] * sa + q[..., 2] * ca
    return np.stack([q[..., 0], y, z], axis=-1) + c


def vnoise(p, f):
    """Гладкий шум (сума синусів) — вивітрювання, нерівний злам."""
    return (np.sin(p[..., 0] * f * 1.7 + 1.3) * np.sin(p[..., 1] * f * 2.3 + 0.7) * np.sin(p[..., 2] * f * 1.9 + 2.1)
            + 0.5 * np.sin(p[..., 0] * f * 4.1 + p[..., 2] * f * 3.3) * np.sin(p[..., 1] * f * 3.7))


# ------------------------------------------------------------------ череп
def skull_sdf(p, o):
    s = o.get("scale", V(1, 1, 1))
    p = p / s
    cr = o.get("cranium", V(0.072, 0.078, 0.092))
    d = ellipsoid(p, V(0, 0.035, -0.01), cr)
    d = smin(d, ellipsoid(p, V(0, -0.022, 0.05), V(0.047, 0.042, 0.04)), 0.022)             # лицевий відділ (овальний)
    brow = o.get("brow", 0.014)
    d = smin(d, capsule(p, V(-0.044, 0.013, 0.07), V(0.044, 0.013, 0.07), brow), 0.012)   # надбрівна дуга
    cw = o.get("cheek", 1.0)
    for sx in (-1, 1):
        d = smin(d, ellipsoid(p, V(sx * 0.045 * cw, -0.012, 0.058), V(0.017, 0.018, 0.015)), 0.01)   # вилиця
        d = smin(d, capsule(p, V(sx * 0.052 * cw, -0.014, 0.045), V(sx * 0.066 * cw, -0.012, -0.005), 0.008), 0.008)   # дуга
        d = smax(d, -ellipsoid(p, V(sx * 0.088, 0.0, 0.005), V(0.024, 0.032, 0.04)), 0.01)   # скронева западина
    d = smin(d, ellipsoid(p, V(0, -0.05, 0.058), V(0.032, 0.016, 0.024)), 0.012)          # верхня щелепа
    eye = o.get("eye", 1.0)
    for sx in (-1, 1):
        d = smax(d, -ellipsoid(p, V(sx * 0.026, -0.004, 0.085), V(0.019, 0.017, 0.03) * eye), 0.006)   # очниці
    d = smax(d, -ellipsoid(p, V(0, -0.03, 0.09), V(0.008, 0.014, 0.022)), 0.004)           # носова западина
    d = smax(d, -ellipsoid(p, V(0, -0.06, -0.06), V(0.03, 0.03, 0.04)), 0.01)              # потилична основа
    # зуби верхнього ряду
    miss = o.get("missing", set())
    for i in range(10):
        if i in miss:
            continue
        a = -1.05 + i * (2.1 / 9)
        c = V(np.sin(a) * 0.029, -0.064, 0.047 + np.cos(a) * 0.029)
        d = np.minimum(d, rbox(p, c, V(0.0038, 0.0068, 0.0036), 0.0018))
    if o.get("jaw", True):
        pj = rot_x(p, V(0, -0.045, -0.01), o.get("jaw_open", 0.0))
        j = 1e9
        for i in range(12):   # підкова нижньої щелепи
            a0 = -1.35 + i * (2.7 / 12)
            a1 = a0 + 2.7 / 12
            j = np.minimum(j, capsule(pj, V(np.sin(a0) * 0.036, -0.084, 0.036 + np.cos(a0) * 0.036), V(np.sin(a1) * 0.036, -0.084, 0.036 + np.cos(a1) * 0.036), 0.0085))
        for sx in (-1, 1):   # висхідні гілки до скроні
            j = smin(j, capsule(pj, V(sx * 0.04, -0.082, 0.004), V(sx * 0.047, -0.03, -0.004), 0.008), 0.006)   # гілка — під вилицею, до скроні
        j = smin(j, ellipsoid(pj, V(0, -0.09, 0.072), V(0.013, 0.01, 0.008)), 0.006)       # підборіддя
        for i in range(10):
            if (i + 10) in miss:
                continue
            a = -1.0 + i * (2.0 / 9)
            c = V(np.sin(a) * 0.028, -0.074, 0.043 + np.cos(a) * 0.028)
            j = np.minimum(j, rbox(pj, c, V(0.0034, 0.006, 0.0032), 0.0016))
        d = np.minimum(d, j)
    for c, r in o.get("holes", []):   # проломи
        d = smax(d, -sphere(p, c, r), 0.004)
    if "crack" in o:   # тріщина: тонка шпарина площиною
        n, off = o["crack"]
        d = np.maximum(d, -(np.abs(p @ n - off) - 0.0018 - 0.0012 * vnoise(p, 60)))
    if o.get("weather", 0.0) > 0:
        d = d + o["weather"] * vnoise(p, 90) * 0.0018
    return d * np.min(s)


SKULLS = [
    {"jaw": True},
    {"jaw": False},
    {"jaw": True, "scale": V(0.96, 0.95, 1.1), "cranium": V(0.068, 0.076, 0.1)},              # витягнутий
    {"jaw": False, "cranium": V(0.078, 0.08, 0.088), "crack": (V(0.6, 0.8, 0.0) / 1.0, 0.07)}, # круглий, тріснутий
    {"jaw": False, "holes": [(V(-0.03, 0.08, -0.06), 0.04)]},                                  # проломлений
    {"jaw": False, "scale": V(0.8, 0.8, 0.8), "eye": 1.15, "cranium": V(0.078, 0.082, 0.09)},  # дитячий
    {"jaw": True, "jaw_open": 0.35},                                                          # відкрита щелепа
    {"jaw": True, "missing": {1, 4, 5, 8, 12, 13, 17}, "holes": [(V(0.075, 0.03, 0.0), 0.012)]},
    {"jaw": False, "weather": 1.0, "missing": {0, 2, 6, 9}},                                   # вивітрений
    {"jaw": True, "brow": 0.019, "cheek": 1.12, "scale": V(1.06, 1.0, 1.0)},                   # масивний
]


# ------------------------------------------------------------------ кістки
def knob(p, c, axis_r):
    return ellipsoid(p, c, axis_r)


def femur(p, broken=False):
    d = cone_capsule(p, V(0.0, -0.19, 0.0), V(0.004, 0.0, 0.004), 0.013, 0.012)
    d = smin(d, cone_capsule(p, V(0.004, 0.0, 0.004), V(0.0, 0.17, 0.0), 0.012, 0.014), 0.01)
    d = smin(d, capsule(p, V(0.0, 0.175, 0.0), V(0.032, 0.205, 0.0), 0.011), 0.01)          # шийка
    d = smin(d, sphere(p, V(0.042, 0.212, 0.0), 0.021), 0.006)                              # головка
    d = smin(d, ellipsoid(p, V(-0.014, 0.195, 0.0), V(0.016, 0.022, 0.015)), 0.01)          # вертлюг
    for sx in (-1, 1):
        d = smin(d, sphere(p, V(sx * 0.017, -0.212, 0.006), 0.02), 0.012)                  # виростки
    d = smax(d, -ellipsoid(p, V(0, -0.23, 0.0), V(0.006, 0.02, 0.03)), 0.004)               # міжвиросткова ямка
    if broken:   # злам: відрізано верх нерівною площиною
        d = np.maximum(d, p[..., 1] - 0.02 - 0.012 * vnoise(p, 120))
    return d


def tibia(p):
    d = cone_capsule(p, V(0, -0.18, 0), V(0, 0.15, 0.004), 0.010, 0.015)
    d = smin(d, ellipsoid(p, V(0, 0.18, 0.004), V(0.033, 0.013, 0.027)), 0.018)             # плато
    d = smin(d, ellipsoid(p, V(0.004, -0.19, 0), V(0.018, 0.012, 0.015)), 0.01)
    d = smin(d, ellipsoid(p, V(-0.016, -0.2, 0.003), V(0.006, 0.014, 0.007)), 0.005)        # кісточка
    return d


def humerus(p):
    d = cone_capsule(p, V(0, -0.14, 0), V(0, 0.13, 0), 0.010, 0.012)
    d = smin(d, sphere(p, V(0.008, 0.15, -0.008), 0.021), 0.01)                             # головка
    d = smin(d, capsule(p, V(-0.021, -0.15, 0.004), V(0.021, -0.15, 0.004), 0.011), 0.01)   # блок
    return d


def radius(p):
    d = cone_capsule(p, V(0, -0.12, 0), V(0, 0.12, 0), 0.009, 0.006)
    d = smin(d, sphere(p, V(0, 0.125, 0), 0.01), 0.004)
    d = smin(d, ellipsoid(p, V(0.004, -0.125, 0), V(0.014, 0.01, 0.01)), 0.006)
    return d


def rib(p):
    d = 1e9
    for i in range(14):
        a0 = 0.15 + i * 0.16
        a1 = a0 + 0.16
        c0 = V(np.cos(a0) * 0.12, np.sin(a0) * 0.12 - 0.08, 0.0)
        c1 = V(np.cos(a1) * 0.12, np.sin(a1) * 0.12 - 0.08, 0.0)
        d = np.minimum(d, capsule(p * V(1, 1, 1.6), c0, c1, 0.0055))   # сплюснуте
    return d


def vertebra(p):
    p = p / 1.6   # поперековий хребець — більший за грудний
    return _vertebra(p) * 1.6


def _vertebra(p):
    d = ellipsoid(p, V(0, 0, 0.012), V(0.022, 0.012, 0.019))                                # тіло
    d = smin(d, capsule(p, V(-0.014, 0.003, -0.012), V(0.014, 0.003, -0.012), 0.006), 0.006)   # дуга
    d = smin(d, capsule(p, V(0, 0.003, -0.016), V(0, -0.012, -0.045), 0.005), 0.005)        # остистий
    for sx in (-1, 1):
        d = smin(d, capsule(p, V(sx * 0.01, 0.004, -0.008), V(sx * 0.035, 0.008, -0.014), 0.0045), 0.004)
    d = smax(d, -ellipsoid(p, V(0, 0.003, -0.006), V(0.008, 0.02, 0.007)), 0.003)           # хребтовий канал
    return d


def pelvis(p):
    d = ellipsoid(p, V(0, 0.03, 0), V(0.075, 0.062, 0.011))                                 # пласке крило клубової кістки
    d = smin(d, capsule(p, V(-0.07, 0.05, 0.0), V(0.07, 0.07, 0.0), 0.009), 0.01)           # гребінь
    d = smax(d, -ellipsoid(p, V(0.0, 0.03, 0.018), V(0.05, 0.04, 0.012)), 0.01)             # увігнутість крила
    d = smin(d, ellipsoid(p, V(0.0, -0.035, 0.012), V(0.03, 0.028, 0.026)), 0.016)          # тіло біля западини
    d = smax(d, -sphere(p, V(0.0, -0.035, 0.036), 0.019), 0.004)                            # кульшова западина
    d = smin(d, capsule(p, V(0.005, -0.055, 0.0), V(-0.035, -0.105, 0.012), 0.012), 0.012)  # сіднична кістка
    d = smin(d, capsule(p, V(0.02, -0.055, 0.01), V(0.06, -0.09, 0.02), 0.008), 0.01)       # лобкова
    return d


def clavicle(p):
    d = 1e9
    pts = [V(-0.07, 0, 0.0), V(-0.035, 0.002, 0.012), V(0.0, 0.0, 0.008), V(0.035, -0.002, -0.006), V(0.07, 0.0, -0.002)]
    for a, b in zip(pts, pts[1:]):
        d = np.minimum(d, capsule(p, a, b, 0.006))
    d = smin(d, ellipsoid(p, V(0.072, 0, -0.002), V(0.01, 0.006, 0.009)), 0.004)
    return d


def scapula(p):
    q = p * V(1, 1, 4.0)
    d = rbox(q, V(0, 0, 0), V(0.05, 0.065, 0.004 * 4.0), 0.012) / 4.0
    d = smax(d, -(p[..., 0] + p[..., 1] * 0.8 + 0.08), 0.01)                                # треугольна форма
    d = smin(d, capsule(p, V(-0.05, 0.04, 0.006), V(0.05, 0.03, 0.006), 0.005), 0.004)      # ость
    d = smin(d, sphere(p, V(0.055, 0.055, 0.002), 0.012), 0.006)                            # суглобова
    return d


def bone_end(p):
    """Торець довгої кістки, що стирчить зі стіни: короткий стовбур і два виростки (дивиться в +z)."""
    d = capsule(p, V(0, 0, -0.05), V(0, 0, 0.0), 0.016)
    for sx in (-1, 1):
        d = smin(d, sphere(p, V(sx * 0.011, 0.0, 0.008), 0.015), 0.008)
    d = smax(d, -ellipsoid(p, V(0, -0.012, 0.012), V(0.004, 0.012, 0.012)), 0.003)
    return d


BONES = [
    ("femur", lambda p: femur(p), (V(-0.05, -0.25, -0.04), V(0.07, 0.25, 0.04))),
    ("tibia", tibia, (V(-0.045, -0.22, -0.04), V(0.045, 0.21, 0.04))),
    ("humerus", humerus, (V(-0.04, -0.17, -0.04), V(0.04, 0.18, 0.035))),
    ("radius", radius, (V(-0.025, -0.15, -0.02), V(0.025, 0.15, 0.02))),
    ("rib", rib, (V(-0.13, -0.1, -0.02), V(0.13, 0.06, 0.02))),
    ("vertebra", vertebra, (V(-0.072, -0.04, -0.096), V(0.072, 0.04, 0.064))),
    ("pelvis", pelvis, (V(-0.085, -0.12, -0.03), V(0.085, 0.1, 0.06))),
    ("clavicle", clavicle, (V(-0.09, -0.015, -0.02), V(0.09, 0.015, 0.025))),
    ("scapula", scapula, (V(-0.08, -0.1, -0.03), V(0.08, 0.1, 0.03))),
    ("femur_broken", lambda p: femur(p, True), (V(-0.05, -0.25, -0.04), V(0.07, 0.06, 0.04))),
]


# ------------------------------------------------------------------ меш: marching cubes, нормалі, запечене затінення
def build(sdf, lo, hi, step, tris=3000):
    lo = lo - step * 2
    hi = hi + step * 2
    n = np.ceil((hi - lo) / step).astype(int) + 1
    xs = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    g = np.stack(np.meshgrid(*xs, indexing="ij"), axis=-1)
    vol = sdf(g)
    verts, faces, _, _ = marching_cubes(vol, 0.0, spacing=(step, step, step))
    verts = verts + lo
    if len(faces) > tris:   # спрощення сітки до бюджету; нормалі й затінення далі — заново з SDF
        verts, faces = fast_simplification.simplify(verts.astype(np.float32), faces.astype(np.int32), 1.0 - tris / len(faces))
        verts = verts.astype(np.float64)
    e = step * 0.5
    def f(q):
        return sdf(q)
    nrm = np.stack([f(verts + V(e, 0, 0)) - f(verts - V(e, 0, 0)),
                    f(verts + V(0, e, 0)) - f(verts - V(0, e, 0)),
                    f(verts + V(0, 0, e)) - f(verts - V(0, 0, e))], axis=-1)
    nrm /= np.maximum(np.linalg.norm(nrm, axis=-1, keepdims=True), 1e-9)
    # обхід трикутників — проти годинникової, якщо дивитись ззовні (glTF)
    a, b, c = verts[faces[:, 0]], verts[faces[:, 1]], verts[faces[:, 2]]
    fn = np.cross(b - a, c - a)
    if np.mean(np.sum(fn * nrm[faces[:, 0]], axis=-1)) < 0:
        faces = faces[:, ::-1]
    # затінення западин (SDF ambient occlusion) → колір вершини
    ao = np.zeros(len(verts))
    h = 0.007
    for i in range(1, 7):
        dist = f(verts + nrm * h * i)
        ao += np.maximum(0.0, h * i - dist) / (1.6 ** i)
    ao = np.clip(1.0 - ao * 70.0, 0.0, 1.0) ** 1.6
    # кольори glTF — лінійні (на екрані світлішають), тож база темніша, а плями й западини контрастніші
    stain = np.clip(0.5 + 0.6 * vnoise(verts, 75) + 0.3 * vnoise(verts * 1.7 + 0.3, 140), 0.0, 1.0)   # плями віку
    base = np.array([0.6, 0.52, 0.38])
    dirt = np.array([0.22, 0.16, 0.09])
    col = base[None, :] * (1 - stain[:, None] * 0.7) + dirt[None, :] * stain[:, None] * 0.7
    col = col * (0.06 + 0.94 * ao[:, None])
    return verts.astype(np.float32), nrm.astype(np.float32), col.astype(np.float32), faces.astype(np.uint32)


# ------------------------------------------------------------------ glTF (.glb), кілька мешів-вузлів
def write_glb(path, meshes):
    bin_ = bytearray()
    views, accs, gl_meshes, nodes = [], [], [], []

    def add(arr, target, comp, typ, mm=False):
        while len(bin_) % 4:
            bin_.append(0)
        off = len(bin_)
        bin_.extend(arr.tobytes())
        views.append({"buffer": 0, "byteOffset": off, "byteLength": arr.nbytes, "target": target})
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.shape[0] if arr.ndim > 1 else arr.size), "type": typ}
        if mm:
            acc["min"] = arr.min(axis=0).tolist()
            acc["max"] = arr.max(axis=0).tolist()
        accs.append(acc)
        return len(accs) - 1

    for name, (v, nrm, col, fc) in meshes:
        ip = add(v, 34962, 5126, "VEC3", True)
        inn = add(nrm, 34962, 5126, "VEC3")
        ic = add(col, 34962, 5126, "VEC3")
        ii = add(fc.reshape(-1), 34963, 5125, "SCALAR")
        gl_meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": ip, "NORMAL": inn, "COLOR_0": ic}, "indices": ii}]})
        nodes.append({"name": name, "mesh": len(gl_meshes) - 1})
    gl = {"asset": {"version": "2.0", "generator": "chroma-syntax bones_gen.py"}, "scene": 0,
          "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": gl_meshes,
          "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
    js = json.dumps(gl, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    while len(bin_) % 4:
        bin_.append(0)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
        fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        fh.write(struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))


if __name__ == "__main__":
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    meshes = []
    for i, o in enumerate(SKULLS):
        m = build(lambda p, o=o: skull_sdf(p, o), V(-0.1, -0.12, -0.12), V(0.1, 0.13, 0.12), 0.0035, 2800)
        meshes.append(("skull_%02d" % i, m))
        meshes.append(("skull_%02d_lo" % i, build(lambda p, o=o: skull_sdf(p, o), V(-0.1, -0.12, -0.12), V(0.1, 0.13, 0.12), 0.0045, 500)))   # для гри: камера далеко
        print("skull_%02d  %6d tris" % (i, len(m[3])))
    for i, (nm, fn, (lo, hi)) in enumerate(BONES):
        m = build(fn, lo, hi, 0.0035, 1200)
        meshes.append(("bone_%02d" % i, m))
        meshes.append(("bone_%02d_lo" % i, build(fn, lo, hi, 0.0045, 160)))
        print("bone_%02d %-13s %6d tris" % (i, nm, len(m[3])))
    m = build(bone_end, V(-0.035, -0.025, -0.06), V(0.035, 0.025, 0.03), 0.004, 160)
    meshes.append(("bone_end", m))
    meshes.append(("bone_end_lo", build(bone_end, V(-0.035, -0.025, -0.06), V(0.035, 0.025, 0.03), 0.005, 36)))
    print("bone_end      %6d tris" % len(m[3]))
    write_glb(OUT, meshes)
    print("→", os.path.normpath(OUT))
