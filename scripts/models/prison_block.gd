extends Node3D
class_name PrisonBlock
## Модель 2 · підземна в'язниця (ярус 1 — найдавніша архітектура, у дусі Oblivion): коридор із
## нерівних кам'яних блоків, напівкругле склепіння з кам'яних кілець, підлога з плит; камери з арочними
## прорізами (клинчасті камені), ковані ґратчасті двері, нари на ланцюгах, відро, солома; смолоскипи.
## Техніка — як на всіх ярусах: електронні замки на старих ґратах і кабель під склепінням.
## Коридор іде вздовж X, камери — за задньою стіною (z < 0). open_front = true — без передньої стіни (вид гри).

@export var length := 18.0
@export var cells := 3
@export var open_front := false
@export var seed_i := 7

const W := 4.2            # ширина коридору (z)
const WALL_H := 2.8       # стіни до п'ят склепіння
const DOOR_W := 1.3
const DOOR_H := 2.0       # пряма частина прорізу (далі — арка)
const CELL_D := 3.2
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _stones: Array[Material] = []


func _ready() -> void:
	_rng.seed = seed_i
	for k in 6:   # відтінки каменю: сіро-бурі, трохи холодні й теплі
		var base := Color(0.46, 0.42, 0.37).lerp([Color(0.38, 0.36, 0.34), Color(0.52, 0.46, 0.38), Color(0.42, 0.42, 0.4), Color(0.5, 0.44, 0.36), Color(0.34, 0.32, 0.3), Color(0.48, 0.45, 0.42)][k], 0.8)
		_stones.append(_tex("stone%d" % k, "concrete", 1.3, base, 0.97))
	_build()


func _tex(key: String, tex: String, sc: float, tint: Color, rough := 0.9) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	var path := "res://art/tex/%s.png" % tex
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / sc
	_mats[key] = m
	return m


func _mat(key: String, c: Color, rough := 0.8, metal := 0.0, emit := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = e
	_mats[key] = m
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Злиття статики: усі прямі MeshInstance3D з однаковим матеріалом → один меш (вода й вороти — окремо, бо рухаються).
func _merge_static() -> void:
	var groups := {}
	for c in get_children():
		if not (c is MeshInstance3D) or c.name == "Water" or c.mesh == null:
			continue
		var mi: MeshInstance3D = c
		var m: Material = mi.material_override
		if not groups.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[m] = st
		for s in mi.mesh.get_surface_count():
			groups[m].append_from(mi.mesh, s, mi.transform)
		remove_child(mi)
		mi.free()
	for m in groups:
		var out := MeshInstance3D.new()
		out.mesh = groups[m].commit()
		out.material_override = m
		add_child(out)
	for c in get_children():
		if c is OmniLight3D:
			c.shadow_enabled = false


## Матеріал катакомб: art/tex/cat/<name>_albedo/_normal/_rough.png, тайл — meters м.
func _cat(name: String, meters: float, tint := Color(1, 1, 1), key := "") -> StandardMaterial3D:
	var k := key if key != "" else "cat_" + name
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://art/tex/cat/%s_albedo.png" % name)
	m.normal_enabled = true
	m.normal_texture = load("res://art/tex/cat/%s_normal.png" % name)
	m.normal_scale = 1.4
	m.roughness_texture = load("res://art/tex/cat/%s_rough.png" % name)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / meters
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[k] = m
	return m


func _stone() -> Material:
	return _stones[_rng.randi() % _stones.size()]


# ---------------------------------------------------------------- кладка
## Стіна з окремих каменів у площині z = zf (нормаль — по знаку nz). openings: [[x_center, half_w, top_y]].
func _wall(x0: float, x1: float, y0: float, y1: float, zf: float, nz: float, openings := []) -> void:
	_box(Vector3(x1 - x0, y1 - y0, 0.3), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, zf - nz * 0.2), _mat("mortar", Color("1a1714"), 1.0))
	var y := y0
	var row := 0
	while y < y1 - 0.05:
		var rh := minf(_rng.randf_range(0.32, 0.5), y1 - y)
		var x := x0 - (_rng.randf_range(0.0, 0.4) if row % 2 else 0.0)
		while x < x1:
			var bw := minf(_rng.randf_range(0.45, 0.95), x1 - x)
			var cx := x + bw * 0.5
			var cy := y + rh * 0.5
			var hole := false
			for o in openings:   # [x, напівширина, висота п'ят арки]
				var ox: float = o[0]; var hw: float = o[1]; var sp: float = o[2]
				if cy < sp and absf(cx - ox) < hw + 0.42 + bw * 0.5 - 0.02:
					hole = true
				elif cy >= sp and Vector2(cx - ox, (cy - sp) * 1.0).length() < hw + 0.42 + minf(bw, rh) * 0.5:
					hole = true
			if not hole and bw > 0.08 and cx > x0:
				var d := _rng.randf_range(0.22, 0.34)
				var b := _box(Vector3(bw - 0.03, rh - 0.03, d), Vector3(cx, cy, zf + nz * (d * 0.5 - 0.12 + _rng.randf_range(-0.008, 0.012))), _stone())
				b.rotation.z = _rng.randf_range(-0.004, 0.004)
				if _rng.randf() < 0.06 and y < 0.9:   # мох біля підлоги
					_box(Vector3(bw * 0.7, 0.06, 0.04), Vector3(cx, y + 0.03, zf + nz * (d - 0.1)), _mat("moss", Color("3a4a24"), 1.0))
			x += bw
		y += rh
		row += 1


## Кільце склепіння з клинчастих каменів (півколо радіуса r над коридором) у площині x.
func _vault_ring(x: float, r: float, yc: float, thick: float) -> void:
	var n := 13
	for k in n:
		var a := PI * (k + 0.5) / n
		if open_front and cos(a) * r > 0.3:
			continue   # вид гри збоку: передня половина склепіння знята, щоб було видно коридор
		var seg_len := PI * r / n
		var b := _box(Vector3(thick, 0.32, seg_len - 0.03), Vector3(x, yc + sin(a) * r, cos(a) * r), _stone())
		b.rotation.x = -(a - PI * 0.5)


# ---------------------------------------------------------------- будова
func _build() -> void:
	var zb := -W * 0.5          # задня стіна (камери)
	var zf := W * 0.5           # передня стіна
	var r := W * 0.5
	# підлога з плит
	var x := -length * 0.5
	while x < length * 0.5:
		var fw := _rng.randf_range(0.6, 1.1)
		var z := zb
		while z < zf:
			var fd := _rng.randf_range(0.5, 0.9)
			_box(Vector3(fw - 0.04, 0.12, minf(fd, zf - z) - 0.04), Vector3(x + fw * 0.5, -0.06 + _rng.randf_range(-0.01, 0.01), z + minf(fd, zf - z) * 0.5), _stone())
			z += fd
		x += fw
	_box(Vector3(length, 0.1, W), Vector3(0, -0.14, 0), _mat("mortar", Color("1a1714"), 1.0))
	# двері камер на задній стіні
	var openings := []
	var cell_x := []
	for i in cells:
		var cx := -length * 0.5 + length * (i + 0.5) / cells
		cell_x.append(cx)
		openings.append([cx, DOOR_W * 0.5, DOOR_H])
	_wall(-length * 0.5, length * 0.5, 0, WALL_H, zb, 1.0, openings)
	if not open_front:
		_wall(-length * 0.5, length * 0.5, 0, WALL_H, zf, -1.0, [[length * 0.5 - 2.5, 0.35, 1.0]])
	# склепіння: кільця каменів уздовж коридору + підпружні арки з виступом
	x = -length * 0.5 + 0.18
	var k := 0
	while x < length * 0.5:
		_vault_ring(x, r, WALL_H, 0.36)
		if k % 8 == 0:   # підпружна арка — товстіша й виступає
			_vault_ring(x, r - 0.12, WALL_H, 0.5)
			var near_door := false
			for i in cells:
				if absf(x - (-length * 0.5 + length * (i + 0.5) / cells)) < DOOR_W * 0.5 + 0.9:
					near_door = true
			for sz in [zb + 0.18, zf - 0.18]:
				if open_front and sz > 0:
					continue
				if near_door and sz < 0:
					continue
				_box(Vector3(0.5, WALL_H, 0.36), Vector3(x, WALL_H * 0.5, sz), _stone())
		x += 0.36
		k += 1
	for i in cells:
		_cell(cell_x[i], zb, i)
	# смолоскипи між камерами
	for i in range(cells + 1):
		var tx := -length * 0.5 + length * i / cells
		if absf(tx) < length * 0.5 - 0.3:
			_torch(Vector3(tx, 1.9, zb + 0.22), 1.0)
	if not open_front:
		_torch(Vector3(-length * 0.25, 1.9, zf - 0.22), -1.0)
		_torch(Vector3(length * 0.25, 1.9, zf - 0.22), -1.0)
	# кабель під склепінням + розподільчі коробки — техніка, як на верхніх ярусах
	var cable := _mat("cable", Color("0e0e10"), 0.6)
	for j in 2:
		_box(Vector3(length, 0.045, 0.045), Vector3(0, WALL_H + 1.35 + j * 0.07, zb + 0.75 - j * 0.06), cable)
	for cx in cell_x:
		_box(Vector3(0.03, 1.4, 0.03), Vector3(cx + DOOR_W * 0.5 + 0.35, WALL_H + 0.65, zb + 0.4), cable)
	# висока бійниця з місячним світлом у кінці коридору
	if not open_front:
		_box(Vector3(0.7, 0.9, 0.1), Vector3(length * 0.5 - 2.5, 2.1, zf - 0.05), _mat("moon", Color("8a96b4"), 0.4, 0.0, Color("8a9ac0"), 1.6))
		for b in 3:
			_box(Vector3(0.05, 0.95, 0.06), Vector3(length * 0.5 - 2.75 + b * 0.25, 2.1, zf - 0.12), _mat("iron", Color("23201c"), 0.5, 0.75))


func _cell(cx: float, zb: float, i: int) -> void:
	var iron := _mat("iron", Color("23201c"), 0.5, 0.75)
	var hw := DOOR_W * 0.5
	var zc := zb - CELL_D * 0.5
	# кімната камери: стіни, стеля, підлога (темніша)
	_wall(cx - 2.2, cx + 2.2, 0, WALL_H + 0.8, zb - CELL_D, 1.0)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.4, WALL_H + 0.8, CELL_D), Vector3(cx + sx * 2.3, (WALL_H + 0.8) * 0.5, zc), _stone())
	_box(Vector3(4.6, 0.3, CELL_D), Vector3(cx, WALL_H + 0.95, zc), _stone())
	_box(Vector3(4.4, 0.06, CELL_D), Vector3(cx, 0.01, zc), _mat("cell_floor", Color("2c2620"), 1.0))
	# солома
	for s in 14:
		var st := _box(Vector3(_rng.randf_range(0.3, 0.6), 0.02, 0.03), Vector3(cx + _rng.randf_range(-1.6, 1.6), 0.06, zc + _rng.randf_range(-1.2, 1.2)), _mat("straw", Color("8a7038"), 1.0))
		st.rotation.y = _rng.randf() * TAU
	# дерев'яні нари на ланцюгах
	var wood := _tex("plank", "wood", 0.8, Color(0.5, 0.38, 0.26), 0.9)
	_box(Vector3(2.0, 0.08, 0.75), Vector3(cx - 0.6, 0.62, zb - CELL_D + 0.42), wood)
	for sx in [-0.9, 0.9]:
		_box(Vector3(0.025, 0.85, 0.025), Vector3(cx - 0.6 + sx, 1.05, zb - CELL_D + 0.75), iron)
	# дерев'яне відро
	var bucket := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.17; cm.bottom_radius = 0.14; cm.height = 0.32
	bucket.mesh = cm
	bucket.material_override = wood
	bucket.position = Vector3(cx + 1.3, 0.16, zc + 0.6)
	add_child(bucket)
	# ланцюги з кайданами на стіні
	for k in 5:
		_box(Vector3(0.05, 0.09, 0.03), Vector3(cx + 1.0, 1.6 - k * 0.1, zb - CELL_D + 0.18), iron)
	# обрамлення прорізу: косяки з тесаних блоків + клинчасті камені арки
	var dress := _tex("dressed", "concrete", 1.0, Color(0.52, 0.48, 0.42), 0.9)
	var y := 0.0
	var alt := 0
	while y < DOOR_H - 0.01:
		var bh := 0.38
		for sx in [-1.0, 1.0]:
			var bw := 0.42 if alt % 2 == 0 else 0.34
			_box(Vector3(bw, bh - 0.02, 0.44), Vector3(cx + sx * (hw + bw * 0.5), y + bh * 0.5, zb + 0.06), dress)
		y += bh
		alt += 1
	var n := 11
	for k in n:
		var a := PI * (k + 0.5) / n
		var rr := hw + 0.21
		var b := _box(Vector3(0.42, PI * rr / n + 0.01, 0.44), Vector3(cx - cos(a) * rr, DOOR_H + sin(a) * rr, zb + 0.06), dress)
		b.rotation.z = -a   # локальна y — по дотичній до арки, x — по радіусу
	_box(Vector3(0.3, 0.42, 0.46), Vector3(cx, DOOR_H + hw + 0.22, zb + 0.08), dress)   # замковий камінь
	# пазухи арки: кам'яне заповнення навколо обрамлення (без темних щілин після вирізаних каменів)
	var fill := _tex("spandrel", "concrete", 1.3, Color(0.44, 0.4, 0.35), 0.97)
	var ro := hw + 0.42
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.95, WALL_H, 0.3), Vector3(cx + sx * (ro + 0.47), WALL_H * 0.5, zb - 0.08), fill)   # позаду кладки — видно лише в щілинах
	_box(Vector3(ro * 2.0 + 1.9, WALL_H - DOOR_H + 0.02, 0.3), Vector3(cx, (WALL_H + DOOR_H) * 0.5, zb - 0.08), fill)
	# ковані ґратчасті двері за формою арки (на завісах; у камері 0 — прочинені)
	var gate := Node3D.new()
	gate.position = Vector3(cx - hw, 0, zb + 0.02)
	add_child(gate)
	var gx := 0.09
	while gx < DOOR_W - 0.05:
		var dxc := gx - hw
		var top := DOOR_H + sqrt(maxf(0.0, hw * hw - dxc * dxc)) - 0.04
		_box(Vector3(0.05, top, 0.05), Vector3(gx, top * 0.5, 0), _mat("gate_iron", Color("4a4440"), 0.4, 0.85), gate)
		gx += 0.13
	for yy in [0.25, 0.95, 1.65]:
		_box(Vector3(DOOR_W - 0.06, 0.05, 0.05), Vector3(hw, yy, 0.02), iron, gate)
	_box(Vector3(0.06, DOOR_H + hw - 0.05, 0.06), Vector3(0.03, (DOOR_H + hw) * 0.5, 0.02), iron, gate)
	if i == 0:
		gate.rotation.y = deg_to_rad(-70)
	# віконце-бійниця в камері: тьмяне місячне світло — видно ґрати силуетом
	_box(Vector3(0.4, 0.5, 0.06), Vector3(cx + 0.6, 2.3, zb - CELL_D + 0.2), _mat("moon", Color("8a96b4"), 0.4, 0.0, Color("8a9ac0"), 1.6))
	var ml := OmniLight3D.new()
	ml.light_color = Color(0.62, 0.7, 0.9)
	ml.light_energy = 1.2
	ml.omni_range = 4.0
	ml.position = Vector3(cx + 0.5, 2.0, zb - CELL_D + 0.8)
	add_child(ml)
	# електронний замок
	_box(Vector3(0.14, 0.22, 0.08), Vector3(cx + hw + 0.25, 1.15, zb + 0.32), _mat("lock", Color("202428"), 0.4, 0.6))
	var led := Color("30ff70") if i == 0 else Color("ff3020")
	_box(Vector3(0.04, 0.04, 0.02), Vector3(cx + hw + 0.25, 1.2, zb + 0.37), _mat("led%d" % i, led, 0.3, 0.0, led, 6.0))


func _torch(p: Vector3, nz: float) -> void:
	var iron := _mat("iron", Color("23201c"), 0.5, 0.75)
	var wood := _mat("torch_wood", Color("3a2616"), 0.9)
	_box(Vector3(0.08, 0.08, 0.3), p + Vector3(0, -0.2, nz * 0.05), iron)                        # кронштейн
	var stick := _box(Vector3(0.06, 0.45, 0.06), p + Vector3(0, 0.02, nz * 0.18), wood)
	stick.rotation.x = deg_to_rad(-18 * nz)
	_box(Vector3(0.11, 0.1, 0.11), p + Vector3(0, 0.25, nz * 0.25), _mat("torch_head", Color("2a1a10"), 0.9))
	_box(Vector3(0.09, 0.22, 0.09), p + Vector3(0, 0.4, nz * 0.27), _mat("flame", Color("ffc070"), 0.3, 0.0, Color("ff9a40"), 9.0))
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.6, 0.28)
	ol.light_energy = 3.0
	ol.omni_range = 7.5
	ol.omni_attenuation = 1.3
	ol.shadow_enabled = true
	ol.position = p + Vector3(0, 0.45, nz * 0.5)
	add_child(ol)
