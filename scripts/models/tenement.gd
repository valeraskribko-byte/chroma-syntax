extends Node3D
class_name Tenement
## Модель 1 · цегляний багатоквартирний будинок у дусі ретро-американи 80-х (REPLACED):
## фасад із цегли, вікна з кам'яними підвіконнями й перемичками (частина світиться), вітрина з тентом і
## неоновою вивіскою на першому поверсі, пожежна драбина з майданчиками й маршами, карниз, на даху —
## водонапірна башта, димар, кондиціонери. Одиниці — метри; фасад дивиться на +Z, низ — y = 0.
##   var t := Tenement.new(); t.floors = 5; t.width = 11.0; t.seed_i = 3; add_child(t)

@export var floors := 5
@export var width := 11.0
@export var depth := 9.0
@export var seed_i := 1
@export var sign_text := "LIQUOR"
@export var sign_color := Color("ff3a8a")

const FLOOR_H := 3.2
const GROUND_H := 4.0
var _rng := RandomNumberGenerator.new()
var _mats := {}


func _ready() -> void:
	_rng.seed = seed_i
	_build()


# ---------------------------------------------------------------- матеріали
func _tex_mat(key: String, tex: String, scale_m: float, tint: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	var path := "res://art/tex/%s.png" % tex
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / scale_m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, seg := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


# ---------------------------------------------------------------- будова
func _build() -> void:
	var bricks := [Color(0.86, 0.48, 0.34), Color(0.72, 0.42, 0.32), Color(0.9, 0.68, 0.5), Color(0.6, 0.48, 0.44)]
	var brick := _tex_mat("brick%d" % seed_i, "brick", 1.6, bricks[seed_i % bricks.size()], 0.92)
	var stone := _tex_mat("stone", "concrete", 2.0, Color(0.78, 0.74, 0.66), 0.85)
	var dark_stone := _tex_mat("stone_d", "concrete", 2.0, Color(0.4, 0.38, 0.36), 0.9)
	var iron := _mat("iron", Color("3a3c42"), 0.45, 0.85)
	var h := GROUND_H + floors * FLOOR_H
	var zf := depth * 0.5                    # площина фасаду

	# тіло будинку
	_box(Vector3(width, h, depth), Vector3(0, h * 0.5, 0), brick)
	# цоколь і міжповерхові пояси
	_box(Vector3(width + 0.1, 0.5, 0.2), Vector3(0, 0.25, zf + 0.05), dark_stone)
	_box(Vector3(width + 0.2, 0.35, 0.3), Vector3(0, GROUND_H, zf + 0.1), stone)
	# кутові пілястри (рустовані блоки)
	for sx in [-1.0, 1.0]:
		var y := GROUND_H
		var k := 0
		while y < h - 0.2:
			var bw := 0.55 if k % 2 == 0 else 0.4
			_box(Vector3(bw, 0.36, 0.12), Vector3(sx * (width * 0.5 - bw * 0.5), y + 0.2, zf + 0.06), stone)
			y += 0.42
			k += 1

	# --- вікна поверхів
	var cols := maxi(3, int(width / 2.6))
	var step := width / cols
	for f in floors:
		var by := GROUND_H + f * FLOOR_H
		for c in cols:
			var x := -width * 0.5 + step * (c + 0.5)
			_window(Vector3(x, by + 0.95, zf), f, c)
	# --- перший поверх: вітрина, двері, тент, неон
	_shopfront(zf)
	# --- карниз і парапет
	_box(Vector3(width + 0.6, 0.25, 0.7), Vector3(0, h - 0.1, zf + 0.2), stone)
	_box(Vector3(width + 0.4, 0.45, 0.5), Vector3(0, h + 0.2, zf + 0.12), stone)
	var mx := -width * 0.5 + 0.3
	while mx < width * 0.5:   # модільйони під карнизом
		_box(Vector3(0.18, 0.3, 0.35), Vector3(mx, h - 0.35, zf + 0.18), stone)
		mx += 0.7
	_box(Vector3(width, 0.9, 0.25), Vector3(0, h + 0.85, zf - 0.1), brick)   # парапет
	_box(Vector3(width + 0.2, 0.12, 0.35), Vector3(0, h + 1.33, zf - 0.1), stone)
	# --- пожежна драбина
	_fire_escape(zf, step, cols)
	# --- дах
	_roof(h, zf)
	# --- водостік і кабелі
	var dx := width * 0.5 - 0.35
	_cyl(0.07, 0.07, h, Vector3(dx, h * 0.5, zf + 0.15), iron, 8)
	for k in 3:
		_box(Vector3(0.12, 0.06, 0.2), Vector3(dx, 2.0 + k * 4.5, zf + 0.08), iron)


func _window(c: Vector3, floor_i: int, col: int) -> void:
	var stone: Material = _mats["stone"]
	var frame := _mat("frame", Color("2a2622"), 0.7)
	var ww := 1.25
	var wh := 1.75
	# чверть «у глибину»: темний проріз, рама, скло
	_box(Vector3(ww + 0.12, wh + 0.12, 0.1), c + Vector3(0, 0, 0.01), _mat("reveal", Color("161210"), 0.9))
	var lit := _rng.randf() < 0.42
	var warm: Color = [Color("ffcf8a"), Color("ffb870"), Color("ffe2b0"), Color("9fd0ff")][_rng.randi() % 4]
	var glass := _mat("glass_lit%d" % warm.to_rgba32(), warm, 0.2, 0.0, warm, 1.6) if lit else _mat("glass_dark", Color("0c1018"), 0.08, 0.3)
	_box(Vector3(ww - 0.1, wh - 0.1, 0.04), c + Vector3(0, 0, 0.05), glass)
	if lit and _rng.randf() < 0.6:   # фіранки / жалюзі — силует усередині
		var cur: Material = _mat("curtain%d" % (_rng.randi() % 3), [Color("6a2a2a"), Color("2a4a5a"), Color("5a4a2a")][_rng.randi() % 3], 0.9)
		_box(Vector3(0.38, wh - 0.2, 0.02), c + Vector3(-ww * 0.32, 0, 0.075), cur)
		_box(Vector3(0.38, wh - 0.2, 0.02), c + Vector3(ww * 0.32, 0, 0.075), cur)
	# рама: імпости
	_box(Vector3(0.06, wh - 0.1, 0.06), c + Vector3(0, 0, 0.08), frame)
	_box(Vector3(ww - 0.1, 0.06, 0.06), c + Vector3(0, wh * 0.12, 0.08), frame)
	# кам'яні підвіконня й перемичка з замковим каменем
	_box(Vector3(ww + 0.4, 0.12, 0.28), c + Vector3(0, -wh * 0.5 - 0.08, 0.12), stone)
	_box(Vector3(ww + 0.3, 0.22, 0.14), c + Vector3(0, wh * 0.5 + 0.13, 0.07), stone)
	_box(Vector3(0.22, 0.3, 0.18), c + Vector3(0, wh * 0.5 + 0.16, 0.1), stone)
	# кондиціонер під деякими вікнами
	if _rng.randf() < 0.22:
		var ac := _mat("ac", Color("b8b4a8"), 0.6, 0.3)
		_box(Vector3(0.7, 0.42, 0.5), c + Vector3(0.2, -wh * 0.5 - 0.35, 0.28), ac)
		_box(Vector3(0.6, 0.3, 0.02), c + Vector3(0.2, -wh * 0.5 - 0.35, 0.54), _mat("ac_grill", Color("3a3a3a"), 0.6, 0.4))
	# вазон / білизна — життя
	if floor_i < 3 and _rng.randf() < 0.15:
		_box(Vector3(0.9, 0.18, 0.22), c + Vector3(0, -wh * 0.5 + 0.04, 0.2), _mat("planter", Color("4a3020"), 0.9))
		for k in 4:
			_box(Vector3(0.14, 0.2, 0.14), c + Vector3(-0.3 + k * 0.2, -wh * 0.5 + 0.2, 0.2), _mat("leaf", Color("2e5a2a"), 0.9))


func _shopfront(zf: float) -> void:
	var stone: Material = _mats["stone"]
	var frame := _mat("shop_frame", Color("1e2a26"), 0.5, 0.6)
	var sw := width * 0.55
	var sx := -width * 0.5 + 0.6 + sw * 0.5
	# вітрина: тепле світло всередині, полиці-силуети
	_box(Vector3(sw + 0.3, 2.9, 0.1), Vector3(sx, 1.95, zf + 0.02), _mat("shop_reveal", Color("120e0c"), 0.9))
	_box(Vector3(sw, 2.6, 0.04), Vector3(sx, 1.85, zf + 0.06), _mat("shop_glass", Color("ffd8a0"), 0.2, 0.0, Color("ffc888"), 1.3))
	for k in 3:
		_box(Vector3(sw - 0.3, 0.06, 0.03), Vector3(sx, 1.1 + k * 0.6, zf + 0.085), _mat("shelf", Color("3a2a1c"), 0.8))
		var bx := sx - sw * 0.5 + 0.3
		while bx < sx + sw * 0.5 - 0.3:   # товари на полицях
			var col: Color = [Color("c84a3a"), Color("e8c060"), Color("4a8ab0"), Color("e0e0d0")][_rng.randi() % 4]
			_box(Vector3(0.14, _rng.randf_range(0.18, 0.4), 0.03), Vector3(bx, 1.25 + k * 0.6, zf + 0.09), _mat("good%d" % col.to_rgba32(), col, 0.6))
			bx += _rng.randf_range(0.18, 0.32)
	for k in 4:   # рама вітрини
		_box(Vector3(0.08, 2.6, 0.1), Vector3(sx - sw * 0.5 + sw * k / 3.0, 1.85, zf + 0.09), frame)
	_box(Vector3(sw + 0.2, 0.1, 0.12), Vector3(sx, 3.18, zf + 0.09), frame)
	_box(Vector3(sw + 0.4, 0.55, 0.3), Vector3(sx, 0.3, zf + 0.12), _mats["stone_d"])   # підвіконня-цоколь
	# двері під'їзду з фрамугою і сходинками
	var dxp := width * 0.5 - 1.6
	_box(Vector3(1.3, 2.6, 0.1), Vector3(dxp, 1.55, zf + 0.02), _mat("door_reveal", Color("140f0c"), 0.9))
	_box(Vector3(1.1, 2.2, 0.06), Vector3(dxp, 1.35, zf + 0.06), _mat("door", Color("3a2418"), 0.7))
	_box(Vector3(0.9, 0.5, 0.03), Vector3(dxp, 1.9, zf + 0.1), _mat("door_glass", Color("ffd8a0"), 0.2, 0.0, Color("ffc888"), 0.9))
	_box(Vector3(1.1, 0.35, 0.05), Vector3(dxp, 2.75, zf + 0.06), _mat("transom", Color("ffe0b0"), 0.2, 0.0, Color("ffd090"), 1.2))
	for k in 2:
		_box(Vector3(1.8 - k * 0.3, 0.16, 0.5 - k * 0.15), Vector3(dxp, 0.08 + k * 0.16, zf + 0.3 - k * 0.07), stone)
	var lamp := _box(Vector3(0.2, 0.28, 0.2), Vector3(dxp + 0.9, 2.6, zf + 0.2), _mat("lamp", Color("fff0c0"), 0.3, 0.0, Color("ffd890"), 4.0))
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.8, 0.5)
	ol.light_energy = 1.6
	ol.omni_range = 4.0
	ol.position = lamp.position + Vector3(0, -0.2, 0.4)
	add_child(ol)
	# смугастий тент над вітриною
	var awn := Node3D.new()
	awn.position = Vector3(sx, 3.45, zf + 0.05)
	awn.rotation.x = deg_to_rad(28)
	add_child(awn)
	var stripes := [Color("8a1e28"), Color("e8dcc8")]
	var n := int(sw / 0.4)
	for k in n:
		_box(Vector3(sw / n, 0.05, 1.3), Vector3(-sw * 0.5 + sw / n * (k + 0.5), 0, 0.65), _mat("awn%d" % (k % 2), stripes[k % 2], 0.85), awn)
	_box(Vector3(sw, 0.25, 0.04), Vector3(0, -0.12, 1.3), _mat("awn_valance", Color("8a1e28"), 0.85), awn)
	# неонова вивіска на кронштейні
	var sign := Label3D.new()
	sign.text = sign_text
	sign.font_size = 96
	sign.pixel_size = 0.009
	sign.modulate = Color(sign_color.r * 3.0, sign_color.g * 3.0, sign_color.b * 3.0)
	sign.shaded = false
	sign.outline_size = 0
	sign.position = Vector3(sx, 4.6, zf + 0.25)
	add_child(sign)
	_box(Vector3(sw * 0.75, 0.75, 0.08), Vector3(sx, 4.6, zf + 0.12), _mat("sign_back", Color("141018"), 0.5, 0.4))
	var nl := OmniLight3D.new()
	nl.light_color = sign_color
	nl.light_energy = 2.4
	nl.omni_range = 5.5
	nl.position = Vector3(sx, 4.4, zf + 1.4)
	add_child(nl)


func _fire_escape(zf: float, step: float, cols: int) -> void:
	var iron: Material = _mats["iron"]
	var grate := _mat("grate", Color("44464c"), 0.45, 0.85)
	var col := cols - 2 if cols > 3 else 1
	var fx := -width * 0.5 + step * (col + 0.5) + step * 0.5
	var pw := step * 1.8
	var pd := 1.1
	for f in floors:
		var y := GROUND_H + f * FLOOR_H + 0.15
		var pz := zf + pd * 0.5 + 0.05
		_box(Vector3(pw, 0.06, pd), Vector3(fx, y, pz), grate)                               # майданчик
		_box(Vector3(pw, 0.05, 0.05), Vector3(fx, y + 0.95, zf + pd + 0.03), iron)            # поручень
		_box(Vector3(pw, 0.03, 0.03), Vector3(fx, y + 0.5, zf + pd + 0.03), iron)
		var px := fx - pw * 0.5
		while px <= fx + pw * 0.5 + 0.01:
			_box(Vector3(0.03, 0.95, 0.03), Vector3(px, y + 0.47, zf + pd + 0.03), iron)
			px += 0.3
		for sx in [-1.0, 1.0]:   # бічні поручні
			_box(Vector3(0.04, 0.04, pd), Vector3(fx + sx * pw * 0.5, y + 0.95, pz), iron)
		for sx in [-1.0, 1.0]:   # кронштейни
			var br := _box(Vector3(0.05, 0.05, pd * 1.3), Vector3(fx + sx * pw * 0.42, y - 0.35, zf + pd * 0.45), iron)
			br.rotation.x = deg_to_rad(35)
		if f < floors - 1:   # марш на наступний поверх (зигзаг)
			var dir := 1.0 if f % 2 == 0 else -1.0
			var st := Node3D.new()
			st.position = Vector3(fx, y + FLOOR_H * 0.5, zf + pd * 0.5 + 0.05)
			st.rotation.z = atan2(FLOOR_H, pw * 0.85) * dir
			add_child(st)
			var L := sqrt(FLOOR_H * FLOOR_H + pw * pw * 0.72)
			for sz in [-0.3, 0.3]:
				_box(Vector3(L, 0.08, 0.04), Vector3(0, 0, sz), iron, st)
			var k := -L * 0.5 + 0.15
			while k < L * 0.5:
				_box(Vector3(0.05, 0.03, 0.6), Vector3(k, 0, 0), grate, st)
				k += 0.25
	# висувна драбина до землі
	var ly := GROUND_H + 0.15
	for sx in [-0.22, 0.22]:
		_box(Vector3(0.04, ly - 1.2, 0.04), Vector3(fx + pw * 0.3 + sx, ly - (ly - 1.2) * 0.5, zf + pd), iron)
	var ry := 1.4
	while ry < ly:
		_box(Vector3(0.48, 0.03, 0.03), Vector3(fx + pw * 0.3, ry, zf + pd), iron)
		ry += 0.3


func _roof(h: float, zf: float) -> void:
	var iron: Material = _mats["iron"]
	var wood := _tex_mat("tank_wood", "wood", 1.0, Color(0.55, 0.4, 0.28), 0.9)
	var top := h + 0.02
	_box(Vector3(width - 0.1, 0.04, depth - 0.1), Vector3(0, top, 0), _mat("tar", Color("1c1a1c"), 0.95))
	# дерев'яна водонапірна башта на сталевих ногах
	var tx := -width * 0.25 + _rng.randf_range(-0.5, 0.5)
	var tz := -depth * 0.15
	for lx in [-0.9, 0.9]:
		for lz in [-0.9, 0.9]:
			_box(Vector3(0.12, 2.4, 0.12), Vector3(tx + lx, top + 1.2, tz + lz), iron)
	var cr := _box(Vector3(2.5, 0.06, 0.06), Vector3(tx, top + 1.0, tz + 0.9), iron)
	cr.rotation.z = deg_to_rad(35)
	_box(Vector3(2.4, 0.12, 2.4), Vector3(tx, top + 2.45, tz), iron)
	_cyl(1.25, 1.3, 2.6, Vector3(tx, top + 3.8, tz), wood, 20)
	for k in 3:   # сталеві обручі
		_cyl(1.31, 1.31, 0.06, Vector3(tx, top + 2.8 + k * 0.9, tz), iron, 20)
	_cyl(0.05, 1.4, 1.0, Vector3(tx, top + 5.6, tz), _mat("tank_roof", Color("2a2420"), 0.8), 20)
	# цегляний димар
	_box(Vector3(0.8, 1.8, 0.8), Vector3(width * 0.3, top + 0.9, -depth * 0.3), _mats["brick%d" % seed_i])
	_box(Vector3(0.95, 0.15, 0.95), Vector3(width * 0.3, top + 1.85, -depth * 0.3), _mats["stone"])
	# кондиціонери й вентиляція
	for k in 2:
		_box(Vector3(1.0, 0.8, 0.8), Vector3(width * 0.1 + k * 1.3, top + 0.4, zf - 1.8), _mat("ac", Color("b8b4a8"), 0.6, 0.3))
	_cyl(0.25, 0.25, 0.9, Vector3(width * 0.4, top + 0.45, zf - 3.0), iron, 12)
	# антена
	_box(Vector3(0.04, 2.5, 0.04), Vector3(width * 0.42, top + 1.25, -depth * 0.4), iron)
	var bl := _box(Vector3(0.1, 0.1, 0.1), Vector3(width * 0.42, top + 2.55, -depth * 0.4), _mat("beacon", Color("ff2020"), 0.4, 0.0, Color("ff2020"), 6.0))
	bl.name = "Beacon"
