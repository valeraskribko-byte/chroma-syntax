extends PrisonBlock
class_name SewerDrain
## Модель 3 · спуск у каналізацію і злив (ярус 1, та сама давня кладка, що й у в'язниці).
## Зліва — верхній майданчик із люком і залізною драбиною, кам'яні сходи вниз до краю каналу; посередині —
## канал із каламутною водою; у задній стіні — дві арки стоків із ґратами, над ними іржаві труби ллють відходи;
## у склепінні — ґрати на вулицю, звідти м'яке холодне світло; праворуч — уступ і драбина з води.
## Вісь X — уздовж, задня стіна z < 0. open_front = true — вид гри збоку.

const SL := 22.0          # довжина
const SW := 6.0           # глибина приміщення (z)
const TOP := 4.0          # верхній майданчик (рівень підлоги в'язниці)
const WATER_Y := 0.35
const CH := Vector2(-3.5, 7.0)    # канал: x від — до
@export var sections := 3          # додаткові відсіки праворуч + колектор у кінці
const SEC := 16.0


func _build() -> void:
	var zb := -SW * 0.5
	var zf := SW * 0.5
	var wall_top := 6.2
	# задня стіна з двома арками стоків
	var arches := [[-0.5, 1.15, 1.1], [4.2, 1.15, 1.1]]   # [x, напівширина, висота п'ят]
	_wall(-SL * 0.5, SL * 0.5, -0.6, wall_top, zb, 1.0, arches)
	if not open_front:
		_wall(-SL * 0.5, SL * 0.5, -0.6, wall_top, zf, -1.0)
	_box(Vector3(0.5, wall_top + 0.6, SW), Vector3(-SL * 0.5, (wall_top - 0.6) * 0.5, 0), _stone())   # ліва торцева стіна
	# склепіння з кілець каменю, з двома прорізами-ґратами на вулицю
	var grates := [1.8, 5.8]
	var x := -SL * 0.5 + 0.18
	while x < SL * 0.5:
		var hole := false
		for gx in grates:
			if absf(x - gx) < 0.75:
				hole = true
		if not hole:
			_vault_ring_w(x, SW * 0.5, wall_top, 0.36)
		x += 0.36
	for gx in grates:
		_street_grate(gx, wall_top + SW * 0.5 - 0.05)
	# --- ліва частина: верхній майданчик із люком, драбина, кам'яні сходи
	_slab(-SL * 0.5, -7.2, TOP, zb, zf)                       # верхній майданчик
	_slab(-7.2 + 1.0, -5.6, TOP, zb, zf)                      # за люком
	_hatch(-6.7, TOP)
	_ladder(-6.7, TOP + 0.4, 1.9, zb + 0.35)
	_slab(-7.4, -5.4, 1.9, zb, zf)                            # проміжний майданчик під люком
	var sy := 1.9
	var sx := -5.4
	while sy > WATER_Y + 0.2:                                  # сходи до каналу
		sy -= 0.28
		_box(Vector3(0.36, sy + 0.6, SW - 0.2), Vector3(sx + 0.18, (sy - 0.6) * 0.5, 0), _stone())
		sx += 0.36
	_box(Vector3(sx - CH.x + 0.4, 0.5, SW - 0.2), Vector3((sx + CH.x) * 0.5, WATER_Y - 0.2, 0), _stone())
	# --- канал: дно, вода, берегові камені
	_box(Vector3(CH.y - CH.x, 0.3, SW), Vector3((CH.x + CH.y) * 0.5, -0.45, 0), _stone())
	var water := ShaderMaterial.new()   # темне дзеркало, як у цистерні (прозорий StandardMaterial у грі зникав)
	water.shader = preload("res://shaders/water.gdshader")
	water.render_priority = 1   # після outline3d — інакше він затирає воду
	water.set_shader_parameter("deep_color", Color(0.016, 0.02, 0.012))
	water.set_shader_parameter("shallow_tint", Color(0.09, 0.1, 0.06))   # каламутна, оливкова
	water.set_shader_parameter("absorption", 7.0)
	var wp := _box(Vector3(CH.y - CH.x, 0.04, SW * 0.5 + 8.0), Vector3((CH.x + CH.y) * 0.5, WATER_Y, (8.0 - SW * 0.5) * 0.5), water)   # до z = +8 — край за кадром
	wp.name = "Water"
	# --- арки стоків: кільце тесаних каменів + ґрати, за ними темний тунель
	for a in arches:
		_culvert(a[0], a[1], a[2], zb)
	# --- труби з відходами над арками
	_pipe_pour(0.9, 3.6, zb)
	_pipe_pour(5.4, 3.3, zb)
	# --- права частина: уступ і драбина з води
	_slab(CH.y, SL * 0.5, 2.0, zb, zf)
	_ladder(CH.y - 0.25, 2.4, WATER_Y - 0.1, zb + 0.35)
	# ліва стіна над майданчиком: труба, відходи стікають по стіні на майданчик
	_pipe_wall_run(-9.6, TOP + 1.9, zb)
	for i in sections:
		_section(SL * 0.5 + i * SEC, SL * 0.5 + (i + 1) * SEC, i, zb, zf, wall_top)
	var x_end := SL * 0.5 + sections * SEC
	_box(Vector3(0.5, wall_top + 0.6, SW), Vector3(x_end, (wall_top - 0.6) * 0.5, 0), _stone())
	_collector(x_end, zb, zf)
	# смолоскипи й кабель — техніка, як на всіх ярусах
	_torch(Vector3(-8.5, TOP + 1.5, zb + 0.22), 1.0)
	_torch(Vector3(8.7, 3.6, zb + 0.22), 1.0)
	_torch(Vector3(-4.6, 2.6, zb + 0.22), 1.0)
	var cable := _mat("cable", Color("0e0e10"), 0.6)
	var total := SL + sections * SEC
	for j in 2:
		_box(Vector3(total, 0.05, 0.05), Vector3(-SL * 0.5 + total * 0.5, wall_top - 0.3 + j * 0.08, zb + 0.4 - j * 0.06), cable)
	# слиз і мох біля води
	for k in 14:
		var mx := _rng.randf_range(CH.x, CH.y)
		_box(Vector3(_rng.randf_range(0.4, 1.2), _rng.randf_range(0.15, 0.5), 0.05), Vector3(mx, WATER_Y + 0.2, zb + 0.13), _mat("slime", Color("3e4a22"), 0.5))


func _vault_ring_w(x: float, r: float, yc: float, thick: float) -> void:
	var n := 17
	for k in n:
		var a := PI * (k + 0.5) / n
		if open_front and cos(a) * r > 0.3:
			continue
		var seg_len := PI * r / n
		var b := _box(Vector3(thick, 0.34, seg_len - 0.03), Vector3(x, yc + sin(a) * r, cos(a) * r), _stone())
		b.rotation.x = -(a - PI * 0.5)


func _slab(x0: float, x1: float, y: float, zb: float, zf: float) -> void:
	# кам'яна платформа: верх із плит + масив під нею
	_box(Vector3(x1 - x0, y + 0.6, zf - zb), Vector3((x0 + x1) * 0.5, (y - 0.6) * 0.5, 0), _stone())
	var x := x0
	while x < x1 - 0.05:
		var w := minf(_rng.randf_range(0.6, 1.0), x1 - x)
		var z := zb
		while z < zf - 0.05:
			var d := minf(_rng.randf_range(0.6, 1.0), zf - z)
			_box(Vector3(w - 0.04, 0.1, d - 0.04), Vector3(x + w * 0.5, y + 0.03, z + d * 0.5), _stone())
			z += d
		x += w
	_box(Vector3(x1 - x0, 0.14, 0.3), Vector3((x0 + x1) * 0.5, y - 0.02, zf - 0.15 if not open_front else zf - 0.15), _tex("edge", "concrete", 1.0, Color(0.5, 0.46, 0.4), 0.9))


func _hatch(x: float, y: float) -> void:
	var iron := _mat("iron", Color("23201c"), 0.5, 0.75)
	_box(Vector3(1.0, 0.06, 1.0), Vector3(x, y + 0.08, 0.0), _mat("hole", Color("070605"), 1.0))
	var lid := _box(Vector3(1.0, 0.06, 1.0), Vector3(x - 0.55, y + 0.5, 0.0), iron)   # відкинута кришка
	lid.rotation.z = deg_to_rad(70)
	for k in 4:
		_box(Vector3(0.04, 0.07, 0.96), Vector3(x - 0.36 + k * 0.24, y + 0.1, 0), iron)


func _ladder(x: float, y_top: float, y_bot: float, z: float) -> void:
	var iron := _mat("ladder", Color("3a3430"), 0.45, 0.8)
	var h := y_top - y_bot
	for sx in [-0.24, 0.24]:
		_box(Vector3(0.05, h, 0.05), Vector3(x + sx, (y_top + y_bot) * 0.5, z), iron)
	var y := y_bot + 0.2
	while y < y_top:
		_box(Vector3(0.5, 0.035, 0.035), Vector3(x, y, z), iron)
		y += 0.3
	for k in 2:   # кріплення до стіни
		_box(Vector3(0.04, 0.04, 0.3), Vector3(x + (k * 2 - 1) * 0.24, y_top - 0.3, z - 0.15), iron)


func _culvert(cx: float, hw: float, spring: float, zb: float) -> void:
	var dress := _tex("dressed", "concrete", 1.0, Color(0.52, 0.48, 0.42), 0.9)
	var iron := _mat("gate_iron", Color("4a4440"), 0.4, 0.85)
	var n := 13
	var rr := hw + 0.21
	for k in n:
		var a := PI * (k + 0.5) / n
		var b := _box(Vector3(0.42, PI * rr / n + 0.01, 0.5), Vector3(cx - cos(a) * rr, spring + sin(a) * rr, zb + 0.06), dress)
		b.rotation.z = -a
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.42, spring + 0.6, 0.5), Vector3(cx + sx * (hw + 0.21), (spring - 0.6) * 0.5, zb + 0.06), dress)
	# темний тунель за аркою
	_box(Vector3(hw * 2.0, spring + hw, 0.1), Vector3(cx, (spring + hw - 0.6) * 0.5, zb - 1.6), _mat("tunnel", Color("050404"), 1.0))
	_box(Vector3(hw * 2.0, 0.1, 1.6), Vector3(cx, -0.3, zb - 0.8), _stone())
	var tl := OmniLight3D.new()   # тьмяний зеленкуватий відблиск у глибині тунелю — ґрати силуетом
	tl.light_color = Color(0.5, 0.62, 0.4)
	tl.light_energy = 1.4
	tl.omni_range = 3.0
	tl.position = Vector3(cx, spring, zb - 1.2)
	add_child(tl)
	# ґрати стоку
	var gx := -hw + 0.1
	while gx < hw:
		var top := spring + sqrt(maxf(0.0, hw * hw - gx * gx)) - 0.03
		_box(Vector3(0.05, top + 0.6, 0.05), Vector3(cx + gx, (top - 0.6) * 0.5, zb + 0.02), iron)
		gx += 0.17
	for yy in [0.55, 1.3]:
		_box(Vector3(hw * 2.0, 0.05, 0.05), Vector3(cx, yy, zb + 0.04), iron)


func _pipe_pour(x: float, y: float, zb: float) -> void:
	var rust := _tex("rust", "rust", 0.8, Color(0.75, 0.55, 0.42), 0.6)
	var pipe := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32; cm.bottom_radius = 0.32; cm.height = 1.2; cm.radial_segments = 18
	pipe.mesh = cm
	pipe.material_override = rust
	pipe.rotation.x = deg_to_rad(90)
	pipe.position = Vector3(x, y, zb + 0.5)
	add_child(pipe)
	var lip := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.28; tm.outer_radius = 0.4
	lip.mesh = tm
	lip.material_override = rust
	lip.rotation.x = deg_to_rad(90)
	lip.position = Vector3(x, y, zb + 1.1)
	add_child(lip)
	# потік відходів: напівпрозорий, трохи світиться від світла згори
	var flow := StandardMaterial3D.new()
	flow.albedo_color = Color(0.42, 0.42, 0.26, 0.75)
	flow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flow.roughness = 0.1
	flow.emission_enabled = true
	flow.emission = Color(0.2, 0.22, 0.12)
	flow.emission_energy_multiplier = 0.4
	var fall := y - 0.25 - WATER_Y
	flow.albedo_color = Color(0.5, 0.48, 0.3, 0.42)
	for k in 4:   # кілька тонких струменів, що розходяться донизу
		var ox := (k - 1.5) * 0.07
		var st := _box(Vector3(0.07 + 0.03 * (k % 2), fall, 0.06), Vector3(x + ox + ox * 0.6, WATER_Y + fall * 0.5, zb + 1.32 + k * 0.03), flow)
		st.rotation.z = ox * 0.25
	var arc := _box(Vector3(0.3, 0.1, 0.4), Vector3(x, y - 0.22, zb + 1.2), flow)
	arc.rotation.x = deg_to_rad(40)
	# піна й бризки в місці падіння
	for k in 5:
		var foam := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = _rng.randf_range(0.18, 0.32)
		sm.height = sm.radius * 0.7
		foam.mesh = sm
		foam.material_override = _mat("foam", Color("8a8a64"), 0.5)
		foam.position = Vector3(x + _rng.randf_range(-0.4, 0.4), WATER_Y + 0.03, zb + 1.45 + _rng.randf_range(-0.3, 0.4))
		add_child(foam)


func _street_grate(x: float, y: float) -> void:
	var iron := _mat("iron", Color("23201c"), 0.5, 0.75)
	_box(Vector3(1.4, 0.4, 1.4), Vector3(x, y + 0.2, 0.0), _mat("shaft", Color("0b0c10"), 1.0))
	for k in 6:
		_box(Vector3(0.05, 0.08, 1.4), Vector3(x - 0.6 + k * 0.24, y + 0.02, 0), iron)
	_box(Vector3(1.3, 0.02, 1.3), Vector3(x, y + 0.42, 0), _mat("sky", Color("8a94aa"), 0.4, 0.0, Color("8a96b4"), 1.8))
	var ol := OmniLight3D.new()   # м'яке холодне світло з вулиці
	ol.light_color = Color(0.68, 0.76, 0.95)
	ol.light_energy = 6.0
	ol.omni_range = 11.0
	ol.light_volumetric_fog_energy = 2.5
	ol.shadow_enabled = true
	ol.position = Vector3(x, y - 0.6, 0)
	add_child(ol)


## Патьоки відходів по стіні з труби: темні мокрі смуги + тонкий струмінь по каменю, калюжа внизу.
func _pipe_wall_run(x: float, y: float, zb: float) -> void:
	var rust := _tex("rust", "rust", 0.8, Color(0.75, 0.55, 0.42), 0.6)
	var iron := _mat("iron", Color("23201c"), 0.5, 0.75)
	var pipe := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.26; cm.bottom_radius = 0.26; cm.height = 0.6; cm.radial_segments = 18
	pipe.mesh = cm
	pipe.material_override = rust
	pipe.rotation.x = deg_to_rad(90)
	pipe.position = Vector3(x, y, zb + 0.3)
	add_child(pipe)
	for zc in [zb + 0.08, zb + 0.58]:   # фланці
		var fl := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.22; tm.outer_radius = 0.36
		fl.mesh = tm
		fl.material_override = iron
		fl.rotation.x = deg_to_rad(90)
		fl.position = Vector3(x, y, zc)
		add_child(fl)
	var hole := MeshInstance3D.new()   # темне нутро труби
	var hm := CylinderMesh.new()
	hm.top_radius = 0.2; hm.bottom_radius = 0.2; hm.height = 0.02
	hole.mesh = hm
	hole.material_override = _mat("tunnel", Color("050404"), 1.0)
	hole.rotation.x = deg_to_rad(90)
	hole.position = Vector3(x, y, zb + 0.61)
	add_child(hole)
	var flow := _flow_mat()
	var wet := _wet_mat()
	# з гирла звисає язик відходів і лягає на стіну
	var lip := _box(Vector3(0.18, 0.5, 0.03), Vector3(x, y - 0.38, zb + 0.42), flow)
	lip.rotation.x = deg_to_rad(-38)
	# мокра пляма — розширюється донизу (перед лицем цегли: воно на zb+~0.2)
	var run := y - 0.6 - TOP
	for k in 14:   # дрібні сходинки — край плями майже плавний
		var h := run / 14.0
		_box(Vector3(0.4 + k * 0.08, h + 0.01, 0.02), Vector3(x + _rng.randf_range(-0.02, 0.02), y - 0.6 - h * (k + 0.5), zb + 0.23), wet)
	# патьоки звиваються по камені: кожен — ланцюжок коротких зміщених відрізків
	for k in 4:
		var ox := (k - 1.5) * 0.14
		var w := 0.035 + 0.025 * (k % 2)
		var len := run * _rng.randf_range(0.8, 1.0)
		var segs := 8
		var cx := x + ox
		for j in segs:
			cx += _rng.randf_range(-0.03, 0.03)
			var sy := y - 0.6 - len * (j + 0.5) / segs
			_box(Vector3(w * (1.0 + j * 0.06), len / segs + 0.02, 0.03), Vector3(cx, sy, zb + 0.26), flow)
	_puddle(x, TOP + 0.09, zb + 0.75, 1.0)

func _wet_mat() -> StandardMaterial3D:
	if _mats.has("wet_stain"):
		return _mats["wet_stain"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.07, 0.03, 0.7)
	m.roughness = 0.05
	m.metallic = 0.5
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["wet_stain"] = m
	return m


func _flow_mat() -> StandardMaterial3D:
	if _mats.has("flow"):
		return _mats["flow"]
	var flow := StandardMaterial3D.new()
	flow.albedo_color = Color(0.36, 0.34, 0.18, 0.5)
	flow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flow.roughness = 0.04
	flow.metallic = 0.4
	flow.emission_enabled = true
	flow.emission = Color(0.12, 0.14, 0.06)
	flow.emission_energy_multiplier = 0.4
	_mats["flow"] = flow
	return flow


func _water_mat() -> StandardMaterial3D:
	if _mats.has("water_sec"):
		return _mats["water_sec"]
	var w := StandardMaterial3D.new()
	w.albedo_color = Color(0.26, 0.27, 0.17, 0.88)
	w.roughness = 0.06
	w.metallic = 0.35
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.emission_enabled = true
	w.emission = Color(0.06, 0.07, 0.04)
	_mats["water_sec"] = w
	return w


func _puddle(x: float, y: float, z: float, r: float) -> void:
	var pd := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.02
	pd.mesh = cm
	pd.material_override = _mat("puddle", Color(0.18, 0.17, 0.1), 0.05, 0.4)
	pd.scale = Vector3(1.0, 1.0, 0.6)
	pd.position = Vector3(x, y, z)
	add_child(pd)


## Відсік: прохід уздовж задньої стіни (з розломом і дерев'яним містком), поруч — канал;
## труби ллють відходи просто на прохід і в канал; плаваюче сміття; ґрати зі світлом; смолоскипи.
func _section(x0: float, x1: float, i: int, zb: float, zf: float, wall_top: float) -> void:
	_wall(x0, x1, -0.6, wall_top, zb, 1.0)
	if not open_front:
		_wall(x0, x1, -0.6, wall_top, zf, -1.0)
	var x := x0 + 0.18
	var grate_x := [x0 + 5.0, x0 + 12.0]
	while x < x1:
		var hole := false
		for gx in grate_x:
			if absf(x - gx) < 0.75:
				hole = true
		if not hole:
			_vault_ring_w(x, SW * 0.5, wall_top, 0.36)
		x += 0.36
	for gx in grate_x:
		_street_grate(gx, wall_top + SW * 0.5 - 0.05)
	_box(Vector3(x1 - x0, 0.3, SW), Vector3((x0 + x1) * 0.5, -0.45, 0), _stone())
	var wp := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, SW - 0.2)
	wp.mesh = pm
	wp.material_override = _water_mat()
	wp.position = Vector3((x0 + x1) * 0.5, WATER_Y, 0)
	add_child(wp)
	var walk_d := 1.7
	var gap := x0 + _rng.randf_range(6.0, 9.0)
	_ledge(x0, gap - 0.9, zb, walk_d)
	_ledge(gap + 0.9, x1, zb, walk_d)
	var wood := _tex("plank", "wood", 0.8, Color(0.5, 0.38, 0.26), 0.9)
	for k in 5:   # хиткий місток із дощок
		var pl := _box(Vector3(2.0, 0.07, 0.28), Vector3(gap, 1.98 - (0.06 if k % 2 else 0.0), zb + 0.3 + k * 0.3), wood)
		pl.rotation.y = _rng.randf_range(-0.05, 0.05)
	for k in 2:   # труби над проходом
		var px := x0 + 3.5 + k * 7.0 + _rng.randf_range(-1.0, 1.0)
		_pipe_pour_on(px, 4.3, zb, 2.06, zb + 0.9)
	_pipe_pour(x0 + 10.5, 3.2, zb + walk_d)
	for k in 4:   # сміття на воді
		var bx := _rng.randf_range(x0 + 1.0, x1 - 1.0)
		var bz := _rng.randf_range(zb + walk_d + 0.5, zf - 0.6)
		if _rng.randf() < 0.5:
			var cr := _box(Vector3(0.5, 0.3, 0.5), Vector3(bx, WATER_Y + 0.05, bz), _tex("crate", "wood", 0.6, Color(0.45, 0.34, 0.22), 0.9))
			cr.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
		else:
			var br := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.28; cm.bottom_radius = 0.28; cm.height = 0.8
			br.mesh = cm
			br.material_override = _tex("rust", "rust", 0.8, Color(0.75, 0.55, 0.42), 0.6)
			br.rotation = Vector3(deg_to_rad(90), _rng.randf() * TAU, 0)
			br.position = Vector3(bx, WATER_Y + 0.1, bz)
			add_child(br)
	_torch(Vector3(x0 + 2.0, 3.6, zb + 0.22), 1.0)
	_torch(Vector3(x0 + 10.0, 3.6, zb + 0.22), 1.0)
	for k in 2:
		_box(Vector3(0.05, 2.5, 0.05), Vector3(x0 + 13.5 + k * 0.4, wall_top + 1.2, zb + 2.2), _mat("iron", Color("23201c"), 0.5, 0.75))


func _ledge(x0: float, x1: float, zb: float, d: float) -> void:
	if x1 - x0 < 0.2:
		return
	_box(Vector3(x1 - x0, 2.6, d), Vector3((x0 + x1) * 0.5, 0.7, zb + d * 0.5), _stone())
	var x := x0
	while x < x1 - 0.05:
		var w := minf(_rng.randf_range(0.6, 1.0), x1 - x)
		_box(Vector3(w - 0.04, 0.1, d - 0.04), Vector3(x + w * 0.5, 2.03, zb + d * 0.5), _stone())
		x += w
	_box(Vector3(x1 - x0, 0.16, 0.22), Vector3((x0 + x1) * 0.5, 1.98, zb + d - 0.06), _tex("edge", "concrete", 1.0, Color(0.5, 0.46, 0.4), 0.9))


## Труба над проходом: струмінь падає на плити проходу (калюжа), патьоки на стіні.
func _pipe_pour_on(x: float, y: float, zb: float, land_y: float, land_z: float) -> void:
	var rust := _tex("rust", "rust", 0.8, Color(0.75, 0.55, 0.42), 0.6)
	var pipe := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24; cm.bottom_radius = 0.24; cm.height = 0.9; cm.radial_segments = 16
	pipe.mesh = cm
	pipe.material_override = rust
	pipe.rotation.x = deg_to_rad(90)
	pipe.position = Vector3(x, y, zb + 0.4)
	add_child(pipe)
	var flow := _flow_mat()
	var fall := y - land_y
	for k in 3:
		_box(Vector3(0.06 + 0.02 * k, fall, 0.05), Vector3(x + (k - 1) * 0.06, land_y + fall * 0.5, land_z + k * 0.02), flow)
	_puddle(x, land_y + 0.02, land_z + 0.1, 0.7)
	_box(Vector3(0.5, y - 2.0, 0.02), Vector3(x, 2.0 + (y - 2.0) * 0.5, zb + 0.17), _wet_mat())


## Великий колектор у кінці: кругле гирло тунелю в торцевій стіні, водоспад відходів у канал.
func _collector(x: float, zb: float, zf: float) -> void:
	var dress := _tex("dressed", "concrete", 1.0, Color(0.52, 0.48, 0.42), 0.9)
	var r := 1.9
	var cy := 2.6
	var n := 20
	for k in n:
		var a := TAU * k / n
		var b := _box(Vector3(0.5, 0.6, TAU * (r + 0.25) / n + 0.02), Vector3(x - 0.25, cy + sin(a) * (r + 0.25), cos(a) * (r + 0.25) - 0.3), dress)
		b.rotation.x = -a
	var mouth := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.3
	mouth.mesh = cm
	mouth.material_override = _mat("tunnel", Color("050404"), 1.0)
	mouth.rotation.z = deg_to_rad(90)
	mouth.position = Vector3(x - 0.2, cy, -0.3)
	add_child(mouth)
	var flow := _flow_mat()
	var fall := cy - r + 0.3 - WATER_Y
	for k in 7:
		var st := _box(Vector3(0.6 - (k % 2) * 0.2, 0.06, 2.6 - k * 0.15), Vector3(x - 0.55 - k * 0.12, cy - r + 0.3 - k * fall / 7.0, -0.3), flow)
		st.rotation.z = deg_to_rad(-70)
	for k in 10:
		var foam := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = _rng.randf_range(0.25, 0.45)
		sm.height = sm.radius * 0.6
		foam.mesh = sm
		foam.material_override = _mat("foam", Color("8a8a64"), 0.5)
		foam.position = Vector3(x - 1.6 - _rng.randf_range(0, 1.5), WATER_Y + 0.04, _rng.randf_range(-1.4, 0.9))
		add_child(foam)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.5, 0.62, 0.38)
	gl.light_energy = 3.0
	gl.omni_range = 6.0
	gl.position = Vector3(x - 1.0, cy, -0.3)
	add_child(gl)
