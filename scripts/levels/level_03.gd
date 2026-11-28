extends RefCounted
## РІВЕНЬ 03 · Розділ 2 (заготовка): ДОВГА локація для бігу (~25 000 px, 3–4 хв), без головоломок.
## Шість кварталів Нижнього Хору. Маршрут складається з бібліотеки сегментів (дахи, драбини,
## контейнери, мости, провали, труби, рампи) за сталим зерном — щоразу той самий, без повторів поспіль.
## Пізніше сюди вставляються облави, записки, арени (див. WORLD_DESIGN.md).

const DISTRICT_W := 4200.0
const DISTRICTS := ["residential", "market", "substation", "warehouse", "residential", "warehouse"]
## Чотири різні сцени на квартал — місце змінюється кожні 1050 px (18 типів).
const SCENES := [
	"street", "alley", "slums", "neon_strip",
	"market", "plaza", "subway", "construction",
	"interior", "factory", "tunnel", "server",
	"interior", "parking", "canal", "junkyard",
	"rooftop", "greenhouse", "alley", "construction",
	"parking", "tunnel", "junkyard", "depot",
]
const SPAN := DISTRICT_W * 6 / 24
const ROOFED := ["interior", "tunnel", "subway", "parking", "server", "factory", "greenhouse"]   # без вуличних ліхтарів
const W := DISTRICT_W * 6
const FLOOR := 230.0

var _built := false
var _solids := []
var _pits := []
var _lamps := []
var _gaps := []


## Маршрут складається з об'єктів САМОЇ сцени: у метро лізеш на вагон, на звалищі — на купу машин,
## у нетрях біжиш дахами халуп. Кожен solid має «вид» — 3D малює саме цей предмет (env3d._route_props).
## Висоти під рухи: низьке (18–24) — перестрибнути; середнє (36–50) — стрибок + вхопитись за край;
## високе (70–84) — подвійний стрибок + край; труба на 192–214 — проповзти присівши.
const KINDS := {
	"street": {"low": "barrier", "mid": "crate", "high": "wall", "plat": "awning", "shapes": {"vault": 3, "climb": 2, "stairs": 2, "gap": 2, "run": 2, "tower": 1}},
	"alley": {"low": "dumpster", "mid": "dumpster", "high": "wall", "plat": "grate", "shapes": {"vault": 2, "climb": 2, "stairs": 3, "tower": 2, "run": 1}},
	"slums": {"low": "crate", "mid": "shack", "high": "shack", "plat": "awning", "shapes": {"roofs": 4, "vault": 2, "gap": 1, "run": 1}},
	"neon_strip": {"low": "barrier", "mid": "crate", "high": "wall", "plat": "awning", "shapes": {"vault": 3, "stairs": 3, "climb": 1, "run": 2}},
	"market": {"low": "crate", "mid": "crate", "high": "wall", "plat": "awning", "shapes": {"vault": 3, "stairs": 3, "climb": 2, "gap": 1, "run": 1}},
	"plaza": {"low": "barrier", "mid": "pedestal", "high": "pedestal", "plat": "grate", "shapes": {"climb": 2, "tower": 2, "vault": 2, "run": 2}},
	"subway": {"low": "barrier", "mid": "train", "high": "train", "plat": "grate", "shapes": {"train": 4, "gap": 2, "vault": 1, "run": 1}},
	"construction": {"low": "barrier", "mid": "crate", "high": "wall", "plat": "scaff", "shapes": {"stairs": 4, "crawl": 2, "tower": 1, "vault": 1, "gap": 1}},
	"interior": {"low": "crate", "mid": "crate", "high": "rack", "plat": "grate", "shapes": {"climb": 2, "stairs": 2, "crawl": 2, "vault": 2, "tower": 1}},
	"factory": {"low": "crate", "mid": "vat", "high": "vat", "plat": "grate", "shapes": {"climb": 2, "stairs": 3, "crawl": 2, "gap": 1}},
	"tunnel": {"low": "barrier", "mid": "crate", "high": "wall", "plat": "grate", "shapes": {"crawl": 4, "gap": 2, "vault": 2, "run": 1}},
	"server": {"low": "crate", "mid": "rack", "high": "rack", "plat": "grate", "shapes": {"tower": 3, "crawl": 2, "stairs": 2, "vault": 1}},
	"parking": {"low": "car", "mid": "car", "high": "wall", "plat": "grate", "shapes": {"vault": 4, "crawl": 1, "run": 2, "stairs": 1}},
	"canal": {"low": "crate", "mid": "crate", "high": "wall", "plat": "grate", "shapes": {"vault": 2, "climb": 2, "stairs": 2, "run": 2}},
	"junkyard": {"low": "car", "mid": "pile", "high": "pile", "plat": "grate", "shapes": {"roofs": 3, "vault": 2, "tower": 2, "gap": 1}},
	"rooftop": {"low": "ac", "mid": "ac", "high": "wall", "plat": "grate", "shapes": {"gap": 3, "vault": 3, "climb": 1, "tower": 1}},
	"greenhouse": {"low": "planter", "mid": "planter", "high": "wall", "plat": "grate", "shapes": {"vault": 3, "stairs": 3, "run": 1}},
	"depot": {"low": "barrier", "mid": "train", "high": "train", "plat": "grate", "shapes": {"train": 4, "vault": 2, "gap": 1, "run": 1}},
}

var _props := []


func _put(r: Rect2, kind: String) -> void:
	_solids.append(r)
	_props.append([r, kind])


func _low_size(kind: String, g: RandomNumberGenerator) -> Vector2:
	match kind:
		"car": return Vector2(g.randf_range(60, 72), 20)
		"dumpster": return Vector2(48, 24)
		"planter": return Vector2(g.randf_range(70, 110), 16)
		"ac": return Vector2(40, 22)
		"crate": return Vector2(24, 22)
	return Vector2(g.randf_range(36, 50), 18)


func _seg(shape: String, x: float, k: Dictionary, g: RandomNumberGenerator) -> float:
	match shape:
		"vault":
			var sz := _low_size(k.low, g)
			_put(Rect2(x + 30, FLOOR - sz.y, sz.x, sz.y), k.low)
			return 30 + sz.x + g.randf_range(110, 180)
		"climb":
			var h := g.randf_range(38, 50)
			var w := g.randf_range(140, 300)
			_put(Rect2(x + 30, FLOOR - h, w, h), k.mid)
			return 30 + w + 150
		"tower":
			var h := g.randf_range(70, 82)
			var w := g.randf_range(60, 100)
			_put(Rect2(x + 30, FLOOR - 22, 26, 22), k.low if k.low != "car" else "crate")
			_put(Rect2(x + 56, FLOOR - h, w, h), k.high)
			return 56 + w + 170
		"stairs":
			_put(Rect2(x + 30, 196, 70, 8), k.plat)
			_put(Rect2(x + 130, 168, 80, 8), k.plat)
			_put(Rect2(x + 240, 142, g.randf_range(90, 150), 8), k.plat)
			return 420
		"crawl":
			var w := g.randf_range(80, 130)
			_put(Rect2(x + 40, 190, w, 24), "pipe")
			return 40 + w + 160
		"gap":
			var w := g.randf_range(50, 80)
			_pits.append([x + 40, x + 40 + w])
			return 40 + w + 160
		"roofs":
			var cx := x + 30
			for i in g.randi_range(2, 3):
				var h := g.randf_range(36, 56)
				var w := g.randf_range(80, 130)
				_put(Rect2(cx, FLOOR - h, w, h), k.mid)
				cx += w + g.randf_range(28, 46)
			return cx - x + 120
		"train":
			var w := g.randf_range(300, 420)
			_put(Rect2(x + 40, FLOOR - 46, w, 46), k.mid)
			return 40 + w + 170
	return g.randf_range(180, 300)


func _pick(mix: Dictionary, g: RandomNumberGenerator, prev: String) -> String:
	var total := 0
	for key in mix:
		total += mix[key]
	for _try in 6:
		var r := g.randi() % total
		for key in mix:
			r -= mix[key]
			if r < 0:
				if key != prev or key == "run":
					return key
				break
	return "run"


func _build() -> void:
	if _built:
		return
	_built = true
	var g := RandomNumberGenerator.new()
	g.seed = 20263
	var x := 0.0
	for i in SCENES.size():
		var x0 := i * SPAN
		x = maxf(x, x0) + (260.0 if i % 4 == 0 else 60.0)   # початок кварталу — чисто (чекпоінт)
		var k: Dictionary = KINDS[SCENES[i]]
		var prev := ""
		while x < x0 + SPAN - 260:
			var sh := _pick(k.shapes, g, prev)
			x += _seg(sh, x, k, g)
			prev = sh
	# підлога з провалами
	_pits.sort_custom(func(a, b): return a[0] < b[0])
	var fx := 0.0
	for p in _pits:
		_solids.append(Rect2(fx, FLOOR, p[0] - fx, 40))
		fx = p[1]
	_solids.append(Rect2(fx, FLOOR, W - fx, 40))
	# ліхтарі приблизно кожні 420 px, не над провалами і не під дахом; отвори в естакаді для дощу
	var lx := 120.0
	while lx < W - 60:
		var roofed: bool = SCENES[mini(int(lx / SPAN), SCENES.size() - 1)] in ROOFED
		if not roofed and not _pits.any(func(p): return lx > p[0] - 20 and lx < p[1] + 20):
			_lamps.append(int(lx))
		lx += g.randf_range(360, 480)
	var gx := 600.0
	while gx < W:
		_gaps.append([int(gx), 40])
		gx += g.randf_range(1400, 2200)


func info() -> Dictionary:
	_build()
	var solids := [Rect2(-20, 0, 20, 270), Rect2(W, 0, 20, 270), Rect2(0, 0, W, 20)]
	solids.append_array(_solids)
	var zones := []
	var cps := []
	for d in DISTRICTS.size():
		zones.append({"x": d * DISTRICT_W, "title": "l3.zone%d" % (d + 1), "sub": "l3.zone%d_sub" % (d + 1)})
		cps.append(Vector2(d * DISTRICT_W + 60, FLOOR))
	var spans := []
	for k in SCENES.size():
		spans.append([k * SPAN, SCENES[k]])
	return {
		"n": 3,
		"title": "l3.title",
		"world_w": W,
		"solids": solids,
		"lamps": _lamps,
		"neon": [
			[Vector2(300, 96), "l3.neon1", Color("ff6ab0")],
			[Vector2(DISTRICT_W + 600, 90), "l3.neon2", Color("40e0d0")],
			[Vector2(DISTRICT_W * 2 + 500, 90), "l3.neon3", Color("ffcf6a")],
			[Vector2(DISTRICT_W * 3 + 700, 96), "l3.neon4", Color("8fb8ff")],
			[Vector2(DISTRICT_W * 4 + 400, 96), "l3.neon1", Color("ff6ab0")],
			[Vector2(DISTRICT_W * 5 + 900, 96), "l3.neon4", Color("8fb8ff")],
		],
		"gaps": _gaps,
		"checkpoints": cps,
		"exit_rect": Rect2(W - 80, 168, 44, 62),
		"zones": zones,
		"districts": DISTRICTS,
		"scenes": spans,
		"props": _props,
		"kiosks": [],
		"covers": [],
		"unlock_vector": true,
		"unlock_not": true,
		"win_next": "l3.win_next",
	}


func build(_g) -> void:
	pass   # поки лише маршрут — облави, записки, арени додамо пізніше


func objective(_g) -> String:
	return L.t("l3.obj")


func save_flags(_g) -> Dictionary:
	return {}


func restore(_g, _f: Dictionary) -> void:
	pass


func exit_open(_g) -> bool:
	return true


func overflow_intended(_g, _gen) -> bool:
	return false


func update(_g, _delta: float) -> void:
	pass


func next_level() -> int:
	return 0
