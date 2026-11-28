extends PrisonBlock
class_name OssuaryHall
## Модель 5 · Костниця (ярус 1, катакомби під цистерною): вузька галерея під низьким циліндричним
## склепінням; стіни викладені кістками — смуги торців довгих кісток і ряди черепів. У задній стіні —
## арочні ніші з мощами (схованки для стелсу), у них полиці з черепами й свічки. Посередині — каплиця
## з кістяною люстрою. Мисливці вже тут: гаки на ланцюгах, кинутий ліхтар, сліди волочіння.
## Слід сестри — блакитний опік на стіні. Обвал із низьким лазом (підкат) і колодязь на нижній рівень.
## Техніка як на всіх ярусах: кабель під склепінням і блок із діодом. Галерея йде вздовж X, задня стіна —
## z = BACK, площина гри — z ≈ 0. open_front = true — без передньої половини склепіння (вид гри збоку).

const GAL_L := 40.0          # довжина галереї
const BACK := -3.2           # задня стіна
const FRONT := 2.2           # передня стіна (лише коли open_front = false)
const SPRING := 2.3          # п'яти склепіння
const NICHES := [4.0, 11.0, 26.0, 33.0]   # ніші в задній стіні (x)
const CHAPEL := Vector2(17.5, 22.5)       # каплиця: розширення галереї вглиб
const CRAWL := Vector2(29.0, 31.0)        # обвал із низьким лазом
const SHAFT_X := 37.0                     # колодязь униз
const COLLAPSES := [Vector2(13.4, 15.6), Vector2(35.0, 36.3)]   # обвалена облицівка: голий камінь
const PASSAGES := [7.5, 23.9]             # бічні ходи в темряву
@export var for_game := false
@export var left_wall := true
@export var right_wall := true
var rock_gap := Vector2.ZERO     # x-проміжок (м) у породі над склепінням — сходовий колодязь згори (рівень 9)

var _bone: Material
var _bone_d: Material
var _skull_eye: Material
static var _lib := {}             # назва → Mesh (черепи skull_00..09, кістки bone_00..09, bone_end)
var _vc: Material                 # кістки: колір із вершин (плями віку, запечені западини)
var _vc_d: Material               # те саме, темніше (давніші, закопчені)


func _build() -> void:
	_bone = _mat("oss_bone", Color(0.72, 0.66, 0.54), 0.85)
	_bone_d = _mat("oss_bone_d", Color(0.5, 0.45, 0.36), 0.9)
	_skull_eye = _mat("oss_eye", Color("0a0806"), 1.0)
	_load_lib()
	for i in _stones.size():   # уся кладка моделі — вапняк катакомб (відтінки трохи різні)
		_stones[i] = _cat("wall", 2.0, Color(1, 1, 1).lerp(Color(0.85, 0.82, 0.78), float(i) / _stones.size()), "cat_wall_%d" % i)
	_vc = _mat("oss_vc", Color(1, 1, 1), 0.82)
	_vc.vertex_color_use_as_albedo = true
	_vc_d = _mat("oss_vc_d", Color(0.7, 0.64, 0.56), 0.88)
	_vc_d.vertex_color_use_as_albedo = true
	var x0 := 0.0
	var x1 := GAL_L
	# підлога з плит
	_box(Vector3(x1 - x0, 0.2, FRONT - BACK + 6.0), Vector3((x0 + x1) * 0.5, -0.1, (BACK + FRONT) * 0.5 + 2.0), _cat("floor", 2.6, Color(0.78, 0.74, 0.7)))
	_debris(x0, x1)
	# задня стіна: кістяна облицівка з нішами; каплиця — розрив
	# кістяна облицівка з розривами: каплиця, обвали, бічні ходи
	var gaps := [CHAPEL]
	for c in COLLAPSES:
		gaps.append(c)
	for px in PASSAGES:
		gaps.append(Vector2(px - 0.7, px + 0.7))
	gaps.sort_custom(func(a, b): return a.x < b.x)
	var cur := x0
	for gp in gaps:
		if gp.x > cur:
			_bone_wall(cur, gp.x, BACK)
		cur = gp.y
	if cur < x1:
		_bone_wall(cur, x1, BACK)
	for c in COLLAPSES:
		_collapse(c.x, c.y)
	for px in PASSAGES:
		_passage(px)
	for nx in NICHES:
		_niche(nx)
	_chapel()
	if not open_front:
		_bone_wall(x0, x1, FRONT, -1.0)
	# склепіння
	_vault(x0, x1)
	if left_wall:
		_end_wall(x0, 1.0)
	if right_wall:
		_end_wall(x1, -1.0)
	_crawl()
	_shaft(SHAFT_X)
	# сліди мисливців: гаки на ланцюгах, кинутий ліхтар, сліди волочіння
	for hx in [8.0, 14.5, 24.0]:
		_hook(hx, -0.9)
	_lantern(Vector3(15.5, 0.0, -1.2))
	for k in 18:
		var dm := _box(Vector3(0.5, 0.012, 0.05), Vector3(13.0 + k * 0.32, 0.012, -0.6 + sin(k * 0.6) * 0.15), _mat("oss_drag", Color("2a1612"), 1.0))
		dm.rotation.y = 0.08 * sin(k)
	_sister_trace(Vector3(25.0, 1.5, BACK + 0.28))
	# світло: свічки в нішах і на підлозі, лампада під склепінням
	for nx in NICHES:
		_candles(Vector3(nx + 0.3, 0.9, BACK - 0.35), 3)
	for cx in [2.0, 23.5]:
		_candles(Vector3(cx, 0.0, BACK + 0.35), 4)
	for cx in [11.0, 30.2]:   # тріщини в склепінні — холодне денне світло зверху, м'яким стовпом у тумані
		_crack_light(Vector3(cx, SPRING + 1.2, -1.2))
	_lampada(Vector3(6.5, SPRING + 0.4, -1.0))
	_lampada(Vector3(31.5, SPRING + 0.3, -1.2))
	_cable(x0, x1)
	# купи кісток і черепів уздовж стіни, розбиті труни, корені, калюжі
	for hx in [3.0, 9.6, 16.2, 27.5, 32.0, 38.5]:
		_bone_heap(hx, BACK + 0.55, _rng.randf_range(1.0, 1.8), _rng.randf_range(0.35, 0.7))
	_coffin(Vector3(5.6, 0.0, -1.9), 0.25, true)
	_coffin(Vector3(26.4, 0.0, -2.2), -0.15, false)
	_coffin(Vector3(34.0, 0.0, -1.6), 0.6, true)
	for k in 26:
		_root(Vector3(_rng.randf_range(x0 + 0.5, x1 - 0.5), 0.0, _rng.randf_range(BACK + 0.3, -0.4)))
	for k in 7:
		_puddle(Vector3(_rng.randf_range(x0 + 1.0, x1 - 1.0), 0.012, _rng.randf_range(-1.8, -0.2)), _rng.randf_range(0.3, 0.8))
	# розсипані кістки
	for k in 70:
		var lb := _model("bone_%02d" % (_rng.randi() % 10), Vector3(_rng.randf_range(x0 + 0.5, x1 - 0.5), 0.03, _rng.randf_range(BACK + 0.4, 0.6)), _rng.randf_range(0.85, 1.1))
		lb.rotation = Vector3(PI * 0.5, _rng.randf() * TAU, 0)   # лежить на підлозі
	if open_front:   # порода над склепінням: товща землі й каменю з корінням
		var rock := _cat("dirt", 2.2, Color(0.55, 0.48, 0.42), "cat_rock")   # товща землі й каменю — не кладка
		rock.emission_enabled = true   # світло туди не доходить, а суцільна чорнота — не атмосфера
		rock.emission_texture = rock.albedo_texture
		rock.emission = Color(0.4, 0.33, 0.27)
		rock.emission_energy_multiplier = 0.1
		var spans := [[x0, x1]]
		if rock_gap != Vector2.ZERO:   # проміжок під сходовий колодязь
			spans = [[x0, maxf(x0, rock_gap.x)], [minf(x1, rock_gap.y), x1]]
		for sp in spans:
			var a: float = sp[0]
			var b: float = sp[1]
			if b - a < 0.1:
				continue
			_box(Vector3(b - a, 6.0, FRONT - BACK), Vector3((a + b) * 0.5, SPRING + 3.05 + 3.0, (BACK + FRONT) * 0.5 - 0.3), rock)
			var xx := a + 0.2
			while xx < b - 0.2:   # рваний нижній край: брили й уламки звисають над склепінням
				var bw := _rng.randf_range(0.5, 1.4)
				var bl := _box(Vector3(bw, _rng.randf_range(0.4, 1.1), _rng.randf_range(1.0, 2.4)), Vector3(xx + bw * 0.5, SPRING + 3.05 + _rng.randf_range(-0.3, 0.2), _rng.randf_range(-1.2, 1.4)), rock)
				bl.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.25, 0.25))
				xx += bw * 0.8
		for k in 30:
			_root(Vector3(_rng.randf_range(x0 + 0.3, x1 - 0.3), 0.0, _rng.randf_range(BACK + 0.4, -1.0)))
	if for_game:
		_merge_static()


func _sphere(r: float, pos: Vector3, mat: Material, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = segs / 2
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _cyl(r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


## Череп дивиться вперед (нормаль стіни nz): склепіння, щелепа, темні очниці й носова западина.
func _skull(p: Vector3, nz: float, s := 1.0) -> void:
	var mi := _model("skull_%02d" % (_rng.randi() % 10), p, s * 1.2)
	mi.rotation = Vector3(_rng.randf_range(-0.15, 0.2), (0.0 if nz > 0 else PI) + _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.12, 0.12))


## Модель із бібліотеки кісток у точці p, масштаб s; матеріал — звичайний або темніший.
func _model(name: String, p: Vector3, s := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _lib[name + "_lo"] if for_game and _lib.has(name + "_lo") else _lib[name]   # у грі — спрощені
	mi.material_override = _vc if _rng.randf() < 0.75 else _vc_d
	mi.position = p
	mi.scale = Vector3.ONE * s
	add_child(mi)
	return mi


## Ціла кістка (одна з 10), випадково повернута — для куп, підлоги, трун.
func _loose_bone(p: Vector3, s := 1.0) -> void:
	var mi := _model("bone_%02d" % (_rng.randi() % 10), p, s)
	mi.rotation = Vector3(_rng.randf_range(0.0, PI), _rng.randf() * TAU, _rng.randf_range(0.0, PI))


## Торець довгої кістки, що стирчить зі стіни (дивиться за нормаллю nz).
func _bone_tip(p: Vector3, nz: float, s := 1.0) -> void:
	var mi := _model("bone_end", p, s)
	mi.rotation = Vector3(_rng.randf_range(-0.12, 0.12), (0.0 if nz > 0 else PI) + _rng.randf_range(-0.12, 0.12), _rng.randf() * TAU)


static func _load_lib() -> void:
	if not _lib.is_empty():
		return
	var sc: Node = load("res://art/models/bones.glb").instantiate()
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		_lib[String(mi.name)] = mi.mesh
	sc.free()


## Кістяна стіна в площині z = zf: смуги торців довгих кісток (кругляки) і ряди черепів між ними.
func _bone_wall(xa: float, xb: float, zf: float, nz := 1.0) -> void:
	var top := SPRING + 0.1
	var cuts := [xa]   # підкладка — з вирізами під ніші (інакше вона закриває їх)
	if nz > 0:
		for nx in NICHES:
			if nx > xa and nx < xb:
				cuts.append(nx - 0.78); cuts.append(nx + 0.78)
	cuts.append(xb)
	for i in range(0, cuts.size(), 2):
		var ca: float = cuts[i]
		var cb: float = cuts[i + 1]
		_box(Vector3(cb - ca, top, 0.3), Vector3((ca + cb) * 0.5, top * 0.5, zf - nz * 0.15), _cat("wall", 2.0, Color(0.55, 0.5, 0.45), "cat_back"))
	for nx in NICHES:   # над нішею — кладка до склепіння
		if nz > 0 and nx > xa and nx < xb:
			_box(Vector3(1.56, top - 2.42, 0.3), Vector3(nx, (top + 2.42) * 0.5, zf - nz * 0.15), _cat("wall", 2.0, Color(0.55, 0.5, 0.45), "cat_back"))
	var y := 0.12
	var band := 0
	while y < top - 0.1:
		if band % 3 == 1:   # ряд черепів
			var x := xa + 0.16
			while x < xb - 0.12:
				if (not _in_niche(x, y) or nz < 0) and _rng.randf() > 0.05:
					_skull(Vector3(x + _rng.randf_range(-0.03, 0.03), y + 0.09 + _rng.randf_range(-0.02, 0.02), zf + nz * (0.07 + _rng.randf_range(-0.02, 0.02))), nz, _rng.randf_range(0.72, 0.92))
				x += _rng.randf_range(0.22, 0.27)
			y += 0.3
		else:               # смуга торців кісток: 3 ряди кругляків
			for row in 3:
				var x := xa + 0.06 + (0.05 if row % 2 else 0.0)
				while x < xb - 0.04:
					if (not _in_niche(x, y) or nz < 0) and _rng.randf() > 0.06:
						_bone_tip(Vector3(x + _rng.randf_range(-0.012, 0.012), y + 0.045 + _rng.randf_range(-0.01, 0.01), zf + nz * (0.02 + _rng.randf_range(-0.025, 0.02))), nz, _rng.randf_range(1.9, 2.4))   # щільно, торець до торця
					x += _rng.randf_range(0.085, 0.105)
				y += 0.088
		band += 1


func _in_niche(x: float, y: float) -> bool:
	for nx in NICHES:
		if absf(x - nx) < 0.8 and y < 2.05:
			return true
	return false


## Арочна ніша в задній стіні — схованка: темна глибина, полиця з черепами, свічки (дає _build).
func _niche(nx: float) -> void:
	var dark := _mat("oss_dark", Color("070605"), 1.0)
	# порожнина: задня стінка з аркою, бічні стінки, підлога — всередині видно полицю й свічки
	_box(Vector3(1.5, 1.6, 0.1), Vector3(nx, 0.8, BACK - 0.95), dark)
	_cyl(0.75, 0.1, Vector3(nx, 1.6, BACK - 0.95), dark, Vector3(PI * 0.5, 0, 0))
	for sd in [-1.0, 1.0]:
		_box(Vector3(0.1, 2.35, 0.9), Vector3(nx + sd * 0.8, 1.17, BACK - 0.45), _cat("wall", 2.0, Color(0.55, 0.5, 0.45), "cat_back"))
	_box(Vector3(1.5, 0.1, 0.9), Vector3(nx, 2.38, BACK - 0.45), _cat("wall", 2.0, Color(0.55, 0.5, 0.45), "cat_back"))
	_box(Vector3(1.5, 0.06, 0.9), Vector3(nx, 0.03, BACK - 0.45), _stones[3])
	_box(Vector3(1.4, 0.08, 0.5), Vector3(nx, 0.85, BACK - 0.55), _stones[2])   # полиця
	for k in 4:
		_skull(Vector3(nx - 0.5 + k * 0.33, 1.0, BACK - 0.6), 1.0, 0.85)
	for ring in 2:   # обрамлення арки: два ряди торців кісток по дузі, по краях — до підлоги
		var rr := 0.84 + ring * 0.09
		for k in 26:
			var a := PI * k / 25.0
			_bone_tip(Vector3(nx - cos(a) * rr, 1.6 + sin(a) * rr, BACK + 0.03), 1.0, 2.2)
		var y := 0.1
		while y < 1.6:
			for sd in [-1.0, 1.0]:
				_bone_tip(Vector3(nx + sd * rr, y, BACK + 0.03), 1.0, 2.2)
			y += 0.09
	_skull(Vector3(nx, 2.56, BACK + 0.1), 1.0, 0.95)   # череп-замок


## Каплиця: розширення галереї вглиб, вівтар із мощами, кістяна люстра зі свічками.
func _chapel() -> void:
	var cx := (CHAPEL.x + CHAPEL.y) * 0.5
	var w := CHAPEL.y - CHAPEL.x
	var zb := BACK - 3.0
	_bone_wall(CHAPEL.x, CHAPEL.y, zb)
	for side in [CHAPEL.x, CHAPEL.y]:   # бокові стіни каплиці
		_box(Vector3(0.3, SPRING + 1.2, 3.0), Vector3(side, (SPRING + 1.2) * 0.5, BACK - 1.5), _stones[1])
	_box(Vector3(w, 0.4, 3.0), Vector3(cx, SPRING + 1.4, BACK - 1.5), _stones[0])   # стеля каплиці
	_box(Vector3(1.8, 0.9, 0.7), Vector3(cx, 0.45, zb + 0.5), _stones[2])          # вівтар
	for k in 5:
		_skull(Vector3(cx - 0.6 + k * 0.3, 1.02, zb + 0.5), 1.0, 0.9)
	_candles(Vector3(cx, 0.9, zb + 0.75), 5)
	# люстра: кільця з кісток і черепів на ланцюгах, свічки по колу
	var ly := SPRING + 0.2
	var lz := BACK - 1.3
	for ring in 2:
		var rr := 0.75 - ring * 0.32
		var yy := ly - ring * 0.35
		for k in 12:
			var a := TAU * k / 12.0
			var lb := _model("bone_00" if k % 2 else "bone_02", Vector3(cx + cos(a) * rr, yy, lz + sin(a) * rr), 0.75)
			lb.rotation = Vector3(0, -a, PI * 0.5)   # кістки лежать по колу люстри
			if k % 3 == 0:
				_skull(Vector3(cx + cos(a) * rr, yy - 0.12, lz + sin(a) * rr), 1.0, 0.6)
			elif ring == 0:
				_box(Vector3(0.04, 0.12, 0.04), Vector3(cx + cos(a) * rr, yy + 0.08, lz + sin(a) * rr), _mat("oss_wax", Color("d8ccb0"), 0.7))
				_box(Vector3(0.025, 0.05, 0.025), Vector3(cx + cos(a) * rr, yy + 0.17, lz + sin(a) * rr), _mat("oss_flame", Color("ffc070"), 0.3, 0.0, Color("ff9a40"), 8.0))
	for k in 4:   # ланцюги до склепіння
		var a := TAU * k / 4.0 + 0.4
		_box(Vector3(0.025, SPRING + 1.2 - ly, 0.025), Vector3(cx + cos(a) * 0.5, (SPRING + 1.2 + ly) * 0.5, lz + sin(a) * 0.5), _mat("chain", Color("2c2622"), 0.45, 0.8))
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.66, 0.34)
	ol.light_energy = 2.6
	ol.omni_range = 7.0
	ol.light_volumetric_fog_energy = 1.0
	ol.position = Vector3(cx, ly + 0.1, lz)
	add_child(ol)


## Циліндричне склепіння над галереєю: півтруба з каменю (меш), шви кілець через кожні 1.2 м.
## У виді гри передня половина знята.
func _vault(x0: float, x1: float) -> void:
	var zc := (BACK + FRONT) * 0.5
	var r := (FRONT - BACK) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		if open_front and cos((a0 + a1) * 0.5) > -0.15:
			continue   # залишаємо лише задню частину склепіння
		var p0 := Vector3(0, SPRING + sin(a0) * r, zc + cos(a0) * r)
		var p1 := Vector3(0, SPRING + sin(a1) * r, zc + cos(a1) * r)
		var inward := -Vector3(0, sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
		for p in [[p0, x0], [p1, x0], [p1, x1], [p0, x0], [p1, x1], [p0, x1]]:
			st.set_normal(inward)
			st.add_vertex(Vector3(p[1], p[0].y, p[0].z))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = _cat("vault", 2.0).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)
	var x := x0 + 0.6
	while x < x1:   # кам'яні ребра склепіння
		for i in 12:
			var a := PI * (i + 0.5) / 12.0
			if open_front and cos(a) > -0.15:
				continue
			var b := _box(Vector3(0.22, 0.2, PI * r / 12.0), Vector3(x, SPRING + sin(a) * (r - 0.08), zc + cos(a) * (r - 0.08)), _stones[1])
			b.rotation.x = -(a - PI * 0.5)
		x += 1.2


func _end_wall(xf: float, nx: float) -> void:
	_box(Vector3(0.6, SPRING + (FRONT - BACK) * 0.5 + 0.3, FRONT - BACK + 0.4), Vector3(xf - nx * 0.3, (SPRING + (FRONT - BACK) * 0.5) * 0.5, (BACK + FRONT) * 0.5), _stones[0])


## Обвал: каміння з кістками; під ним — низький лаз (лише підкатом).
func _crawl() -> void:
	var cx := (CRAWL.x + CRAWL.y) * 0.5
	var w := CRAWL.y - CRAWL.x
	_box(Vector3(w, 0.5, FRONT - BACK), Vector3(cx, 1.25, (BACK + FRONT) * 0.5), _stones[0])   # просіла плита — над лазом 1 м
	for k in 30:
		var b := _box(Vector3(_rng.randf_range(0.3, 0.7), _rng.randf_range(0.2, 0.45), _rng.randf_range(0.3, 0.6)), Vector3(cx + _rng.randf_range(-w * 0.6, w * 0.6), 1.5 + _rng.randf_range(0.0, 0.9), _rng.randf_range(BACK + 0.3, 1.0)), _stone())
		b.rotation = Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))
	for k in 8:
		_skull(Vector3(cx + _rng.randf_range(-w * 0.5, w * 0.5), 1.62 + _rng.randf_range(0.0, 0.6), _rng.randf_range(BACK + 0.4, 0.6)), 1.0, 0.8)


## Колодязь на нижній рівень: кам'яне кільце в підлозі, темна глибина, стара драбина.
func _shaft(x: float) -> void:
	_box(Vector3(1.6, 0.05, 1.6), Vector3(x, 0.02, -1.0), _mat("oss_dark", Color("070605"), 1.0))
	for k in 12:
		var a := TAU * k / 12.0
		var b := _box(Vector3(0.45, 0.3, 0.25), Vector3(x + cos(a) * 0.9, 0.15, -1.0 + sin(a) * 0.9), _stones[2])
		b.rotation.y = -a
	_ladder(x, 0.3, -1.6, -1.6)


func _ladder(x: float, y_top: float, y_bot: float, z: float) -> void:
	var wood := _mat("oss_ladder", Color("3a2a1c"), 0.9)
	for sx in [-0.22, 0.22]:
		_box(Vector3(0.06, y_top - y_bot + 0.6, 0.06), Vector3(x + sx, (y_top + y_bot) * 0.5 + 0.3, z), wood)
	var y := y_bot + 0.2
	while y < y_top + 0.5:
		_box(Vector3(0.44, 0.04, 0.04), Vector3(x, y, z), wood)
		y += 0.3


## Гак мисливців на ланцюгу зі склепіння.
func _hook(x: float, z: float) -> void:
	var iron := _mat("chain", Color("2c2622"), 0.45, 0.8)
	var y := SPRING + 1.4
	var k := 0
	while y > 1.5:
		_box(Vector3(0.04, 0.14, 0.08) if k % 2 else Vector3(0.08, 0.14, 0.04), Vector3(x, y, z), iron)
		y -= 0.12
		k += 1
	var hk := _box(Vector3(0.05, 0.3, 0.05), Vector3(x, 1.35, z), iron)
	hk.rotation.z = 0.0
	var tip := _box(Vector3(0.16, 0.05, 0.05), Vector3(x + 0.06, 1.2, z), iron)
	tip.rotation.z = 0.7
	_box(Vector3(0.05, 0.12, 0.05), Vector3(x + 0.12, 1.26, z), iron)


## Кинутий ліхтар мисливця: лежить на боці, ще світить холодним електричним світлом (техніка).
func _lantern(p: Vector3) -> void:
	var body := _box(Vector3(0.22, 0.32, 0.22), p + Vector3(0, 0.11, 0), _mat("oss_lant", Color("2a2c30"), 0.4, 0.7))
	body.rotation.z = PI * 0.5
	_box(Vector3(0.04, 0.16, 0.16), p + Vector3(0.17, 0.11, 0), _mat("oss_lant_glass", Color("d8f0ff"), 0.2, 0.0, Color("c8ecff"), 4.0))
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.75, 0.9, 1.0)
	ol.light_energy = 1.6
	ol.omni_range = 4.5
	ol.light_volumetric_fog_energy = 0.0
	ol.position = p + Vector3(0.5, 0.25, 0)
	add_child(ol)


## Слід сестри: електричний опік на кістках — блакитна пляма з ледь живим світлом.
func _sister_trace(p: Vector3) -> void:
	var mk := _cyl(0.38, 0.02, p, _mat("oss_burn", Color("0e0c0a"), 1.0), Vector3(PI * 0.5, 0, 0))   # обпалені кістки
	mk.scale = Vector3(1.0, 1.0, 0.75)
	var vein := _mat("oss_vein", Color("6ad8f0"), 0.3, 0.0, Color(0.4, 0.85, 1.0), 1.2)
	for k in 5:   # тонкі блакитні жилки, що розходяться від центру
		var a := TAU * k / 5.0 + 0.3
		var v := _box(Vector3(_rng.randf_range(0.14, 0.26), 0.012, 0.01), p + Vector3(cos(a) * 0.12, sin(a) * 0.1, 0.02), vein)
		v.rotation.z = a
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.45, 0.9, 1.0)
	ol.light_energy = 0.35
	ol.omni_range = 2.0
	ol.light_volumetric_fog_energy = 0.0   # без «блакитної кулі» в тумані
	ol.position = p + Vector3(0, 0, 0.5)
	add_child(ol)


## Свічки: кілька воскових стовпчиків із полум'ям і краплями; одне тепле м'яке світло.
func _candles(p: Vector3, n: int) -> void:
	var wax := _mat("oss_wax", Color("d8ccb0"), 0.7)
	var flame := _mat("oss_flame", Color("ffc070"), 0.3, 0.0, Color("ff9a40"), 8.0)
	for k in n:
		var h := _rng.randf_range(0.08, 0.26)
		var c := p + Vector3(_rng.randf_range(-0.25, 0.25), 0.0, _rng.randf_range(-0.12, 0.12))
		_cyl(0.035, h, c + Vector3(0, h * 0.5, 0), wax)
		_box(Vector3(0.022, 0.05, 0.022), c + Vector3(0, h + 0.03, 0), flame)
		_cyl(0.06, 0.012, c + Vector3(0, 0.006, 0), wax)   # калюжка воску
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.6, 0.28)
	ol.light_energy = 1.1
	ol.omni_range = 3.0
	ol.omni_attenuation = 1.4
	ol.light_volumetric_fog_energy = 0.0   # дрібні вогники не освітлюють туман — дорого (десятки ламп)
	ol.position = p + Vector3(0, 0.35, 0.25)
	add_child(ol)


## Лампада під склепінням: латунна чаша на ланцюгах, тепле світло.
func _lampada(p: Vector3) -> void:
	var brass := _mat("oss_brass", Color("6a5230"), 0.4, 0.8)
	_cyl(0.14, 0.1, p, brass)
	_box(Vector3(0.03, 0.05, 0.03), p + Vector3(0, 0.08, 0), _mat("oss_flame", Color("ffc070"), 0.3, 0.0, Color("ff9a40"), 8.0))
	for k in 3:
		var a := TAU * k / 3.0
		var ch := _box(Vector3(0.015, 0.9, 0.015), p + Vector3(cos(a) * 0.07, 0.45, sin(a) * 0.07), _mat("chain", Color("2c2622"), 0.45, 0.8))
		ch.rotation.z = cos(a) * 0.08
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.62, 0.3)
	ol.light_energy = 2.2
	ol.omni_range = 6.0
	ol.light_volumetric_fog_energy = 1.0
	ol.position = p + Vector3(0, 0.1, 0)
	add_child(ol)


## Кабель під склепінням із блоком і діодом — техніка однакова на всіх ярусах.
func _cable(x0: float, x1: float) -> void:
	var m := _mat("cable", Color("0a0a0c"), 0.6)
	var x := x0
	while x < x1 - 0.5:
		var t := fmod(x - x0, 4.0) / 4.0
		_box(Vector3(0.52, 0.04, 0.04), Vector3(x + 0.25, SPRING + 0.9 - sin(t * PI) * 0.25, BACK + 0.35), m)
		x += 0.5
	for bx in [10.0, 28.0]:
		_box(Vector3(0.3, 0.4, 0.14), Vector3(bx, SPRING + 0.5, BACK + 0.32), _mat("oss_box", Color("202428"), 0.4, 0.6))
		_box(Vector3(0.06, 0.06, 0.04), Vector3(bx, SPRING + 0.62, BACK + 0.4), _mat("oss_led", Color("ff3020"), 0.3, 0.0, Color("ff3020"), 6.0))


## Купа кісток і черепів — висип біля стіни, вища в середині.
func _bone_heap(x: float, z: float, w: float, h: float) -> void:
	for k in int(w * 34):
		var ox := _rng.randf_range(-w * 0.5, w * 0.5)
		var hh := h * (1.0 - pow(absf(ox) / (w * 0.5), 2.0))
		var p := Vector3(x + ox, _rng.randf_range(0.02, hh + 0.02), z + _rng.randf_range(-0.3, 0.45) * (1.0 - absf(ox) / w))
		if _rng.randf() < 0.22:
			_skull(p + Vector3(0, 0.06, 0), 1.0 if _rng.randf() < 0.6 else -1.0, _rng.randf_range(0.6, 0.85))
		else:
			_loose_bone(p, _rng.randf_range(0.85, 1.1))


## Розбита дерев'яна труна: скриня, накривка зсунута чи впала, всередині — темно й кістки.
func _coffin(p: Vector3, yaw: float, broken: bool) -> void:
	var wood := _mat("oss_coffin", Color("2e2018"), 0.95)
	var wood_d := _mat("oss_coffin_d", Color("1e1610"), 1.0)
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	add_child(n)
	_box(Vector3(1.9, 0.08, 0.6), Vector3(0, 0.04, 0), wood_d, n)
	for sd in [-1.0, 1.0]:
		_box(Vector3(1.9, 0.42, 0.06), Vector3(0, 0.25, sd * 0.28), wood, n)
	for sd in [-1.0, 1.0]:
		_box(Vector3(0.06, 0.42, 0.6), Vector3(sd * 0.92, 0.25, 0), wood, n)
	_box(Vector3(1.8, 0.05, 0.5), Vector3(0, 0.12, 0), _mat("oss_dark", Color("070605"), 1.0), n)
	var lid := _box(Vector3(2.0, 0.06, 0.66), Vector3(0, 0.49, 0), wood, n)
	if broken:   # накривка впала поруч, половина відламана
		lid.position = Vector3(0.4, 0.2, 0.62)
		lid.rotation = Vector3(0.0, 0.2, -0.32)
		lid.scale.x = 0.6
	else:
		lid.position = Vector3(0.35, 0.5, 0.1)
		lid.rotation.y = 0.18
	for k in 4:   # кістки небіжчика всередині
			_skull(p + Vector3(_rng.randf_range(-0.5, 0.5), 0.2, _rng.randf_range(-0.1, 0.1)), 1.0, 0.7)


## Корінь, що проріс крізь склепіння: кілька ламаних темних відрізків донизу.
func _root(base: Vector3) -> void:
	var m := _mat("oss_root", Color("1a1610"), 1.0)
	var zc := (BACK + FRONT) * 0.5
	var r := (FRONT - BACK) * 0.5
	if open_front and base.z > -0.6:
		return
	var y := SPRING + sqrt(maxf(0.0, r * r - pow(base.z - zc, 2.0))) - 0.05
	var p := Vector3(base.x, y, base.z)
	var ln := _rng.randf_range(0.4, 1.6)
	for k in int(ln / 0.18):
		var d := Vector3(_rng.randf_range(-0.06, 0.06), -0.18, _rng.randf_range(-0.04, 0.04))
		var seg := _box(Vector3(0.025, 0.2, 0.025), p + d * 0.5, m)
		seg.rotation = Vector3(d.z * 3.0, 0, -d.x * 3.0)
		p += d


func _puddle(p: Vector3, r: float) -> void:
	var pd := _cyl(r, 0.01, p, _mat("oss_puddle", Color(0.05, 0.05, 0.045), 0.04, 0.3))
	pd.scale = Vector3(1.0, 1.0, 0.55)


## Обвалена облицівка: голий грубий камінь і висип кісток під ним.
func _collapse(xa: float, xb: float) -> void:
	_box(Vector3(xb - xa, SPRING + 0.1, 0.3), Vector3((xa + xb) * 0.5, (SPRING + 0.1) * 0.5, BACK - 0.2), _cat("dirt", 1.0))
	for k in int((xb - xa) * 9):
		var b := _box(Vector3(_rng.randf_range(0.2, 0.55), _rng.randf_range(0.15, 0.4), _rng.randf_range(0.2, 0.4)), Vector3(_rng.randf_range(xa, xb), _rng.randf_range(0.1, SPRING), BACK + _rng.randf_range(-0.05, 0.12)), _stone())
		b.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.4))
	_bone_heap((xa + xb) * 0.5, BACK + 0.6, xb - xa + 0.6, 0.55)


## Бічний хід: низька арка в стіні, за нею — коридор у темряву з ледь живим холодним світлом далеко.
func _passage(px: float) -> void:
	var dark := _mat("oss_dark", Color("070605"), 1.0)
	for sd in [-1.0, 1.0]:
		_box(Vector3(0.3, 2.0, 4.0), Vector3(px + sd * 0.85, 1.0, BACK - 2.0), _stones[1])
	_box(Vector3(2.0, 0.4, 4.0), Vector3(px, 2.15, BACK - 2.0), _stones[0])
	_box(Vector3(1.4, 2.0, 0.1), Vector3(px, 1.0, BACK - 4.0), dark)
	for k in 7:   # арка з каменів над входом
		var a := PI * k / 6.0
		var b := _box(Vector3(0.3, 0.25, 0.4), Vector3(px - cos(a) * 0.82, 1.9 + sin(a) * 0.45, BACK + 0.05), _stones[2])
		b.rotation.z = a - PI * 0.5
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.5, 0.62, 0.8)
	ol.light_energy = 0.7
	ol.omni_range = 3.0
	ol.light_volumetric_fog_energy = 0.0
	ol.position = Vector3(px, 1.2, BACK - 3.3)
	add_child(ol)


## Тріщина в склепінні: пролом із корінням, крізь нього — холодне світло м'яким стовпом у тумані.
func _crack_light(p: Vector3) -> void:
	for k in 6:
		var b := _box(Vector3(_rng.randf_range(0.2, 0.4), 0.12, _rng.randf_range(0.2, 0.4)), p + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.1, 0.2), _rng.randf_range(-0.4, 0.4)), _stone())
		b.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.62, 0.72, 0.9)
	ol.light_energy = 2.4
	ol.omni_range = 5.5
	ol.omni_attenuation = 1.1
	ol.light_volumetric_fog_energy = 2.6
	ol.position = p + Vector3(0, -0.4, 0)
	add_child(ol)
	var low := OmniLight3D.new()   # пляма світла на підлозі під тріщиною
	low.light_color = Color(0.55, 0.66, 0.85)
	low.light_energy = 1.2
	low.omni_range = 2.4
	low.light_volumetric_fog_energy = 0.0
	low.position = Vector3(p.x, 0.5, p.z)
	add_child(low)


## Передній план (вид гри): темні силуети — грубі опори й ланцюги між камерою та героєм.
## Сміття й бруд: щебінь і камінці, валики землі під стінами, мул, ганчір'я, черепки, недогарки.
func _debris(x0: float, x1: float) -> void:
	var dirt := _cat("dirt", 1.0)
	var mud := _cat("dirt", 1.0, Color(0.55, 0.5, 0.45), "cat_mud")
	mud.roughness = 0.35
	var x := x0 + 0.3
	while x < x1 - 0.3:   # низький нанос землі й пилу під задньою стіною (не в прорізах каплиці й ходів)
		var free := absf(x - (CHAPEL.x + CHAPEL.y) * 0.5) > (CHAPEL.y - CHAPEL.x) * 0.5 + 0.2
		for px in PASSAGES:
			free = free and absf(x - px) > 1.0
		if free:
			for k in 3:   # кілька зсунутих пласких «латок» — нерівний край, а не подушка
				var r := _rng.randf_range(0.22, 0.45)
				var mound := _sphere(r, Vector3(x + _rng.randf_range(-0.3, 0.3), -0.01, BACK + _rng.randf_range(0.12, 0.4)), dirt, 8)
				mound.scale = Vector3(_rng.randf_range(0.8, 1.6), _rng.randf_range(0.08, 0.16), _rng.randf_range(0.5, 0.9))
				mound.rotation.y = _rng.randf() * TAU
		x += _rng.randf_range(0.5, 1.0)
	for k in 34:   # бруд і пил на підлозі — нерівні латки, що ламають сітку плит
		var cx := _rng.randf_range(x0 + 0.5, x1 - 0.5)
		var cz := _rng.randf_range(BACK + 0.4, 1.2)
		for j in _rng.randi_range(2, 4):
			var pm := _sphere(_rng.randf_range(0.25, 0.7), Vector3(cx + _rng.randf_range(-0.5, 0.5), -0.004, cz + _rng.randf_range(-0.35, 0.35)), dirt if _rng.randf() < 0.7 else mud, 18)   # гладкий край
			pm.scale = Vector3(_rng.randf_range(0.8, 1.8), 0.012, _rng.randf_range(0.5, 1.1))
			pm.rotation.y = _rng.randf() * TAU
	var rock := _stones[2]
	for k in 360:   # щебінь і камінці — густіше біля стін і під обвалами
		var near_wall := _rng.randf() < 0.6
		var z := BACK + _rng.randf_range(0.2, 0.9) if near_wall else _rng.randf_range(BACK + 0.9, 0.8)
		var s := _rng.randf_range(0.015, 0.07) * (1.6 if _rng.randf() < 0.08 else 1.0)
		var r := _sphere(s, Vector3(_rng.randf_range(x0 + 0.2, x1 - 0.2), s * 0.4, z), rock, 6)
		r.scale = Vector3(_rng.randf_range(0.7, 1.4), _rng.randf_range(0.5, 0.9), _rng.randf_range(0.7, 1.3))
		r.rotation = Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())
	var cloth := _mat("oss_rag", Color("2a221c"), 1.0)
	for k in 10:   # ганчір'я
		var rg := _box(Vector3(_rng.randf_range(0.2, 0.5), 0.015, _rng.randf_range(0.15, 0.35)), Vector3(_rng.randf_range(x0 + 1, x1 - 1), 0.012, _rng.randf_range(BACK + 0.4, 0.3)), cloth)
		rg.rotation = Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf() * TAU, _rng.randf_range(-0.1, 0.1))
	var clay := _mat("oss_clay", Color("6a3a24"), 0.9)
	for k in 16:   # черепки розбитих глеків
		var sh := _box(Vector3(_rng.randf_range(0.04, 0.1), 0.012, _rng.randf_range(0.03, 0.08)), Vector3(_rng.randf_range(x0 + 1, x1 - 1), 0.01, _rng.randf_range(BACK + 0.3, 0.2)), clay)
		sh.rotation = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))
	var wax := _mat("oss_wax", Color("d8ccb0"), 0.7)
	for k in 14:   # недогарки свічок
		var h := _rng.randf_range(0.02, 0.06)
		var c := _cyl(0.03, h, Vector3(_rng.randf_range(x0 + 0.5, x1 - 0.5), h * 0.5, BACK + _rng.randf_range(0.25, 0.6)), wax)
		if _rng.randf() < 0.3:
			c.rotation.z = PI * 0.5
