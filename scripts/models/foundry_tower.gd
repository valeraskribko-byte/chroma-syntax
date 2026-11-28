extends PrisonBlock
class_name FoundryTower
## Модель 6 · Ливарня (вихід з ярусу 1 нагору): висока закіптюжена цегляна вежа. Унизу — пляшкова піч
## з пащею, де світиться розплав; жолоб розплавленого металу тече до ями з глиняною формою дзвону;
## кран-балка з ковшем; дерев'яне колесо-топчак крана. Угору — яруси дерев'яних риштувань (вертикальний
## паркур), драбини, ланцюговий підйомник. Під склепінням — великий бронзовий дзвін у дерев'яній рамі,
## у задній стіні високі вікна з холодним денним світлом. Захаращено: вугілля, злитки, ковадло, форми,
## шлак, іскри. Техніка як на всіх ярусах: кабель угору, блок із діодом, електрична лебідка на підйомнику.
## Вежа вздовж X (0..TW), задня стіна — z = BACK, площина гри — z ≈ 0. open_front = true — без передньої стіни.

const TW := 24.0
const BACK := -6.0
const FRONT := 3.0
const TOP := 32.0
const KILN := Vector3(4.6, 0.0, -3.6)
const PIT := Vector3(12.5, 0.0, -2.4)
const BELL := Vector3(12.5, 23.2, -2.6)
# яруси риштувань: [x0, x1, висота]
const DECKS := [[7.4, 11.0, 6.0], [15.0, 21.5, 6.5], [6.0, 17.5, 12.5], [0.6, 8.5, 18.5], [13.0, 23.4, 21.0], [0.6, 10.5, 27.0]]
const LIFT_X := 22.6
@export var for_game := false

var _brick: Material
var _wood: Material
var _iron: Material
var _lava: ShaderMaterial


func _build() -> void:
	_brick = _cat("brick", 2.0)
	_wood = _cat("wood", 1.5)
	_iron = _cat("iron", 1.0)
	_lava = ShaderMaterial.new()
	_lava.shader = preload("res://shaders/lava.gdshader")
	# --- стіни, підлога
	_box(Vector3(TW, 0.3, FRONT - BACK + 4.0), Vector3(TW * 0.5, -0.15, (BACK + FRONT) * 0.5 + 2.0), _cat("floor", 2.0, Color(0.6, 0.55, 0.5)))
	_back_wall()
	for sx in [0.0, TW]:
		_box(Vector3(0.8, TOP, FRONT - BACK), Vector3(sx + (-0.4 if sx == 0.0 else 0.4), TOP * 0.5, (BACK + FRONT) * 0.5), _brick)
	if not open_front:
		_box(Vector3(TW, TOP, 0.6), Vector3(TW * 0.5, TOP * 0.5, FRONT + 0.3), _brick)
	_roof()
	# --- виробництво
	_kiln()
	_channel()
	_pit()
	_crane()
	_treadwheel(Vector3(19.4, 0.0, -3.4))
	# --- вертикаль: риштування, драбини, ланцюговий підйомник
	for d in DECKS:
		_deck(d[0], d[1], d[2])
	_ladder_w(8.0, 0.0, 6.0, 0.3)
	_ladder_w(16.2, 6.5, 12.5, -1.6)
	_ladder_w(7.2, 12.5, 18.5, -1.6)
	_ladder_w(4.0, 18.5, 27.0, -1.6)
	_chain_lift()
	_bell_frame()
	# --- захаращеність
	_coal(Vector3(8.4, 0.0, -4.4), 1.6)
	_coal(Vector3(1.6, 0.0, -1.5), 1.0)
	_ingots(Vector3(15.6, 0.0, -4.6))
	_anvil(Vector3(10.2, 0.0, -0.9))
	for k in 6:
		_mold(Vector3(_rng.randf_range(14.0, 18.0), 0.0, _rng.randf_range(-1.6, -0.4)), _rng.randf_range(0.25, 0.5))
	for k in 5:
		_bucket(Vector3(_rng.randf_range(6.5, 11.5), 0.0, _rng.randf_range(-1.2, 0.4)))
	for k in 30:
		var sl := _sphere_m(_rng.randf_range(0.06, 0.18), Vector3(_rng.randf_range(5.0, 14.0), 0.03, _rng.randf_range(-3.0, 0.6)), _mat("fd_slag", Color("2a2622"), 0.7, 0.3))
		sl.scale = Vector3(1.0, 0.5, 1.0)
	_sparks()
	_tech()
	_hanging()
	_wall_detail()
	_flue()
	_sand()
	# --- світло: жар знизу, холодні вікна вгорі, кілька ліхтарів на риштуваннях
	_omni(KILN + Vector3(0.0, 1.2, 2.6), Color(1.0, 0.5, 0.18), 5.0, 12.0, 0.9)
	_omni(Vector3(9.0, 0.6, -2.6), Color(1.0, 0.55, 0.2), 2.2, 6.0, 0.5)
	_omni(PIT + Vector3(0, 2.4, 1.2), Color(1.0, 0.5, 0.2), 1.6, 5.0, 0.4)
	for wx in [6.5, 18.5]:
		_omni(Vector3(wx, 28.5, BACK + 2.0), Color(0.62, 0.72, 0.92), 6.0, 16.0, 1.8)
	_omni(Vector3(12.5, 15.0, -0.5), Color(0.55, 0.62, 0.8), 2.4, 18.0, 0.3)   # розсіяне денне з вікон — середина не провал
	_omni(BELL + Vector3(0, 1.0, 2.2), Color(0.65, 0.72, 0.9), 1.6, 6.0, 0.0)  # відблиск на дзвоні
	_omni(PIT + Vector3(0, 6.0, 0.0), Color(1.0, 0.45, 0.18), 1.2, 9.0, 1.2)  # жар підсвічує дим над ямою — тепла пляма догори
	for lp in [Vector3(8.5, 6.9, -0.8), Vector3(16.0, 7.4, -0.8), Vector3(9.0, 13.4, -0.8), Vector3(14.5, 13.4, -0.8), Vector3(3.0, 19.4, -0.8),
			Vector3(15.0, 21.9, -0.8), Vector3(20.0, 21.9, -0.8), Vector3(7.0, 27.9, -0.8)]:
		_hang_lantern(lp)
	if for_game:
		_merge_static()


func _omni(p: Vector3, c: Color, e: float, r: float, fog: float) -> void:
	var ol := OmniLight3D.new()
	ol.light_color = c
	ol.light_energy = e
	ol.omni_range = r
	ol.omni_attenuation = 1.2
	ol.light_volumetric_fog_energy = fog
	ol.position = p
	add_child(ol)


func _sphere_m(r: float, p: Vector3, mat: Material, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = segs / 2
	mi.mesh = sm
	mi.material_override = mat
	mi.position = p
	add_child(mi)
	return mi


func _cyl_m(r: float, h: float, p: Vector3, mat: Material, rot := Vector3.ZERO, top_r := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if top_r < 0.0 else top_r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	add_child(mi)
	return mi


## Тіло обертання за профілем [(радіус, висота), ...] — піч, дзвін, ківш, форма.
func _lathe(profile: Array, p: Vector3, mat: Material, segs := 24) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var slope := Vector2(b.y - a.y, -(b.x - a.x)).normalized()   # нормаль профілю (назовні)
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var q := [Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x), Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x),
				Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x), Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)]
			var n0 := Vector3(cos(t0) * slope.x, slope.y, sin(t0) * slope.x)
			var n1 := Vector3(cos(t1) * slope.x, slope.y, sin(t1) * slope.x)
			for v in [[q[0], n0], [q[2], n1], [q[1], n1], [q[0], n0], [q[3], n0], [q[2], n1]]:
				st.set_normal(v[1])
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: Material = mat
	if mat is StandardMaterial3D:
		m = mat.duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = p
	add_child(mi)
	return mi


## Задня стіна з контрфорсами й двома високими арковими вікнами вгорі.
func _back_wall() -> void:
	var cuts := [0.0]
	for wx in [6.5, 18.5]:
		cuts.append(wx - 1.6); cuts.append(wx + 1.6)
	cuts.append(TW)
	for i in range(0, cuts.size(), 2):   # суцільні шматки на всю висоту
		_box(Vector3(cuts[i + 1] - cuts[i], TOP, 0.7), Vector3((cuts[i] + cuts[i + 1]) * 0.5, TOP * 0.5, BACK - 0.35), _brick)
	for wx in [6.5, 18.5]:   # під і над вікнами
		_box(Vector3(3.2, 25.0, 0.7), Vector3(wx, 12.5, BACK - 0.35), _brick)
		_box(Vector3(3.2, 1.0, 0.7), Vector3(wx, TOP - 0.5, BACK - 0.35), _brick)
		_box(Vector3(3.0, 6.0, 0.1), Vector3(wx, 28.0, BACK - 0.6), _mat("fd_sky", Color("9aa8c0"), 0.4, 0.0, Color("b0c0dc"), 1.4))
		for k in 4:
			_box(Vector3(0.1, 6.0, 0.12), Vector3(wx - 1.05 + k * 0.7, 28.0, BACK - 0.5), _iron)
		for k in 3:
			_box(Vector3(3.0, 0.1, 0.12), Vector3(wx, 26.0 + k * 1.6, BACK - 0.5), _iron)
		_box(Vector3(3.6, 0.3, 0.9), Vector3(wx, 24.9, BACK - 0.1), _brick)   # підвіконня
	var x := 3.0
	while x < TW - 1.0:   # контрфорси
		if absf(x - 6.5) > 2.0 and absf(x - 18.5) > 2.0:
			_box(Vector3(0.9, TOP, 0.6), Vector3(x, TOP * 0.5, BACK + 0.25), _brick)
		x += 4.0


## Дах: балки й дощатий настил під склепінням (у виді гри — лише задня частина).
func _roof() -> void:
	var zf := -1.0 if open_front else FRONT
	_box(Vector3(TW, 0.4, zf - BACK), Vector3(TW * 0.5, TOP + 0.2, (BACK + zf) * 0.5), _wood)
	var x := 1.0
	while x < TW:
		_box(Vector3(0.35, 0.45, zf - BACK), Vector3(x, TOP - 0.25, (BACK + zf) * 0.5), _wood)
		x += 2.0


## Пляшкова піч: цегляне тіло обертання, димар через дах, паща з розплавом, залізні дверцята.
func _kiln() -> void:
	_lathe([Vector2(2.4, 0.0), Vector2(2.6, 1.4), Vector2(2.3, 3.6), Vector2(1.5, 5.6), Vector2(0.9, 7.0), Vector2(0.8, TOP + 0.5)], KILN, _brick, 20)
	var mouth := KILN + Vector3(0.0, 0.0, 2.45)   # поверхня печі на висоті пащі
	_box(Vector3(1.9, 1.7, 0.5), mouth + Vector3(0, 0.85, 0.05), _brick)                       # обрамлення
	_box(Vector3(1.2, 1.05, 0.3), mouth + Vector3(0, 0.7, 0.2), _mat("fd_mouth", Color("0a0604"), 1.0))
	_box(Vector3(1.0, 0.75, 0.05), mouth + Vector3(0, 0.62, 0.32), _lava)                       # жар у глибині пащі
	_box(Vector3(2.1, 0.2, 0.6), mouth + Vector3(0, 1.75, 0.08), _iron)                         # залізна перемичка
	for sd in [-1.0, 1.0]:   # прочинені залізні дверцята на петлях
		var dr := _box(Vector3(0.62, 1.0, 0.06), mouth + Vector3(sd * 0.85, 0.7, 0.62), _iron)
		dr.rotation.y = -sd * 1.1
	# міхи біля печі
	var bel := _box(Vector3(1.4, 0.35, 0.8), KILN + Vector3(-2.6, 0.9, 1.4), _cat("wood", 1.0, Color(0.6, 0.4, 0.3), "fd_leather"))
	bel.rotation.z = 0.25
	_box(Vector3(0.08, 0.08, 1.4), KILN + Vector3(-1.9, 0.9, 1.2), _iron)


## Жолоб: кам'яний лоток від печі до ями, у ньому тече розплав.
func _channel() -> void:
	var a := KILN + Vector3(0.6, 0.35, 2.4)
	var b := PIT + Vector3(-1.4, 0.35, 0.0)
	var mid := (a + b) * 0.5
	var ln := Vector2(b.x - a.x, b.z - a.z).length()
	var ang := atan2(b.z - a.z, b.x - a.x)
	var tr := _box(Vector3(ln, 0.35, 0.6), mid + Vector3(0, -0.12, 0), _stones[2])
	tr.rotation.y = -ang
	var lv := _box(Vector3(ln, 0.06, 0.4), mid + Vector3(0, 0.07, 0), _lava)
	lv.rotation.y = -ang


## Яма для відливання: темне заглиблення з глиняною формою дзвону, в отвір стікає розплав.
func _pit() -> void:
	_box(Vector3(3.6, 0.06, 3.0), PIT + Vector3(0, 0.02, 0), _mat("fd_pit", Color("0c0806"), 1.0))
	for sd in [-1.0, 1.0]:
		_box(Vector3(3.8, 0.4, 0.3), PIT + Vector3(0, 0.2, sd * 1.6), _stones[1])
		_box(Vector3(0.3, 0.4, 3.2), PIT + Vector3(sd * 1.9, 0.2, 0), _stones[1])
	var clay := _mat("fd_clay", Color("6a4a32"), 0.95)
	_lathe([Vector2(1.3, 0.0), Vector2(1.25, 0.6), Vector2(0.95, 1.4), Vector2(0.55, 1.75), Vector2(0.0, 1.85)], PIT, clay, 18)
	_cyl_m(0.14, 0.12, PIT + Vector3(0, 1.88, 0), _lava)   # літник із розплавом


## Кран: дерев'яна щогла з укосиною, ланцюг, ківш із розплавом.
func _crane() -> void:
	var base := Vector3(9.4, 0.0, -2.0)
	_box(Vector3(0.45, 14.0, 0.45), base + Vector3(0, 7.0, 0), _wood)
	var jib := _box(Vector3(5.0, 0.35, 0.35), base + Vector3(2.2, 13.4, 0), _wood)
	var brace := _box(Vector3(3.2, 0.25, 0.25), base + Vector3(1.2, 12.2, 0), _wood)
	brace.rotation.z = 0.55
	var hx := base.x + 4.2
	var y := 13.2
	while y > 5.3:   # ланцюг
		_box(Vector3(0.05, 0.16, 0.1) if int(y * 10) % 2 else Vector3(0.1, 0.16, 0.05), Vector3(hx, y, base.z), _iron)
		y -= 0.14
	var ladle := Vector3(hx, 4.0, base.z)
	_lathe([Vector2(0.0, 0.0), Vector2(0.55, 0.15), Vector2(0.7, 0.6), Vector2(0.75, 1.1)], ladle, _iron, 16)
	_cyl_m(0.68, 0.06, ladle + Vector3(0, 1.0, 0), _lava)
	for sd in [-1.0, 1.0]:
		_box(Vector3(0.06, 1.4, 0.06), ladle + Vector3(sd * 0.72, 1.6, 0), _iron)
	_box(Vector3(1.5, 0.08, 0.08), ladle + Vector3(0, 2.3, 0), _iron)
	_omni(ladle + Vector3(0, 1.5, 0.8), Color(1.0, 0.55, 0.2), 2.5, 5.0, 1.0)
	_cyl_m(0.22, 0.14, base + Vector3(0, 13.6, 0.3), _iron, Vector3(PI * 0.5, 0, 0))   # блок для каната з колеса


## Колесо-топчак: великий дерев'яний барабан на А-подібних стояках, усередині ходили люди.
func _treadwheel(c: Vector3) -> void:
	var r := 2.3
	var hub := c + Vector3(0, r + 0.35, 0)
	var segs := 32
	var seg_l := TAU * r / segs + 0.05
	for side in [-0.75, 0.75]:
		for k in segs:   # суцільний обід
			var a := TAU * (k + 0.5) / segs
			var b := _box(Vector3(0.22, seg_l, 0.16), hub + Vector3(cos(a) * r, sin(a) * r, side), _wood)
			b.rotation.z = a
		for k in 6:   # шість спиць
			var sp := _box(Vector3(r * 2.0, 0.14, 0.12), hub + Vector3(0, 0, side), _wood)
			sp.rotation.z = TAU * k / 12.0
	for k in segs:   # сходинки всередині барабана
		var a := TAU * (k + 0.5) / segs
		var st := _box(Vector3(0.16, 0.05, 1.5), hub + Vector3(cos(a) * (r - 0.12), sin(a) * (r - 0.12), 0), _wood)
		st.rotation.z = a
	_cyl_m(0.12, 2.6, hub, _iron, Vector3(PI * 0.5, 0, 0))   # вісь
	_cyl_m(0.32, 0.5, hub + Vector3(0, 0, 1.15), _wood, Vector3(PI * 0.5, 0, 0))   # барабан для каната
	for sd in [-1.0, 1.0]:   # рама: стояк із кожного боку, підкоси, лежень
		_box(Vector3(0.28, r + 0.6, 0.28), c + Vector3(0, (r + 0.6) * 0.5, sd * 1.1), _wood)
		for lean in [-1.0, 1.0]:
			var leg := _box(Vector3(0.18, 1.6, 0.18), c + Vector3(lean * 0.45, 0.7, sd * 1.1), _wood)
			leg.rotation.z = lean * 0.6
		_box(Vector3(3.0, 0.22, 0.3), c + Vector3(0, 0.11, sd * 1.1), _wood)
	# канат із барабана до блока на верхівці крана
	var top := Vector3(9.4, 13.6, -1.7)
	var from := hub + Vector3(0, 0.32, 1.15)
	var rope := _box(Vector3(0.04, 0.04, from.distance_to(top)), (from + top) * 0.5, _mat("fd_rope", Color("5a4a34"), 1.0))
	rope.basis = Basis.looking_at(top - from, Vector3.UP)
	_brazier(c + Vector3(-2.6, 0.0, 1.6))


## Жаровня: залізна чаша на ніжках із жаром — тепле джерело світла.
func _brazier(c: Vector3) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		var lg := _box(Vector3(0.06, 0.8, 0.06), c + Vector3(cos(a) * 0.22, 0.4, sin(a) * 0.22), _iron)
		lg.rotation = Vector3(sin(a) * 0.2, 0, -cos(a) * 0.2)
	_lathe([Vector2(0.0, 0.0), Vector2(0.3, 0.05), Vector2(0.42, 0.3)], c + Vector3(0, 0.75, 0), _iron, 14)
	_cyl_m(0.38, 0.06, c + Vector3(0, 1.0, 0), _lava)
	_omni(c + Vector3(0, 1.4, 0.3), Color(1.0, 0.55, 0.25), 2.6, 6.5, 0.6)


## Ярус риштувань: дощатий настил, балки-опори до підлоги, поруччя (подекуди зламане).
func _deck(x0: float, x1: float, y: float) -> void:
	var z0 := -3.2
	var z1 := 0.6
	_box(Vector3(x1 - x0, 0.12, z1 - z0), Vector3((x0 + x1) * 0.5, y - 0.06, (z0 + z1) * 0.5), _wood)
	for zz in [z0 + 0.15, z1 - 0.15]:   # поздовжні балки
		_box(Vector3(x1 - x0, 0.25, 0.22), Vector3((x0 + x1) * 0.5, y - 0.25, zz), _wood)
	var x := x0 + 0.2
	while x <= x1:   # стовпи до низу лише ззаду — площина гри відкрита
		_box(Vector3(0.22, y, 0.22), Vector3(x, y * 0.5, z0 + 0.15), _wood)
		var br := _box(Vector3(0.12, 2.2, 0.12), Vector3(x, y - 0.9, z0 + 0.9), _wood)
		br.rotation.x = 0.7   # консольні укоси під настилом
		x += 4.0
	if _rng.randf() < 0.85:   # поруччя
		_box(Vector3(x1 - x0, 0.08, 0.08), Vector3((x0 + x1) * 0.5, y + 1.0, z0 + 0.1), _wood)


func _ladder_w(x: float, y0: float, y1: float, z: float) -> void:
	for sx in [-0.24, 0.24]:
		_box(Vector3(0.07, y1 - y0 + 1.0, 0.07), Vector3(x + sx, (y0 + y1) * 0.5 + 0.5, z), _wood)
	var y := y0 + 0.3
	while y < y1 + 0.8:
		_box(Vector3(0.48, 0.05, 0.05), Vector3(x, y, z), _wood)
		y += 0.32


## Ланцюговий підйомник: дві напрямні, платформа, противага, шків угорі й електрична лебідка (техніка).
func _chain_lift() -> void:
	for sz in [-2.4, -0.4]:
		_box(Vector3(0.16, 24.0, 0.16), Vector3(LIFT_X, 12.0, sz), _iron)
		var y := 23.5
		while y > 9.3:
			_box(Vector3(0.05, 0.14, 0.1), Vector3(LIFT_X - 0.5, y, sz + 0.2), _iron)
			y -= 0.13
	_box(Vector3(1.9, 0.15, 2.0), Vector3(LIFT_X - 0.4, 9.0, -1.4), _wood)   # платформа
	_box(Vector3(0.6, 1.2, 0.5), Vector3(LIFT_X - 0.4, 15.0, -2.8), _iron)  # противага
	_cyl_m(0.5, 0.2, Vector3(LIFT_X - 0.5, 24.0, -1.4), _iron, Vector3(PI * 0.5, 0, 0))   # шків
	_box(Vector3(0.6, 0.5, 0.5), Vector3(LIFT_X - 0.4, 24.6, -2.6), _mat("fd_motor", Color("2a3036"), 0.4, 0.7))
	_box(Vector3(0.08, 0.08, 0.04), Vector3(LIFT_X - 0.4, 24.75, -2.33), _mat("fd_led", Color("30ff70"), 0.3, 0.0, Color("30ff70"), 6.0))


## Дзвін у дерев'яній рамі під склепінням.
func _bell_frame() -> void:
	var bronze := _mat("fd_bronze", Color(0.5, 0.36, 0.18), 0.35, 0.85)
	_lathe([Vector2(1.7, 0.0), Vector2(1.62, 0.2), Vector2(1.45, 0.5), Vector2(1.15, 1.4), Vector2(1.0, 2.3), Vector2(0.9, 2.75), Vector2(0.5, 2.95), Vector2(0.0, 3.0)], BELL, bronze, 28)
	_cyl_m(1.72, 0.12, BELL + Vector3(0, 0.15, 0), _mat("fd_patina", Color(0.22, 0.34, 0.28), 0.6, 0.4))   # зелений наліт по губі
	_cyl_m(0.12, 1.6, BELL + Vector3(0, 0.8, 0), _iron)                                            # язик
	_sphere_m(0.24, BELL + Vector3(0, 0.0, 0), _iron)
	for sd in [-1.0, 1.0]:   # стояки рами й ярмо
		_box(Vector3(0.45, 8.0, 0.45), Vector3(BELL.x + sd * 2.4, BELL.y + 0.5, BELL.z), _wood)
	_box(Vector3(5.4, 0.55, 0.55), BELL + Vector3(0, 3.35, 0), _wood)
	_box(Vector3(0.4, 0.4, 0.4), BELL + Vector3(0, 3.1, 0), _iron)


func _coal(c: Vector3, r: float) -> void:
	var coal := _mat("fd_coal", Color("141210"), 0.6, 0.2)
	for k in int(r * 70):
		var a := _rng.randf() * TAU
		var d := _rng.randf() * r
		var hh := (1.0 - d / r) * r * 0.5
		var s := _sphere_m(_rng.randf_range(0.05, 0.12), c + Vector3(cos(a) * d, _rng.randf_range(0.0, hh), sin(a) * d * 0.7), coal, 6)
		s.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())


func _ingots(c: Vector3) -> void:
	var br := _mat("fd_ingot", Color(0.45, 0.32, 0.16), 0.4, 0.8)
	for layer in 4:
		for k in 5:
			var b := _box(Vector3(0.5, 0.12, 0.14), c + Vector3((k - 2) * 0.17 if layer % 2 == 0 else 0.0, 0.07 + layer * 0.13, 0.0 if layer % 2 == 0 else (k - 2) * 0.17), br)
			b.rotation.y = 0.0 if layer % 2 == 0 else PI * 0.5


func _anvil(c: Vector3) -> void:
	_box(Vector3(0.5, 0.6, 0.5), c + Vector3(0, 0.3, 0), _wood)   # колода
	_box(Vector3(0.7, 0.18, 0.28), c + Vector3(0, 0.72, 0), _iron)
	_box(Vector3(0.35, 0.12, 0.22), c + Vector3(0, 0.6, 0), _iron)
	var horn := _cyl_m(0.08, 0.35, c + Vector3(0.48, 0.74, 0), _iron, Vector3(0, 0, PI * 0.5), 0.01)
	_box(Vector3(0.05, 0.05, 0.5), c + Vector3(-0.1, 0.84, 0.1), _iron)   # кліщі


func _mold(c: Vector3, s: float) -> void:
	_lathe([Vector2(s, 0.0), Vector2(s * 0.95, s * 0.5), Vector2(s * 0.5, s * 0.9), Vector2(0.0, s)], c, _mat("fd_clay", Color("6a4a32"), 0.95), 12)


func _bucket(c: Vector3) -> void:
	_lathe([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.24, 0.35), Vector2(0.24, 0.36)], c, _iron, 12)


## Іскри в повітрі біля печі й жолоба — дрібні світні цятки.
func _sparks() -> void:
	var sp := _mat("fd_spark", Color("ffc070"), 0.3, 0.0, Color("ffa040"), 9.0)
	for k in 60:
		var p := KILN + Vector3(_rng.randf_range(-1.0, 6.0), _rng.randf_range(0.5, 5.0), _rng.randf_range(1.0, 3.2))
		_box(Vector3(0.025, 0.025, 0.025), p, sp)


## Техніка: кабель угору по задній стіні, блок із діодом біля печі.
func _tech() -> void:
	var cab := _mat("cable", Color("0a0a0c"), 0.6)
	_box(Vector3(0.06, TOP - 1.0, 0.06), Vector3(11.0, (TOP - 1.0) * 0.5, BACK + 0.62), cab)
	_box(Vector3(0.06, TOP - 1.0, 0.06), Vector3(11.15, (TOP - 1.0) * 0.5, BACK + 0.62), cab)
	_box(Vector3(0.4, 0.5, 0.16), Vector3(11.1, 2.0, BACK + 0.68), _mat("fd_box", Color("202428"), 0.4, 0.6))
	_box(Vector3(0.07, 0.07, 0.04), Vector3(11.1, 2.15, BACK + 0.78), _mat("fd_led2", Color("ff3020"), 0.3, 0.0, Color("ff3020"), 6.0))


## Ліхтар, що висить на гаку під настилом риштування (тепле м'яке світло, без туману — дешево).
func _hang_lantern(p: Vector3) -> void:
	_box(Vector3(0.18, 0.26, 0.18), p, _iron)
	_box(Vector3(0.1, 0.16, 0.1), p, _mat("fd_flame", Color("ffd090"), 0.3, 0.0, Color("ffa050"), 6.0))
	_omni(p + Vector3(0, -0.1, 0.4), Color(1.0, 0.66, 0.36), 1.4, 4.5, 0.0)


## Ланцюги й блоки, що звисають із балок даху на різну глибину, — заповнюють порожнечу вежі по вертикалі.
func _hanging() -> void:
	for h in [[3.0, 9.0, -4.2], [6.0, 14.0, -1.0], [11.0, 7.0, -4.6], [14.5, 11.0, -0.9], [17.5, 16.0, -4.0], [20.5, 6.0, -1.2], [9.0, 4.5, -3.6]]:
		var x: float = h[0]
		var ln: float = h[1]
		var z: float = h[2]
		var y := TOP - 0.5
		var k := 0
		while y > TOP - 0.5 - ln:
			_box(Vector3(0.05, 0.17, 0.11) if k % 2 else Vector3(0.11, 0.17, 0.05), Vector3(x, y, z), _iron)
			y -= 0.15
			k += 1
		if int(ln) % 2 == 0:   # блок-поліспаст
			_box(Vector3(0.3, 0.5, 0.2), Vector3(x, y - 0.2, z), _wood)
			_cyl_m(0.14, 0.22, Vector3(x, y - 0.1, z), _iron, Vector3(PI * 0.5, 0, 0))
		else:   # гак
			_box(Vector3(0.06, 0.35, 0.06), Vector3(x, y - 0.15, z), _iron)
			var hk := _box(Vector3(0.22, 0.06, 0.06), Vector3(x + 0.08, y - 0.33, z), _iron)
			hk.rotation.z = 0.4


## Задня стіна: кіптява над піччю, залізні анкери, сліпі арки внизу, стійка з інструментом, дерев'яні шаблони дзвонів.
func _wall_detail() -> void:
	var soot := _mat("fd_soot", Color("070606"), 1.0)
	for k in 7:   # кіптява над піччю — смуги догори
		var w := _rng.randf_range(0.6, 1.6)
		var hh := _rng.randf_range(5.0, 14.0)
		_box(Vector3(w, hh, 0.02), Vector3(KILN.x + _rng.randf_range(-2.0, 2.4), 6.0 + hh * 0.5, BACK + 0.02), soot)
	for y in [8.0, 16.0, 24.0]:   # S-анкери стяжок
		var x := 2.0
		while x < TW:
			var an := _box(Vector3(0.08, 0.7, 0.06), Vector3(x, y, BACK + 0.04), _iron)
			an.rotation.z = 0.5
			_box(Vector3(0.14, 0.14, 0.08), Vector3(x, y, BACK + 0.06), _iron)
			x += 5.0
	for ax in [14.0, 17.5]:   # сліпі арки внизу
		_box(Vector3(2.4, 3.2, 0.08), Vector3(ax, 1.6, BACK + 0.04), _mat("fd_recess", Color("0e0a08"), 1.0))
		for k in 9:
			var a := PI * k / 8.0
			var b := _box(Vector3(0.3, 0.22, 0.25), Vector3(ax - cos(a) * 1.25, 3.2 + sin(a) * 0.55, BACK + 0.1), _brick)
			b.rotation.z = a - PI * 0.5
		for sd in [-1.0, 1.0]:
			_box(Vector3(0.3, 3.2, 0.25), Vector3(ax + sd * 1.32, 1.6, BACK + 0.1), _brick)
	# стійка з кліщами й ломами біля ями
	_box(Vector3(2.4, 0.12, 0.2), Vector3(11.8, 2.4, BACK + 0.15), _wood)
	for k in 6:
		var t := _box(Vector3(0.05, 1.3 + (k % 2) * 0.4, 0.05), Vector3(10.9 + k * 0.36, 1.7 - (k % 2) * 0.2, BACK + 0.3), _iron)
		t.rotation.z = _rng.randf_range(-0.08, 0.08)
	# дерев'яні шаблони профілю дзвона, приставлені до стіни
	for k in 2:
		var tp := _lathe([Vector2(1.4 - k * 0.3, 0.0), Vector2(1.2 - k * 0.3, 1.0), Vector2(0.8 - k * 0.2, 2.0), Vector2(0.0, 2.2 - k * 0.3)], Vector3(21.0 - k * 1.4, 0.0, BACK + 0.5), _wood, 6)
		tp.scale = Vector3(1.0, 1.0, 0.06)
		tp.rotation.x = -0.12


## Залізний димохід: від склепіння печі вбік і вгору вздовж стіни.
func _flue() -> void:
	_cyl_m(0.32, 2.6, KILN + Vector3(-1.4, 7.6, 0.0), _iron, Vector3(0, 0, 0.9))
	_cyl_m(0.32, 12.0, Vector3(KILN.x - 2.6, 14.4, KILN.z), _iron)
	for y in [10.0, 14.0, 18.0]:   # хомути до стіни
		_box(Vector3(0.8, 0.12, 0.8), Vector3(KILN.x - 2.6, y, KILN.z), _iron)
		_box(Vector3(0.08, 0.08, 2.2), Vector3(KILN.x - 2.6, y, KILN.z - 1.2), _iron)


## Формувальний пісок: купи біля ями, опоки (дерев'яні рамки з піском) уздовж підлоги.
func _sand() -> void:
	var sand := _cat("dirt", 1.2, Color(0.55, 0.42, 0.3), "fd_sand")
	for p in [Vector3(15.2, 0.0, -2.8), Vector3(10.4, 0.0, -4.4)]:
		var hp := _sphere_m(1.0, p, sand, 12)
		hp.scale = Vector3(1.2, 0.45, 0.9)
		var sh := _box(Vector3(0.05, 1.3, 0.05), p + Vector3(0.7, 0.55, 0.3), _wood)   # лопата
		sh.rotation.z = 0.35
	for k in 4:
		var c := Vector3(5.6 + k * 1.15, 0.0, -0.1 + (k % 2) * 0.3)
		for sd in [-1.0, 1.0]:
			_box(Vector3(1.0, 0.3, 0.07), c + Vector3(0, 0.15, sd * 0.4), _wood)
			_box(Vector3(0.07, 0.3, 0.8), c + Vector3(sd * 0.5, 0.15, 0), _wood)
		_box(Vector3(0.94, 0.24, 0.74), c + Vector3(0, 0.12, 0), sand)
