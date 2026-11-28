extends Node3D
class_name Env3D
## 2.5D-оточення: справжня 3D-сцена (вулиця, будинки, естакада, ліхтарі з об'ємним світлом,
## неон, натовп, машини, дрони). Рендериться в низькій роздільності (1 піксель 3D = 1 піксель світу)
## і масштабується без згладжування — виходить піксель-арт з перспективою, як у Replaced.
##
## Відповідність координат: 2D (x, y) → 3D (x / S, (230 - y) / S, z).  Площина гри — z = 0.
## Камера 3D стоїть на z = CAM_DIST і дивиться вздовж -z; FOV підбирається так, щоб на z = 0
## видно було рівно стільки світу, скільки бачить 2D-камера.

const S := 16.0                 # світових пікселів на метр
const CAM_DIST := 9.0          # ближче й ширше — сильніший паралакс, як у Replaced
const CAM_RAISE := 2.6         # камера вище + зсув об'єктива: видно вулицю вглиб, площина гри не спотворюється
const FLOOR_Y := 230.0

var game: Node
var env: Environment
var moon: DirectionalLight3D
var _people := []
var _cars := []
var _drones := []
var _mats := {}
var _flash := 0.0
var _signs: Array[Label3D] = []
var _pits := []
var _fires := []          # {light, base, ph} — мерехтливі вогнища
var _scan_lights := []    # [Scanner, OmniLight3D] — світло дронів-сканерів (з тінями від укриттів)


static func to3(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x / S, (FLOOR_Y - y) / S, z)


## Кут огляду камери для заданої висоти кадру у світових пікселях.
static func fov_for(view_h_world: float) -> float:
	return rad_to_deg(2.0 * atan((view_h_world / S * 0.5) / CAM_DIST))


static func cam_pos(center2d: Vector2) -> Vector3:
	return Vector3(center2d.x / S, (FLOOR_Y - center2d.y) / S + CAM_RAISE, CAM_DIST)


## Налаштовує камеру так, щоб площина z = 0 збігалася з 2D-кадром піксель у піксель.
## Камера піднята на CAM_RAISE, а зображення зсунуте вниз через frustum offset (lens shift).
static func setup_cam(c: Camera3D, center2d: Vector2, view_h_world: float) -> void:
	var near := 0.25
	var h_m := view_h_world / S
	c.keep_aspect = Camera3D.KEEP_HEIGHT
	c.set_frustum(near * h_m / CAM_DIST, Vector2(0, -CAM_RAISE * near / CAM_DIST), near, 260.0)
	c.position = cam_pos(center2d)


# ------------------------------------------------------------------ матеріали
func _mat(key: String, albedo: Color, rough := 0.85, emission := Color.BLACK, e_energy := 0.0, metal := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if e_energy > 0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = e_energy
	_mats[key] = m
	return m


## Матеріал із піксель-арт текстурою (art/tex/<tex>.png, tools/tex_gen.py): світова трипланарна
## проєкція, 32 текселі/м — пікселі текстури збігаються з сіткою 3D-арту, без UV-розгорток.
func _tmat(key: String, tex: String, meters: float, tint: Color, rough := 0.85, metal := 0.0, meters_y := 0.0) -> StandardMaterial3D:
	var m := _mat(key, tint, rough, Color.BLACK, 0.0, metal)
	if m.albedo_texture == null:
		var path := "res://art/tex/%s.png" % tex
		var real := "res://art/tex/real_%s.png" % tex   # фотореалістична (tools/tex_real.py) — у пріоритеті
		var is_real := ResourceLoader.exists(real)
		if is_real:
			path = real
		if ResourceLoader.exists(path):
			m.albedo_texture = load(path)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			var my := meters_y if meters_y > 0.0 else meters   # неквадратні текстури (стовпи 1×2 м)
			var k := 2.0 if is_real else 1.0   # реалістична текстура детальніша — тайл більший
			m.uv1_scale = Vector3(1.0 / (meters * k), 1.0 / (my * k), 1.0 / (meters * k))
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Круглий стовп (циліндр): світло плавно спадає від освітленого боку до тіньового.
func _pole(radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Прямокутник 2D-рівня, «видавлений» у глибину від z0 до z1.
func _box2d(r: Rect2, z0: float, z1: float, mat: Material) -> MeshInstance3D:
	var c := to3(r.get_center().x, r.get_center().y, (z0 + z1) * 0.5)
	return _box(Vector3(r.size.x / S, r.size.y / S, z1 - z0), c, mat)


func _quad(size: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## Процедурний фасад: цегла + вікна (частина світиться). Повертає матеріал з емісією.
func _facade_mat(cols: int, rows: int, base: Color, g: RandomNumberGenerator, mood := [Color("ffb36b"), Color("8fd8ff")]) -> StandardMaterial3D:
	var cw := 4
	var ch := 6
	var img := Image.create(cols * cw, rows * ch, false, Image.FORMAT_RGBA8)
	var em := Image.create(cols * cw, rows * ch, false, Image.FORMAT_RGBA8)
	img.fill(base)
	em.fill(Color.BLACK)
	for y in img.get_height():
		for x in img.get_width():
			var n := g.randf_range(-0.03, 0.03)
			var mortar := (y % 3 == 0) or ((x + (y / 3) % 2 * 3) % 6 == 0)
			img.set_pixel(x, y, (base.darkened(0.3) if mortar else base) + Color(n, n, n, 0))
	for r in rows:
		for c in cols:
			var x0 := c * cw + 1
			var y0 := r * ch + 2
			var roll := g.randf()
			var lit := roll < 0.3
			var col: Color = mood[0] if roll < 0.2 else (mood[1] if roll < 0.3 else base.darkened(0.75))
			for yy in 3:
				for xx in 2:
					img.set_pixel(x0 + xx, y0 + yy, col.darkened(0.2 if yy == 0 else 0.0))
					if lit:
						em.set_pixel(x0 + xx, y0 + yy, col)
			for xx in 2:   # підвіконня
				img.set_pixel(x0 + xx, y0 + 3, base.lightened(0.15))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.emission_enabled = true
	m.emission_texture = ImageTexture.create_from_image(em)
	m.emission_energy_multiplier = 1.6
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


# ------------------------------------------------------------------ побудова
## Повноекранний прохід контурів (додається до кожної 3D-камери).
static func add_outline(cam: Camera3D) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/outline3d.gdshader")
	# кінематографічний світ: без пікселізації й піксельних контурів (прохід лишає лише прозоре небо)
	m.set_shader_parameter("block", 1)
	m.set_shader_parameter("outline_strength", 0.0)
	m.set_shader_parameter("highlight", 0.0)
	mi.material_override = m
	mi.position = Vector3(0, 0, -1)
	cam.add_child(mi)


func build(p_game: Node) -> void:
	game = p_game
	var street: bool = game.info.get("street", true)   # false — підземні рівні (тюрма): без вулиці, міста й перехожих
	_environment()
	if street:
		_street()
	_level_geometry()
	_route_props()
	if street:
		_overpass()
	_lamps()
	_neon()
	if street and not _panorama():
		_buildings()   # запасний варіант: процедурні будинки, якщо ШІ-панорам немає
	if street:
		_props()
		_dressing()
	_covers()
	_scanner_lights()
	if street:
		_district_props()
	_scenes()
	if street:
		_power_lines()
		_foreground()
		_puddles()
		_grime()
	_fog_volumes()
	if street:
		_life()


func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("070914")
	sm.sky_horizon_color = Color("3a1d36")
	sm.ground_bottom_color = Color("05050a")
	sm.ground_horizon_color = Color("2a1528")
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("2a3440")   # холодна темрява: світять лише джерела
	env.ambient_light_energy = 1.15
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = false   # сяйво робить пост-шейдер у повній роздільності (тут воно було б «квадратним»)
	env.glow_intensity = 1.0
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.9
	for lv in 7:   # широкі рівні — м'яке велике сяйво навколо джерел світла
		env.set_glow_level(lv, [0.0, 0.0, 1.0, 1.0, 1.0, 0.8, 0.6][lv])
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color("1a222c")
	env.fog_density = 0.011
	env.fog_sky_affect = 0.4
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.032
	env.volumetric_fog_albedo = Color(0.7, 0.74, 0.8)
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_anisotropy = 0.35
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("8fa6ff")
	moon.light_energy = 0.25
	moon.rotation_degrees = Vector3(-40, 30, 0)
	moon.shadow_enabled = true
	moon.light_volumetric_fog_energy = 0.4
	add_child(moon)
	# заповнююче світло з боку камери: висвітлює площину гри (контейнери, опори, асфальт)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("b0a8d0")
	fill.light_energy = 0.22
	fill.rotation_degrees = Vector3(-28, 12, 0)
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)


func _street() -> void:
	var asphalt := _tmat("asphalt", "asphalt", 4.0, Color(1, 1, 1), 0.6)   # шорсткий: дзеркалять лише калюжі
	var curb := _tmat("curb", "concrete", 2.0, Color(1.1, 1.1, 1.15), 0.6)
	var walk := _tmat("sidewalk", "tiles", 2.0, Color(1, 1, 1.05), 0.35)
	# асфальт лише там, де в рівня справді є підлога; решта — ями
	_pits = _find_pits()
	var x0 := -400.0
	for pt: Vector2 in _pits + [Vector2(game.world_w + 400, 0)]:
		_box2d(Rect2(x0, FLOOR_Y, pt.x - x0, 40), -9.0, 4.0, asphalt)
		x0 = pt.y
	# ями: глибока шахта з бетонними стінками, жовто-чорним кантом і чорним дном
	var wall := _tmat("pit_wall", "brick", 2.0, Color(0.8, 0.8, 0.85), 0.9)
	var deep := _mat("pit", Color("000000"), 1.0)
	deep.disable_fog = true            # дно — чорна безодня, туман її не висвітлює
	var lip := _mat("pit_lip", Color("d8b020"), 0.5, Color("d8b020"), 0.35)
	var rib := _mat("pit_rib", Color("3c3a48"), 0.7, Color.BLACK, 0.0, 0.4)
	for pt: Vector2 in _pits:
		var w := pt.y - pt.x
		for k in 6:   # ребра/труби на стінках шахти — видно глибину
			var ry := FLOOR_Y + 8 + k * 14
			_box2d(Rect2(pt.x, ry, w, 2), -9.0, -8.6, rib)
			for ex in [pt.x + 1, pt.y - 1]:
				_box2d(Rect2(ex - 0.5, ry, 1, 2), -9.0, 4.0, rib)
		_box2d(Rect2(pt.x, FLOOR_Y + 40, w, 160), -9.0, 4.0, deep)                 # дно далеко внизу
		_box2d(Rect2(pt.x, FLOOR_Y, w, 200), -9.6, -9.0, wall)                     # задня стінка
		for ex in [pt.x, pt.y]:
			_box2d(Rect2(ex - 1, FLOOR_Y, 2, 200), -9.0, 4.0, wall)               # бокові стінки
			_box2d(Rect2(ex - 1.5, FLOOR_Y - 0.5, 3, 1.5), -9.0, 4.0, lip)        # кант обриву
	# бордюр і тротуар позаду
	_box(Vector3((game.world_w + 800) / S, 0.18, 0.3), Vector3((game.world_w / 2) / S, 0.09, -9.0), curb)
	_box(Vector3((game.world_w + 800) / S, 0.16, 3.5), Vector3((game.world_w / 2) / S, 0.08, -10.9), walk)
	# розмітка
	var paint := _mat("paint", Color("8a8aa0"), 0.4)
	var lx := 0.0
	while lx < game.world_w:
		if not _in_pit(lx, 30):
			_box(Vector3(1.6, 0.01, 0.12), Vector3(lx / S, 0.006, -4.0), paint)
		lx += 64


func _level_geometry() -> void:
	var cols := [Color("2f6a70"), Color("8a3a42"), Color("3e4a86"), Color("8a6a2e")]
	var routed := {}
	for pr in game.info.get("props", []):
		routed[pr[0]] = true
	for r: Rect2 in game.solids_list:
		if routed.has(r):
			continue   # предмет сцени — малює _route_props
		if r.position.x < 0 or r.position.x >= game.world_w or r.position.y == 0:
			continue
		if r.position.y >= FLOOR_Y:
			continue   # підлога — це асфальт
		if r.size.y >= 100 and r.size.x > 100:
			# стос контейнерів
			var y := r.position.y
			var i := 0
			while y < FLOOR_Y:
				var h := minf(26.0, FLOOR_Y - y)
				var c: Color = cols[i % cols.size()]
				var m := _tmat("cont%d" % i, "metal", 2.0, c * 2.2, 0.55, 0.35)
				var b := _box2d(Rect2(r.position.x, y, r.size.x, h - 1), -1.3, 1.3, m)
				# ребра контейнера
				for k in int(r.size.x / 12):
					_box(Vector3(0.08, (h - 3) / S, 0.04), to3(r.position.x + 6 + k * 12, y + h * 0.5, 1.32), _mat("rib%d" % i, c.darkened(0.35), 0.8))
				b.name = "Container%d" % i
				y += h
				i += 1
			continue
		if r.size.x <= 20:
			# опора (стіна шахти)
			_box2d(r, -1.1, 1.1, _tmat("concrete", "concrete", 2.0, Color(1.15, 1.12, 1.2), 0.9))
			continue
		# риштування / платформа на ніжках
		_box2d(r, -0.9, 0.9, _tmat("scaff", "metal", 1.0, Color(0.9, 0.9, 1.1), 0.5, 0.5))
		var leg := _mat("leg", Color("1a1924"), 0.6, Color.BLACK, 0.0, 0.5)
		var bottom := r.end.y
		for lx in [r.position.x + 3, r.end.x - 3]:
			for lz in [-0.75, 0.75]:
				var h := (FLOOR_Y - bottom) / S
				_box(Vector3(0.1, h, 0.1), Vector3(lx / S, h * 0.5, lz), leg)


## Ями = проміжки на рівні підлоги, не закриті жодним solid-ом (x0, x1).
func _find_pits() -> Array:
	var cov := []
	for r: Rect2 in game.solids_list:
		if r.position.y <= FLOOR_Y and r.end.y > FLOOR_Y:
			cov.append(Vector2(r.position.x, r.end.x))
	cov.sort_custom(func(a, b): return a.x < b.x)
	var pits := []
	var x := 0.0
	for c: Vector2 in cov:
		if c.x > x + 2 and x < game.world_w:
			pits.append(Vector2(x, minf(c.x, game.world_w)))
		x = maxf(x, c.y)
	return pits


func _in_pit(x: float, pad := 10.0) -> bool:
	for pt: Vector2 in _pits:
		if x > pt.x - pad and x < pt.y + pad:
			return true
	return false


func _in_gap(x: float) -> bool:
	for gp in game.gaps:
		if x >= gp[0] and x < gp[0] + gp[1]:
			return true
	return false


func _overpass() -> void:
	var deck := _tmat("deck", "concrete", 2.0, Color(0.9, 0.88, 0.95), 0.8)
	var beam := _tmat("beam", "metal", 1.0, Color(0.45, 0.45, 0.5), 0.6, 0.5)
	var x := -200.0
	var segs := []
	var start := x
	while x < game.world_w + 200:
		if _in_gap(x) or not _has_overpass(x):
			if start < x:
				segs.append(Vector2(start, x))
			start = x + 4
		x += 4
	segs.append(Vector2(start, x))
	for sg in segs:
		if sg.y - sg.x < 4:
			continue
		_box2d(Rect2(sg.x, -6, sg.y - sg.x, 26), -7.5, 2.5, deck)
		# балки під плитою
		var bx: float = sg.x
		while bx < sg.y:
			_box(Vector3(0.12, 0.35, 10.0), to3(bx, 22, -2.5), beam)
			bx += 40
	# поздовжні балки та огорожа нагорі
	# опори естакади позаду площини гри
	var px := 140.0
	while px < game.world_w:
		if not _in_gap(px) and _has_overpass(px):
			_box(Vector3(1.2, 14.4, 1.2), Vector3(px / S, 7.2, -5.0), _tmat("concrete", "concrete", 2.0, Color(1.15, 1.12, 1.2), 0.9))
		px += 300
	# світло крізь отвори: теплі «закатні» промені
	for gp in game.gaps:
		var sl := SpotLight3D.new()
		sl.light_color = Color(1.0, 0.6, 0.32)
		sl.light_energy = 9.0
		sl.spot_range = 22.0
		sl.spot_angle = 18.0
		sl.light_volumetric_fog_energy = 0.0
		sl.shadow_enabled = true
		add_child(sl)
		sl.position = to3(gp[0] + gp[1] * 0.5 - 40, -40, 0.5)
		sl.look_at(to3(gp[0] + gp[1] * 0.5 + 40, FLOOR_Y, -1.5), Vector3.FORWARD)


func _lamps() -> void:
	# стовп — ТЕМНИЙ силует на тлі світного туману (як у Replaced), глянцевий метал дає тонку кромку
	var pole := _tmat("pole", "pole_metal", 1.0, Color(0.32, 0.36, 0.34), 0.22, 0.75, 2.0)
	var housing := _mat("lamp_housing", Color("0d0f10"), 0.35, Color.BLACK, 0.0, 0.7)
	var hatch := _mat("lamp_hatch", Color("1c2422"), 0.4, Color.BLACK, 0.0, 0.6)
	var bulb := _mat("bulb", Color("fff0d0"), 0.3, Color("ffd9a0"), 6.0)
	for lx in game.lamps_list:
		var ground: float = game.lamp_ground(lx)
		var hy: float = game.lamp_head(lx)
		var h := (ground - hy) / S
		var gy := (FLOOR_Y - ground) / S
		_pole(0.11, h, Vector3(lx / S, gy + h * 0.5, -0.9), pole)
		_pole(0.17, 0.5, Vector3(lx / S, gy + 0.25, -0.9), pole)                          # товстіша основа
		_box(Vector3(0.12, 0.3, 0.06), Vector3(lx / S, gy + 0.75, -0.9 + 0.12), hatch)    # лючок
		_box(Vector3(0.7, 0.09, 0.12), to3(lx - 5, hy - 2, -0.9), pole)                  # кронштейн
		var brace := _box(Vector3(0.5, 0.05, 0.06), to3(lx - 2, hy + 4, -0.9), pole)       # укіс
		brace.rotation.z = deg_to_rad(35)
		_box(Vector3(0.55, 0.16, 0.26), to3(lx - 8, hy - 3, -0.9), housing)              # плафон
		_box(Vector3(0.4, 0.05, 0.18), to3(lx - 8, hy, -0.9), bulb)
		var lc: Color = game.district_at(lx).lamp
		var sl := SpotLight3D.new()
		sl.light_color = lc
		sl.light_energy = 10.0   # компенсація м'якшого краю конуса
		sl.spot_range = 20.0
		sl.spot_angle = 62.0
		sl.spot_attenuation = 0.8
		sl.spot_angle_attenuation = 2.5   # край конуса плавно згасає до нуля — без лінії на предметах біля межі
		sl.light_volumetric_fog_energy = 0.0   # без різких конусів у тумані — сяйво дає м'який halo
		sl.shadow_enabled = true
		sl.position = to3(lx - 8, hy + 1, -0.9)
		sl.rotation_degrees = Vector3(-90, 0, 0)
		add_child(sl)
		var halo := OmniLight3D.new()   # тепле світло довкола ліхтаря: стіни, опори, тротуар
		halo.light_color = lc
		halo.light_energy = 2.2
		halo.omni_range = 9.0
		halo.light_volumetric_fog_energy = 3.0   # кругле м'яке світіння в тумані
		halo.position = to3(lx - 8, hy + 3, -2.2)   # ЗА стовпом: він силуетом на тлі сяйва, з кромкою
		add_child(halo)


func _label(text: String, pos: Vector3, col: Color, size := 48, intensity := 4.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = U.pixel()
	l.font_size = size
	l.pixel_size = 0.012
	l.modulate = Color(col.r * intensity, col.g * intensity, col.b * intensity)
	l.shaded = false
	l.double_sided = true
	l.outline_size = 0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = pos
	add_child(l)
	return l


func _neon() -> void:
	for nz in game.neon_list:
		var p: Vector2 = nz[0]
		var txt := L.t(nz[1])
		var c: Color = nz[2]
		var w := txt.length() * 6.4 + 16
		_box(Vector3(w / S, 1.15, 0.12), to3(p.x, p.y, -0.45), _mat("signplate", Color("0b0a12"), 0.6))
		var l := _label(txt, to3(p.x, p.y, -0.37), c, 30, 4.5)
		l.name = "Neon_" + nz[1]
		var ol := OmniLight3D.new()
		ol.light_color = c
		ol.light_energy = 2.5
		ol.omni_range = 6.0
		ol.position = to3(p.x, p.y + 6, 0.6)
		add_child(ol)
		for sx in [p.x - w / 2 + 6, p.x + w / 2 - 6]:   # ланцюги до естакади
			var top := 20.0
			_box(Vector3(0.04, (p.y - 9 - top) / S, 0.04), to3(sx, (top + p.y - 9) * 0.5, -0.45), _mat("chain", Color("2a2638"), 0.5))


## ШІ-панорами вулиці малює 2D-шар Panorama у повній роздільності ПІД 3D-шаром;
## тут лише робимо небо 3D-сцени прозорим, щоб панорама була видна.
func _panorama() -> bool:
	if Panorama.textures().is_empty():
		return false
	env.background_mode = Environment.BG_CLEAR_COLOR
	for ev: SubViewport in game.env_vps:
		ev.transparent_bg = true
	return true


func _buildings() -> void:
	var g := U.rng(2077)
	var signs := L.t("signs").split("|")
	var neon_cols := [U.C1, U.C2, Color("ff9a3d"), Color("7dffb0"), Color("ff4a6a")]
	# різні кольори фасадів, щоб будинки не зливалися в одну масу
	var bases := [Color("6a2e30"), Color("2e5866"), Color("6e5628"), Color("4a3866"), Color("55585f"), Color("2e5a40"), Color("6a4030"), Color("3a4878")]
	var win_moods := [[Color("ffb36b"), Color("ffd27a")], [Color("8fd8ff"), Color("b8f0ff")], [Color("ff8ad8"), Color("ffb36b")], [Color("c8ff9a"), Color("8fd8ff")]]
	# ближній ряд — цегляні будинки з вітринами
	var x := -30.0
	while x < game.world_w / S + 30:
		var w := g.randf_range(7, 13)
		var h := g.randf_range(14, 26)
		var z := -13.0 - g.randf_range(0, 1.5)
		var base: Color = bases[g.randi() % bases.size()]
		if _scene(x * S) in ["plaza", "canal"] or _scene((x + w) * S) in ["plaza", "canal"]:
			x += w + g.randf_range(0.6, 3.5)   # площа й канал відкриті вглиб — ближнього ряду немає
			continue
		var fm := _facade_mat(int(w / 1.0), int(h / 1.3), base, g, win_moods[g.randi() % win_moods.size()])
		_box(Vector3(w, h, 6), Vector3(x + w / 2, h / 2, z - 3), _mat("bside%s" % base.to_html(), base.darkened(0.45), 0.9))
		_quad(Vector2(w, h), Vector3(x + w / 2, h / 2, z + 0.01), fm)
		_box(Vector3(w + 0.4, 0.4, 0.5), Vector3(x + w / 2, h, z), _mat("cornice", base.lightened(0.1), 0.8))
		# вітрина
		var sc: Color = [Color("ffb36b"), Color("6ad6ff"), Color("ff7ad9")][g.randi() % 3]
		_quad(Vector2(w - 1.4, 2.2), Vector3(x + w / 2, 1.3, z + 0.05), _mat("shop%d" % sc.to_rgba32(), sc, 0.4, sc, 2.4))
		var awn := _box(Vector3(w - 1.0, 0.12, 1.2), Vector3(x + w / 2, 2.7, z + 0.6), _mat("awning%d" % (g.randi() % 2), [Color("5a2228"), Color("22303a")][g.randi() % 2], 0.8))
		awn.rotation_degrees.x = -12
		if g.randf() < 0.55:
			var ol := OmniLight3D.new()
			ol.light_color = sc
			ol.light_energy = 1.6
			ol.omni_range = 5.0
			ol.position = Vector3(x + w / 2, 1.6, z + 1.8)
			add_child(ol)
		if g.randf() < 0.7:
			var s: String = signs[g.randi() % signs.size()]
			var nc: Color = neon_cols[g.randi() % neon_cols.size()]
			var vertical := g.randf() < 0.4
			var chars := PackedStringArray()
			for ch in s:
				chars.append(ch)
			var txt := "\n".join(chars) if vertical else s
			var lpos := Vector3(x + w - 1.2, h * 0.6, z + 0.6) if vertical else Vector3(x + w / 2, h - 2.2, z + 0.3)
			var lb := _label(txt, lpos, nc, 40, 3.5)
			lb.name = "SignNeon"
			_signs.append(lb)
			lb.set_meta("ph", g.randf() * 10)
			var ol2 := OmniLight3D.new()
			ol2.light_color = nc
			ol2.light_energy = 1.4
			ol2.omni_range = 5.0
			ol2.position = lpos + Vector3(0, 0, 1.0)
			add_child(ol2)
		# пожежна драбина
		if g.randf() < 0.5:
			var fx := x + w * 0.62
			var fy := 4.5
			while fy < h - 3:
				_box(Vector3(2.6, 0.06, 0.9), Vector3(fx, fy, z + 0.45), _mat("escape", Color("101016"), 0.5, Color.BLACK, 0.0, 0.7))
				fy += 3.2
		x += w + g.randf_range(0.6, 3.5)
	# дальній ряд — хмарочоси
	x = -60.0
	while x < game.world_w / S + 80:
		var w := g.randf_range(6, 14)
		var h := g.randf_range(30, 70)
		var z := -38.0 - g.randf_range(0, 12)
		var tower_base: Color = [Color("1e2a44"), Color("2a2440"), Color("1c3438"), Color("30283a")][g.randi() % 4]
		var fm := _facade_mat(int(w / 1.0), int(h / 1.2), tower_base, g, [Color("6ad6ff"), Color("ffb36b")])
		fm.emission_energy_multiplier = 1.4
		_box(Vector3(w, h, 8), Vector3(x + w / 2, h / 2, z - 4), _mat("tower%s" % tower_base.to_html(), tower_base.darkened(0.4), 0.9))
		_quad(Vector2(w, h), Vector3(x + w / 2, h / 2, z + 0.01), fm)
		if g.randf() < 0.5:
			var ant := _box(Vector3(0.15, 5, 0.15), Vector3(x + w / 2, h + 2.5, z - 4), _mat("tower", Color("10121c"), 0.9))
			ant.name = "Antenna"
			var red := OmniLight3D.new()
			red.light_color = Color(1, 0.15, 0.15)
			red.light_energy = 3.0
			red.omni_range = 3.0
			red.position = Vector3(x + w / 2, h + 5.2, z - 4)
			red.name = "Beacon"
			add_child(red)
		x += w + g.randf_range(1, 6)


func _life() -> void:
	var g := U.rng(9)
	var body := _mat("person", Color("0b0c12"), 0.9)
	var umb := _mat("umbrella", Color("14141c"), 0.4)
	for i in 34:
		var root := Node3D.new()
		var h := g.randf_range(1.55, 1.85)
		var torso := _box(Vector3(0.42, h * 0.62, 0.3), Vector3(0, h * 0.55, 0), body, root)
		torso.name = "Torso"
		_box(Vector3(0.26, 0.26, 0.26), Vector3(0, h * 0.95, 0), body, root)
		var l1 := _box(Vector3(0.12, h * 0.35, 0.12), Vector3(-0.1, h * 0.17, 0), body, root)
		var l2 := _box(Vector3(0.12, h * 0.35, 0.12), Vector3(0.1, h * 0.17, 0), body, root)
		if g.randf() < 0.35:
			var u := _box(Vector3(1.1, 0.06, 1.1), Vector3(0, h + 0.25, 0), umb, root)
			u.rotation_degrees.z = 8
		root.position = Vector3(g.randf_range(-10, game.world_w / S + 10), 0.16, g.randf_range(-11.8, -9.6))
		add_child(root)
		_people.append({"n": root, "v": g.randf_range(0.6, 1.4) * (1 if g.randf() < 0.5 else -1), "l1": l1, "l2": l2, "ph": g.randf() * 10})
	var carc := [Color("1a1d2a"), Color("2a1a22"), Color("16202a")]
	for i in 7:
		var root := Node3D.new()
		var c: Color = carc[i % 3]
		_box(Vector3(4.2, 0.8, 1.8), Vector3(0, 0.6, 0), _mat("car%d" % (i % 3), c, 0.25, Color.BLACK, 0.0, 0.6), root)
		_box(Vector3(2.4, 0.6, 1.6), Vector3(-0.2, 1.25, 0), _mat("carglass", Color("1a2638"), 0.05, Color.BLACK, 0.0, 0.2), root)
		_box(Vector3(0.05, 0.18, 1.4), Vector3(2.1, 0.75, 0), _mat("head", Color.WHITE, 0.3, Color("fff2d0"), 5.0), root)
		_box(Vector3(0.05, 0.18, 1.4), Vector3(-2.1, 0.75, 0), _mat("tail", Color.RED, 0.3, Color(1, 0.1, 0.15), 5.0), root)
		var hl := SpotLight3D.new()
		hl.light_color = Color("fff2d0")
		hl.light_energy = 3.0
		hl.spot_range = 9.0
		hl.spot_angle = 22
		hl.light_volumetric_fog_energy = 2.0
		hl.position = Vector3(2.2, 0.75, 0)
		hl.rotation_degrees = Vector3(-6, -90, 0)
		root.add_child(hl)
		var moving := i % 2 == 0
		root.position = Vector3(g.randf_range(0, game.world_w / S), 0.0, -6.5 if moving else -8.0)
		var v := g.randf_range(3, 6) * (1 if i % 4 == 0 else -1) if moving else 0.0
		if v < 0:
			root.rotation_degrees.y = 180
		add_child(root)
		_cars.append({"n": root, "v": v})
	for i in 3:
		var root := Node3D.new()
		_box(Vector3(0.6, 0.15, 0.6), Vector3.ZERO, _mat("drone", Color("2a2a33"), 0.4, Color.BLACK, 0.0, 0.7), root)
		_box(Vector3(0.08, 0.08, 0.08), Vector3(0.3, 0, 0.3), _mat("dred", Color.RED, 0.3, Color(1, 0.1, 0.1), 8.0), root)
		var sl := SpotLight3D.new()
		sl.light_color = Color(1, 0.3, 0.4)
		sl.light_energy = 6.0
		sl.spot_range = 16.0
		sl.spot_angle = 14
		sl.light_volumetric_fog_energy = 1.2   # м'який промінь, без різкого конуса
		sl.spot_angle_attenuation = 3.0
		sl.rotation_degrees = Vector3(-90, 0, 0)
		sl.name = "Searchlight"
		root.add_child(sl)
		root.position = Vector3(g.randf_range(0, game.world_w / S), g.randf_range(10, 13), g.randf_range(-6, -3))
		add_child(root)
		_drones.append({"n": root, "v": g.randf_range(1.0, 2.2), "ph": g.randf() * 10, "y": root.position.y, "light": sl})


# ------------------------------------------------------------------ типи сцен (зміна локацій, як у Replaced)
func _scene(x: float) -> String:
	return game.scene_name(x) if game.has_method("scene_name") else "street"


func _has_overpass(x: float) -> bool:
	return _scene(x) in ["street", "market", "neon_strip"]


## Діапазони сцен: [[x0, x1, scene], ...]
func _scene_ranges() -> Array:
	var out := []
	var sc: Array = game.scenes
	for k in sc.size():
		var x1: float = sc[k + 1][0] if k + 1 < sc.size() else game.world_w
		out.append([float(sc[k][0]), x1, sc[k][1]])
	return out


func _scenes() -> void:
	for r in _scene_ranges():
		var f := Callable(self, "_scene_" + r[2])
		if has_method("_scene_" + r[2]):
			f.call(r[0], r[1])


## Зал усередині: задня стіна закриває місто, дах із фермами, лампи на тросах, стелажі, дверні прорізи.
func _scene_interior(x0: float, x1: float) -> void:
	var g := U.rng(int(x0))
	var sub: bool = game.district_name(x0 + 1.0) == "substation"
	var wall := _tmat("in_wall_%d" % int(x0), "brick" if sub else "metal", 2.0, Color(0.75, 0.7, 0.68) if sub else Color(0.55, 0.6, 0.65), 0.85, 0.0 if sub else 0.4)
	var floor_m := _tmat("in_floor", "concrete", 2.0, Color(0.7, 0.7, 0.72), 0.5)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 13.0, 0.6), Vector3(cx, 6.5, -5.3), wall)
	_box(Vector3(w, 0.5, 9.0), Vector3(cx, 13.2, -1.0), steel)
	_box(Vector3(w, 0.03, 8.6), Vector3(cx, 0.015, -0.6), floor_m)
	for ex in [x0, x1]:
		_box(Vector3(0.8, 13.0, 1.2), Vector3(ex / S, 6.5, -4.5), wall)
		_box(Vector3(0.8, 6.0, 0.8), Vector3(ex / S, 10.0, 1.5), steel)
	var fx := x0 + 80.0
	while fx < x1 - 40:
		var tr := _box(Vector3(0.15, 0.15, 9.0), Vector3(fx / S, 12.4, -1.0), steel)
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx += 64.0
	var lx := x0 + 160.0
	while lx < x1 - 100:
		_box(Vector3(0.02, 6.0, 0.02), Vector3(lx / S, 10.0, -1.5), steel)
		_box(Vector3(0.7, 0.2, 0.4), Vector3(lx / S, 7.0, -1.5), _mat("in_lamp", Color("1a1a1a"), 0.4, Color.BLACK, 0.0, 0.6))
		_box(Vector3(0.6, 0.04, 0.3), Vector3(lx / S, 6.88, -1.5), _mat("in_bulb", Color("fff0d0"), 0.3, Color("ffe0b0"), 5.0))
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.85, 0.65) if sub else Color(0.75, 0.88, 1.0)
		ol.light_energy = 7.0
		ol.omni_range = 13.0
		ol.omni_attenuation = 1.3
		ol.light_volumetric_fog_energy = 1.0
		ol.position = Vector3(lx / S, 6.5, -1.5)
		add_child(ol)
		lx += g.randf_range(240, 300)
	var sx := x0 + 120.0
	while sx < x1 - 120:
		var rh := g.randf_range(2.5, 5.0)
		_box(Vector3(g.randf_range(2.0, 4.0), rh, 1.0), Vector3(sx / S, rh * 0.5, -4.4), steel if not sub else _tmat("dp_metal", "metal", 2.0, Color(0.55, 0.6, 0.65), 0.55, 0.5))
		sx += g.randf_range(180, 300)


## Дахи: відкрите небо, бітумне покриття, парапет, водонапірна башта, кондиціонери, антени.
func _scene_rooftop(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 7)
	var tar := _mat("roof_tar", Color("1c1b20"), 0.85)
	var brick := _tmat("roof_brick", "brick", 2.0, Color(0.7, 0.66, 0.64), 0.9)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 0.04, 9.0), Vector3(cx, 0.02, -2.5), tar)
	_box(Vector3(w, 1.2, 0.4), Vector3(cx, 0.6, -6.2), brick)
	var x := x0 + 200.0
	while x < x1 - 200:
		match g.randi() % 3:
			0:
				for lg in [-0.8, 0.8]:
					_box(Vector3(0.12, 5.0, 0.12), Vector3(x / S + lg, 2.5, -5.0), steel)
				var tank := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 1.3
				cm.bottom_radius = 1.3
				cm.height = 2.6
				tank.mesh = cm
				tank.material_override = _tmat("tank", "wood", 1.0, Color(0.8, 0.7, 0.6), 0.85)
				tank.position = Vector3(x / S, 6.2, -5.0)
				add_child(tank)
			1:
				for k in g.randi_range(2, 3):
					_box(Vector3(1.2, 1.0, 1.0), Vector3(x / S + k * 1.5, 0.5, -4.6), _tmat("dp_metal", "metal", 2.0, Color(0.55, 0.6, 0.65), 0.55, 0.5))
			_:
				_box(Vector3(0.06, 6.0, 0.06), Vector3(x / S, 3.0, -5.5), steel)
				_box(Vector3(0.12, 0.12, 0.12), Vector3(x / S, 6.0, -5.5), _mat("beacon", Color("ff2020"), 0.4, Color("ff2020"), 6.0))
		x += g.randf_range(260, 420)


## Депо: трамвайні вагони зі світлими вікнами, рейки, контактна мережа.
func _scene_depot(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 13)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	var rail := _mat("rail", Color("6a6a70"), 0.3, Color.BLACK, 0.0, 0.9)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	for rz in [-6.6, -5.4]:
		_box(Vector3(w, 0.08, 0.1), Vector3(cx, 0.04, rz), rail)
	_box(Vector3(w, 0.03, 0.03), Vector3(cx, 6.5, -6.0), _mat("wire", Color("08080a"), 0.6))
	var px := x0 + 100.0
	while px < x1:
		_box(Vector3(0.18, 7.0, 0.18), Vector3(px / S, 3.5, -7.6), steel)
		_box(Vector3(0.1, 0.1, 1.8), Vector3(px / S, 6.6, -6.8), steel)
		px += 260.0
	var cols := [Color(0.75, 0.35, 0.3), Color(0.3, 0.5, 0.6), Color(0.7, 0.6, 0.35)]
	var x := x0 + 150.0
	while x < x1 - 300:
		var cw := g.randf_range(10.0, 14.0)
		var body := _box(Vector3(cw, 2.6, 2.4), Vector3(x / S + cw * 0.5, 1.7, -6.0), _tmat("tram%d" % (g.randi() % 3), "metal", 2.0, cols[g.randi() % 3], 0.5, 0.4))
		body.name = "Tram"
		_box(Vector3(cw - 1.0, 0.8, 2.42), Vector3(x / S + cw * 0.5, 2.2, -6.0), _mat("tram_win", Color("ffd9a0"), 0.3, Color("ffcf8a"), 2.2))
		_box(Vector3(cw * 0.6, 0.2, 0.2), Vector3(x / S + cw * 0.5, 3.1, -6.0), steel)
		x += cw * S + g.randf_range(200, 420)


## Ринок: гірлянди лампочок над вулицею.
func _scene_market(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 21)
	var bulbs := [Color("ff6ab0"), Color("40e0d0"), Color("ffcf6a"), Color("ff7040")]
	var x := x0 + 100.0
	while x < x1 - 200:
		var span := g.randf_range(160, 240)
		for k in 12:
			var t := float(k) / 11.0
			var sag := 0.8 * 4.0 * t * (1.0 - t)
			var bc: Color = bulbs[(k + int(x)) % bulbs.size()]
			_box(Vector3(0.1, 0.1, 0.1), Vector3((x + span * t) / S, 5.2 - sag, -2.0 - t * 3.0), _mat("bulb%d" % bc.to_rgba32(), bc, 0.4, bc, 5.0))
		x += span + g.randf_range(60, 140)


func _cyl(r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := _pole(r, h, pos, mat)
	mi.rotation_degrees = rot
	return mi


## Настінний смолоскип: кронштейн, дерев'яне руків'я з нахилом, обмотка, живе полум'я (два конуси)
## і м'яке мерехтливе світло. pos — верх руків'я; стіна — позаду (−z).
func torch(pos: Vector3, energy := 6.0, rng := 9.0) -> void:
	var iron := _mat("torch_iron", Color("1c1a18"), 0.5, Color.BLACK, 0.0, 0.8)
	_box(Vector3(0.08, 0.08, 0.4), pos + Vector3(0, -0.3, -0.2), iron)            # кронштейн від стіни
	_box(Vector3(0.11, 0.05, 0.11), pos + Vector3(0, -0.28, 0.0), iron)           # кільце-тримач
	var arm := Node3D.new()
	arm.position = pos
	arm.rotation.x = deg_to_rad(16)   # верх — від стіни
	add_child(arm)
	_box(Vector3(0.07, 0.6, 0.07), Vector3(0, -0.25, 0), _mat("torch_wood", Color("3a2616"), 0.9), arm)
	_box(Vector3(0.14, 0.15, 0.14), Vector3(0, 0.05, 0), _mat("torch_rag", Color("24170e"), 1.0), arm)
	var fl := Node3D.new()
	fl.position = pos + Vector3(0, 0.12, 0.04)
	add_child(fl)
	# язики полум'я: [радіус, висота, матеріал, колір, яскравість, зсув x, нахил]
	for c in [[0.1, 0.34, "torch_flame", Color("ff7a22"), 7.0, 0.0, 0.0], [0.06, 0.24, "torch_flame", Color("ff7a22"), 7.0, -0.05, 0.35],
			[0.055, 0.2, "torch_flame", Color("ff7a22"), 7.0, 0.05, -0.4], [0.05, 0.17, "torch_core", Color("ffe3a0"), 14.0, 0.0, 0.0]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = c[0]
		cm.height = c[1]
		cm.radial_segments = 8
		mi.mesh = cm
		mi.position = Vector3(c[5], c[1] * 0.5, 0.02 if c[2] == "torch_core" else 0.0)
		mi.rotation.z = c[6]
		var m := _mat(c[2], c[3], 0.3, c[3], c[4])
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		fl.add_child(mi)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.62, 0.3)
	ol.light_energy = energy
	ol.omni_range = rng
	ol.omni_attenuation = 1.3
	ol.light_volumetric_fog_energy = 1.0   # м'який ореол у тумані, без променів
	ol.position = pos + Vector3(0, 0.35, 0.4)
	add_child(ol)
	_fires.append({"light": ol, "base": energy, "ph": pos.x * 1.7, "flame": fl})


## Рідина, що тече (бокс із шейдером flow): speed — напрям течії в UV, scale — частота брижів.
func flow(size: Vector3, pos: Vector3, col: Color, speed: Vector2, scale := Vector2(1, 3)) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flow.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("scale", scale)
	return _box(size, pos, m)


## Велика стічна труба вздовж площини гри (світові px): задня половина з клепок, ребра-кільця, слизький струмок,
## тьмяне зелене світло; flanges — x торців, де стоїть фланець-кільце (вхід/вихід труби).
func pipe(x0: float, x1: float, floor_y: float, ceil_y: float, flanges: Array = []) -> void:
	var conc = _tmat("l6_conc", "concrete", 1.6, Color(0.5, 0.52, 0.46), 0.85)
	var rust = _tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4)
	var slime = _mat("l6_slime", Color("2a3418"), 0.25, Color("1a2a08"), 0.3)
	var cy := (floor_y + ceil_y) * 0.5
	var R := ((floor_y - ceil_y) * 0.5 + 6.0) / S
	var c3 := to3((x0 + x1) * 0.5, cy, 0.0)
	var n := 14
	for k in n + 1:   # клепки-«дощечки» задньої половини труби
		var a := PI * k / n
		var st = _box(Vector3((x1 - x0) / S, R * PI / n + 0.03, 0.18), c3 + Vector3(0, cos(a) * R, -sin(a) * R - 0.4), conc if k % 3 else rust)
		st.rotation.x = -PI * 0.5 - a
	var x := x0 + 24.0
	while x < x1 - 8.0:   # ребра-кільця кожні 48 px
		for k in n + 1:
			var a := PI * k / n
			var rb = _box(Vector3(0.22, R * PI / n + 0.04, 0.16), to3(x, cy, 0.0) + Vector3(0, cos(a) * (R - 0.12), -sin(a) * (R - 0.12) - 0.4), rust)
			rb.rotation.x = -PI * 0.5 - a
		x += 48.0
	_box(Vector3((x1 - x0) / S, 0.04, 0.9), to3((x0 + x1) * 0.5, floor_y - 0.5, -0.9), slime)
	var lx := x0 + 70.0
	while lx < x1:
		_soft_omni(to3(lx, cy, -0.8), Color(0.55, 0.75, 0.4), 4.0, 9.0)
		lx += 160.0
	for ex in flanges:
		for k in n + 1:
			var a := PI * k / n
			var fl = _box(Vector3(0.4, R * PI / n + 0.06, 0.4), to3(ex, cy, 0.0) + Vector3(0, cos(a) * (R + 0.1), -sin(a) * (R + 0.1) - 0.4), rust)
			fl.rotation.x = -PI * 0.5 - a


func _soft_omni(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var ol := OmniLight3D.new()   # без тіней — дешево
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = rng
	ol.omni_attenuation = 1.4
	ol.light_volumetric_fog_energy = 1.0
	ol.position = pos
	add_child(ol)


## Тунель: бетонне склепіння, ребра, труби вздовж стіни, канал зі стоком, настінні лампи.
func _scene_tunnel(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 31)
	var conc := _tmat("tn_conc", "concrete", 2.0, Color(0.55, 0.58, 0.55), 0.9)
	var rust := _tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4)
	var water := _mat("tn_water", Color("0a1210"), 0.04, Color.BLACK, 0.0, 0.2)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 8.0, 0.6), Vector3(cx, 4.0, -5.0), conc)          # задня стіна
	_box(Vector3(w, 0.6, 8.0), Vector3(cx, 7.3, -1.2), conc)          # стеля
	_box(Vector3(w, 0.03, 1.6), Vector3(cx, -0.05, -3.6), water)     # канал
	_box(Vector3(w, 0.25, 0.15), Vector3(cx, 0.0, -2.75), conc)       # бордюр каналу
	for ex in [x0, x1]:
		_box(Vector3(1.0, 8.0, 1.6), Vector3(ex / S, 4.0, -4.2), conc)
	var rx := x0 + 60.0
	while rx < x1:
		var rb := _box(Vector3(0.5, 0.5, 8.0), Vector3(rx / S, 6.8, -1.2), conc)
		rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box(Vector3(0.5, 7.0, 0.4), Vector3(rx / S, 3.5, -4.6), conc)
		rx += 110.0
	for py in [4.6, 5.2, 5.7]:
		_cyl(0.16 if py < 5.0 else 0.09, w, Vector3(cx, py, -4.5), rust, Vector3(0, 0, 90))
	var lx := x0 + 140.0
	while lx < x1 - 80:
		_box(Vector3(0.4, 0.25, 0.2), Vector3(lx / S, 3.6, -4.6), _mat("tn_lamp", Color("cfe8c0"), 0.3, Color("b8ffc0"), 4.0))
		_soft_omni(Vector3(lx / S, 3.4, -3.0), Color(0.65, 1.0, 0.7), 7.0, 11.0)
		lx += g.randf_range(190, 250)


## Площа Собору: кам'яний фасад зі світлими вітражами, колонада, стяги Псалму, статуя.
func _scene_plaza(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 41)
	var stone := _tmat("pl_stone", "concrete", 3.0, Color(0.78, 0.76, 0.82), 0.8)
	var tiles := _tmat("pl_tiles", "tiles", 1.5, Color(0.7, 0.7, 0.75), 0.35)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 0.03, 9.0), Vector3(cx, 0.015, -3.0), tiles)
	var fw := 0.0   # Собор — на фоні площі (art/bg/scene_plaza.png)
	# колонада вздовж площі
	var colx := x0 + 80.0
	while colx < x1 - 40:
		if absf(colx / S - cx) > fw * 0.5 + 1.0:
			_cyl(0.45, 8.0, Vector3(colx / S, 4.0, -8.0), stone)
		colx += 96.0
	_box(Vector3(w, 0.8, 1.4), Vector3(cx, 8.4, -8.0), stone)
	# стяги Псалму
	var bx := x0 + 150.0
	while bx < x1 - 100:
		_box(Vector3(1.2, 4.0, 0.05), Vector3(bx / S, 5.6, -7.2), _mat("pl_banner", Color("e8e4dc"), 0.9))
		_box(Vector3(0.25, 4.0, 0.06), Vector3(bx / S, 5.6, -7.18), _mat("pl_stripe", Color("b01818"), 0.9))
		bx += g.randf_range(240, 320)
	# статуя-проповідник на постаменті
	var sx := x0 + (x1 - x0) * 0.25
	_box(Vector3(2.4, 1.6, 2.4), Vector3(sx / S, 0.8, -4.8), stone)
	_cyl(0.5, 3.2, Vector3(sx / S, 3.2, -4.8), _mat("pl_bronze", Color("3a4a40"), 0.4, Color.BLACK, 0.0, 0.8))
	_box(Vector3(0.6, 0.6, 0.6), Vector3(sx / S, 5.1, -4.8), _mat("pl_bronze", Color("3a4a40"), 0.4, Color.BLACK, 0.0, 0.8))


## Провулок: тісна цегляна стіна, двері, світлі вікна, пожежні драбини, білизна на мотузках, вивіски.
func _scene_alley(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 51)
	var brick := _tmat("al_brick", "brick", 2.0, Color(0.62, 0.55, 0.52), 0.9)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	var win := _mat("al_win", Color("ffd9a0"), 0.3, Color("ffcf8a"), 0.7)
	var dark := _mat("al_dark", Color("0c0d10"), 0.5)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 18.0, 0.6), Vector3(cx, 9.0, -3.4), brick)
	var cloth := [Color("c84040"), Color("e0e0d8"), Color("4070b0"), Color("d0a040")]
	var neon := [Color("ff4aa0"), Color("40e0d0"), Color("ffcf6a")]
	var x := x0 + 40.0
	while x < x1 - 40:
		var X := x / S
		for fl in 4:
			var wy := 3.0 + fl * 3.6
			_box(Vector3(0.9, 1.3, 0.1), Vector3(X, wy, -3.05), win if g.randf() < 0.22 else dark)
		match g.randi() % 4:
			0:
				_box(Vector3(1.4, 2.4, 0.1), Vector3(X + 2.0, 1.2, -3.05), dark)                     # двері
				_soft_omni(Vector3(X + 2.0, 2.8, -2.4), Color(1.0, 0.8, 0.55), 2.0, 5.0)
				_box(Vector3(0.3, 0.15, 0.2), Vector3(X + 2.0, 2.7, -3.0), _mat("bulb", Color("fff0d0"), 0.3, Color("ffd9a0"), 6.0))
			1:
				for fl in 3:                                                                           # пожежна драбина
					_box(Vector3(3.0, 0.08, 1.0), Vector3(X + 1.5, 4.8 + fl * 3.6, -2.6), steel)
					var st := _box(Vector3(3.4, 0.06, 0.4), Vector3(X + 1.5, 6.6 + fl * 3.6, -2.6), steel)
					st.rotation.z = deg_to_rad(-45 if fl % 2 == 0 else 45)
			2:
				var nc: Color = neon[g.randi() % neon.size()]                                          # вертикальна вивіска
				_box(Vector3(0.5, 3.0, 0.15), Vector3(X, 7.0, -2.7), _mat("al_neon%d" % nc.to_rgba32(), nc, 0.3, nc, 4.0))
				_soft_omni(Vector3(X, 7.0, -2.0), nc, 2.5, 6.0)
			_:
				_box(Vector3(1.0, 0.7, 0.6), Vector3(X, g.randf_range(5.0, 12.0), -2.8), _tmat("dp_metal", "metal", 2.0, Color(0.55, 0.6, 0.65), 0.55, 0.5))
		# білизна на мотузці над головою
		if g.randf() < 0.5:
			var span := g.randf_range(6.0, 10.0)
			for k in 7:
				var t := float(k) / 6.0
				var y := 9.0 - 0.6 * 4.0 * t * (1.0 - t)
				var cc: Color = cloth[(k + int(x)) % cloth.size()]
				_box(Vector3(0.6, 0.9, 0.04), Vector3(X + span * t, y - 0.5, -2.0 - t * 0.8), _mat("al_cloth%d" % cc.to_rgba32(), cc, 0.95))
		x += g.randf_range(140, 220)


## Канал: набережна з парапетом, темна вода з відблисками, протилежний берег зі світлими вікнами, міст удалині.
func _scene_canal(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 61)
	var stone := _tmat("cn_stone", "concrete", 2.0, Color(0.6, 0.6, 0.62), 0.85)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 1.4, 0.5), Vector3(cx, -0.6, -12.9), stone)             # стінка набережної за тротуаром
	# вода, дальній берег і міст — на фоні каналу (art/bg/scene_canal.png)
	_box(Vector3(w, 0.08, 0.08), Vector3(cx, 1.1, -12.6), steel)            # поручень
	var px := x0
	while px < x1:
		_box(Vector3(0.08, 1.1, 0.08), Vector3(px / S, 0.55, -12.6), steel)
		px += 40.0
	# ліхтарі на парапеті (світять у воду)
	var lx := x0 + 120.0
	while lx < x1 - 80:
		_pole(0.06, 2.4, Vector3(lx / S, 1.2, -12.6), steel)
		_box(Vector3(0.3, 0.3, 0.3), Vector3(lx / S, 2.5, -12.6), _mat("bulb", Color("fff0d0"), 0.3, Color("ffd9a0"), 6.0))
		_soft_omni(Vector3(lx / S, 2.5, -14.0), Color(1.0, 0.82, 0.55), 5.0, 10.0)
		lx += g.randf_range(280, 360)


## Сцени під дахом: без вуличних ліхтарів, ЛЕП і естакади.
const ROOFED_SCENES := ["sewer", "cistern", "ossuary", "interior", "tunnel", "subway", "parking", "server", "factory", "greenhouse"]


## Закритий об'єм: задня стіна, стеля, торцеві стіни з прорізами.
## Катакомби / середньовічна тюрма: грубі кам'яні блоки, напівкруглі арки на товстих колонах,
## склепіння, смолоскипи з живим теплим світлом, ланцюги, мох. Кабелі — лише тонкі акценти (їх ставить рівень).
func _scene_sewer(x0: float, x1: float) -> void:
	var stone := _tmat("cat_stone", "brick", 3.2, Color(0.78, 0.68, 0.56), 1.0)
	var dark := _tmat("cat_dark", "brick", 3.2, Color(0.45, 0.38, 0.32), 1.0)
	var moss := _mat("cat_moss", Color("3a4a26"), 1.0)
	var iron := _mat("cat_iron", Color("201a16"), 0.6, Color.BLACK, 0.0, 0.7)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 18.0, 0.8), Vector3(cx, 4.0, -6.2), dark)                 # задня стіна
	_box(Vector3(w, 1.0, 10.0), Vector3(cx, 13.8, -1.4), stone)               # склепіння
	var step := 150.0
	var x := x0 + 40.0
	while x < x1:
		var X := x / S
		_box(Vector3(1.3, 14.0, 1.3), Vector3(X, 6.5, -5.4), stone)              # колона
		_box(Vector3(1.7, 0.5, 1.7), Vector3(X, 0.25, -5.4), stone)              # база
		_box(Vector3(1.7, 0.4, 1.7), Vector3(X, 9.9, -5.4), stone)               # капітель
		# напівкругла арка між колонами: сегменти по колу
		var R := step / S * 0.5
		var c := Vector3(X + R, 10.0, -5.6)
		for k in 9:
			var a0 := PI * k / 8.0
			var seg := _box(Vector3(R * PI / 8.0 + 0.15, 0.7, 1.0), c + Vector3(-cos(a0) * R, sin(a0) * R, 0), stone)
			seg.rotation.z = a0 - PI * 0.5
		if game.info.get("col_torches", true):   # смолоскип на колоні — на висоті руки
			torch(Vector3(X, 2.4, -4.55), 9.0, 12.0)
		if fmod(x, 450.0) < step:   # ланцюги зі склепіння
			for k in 2:
				_box(Vector3(0.05, 4.0, 0.05), Vector3(X + 2.0 + k * 0.4, 11.0, -3.0 + k * 0.3), iron)
		x += step


func _shell(x0: float, x1: float, wall: Material, ceil: Material, h: float, zb := -5.0) -> void:
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, h, 0.6), Vector3(cx, h * 0.5, zb), wall)
	_box(Vector3(w, 0.5, 9.0), Vector3(cx, h + 0.25, -1.0), ceil)
	for ex in [x0, x1]:
		_box(Vector3(0.8, h, 1.2), Vector3(ex / S, h * 0.5, zb + 0.8), wall)


func _ball(r: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


## Станція метро: біла плитка, колони, лампи-трубки, потяг зі світлими вікнами за колонами.
func _scene_subway(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 71)
	var tile := _tmat("sw_tile", "tiles", 1.0, Color(0.85, 0.88, 0.86), 0.3)
	var conc := _tmat("tn_conc", "concrete", 2.0, Color(0.55, 0.58, 0.55), 0.9)
	_shell(x0, x1, tile, conc, 6.5, -6.0)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 0.15, 0.4), Vector3(cx, 0.07, -3.2), _mat("sw_edge", Color("d8c040"), 0.6))       # жовта смуга краю
	var tx := x0 + g.randf_range(80, 200)                                                               # потяг
	var tw := minf(40.0, (x1 - tx) / S - 4.0)
	_box(Vector3(tw, 3.0, 2.4), Vector3(tx / S + tw * 0.5, 1.2, -4.6), _tmat("sw_train", "metal", 2.0, Color(0.6, 0.62, 0.66), 0.4, 0.6))
	var k := 0.0
	while k < tw - 2.0:
		_box(Vector3(1.6, 0.9, 0.05), Vector3(tx / S + k + 1.5, 1.8, -3.38), _mat("tram_win", Color("ffd9a0"), 0.3, Color("ffcf8a"), 2.2))
		k += 2.4
	var c := x0 + 60.0
	while c < x1 - 30:
		_box(Vector3(0.8, 6.5, 0.8), Vector3(c / S, 3.25, -2.4), tile)
		c += 130.0
	var lx := x0 + 100.0
	while lx < x1 - 60:
		_box(Vector3(3.0, 0.08, 0.15), Vector3(lx / S, 6.1, -1.5), _mat("sw_tube", Color("f0fff8"), 0.3, Color("e8fff0"), 5.0))
		_soft_omni(Vector3(lx / S, 5.6, -1.5), Color(0.85, 1.0, 0.92), 5.0, 10.0)
		lx += g.randf_range(200, 260)
	var bx := x0 + 200.0
	while bx < x1 - 100:                                                                                   # табло станції
		_box(Vector3(3.0, 0.7, 0.08), Vector3(bx / S, 4.3, -5.65), _mat("sw_sign", Color("183a8a"), 0.5, Color("2050c0"), 1.2))
		bx += 380.0


## Будмайданчик: риштування, плівка, кран із маячком, бар'єри, прожектори.
func _scene_construction(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 81)
	var pipe := _mat("cs_pipe", Color("8a8a90"), 0.4, Color.BLACK, 0.0, 0.8)
	var plank := _tmat("cs_plank", "wood", 1.0, Color(0.7, 0.6, 0.45), 0.9)
	var tarp := _mat("cs_tarp", Color("2e5a4a"), 0.9)
	var x := x0 + 40.0
	while x < x1 - 80:
		var sw := g.randf_range(6.0, 10.0)
		var lv := g.randi_range(2, 4)
		for vx in [0.0, sw]:
			for vz in [-3.8, -5.4]:
				_box(Vector3(0.08, lv * 3.0, 0.08), Vector3(x / S + vx, lv * 1.5, vz), pipe)
		for l in lv:
			_box(Vector3(sw, 0.1, 1.6), Vector3(x / S + sw * 0.5, (l + 1) * 3.0, -4.6), plank)
			var br := _box(Vector3(sw * 1.05, 0.05, 0.05), Vector3(x / S + sw * 0.5, l * 3.0 + 1.5, -3.8), pipe)
			br.rotation.z = atan(3.0 / sw) * (1 if l % 2 == 0 else -1)
		if g.randf() < 0.6:
			_box(Vector3(sw, lv * 3.0, 0.04), Vector3(x / S + sw * 0.5, lv * 1.5, -5.6), tarp)
		x += sw * S + g.randf_range(40, 120)
	# кран удалині
	var kx := (x0 + (x1 - x0) * g.randf_range(0.3, 0.7)) / S
	var crane := _mat("cs_crane", Color("c89a20"), 0.6, Color.BLACK, 0.0, 0.5)
	_box(Vector3(1.4, 40.0, 1.4), Vector3(kx, 20.0, -24.0), crane)
	_box(Vector3(30.0, 1.0, 1.0), Vector3(kx + 8.0, 40.0, -24.0), crane)
	_box(Vector3(0.05, 18.0, 0.05), Vector3(kx + 20.0, 31.0, -24.0), _mat("wire", Color("08080a"), 0.6))
	_box(Vector3(0.4, 0.4, 0.4), Vector3(kx, 41.0, -24.0), _mat("beacon", Color("ff2020"), 0.4, Color("ff2020"), 6.0))
	# бар'єри і прожектори
	var bx := x0 + 100.0
	while bx < x1 - 60:
		_box(Vector3(2.0, 0.9, 0.3), Vector3(bx / S, 0.45, -2.6), _mat("cs_barrier", Color("e0b020"), 0.6))
		_box(Vector3(2.02, 0.2, 0.32), Vector3(bx / S, 0.6, -2.6), _mat("cs_stripe", Color("101010"), 0.6))
		bx += g.randf_range(160, 260)
	var lx := x0 + 180.0
	while lx < x1 - 100:
		_pole(0.07, 5.0, Vector3(lx / S, 2.5, -3.0), pipe)
		_box(Vector3(0.6, 0.4, 0.3), Vector3(lx / S, 5.0, -2.9), _mat("cs_flood", Color("ffffff"), 0.3, Color("fff8e0"), 6.0))
		_soft_omni(Vector3(lx / S, 4.6, -2.0), Color(1.0, 0.97, 0.88), 6.0, 12.0)
		lx += g.randf_range(320, 420)


## Звалище: купи розбитих машин, шини, бочки з вогнем, сітка.
func _scene_junkyard(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 91)
	var rust := _tmat("jy_rust", "rust", 1.5, Color(0.85, 0.75, 0.7), 0.7, 0.3)
	var tyre := _mat("jy_tyre", Color("0e0e10"), 0.9)
	var cols := [Color("5a2a24"), Color("2a3a4a"), Color("4a4a30"), Color("3a3a3e")]
	var x := x0 + 40.0
	while x < x1 - 60:
		var n := g.randi_range(2, 5)
		for k in n:                                                                                       # купа машин
			var cc: Color = cols[g.randi() % cols.size()]
			var car := _box(Vector3(4.0, 1.3, 1.8), Vector3(x / S + g.randf_range(-1.0, 1.0), 0.65 + k * 1.25, -4.5 - g.randf_range(0, 1.5)), _tmat("jy_car%d" % cc.to_rgba32(), "rust", 1.5, cc.lightened(0.3), 0.7, 0.3))
			car.rotation_degrees = Vector3(g.randf_range(-6, 6), g.randf_range(-15, 15), g.randf_range(-8, 8))
		for k in g.randi_range(1, 4):                                                                      # шини
			_cyl(0.45, 0.3, Vector3(x / S + 3.0 + k * 0.2, 0.15 + k * 0.3, -3.2), tyre)
		if g.randf() < 0.7:
			_cyl(0.35, 1.0, Vector3(x / S + 4.5, 0.5, -2.8), rust)
			_box(Vector3(0.5, 0.15, 0.5), Vector3(x / S + 4.5, 1.05, -2.8), _mat("jy_fire", Color("ff7a20"), 0.5, Color("ff6010"), 6.0))
			_soft_omni(Vector3(x / S + 4.5, 1.8, -2.4), Color(1.0, 0.55, 0.2), 8.0, 12.0)
		x += g.randf_range(140, 240)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 3.0, 0.05), Vector3(cx, 1.5, -7.5), _tmat("jy_fence", "chainlink", 2.0, Color(0.6, 0.6, 0.6), 0.6, 0.6))
	_box(Vector3(w, 0.03, 6.0), Vector3(cx, 0.012, -4.5), _tmat("jy_dirt", "concrete", 2.0, Color(0.42, 0.36, 0.3), 0.95))


## Оранжерея: скляні арки, рослини, фіолетові фітолампи.
func _scene_greenhouse(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 101)
	var steel := _mat("gh_steel", Color("c8d0cc"), 0.3, Color.BLACK, 0.0, 0.8)
	var glass := _mat("gh_glass", Color("0c1a18"), 0.05, Color("10302a"), 0.6, 0.2)
	var leaf := [_mat("gh_leaf1", Color("2a6a30"), 0.8), _mat("gh_leaf2", Color("3a8a3a"), 0.8), _mat("gh_leaf3", Color("1e5040"), 0.8)]
	_shell(x0, x1, glass, glass, 9.0, -6.0)
	var rx := x0 + 30.0
	while rx < x1:
		_box(Vector3(0.12, 9.0, 0.12), Vector3(rx / S, 4.5, -5.6), steel)
		_box(Vector3(0.12, 0.12, 9.0), Vector3(rx / S, 8.9, -1.0), steel)
		rx += 72.0
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 0.8, 1.4), Vector3(cx, 0.4, -4.4), _tmat("gh_bed", "wood", 1.0, Color(0.55, 0.42, 0.3), 0.9))
	var px := x0 + 20.0
	while px < x1 - 20:
		var r := g.randf_range(0.5, 1.2)
		_ball(r, Vector3(px / S, 0.8 + r * 0.7, -4.4 + g.randf_range(-0.3, 0.3)), leaf[g.randi() % 3])
		if g.randf() < 0.25:                                                                               # деревце
			_cyl(0.12, 3.0, Vector3(px / S, 2.3, -4.6), _mat("gh_trunk", Color("3a2a1e"), 0.9))
			_ball(1.6, Vector3(px / S, 4.4, -4.6), leaf[g.randi() % 3])
		px += g.randf_range(24, 48)
	var lx := x0 + 120.0
	while lx < x1 - 60:
		_box(Vector3(2.4, 0.08, 0.2), Vector3(lx / S, 7.0, -3.8), _mat("gh_grow", Color("ff60e0"), 0.3, Color("e040ff"), 5.0))
		_soft_omni(Vector3(lx / S, 6.6, -3.2), Color(0.95, 0.45, 1.0), 6.0, 11.0)
		lx += g.randf_range(220, 280)


## Вулиця розваг: щільний неон на фасадах, великий світлий білборд.
func _scene_neon_strip(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 111)
	var cols := [Color("ff3aa0"), Color("30f0e0"), Color("ffcf4a"), Color("a060ff"), Color("ff5a30")]
	var signs := L.t("signs").split("|")
	var x := x0 + 30.0
	while x < x1 - 30:
		var nc: Color = cols[g.randi() % cols.size()]
		var m := _mat("ns%d" % nc.to_rgba32(), nc, 0.3, nc, 5.0)
		match g.randi() % 3:
			0:
				_box(Vector3(0.4, g.randf_range(3.0, 7.0), 0.15), Vector3(x / S, g.randf_range(5.0, 9.0), -12.6), m)
			1:
				_box(Vector3(g.randf_range(3.0, 6.0), 0.3, 0.15), Vector3(x / S, g.randf_range(3.5, 12.0), -12.6), m)
			_:
				var lb := _label(signs[g.randi() % signs.size()], Vector3(x / S, g.randf_range(4.0, 11.0), -12.5), nc, 36, 4.0)
				lb.name = "SignNeon"
		if g.randf() < 0.5:
			_soft_omni(Vector3(x / S, 4.0, -10.5), nc, 3.0, 9.0)
		x += g.randf_range(40, 90)
	var bbx := (x0 + x1) * 0.5 / S + g.randf_range(-15.0, 15.0)
	_box(Vector3(14.0, 7.0, 0.3), Vector3(bbx, 20.0, -18.0), _mat("ns_board", Color("ff80c0"), 0.3, Color("ff4aa0"), 2.0))
	_box(Vector3(0.6, 16.0, 0.6), Vector3(bbx, 8.0, -18.2), _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7))


## Нетрі: халупи з бляхи у два яри, похилі дахи, бочки з вогнем, дроти.
func _scene_slums(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 121)
	var sheets := [_tmat("sl_r1", "rust", 1.0, Color(0.8, 0.6, 0.5), 0.7, 0.4), _tmat("sl_r2", "metal", 1.0, Color(0.5, 0.6, 0.6), 0.6, 0.5), _tmat("sl_w", "wood", 1.0, Color(0.55, 0.45, 0.35), 0.9)]
	var win := _mat("al_win", Color("ffd9a0"), 0.3, Color("ffcf8a"), 1.8)
	var x := x0 + 20.0
	while x < x1 - 40:
		var sw := g.randf_range(3.0, 6.0)
		var sh := g.randf_range(2.6, 3.4)
		var z := -4.0 - g.randf_range(0, 1.5)
		_box(Vector3(sw, sh, 2.5), Vector3(x / S + sw * 0.5, sh * 0.5, z), sheets[g.randi() % 3])
		var roof := _box(Vector3(sw + 0.6, 0.08, 3.0), Vector3(x / S + sw * 0.5, sh + 0.2, z + 0.2), sheets[g.randi() % 3])
		roof.rotation.z = deg_to_rad(g.randf_range(-8, 8))
		if g.randf() < 0.6:
			_box(Vector3(0.8, 0.6, 0.05), Vector3(x / S + sw * 0.5, sh * 0.6, z + 1.27), win)
		if g.randf() < 0.55:                                                                               # другий ярус
			var uw := sw * g.randf_range(0.5, 0.9)
			_box(Vector3(uw, 2.4, 2.2), Vector3(x / S + uw * 0.5 + 0.3, sh + 1.4, z - 0.2), sheets[g.randi() % 3])
			if g.randf() < 0.5:
				_box(Vector3(0.6, 0.5, 0.05), Vector3(x / S + uw * 0.5 + 0.3, sh + 1.6, z + 0.92), win)
		if g.randf() < 0.3:
			_cyl(0.3, 0.9, Vector3(x / S + sw + 0.4, 0.45, -2.8), sheets[0])
			_box(Vector3(0.4, 0.12, 0.4), Vector3(x / S + sw + 0.4, 0.95, -2.8), _mat("jy_fire", Color("ff7a20"), 0.5, Color("ff6010"), 6.0))
			_soft_omni(Vector3(x / S + sw + 0.4, 1.6, -2.4), Color(1.0, 0.55, 0.2), 7.0, 10.0)
		x += sw * S + g.randf_range(4, 30)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	for wy in [6.5, 7.2]:
		_box(Vector3(w, 0.025, 0.025), Vector3(cx, wy, -3.0), _mat("wire", Color("08080a"), 0.6))


## Завод: зал з печами (помаранчеве сяйво), чани, труби, конвеєр.
func _scene_factory(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 131)
	var rust := _tmat("fc_rust", "rust", 2.0, Color(0.7, 0.6, 0.55), 0.7, 0.4)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	_shell(x0, x1, rust, steel, 12.0, -6.5)
	var x := x0 + 100.0
	while x < x1 - 120:
		if g.randf() < 0.5:                                                                                 # піч
			_box(Vector3(4.0, 5.0, 3.0), Vector3(x / S, 2.5, -4.6), rust)
			_box(Vector3(2.0, 1.4, 0.1), Vector3(x / S, 1.6, -3.05), _mat("fc_glow", Color("ffa040"), 0.4, Color("ff7010"), 8.0))
			_soft_omni(Vector3(x / S, 2.0, -2.0), Color(1.0, 0.5, 0.15), 8.0, 12.0)
			_cyl(0.6, 7.0, Vector3(x / S, 8.5, -4.8), rust)
		else:                                                                                               # чан
			_cyl(1.6, 4.0, Vector3(x / S, 2.0, -4.4), _tmat("fc_vat", "metal", 2.0, Color(0.55, 0.58, 0.6), 0.4, 0.7))
			_box(Vector3(3.6, 0.1, 0.1), Vector3(x / S, 4.2, -2.7), steel)
		x += g.randf_range(240, 340)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	for py in [9.0, 9.8]:
		_cyl(0.25, w, Vector3(cx, py, -5.8), rust, Vector3(0, 0, 90))
	var lx := x0 + 60.0
	while lx < x1 - 40:                                                                                     # лампи-дзвони на тросах
		_box(Vector3(0.02, 4.0, 0.02), Vector3(lx / S, 10.0, -1.8), steel)
		_cyl(0.5, 0.4, Vector3(lx / S, 8.0, -1.8), steel)
		_box(Vector3(0.5, 0.04, 0.5), Vector3(lx / S, 7.78, -1.8), _mat("in_bulb", Color("fff0d0"), 0.3, Color("ffe0b0"), 5.0))
		_soft_omni(Vector3(lx / S, 7.4, -1.8), Color(1.0, 0.8, 0.55), 7.0, 13.0)
		lx += g.randf_range(220, 280)
	_box(Vector3(w, 0.4, 1.2), Vector3(cx, 6.5, -5.6), steel)                                              # конвеєр
	var bx := x0 + 30.0
	while bx < x1:
		_box(Vector3(0.7, 0.6, 0.7), Vector3(bx / S, 7.0, -5.6), _tmat("dp_metal", "metal", 2.0, Color(0.55, 0.6, 0.65), 0.55, 0.5))
		bx += g.randf_range(50, 110)


## Паркінг: низька бетонна стеля, колони зі смугами, машини, лампи-трубки.
func _scene_parking(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 141)
	var conc := _tmat("pk_conc", "concrete", 2.0, Color(0.6, 0.6, 0.6), 0.9)
	_shell(x0, x1, conc, conc, 5.0, -7.0)
	var c := x0 + 60.0
	while c < x1 - 30:
		_box(Vector3(0.7, 5.0, 0.7), Vector3(c / S, 2.5, -2.6), conc)
		_box(Vector3(0.72, 0.5, 0.72), Vector3(c / S, 0.9, -2.6), _mat("cs_barrier", Color("e0b020"), 0.6))
		c += 170.0
	var cols := [Color("8a1e1e"), Color("1e3a6a"), Color("d0d0d0"), Color("202024"), Color("3a5a3a")]
	var x := x0 + 40.0
	while x < x1 - 80:
		if g.randf() < 0.75:
			var cc: Color = cols[g.randi() % cols.size()]
			var body := _mat("pk_car%d" % cc.to_rgba32(), cc, 0.25, Color.BLACK, 0.0, 0.6)
			_box(Vector3(1.8, 0.8, 4.2), Vector3(x / S, 0.65, -5.0), body)
			_box(Vector3(1.6, 0.6, 2.2), Vector3(x / S, 1.35, -5.1), _mat("pk_glass", Color("0a0c10"), 0.1, Color.BLACK, 0.0, 0.5))
		_box(Vector3(0.1, 0.01, 4.5), Vector3(x / S + 1.3, 0.005, -5.0), _mat("pk_line", Color("d8d8d0"), 0.6))
		x += 42.0
	var lx := x0 + 80.0
	while lx < x1 - 40:
		_box(Vector3(2.0, 0.06, 0.12), Vector3(lx / S, 4.9, -3.5), _mat("sw_tube", Color("f0fff8"), 0.3, Color("e8fff0"), 5.0))
		if int(lx) % 3 != 0:
			_soft_omni(Vector3(lx / S, 4.4, -3.0), Color(0.85, 0.95, 1.0), 3.5, 8.0)
		lx += g.randf_range(160, 220)


## Серверна: ряди стійок з блимаючими смугами, кабельні лотки, холодне синє світло.
func _scene_server(x0: float, x1: float) -> void:
	var g := U.rng(int(x0) + 151)
	var dark := _mat("sv_rack", Color("101218"), 0.4, Color.BLACK, 0.0, 0.6)
	var steel := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
	_shell(x0, x1, _mat("sv_wall", Color("15181e"), 0.6), steel, 6.0, -6.0)
	var leds := [_mat("sv_led_b", Color("40a0ff"), 0.3, Color("3080ff"), 6.0), _mat("sv_led_g", Color("40ff90"), 0.3, Color("20ff70"), 6.0), _mat("sv_led_r", Color("ff4040"), 0.3, Color("ff2020"), 6.0)]
	for rz in [-3.4, -5.0]:
		var x := x0 + 40.0
		while x < x1 - 40:
			var n := g.randi_range(4, 8)
			for k in n:
				var rx := x / S + k * 0.75
				_box(Vector3(0.7, 4.0, 1.0), Vector3(rx, 2.0, rz), dark)
				for l in 7:
					if g.randf() < 0.6:
						_box(Vector3(g.randf_range(0.1, 0.5), 0.04, 0.02), Vector3(rx - 0.1, 0.6 + l * 0.5, rz + 0.51), leds[0 if g.randf() < 0.6 else (1 if g.randf() < 0.8 else 2)])
			x += n * 0.75 * S + g.randf_range(30, 60)
	var w := (x1 - x0) / S
	var cx := (x0 + x1) * 0.5 / S
	_box(Vector3(w, 0.15, 1.0), Vector3(cx, 5.0, -4.2), steel)
	var lx := x0 + 100.0
	while lx < x1 - 60:
		_soft_omni(Vector3(lx / S, 4.5, -2.0), Color(0.45, 0.65, 1.0), 4.0, 10.0)
		lx += g.randf_range(220, 300)


# ------------------------------------------------------------------ маршрут = предмети сцени
## Кожна перешкода маршруту — справжній предмет своєї сцени. Краї, за які можна вхопитись, —
## жовтою фарбою (як маркування паркуру в кінематографічних платформерах).
func _route_props() -> void:
	var paint := _mat("rt_paint", Color("f2c230"), 0.6, Color("f2c230"), 0.35)
	for pr in game.info.get("props", []):
		var r: Rect2 = pr[0]
		var kind: String = pr[1]
		var c := to3(r.get_center().x, r.get_center().y)
		var sz := Vector3(r.size.x / S, r.size.y / S, 2.4)
		var top := (FLOOR_Y - r.position.y) / S
		match kind:
			"none":
				pass   # предмет малює сам рівень
			"barrier":
				_box(sz, c, _tmat("rt_conc", "concrete", 2.0, Color(0.75, 0.75, 0.72), 0.9))
				_box(Vector3(sz.x + 0.01, 0.12, sz.z + 0.01), Vector3(c.x, top - 0.25, 0), _mat("cs_barrier", Color("e0b020"), 0.6))
			"crate":
				var n := maxi(1, int(round(r.size.x / 24.0)))
				var cw := sz.x / n
				var rows := maxi(1, int(round(r.size.y / 22.0)))
				var ch := sz.y / rows
				for i in n:
					for j in rows:
						var b := _box(Vector3(cw - 0.04, ch - 0.04, 1.6), Vector3(r.position.x / S + cw * (i + 0.5), ch * (j + 0.5), (i + j) % 2 * 0.3 - 0.15), _tmat("rt_crate", "wood", 1.0, Color(0.75, 0.6, 0.42), 0.9))
						b.rotation.y = deg_to_rad(((i * 7 + j * 3) % 5 - 2) * 1.5)
			"wall":
				if not game.info.get("street", true):   # підземелля: груба кам'яна кладка, без бетонної кромки
					_box(sz, c, _tmat("cat_stone", "brick", 3.2, Color(0.78, 0.68, 0.56), 1.0))
					continue
				_box(sz, c, _tmat("rt_brick", "brick", 2.0, Color(0.7, 0.62, 0.58), 0.9))
				_box(Vector3(sz.x + 0.1, 0.15, sz.z + 0.1), Vector3(c.x, top, 0), _tmat("rt_conc", "concrete", 2.0, Color(0.75, 0.75, 0.72), 0.9))
			"dumpster":
				_box(sz, c, _mat("rt_dump", Color("1f4a32"), 0.5, Color.BLACK, 0.0, 0.5))
				var lid := _box(Vector3(sz.x + 0.1, 0.08, sz.z + 0.1), Vector3(c.x, top + 0.05, 0), _mat("rt_lid", Color("101a14"), 0.6))
				lid.rotation.z = deg_to_rad(3)
			"shack":
				var sm: Material = [_tmat("sl_r1", "rust", 1.0, Color(0.8, 0.6, 0.5), 0.7, 0.4), _tmat("sl_r2", "metal", 1.0, Color(0.5, 0.6, 0.6), 0.6, 0.5)][int(r.position.x) % 2]
				_box(sz, c, sm)
				_box(Vector3(sz.x + 0.5, 0.08, sz.z + 0.4), Vector3(c.x, top + 0.04, 0), _tmat("sl_w", "wood", 1.0, Color(0.55, 0.45, 0.35), 0.9))
				_box(Vector3(0.7, 0.5, 0.05), Vector3(c.x, top * 0.55, 1.22), _mat("al_win", Color("ffd9a0"), 0.3, Color("ffcf8a"), 1.8))
			"train":
				_box(sz, c, _tmat("sw_train", "metal", 2.0, Color(0.6, 0.62, 0.66), 0.4, 0.6))
				var wx := 1.2
				while wx < sz.x - 1.0:
					_box(Vector3(1.4, 0.8, 0.05), Vector3(r.position.x / S + wx, top * 0.62, 1.22), _mat("tram_win", Color("ffd9a0"), 0.3, Color("ffcf8a"), 2.2))
					wx += 2.2
				_box(Vector3(sz.x - 0.4, 0.15, 0.6), Vector3(c.x, top + 0.08, 0), _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7))
				for ex in [0.6, sz.x - 0.6]:
					_cyl(0.35, 0.3, Vector3(r.position.x / S + ex, 0.35, 1.25), _mat("jy_tyre", Color("0e0e10"), 0.9), Vector3(90, 0, 0))
			"car", "pile":
				var cols := [Color("8a1e1e"), Color("1e3a6a"), Color("6a6a60"), Color("3a5a3a"), Color("5a3a24")]
				var rows := maxi(1, int(round(r.size.y / 20.0)))
				var ch := sz.y / rows
				for j in rows:
					var cc: Color = cols[(int(r.position.x) / 7 + j) % cols.size()]
					var body := _box(Vector3(sz.x, ch * 0.62, 1.9), Vector3(c.x, ch * j + ch * 0.36, 0), _tmat("rt_car%d" % cc.to_rgba32(), "rust" if kind == "pile" else "metal", 1.5, cc.lightened(0.35), 0.35, 0.5))
					_box(Vector3(sz.x * 0.55, ch * 0.36, 1.7), Vector3(c.x - sz.x * 0.05, ch * j + ch * 0.82, 0), _mat("pk_glass", Color("0a0c10"), 0.1, Color.BLACK, 0.0, 0.5))
					if kind == "pile":
						body.rotation_degrees = Vector3(0, 0, (j % 2 * 2 - 1) * 2.0)
			"ac":
				_box(sz, c, _tmat("dp_metal", "metal", 2.0, Color(0.55, 0.6, 0.65), 0.55, 0.5))
				_cyl(sz.y * 0.32, 0.05, Vector3(c.x, c.y, 1.22), _mat("rt_fan", Color("101214"), 0.5), Vector3(90, 0, 0))
			"pedestal":
				_box(sz, c, _tmat("pl_stone", "concrete", 3.0, Color(0.78, 0.76, 0.82), 0.8))
				_box(Vector3(sz.x + 0.3, 0.25, sz.z + 0.3), Vector3(c.x, top, 0), _tmat("pl_stone", "concrete", 3.0, Color(0.78, 0.76, 0.82), 0.8))
			"rack":
				_box(sz, c, _mat("sv_rack", Color("101218"), 0.4, Color.BLACK, 0.0, 0.6))
				for l in int(top / 0.45):
					_box(Vector3(sz.x * 0.6, 0.04, 0.02), Vector3(c.x, 0.4 + l * 0.45, 1.21), _mat("sv_led_b", Color("40a0ff"), 0.3, Color("3080ff"), 6.0))
			"vat":
				var vr := minf(sz.x, sz.z) * 0.5
				_cyl(vr, sz.y, c, _tmat("fc_vat", "metal", 2.0, Color(0.55, 0.58, 0.6), 0.4, 0.7))
				_box(Vector3(sz.x, 0.1, sz.z), Vector3(c.x, top, 0), _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7))
			"planter":
				_box(sz, c, _tmat("gh_bed", "wood", 1.0, Color(0.55, 0.42, 0.3), 0.9))
				var bx := 0.6
				while bx < sz.x:
					_ball(0.45, Vector3(r.position.x / S + bx, top + 0.25, -0.5), _mat("gh_leaf2", Color("3a8a3a"), 0.8))
					bx += 1.1
			"pipe":
				_cyl(sz.y * 0.5, sz.x, c, _tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4), Vector3(0, 0, 90))
				for ex in [r.position.x, r.end.x]:
					_box(Vector3(0.15, top, 0.15), Vector3(ex / S, top * 0.5, -1.0), _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7))
				_box(Vector3(sz.x, 0.06, 0.06), Vector3(c.x, (FLOOR_Y - r.end.y) / S - 0.05, 1.0), paint)   # «пригнись»
			"awning":
				var cl: Color = [Color("8a2a30"), Color("2a5a6a"), Color("7a6a2a")][int(r.position.x) % 3]
				var aw := _box(Vector3(sz.x, 0.1, sz.z), c, _mat("rt_awn%d" % cl.to_rgba32(), cl, 0.85))
				aw.rotation.x = deg_to_rad(-6)
				for ex in [r.position.x + 2, r.end.x - 2]:
					_box(Vector3(0.06, top, 0.06), Vector3(ex / S, top * 0.5, 1.1), _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7))
			_:   # grate / scaff — сталевий місток з поручнем
				var st := _mat("in_steel", Color("2a2c33"), 0.5, Color.BLACK, 0.0, 0.7)
				_box(Vector3(sz.x, sz.y, 1.8), c, _tmat("rt_grate", "chainlink", 0.6, Color(0.7, 0.7, 0.72), 0.4, 0.8) if kind == "grate" else _tmat("cs_plank", "wood", 1.0, Color(0.7, 0.6, 0.45), 0.9))
				_box(Vector3(sz.x, 0.05, 0.05), Vector3(c.x, top + 1.0, -0.9), st)
				var px := r.position.x + 2
				while px <= r.end.x:
					_box(Vector3(0.05, 1.0, 0.05), Vector3(px / S, top + 0.5, -0.9), st)
					_box(Vector3(0.07, top, 0.07), Vector3(px / S, top * 0.5, -0.85), st)
					px += 40.0
		# жовта фарба на краях, за які можна вхопитись
		if game.info.get("paint", true) and kind in ["crate", "wall", "shack", "train", "pile", "pedestal", "rack", "vat", "dumpster"] and r.size.y >= 30:
			_box(Vector3(sz.x, 0.1, 0.04), Vector3(c.x, top - 0.06, 1.23), paint)
			for ex in [r.position.x / S + 0.03, r.end.x / S - 0.03]:
				_box(Vector3(0.06, 0.5, 0.04), Vector3(ex, top - 0.3, 1.23), paint)


# ------------------------------------------------------------------ настрій сцени (кольорова глибина)
## Один ключовий колір на сцену. haze — повітряна перспектива: далекі шари світлішають і
## забарвлюються, ближні лишаються темними силуетами. glow — велике сяйво позаду (Backlight).
const MOODS := {
	"street":       {"haze": Color(0.32, 0.22, 0.16), "amb": Color("3a3440"), "glow": Color(1.0, 0.55, 0.25, 0.35)},
	"alley":        {"haze": Color(0.30, 0.12, 0.26), "amb": Color("3a2a40"), "glow": Color(1.0, 0.3, 0.7, 0.3)},
	"slums":        {"haze": Color(0.36, 0.18, 0.08), "amb": Color("40301e"), "glow": Color(1.0, 0.45, 0.12, 0.45)},
	"neon_strip":   {"haze": Color(0.34, 0.12, 0.30), "amb": Color("402a48"), "glow": Color(1.0, 0.25, 0.65, 0.45)},
	"market":       {"haze": Color(0.34, 0.16, 0.24), "amb": Color("40303c"), "glow": Color(1.0, 0.45, 0.55, 0.38)},
	"plaza":        {"haze": Color(0.20, 0.17, 0.32), "amb": Color("302c48"), "glow": Color(0.65, 0.5, 1.0, 0.4)},
	"subway":       {"haze": Color(0.12, 0.22, 0.24), "amb": Color("2c3a40"), "glow": Color(0.3, 0.8, 1.0, 0.2)},
	"construction": {"haze": Color(0.42, 0.22, 0.10), "amb": Color("4a3424"), "glow": Color(1.0, 0.5, 0.2, 0.6)},
	"interior":     {"haze": Color(0.26, 0.18, 0.10), "amb": Color("3a3024"), "glow": Color(1.0, 0.6, 0.3, 0.15)},
	"factory":      {"haze": Color(0.36, 0.16, 0.06), "amb": Color("3e2a1c"), "glow": Color(1.0, 0.4, 0.1, 0.2)},
	"tunnel":       {"haze": Color(0.10, 0.22, 0.14), "amb": Color("243a2c"), "glow": Color(0.3, 1.0, 0.5, 0.12)},
	"server":       {"haze": Color(0.08, 0.14, 0.30), "amb": Color("22304a"), "glow": Color(0.3, 0.55, 1.0, 0.15)},
	"parking":      {"haze": Color(0.16, 0.20, 0.24), "amb": Color("2e3640"), "glow": Color(0.6, 0.8, 1.0, 0.12)},
	"canal":        {"haze": Color(0.10, 0.20, 0.30), "amb": Color("26364a"), "glow": Color(0.3, 0.7, 1.0, 0.45)},
	"junkyard":     {"haze": Color(0.36, 0.20, 0.12), "amb": Color("40301e"), "glow": Color(1.0, 0.5, 0.25, 0.5)},
	"rooftop":      {"haze": Color(0.40, 0.16, 0.20), "amb": Color("4a2c34"), "glow": Color(1.0, 0.35, 0.35, 0.6)},
	"greenhouse":   {"haze": Color(0.26, 0.10, 0.30), "amb": Color("3a2444"), "glow": Color(0.85, 0.3, 1.0, 0.3)},
	"sewer":        {"haze": Color(0.3, 0.21, 0.13), "amb": Color("9a7656"), "glow": Color(1.0, 0.6, 0.3, 0.0)},
	"cistern":      {"haze": Color(0.12, 0.16, 0.2), "amb": Color("56687a"), "glow": Color(0.6, 0.7, 0.9, 0.0)},   # зал рівень будує сам (CisternHall)
	"ossuary":      {"haze": Color(0.2, 0.14, 0.09), "amb": Color("5a4a3a"), "glow": Color(1.0, 0.6, 0.3, 0.0)},   # зал рівень будує сам (OssuaryHall)
	"depot":        {"haze": Color(0.32, 0.22, 0.12), "amb": Color("3e3424"), "glow": Color(1.0, 0.65, 0.3, 0.4)},
}


## Настрій у точці x з плавним переходом ±150 px на межі сцен.
static func mood_at(g: Node, x: float) -> Dictionary:
	const BLEND := 150.0
	var m: Dictionary = MOODS.get(g.scene_name(x), MOODS.street)
	for sp in g.scenes:
		var bx: float = sp[0]
		if bx > 0.0 and absf(x - bx) < BLEND:
			var t := smoothstep(0.0, 1.0, (x - bx + BLEND) / (2.0 * BLEND))
			var a: Dictionary = MOODS.get(g.scene_name(bx - 1.0), MOODS.street)
			var b: Dictionary = MOODS.get(g.scene_name(bx + 1.0), MOODS.street)
			return {"haze": Color(a.haze).lerp(b.haze, t), "amb": Color(a.amb).lerp(b.amb, t), "glow": Color(a.glow).lerp(b.glow, t)}
	return m


## Передній план: темні силуети між камерою і героєм (бордюри, бур'ян, колони, поручні) — глибина кадру.
func _foreground() -> void:
	if game.scenes.is_empty():
		return
	var sil := _mat("fg_sil", Color("08080b"), 1.0)
	var g := U.rng(9091)
	var x := 0.0
	while x < game.world_w:
		var sc: String = game.scene_name(x)
		var X := x / S
		match sc:
			"slums", "junkyard", "construction", "greenhouse":
				for k in g.randi_range(3, 7):                                   # бур'ян / листя
					var h := g.randf_range(0.8, 2.2)
					var b := _box(Vector3(0.05, h, 0.05), Vector3(X + g.randf_range(-0.6, 0.6), h * 0.5 - 0.2, g.randf_range(3.0, 3.8)), sil)
					b.rotation.z = g.randf_range(-0.4, 0.4)
				if g.randf() < 0.3:
					_box(Vector3(g.randf_range(1.0, 2.2), 0.5, 0.8), Vector3(X, 0.3, 3.4), sil)
				x += g.randf_range(25, 60)
			"interior", "factory", "tunnel", "subway", "parking", "server":
				if g.randf() < 0.5:
					_box(Vector3(0.9, 14.0, 0.9), Vector3(X, 7.0, 3.6), sil)   # колона перед камерою
				else:
					_cyl(0.18, g.randf_range(3.0, 6.0), Vector3(X, 0.6, 3.2), sil, Vector3(0, 0, 90))
				x += g.randf_range(380, 620)
			"rooftop", "canal", "plaza":
				_box(Vector3(160.0 / S, 0.12, 0.12), Vector3(X + 80.0 / S, 1.0, 3.4), sil)   # поручень
				var px := 0.0
				while px < 160.0:
					_box(Vector3(0.07, 1.0, 0.07), Vector3(X + px / S, 0.5, 3.4), sil)
					px += 32.0
				x += 160.0
			_:
				if g.randf() < 0.35 and sc != "alley":                           # припаркована машина (у провулку не влізе)
					_box(Vector3(4.0, 0.9, 1.8), Vector3(X, 0.6, 3.6), sil)
					_box(Vector3(2.2, 0.6, 1.6), Vector3(X - 0.2, 1.35, 3.6), sil)
					x += g.randf_range(220, 380)
				else:
					_cyl(0.1, 1.1, Vector3(X, 0.55, 3.2), sil)                     # стовпчик
					x += g.randf_range(70, 140)

# ------------------------------------------------------------------ глибина кадру (як у Replaced)
## Реквізит між вулицею і тротуаром: бочки з вогнем (мерехтливе тепле світло) і ящики.
func _props() -> void:
	var g := U.rng(404)
	var rust := _tmat("barrel", "rust", 1.0, Color(1, 1, 1), 0.75, 0.3)
	var fire := _mat("fire", Color("ff9a40"), 0.5, Color("ff7a20"), 7.0)
	var crate_m := _tmat("crate", "wood", 1.0, Color(1, 1, 1), 0.9)
	var crate_m2 := _tmat("crate2", "metal", 1.0, Color(0.55, 0.85, 0.85), 0.7, 0.3)
	var x := 160.0 + g.randf_range(0, 80)
	while x < game.world_w - 60:
		if not _in_pit(x, 30):
			var z := g.randf_range(-7.5, -4.0)
			if g.randf() < 0.55:
				# бочка з вогнем
				var b := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.42
				cyl.bottom_radius = 0.42
				cyl.height = 1.1
				b.mesh = cyl
				b.material_override = rust
				b.position = Vector3(x / S, 0.55, z)
				add_child(b)
				_box(Vector3(0.62, 0.06, 0.62), Vector3(x / S, 1.1, z), fire)
				var ol := OmniLight3D.new()
				ol.light_color = Color(1.0, 0.55, 0.22)
				ol.light_energy = 2.6
				ol.omni_range = 7.0
				ol.light_volumetric_fog_energy = 2.5
				ol.shadow_enabled = true
				ol.position = Vector3(x / S, 1.6, z)
				add_child(ol)
				_fires.append({"light": ol, "base": 2.6, "ph": g.randf() * 50.0})
			else:
				# стос ящиків
				for k in g.randi_range(1, 3):
					var sz := g.randf_range(0.7, 1.1)
					var cm: Material = crate_m if g.randf() < 0.5 else crate_m2
					var c := _box(Vector3(sz, sz, sz), Vector3(x / S + g.randf_range(-0.4, 0.4), sz * 0.5 + k * 0.0, z + k * 0.9), cm)
					c.rotation_degrees.y = g.randf_range(-12, 12)
		x += g.randf_range(140, 260)


## Деталі вулиці (як щільне наповнення кадру в Replaced): графіті й плакати на опорах,
## бетонні блоки, сміттєві баки, мішки, конуси, сітка-рабиця. Усе — у глибині за площиною гри.
const GRAFFITI := ["graf_metis", "graf_shift", "graf_nograce", "graf_free", "graf_halo", "graf_fox"]


func _decal_tex(name: String) -> Texture2D:
	var path := "res://art/tex/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else null


## Декаль на вертикальну грань, що дивиться на камеру (+Z): розмір з текстури (32 тексел/м).
func _wall_decal(tex: Texture2D, center: Vector3, scale := 1.0, max_w := 99.0) -> void:
	if tex == null:
		return
	scale = minf(scale, max_w / (tex.get_width() / 32.0))   # не ширше за поверхню
	var d := Decal.new()
	d.texture_albedo = tex
	d.size = Vector3(tex.get_width() / 32.0 * scale, 0.8, tex.get_height() / 32.0 * scale)
	d.rotation_degrees.x = 90
	d.position = center
	d.normal_fade = 0.5
	add_child(d)


func _dressing() -> void:
	var g := U.rng(606)
	# графіті й плакати на опорах естакади (передня грань опори — z = -4.4)
	var px := 140.0
	var gi := 0
	while px < game.world_w:
		if not _in_gap(px):
			_wall_decal(_decal_tex(GRAFFITI[gi % GRAFFITI.size()]), Vector3(px / S, g.randf_range(1.0, 1.8), -4.4), 0.55, 1.1)
			if g.randf() < 0.6:
				_wall_decal(_decal_tex("poster_%d" % (1 + g.randi() % 2)), Vector3(px / S + g.randf_range(-0.25, 0.25), 3.2, -4.4))
			gi += 1
		px += 300
	var concrete := _tmat("concrete", "concrete", 2.0, Color(1.15, 1.12, 1.2), 0.9)
	var bin_m := _tmat("bin", "metal", 1.0, Color(0.5, 0.8, 0.6), 0.6, 0.4)
	var bag_m := _mat("bag", Color("0c0d10"), 0.25)
	var cone_m := _mat("cone", Color("d0581c"), 0.6)
	var fence := StandardMaterial3D.new()
	fence.albedo_texture = _decal_tex("chainlink")
	fence.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fence.cull_mode = BaseMaterial3D.CULL_DISABLED
	fence.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fence.metallic = 0.6
	fence.roughness = 0.5
	var post_m := _mat("fencepost", Color("2a2c33"), 0.6, Color.BLACK, 0.0, 0.5)
	var x := 60.0
	while x < game.world_w - 40:
		if _in_pit(x, 40):
			x += 60
			continue
		var kind := g.randi() % 5
		var dn: String = game.district_name(x)
		if dn == "substation":
			kind = 3 if g.randf() < 0.5 else 4          # підстанція: рабиця; решту дає _district_props
		elif dn != "residential":
			kind = 4                                    # ринок і склади мають свій реквізит
		match kind:
			0:   # бетонний блок із графіті
				var z := g.randf_range(-7.5, -6.0)
				_box(Vector3(2.0, 0.8, 0.5), Vector3(x / S, 0.4, z), concrete)
				if g.randf() < 0.7:
					_wall_decal(_decal_tex(GRAFFITI[g.randi() % GRAFFITI.size()]), Vector3(x / S, 0.45, z + 0.26), 0.6, 1.9)
			1:   # сміттєвий бак + мішки
				var z := g.randf_range(-8.0, -6.5)
				var b := _box(Vector3(1.8, 1.1, 1.0), Vector3(x / S, 0.55, z), bin_m)
				var lid := _box(Vector3(1.85, 0.08, 1.05), Vector3(x / S, 1.14, z - 0.05), bin_m)
				lid.rotation_degrees.x = -12
				b.rotation_degrees.y = g.randf_range(-6, 6)
				for k in g.randi_range(2, 4):
					var bag := MeshInstance3D.new()
					var sm := SphereMesh.new()
					sm.radius = 0.32
					sm.height = 0.5
					bag.mesh = sm
					bag.material_override = bag_m
					bag.position = Vector3(x / S + 1.1 + k * 0.45, 0.22, z + g.randf_range(-0.2, 0.5))
					bag.scale = Vector3(1.0, g.randf_range(0.8, 1.2), 0.9)
					add_child(bag)
			2:   # конуси
				for k in g.randi_range(1, 3):
					var cn := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.03
					cm.bottom_radius = 0.17
					cm.height = 0.55
					cn.mesh = cm
					cn.material_override = cone_m
					cn.position = Vector3(x / S + k * 0.7, 0.28, g.randf_range(-4.5, -2.5))
					add_child(cn)
			3:   # секція сітки-рабиці зі стовпчиками
				var z := -8.6
				var q := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(4.0, 2.0)
				q.mesh = qm
				q.material_override = fence
				fence.uv1_scale = Vector3(4.0, 2.0, 1.0)
				q.position = Vector3(x / S, 1.0, z)
				add_child(q)
				for ex in [-2.0, 2.0]:
					_box(Vector3(0.07, 2.1, 0.07), Vector3(x / S + ex, 1.05, z), post_m)
			_:
				pass
		x += g.randf_range(110, 220)


## Світло дронів-сканерів — справжній 3D-прожектор із тінями: укриття закривають світло фізично,
## за ними тінь. М'який: без видимого конуса в тумані, розмиті краї плями (правило «жодних різких променів»).
func _scanner_lights() -> void:
	for sc in game.scanners:
		# точкове світло (не прожектор): у конуса завжди є різка межа на поверхнях — тут її немає,
		# світло плавно згасає в усі боки; тіні від укриттів лишаються
		var sl := OmniLight3D.new()
		sl.omni_range = 7.5
		sl.omni_attenuation = 2.2
		sl.shadow_enabled = true
		sl.shadow_blur = 3.0
		sl.light_volumetric_fog_energy = 0.0
		add_child(sl)
		_scan_lights.append([sc, sl])


func _update_scanner_lights() -> void:
	for pair in _scan_lights:
		var sc = pair[0]
		var sl: OmniLight3D = pair[1]
		sl.visible = sc.active()
		var d: Vector2 = sc.drone_pos()
		sl.position = to3(d.x, d.y + 6.0, 0.2)
		match sc.phase:
			Scanner.WARN:
				sl.light_color = Color(1.0, 0.8, 0.3)
				sl.light_energy = 7.0
			Scanner.SCAN:
				sl.light_color = Color(1.0, 0.22, 0.25)
				sl.light_energy = 11.0
			_:
				sl.light_color = Color(1.0, 0.45, 0.45)
				sl.light_energy = 2.5


## Укриття від дрона-сканера: низькі бетонні блоки з жовто-чорною смугою на площині гри.
func _covers() -> void:
	var concrete := _tmat("concrete", "concrete", 2.0, Color(1.15, 1.12, 1.2), 0.9)
	var stripe := _mat("cover_stripe", Color("c9a020"), 0.6)
	var dark := _mat("cover_dark", Color("15141a"), 0.6)
	for cv: Rect2 in game.covers:
		_box2d(cv, -0.8, 0.8, concrete)
		var top := Rect2(cv.position.x, cv.position.y + 3, cv.size.x, 3)
		var n := int(cv.size.x / 6)
		for k in n:   # жовто-чорна смуга «укриття»
			_box2d(Rect2(cv.position.x + k * 6, top.position.y, 6, 3), 0.79, 0.82, stripe if k % 2 == 0 else dark)


## Реквізит кварталів: нічний ринок (ятки з тентами, гірлянди, ліхтарики),
## церковна підстанція (трансформатори-реліквари з ізоляторами й маячками), склади (палети, ящики, контейнери).
func _district_props() -> void:
	var g := U.rng(707)
	var wood := _tmat("crate", "wood", 1.0, Color(1, 1, 1), 0.9)
	var metal := _tmat("dp_metal", "metal", 2.0, Color(0.55, 0.6, 0.65), 0.55, 0.5)
	var gold := _mat("dp_gold", Color("b08a3a"), 0.35, Color("6a4a10"), 0.6, 0.8)
	var awnings := [Color("8a2a4a"), Color("1f6a6a"), Color("7a5a1a"), Color("3a2a6a")]
	var bulbs := [Color("ff6ab0"), Color("40e0d0"), Color("ffcf6a"), Color("ff7040")]
	var x := 40.0
	while x < game.world_w - 40:
		var dn: String = game.district_name(x)
		if _in_pit(x, 50):
			x += 60
			continue
		var z := g.randf_range(-7.8, -5.5)
		match dn:
			"market":   # ятка: прилавок, тент, гірлянда і тепле світло
				var aw: Color = awnings[g.randi() % awnings.size()]
				_box(Vector3(2.4, 0.9, 1.0), Vector3(x / S, 0.45, z), wood)
				for ex in [-1.1, 1.1]:
					_box(Vector3(0.08, 2.4, 0.08), Vector3(x / S + ex, 1.2, z + 0.45), metal)
				var awn := _box(Vector3(2.7, 0.08, 1.5), Vector3(x / S, 2.45, z + 0.35), _mat("awn%d" % aw.to_rgba32(), aw, 0.8))
				awn.rotation_degrees.x = -14
				for k in 7:   # гірлянда
					var bc: Color = bulbs[(k + int(x)) % bulbs.size()]
					_box(Vector3(0.09, 0.09, 0.09), Vector3(x / S - 1.2 + k * 0.4, 2.2 - 0.12 * sin(k / 6.0 * PI), z + 1.05), _mat("bulb%d" % bc.to_rgba32(), bc, 0.4, bc, 5.0))
				var ol := OmniLight3D.new()
				ol.light_color = bulbs[g.randi() % bulbs.size()]
				ol.light_energy = 1.8
				ol.omni_range = 5.5
				ol.light_volumetric_fog_energy = 1.5
				ol.position = Vector3(x / S, 2.0, z + 1.4)
				add_child(ol)
				x += g.randf_range(150, 210)
			"substation":   # трансформатор-реліквар: корпус, золото, ізолятори, червоний маячок
				_box(Vector3(1.8, 1.9, 1.3), Vector3(x / S, 0.95, z), metal)
				_box(Vector3(1.86, 0.1, 1.36), Vector3(x / S, 1.5, z), gold)
				_box(Vector3(1.86, 0.1, 1.36), Vector3(x / S, 0.4, z), gold)
				for k in 3:
					_pole(0.07, 0.6, Vector3(x / S - 0.55 + k * 0.55, 2.2, z), _mat("insul", Color("c8c0a8"), 0.3))
				_box(Vector3(0.14, 0.14, 0.14), Vector3(x / S + 0.7, 2.0, z + 0.5), _mat("beacon", Color("ff2020"), 0.4, Color("ff2020"), 6.0))
				var bl := OmniLight3D.new()
				bl.light_color = Color(1, 0.15, 0.1)
				bl.light_energy = 1.4
				bl.omni_range = 4.0
				bl.position = Vector3(x / S + 0.7, 2.1, z + 0.8)
				add_child(bl)
				_fires.append({"light": bl, "base": 1.4, "ph": g.randf() * 50.0})   # маячок блимає (як вогонь)
				x += g.randf_range(170, 240)
			"warehouse":   # палети, стоси ящиків, контейнер
				if g.randf() < 0.35:
					_box(Vector3(6.0, 2.6, 2.4), Vector3(x / S, 1.3, -8.4), _tmat("dp_cont", "metal", 2.0, Color(0.35, 0.55, 0.75), 0.55, 0.35))
					x += 220
				else:
					for k in g.randi_range(2, 4):
						_box(Vector3(1.2, 0.14, 1.0), Vector3(x / S + g.randf_range(-0.1, 0.1), 0.07 + k * 0.15, z), wood)
					for k in g.randi_range(1, 3):
						var sz := g.randf_range(0.8, 1.1)
						_box(Vector3(sz, sz, sz), Vector3(x / S + 1.5, sz * 0.5 + k * sz, z + 0.2), wood)
					x += g.randf_range(120, 190)
			_:
				x += 80


## Стовпи електромережі з дротами, що провисають (ланцюгова лінія), — як у кадрах Replaced.
func _power_lines() -> void:
	var wood := _tmat("utilpole", "pole_wood", 1.0, Color(1, 1, 1), 0.85, 0.0, 2.0)
	var wire := _mat("wire", Color("08080a"), 0.6)
	var z := -9.6
	var poles := []
	var x := 90.0
	while x < game.world_w + 200:
		if not _scene(x) in ROOFED_SCENES:   # під дахом ЛЕП немає
			poles.append(x / S)
		x += 380.0
	for pxm in poles:
		_pole(0.17, 10.0, Vector3(pxm, 5.0, z), wood)
		_box(Vector3(2.2, 0.18, 0.18), Vector3(pxm, 9.3, z), wood)
	for i in range(poles.size() - 1):
		var a: float = poles[i]
		var b: float = poles[i + 1]
		for off in [-0.9, 0.0, 0.9]:
			var seg := 14
			var prev := Vector3(a + off, 9.4, z)
			for k in range(1, seg + 1):
				var t := float(k) / seg
				var sag := 1.4 * 4.0 * t * (1.0 - t)
				var cur := Vector3(lerpf(a, b, t) + off, 9.4 - sag, z)
				var mid := (prev + cur) * 0.5
				var ln := prev.distance_to(cur)
				var w := _box(Vector3(ln, 0.035, 0.035), mid, wire)
				w.rotation.z = atan2(cur.y - prev.y, cur.x - prev.x)
				w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				prev = cur


## Калюжі (як у Replaced — SSR по мокрому асфальту): декалі неправильної форми, що
## знижують шорсткість майже до нуля й темнять асфальт. У них віддзеркалюються ліхтарі,
## вогонь, опори. Найбільше — під ліхтарями й біля вогнищ, де відблиски найкрасивіші.
func _puddles() -> void:
	var texs := []
	for v in 3:
		texs.append(_puddle_tex(v))
	var orm := Image.create(4, 4, false, Image.FORMAT_RGB8)
	orm.fill(Color(1.0, 0.03, 0.0))   # AO=1, шорсткість ≈0, метал 0
	var orm_t := ImageTexture.create_from_image(orm)
	var g := U.rng(88)
	var spots := []
	for lx in game.lamps_list:
		if game.lamp_ground(lx) >= FLOOR_Y:
			spots.append([lx - 8 + g.randf_range(-30, 30), g.randf_range(-1.5, 2.5), 1.4])
			spots.append([lx - 8 + g.randf_range(-70, 70), g.randf_range(-4.0, 0.0), 1.0])
	for f in _fires:
		var fp: Vector3 = f.light.position
		spots.append([fp.x * S + g.randf_range(-20, 20), fp.z + 2.0, 0.9])
	for i in int(game.world_w / 260):
		spots.append([g.randf_range(0, game.world_w), g.randf_range(-6.0, 2.5), 0.8])
	for sp in spots:
		var x: float = sp[0]
		if _in_pit(x, 40) or x < 0 or x > game.world_w:
			continue
		var k: float = sp[2]
		var d := Decal.new()
		d.texture_albedo = texs[g.randi() % texs.size()]
		d.texture_orm = orm_t
		d.size = Vector3(g.randf_range(3.0, 5.5) * k, 0.6, g.randf_range(1.6, 3.0) * k)
		d.position = Vector3(x / S, 0.1, sp[1])
		d.rotation_degrees.y = g.randf_range(-15, 15)
		d.normal_fade = 0.3
		add_child(d)


## Маска калюжі: шум × радіальне згасання → рвані краї, темна мокра пляма.
func _puddle_tex(seed_i: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 31 + seed_i * 17
	n.frequency = 0.045
	n.fractal_octaves = 3
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var dx := (x - sz * 0.5) / (sz * 0.5)
			var dy := (y - sz * 0.5) / (sz * 0.5)
			var r := sqrt(dx * dx + dy * dy)
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5 - r * 0.9
			var a := clampf((v - 0.05) * 6.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.03, 0.035, 0.05, a * 0.9))
	return ImageTexture.create_from_image(img)


## Бруд і патьоки: процедурні декалі на опорах естакади та плями на асфальті.
func _grime() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.05, 0.04, 0.03, 0.0))
	ramp.set_color(1, Color(0.06, 0.05, 0.04, 0.85))
	ramp.add_point(0.55, Color(0.07, 0.06, 0.05, 0.0))
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 256
	tex.noise = noise
	tex.color_ramp = ramp
	tex.seamless = true
	var stain := NoiseTexture2D.new()
	stain.width = 128
	stain.height = 128
	stain.noise = noise
	stain.color_ramp = ramp
	var g := U.rng(505)
	# патьоки на опорах (проєкція вздовж -Z, на передню грань)
	var px := 140.0
	while px < game.world_w:
		if not _in_gap(px):
			var d := Decal.new()
			d.texture_albedo = tex
			d.size = Vector3(1.6, 1.0, 14.0)
			d.rotation_degrees.x = 90
			d.position = Vector3(px / S, 7.0, -5.0 + 0.9)
			d.upper_fade = 0.2
			d.lower_fade = 0.2
			add_child(d)
		px += 300
	# плями на асфальті
	for i in int(game.world_w / 90):
		var x := g.randf_range(0, game.world_w)
		if _in_pit(x, 30):
			continue
		var d := Decal.new()
		d.texture_albedo = stain
		var w := g.randf_range(2.0, 5.0)
		d.size = Vector3(w, 1.0, g.randf_range(1.5, 4.0))
		d.position = Vector3(x / S, 0.2, g.randf_range(-8.0, 3.0))
		d.rotation_degrees.y = g.randf_range(0, 180)
		add_child(d)


## Туман біля землі (стелиться вулицею) і м'які «кулі» туману довкола ліхтарів —
## їх підсвічує світло, і виходить ніжне сяйво без прямих променів.
func _fog_volumes() -> void:
	var ground := FogVolume.new()
	ground.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	ground.size = Vector3(game.world_w / S + 80, 3.0, 16.0)
	ground.position = Vector3(game.world_w / S / 2, 0.6, -2.0)
	var gm := FogMaterial.new()
	gm.density = 0.07
	gm.albedo = Color(0.62, 0.68, 0.76)
	gm.height_falloff = 1.6
	gm.edge_fade = 0.6
	ground.material = gm
	add_child(ground)
	var lm := FogMaterial.new()
	lm.density = 0.06
	lm.albedo = Color(0.8, 0.78, 0.74)
	lm.edge_fade = 1.0
	for lx in game.lamps_list:
		var f := FogVolume.new()
		f.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		f.size = Vector3(5.0, 5.5, 5.0)
		f.position = to3(lx - 8, game.lamp_head(lx) + 40, -2.8)   # туман за стовпом
		f.material = lm
		add_child(f)


# ------------------------------------------------------------------ оновлення
func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_update_scanner_lights()
	for f in _fires:   # живий вогонь: кілька накладених синусоїд
		var k: float = 0.75 + 0.15 * sin(t * 9.0 + f.ph) + 0.1 * sin(t * 23.0 + f.ph * 1.7)
		f.light.light_energy = f.base * k
		if f.has("flame"):
			f.flame.scale = Vector3(1.0, 0.6 + 0.5 * k, 1.0)
			f.flame.rotation.z = 0.12 * sin(t * 5.0 + f.ph)
	var span: float = game.world_w / S + 20
	for p in _people:
		var n: Node3D = p.n
		n.position.x += p.v * delta
		if n.position.x > span:
			n.position.x = -10
		elif n.position.x < -10:
			n.position.x = span
		var sw := sin(t * 6.0 + p.ph) * 0.25
		p.l1.rotation.x = sw
		p.l2.rotation.x = -sw
	for c in _cars:
		var n: Node3D = c.n
		n.position.x += c.v * delta
		if n.position.x > span + 10:
			n.position.x = -15
		elif n.position.x < -15:
			n.position.x = span + 10
	for d in _drones:
		var n: Node3D = d.n
		n.position.x = fposmod(n.position.x + d.v * delta + 10, span + 20) - 10
		n.position.y = d.y + sin(t * 0.8 + d.ph) * 0.4
		d.light.rotation_degrees = Vector3(-90 + sin(t * 0.5 + d.ph) * 25, 0, 0)
	# мерехтіння неону (і збій неону від «наслідків»)
	for l in _signs:
		var k: float = game.director.neon_mult(t, l.get_meta("ph", 0.0)) if game.director else 1.0
		l.visible = k > 0.5 or fmod(t * 7.0, 1.0) > 0.5
	_flash = maxf(0.0, _flash - delta * 3.0)
	moon.light_energy = 0.25 + _flash * 2.2


## Погода від «режисера наслідків».
func set_weather(fog_mult: float, storm: bool, acid: bool, flash: float) -> void:
	if env == null:
		return
	# квартал під камерою: підсвітка й колір туману плавно перетікають між районами
	var cx: float = game.cams[0].get_screen_center_position().x if game.cams.size() > 0 else 0.0
	env.ambient_light_color = game.district_blend(cx, "amb")
	env.volumetric_fog_density = 0.032 * fog_mult * (1.4 if storm else 1.0)
	env.volumetric_fog_albedo = Color(0.55, 0.85, 0.4) if acid else game.district_blend(cx, "fog")
	env.ambient_light_energy = 0.18 if storm else 0.26
	if not game.scenes.is_empty():   # рівні зі сценами: настрій сцени й повітряна перспектива
		var md := mood_at(game, cx)
		env.ambient_light_color = md.amb
		env.ambient_light_energy = 0.3 if storm else 0.55
		env.fog_light_color = md.haze
		env.fog_density = 0.024 * fog_mult
		if not acid:
			env.volumetric_fog_albedo = Color(md.haze).lightened(0.45)
	_flash = maxf(_flash, flash)
