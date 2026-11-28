extends RefCounted
## РІВЕНЬ 09 · ЯРУС 1 «ПІДЗЕМЕЛЛЯ» — одна карта: Тюрма (5) → Труби (6) → Цистерна (7) → Костниця (8).
## Частини — звичайні рівні зі своїми координатами; тут вони стоять одна під одною зі зсувом O і з'єднані
## вертикальними переходами, кожен — маленька сцена, а не «діра в підвал»:
##   1. ВОДОСКИД: стік каналізації впирається в ґрату колектора; повертаєш вентиль — ґрата падає, вода йде вниз,
##      і ти падаєш за нею бетонним стовбуром просто в трубу (камера дивиться в глибину).
##   2. ВОДОВИПУСК: третя труба виходить у склепіння цистерни; залізна драбина по стіні, поруч падає вода, камера
##      відходить — з тісної труби у величезний зал (як човен у Limbo: з тісного — у простір).
##   3. СХОДИ ДО КРИПТИ: кам'яний сходовий колодязь маршами туди-сюди; що нижче — то більше свічок у нішах і
##      кісток у кладці: костниця «просочується» ще до входу.
## Позаду всієї карти — товща скелі: між частинами не порожнеча, а земля.
## Частина бачить світ у своїх координатах: на час її виклику герой зсувається в її систему, її вузли
## додаються в її контейнер (зсунутий на O), а нові 3D-вузли зсуваються на O після побудови.

const BAND := 270.0
# частини: [рівень, зсув]
const PARTS := [[5, Vector2(0, 0)], [6, Vector2(1974, 270)], [7, Vector2(4441, 540)], [8, Vector2(5811, 810)]]
# вертикальні переходи між частинами: стовп, де тверді тіла вирізано (x0, x1, y0, y1), і межа смуги, яку він перетинає
const LINKS := [
	[Rect2(1990, 150, 40, 248), 270.0],     # водоскид → колектор → перша труба (до підлоги труби, y 400)
	[Rect2(4444, 500, 42, 60), 540.0],      # водовипуск третьої труби → склепіння цистерни
	[Rect2(5800, 765, 130, 271), 810.0],    # сходовий колодязь → коридор костниці (підлогу костниці не чіпаємо)
]
const LADDER := Rect2(4453, 506, 22, 232)   # драбина водовипуску: від дна труби по стіні цистерни до виступу
const STAIR := Rect2(5800, 776, 130, 264)   # сходовий колодязь: 4 марші по 11 сходинок, майданчики по краях
const PLANK := Rect2(5852, 770, 78, 4)      # дошка над колодязем — до комори-тупика (через проліт — стрибком)
# зони камери: [прямокутник, zoom (<1 — далі), погляд]
const CAM := [
	[Rect2(1930, 120, 130, 290), 0.82, Vector2(0, 40)],     # водоскид: дивимось у глибину колектора
	[Rect2(4400, 470, 130, 290), 0.6, Vector2(30, 90)],     # водовипуск: розкриття цистерни під тобою
	[Rect2(5790, 760, 150, 290), 0.8, Vector2(0, 24)],      # сходи: видно два марші разом
]

var parts := []          # [{lv, O, box}]
var _fired := {}         # для Save (сцени частин пам'ятають самі частини)
var _band := {}          # pid → смуга, з якої герой прийшов: падіння в чужу смугу не крізь перехід — загибель
var _g
var _built3d := false


func _init() -> void:
	for pd in PARTS:
		var lv = load("res://scripts/levels/level_%02d.gd" % pd[0]).new()
		lv.O = pd[1]
		if pd[0] == 8:   # порода над костницею розступається над сходовим колодязем
			lv.rock_gap = Vector2((STAIR.position.x - pd[1].x) / Env3D.S, (STAIR.end.x - pd[1].x) / Env3D.S)
		parts.append({"lv": lv, "O": pd[1], "box": null})


func info() -> Dictionary:
	var solids := []
	var props := []
	var ladders := [LADDER]
	var stairs := _stair_rects()
	var cps := []
	var zones := []
	var districts := []
	var w := 0.0
	for pt in parts:
		var o: Vector2 = pt.O
		var inf: Dictionary = pt.lv.info()
		w = maxf(w, o.x + inf.world_w)
		for r: Rect2 in inf.solids:
			solids.append(Rect2(r.position + o, r.size))
		for pr in inf.props:
			props.append([Rect2(pr[0].position + o, pr[0].size), pr[1]])
		for r: Rect2 in inf.get("ladders", []):
			ladders.append(Rect2(r.position + o, r.size))
		var zs: Array = inf.zones
		for k in zs.size():
			var z: Dictionary = zs[k].duplicate()
			z.x = z.x + o.x
			if o.y > 0.0:
				z["y"] = o.y
			zones.append(z)
			cps.append(inf.checkpoints[mini(k, inf.checkpoints.size() - 1)] + o)
			districts.append(inf.districts[mini(k, inf.districts.size() - 1)])
	var last: Dictionary = parts[-1].lv.info()
	var ex: Rect2 = last.exit_rect
	return {
		"n": 9,
		"title": "l9.title",
		"street": false,
		"paint": false,
		"col_torches": false,
		"world_w": w,
		"world_h": BAND * parts.size(),
		"solids": _cut_links(solids) + stairs + [PLANK, Rect2(-20, 0, 20, BAND * parts.size()), Rect2(w, 0, 20, BAND * parts.size())],
		"props": _cut_props(props),
		"ladders": ladders,
		"lamps": [],
		"neon": [],
		"gaps": [],
		"checkpoints": cps,
		"exit_rect": Rect2(ex.position + parts[-1].O, ex.size),
		"walk_exit": true,
		"districts": districts,
		"scenes": [[0.0, "sewer"], [parts[2].O.x, "cistern"], [parts[3].O.x, "ossuary"]],
		"zones": zones,
		"kiosks": [],
		"covers": [],
		"unlock_vector": false,
		"unlock_not": false,
		"win_next": "l8.win_next",
	}


## Вирізати стовпи переходів із твердих тіл (стелі нижніх частин, сходинки, перекриття).
func _cut_links(rects: Array) -> Array:
	var out := rects
	for l in LINKS:
		var hole: Rect2 = l[0]
		var nxt := []
		for r: Rect2 in out:
			if not r.intersects(hole):
				nxt.append(r)
				continue
			if hole.position.x > r.position.x:
				nxt.append(Rect2(r.position.x, r.position.y, hole.position.x - r.position.x, r.size.y))
			if hole.end.x < r.end.x:
				nxt.append(Rect2(hole.end.x, r.position.y, r.end.x - hole.end.x, r.size.y))
			if r.end.y > hole.end.y:   # і під отвором — теж (підлога нижньої частини)
				nxt.append(Rect2(maxf(r.position.x, hole.position.x), hole.end.y, minf(r.end.x, hole.end.x) - maxf(r.position.x, hole.position.x), r.end.y - hole.end.y))
			if r.position.y < hole.position.y:   # частина над отвором лишається (напр. стеля тунелю над люком)
				nxt.append(Rect2(maxf(r.position.x, hole.position.x), r.position.y, minf(r.end.x, hole.end.x) - maxf(r.position.x, hole.position.x), hole.position.y - r.position.y))
		out = nxt
	return out


func _cut_props(props: Array) -> Array:
	var out := []
	for pr in props:
		for r in _cut_links([pr[0]]):
			out.append([r, pr[1]])
	return out


func _part_at(y: float) -> int:
	var i := 0
	for k in parts.size():
		if y >= parts[k].O.y - 4.0:
			i = k
	return i


## Виклик частини в її координатах: герої цієї смуги зсунуті в її систему, вузли — у її контейнер.
func _with(g, k: int, f: Callable, all_players := false):
	var pt: Dictionary = parts[k]
	var o: Vector2 = pt.O
	var saved: Array[Player] = g.players
	var mine: Array[Player] = []
	for p in saved:
		if all_players or _part_at(p.global_position.y) == k:
			mine.append(p)
	for p in mine:
		p.global_position -= o
	var world0: Node2D = g.world
	if pt.box != null:
		g.world = pt.box
	g.players = mine
	g.pos_off = o
	var n3: int = g.env3d.get_child_count() if g.env3d != null else 0
	var res = f.call()
	if g.env3d != null:
		var off3 := Vector3(o.x / Env3D.S, -o.y / Env3D.S, 0.0)
		for i in range(n3, g.env3d.get_child_count()):
			var c = g.env3d.get_child(i)
			if c is Node3D:
				c.position += off3
	g.pos_off = Vector2.ZERO
	g.players = saved
	g.world = world0
	for p in mine:
		p.global_position += o
	return res


func story_lines(id: String) -> Array:
	for pt in parts:
		var ls: Array = pt.lv.story_lines(id)
		if not ls.is_empty():
			return ls
	return []


func build(g) -> void:
	_g = g
	for k in parts.size():
		var box := Node2D.new()
		box.name = "Part%d" % PARTS[k][0]
		box.position = parts[k].O
		g.world.add_child(box)
		parts[k].box = box
		_with(g, k, func(): parts[k].lv.build(g), true)


func update(g, delta: float) -> void:
	if not _built3d and g.env3d != null:
		_built3d = true
		_links_3d(g.env3d)
	for k in parts.size():
		_with(g, k, func(): parts[k].lv.update(g, delta))
	# падіння в нижню частину не крізь перехід (провал, колодязь) — загибель, а не політ крізь пів карти
	for p in g.players:
		if p.is_dead():
			continue
		var b := _part_at(p.global_position.y)
		var was: int = _band.get(p.pid, b)
		if p.is_on_floor() or b <= was:
			_band[p.pid] = b
			continue
		var ok := false
		for l in LINKS:
			if l[0].grow(6.0).has_point(p.global_position) or (absf(p.global_position.x - l[0].get_center().x) < l[0].size.x and p.global_position.y > l[1] - 40.0 and p.global_position.y < l[1] + 300.0):
				ok = true
		if ok:
			_band[p.pid] = b
		elif p.global_position.y > parts[b].O.y + 30.0:
			p.kill(L.t("msg.fell"))
			_band.erase(p.pid)


## Марші сходового колодязя (у площині гри марші не можуть іти один під одним без запасу над головою):
## A праворуч-униз → короткий майданчик → крок за край у проміжок біля стіни (зіскок 36 px) → B ліворуч-униз
## під маршем A (запас над головою росте) → майданчик → зіскок біля лівої стіни → C праворуч-униз до підлоги костниці.
func _stair_rects() -> Array:
	var x0 := STAIR.position.x
	var out := [Rect2(x0, STAIR.position.y, 6.0, 6.0)]   # поріг: перша сходинка одразу від підлоги коридору
	for i in 11:   # марш A
		out.append(Rect2(x0 + 6.0 + 9.0 * i, STAIR.position.y + 6.0 * (i + 1), 9.0, 6.0))
	out.append(Rect2(x0 + 105.0, 842.0, 8.0, 6.0))             # майданчик A (за ним — проміжок 17 px до стіни)
	for i in 11:   # марш B: від правої стіни ліворуч, униз
		out.append(Rect2(x0 + 121.0 - 9.0 * i, 884.0 + 6.0 * i, 9.0, 6.0))
	out.append(Rect2(x0 + 17.0, 950.0, 14.0, 6.0))             # майданчик B (ліворуч від нього — проміжок до стіни)
	for i in 9:   # марш C: від лівої стіни праворуч, униз — до підлоги костниці (1040)
		out.append(Rect2(x0 + 1.0 + 9.0 * i, 986.0 + 6.0 * i, 9.0, 6.0))
	return out


func cam_hint(pos: Vector2) -> Dictionary:
	var k := _part_at(pos.y)
	if parts[k].lv.has_method("cam_hint"):
		var h: Dictionary = parts[k].lv.cam_hint(pos - parts[k].O)
		if not h.is_empty():
			return h
	for c in CAM:
		if c[0].has_point(pos):
			return {"zoom": c[1], "look": c[2]}
	return {}


func no_grab(pos: Vector2) -> bool:
	for l in LINKS:
		if l[0].grow_individual(14.0, 0.0, 14.0, 0.0).has_point(pos):
			return true
	return false


## 3D переходів і товщі скелі.
func _links_3d(e) -> void:
	var S: float = Env3D.S
	var rock = e._tmat("l9_rock", "concrete", 4.0, Color(0.3, 0.27, 0.24), 1.0)
	var stone = e._tmat("cat_stone", "brick", 3.2, Color(0.6, 0.53, 0.46), 1.0)
	var conc = e._tmat("l6_conc", "concrete", 1.6, Color(0.5, 0.52, 0.46), 0.85)
	var rust = e._tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4)
	var W: float = _g.world_w
	var H := BAND * parts.size()
	# товща скелі позаду всієї карти: між частинами — земля, а не чорна порожнеча
	e._box2d(Rect2(-40, -40, W + 80, H + 80), -9.0, -7.6, rock)
	# 1) колектор водоскиду: бетонні кільця стовбура, ржаві скоби, зелене світло труб унизу
	var c1: Rect2 = LINKS[0][0]
	var cx := c1.get_center().x
	var y := 180.0
	while y < 395.0:
		e._box2d(Rect2(c1.position.x - 14, y, c1.size.x + 28, 5), -2.2, -1.5, conc)
		y += 22.0
	e._box2d(Rect2(c1.position.x - 12, 176, c1.size.x + 24, 222), -2.6, -2.2, conc)   # задня стінка стовбура
	for sx in [c1.position.x - 16.0, c1.end.x + 6.0]:
		e._box2d(Rect2(sx, 176, 10, 222), -2.6, -0.4, conc)
	for k in 7:   # скоби-сходинки в стінці колектора
		e._box(Vector3(0.7, 0.06, 0.25), Env3D.to3(cx, 200 + k * 26, -2.0), rust)
	e._soft_omni(Env3D.to3(cx, 260, -0.6), Color(0.55, 0.8, 0.45), 6.0, 10.0)
	e._soft_omni(Env3D.to3(cx, 360, -0.6), Color(0.55, 0.8, 0.45), 6.0, 10.0)
	# 2) водовипуск: гирло труби в склепінні цистерни, з нього падає вода; драбина по стіні (меші — частина 5)
	var c2: Rect2 = LINKS[1][0]
	e.flow(Vector3(0.9, (770.0 - 512.0) / S, 0.5), Env3D.to3(c2.end.x - 6.0, (512.0 + 770.0) * 0.5, -0.9), Color(0.2, 0.24, 0.26), Vector2(0.0, 2.2), Vector2(1.0, 8.0))
	for k in 14:   # кільце-фланець гирла труби
		var a := PI * k / 13.0
		var fl = e._box(Vector3(0.4, 0.3, 0.4), Env3D.to3(c2.get_center().x, 545, 0.0) + Vector3(cos(a) * 1.5, 0, -sin(a) * 1.5 - 0.4), rust)
		fl.rotation.y = a
	e._soft_omni(Env3D.to3(c2.get_center().x, 600, 1.0), Color(0.6, 0.72, 0.95), 5.0, 14.0)
	# 3) сходи до крипти: кам'яні сходинки й майданчики, стіни колодязя, свічки й кістки — що нижче, то більше
	var stair_wall = e._tmat("l9_stairwall", "brick", 2.6, Color(0.85, 0.74, 0.62), 1.0)
	e._box2d(Rect2(STAIR.position.x - 6, STAIR.position.y - 6, STAIR.size.x + 12, STAIR.size.y + 12), -2.8, -2.2, stair_wall)
	for lp in [Vector2(STAIR.end.x - 10, 822), Vector2(STAIR.position.x + 16, 928), Vector2(STAIR.get_center().x, 1000)]:   # смолоскипи на майданчиках
		e.torch(Env3D.to3(lp.x, lp.y, -2.0), 6.0, 10.0)
	for r: Rect2 in _stair_rects():   # суцільні марші: кожна сходинка — кам'яний блок углиб, разом — пилка без щілин
		e._box2d(Rect2(r.position.x, r.position.y, r.size.x, 18.0), -1.9, 0.7, stone)
	# вхід у колодязь: кам'яна арка в задній стіні над першою сходинкою (за площиною гри — не «стіна, крізь яку йдеш»)
	for jx in [STAIR.position.x - 4.0, STAIR.position.x + 44.0]:
		e._box2d(Rect2(jx, 728, 8, 42), -2.2, -1.7, stone)
	e._box2d(Rect2(STAIR.position.x - 6.0, 722, 60, 8), -2.2, -1.7, stone)
	e._box2d(Rect2(PLANK.position.x, PLANK.position.y, PLANK.size.x, 4), -1.6, 0.6, e._tmat("rt_wood", "wood", 1.0, Color(0.5, 0.4, 0.3), 0.9))
	if OssuaryHall._lib.is_empty():
		var sc: Node = load("res://art/models/bones.glb").instantiate()
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			OssuaryHall._lib[String(mi.name)] = mi.mesh
		sc.free()
	var bone := StandardMaterial3D.new()
	bone.vertex_color_use_as_albedo = true
	bone.roughness = 0.9
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for f in 4:
		var fy := STAIR.position.y + 33.0 + 66.0 * f
		for k in 1 + f:   # свічки в нішах: що глибше — то більше
			var nx := STAIR.position.x + 20.0 + rng.randf() * (STAIR.size.x - 40.0)
			e._box(Vector3(0.5, 0.6, 0.3), Env3D.to3(nx, fy - 14.0, -2.25), e._mat("l9_niche", Color("0a0806"), 1.0))
			e._box(Vector3(0.07, 0.16, 0.07), Env3D.to3(nx, fy - 11.0, -2.15), e._mat("de_candle", Color("d8c8a0"), 0.8, Color("ffb060"), 1.2))
			e._soft_omni(Env3D.to3(nx, fy - 16.0, -1.4), Color(1.0, 0.66, 0.36), 1.6 + f * 0.4, 5.0)
		for k in f * 4:   # кістки в кладці — з'являються на нижніх маршах
			var nm := "skull_%02d" % rng.randi_range(0, 9) if k % 3 == 0 else "bone_end"
			if not OssuaryHall._lib.has(nm):
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = OssuaryHall._lib.get(nm + "_lo", OssuaryHall._lib[nm])
			mi.material_override = bone
			mi.position = Env3D.to3(STAIR.position.x + 8.0 + rng.randf() * (STAIR.size.x - 16.0), fy - 4.0 - rng.randf() * 40.0, -2.3)
			mi.scale = Vector3.ONE * (1.3 if k % 3 == 0 else 2.0)
			mi.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0.0) if k % 3 else Vector3(0, rng.randf_range(-0.4, 0.4), 0)
			e.add_child(mi)


func _part_of(p) -> int:
	return _part_at(p.global_position.y)


func on_act(g, p) -> bool:
	var k := _part_of(p)
	return parts[k].lv.has_method("on_act") and _with(g, k, func(): return parts[k].lv.on_act(g, p))


func on_punch(g, p) -> bool:
	var k := _part_of(p)
	return parts[k].lv.has_method("on_punch") and _with(g, k, func(): return parts[k].lv.on_punch(g, p))


func speed_mult(p) -> float:
	var k := _part_of(p)
	if not parts[k].lv.has_method("speed_mult"):
		return 1.0
	return _with(_g, k, func(): return parts[k].lv.speed_mult(p))


func current_at(p) -> float:
	var k := _part_of(p)
	if not parts[k].lv.has_method("current_at"):
		return 0.0
	return _with(_g, k, func(): return parts[k].lv.current_at(p))


func objective(g) -> String:
	var k := _part_of(g.players[0])
	return _with(g, k, func(): return parts[k].lv.objective(g))


func on_event(g, id: String) -> void:
	for k in parts.size():
		if parts[k].lv.has_method("on_event"):
			_with(g, k, func(): parts[k].lv.on_event(g, id))


func save_flags(g) -> Dictionary:
	var f := {}
	for k in parts.size():
		if parts[k].lv.has_method("save_flags"):
			f[str(k)] = _with(g, k, func(): return parts[k].lv.save_flags(g), true)
	return f


func restore(g, f: Dictionary) -> void:
	for k in parts.size():
		if f.has(str(k)) and parts[k].lv.has_method("restore"):
			_with(g, k, func(): parts[k].lv.restore(g, f[str(k)]), true)


func exit_open(g) -> bool:
	return _with(g, parts.size() - 1, func(): return parts[-1].lv.exit_open(g), true)


func overflow_intended(_g2, _gen) -> bool:
	return false


func next_level() -> int:
	return 0   # кінець ярусу 1 (далі — Ливарня, коли буде рівень)
