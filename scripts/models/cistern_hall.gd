extends PrisonBlock
class_name CisternHall
## Модель 4 · Цистерна (ярус 1, найдавніша кладка): величезний затоплений зал — ліс кам'яних колон
## із капітелями, хрестові склепіння з клинчастих каменів, темна вода по пояс. Світло — лише з колодязів
## у склепінні (м'яке, холодне). Шлюзи в задній стіні з воротом і ланцюгами (рівень води), уздовж стіни —
## вузький прохід. Для паркуру: обламані колони-пеньки у воді, ланцюги зі склепіння, дошки-містки.
## У дальньому кінці — пролом зі щурячим гніздом (сміття, кістки, лахміття). Техніка як на всіх ярусах:
## кабель під склепінням і електронний блок на воротах шлюзу.
## Зал іде вздовж X; задня стіна — z = BACK, площина гри — z ≈ 0. open_front = true — без передньої частини стелі.

const HALL_L := 38.0         # довжина залу (x)
const BACK := -12.0          # задня стіна
const WATER_Y := 1.0         # рівень води (дно — y = 0)
const COL_H := 7.0           # колона до верху капітелі
const COL_R := 0.42
const COL_DX := 4.5          # крок колон уздовж залу
const ROWS := [-2.6, -6.2, -9.6]   # ряди колон (z)
const CEIL_Y := 9.7
const WELLS := [11.0, 24.5]  # колодязі світла (x) — над середнім рядом
const SLUICES := [15.5, 29.0]
const NEST_X := 35.5
const WALK_Y := 3.4          # прохід уздовж задньої стіни
@export var nest := true          # щуряче гніздо в дальньому кінці
@export var left_wall := true     # торцеві стіни (у рівні зали стикуються один з одним)
@export var right_wall := false
@export var for_game := false     # у грі: статику злито в кілька мешів, лампи без тіней (тисячі каменів — тисячі draw call)
var wheels: Array[Node3D] = []    # вороти шлюзів (рівень крутить їх, коли спускає воду)


func _build() -> void:
	var x0 := -1.0 if left_wall else 0.0
	var x1 := HALL_L
	# --- вода: темна, дзеркальна (непрозора — у грі напівпрозоре зникає)
	_box(Vector3(x1 - x0 + 2, 0.1, absf(BACK) + 10), Vector3((x0 + x1) * 0.5, -0.05, BACK * 0.5 + 4.0), _mat("cis_silt", Color("1e1c15"), 1.0))   # дно під мулом — темне й гладке, крізь воду не «ряботить»
	var wm := ShaderMaterial.new()   # прозора вода із заломленням (shaders/water.gdshader)
	wm.shader = preload("res://shaders/water.gdshader")
	wm.render_priority = 1   # після повноекранного проходу камери (outline3d) — інакше він затирає воду старим кадром
	var water := _box(Vector3(x1 - x0, 0.04, absf(BACK) + 10), Vector3((x0 + x1) * 0.5, WATER_Y, BACK * 0.5 + 4.0), wm)   # до z = +8 — край води за кадром
	water.name = "Water"
	# --- стіни: задня (з прорізами шлюзів і проломом гнізда) і торцева ліва
	var openings := []
	for sx in SLUICES:
		openings.append([sx, 1.5, 4.2])
	if nest:
		openings.append([NEST_X, 1.3, WALK_Y + 1.6])
	_wall(x0, x1, 0.0, CEIL_Y, BACK, 1.0, openings)
	if left_wall:
		_wall_z(x0, BACK, 1.0, 0.0, CEIL_Y)
	if right_wall:
		_wall_z(x1, BACK, -1.0, 0.0, CEIL_Y)
	var cuts := [x0]   # слід старого рівня води й водорості — з розривами на шлюзах (не закривають ворота)
	for sx in SLUICES:
		cuts.append(sx - 1.65); cuts.append(sx + 1.65)
	cuts.append(x1)
	for i in range(0, cuts.size(), 2):
		var ca: float = cuts[i]
		var cb: float = cuts[i + 1]
		_box(Vector3(cb - ca, 1.6, 0.04), Vector3((ca + cb) * 0.5, WATER_Y + 0.8, BACK + 0.35), _mat("cis_stain", Color(0.16, 0.15, 0.11), 0.6))
		_box(Vector3(cb - ca, 0.2, 0.05), Vector3((ca + cb) * 0.5, WATER_Y + 0.1, BACK + 0.37), _mat("cis_algae", Color("2e3a1c"), 0.9))
	# --- колони, арки між ними, стеля з колодязями
	var cols_x := []
	var x := 1.5
	while x < x1 - 1.0:
		cols_x.append(x)
		x += COL_DX
	for z in ROWS:
		for cx in cols_x:
			if nest and absf(cx - NEST_X) < 2.0 and z < -9.0:
				continue
			_column(cx, z, COL_H)
		for i in cols_x.size() - 1:   # аркада вздовж залу
			_arcade((cols_x[i] + cols_x[i + 1]) * 0.5, z, (COL_DX - 1.2) * 0.5, COL_DX * 0.5, 0.7, false)
	for cx in cols_x:                 # аркади поперек залу (між рядами й до задньої стіни)
		var zs := ROWS.duplicate()
		zs.append(BACK)
		for i in zs.size() - 1:
			var za: float = zs[i + 1]
			var zb: float = zs[i]
			if open_front and zb > -3.0 and za > -3.0:
				continue
			var span := zb - za - (1.2 if i < zs.size() - 2 else 0.6)
			_arcade(cx, (za + zb) * 0.5 + (0.3 if i == zs.size() - 2 else 0.0), span * 0.5, (zb - za) * 0.5, 0.6, true)
	_ceiling(x0, x1)
	for wx in WELLS:
		_well(wx, (ROWS[0] + ROWS[1]) * 0.5)
	# --- прохід уздовж задньої стіни: кам'яний карниз на кронштейнах, з розривами (стрибки)
	var segs := [[x0, 9.0], [10.6, 13.6], [17.4, 21.0], [22.4, 27.1], [30.9, 33.6]]   # розриви над шлюзами — стрибки
	for sg in segs:
		_walk(sg[0], sg[1])
	_plank(9.0, 10.6, BACK + 0.6, WALK_Y + 0.12)
	for sx in SLUICES:
		_sluice(sx)
	# --- паркур у площині гри: обламані колони-пеньки, ланцюги, дошки
	var stumps := [[3.5, 2.2], [7.0, 3.0], [12.8, 2.5], [18.5, 3.4], [21.6, 2.0], [26.8, 3.1], [31.5, 2.6]]
	for st in stumps:
		_stump(st[0], -0.4, st[1])
	_plank(18.5, 21.6, -0.4, 3.4)
	for cx in [9.8, 16.0, 24.0, 29.4]:
		_chain(cx, -1.4, CEIL_Y - 0.4, 4.6)
	for fx in [6.0, 15.0, 24.0, 33.0]:
		var fl := OmniLight3D.new()
		fl.light_color = Color(0.55, 0.65, 0.8)
		fl.light_energy = 1.8
		fl.omni_range = 7.0
		fl.light_specular = 0.0   # без білих цяток-відблисків на дзеркальній воді
		fl.position = Vector3(fx, WATER_Y + 1.2, 1.2)
		add_child(fl)
	_fallen_column(Vector3(9.5, WATER_Y + 0.18, -3.4), 0.55)
	if nest:
		_nest(NEST_X)
	_cable(x0, x1)
	# --- смолоскипи на проході (тепле світло на фоні холодних колодязів)
	for tx in [4.0, 17.5, 27.0, 33.0]:
		_torch(Vector3(tx, WALK_Y + 1.3, BACK + 0.32), 1.0)
	# --- водорості й сміття, що плаває
	for k in 26:
		var fx := _rng.randf_range(x0 + 1, x1 - 1)
		var fz := _rng.randf_range(BACK + 1.5, -0.5)
		var deb := _box(Vector3(_rng.randf_range(0.2, 0.7), 0.05, _rng.randf_range(0.1, 0.3)), Vector3(fx, WATER_Y + 0.03, fz), _mat("cis_debris", Color("2a2418"), 1.0))
		deb.rotation.y = _rng.randf() * TAU
	if for_game:
		_merge_static()


## Торцева стіна (у площині x = xf), від задньої стіни до площини гри.
func _wall_z(xf: float, zb: float, nx: float, y0: float, y1: float) -> void:
	var y := y0
	while y < y1 - 0.05:
		var rh := minf(_rng.randf_range(0.34, 0.52), y1 - y)
		var z := zb
		while z < 1.0:
			var bw := minf(_rng.randf_range(0.5, 1.0), 1.0 - z)
			_box(Vector3(_rng.randf_range(0.24, 0.34), rh - 0.03, bw - 0.03), Vector3(xf + nx * 0.1, y + rh * 0.5, z + bw * 0.5), _stone())
			z += bw
		y += rh


func _cyl(r: float, h: float, pos: Vector3, mat: Material, top_r := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if top_r < 0.0 else top_r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## Колона: база (під водою), стовбур із барабанів, слід високої води й водорості, капітель-кошик, абака.
func _column(x: float, z: float, h: float) -> void:
	_box(Vector3(1.2, 0.5, 1.2), Vector3(x, 0.25, z), _stone())
	var y := 0.5
	while y < h - 1.0:   # барабани з ледь різним відтінком і швами
		var dh := minf(_rng.randf_range(0.9, 1.5), h - 1.0 - y)
		_cyl(COL_R, dh - 0.03, Vector3(x, y + dh * 0.5, z), _stone())
		y += dh
	_cyl(COL_R + 0.012, 1.5, Vector3(x, WATER_Y + 0.75, z), _mat("cis_stain", Color(0.16, 0.15, 0.11), 0.6))   # темний слід високої води
	_cyl(COL_R + 0.02, 0.22, Vector3(x, WATER_Y + 0.08, z), _mat("cis_algae", Color("2e3a1c"), 0.9))            # водорості біля води
	_cyl(COL_R + 0.06, 0.12, Vector3(x, h - 1.05, z), _stone())          # астрагал — різьблене кільце під капітеллю
	if _rng.randf() < 0.3:   # скол на стовбурі
		var ch := _box(Vector3(0.3, 0.4, 0.2), Vector3(x + COL_R * 0.8, _rng.randf_range(2.0, 5.0), z + COL_R * 0.5), _mat("cis_chip", Color("6a6458"), 0.95))
		ch.rotation.y = 0.6
	_cyl(COL_R, 0.7, Vector3(x, h - 0.65, z), _stone(), COL_R + 0.28)    # капітель розширюється догори
	_box(Vector3(1.25, 0.3, 1.25), Vector3(x, h - 0.15, z), _stone())   # абака


## Обламана колона в площині гри — опора для стрибків: нерівний верх, уламки поруч.
func _stump(x: float, z: float, h: float) -> void:
	_box(Vector3(1.1, 0.45, 1.1), Vector3(x, 0.22, z), _stone())
	_cyl(COL_R, h - 0.45, Vector3(x, 0.45 + (h - 0.45) * 0.5, z), _stone())
	_cyl(COL_R + 0.012, minf(1.5, h - WATER_Y), Vector3(x, WATER_Y + minf(1.5, h - WATER_Y) * 0.5, z), _mat("cis_stain", Color(0.16, 0.15, 0.11), 0.6))
	for k in 3:   # зламаний верх — кілька скошених уламків
		var b := _box(Vector3(0.36, 0.22, 0.4), Vector3(x + (k - 1) * 0.22, h + 0.06 + (k % 2) * 0.08, z + _rng.randf_range(-0.1, 0.1)), _stone())
		b.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * PI, _rng.randf_range(-0.35, 0.35))
	var piece := _box(Vector3(0.9, 0.4, 0.7), Vector3(x + 1.1, WATER_Y + 0.05, z + 0.4), _stone())   # відбитий барабан у воді
	piece.rotation = Vector3(0.2, _rng.randf() * PI, 0.4)


## Аркада: стінка над колонами з напівкруглим отвором (одна прольотна арка). Меш генерується:
## лицьові грані з отвором, внутрішня поверхня арки (інтрадос); кладка — світова трипланарна текстура.
## r — радіус отвору, hw — напівширина стінки, depth — товщина; across = true — стінка в площині x (поперек залу).
func _arcade(cx: float, cz: float, r: float, hw: float, depth: float, across: bool) -> void:
	var H := CEIL_Y - COL_H              # стінка від п'ят арки до стелі
	var n := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := func(u: float, v: float, d: float) -> Vector3:   # u — уздовж стінки, v — висота, d — глибина
		return Vector3(d, v, u) if across else Vector3(u, v, d)
	var hd := depth * 0.5
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		var in0 := Vector2(-cos(a0) * r, sin(a0) * r)
		var in1 := Vector2(-cos(a1) * r, sin(a1) * r)
		var bo0 := _rect_edge(a0, hw, H)
		var bo1 := _rect_edge(a1, hw, H)
		for sd in [-1.0, 1.0]:   # лицьові грані
			var nrm: Vector3 = P.call(0.0, 0.0, sd)
			_quad(st, P.call(in0.x, in0.y, sd * hd), P.call(in1.x, in1.y, sd * hd), P.call(bo1.x, bo1.y, sd * hd), P.call(bo0.x, bo0.y, sd * hd), nrm)
		var mid := (in0 + in1) * 0.5
		var inward: Vector3 = P.call(-mid.x, -mid.y, 0.0)   # інтрадос дивиться до центру арки
		_quad(st, P.call(in0.x, in0.y, -hd), P.call(in1.x, in1.y, -hd), P.call(in1.x, in1.y, hd), P.call(in0.x, in0.y, hd), inward.normalized())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _stone2s()
	mi.position = Vector3(cx, COL_H, cz)
	add_child(mi)
	# вапняні сталактити й корені з шва склепіння — роки протікання
	var drip := _mat("cis_calcite", Color(0.62, 0.6, 0.54), 0.5)
	for k in _rng.randi_range(1, 4):
		var off := _rng.randf_range(-r * 0.5, r * 0.5)
		var hgt := _rng.randf_range(0.12, 0.45)
		var y_top := sqrt(maxf(0.0, r * r - off * off)) - 0.02
		var pos: Vector3 = P.call(off, y_top - hgt * 0.5, _rng.randf_range(-hd * 0.6, hd * 0.6))
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = _rng.randf_range(0.03, 0.06)
		cm.bottom_radius = 0.004
		cm.height = hgt
		cm.radial_segments = 6
		cone.mesh = cm
		cone.material_override = drip
		cone.position = Vector3(cx, COL_H, cz) + pos
		add_child(cone)
	if _rng.randf() < 0.3:
		var root := _mat("cis_root", Color("1e2414"), 0.9)
		for k in 3:
			var off := _rng.randf_range(-r * 0.4, r * 0.4)
			var lr := _rng.randf_range(0.5, 1.4)
			var rp: Vector3 = P.call(off, sqrt(maxf(0.0, r * r - off * off)) - lr * 0.5, _rng.randf_range(-hd * 0.5, hd * 0.5))
			var rb := _box(Vector3(0.025, lr, 0.025), Vector3(cx, COL_H, cz) + rp, root)
			rb.rotation.z = _rng.randf_range(-0.12, 0.12)
	# замковий камінь — трохи виступає
	_box(Vector3(0.36, 0.5, depth + 0.08) if not across else Vector3(depth + 0.08, 0.5, 0.36), Vector3(cx, COL_H + r + 0.12, cz), _stone())


## Точка на краю прямокутника стінки (напівширина hw, висота H) у напрямку кута a від центру арки.
func _rect_edge(a: float, hw: float, H: float) -> Vector2:
	var d := Vector2(-cos(a), sin(a))
	var t := INF
	if absf(d.x) > 0.0001:
		t = hw / absf(d.x)
	if d.y > 0.0001:
		t = minf(t, H / d.y)
	return d * t


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, want: Vector3) -> void:
	var nrm := (p1 - p0).cross(p2 - p0)
	if nrm.length() < 1e-6:
		nrm = (p2 - p0).cross(p3 - p0)
	var flip := nrm.dot(want) > 0.0   # Godot: лицьова грань — за годинниковою стрілкою
	var tris := [[p0, p2, p1], [p0, p3, p2]] if not flip else [[p0, p1, p2], [p0, p2, p3]]
	for tr in tris:
		for p in tr:
			st.set_normal(want.normalized())
			st.add_vertex(p)


## Кам'яний матеріал без відсікання граней (для згенерованих мешів).
func _stone2s() -> Material:
	if _mats.has("stone2s"):
		return _mats["stone2s"]
	var m: StandardMaterial3D = _stones[0].duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["stone2s"] = m
	return m


## Стеля: плити між арками, з отворами колодязів; спереду знімається (вид гри збоку).
func _ceiling(x0: float, x1: float) -> void:
	var zf := ROWS[0] if open_front else 1.0
	var x := x0
	while x < x1:
		var w := minf(COL_DX, x1 - x)
		var z := BACK
		while z < zf:
			var d := minf(3.6, zf - z)
			var cz := z + d * 0.5
			var hole := false
			for wx in WELLS:
				if absf(x + w * 0.5 - wx) < w * 0.5 and absf(cz - (ROWS[0] + ROWS[1]) * 0.5) < d * 0.5:
					hole = true
			if not hole:
				_box(Vector3(w - 0.02, 0.6, d - 0.02), Vector3(x + w * 0.5, CEIL_Y + 0.3, cz), _stone())
			z += d
		x += w


## Колодязь світла: кругла шахта в склепінні, згори — холодне денне світло (м'яке, без променів).
func _well(x: float, z: float) -> void:
	var ring_r := 1.3
	for k in 14:   # кам'яне кільце шахти — коротке, над стелею ледь виступає
		var a := TAU * k / 14.0
		var b := _box(Vector3(0.6, 1.2, 0.5), Vector3(x + cos(a) * ring_r, CEIL_Y + 0.9, z + sin(a) * ring_r), _stone())
		b.rotation.y = -a
	_cyl(ring_r + 0.2, 0.05, Vector3(x, CEIL_Y + 1.45, z), _mat("cis_sky", Color("8a96aa"), 0.5, 0.0, Color("aab6cc"), 0.9))   # тьмяне небо — не «лампа»
	for k in 5:   # ґрати колодязя
		_box(Vector3(0.06, 0.06, ring_r * 2.0), Vector3(x - ring_r + 0.45 + k * 0.42, CEIL_Y + 1.4, z), _mat("iron", Color("23201c"), 0.5, 0.75))
	for k in 10:   # кам'яний комір колодязя під стелею
		var a := TAU * k / 10.0
		var c := _box(Vector3(0.9, 0.35, 0.55), Vector3(x + cos(a) * (ring_r + 0.25), CEIL_Y - 0.1, z + sin(a) * (ring_r + 0.25)), _stone())
		c.rotation.y = -a
	# дощова вода з колодязя: кілька цівок до басейну, бризки й брижі
	var rain := _flow(Color(0.5, 0.56, 0.62), Vector2(0.0, -2.6), Vector2(1.0, 7.0))
	for k in 5:
		var ox := _rng.randf_range(-0.5, 0.5)
		var oz := _rng.randf_range(-0.4, 0.4)
		var w := _rng.randf_range(0.03, 0.07)
		var hh := CEIL_Y - WATER_Y - _rng.randf_range(0.0, 1.5)
		_box(Vector3(w, hh, w), Vector3(x + ox, CEIL_Y - hh * 0.5, z + oz), rain)
	var l := OmniLight3D.new()
	l.light_color = Color(0.68, 0.76, 0.92)
	l.light_energy = 16.0
	l.omni_range = 22.0
	l.omni_attenuation = 1.1
	l.light_volumetric_fog_energy = 2.0
	l.shadow_enabled = true
	l.position = Vector3(x, CEIL_Y - 0.6, z)
	add_child(l)
	var lw := OmniLight3D.new()   # відблиск на воді під колодязем
	lw.light_color = Color(0.6, 0.7, 0.85)
	lw.light_energy = 3.5
	lw.omni_range = 10.0
	lw.light_specular = 0.0
	lw.position = Vector3(x, WATER_Y + 1.5, z)
	add_child(lw)


## Кам'яний карниз-прохід уздовж задньої стіни на кронштейнах.
func _walk(xa: float, xb: float) -> void:
	_box(Vector3(xb - xa, 0.32, 1.3), Vector3((xa + xb) * 0.5, WALK_Y - 0.16, BACK + 0.65), _stone())
	var x := xa + 0.6
	while x < xb - 0.3:
		var c := _box(Vector3(0.36, 0.7, 0.9), Vector3(x, WALK_Y - 0.6, BACK + 0.45), _stone())
		c.rotation.x = 0.35
		x += 2.2


## Дошка-місток.
func _plank(xa: float, xb: float, z: float, y: float) -> void:
	var wood := _mat("cis_plank", Color("4a3626"), 0.95)
	for k in 3:
		var p := _box(Vector3(xb - xa + 0.4, 0.07, 0.24), Vector3((xa + xb) * 0.5, y, z - 0.26 + k * 0.26), wood)
		p.rotation.z = _rng.randf_range(-0.03, 0.03)


## Шлюз: арковий проріз у задній стіні, дерев'яні ворота з залізними смугами на ланцюгах,
## ворот-колесо на проході, позначки рівня води, електронний блок (техніка — як на всіх ярусах).
func _sluice(x: float) -> void:
	var iron := _mat("iron", Color("23201c"), 0.5, 0.75)
	var wood := _mat("cis_gate", Color("3a2a1c"), 0.9)
	_box(Vector3(3.0, 4.2, 0.3), Vector3(x, 2.1, BACK - 0.9), _mat("cis_dark", Color("050403"), 1.0))   # темний канал за воротами
	var gate_y := 1.6   # ворота трохи підняті — під ними тече вода
	for k in 7:
		var tone := _mat("cis_gate%d" % (k % 3), Color("3a2a1c").lerp([Color("2a1e14"), Color("4a3826"), Color("332418")][k % 3], 0.6), 0.9)
		var pl := _box(Vector3(0.38, 3.0 + _rng.randf_range(-0.06, 0.04), 0.2), Vector3(x - 1.2 + k * 0.4, gate_y + 1.5, BACK + 0.05 + _rng.randf_range(-0.02, 0.02)), tone)
		pl.rotation.z = _rng.randf_range(-0.01, 0.01)
	for yy in [gate_y + 0.4, gate_y + 1.5, gate_y + 2.6]:
		_box(Vector3(2.9, 0.14, 0.06), Vector3(x, yy, BACK + 0.18), iron)
		for k in 8:   # заклепки
			_box(Vector3(0.06, 0.06, 0.04), Vector3(x - 1.3 + k * 0.37, yy, BACK + 0.22), iron)
	for k in 7:       # гостра окута кромка знизу
		var sp := _box(Vector3(0.22, 0.22, 0.1), Vector3(x - 1.2 + k * 0.4, gate_y - 0.02, BACK + 0.1), iron)
		sp.rotation.z = PI * 0.25
	# вода тече з-під воріт у зал: стрімкий язик, піна, брижі
	var gush := _flow(Color(0.16, 0.2, 0.19), Vector2(0.0, -2.2), Vector2(1.0, 5.0))
	var drop := gate_y - WATER_Y
	# суцільна темна завіса: короткий вихід з-під воріт і падіння у воду (рух дає шейдер)
	_box(Vector3(2.5, 0.05, 0.34), Vector3(x, gate_y - 0.04, BACK + 0.3), gush)
	var curtain := _box(Vector3(2.5, drop + 0.08, 0.05), Vector3(x, WATER_Y + drop * 0.5, BACK + 0.49), gush)
	curtain.rotation.x = 0.08
	var foam := _mat("cis_foam", Color(0.22, 0.24, 0.21), 0.6)
	for k in 30:  # піна: дрібні нерівні шматки, частково занурені
		var fb := _box(Vector3(_rng.randf_range(0.04, 0.12), 0.03, _rng.randf_range(0.04, 0.1)), Vector3(x + _rng.randf_range(-1.3, 1.3), WATER_Y + _rng.randf_range(0.0, 0.04), BACK + 0.55 + _rng.randf_range(0.0, 1.1)), foam)
		fb.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
	for sx in [-1.25, 1.25]:   # напрямні й ланцюги догори
		_box(Vector3(0.14, 5.0, 0.14), Vector3(x + sx * 1.18, 2.5, BACK + 0.1), iron)
		_chain(x + sx * 0.9, BACK + 0.25, WALK_Y + 2.6, WALK_Y + 2.6 - gate_y - 3.0)
	_box(Vector3(3.4, 0.4, 0.5), Vector3(x, 4.4, BACK + 0.2), _stone())   # перемичка
	# ворот: колесо зі спицями на проході поруч
	var wx := x + 2.6
	var wheel := Node3D.new()
	wheel.position = Vector3(wx, WALK_Y + 1.0, BACK + 1.0)
	add_child(wheel)
	wheels.append(wheel)
	for k in 8:
		var sp := _box(Vector3(0.06, 1.3, 0.06), Vector3.ZERO, wood, wheel)
		sp.rotation.z = PI * k / 8.0
	for k in 16:
		var a := TAU * k / 16.0
		var rim := _box(Vector3(0.28, 0.08, 0.08), Vector3(cos(a) * 0.65, sin(a) * 0.65, 0), iron, wheel)
		rim.rotation.z = a + PI * 0.5
	_box(Vector3(0.16, 1.0, 0.16), Vector3(wx, WALK_Y + 0.5, BACK + 0.95), wood)
	# позначки рівня води на стіні (зарубки)
	for k in 5:
		_box(Vector3(0.35, 0.04, 0.03), Vector3(x - 2.1, WATER_Y + 0.4 + k * 0.6, BACK + 0.2), _mat("cis_mark", Color("b8a888"), 0.8))
	# електронний блок на старому механізмі
	_box(Vector3(0.36, 0.5, 0.18), Vector3(wx + 0.75, WALK_Y + 1.1, BACK + 0.25), _mat("cis_box", Color("202428"), 0.4, 0.6))
	_box(Vector3(0.08, 0.08, 0.04), Vector3(wx + 0.75, WALK_Y + 1.25, BACK + 0.35), _mat("cis_led", Color("30ff70"), 0.3, 0.0, Color("30ff70"), 6.0))


## Ланцюг із ланок, що звисає з точки (x, y_top, z) на довжину length_m.
func _chain(x: float, z: float, y_top: float, length_m: float) -> void:
	var iron := _mat("chain", Color("2c2622"), 0.45, 0.8)
	var y := y_top
	var k := 0
	while y > y_top - length_m:
		var lk := _box(Vector3(0.05, 0.17, 0.1) if k % 2 else Vector3(0.1, 0.17, 0.05), Vector3(x, y, z), iron)
		lk.rotation.z = 0.02 * sin(k * 0.7)
		y -= 0.14
		k += 1
	_box(Vector3(0.22, 0.12, 0.22), Vector3(x, y - 0.05, z), iron)   # гак на кінці


## Щуряче гніздо: пролом у задній стіні на рівні проходу, купа сміття, кістки, лахміття, солома, подряпини.
func _nest(x: float) -> void:
	_box(Vector3(2.6, 3.2, 0.3), Vector3(x, WALK_Y + 1.6, BACK - 0.9), _mat("cis_dark", Color("050403"), 1.0))
	_box(Vector3(4.0, 0.32, 2.4), Vector3(x, WALK_Y - 0.16, BACK + 1.2), _stone())   # широкий майданчик
	var rubble := [_mat("cis_rag", Color("4a2a20"), 1.0), _mat("cis_straw", Color("6a5428"), 1.0), _mat("cis_debris", Color("2a2418"), 1.0)]
	for k in 46:   # купа: що далі до центру — то вище
		var ox := _rng.randf_range(-1.8, 1.8)
		var oz := _rng.randf_range(-0.8, 1.0)
		var hgt := maxf(0.0, 1.0 - absf(ox) / 1.9) * 0.9
		var m: Material = rubble[k % 3] if k % 4 else _stone()
		var b := _box(Vector3(_rng.randf_range(0.15, 0.5), _rng.randf_range(0.08, 0.25), _rng.randf_range(0.15, 0.45)), Vector3(x + ox, WALK_Y + _rng.randf_range(0.05, hgt + 0.1), BACK + 1.2 + oz), m)
		b.rotation = Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))
	var bone := _mat("cis_bone", Color("c8bea8"), 0.7)
	for k in 9:   # кістки
		var b := _box(Vector3(_rng.randf_range(0.25, 0.5), 0.05, 0.05), Vector3(x + _rng.randf_range(-1.6, 1.6), WALK_Y + _rng.randf_range(0.1, 0.6), BACK + 1.2 + _rng.randf_range(-0.6, 1.0)), bone)
		b.rotation = Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))
	_box(Vector3(0.16, 0.16, 0.16), Vector3(x + 0.4, WALK_Y + 0.75, BACK + 1.6), bone)   # череп
	for k in 5:   # подряпини кігтями на стіні біля пролому
		var s := _box(Vector3(0.03, 0.5, 0.02), Vector3(x - 1.9 - k * 0.07, WALK_Y + 1.2 + (k % 2) * 0.1, BACK + 0.22), _mat("cis_scratch", Color("8a8070"), 0.9))
		s.rotation.z = 0.35
	for k in 6:   # нори в кладці навколо гнізда
		var hx := x + _rng.randf_range(-4.5, 4.5)
		if absf(hx - x) < 1.6:
			hx += 2.0 * signf(hx - x + 0.01)
		var hy := _rng.randf_range(WATER_Y + 0.3, WALK_Y + 2.6)
		var hole := _cyl(_rng.randf_range(0.13, 0.22), 0.04, Vector3(hx, hy, BACK + 0.22), _mat("cis_dark", Color("050403"), 1.0))
		hole.rotation.x = PI * 0.5
		hole.scale = Vector3(1.4, 1.0, 1.0)
		for j in 3:   # вигризене каміння під норою
			_box(Vector3(0.08, 0.05, 0.08), Vector3(hx + _rng.randf_range(-0.2, 0.2), hy - 0.25 - j * 0.04, BACK + 0.28), _stone())
	var glow := OmniLight3D.new()   # тьмяний теплий відсвіт із глибини гнізда
	glow.light_color = Color(1.0, 0.5, 0.25)
	glow.light_energy = 0.8
	glow.omni_range = 4.0
	glow.position = Vector3(x, WALK_Y + 1.2, BACK - 0.3)
	add_child(glow)


## Кабель під склепінням уздовж залу з провисанням між арками.
func _cable(x0: float, x1: float) -> void:
	var m := _mat("cable", Color("0a0a0c"), 0.6)
	var x := x0
	while x < x1 - 0.5:
		var t := fmod(x - x0, COL_DX) / COL_DX
		var y := COL_H + 0.25 - sin(t * PI) * 0.45
		_box(Vector3(0.52, 0.05, 0.05), Vector3(x + 0.25, y, BACK + 0.4), m)
		x += 0.5


## Рідина, що тече (шейдер flow, непрозорий).
func _flow(col: Color, speed: Vector2, scale: Vector2) -> Material:
	var key := "flow_%s_%s" % [col.to_html(), speed]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flow.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("scale", scale)
	_mats[key] = m
	return m


## Повалена колона: три барабани, що лягли навскіс і розійшлися, капітель окремо; наполовину у воді.
func _fallen_column(at: Vector3, yaw: float) -> void:
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	var along := 0.0
	for k in 3:
		var ln := _rng.randf_range(1.3, 1.8)
		var c := at + dir * (along + ln * 0.5) + Vector3(0, _rng.randf_range(-0.08, 0.06), 0)
		var drum := _cyl(COL_R, ln, c, _stone())
		drum.rotation = Vector3(0, yaw, PI * 0.5 + _rng.randf_range(-0.06, 0.06))
		var stain := _cyl(COL_R + 0.01, ln * 0.98, c + Vector3(0, -0.05, 0), _mat("cis_stain", Color(0.16, 0.15, 0.11), 0.6))
		stain.rotation = drum.rotation
		stain.scale = Vector3(1.0, 1.0, 0.6)
		along += ln + _rng.randf_range(0.12, 0.3)   # барабани розійшлися — щілини між ними
	var cap := _cyl(COL_R, 0.7, at + dir * (along + 0.4) + Vector3(0, 0.1, 0), _stone(), COL_R + 0.28)
	cap.rotation = Vector3(0.3, yaw, PI * 0.5 + 0.2)
