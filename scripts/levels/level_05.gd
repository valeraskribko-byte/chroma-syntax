extends RefCounted
## РІВЕНЬ 05 · ЯРУС 1 «ТЮРМА» — початок гри (ескіз: art/source/concept/prison_*.png).
## Рейн прокидається біля камер: у сусідній — брат Овен (діалог), у відчиненій камері сестри — її
## електричний слід-записка. Сестру потягли ліворуч, але там замкнені ґрати → люк у підлозі («параша»)
## → драбиною в підвал → стрибок у каналізацію (багнюка сповільнює; згори ллються відходи, світло — лише
## крізь ґрати з вулиці) → драбина на уступ → паркур над стоком → вихід.

const W := 2600.0
const MANHOLE := Vector2(1990.0, 2030.0)   # водоскид: ґрата в підлозі над колектором — униз, у «Труби», коли відкрито вентилем
const VALVE_X := 1952.0                    # вентиль водоскиду на стіні
# ПОТІП: вилазиш драбиною з води на уступ — позаду проривається шлюз; хвиля котиться трохи повільніше за біг.
# Встигни до вентиля й у колектор — або накриє з головою (і погоня почнеться знову з уступу).
const FLOOD_X0 := 1180.0       # звідки йде вода (прорваний шлюз у басейні)
const FLOOD_SPEED := 82.0      # px/с: біг — 128, крок — 74 (кроком не встигнеш)
const FLOOD_DELAY := 1.3       # с від прориву до руху хвилі — встигнути зрозуміти й побігти
const FLOOD_LEVEL := 138.0     # поверхня за фронтом (вище за голову на уступі)
const FLOOD_SLOPE := 64.0      # довжина схилу перед фронтом (там мілко)
const TUNNEL_TOP := 106.0                  # стеля службового тунелю
const UP := 100.0          # поверх із камерами (ліворуч, на підвищенні)
const BASE := 185.0        # підлога нижнього ряду камер (висота ярусу як у верхнього)
const SEWER := 240.0       # дно каналізації
const MUD_TOP := 229.0     # поверхня багнюки — по коліна (рівень 3D-підлоги)
const MUD := Vector2(560, 1280)
const CELLS := [90.0, 210.0, 330.0]   # камера Рейна (відчинена), брата (замкнена), сестри (відчинена)
const HATCH := Rect2(400, 100, 22, 16)
const LOW_CELLS := [90.0, 210.0, 330.0]   # нижній ряд — точно під верхнім: у 210 — в'язень, у 330 — кістяк
const LOW_TOP := UP + 16.0  # стеля нижнього ярусу (низ перекриття)
const DOOR_W := 34.0       # арочний прохід камери (≈2.1 м), як у середньовічній в'язниці
const DOOR_H := 34.0       # висота прямої частини до початку арки
const PIPES := [865.0, 1165.0]            # труби з відходами — ллються в басейн
const WINDOWS := [715.0, 1015.0]          # ґратчасті вікна на вулицю — основне світло каналізації
const DRAINS := [715.0, 1015.0]           # зливи в задній стіні біля води

var talked := false
var prisoner_talked := false
var note_read := false
var hatch_open := false
var _hatch_body: StaticBody2D
var _layer: Node2D
var _front: Node2D
var _sub: Node2D             # шар без затемнення: пікселі 3D-води поверх ніг героя
var _built3d := false
var _hint := {}
var _t := 0.0
var _hatch3d: Node3D            # ґратчаста кришка люка (3D), відчиняється на завісі
var _trace_light: OmniLight3D   # електричний слід сестри — м'яке мерехтливе сяйво
var _low_k := 0.0           # 0 — нижній ярус схований темрявою, 1 — відкритий (хтось спустився)
var _g
var O := Vector2.ZERO        # зсув частини в складеному рівні (рівень 9: увесь ярус 1 — одна карта)
var drain_open := false     # вентиль повернуто: ґрата впала, стік іде в колектор
var _grate_body: StaticBody2D
var _grate3d: Node3D
var _wheel3d: Node3D
var _fall3d: Node3D         # водоспад у колектор (видно, коли відкрито)
var _wheel_t := 0.0
var flood_t := -1.0          # ≥ 0 — потоп триває (с від прориву)
var flood_front := FLOOD_X0
var flood_done := false      # пройшов — потопу більше нема
var _flood_cool := 0.0       # пауза після відродження, перш ніж прорве знову
var _flood_body: MeshInstance3D
var _flood_crest: MeshInstance3D
var _flood_top: MeshInstance3D
var _flood_wedge: MeshInstance3D
var _spray_t := 0.0
var pack := RatPack.new()      # щури в бічному тупику за люком
var dead := DeadEnd.new(W, 170.0, TUNNEL_TOP, "l5.dead", "rubble")


func info() -> Dictionary:
	var props := [
		[Rect2(0, UP, 400, 16), "wall"], [Rect2(422, UP, 48, 16), "wall"],      # поверх із камерами (отвір під люк)
		[Rect2(470, 20, 14, UP - 4), "none"],                                    # стіна тюрми (видима як колона) — далі лише через люк
		[Rect2(0, BASE, 560, 110), "wall"],                                      # підлога нижнього ряду камер і сходинка під люком
		[Rect2(MUD.x, SEWER, MUD.y - MUD.x + 20, 8), "wall"],                    # дно басейну
		[Rect2(1300, 170, 200, 100), "wall"],                                    # уступ праворуч
		[Rect2(1550, 150, 60, 8), "grate"], [Rect2(1650, 125, 50, 8), "grate"], [Rect2(1745, 140, 50, 8), "grate"],
		[Rect2(1820, 170, MANHOLE.x - 1820, 100), "wall"],                       # уступ виходу
		[Rect2(MANHOLE.y, 170, W - MANHOLE.y, 100), "wall"],                     # службовий тунель за люком (тупик)
		[Rect2(1940, 20, W - 1940, TUNNEL_TOP - 20), "wall"],                    # низька стеля тунелю
	]
	var solids := [Rect2(-20, 0, 20, 270), Rect2(W, 0, 20, 270), Rect2(0, 0, W, 20)]
	for pr in props:
		solids.append(pr[0])
	return {
		"n": 5,
		"title": "l5.title",
		"street": false,
		"paint": false,   # середньовіччя — без жовтої паркур-фарби
		"world_w": W,
		"solids": solids,
		"props": props,
		"ladders": [Rect2(400, UP - 6, 22, BASE - UP + 6), Rect2(1278, 162, 22, SEWER - 162)],
		"lamps": [],
		"neon": [],
		"gaps": [],
		"checkpoints": [Vector2(150, UP), Vector2(1360, 170), Vector2(1860, 170)],
		"exit_rect": Rect2(MANHOLE.x + 2, 180, MANHOLE.y - MANHOLE.x - 4, 90),   # зістрибнув у люк (глибше краю) = спуск у «Труби»
		"walk_exit": true,     # без дверей «ВИХІД»
		"col_torches": false,  # у каналізації світло з вуличних вікон, не смолоскипи
		"districts": ["substation", "warehouse"],
		"scenes": [[0.0, "sewer"]],
		"zones": [
			{"x": 0.0, "title": "l5.zone1", "sub": "l5.zone1_sub"},
			{"x": 560.0, "title": "l5.zone2", "sub": "l5.zone2_sub"},
		],
		"kiosks": [],
		"covers": [],
		"unlock_vector": false,
		"unlock_not": false,
		"win_next": "l5.win_next",
	}


func story_lines(id: String) -> Array:
	match id:
		"l5.brother":
			return [["brother", "dlg.l5.b1"], ["brother", "dlg.l5.b2"], ["brother", "dlg.l5.b3"], ["rein", "dlg.l5.r1"]]
		"l5.note":
			return [["lira_voice", "dlg.l5.n1"], ["lira_voice", "dlg.l5.n2"], ["lira_voice", "dlg.l5.n3"]]
		"l5.hatch":
			return [["rein", "dlg.l5.h1"]]
		"l5.dead":
			return [["rein", "dlg.l5.m1"], ["rein", "dlg.l5.m2"]]
		"l5.prisoner":
			return [["prisoner", "dlg.l5.p1"], ["prisoner", "dlg.l5.p2"], ["rein", "dlg.l5.p3"]]
	return []


func build(g) -> void:
	_g = g
	_grate_body = StaticBody2D.new()   # ґрата водоскиду: поки вентиль не повернуто — по ній ходять
	var gcs := CollisionShape2D.new()
	var grs := RectangleShape2D.new()
	grs.size = Vector2(MANHOLE.y - MANHOLE.x, 4)
	gcs.shape = grs
	gcs.position = Vector2((MANHOLE.y - MANHOLE.x) * 0.5, 2)
	_grate_body.add_child(gcs)
	_grate_body.position = Vector2(MANHOLE.x, 168)
	g.world.add_child(_grate_body)
	pack.bite_key = "l6.bitten"
	for rx in [2180.0, 2330.0, 2470.0]:
		pack.spawn(rx, 170.0, MANHOLE.y + 30.0, W - 50.0)
	_hatch_body = StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = HATCH.size
	cs.shape = rs
	cs.position = HATCH.size * 0.5
	_hatch_body.add_child(cs)
	_hatch_body.position = HATCH.position
	g.world.add_child(_hatch_body)
	_layer = Node2D.new()
	_layer.z_index = 3
	g.world.add_child(_layer)
	_layer.draw.connect(_draw_back.bind(_layer))
	_front = Node2D.new()
	_front.z_index = 6          # багнюка й ґрати — поверх героя
	g.world.add_child(_front)
	_front.draw.connect(_draw_front.bind(_front))
	var sl := CanvasLayer.new()   # поза CanvasModulate — пікселі 3D-води лягають у тому ж тоні
	sl.layer = 1
	sl.follow_viewport_enabled = true
	g.svs[0].add_child(sl)
	_sub = Node2D.new()
	_sub.position = O   # шар поза світом — зсув частини вручну
	sl.add_child(_sub)
	_sub.draw.connect(_draw_submerged.bind(_sub))


func _build_3d(e) -> void:
	var S: float = Env3D.S
	var iron = e._mat("l5_iron", Color("1c1c22"), 0.5, Color.BLACK, 0.0, 0.8)
	var stone = e._tmat("l5_stone", "brick", 2.0, Color(0.62, 0.58, 0.54), 0.95)
	# камери — як у середньовічній в'язниці: кам'яна стіна з арочними дверними прорізами, обрамленими
	# клинчастими блоками; у прорізі — кована ґратчаста хвіртка за формою арки; за нею темна ніша
	var frame = e._tmat("cat_block", "brick", 2.0, Color(0.72, 0.64, 0.54), 1.0)
	var wallm = e._tmat("cat_stone", "brick", 3.2, Color(0.78, 0.68, 0.56), 1.0)
	_cell_row(e, CELLS, UP, DOOR_H, 20.0, 470.0, [1])
	_cell_row(e, LOW_CELLS, BASE, DOOR_H, LOW_TOP, 470.0, [1, 2])
	_low_figures(e)
	# люк у підлозі: ґратчаста кришка на завісі біля лівого краю отвору
	_hatch3d = Node3D.new()
	_hatch3d.position = Env3D.to3(HATCH.position.x, UP - 0.5, 0.0)
	e.add_child(_hatch3d)
	var hw: float = HATCH.size.x / S
	e._box(Vector3(hw, 0.08, 2.2), Vector3(hw * 0.5, 0, 0), e._mat("l5_hatch", Color("2a2a30"), 0.5, Color.BLACK, 0.0, 0.7), _hatch3d)
	for k in 5:
		e._box(Vector3(0.06, 0.1, 2.2), Vector3(0.15 + k * (hw - 0.3) / 4.0, 0.02, 0), iron, _hatch3d)
	# слід сестри: обпалена пляма на стіні її камери, що ледь світиться блакитним
	var sx: float = CELLS[2]
	var mark = e._cyl(0.32, 0.02, Env3D.to3(sx, 70, -3.76), e._mat("l5_trace", Color("1a3a44"), 0.4, Color(0.3, 0.8, 0.95), 0.5), Vector3(90, 0, 0))
	mark.scale = Vector3(1.0, 1.0, 0.7)
	_trace_light = OmniLight3D.new()
	_trace_light.light_color = Color(0.45, 0.9, 1.0)
	_trace_light.omni_range = 3.0
	_trace_light.omni_attenuation = 1.4
	_trace_light.light_volumetric_fog_energy = 0.6
	_trace_light.position = Env3D.to3(sx, 70, -3.3)
	e.add_child(_trace_light)
	# брат Овен — справжній спрайт (art/sprites/oven, кадр присіду) у 3D: сидить у глибині камери, за ґратами
	var bro := Sprite3D.new()
	bro.texture = load("res://art/sprites/oven/misc.png")
	bro.region_enabled = true
	bro.region_rect = Rect2(0, 0, 54, 53)
	bro.flip_h = true                         # обличчям до камери Рейна
	bro.pixel_size = 1.0 / (2.0 * S)          # спрайт у 2× щільності світу
	bro.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bro.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD   # напівпрозоре в цьому 3D-шарі зникає
	bro.modulate = Color(0.78, 0.68, 0.58)   # теплий напівморок камери; без 3D-затінення — спрайт лишається читабельним
	bro.position = Env3D.to3(CELLS[1] + 4, UP - 13.25, -2.3)
	e.add_child(bro)
	# товста кам'яна колона там, де закінчується тюремний блок (а не тонкий «обріз»)
	e._box(Vector3(2.0, 16.0, 2.6), Env3D.to3(478, 100, -1.4), wallm)
	# замкнені ґрати ліворуч (туди потягли сестру)
	for k in 6:
		e._box(Vector3(0.08, (UP - 22) / S, 0.08), Env3D.to3(14 + k * 5, (UP + 22) * 0.5, -0.4 + k * 0.25), iron)
	# смолоскипи між камерами (на висоті руки) + кабелі під стелею
	for x in [30.0, 150.0, 270.0, 390.0]:
		e.torch(Env3D.to3(x, UP - 36, -0.95), 6.0, 9.0)
	for x in [30.0, 150.0, 270.0, 450.0]:   # нижній ряд — такі самі (біля драбини — правіше)
		e.torch(Env3D.to3(x, BASE - 36, -0.95), 6.0, 9.0)
	for k in 3:
		e._box(Vector3(W / S, 0.05, 0.05), Env3D.to3(W * 0.5, 26 + k * 3, -2.0 - k * 0.3), e._mat("wire", Color("08080a"), 0.6))
	# підлоги ярусів доходять до стіни з камерами (без щілини між перекриттям і стіною)
	for r: Rect2 in [Rect2(0, UP, 400, 16), Rect2(422, UP, 48, 16), Rect2(0, BASE, 470, 8)]:
		e._box2d(r, -2.6, -1.15, wallm)
	# каналізація: басейн, що повільно тече до зливів
	var wm := ShaderMaterial.new()   # темне каламутне дзеркало, як у цистерні (shaders/water.gdshader)
	wm.shader = preload("res://shaders/water.gdshader")
	wm.render_priority = 1   # після outline3d — інакше він затирає воду
	wm.set_shader_parameter("deep_color", Color(0.018, 0.02, 0.012))
	wm.set_shader_parameter("shallow_tint", Color(0.12, 0.12, 0.07))
	wm.set_shader_parameter("absorption", 6.0)
	e._box(Vector3((MUD.y - MUD.x) / S, 0.04, 13.6), Env3D.to3((MUD.x + MUD.y) * 0.5, MUD_TOP + 0.5, 1.1), wm)   # z −5.7…+8 — край за кадром
	var rust = e._tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4)
	var waste := Color(0.3, 0.28, 0.16)
	for px in PIPES:   # відкриті труби з задньої стіни: темний отвір, з нього ллються відходи
		e._cyl(1.0, 1.6, Env3D.to3(px, 112, -5.0), rust, Vector3(90, 0, 0))
		e._cyl(0.8, 0.04, Env3D.to3(px, 112, -4.18), e._mat("l5_hole", Color("060403"), 1.0), Vector3(90, 0, 0))
		var top := Env3D.to3(px, 112 + 12, -4.25).y
		var bot := Env3D.to3(px, MUD_TOP, 0).y
		var lip = e.flow(Vector3(0.4, 0.1, 0.5), Vector3(px / S, top + 0.05, -3.95), waste, Vector2(0.0, -1.6), Vector2(1.0, 1.0))
		lip.rotation.x = deg_to_rad(-35)   # струмінь вигинається з отвору вниз
		# струмінь — кілька нерівних цівок різної товщини й швидкості (не суцільна «жердина»)
		for st in [[-0.14, 0.07, 1.0, -2.4], [-0.05, 0.13, 1.0, -1.8], [0.05, 0.1, 0.92, -2.1], [0.14, 0.05, 0.75, -2.7], [0.0, 0.04, 0.6, -3.0]]:
			var hh: float = (top - bot) * st[2]
			e.flow(Vector3(st[1], hh, st[1]), Vector3(px / S + st[0], top - hh * 0.5, -3.75 + st[0] * 0.3), waste, Vector2(0.0, st[3]), Vector2(1.0, 6.0))
		for k in 6:   # бризки біля води
			var an := TAU * k / 6.0 + 0.4
			var sp = e.flow(Vector3(0.12, 0.05, 0.12), Vector3(px / S + cos(an) * 0.35, bot + 0.06 + (k % 2) * 0.05, -3.75 + sin(an) * 0.25), Color(0.4, 0.38, 0.27), Vector2(0.5, 0.5))
			sp.rotation = Vector3(0.6 * cos(an), an, 0.5)
	for wx in WINDOWS:   # ґратчасте вікно на вулицю під склепінням — м'яке холодне світло
		var wy := 92.0
		e._box(Vector3(4.0, 2.6, 0.1), Env3D.to3(wx, wy, -5.75), e._mat("l5_sky", Color("9aa4b8"), 0.3, Color("a8b4d0"), 2.6))
		for k in 4:
			e._box(Vector3(0.12, 2.8, 0.14), Env3D.to3(wx - 24 + k * 16, wy, -5.65), iron)
		e._box(Vector3(0.12, 0.12, 0.14), Env3D.to3(wx, wy, -5.64), iron)
		e._box(Vector3(4.0, 0.12, 0.14), Env3D.to3(wx, wy, -5.64), iron)   # поперечина ґрат
		e._box(Vector3(4.6, 0.6, 0.5), Env3D.to3(wx, wy - 24, -5.6), wallm)   # кам'яна перемичка
		e._box(Vector3(4.6, 0.4, 0.9), Env3D.to3(wx, wy + 23, -5.45), wallm)   # підвіконня
		e._soft_omni(Env3D.to3(wx, wy + 8, -3.2), Color(0.62, 0.68, 0.85), 16.0, 24.0)   # світло з вулиці
		e._soft_omni(Env3D.to3(wx, 200, -1.5), Color(0.55, 0.6, 0.75), 7.0, 16.0)        # відсвіт на воді
	for dx in DRAINS:   # злив: арковий отвір у задній стіні біля води, з нього витікає потік
		var R3 := 1.5
		var c := Vector3(dx / S, Env3D.to3(0, MUD_TOP, 0).y + 0.5, -5.78)
		e._box(Vector3(R3 * 2.0, 0.6, 0.05), c + Vector3(0, -0.3, 0), e._mat("l5_hole", Color("060403"), 1.0))
		e._cyl(R3, 0.05, c, e._mat("l5_hole", Color("060403"), 1.0), Vector3(90, 0, 0))
		for k in 9:
			var an := PI * k / 8.0
			var vb = e._box(Vector3(0.62, 0.45, 0.7), c + Vector3(-cos(an) * (R3 + 0.25), sin(an) * (R3 + 0.25), 0.2), frame)
			vb.rotation.z = -an
	# вихід: гирло великої стічної труби — далі «Труби» (рівень 6 починається всередині цієї ж труби)
	_tunnel_3d(e, wallm, iron)
	# після драбини з води: уступ, провал із ґратами й вихід — смолоскипи на стіні й вікно на вулицю, щоб не було чорноти
	for tx in [1330.0, 1470.0, 1850.0, 1930.0]:   # смолоскип на кам'яному стовпі (не висить у повітрі)
		e._box2d(Rect2(tx - 7, 20, 14, 150), -2.1, -1.5, wallm)
		e._box(Vector3(0.3, 0.12, 0.35), Env3D.to3(tx, 170 - 30, -1.35), iron)   # кронштейн
		e.torch(Env3D.to3(tx, 170 - 36, -1.3), 6.0, 9.0)
	var wx2 := 1680.0
	e._box(Vector3(4.0, 2.6, 0.1), Env3D.to3(wx2, 92, -5.75), e._mat("l5_sky", Color("9aa4b8"), 0.3, Color("a8b4d0"), 2.6))
	for k in 4:
		e._box(Vector3(0.12, 2.8, 0.14), Env3D.to3(wx2 - 24 + k * 16, 92, -5.65), iron)
	e._soft_omni(Env3D.to3(wx2, 100, -3.2), Color(0.62, 0.68, 0.85), 14.0, 22.0)
	e._soft_omni(Env3D.to3(wx2, 200, -1.5), Color(0.55, 0.6, 0.75), 5.0, 14.0)   # відсвіт у провалі під ґратами
	# драбини — притулені до стіни: у люку — до стіни камер, у каналізації — до кам'яного пілона уступу
	e._box2d(Rect2(1270, 170, 34, SEWER - 170), -1.6, -1.05, wallm)   # вертикальна стінка уступу — до неї прибита драбина
	for i in _g.info.ladders.size():
		var r: Rect2 = _g.info.ladders[i]
		var z := -1.15 if i == 0 else -0.92
		for side in [r.position.x + 3, r.end.x - 3]:
			e._box(Vector3(0.07, r.size.y / S, 0.07), Env3D.to3(side, r.get_center().y, z), iron)
		var ry := r.position.y + 4
		while ry < r.end.y:
			e._box(Vector3(r.size.x / S, 0.05, 0.05), Env3D.to3(r.get_center().x, ry, z), iron)
			ry += 8.0


## Службовий тунель за каналізацією: відкритий люк (униз — «Труби»), далі щури й обвал із запискою.
func _tunnel_3d(e, wallm, iron) -> void:
	e._box2d(Rect2(1940, TUNNEL_TOP, W - 1940, 170 - TUNNEL_TOP), -2.8, -2.2, wallm)   # задня стіна тунелю
	# водоскид: стік із каналізації тече по жолобу в підлозі до ґрати над колектором; на стіні — вентиль
	var mx := (MANHOLE.x + MANHOLE.y) * 0.5
	var hw := (MANHOLE.y - MANHOLE.x) / Env3D.S
	e._box2d(Rect2(MANHOLE.x, 170, MANHOLE.y - MANHOLE.x, 100), -1.6, 1.0, e._mat("l5_shaft", Color("040504"), 1.0))
	e.flow(Vector3((MANHOLE.x - 1830.0) / Env3D.S, 0.05, 0.7), Env3D.to3((1830.0 + MANHOLE.x) * 0.5, 169.6, -0.9), Color(0.2, 0.2, 0.12), Vector2(0.6, 0.0), Vector2(3.0, 1.0))   # жолоб стоку до ґрати
	for k in 2:   # кам'яна рамка отвору
		e._box(Vector3(0.3, 0.3, 2.4), Env3D.to3(MANHOLE.x - 2 + k * (MANHOLE.y - MANHOLE.x + 4), 169.0, -0.6), wallm)
	_grate3d = Node3D.new()   # ґрата на завісі біля лівого краю
	_grate3d.position = Env3D.to3(MANHOLE.x, 169.5, 0.0)
	e.add_child(_grate3d)
	for k in 6:
		e._box(Vector3(0.08, 0.1, 2.2), Vector3(0.15 + k * (hw - 0.3) / 5.0, 0, -0.6), iron, _grate3d)
	e._box(Vector3(hw, 0.08, 0.1), Vector3(hw * 0.5, 0, 0.45), iron, _grate3d)
	e._box(Vector3(hw, 0.08, 0.1), Vector3(hw * 0.5, 0, -1.65), iron, _grate3d)
	_wheel3d = Node3D.new()   # вентиль: колесо зі спицями на штоку зі стіни
	_wheel3d.position = Env3D.to3(VALVE_X, 148, -1.7)
	e.add_child(_wheel3d)
	var red = e._mat("l5_valve", Color("7a1e14"), 0.5, Color.BLACK, 0.0, 0.5)
	for k in 10:
		var a := TAU * k / 10.0
		var rim = e._box(Vector3(0.1, 0.26, 0.1), Vector3(cos(a) * 0.42, sin(a) * 0.42, 0), red, _wheel3d)
		rim.rotation.z = a
	for k in 3:
		var sp = e._box(Vector3(0.84, 0.06, 0.06), Vector3.ZERO, iron, _wheel3d)
		sp.rotation.z = PI * k / 3.0
	e._cyl(0.12, 1.2, Env3D.to3(VALVE_X, 148, -2.3), iron, Vector3(90, 0, 0))                     # шток вентиля
	e._cyl(0.22, 3.0, Env3D.to3(VALVE_X, 170 - 1.5 * Env3D.S, -2.3), iron)                         # труба до засувки під підлогою
	_fall3d = e.flow(Vector3(hw * 0.7, 230.0 / Env3D.S, 0.5), Env3D.to3(mx, 170.0 + 115.0, -0.4), Color(0.22, 0.24, 0.16), Vector2(0.0, 2.4), Vector2(1.0, 8.0))
	_fall3d.visible = false   # водоспад у колектор — коли відкрито
	e._soft_omni(Env3D.to3(mx, 196, -0.3), Color(0.55, 0.8, 0.45), 4.0, 8.0)   # знизу ледь світять труби
	e.torch(Env3D.to3(1975, 170 - 36, -2.1), 6.0, 9.0)
	for tx in [2160.0, 2340.0, 2500.0]:   # далі — тьмяніше: туди не варто, але видно
		e.torch(Env3D.to3(tx, 170 - 36, -2.1), 5.0, 8.0)
	dead.build_3d(e)
	# потоп: темна каламутна товща + дзеркальна поверхня (той самий шейдер, що й у цистерні) + невеликий пінний гребінь
	_flood_body = e._box(Vector3(1.0, 1.0, 6.4), Vector3.ZERO, e._mat("l5_flood", Color("080a06"), 0.3, Color("0c1008"), 0.5, 0.2))
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://shaders/water.gdshader")
	wm.render_priority = 1
	wm.set_shader_parameter("deep_color", Color(0.02, 0.025, 0.015))
	wm.set_shader_parameter("shallow_tint", Color(0.14, 0.15, 0.09))
	wm.set_shader_parameter("absorption", 6.0)
	wm.set_shader_parameter("drip_rate", 1.4)   # бурхлива поверхня — багато брижів
	_flood_top = e._box(Vector3(1.0, 0.04, 6.4), Vector3.ZERO, wm)
	_flood_crest = e._cyl(0.55, 3.6, Vector3.ZERO, e._mat("l5_foam", Color(0.36, 0.38, 0.3), 0.6, Color(0.08, 0.09, 0.06), 0.6), Vector3(90, 0, 0))   # пінний вал, що котиться
	_flood_wedge = e._box(Vector3(1.0, 1.0, 6.4), Vector3.ZERO, e._mat("l5_flood", Color("080a06"), 0.3, Color("0c1008"), 0.5, 0.2))     # похилий фронт хвилі
	_flood_body.visible = false
	_flood_crest.visible = false
	_flood_top.visible = false
	_flood_wedge.visible = false


func update(g, delta: float) -> void:
	_t += delta
	var live: Array = g.players.filter(func(q): return not q.is_dead())
	pack.step(g, live, delta)
	_flood_step(g, live, delta)
	dead.update(g)
	var below: bool = g.players.any(func(q): return not q.is_dead() and q.global_position.y > LOW_TOP + 6 and q.global_position.x < 480)
	_low_k = move_toward(_low_k, 1.0 if below else 0.0, delta * 2.5)
	if _wheel3d and _wheel_t > 0.0:   # вентиль крутиться
		_wheel_t -= delta
		_wheel3d.rotation.z -= delta * 6.0
	if _grate3d:   # ґрата падає вниз на завісі
		_grate3d.rotation.z = lerp_angle(_grate3d.rotation.z, deg_to_rad(-88.0) if drain_open else 0.0, minf(1.0, delta * 5.0))
	if _hatch3d:   # кришка люка відкидається на завісі
		_hatch3d.rotation.z = lerp_angle(_hatch3d.rotation.z, deg_to_rad(100.0) if hatch_open else 0.0, minf(1.0, delta * 8.0))
	if _trace_light:
		var tk := 0.55 + 0.25 * sin(_t * 3.0) + (0.2 if randf() < 0.08 else 0.0)
		_trace_light.light_energy = 1.4 * tk * (0.4 if note_read else 1.0)
	if not _built3d and g.env3d != null:
		_built3d = true
		_build_3d(g.env3d)
	for p in g.players:
		if p.is_dead():
			continue
		var pos: Vector2 = p.global_position
		if not hatch_open and p.on_ladder and absf(pos.x - HATCH.get_center().x) < 20 and pos.y < UP + 48.0:   # голова під кришкою
			_open_hatch(g)   # виліз під кришку — відкинув її плечем
		if not _hint.has("ladder") and g.ladder_at(p) != null:
			_hint["ladder"] = true
			g.msg(L.t("l5.ladder"), U.C1, 4.0)
		if not _hint.has("manhole") and absf(pos.x - MANHOLE.x) < 70 and absf(pos.y - 170) < 6:
			_hint["manhole"] = true
			g.msg(L.t("l5.manhole"), U.C1, 4.0)
		if not _hint.has("mud") and _in_mud(pos):
			_hint["mud"] = true
			g.msg(L.t("l5.mud"), Color("b8a070"), 2.5)
	_flood_3d_update()
	_layer.queue_redraw()
	_front.queue_redraw()
	_sub.queue_redraw()


func _in_mud(pos: Vector2) -> bool:
	return pos.x > MUD.x and pos.x < MUD.y and pos.y > MUD_TOP


func speed_mult(p) -> float:
	return 0.5 if _in_mud(p.global_position) else 1.0


func cam_hint(pos: Vector2) -> Dictionary:
	if flood_t >= 0.0 and not flood_done and pos.y < 260.0:
		return {"zoom": 0.72, "look": Vector2(-70, 6)}   # погоня: загрозу видно позаду героя
	return {}


func on_punch(g, p) -> bool:
	var hit := pack.on_punch(g, p)
	if hit:
		p.squash(Vector2(1.15, 0.9))
	return hit


func on_act(g, p) -> bool:
	if dead.on_act(g, p):
		return true
	var pos: Vector2 = p.global_position
	if not drain_open and absf(pos.x - VALVE_X) < 20 and absf(pos.y - 170) < 6:
		_open_drain(g)
		return true
	if not hatch_open and absf(pos.x - HATCH.get_center().x) < 26 and pos.y > UP and pos.y < BASE + 2:   # знизу, з драбини
		_open_hatch(g)
		return true
	if absf(pos.y - BASE) < 4 and absf(pos.x - LOW_CELLS[1]) < 34:
		if not prisoner_talked:
			prisoner_talked = true
			g.story_beat("l5.prisoner")
		return true
	if absf(pos.y - UP) < 4:
		if absf(pos.x - CELLS[1]) < 34:
			if not talked:
				talked = true
				g.story_beat("l5.brother")
			return true
		if absf(pos.x - CELLS[2]) < 30:
			if not note_read:
				note_read = true
				g.story_beat("l5.note")
				g.burst(Vector2(CELLS[2], 70), Color("8fe8ff"), 24, 90.0, 0.6, 0.0)
				g.feedback(Vector2(CELLS[2], 70), "small", Color("8fe8ff"))
			return true
		if not hatch_open and absf(pos.x - HATCH.get_center().x) < 26:
			_open_hatch(g)
			g.story_beat("l5.hatch")
			return true
		if pos.x < 70:
			g.msg(L.t("l5.gate"), U.DIM, 3.0)
			return true
	return false


func objective(g) -> String:
	var x: float = g.players[0].global_position.x
	if x > 1820:
		return L.t("l5.obj.manhole" if drain_open else "l5.obj.valve")
	if x > 480:
		return L.t("l5.obj.sewer")
	if not talked:
		return L.t("l5.obj.talk")
	if not note_read:
		return L.t("l5.obj.note")
	return L.t("l5.obj.gate")


func _open_hatch(g) -> void:
	hatch_open = true
	if is_instance_valid(_hatch_body):
		_hatch_body.queue_free()
	g.sfx("dash")
	g.burst(HATCH.get_center(), Color("6a6040"), 14, 60.0, 0.5, 120.0)


## Рівень води потопу над точкою x (світові px частини); 999 — сухо.
func flood_level(x: float) -> float:
	if flood_t < 0.0 or x > flood_front or x < FLOOD_X0 - 40.0:
		return 999.0
	var k := clampf((flood_front - x) / FLOOD_SLOPE, 0.0, 1.0)
	return lerpf(268.0, FLOOD_LEVEL, k * k * (3.0 - 2.0 * k))


func _flood_step(g, live: Array, delta: float) -> void:
	_flood_cool = maxf(0.0, _flood_cool - delta)
	if flood_done:
		return
	if flood_t < 0.0:
		for p in live:   # виліз на уступ із води — шлюз прориває
			var lp: Vector2 = p.global_position
			if _flood_cool <= 0.0 and not drain_open and lp.x > 1300.0 and lp.x < 1480.0 and absf(lp.y - 170.0) < 3.0 and p.is_on_floor():
				_flood_start(g)
				break
		return
	flood_t += delta
	if flood_t > FLOOD_DELAY:
		var stop := MANHOLE.x + 6.0 if drain_open else W - 60.0   # відкритий водоскид ковтає хвилю
		flood_front = minf(flood_front + FLOOD_SPEED * delta, stop)
	g.shake = maxf(g.shake, 0.16)
	_spray_t -= delta
	if _spray_t <= 0.0:   # бризки й рев на гребені
		_spray_t = 0.07
		var lvl := flood_level(flood_front - 6.0)
		g.burst(Vector2(flood_front - 4.0, minf(lvl, 268.0)), Color(0.72, 0.74, 0.6), 4, 110.0, 0.5, 260.0)
		if randf() < 0.3:
			g.sfx("splash")
	for p in live:   # накрило з головою — кінець; хто пройшов у колектор — врятувався
		var lp: Vector2 = p.global_position
		if lp.y > 250.0 and lp.x > MANHOLE.x - 4.0 and lp.x < MANHOLE.y + 4.0:
			flood_done = true
			return
		if lp.y - 14.0 > flood_level(lp.x):
			p.kill(L.t("l5.flood_drowned"))
	if not live.is_empty():
		return
	_flood_reset()   # загинув — вода спадає, погоня почнеться знову з уступу


func _flood_start(g) -> void:
	flood_t = 0.0
	flood_front = FLOOD_X0
	g.shake = 0.75
	g.hit_stop(0.08)
	g.sfx("splash")
	g.msg(L.t("l5.flood_start"), Color("ffb070"), 3.5)
	g.burst(Vector2(FLOOD_X0, 200), Color(0.6, 0.62, 0.48), 30, 160.0, 0.9, 220.0)
	if _flood_body:
		_flood_body.visible = true
		_flood_crest.visible = true
		_flood_top.visible = true
		_flood_wedge.visible = true


func _flood_reset() -> void:
	flood_t = -1.0
	flood_front = FLOOD_X0
	_flood_cool = 2.5   # відродився на уступі — віддихатись, тоді прорве знову
	if _flood_body:
		_flood_body.visible = false
		_flood_crest.visible = false
		_flood_top.visible = false
		_flood_wedge.visible = false


## 3D потопу: товща каламутної води від шлюзу до фронту, дзеркальна поверхня і невеликий пінний гребінь.
func _flood_3d_update() -> void:
	if _flood_body == null or flood_t < 0.0:
		return
	var S: float = Env3D.S
	var w: float = maxf(4.0, flood_front - FLOOD_X0 - FLOOD_SLOPE * 0.4)
	var top: float = FLOOD_LEVEL + 2.0 * sin(_t * 5.0)
	_flood_body.scale = Vector3(w / S, (300.0 - top) / S, 1.0)
	_flood_body.position = Env3D.to3(FLOOD_X0 + w * 0.5, (top + 300.0) * 0.5, -2.2)
	_flood_top.scale = Vector3(w / S, 1.0, 1.0)
	_flood_top.position = Env3D.to3(FLOOD_X0 + w * 0.5, top, -2.2)
	var x1 := FLOOD_X0 + w   # кінець рівної товщі — далі схил до фронту
	var drop := 268.0 - top
	var ang := atan2(drop, FLOOD_SLOPE)
	var ln := sqrt(drop * drop + FLOOD_SLOPE * FLOOD_SLOPE)
	_flood_wedge.scale = Vector3(ln / S, 40.0 / S, 1.0)   # товстий похилий брус: схил води до дна перед фронтом
	_flood_wedge.rotation.z = -ang
	_flood_wedge.position = Env3D.to3(x1 + FLOOD_SLOPE * 0.5 + 14.0 * sin(ang), (top + 268.0) * 0.5 + 14.0 * cos(ang), -2.2)
	_flood_crest.position = Env3D.to3(x1 + 4.0 + 3.0 * sin(_t * 9.0), top - 4.0 + 2.0 * sin(_t * 13.0), -2.2)   # вал на гребені


## Вентиль: засувка відкривається, ґрата падає вниз на завісі, стік із ревом іде в колектор.
func _open_drain(g) -> void:
	drain_open = true
	if is_instance_valid(_grate_body):
		_grate_body.queue_free()
	if _fall3d:
		_fall3d.visible = true
	_wheel_t = 1.2
	g.msg(L.t("l5.drain_open"), U.C1, 4.0)
	g.sfx("splash")
	g.feedback(Vector2((MANHOLE.x + MANHOLE.y) * 0.5, 172), "medium", Color(0.6, 0.7, 0.5))
	g.burst(Vector2((MANHOLE.x + MANHOLE.y) * 0.5, 172), Color(0.5, 0.55, 0.4), 18, 70.0, 0.6, 160.0)


func save_flags(_g) -> Dictionary:
	return {"talked": talked, "note": note_read, "hatch": hatch_open, "prisoner": prisoner_talked, "drain": drain_open, "flood": flood_done}


func restore(g, f: Dictionary) -> void:
	talked = f.get("talked", false)
	note_read = f.get("note", false)
	prisoner_talked = f.get("prisoner", false)
	if f.get("hatch", false) and not hatch_open:
		hatch_open = true
		_hatch_body.queue_free()
	flood_done = f.get("flood", false)
	if f.get("drain", false) and not drain_open:
		drain_open = true
		_grate_body.queue_free()


func exit_open(_g) -> bool:
	return true


func overflow_intended(_g, _gen) -> bool:
	return false


func next_level() -> int:
	return 6   # → «Труби»


# ------------------------------------------------------------------ 2D
func _prompt(ci: CanvasItem, at: Vector2, key: String, pid: int) -> void:
	U.text(ci, at, L.t(key, [Settings.key_label(pid, "act")]), 3.8, Color("ffe6a0"))


func _draw_back(ci: CanvasItem) -> void:
	_draw_prompts(ci)


func _draw_prompts_unused(ci: CanvasItem) -> void:
	dead.draw_prompt(ci, _g, O)
	for p in _g.players:
		var lp: Vector2 = p.global_position - O
		if not drain_open and not p.is_dead() and absf(lp.x - VALVE_X) < 20 and absf(lp.y - 170) < 6:
			_prompt(ci, lp + Vector2(0, -44), "l5.prompt_valve", p.pid)
	for p in _g.players:
		if p.is_dead():
			continue
		var pos: Vector2 = (p.global_position - O)
		if absf(pos.y - UP) > 4:
			continue
		var above := pos + Vector2(0, -44)
		if not talked and absf(pos.x - CELLS[1]) < 34:
			_prompt(ci, above, "l5.prompt_talk", p.pid)
		elif not note_read and absf(pos.x - CELLS[2]) < 30:
			_prompt(ci, above, "l5.prompt_note", p.pid)
		elif not hatch_open and absf(pos.x - HATCH.get_center().x) < 26:
			_prompt(ci, above, "l5.prompt_hatch", p.pid)


func _draw_prompts(_ci: CanvasItem) -> void:
	pass   # підказки малює передній шар


## Вода по коліна: занурену частину героя перекривають пікселі 3D-води з того ж місця кадру, плюс лінія води й брижі.
func _draw_submerged(ci: CanvasItem) -> void:
	for p in _g.players:   # потоп: занурену частину героя перекривають пікселі 3D-води
		var fp: Vector2 = p.global_position - O
		var fl := flood_level(fp.x)
		if not p.is_dead() and fp.y > fl:
			U.draw_3d_pixels(_g, ci, Rect2(fp.x - 18, fl, 36, fp.y + 3 - fl))
	for p in _g.players:
		var px: float = (p.global_position - O).x
		if p.is_dead() or px < MUD.x or px > MUD.y or (p.global_position - O).y < MUD_TOP:
			continue
		var sub := Rect2(px - 18, MUD_TOP, 36, (p.global_position - O).y + 3 - MUD_TOP)
		if not U.draw_3d_pixels(_g, ci, sub):
			ci.draw_rect(sub, Color(0.06, 0.06, 0.04, 0.9))
		for k in 3:   # брижі розходяться від ніг
			var rr := 7.0 + fmod(_t * 10.0 + k * 5.0, 15.0)
			var ra := 0.45 * (1.0 - (rr - 7.0) / 15.0)
			ci.draw_line(Vector2(px - rr, MUD_TOP), Vector2(px - rr + 4, MUD_TOP), Color(0.6, 0.62, 0.5, ra), 1.0)
			ci.draw_line(Vector2(px + rr - 4, MUD_TOP), Vector2(px + rr, MUD_TOP), Color(0.6, 0.62, 0.5, ra), 1.0)
		ci.draw_line(Vector2(px - 6, MUD_TOP + sin(_t * 3.0) * 0.4), Vector2(px + 6, MUD_TOP), Color(0.7, 0.72, 0.6, 0.6), 1.0)


func _draw_front(ci: CanvasItem) -> void:
	if _low_k < 1.0:
		var dark := Color(0.02, 0.015, 0.012, 1.0 - _low_k)
		ci.draw_rect(Rect2(0, LOW_TOP, 462, BASE + 4 - LOW_TOP), dark)
		for j in 12:   # згасання під колоною — без різкого краю
			ci.draw_rect(Rect2(462 + j, LOW_TOP, 1, BASE + 4 - LOW_TOP), Color(dark, dark.a * (1.0 - j / 12.0)))
	_draw_prompts_unused(ci)   # підказки — поверх усього


## Ряд камер: кам'яна стіна з арочними прорізами, клинчасті блоки по арці, кована хвіртка за формою арки,
## за нею темна ніша з соломою. fy — підлога ряду, dh — пряма частина прорізу, wt — верх стіни.
func _cell_row(e, cells: Array, fy: float, dh: float, wt: float, x1: float, locked: Array) -> void:
	var S: float = Env3D.S
	var iron = e._mat("l5_iron", Color("1c1c22"), 0.5, Color.BLACK, 0.0, 0.8)
	var frame = e._tmat("cat_block", "brick", 2.0, Color(0.72, 0.64, 0.54), 1.0)
	var wallm = e._tmat("cat_stone", "brick", 3.2, Color(0.78, 0.68, 0.56), 1.0)
	var ZW := -1.3                     # площина стіни з дверима — одразу за героєм (без «провалля» підлоги)
	var X0 := 10.0
	var open_hw := DOOR_W * 0.5
	var spring := fy - dh              # де починається арка
	var top := spring - open_hw        # верх арки
	# стіна: суцільні шматки між прорізами + над арками
	var edges := [X0]
	for cx in cells:
		edges.append(cx - open_hw - 4); edges.append(cx + open_hw + 4)
	edges.append(x1)
	for k in range(0, edges.size(), 2):
		var a0: float = edges[k]
		var a1: float = edges[k + 1]
		e._box(Vector3((a1 - a0) / S, (fy - wt) / S, 0.9), Env3D.to3((a0 + a1) * 0.5, (fy + wt) * 0.5, ZW - 0.4), wallm)
	for i in cells.size():
		var cx: float = cells[i]
		e._box(Vector3((DOOR_W + 8) / S, (top - wt) / S, 0.9), Env3D.to3(cx, (top + wt) * 0.5, ZW - 0.4), wallm)   # над аркою
		# ніша камери
		e._box(Vector3(DOOR_W / S, (fy - top) / S, 0.2), Env3D.to3(cx, (fy + top) * 0.5, ZW - 2.6), e._mat("l5_dark", Color("0d0a08"), 0.9))
		e._box(Vector3(DOOR_W / S, 0.1, 2.4), Env3D.to3(cx, fy - 1, ZW - 1.4), e._mat("l5_straw", Color("4a3a1c"), 1.0))   # солома
		# обрамлення: косяки з блоків + клинчасті блоки по арці
		for side in [-1.0, 1.0]:
			var jy := spring
			while jy < fy:
				e._box(Vector3(0.45, 0.62, 1.0), Env3D.to3(cx + side * (open_hw + 3.5), jy + 5, ZW + 0.05), frame)
				jy += 10.5
		for k in 9:
			var an := PI * k / 8.0
			var vx := cx - cos(an) * (open_hw + 3.5)
			var vy := spring - sin(an) * (open_hw + 3.5)
			var vb = e._box(Vector3(0.62, 0.42, 1.0), Env3D.to3(vx, vy, ZW + 0.05), frame)
			vb.rotation.z = -an   # клинчасті камені — по дотичній до арки
		# кована хвіртка: вертикальні прути за формою арки + поперечні смуги
		var gate := Node3D.new()
		gate.position = Env3D.to3(cx - open_hw, 0, ZW + 0.1) * Vector3(1, 0, 1)
		e.add_child(gate)
		var gx := 3.0
		while gx < DOOR_W - 1:
			var dxc := gx - open_hw
			var yt := spring - sqrt(maxf(0.0, open_hw * open_hw - dxc * dxc))
			var hgt := (fy - yt) / S
			e._box(Vector3(0.07, hgt, 0.07), Vector3(gx / S, (Env3D.FLOOR_Y - fy) / S + hgt * 0.5, 0), iron, gate)
			gx += 5.5
		for yy in ([fy - 6, fy - 22, spring + 2] if dh > 24 else [fy - 6, spring + 2]):
			e._box(Vector3(DOOR_W / S, 0.09, 0.09), Vector3(open_hw / S, (Env3D.FLOOR_Y - yy) / S, 0), iron, gate)
		if not i in locked:
			gate.rotation.y = deg_to_rad(-30)   # відчинена хвіртка (камери Рейна й сестри) — прочинена, не перегороджує прохід
		# електронний замок на кабелі — техніка однакова на всіх ярусах
		e._box(Vector3(0.22, 0.32, 0.12), Env3D.to3(cx + open_hw + 7, fy - 24, ZW + 0.5), e._mat("l5_lock", Color("202428"), 0.4, Color.BLACK, 0.0, 0.6))
		var led := Color("ff3020") if i in locked else Color("30ff70")
		e._box(Vector3(0.07, 0.07, 0.04), Env3D.to3(cx + open_hw + 7, fy - 26, ZW + 0.57), e._mat("l5_led%d_%d" % [int(fy), i], led, 0.3, led, 6.0))


## В'язень (сидить, обхопивши коліна) і кістяк у кайданах — у нішах нижнього ряду, за ґратами.
func _low_figures(e) -> void:
	var cloth = e._mat("l5_rag", Color("4a4640"), 0.95)
	var skin = e._mat("l5_skin", Color("7a5e4a"), 0.8)
	var bone = e._mat("l5_bone", Color("b8b0a0"), 0.7)
	var iron = e._mat("l5_iron", Color("1c1c22"), 0.5, Color.BLACK, 0.0, 0.8)
	var z := -3.4
	var qx: float = LOW_CELLS[1]
	e._box(Vector3(0.8, 0.18, 0.7), Env3D.to3(qx, BASE - 1.5, z), cloth)            # лахміття
	e._box(Vector3(0.45, 0.4, 0.4), Env3D.to3(qx - 3, BASE - 6, z + 0.15), cloth)   # коліна
	e._box(Vector3(0.36, 0.8, 0.36), Env3D.to3(qx + 3, BASE - 9, z - 0.2), cloth)   # спина
	e._box(Vector3(0.4, 0.12, 0.3), Env3D.to3(qx - 1, BASE - 10, z + 0.1), skin)    # руки на колінах
	e._box(Vector3(0.32, 0.34, 0.32), Env3D.to3(qx + 1, BASE - 17, z - 0.05), skin) # опущена голова
	for cx in [LOW_CELLS[1], LOW_CELLS[2]]:   # тьмяний відсвіт у ніші, щоб фігуру було видно за ґратами
		e._soft_omni(Env3D.to3(cx, BASE - 22, z + 1.4), Color(1.0, 0.66, 0.36), 1.6, 3.2)
	var kx: float = LOW_CELLS[2]
	e._box(Vector3(0.28, 0.28, 0.28), Env3D.to3(kx + 2, BASE - 13, z - 0.4), bone)  # череп
	e._box(Vector3(0.1, 0.5, 0.1), Env3D.to3(kx + 2, BASE - 7, z - 0.4), bone)      # хребет
	for j in 3:
		e._box(Vector3(0.36, 0.05, 0.2), Env3D.to3(kx + 2, BASE - 9 + j * 2, z - 0.35), bone)   # ребра
	e._box(Vector3(0.9, 0.06, 0.08), Env3D.to3(kx - 2, BASE - 1, z + 0.1), bone)    # кістки ніг
	e._box(Vector3(0.05, 0.05, 0.9), Env3D.to3(kx + 6, BASE - 16, z - 0.6), iron)   # ланцюг до стіни
