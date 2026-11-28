extends RefCounted
## РІВЕНЬ 07 · ЯРУС 1 «ЦИСТЕРНА» — після труб. Два затоплені зали колон (модель CisternHall).
## Перший зал — вода по коліна (бредеш повільно, у воді щурі; обламані колони — опори для стрибків).
## Другий зал залитий глибоко: туди не пройти, поки не спустиш воду шлюзом — ворот на обламаній колоні
## наприкінці першого залу. Коли вода спаде — гніздо в дальньому кінці і щуряча матка (міні-бос):
## розганяється й таранить; б'ється лише, поки оглушена після тарану об стіну/повз героя.

const S := 16.0
const HALL := 608.0                         # довжина залу в px (38 м)
const W := HALL * 2.0
const FLOOR := 230.0                        # дно (y = 0 моделі)
const LOW_Y := FLOOR - 0.5 * S              # мілко: по коліна
const HIGH_Y := FLOOR - 2.4 * S             # глибоко: з головою
# обламані колони моделі [x, висота] (м, у межах залу) — опори в площині гри
const STUMPS := [[3.5, 2.2], [7.0, 3.0], [12.8, 2.5], [18.5, 3.4], [21.6, 2.0], [26.8, 3.1], [31.5, 2.6]]
const WHEEL_X := (29.0 + 2.6) * S           # ворот другого шлюзу першого залу — спускає воду в другому залі
const NEST_X := HALL + 35.5 * S
const ENTRY := Rect2(0, 196, 48, 34)        # кам'яний виступ біля виходу з труб
const DRAIN_TIME := 3.0
const EXIT_L := 520.0                       # сухий кам'яний коридор за другим залом: сходи вниз (вихід) і комора-тупик
const STAIRS := 150.0                       # від W: тут у підлозі сходовий проліт униз, до костниці
const DAM := Rect2(HALL - 8, FLOOR - 2.6 * S, 16, 2.6 * S)   # кам'яна дамба між залами — тримає воду другого залу

var pack := RatPack.new()
var rats: Array:
	get:
		return pack.list
var drained := false
var drain_k := 0.0                          # 0 — другий зал залитий, 1 — вода спала
var boss := {"x": NEST_X - 20.0, "y": FLOOR, "hp": 6, "state": "sleep", "t": 0.0, "face": -1.0, "vx": 0.0, "cd": 0.0, "dead": 0.0, "summon": 4.0}
var _hall_a: Node3D
var _water_b: Node3D
var _winch3d: Node3D       # ворот на обламаній колоні — видно, що тут щось крутять
var _boss_spr: Sprite2D
var _rat_tex := {}
var _front: Node2D
var _sub: Node2D                            # шар поверх світу без затемнення: вода, що ховає занурену частину героя
var _built3d := false
var _hint := {}
var _drown := 0.0
var _wet := {}                              # pid → герой у воді (для сплеску при вході)
var _t := 0.0
var _g
var O := Vector2.ZERO        # зсув частини в складеному рівні (рівень 9: увесь ярус 1 — одна карта)
var dead := DeadEnd.new(W + EXIT_L, FLOOR, FLOOR - 70.0, "l7.dead", "rubble")


func info() -> Dictionary:
	var props := [[ENTRY, "wall"], [Rect2(0, FLOOR, W + STAIRS, 40), "none"], [DAM, "none"],   # дно — під водою, 3D дає модель
		[Rect2(HALL + 8, FLOOR - 28, 12, 28), "none"], [Rect2(HALL + 20, FLOOR - 14, 12, 14), "none"]]   # сходинки з дамби в другий зал
	for k in 3:   # сходи вниз — три сходинки по 8 px
		props.append([Rect2(W + STAIRS + k * 14.0, FLOOR + 8.0 * (k + 1), 14, 40 - 8.0 * (k + 1)), "none"])
	props.append([Rect2(W + STAIRS + 42.0, FLOOR, EXIT_L - STAIRS - 42.0, 40), "none"])   # за прольотом — комора
	for h in 2:
		for st in STUMPS:   # колони малює модель, тут — лише тверді тіла
			var top: float = FLOOR - st[1] * S
			props.append([Rect2(h * HALL + st[0] * S - 7, top, 14, st[1] * S), "none"])
		props.append([Rect2(h * HALL + 18.5 * S, FLOOR - 3.4 * S, 3.1 * S, 3), "none"])   # дошка між колонами
	var solids := [Rect2(-20, 0, 20, 270), Rect2(W + EXIT_L, 0, 20, 270), Rect2(0, 0, W + EXIT_L, 20)]
	for pr in props:
		solids.append(pr[0])
	return {
		"n": 7,
		"title": "l7.title",
		"street": false,
		"paint": false,
		"world_w": W + EXIT_L,
		"solids": solids,
		"props": props,
		"ladders": [],
		"lamps": [],
		"neon": [],
		"gaps": [],
		"checkpoints": [Vector2(30, ENTRY.position.y), Vector2(HALL, DAM.position.y)],   # другий — на сухій дамбі, не у воді
		"entry": Vector2(20, 120),   # згори, крізь провал у склепінні — на кам'яний виступ
		"entry_v": Vector2(20.0, 40.0),
		"exit_rect": Rect2(W + STAIRS + 2.0, 236, 38, 34),   # зійшов у проліт = спуск у «Костницю»
		"walk_exit": true,
		"districts": ["substation", "warehouse"],
		"scenes": [[0.0, "cistern"]],
		"zones": [
			{"x": 0.0, "title": "l7.zone1", "sub": "l7.zone1_sub"},
			{"x": HALL + 150.0, "title": "l7.zone2", "sub": "l7.zone2_sub"},
		],
		"kiosks": [],
		"covers": [],
		"unlock_vector": false,
		"unlock_not": false,
		"win_next": "l7.win_next",
	}


func story_lines(id: String) -> Array:
	match id:
		"l7.dead":
			return [["rein", "dlg.l7.m1"], ["rein", "dlg.l7.m2"]]
		"l7.enter":
			return [["rein", "dlg.l7.r1"]]
		"l7.deep":
			return [["rein", "dlg.l7.r2"]]
		"l7.boss":
			return [["rein", "dlg.l7.r3"]]
	return []


func build(g) -> void:
	_g = g
	_front = Node2D.new()
	_front.z_index = 6          # вода поверх ніг героя
	g.world.add_child(_front)
	_front.draw.connect(_draw_front.bind(_front))
	var sl := CanvasLayer.new()   # поза CanvasModulate світу — пікселі 3D-води лягають у тому ж тоні
	sl.layer = 1
	sl.follow_viewport_enabled = true
	g.svs[0].add_child(sl)
	_sub = Node2D.new()
	_sub.position = O   # шар поза світом — зсув частини вручну
	sl.add_child(_sub)
	_sub.draw.connect(_draw_submerged.bind(_sub))
	pack.bite_key = "l6.bitten"
	for x in [W + 260.0, W + 380.0]:   # комора за сходами — бічний тупик
		pack.spawn(x, FLOOR, W + STAIRS + 52.0, W + EXIT_L - 40.0)
	_boss_spr = Sprite2D.new()
	_boss_spr.region_enabled = true
	_boss_spr.scale = Vector2(0.8, 0.8)           # матка — удвічі з половиною більша за щура
	_boss_spr.offset = Vector2(0, -11)
	_boss_spr.modulate = Color(0.82, 0.66, 0.62)  # стара, руда від сирості
	_boss_spr.z_index = 4
	_boss_spr.visible = false
	g.world.add_child(_boss_spr)
	for a in RatPack.FRAMES:
		_rat_tex[a] = load("res://art/sprites/rat/%s.png" % a)


func _build_3d(e) -> void:
	_hall_a = CisternHall.new()
	_hall_a.nest = false
	_hall_a.for_game = true
	e.add_child(_hall_a)
	var hb := CisternHall.new()
	hb.for_game = true
	hb.left_wall = false
	hb.right_wall = false   # у торці — прохід у коридор-вихід
	hb.position = Vector3(HALL / S, 0, 0)
	e.add_child(hb)
	_water_b = hb.get_node("Water")
	# дамба на всю глибину залу: кладка, зверху мокра кромка
	var stone: Material = _hall_a._stones[2]
	e._box(Vector3(DAM.size.x / S, DAM.size.y / S, 20.2), Vector3(HALL / S, DAM.size.y / S * 0.5, -2.0), stone)
	e._box(Vector3(DAM.size.x / S + 0.12, 0.18, 20.3), Vector3(HALL / S, DAM.size.y / S, -2.0), _hall_a._stones[4])
	for k in 2:   # сходинки з дамби вниз, у спущений зал
		var sx: float = HALL + 8.0 + k * 12.0
		var sh: float = 28.0 - k * 14.0
		e._box(Vector3(12.0 / S, sh / S, 4.0), Vector3((sx + 6.0) / S, sh / S * 0.5, -1.0), stone)
	_winch(e)
	var x := 60.0
	while x < W:   # м'яке холодне заповнення біля площини гри — відсвіт від води й колодязів
		var ol := OmniLight3D.new()
		ol.light_color = Color(0.55, 0.66, 0.82)
		ol.light_energy = 2.0
		ol.omni_range = 11.0
		ol.omni_attenuation = 1.3
		ol.light_specular = 0.2
		ol.position = Env3D.to3(x, 150, 2.0)
		e.add_child(ol)
		x += 150.0
	_hall_a.get_node("Water").position.y = (FLOOR - LOW_Y) / S
	_exit_corridor(e)
	# вхід: кінець «Труб» — гирло труби над кам'яним виступом, з нього в цистерну ллється стік
	# вхід: провал у склепінні (дно «Труб») — крізь нього падаєш на виступ, поруч ллється стік і холодне світло
	e.flow(Vector3(0.6, (FLOOR - 20.0) / S, 0.4), Env3D.to3(40, (20.0 + FLOOR) * 0.5, -0.9), Color(0.18, 0.21, 0.2), Vector2(0.0, 2.0), Vector2(1.0, 6.0))
	e._soft_omni(Env3D.to3(28, 60, 0.4), Color(0.6, 0.72, 0.95), 4.0, 9.0)
	_apply_water()


## Коридор-вихід: суха кладка з порогом, склепіння, теплий вогонь у глибині — видно, куди йти.
func _exit_corridor(e) -> void:
	var st: Array = _hall_a._stones
	var x0 := W / S
	var x1 := (W + EXIT_L) / S
	var xs := (W + STAIRS) / S        # початок сходового прольоту
	var xe := xs + 42.0 / S           # кінець прольоту
	var xm := (x0 + x1) * 0.5
	e._box(Vector3(xs - x0, 0.12, 6.0), Vector3((x0 + xs) * 0.5, 0.06, -1.0), st[2])                                  # суха кладка до сходів
	e._box(Vector3(x1 - xe, 0.12, 6.0), Vector3((xe + x1) * 0.5, 0.06, -1.0), st[2])                                  # підлога комори
	e._box(Vector3(0.5, 0.16, 6.0), Vector3(x0 + 0.25, 0.08, -1.0), st[1])                                           # поріг
	for k in 3:   # сходинки вниз
		var top := -8.0 * (k + 1) / S
		e._box(Vector3(14.0 / S, 0.5, 6.0), Vector3(xs + (k + 0.5) * 14.0 / S, top - 0.25, -1.0), st[k % 2 + 1])
	e._box(Vector3(xe - xs, 0.1, 6.0), Vector3((xs + xe) * 0.5, -2.6, -1.0), e._mat("l7_well", Color("040303"), 1.0))   # темрява прольоту
	e._soft_omni(Vector3((xs + xe) * 0.5, -1.2, -0.6), Color(1.0, 0.62, 0.32), 4.0, 6.0)                              # знизу — свічки костниці
	e._box(Vector3(x1 - x0, 4.6, 0.6), Vector3(xm, 2.3, -3.2), st[0])                                                    # задня стіна
	e._box(Vector3(x1 - x0, 0.6, 7.0), Vector3(xm, 4.4, -0.5), st[3])                                                    # склепіння
	e._box(Vector3(0.8, 4.6, 2.4), Vector3(x0 - 0.1, 2.3, -2.2), st[1])                                                  # пілон арки (за площиною гри)
	e._box(Vector3(0.8, 1.2, 4.6), Vector3(x0 - 0.1, 3.8, -0.5), st[1])                                                  # перемичка над проходом
	var k := 0.0
	while k < x1 - x0:   # ребра склепіння
		e._box(Vector3(0.3, 0.3, 6.8), Vector3(x0 + k + 0.5, 4.05, -0.5), st[4])
		k += 1.6
	var fire := OmniLight3D.new()   # теплий вогонь над сходами — орієнтир шляху
	fire.light_color = Color(1.0, 0.62, 0.32)
	fire.light_energy = 5.0
	fire.omni_range = 8.0
	fire.omni_attenuation = 1.3
	fire.position = Vector3(xs - 0.4, 2.0, -1.6)
	e.add_child(fire)
	e._box(Vector3(0.25, 0.35, 0.25), Vector3(xs - 0.4, 1.5, -2.8), e._mat("l7_fire", Color("ffc070"), 0.3, Color("ff9040"), 5.0))
	# комора: полиці, бочки, ящики — сюди складали все, що виносили з цистерни
	var wood = e._tmat("rt_wood", "wood", 1.0, Color(0.5, 0.4, 0.3), 0.9)
	for sx in [xe + 3.0, xe + 9.0, xe + 15.0]:
		for lv in 3:
			e._box(Vector3(2.2, 0.08, 0.6), Vector3(sx, 0.7 + lv * 0.8, -2.6), wood)
		for side in [-1.0, 1.0]:
			e._box(Vector3(0.08, 2.4, 0.6), Vector3(sx + side * 1.05, 1.2, -2.6), wood)
		e._cyl(0.35, 0.8, Vector3(sx + 1.5, 0.4, -1.8), wood)
	e._soft_omni(Vector3(xe + 9.0, 2.6, -1.0), Color(1.0, 0.7, 0.42), 1.6, 6.0)
	dead.build_3d(e)


## Ворот на верхівці обламаної колони (площина гри): колесо з ручками, червона фарба, ланцюг до шлюзу, ліхтарик.
func _winch(e) -> void:
	var top := Vector3(WHEEL_X / S, 2.6, -0.4)
	var iron = e._mat("l7_iron", Color("24262c"), 0.5, Color.BLACK, 0.0, 0.8)
	var red = e._mat("l7_red", Color("8a2418"), 0.5, Color("401008"), 0.3, 0.4)
	for sx in [-0.45, 0.45]:   # стояки
		e._box(Vector3(0.12, 1.0, 0.12), top + Vector3(sx, 0.5, 0.0), iron)
	e._cyl(0.08, 1.1, top + Vector3(0, 0.85, 0), iron, Vector3(0, 0, 90))   # вісь
	_winch3d = Node3D.new()
	_winch3d.position = top + Vector3(0, 0.85, 0.32)
	e.add_child(_winch3d)
	for k in 12:   # обід
		var a := TAU * k / 12.0
		var seg = e._box(Vector3(0.1, 0.28, 0.1), Vector3(cos(a) * 0.55, sin(a) * 0.55, 0), red, _winch3d)
		seg.rotation.z = a
	for k in 4:   # спиці й ручки
		var sp = e._box(Vector3(1.1, 0.07, 0.07), Vector3.ZERO, red, _winch3d)
		sp.rotation.z = PI * k / 4.0
		var a2 := PI * k / 2.0
		e._box(Vector3(0.07, 0.07, 0.3), Vector3(cos(a2) * 0.6, sin(a2) * 0.6, 0.15), iron, _winch3d)
	var y := 3.4
	while y < 5.6:   # ланцюг від барабана до шлюзу за спиною
		e._box(Vector3(0.05, 0.14, 0.09), Vector3(WHEEL_X / S, y, -0.6 - (y - 3.4) * 1.6), iron)
		y += 0.12
	e._soft_omni(top + Vector3(0.6, 1.6, 0.8), Color(1.0, 0.7, 0.4), 2.6, 5.0)   # ліхтарик — видно, що тут є що крутити


## Поверхня води над точкою x (світові px).
func surface(x: float) -> float:
	if x >= W:   # сухий коридор і сходи
		return 999.0
	if x < HALL:
		return LOW_Y
	return lerpf(HIGH_Y, FLOOR + 2.0, drain_k)   # спущений зал — сухий мул: щури бігають по дну, не по воді


func _apply_water() -> void:
	if _water_b:
		var deep := (FLOOR - HIGH_Y) / S
		var shallow := (FLOOR - LOW_Y) / S
		_water_b.position.y = lerpf(deep, shallow, drain_k)
		var full_s := absf(CisternHall.BACK) + 10.0
		var full_c := CisternHall.BACK * 0.5 + 4.0
		var back_s := -1.4 - (CisternHall.BACK - 1.0)
		var back_c := (CisternHall.BACK - 1.0 - 1.4) * 0.5
		_water_b.scale.z = lerpf(1.0, back_s / full_s, drain_k)   # площина гри — сухий мул, позаду — вода
		_water_b.position.z = lerpf(full_c, back_c, drain_k)
	if _winch3d and drained and drain_k < 1.0:
		_winch3d.rotation.z -= 0.08


func update(g, delta: float) -> void:
	_t += delta
	if not _built3d and g.env3d != null:
		_built3d = true
		_build_3d(g.env3d)
	if drained and drain_k < 1.0:
		drain_k = minf(1.0, drain_k + delta / DRAIN_TIME)
		_apply_water()
		if _hall_a and _hall_a.wheels.size() > 1:
			_hall_a.wheels[1].rotation.z -= delta * 2.2
		if drain_k >= 1.0:
			for x in [820.0, 900.0, 980.0]:   # з гнізда вибігають щурі, щойно стало мілко
				pack.spawn(x, FLOOR, HALL + 10.0, W - 10.0)
	dead.update(g)
	var live: Array = g.players.filter(func(p): return not p.is_dead())
	for p in live:
		var pos: Vector2 = p.global_position
		if not _hint.has("stairs") and pos.x > W + STAIRS - 70.0 and pos.x < W + STAIRS:
			_hint["stairs"] = true
			g.msg(L.t("l7.stairs"), U.C1, 4.0)
		if not _hint.has("enter"):
			_hint["enter"] = true
			g.story_beat("l7.enter")
		if not _hint.has("rat") and absf(pos.x - 150) < 90:
			_hint["rat"] = true
			g.msg(L.t("l6.rat_hint"), Color("e0a080"), 4.0)
		# вода не тверда: герой проходить крізь поверхню. Вхід — сплеск; у глибокій — повільно тоне
		var surf := surface(pos.x)
		var wet: bool = pos.y > surf + 1.0
		if wet and not _wet.get(p.pid, false) and p.velocity.y > 40.0:
			g.burst(Vector2(pos.x, surf), Color(0.6, 0.72, 0.78), 16, 110.0, 0.5, 380.0)
			g.burst(Vector2(pos.x, surf), Color(0.85, 0.92, 0.95), 6, 60.0, 0.35, 300.0)
			g.sfx("splash")
		_wet[p.pid] = wet
		if wet and FLOOR - surf > 20.0 and p.velocity.y > 35.0:
			p.velocity.y = 35.0   # глибоко: вода гальмує падіння — герой повільно йде на дно
		# глибока вода: з головою — тонеш
		var deep: bool = pos.x > HALL - 4 and surf < pos.y - 18.0
		if deep:
			if not _hint.has("deep"):
				_hint["deep"] = true
				g.story_beat("l7.deep")
			_drown += delta
			if _drown > 0.7:
				_drown = 0.0
				p.kill(L.t("l7.drowned"))
		else:
			_drown = maxf(0.0, _drown - delta)
		if drained and drain_k >= 1.0 and boss.state == "sleep" and pos.x > HALL + 260:
			boss.state = "stalk"
			boss.t = 0.0
			g.story_beat("l7.boss")
	pack.step(g, live, delta)
	_boss_step(g, live, delta)
	_front.queue_redraw()
	_sub.queue_redraw()


func speed_mult(p) -> float:
	var pos: Vector2 = p.global_position
	return 0.75 if pos.y > surface(pos.x) + 2.0 else 1.0   # брести у воді повільніше


# ------------------------------------------------------------------ щуряча матка
func _boss_rect() -> Rect2:
	return Rect2(boss.x - 17, boss.y - 15, 34, 15)


func _boss_step(g, live: Array, delta: float) -> void:
	if boss.state == "sleep":
		_boss_spr.visible = drained and drain_k >= 1.0
		_boss_draw()
		return
	if boss.dead > 0:
		boss.dead += delta
		_boss_draw()
		return
	boss.t += delta
	boss.cd -= delta
	var target = null
	for p in live:
		if target == null or absf(p.global_position.x - boss.x) < absf(target.global_position.x - boss.x):
			target = p
	var dx: float = (target.global_position.x - boss.x) if target != null else 0.0
	match boss.state:
		"stalk":   # підкрадається, потім готується до тарану; час від часу кличе зграю
			boss.vx = move_toward(boss.vx, signf(dx) * 45.0, 300.0 * delta)
			boss.summon -= delta
			if boss.summon <= 0.0:
				boss.summon = 7.0
				if pack.alive().size() < 4:
					for k in 2:
						pack.spawn(NEST_X - 10.0 * k, FLOOR, HALL + 10.0, W - 10.0)
					g.burst(Vector2(NEST_X, FLOOR - 10), Color("5a4a3a"), 10, 60.0, 0.5, 120.0)
					g.sfx("bot")
			if boss.t > 1.3 and target != null:
				boss.state = "windup"
				boss.t = 0.0
				boss.face = signf(dx) if dx != 0.0 else boss.face
				boss.vx = 0.0
				g.sfx("alarm")
		"windup":   # шкребе лапами, зараз рвоне
			if boss.t > 0.55:
				boss.state = "charge"
				boss.t = 0.0
				boss.vx = boss.face * 240.0
		"charge":
			if boss.t > 1.1 or boss.x <= HALL + 24 or boss.x >= W - 24 or (target != null and signf(target.global_position.x - boss.x) != boss.face and absf(dx) > 40):
				boss.state = "stun"   # пролетіла повз або вдарилась об стіну — оглушена
				boss.t = 0.0
				boss.vx = 0.0
				g.shake = maxf(g.shake, 0.5)
				g.burst(Vector2(boss.x, boss.y - 6), Color("8a7a6a"), 14, 90.0, 0.5, 150.0)
		"stun":
			if boss.t > 1.4:
				boss.state = "stalk"
				boss.t = 0.0
	boss.x = clampf(boss.x + boss.vx * delta, HALL + 20, W - 20)
	if absf(boss.vx) > 4:
		boss.face = signf(boss.vx)
	# укус / таран
	for p in live:
		if boss.state == "stun" or boss.cd > 0 or not p.hitbox().intersects(_boss_rect()):
			continue
		var stomp: bool = p.velocity.y > 60 and p.global_position.y < boss.y - 10
		if stomp:
			p.velocity.y = -200.0
			continue
		boss.cd = 0.9
		p.hurt(24.0 if boss.state == "charge" else 12.0, boss.x, L.t("l7.mother_bite"))
		g.burst(Vector2(p.global_position.x, p.global_position.y - 10), Color("a02020"), 8, 70.0, 0.3, 120.0)
	_boss_draw()


func _boss_hit(g) -> void:
	boss.hp -= 1
	g.feedback(Vector2(boss.x, boss.y - 8), "large")
	g.burst(Vector2(boss.x, boss.y - 8), Color("a02020"), 12, 90.0, 0.4, 150.0)
	g.sfx("land")
	boss.t = minf(boss.t, 0.9)   # кожен удар трохи продовжує оглушення
	if boss.hp <= 0:
		boss.dead = 0.001
		boss.state = "dead"
		for r in pack.list:   # без матки зграя розбігається
			if r.dead <= 0:
				pack.kill(g, r)
		g.msg(L.t("l7.mother_dead"), U.GOOD, 4.0)
		g.sfx("zone")


func _boss_draw() -> void:
	if not _boss_spr:
		return
	var a := "idle"
	var i := int(_t * 2.0) % 2
	var jit := 0.0
	match boss.state:
		"charge":
			a = "run"; i = int(_t * 20.0) % 6
		"stalk":
			a = "run" if absf(boss.vx) > 10 else "idle"
			i = int(_t * 9.0) % 6 if a == "run" else i
		"windup":
			a = "bite"; i = 0
			jit = sin(_t * 60.0) * 1.2
		"stun":
			a = "idle"; i = 0
		"dead":
			a = "dead"; i = 0
	_boss_spr.texture = _rat_tex[a]
	_boss_spr.region_rect = Rect2(i * 48, 0, 48, 24)
	_boss_spr.flip_h = boss.face < 0
	_boss_spr.position = Vector2(boss.x + jit, boss.y)
	var c := Color(0.82, 0.66, 0.62)
	if boss.state == "stun":   # оглушена — блимає: зараз її можна бити
		c = c.lerp(Color(1.0, 0.9, 0.7), 0.5 + 0.5 * sin(_t * 18.0))
	if boss.dead > 0:
		c = c.darkened(0.4)
	_boss_spr.modulate = c


func on_punch(g, p) -> bool:
	var hit := pack.on_punch(g, p)
	if boss.dead <= 0 and boss.state != "sleep" and p.punch_rect().intersects(_boss_rect().grow(2.0)):
		if boss.state == "stun":
			_boss_hit(g)
		else:
			g.feedback(Vector2(boss.x, boss.y - 8), "small")   # не оглушена — удар відскакує
		hit = true
	if hit:
		p.squash(Vector2(1.15, 0.9))
	return hit


func on_act(g, p) -> bool:
	if dead.on_act(g, p):
		return true
	if drained or absf(p.global_position.x - WHEEL_X) > 40:
		return false
	drained = true
	g.msg(L.t("l7.drain"), U.C1, 4.0)
	g.sfx("start")
	return true


func objective(g) -> String:
	var x: float = g.players[0].global_position.x
	if not drained:
		return L.t("l7.obj.wheel")
	if boss.dead <= 0 and x > HALL:
		return L.t("l7.obj.mother")
	if boss.dead <= 0:
		return L.t("l7.obj.go")
	return L.t("l7.obj.out")


func save_flags(_g) -> Dictionary:
	return {"drained": drained, "mother": boss.dead > 0}


func restore(_g, f: Dictionary) -> void:
	if f.get("drained", false):
		drained = true
		drain_k = 1.0
		_apply_water()
	if f.get("mother", false):
		boss.state = "dead"
		boss.dead = 2.0
		boss.hp = 0


func exit_open(_g) -> bool:
	return boss.dead > 0


func overflow_intended(_g, _gen) -> bool:
	return false


func next_level() -> int:
	return 8   # → «Костниця»


# ------------------------------------------------------------------ 2D: вода поверх ніг і підказка біля вороту
func _draw_front(ci: CanvasItem) -> void:
	dead.draw_prompt(ci, _g, O)
	if not drained:
		for p in _g.players:
			if not p.is_dead() and absf((p.global_position - O).x - WHEEL_X) < 40:
				U.text(ci, (p.global_position - O) + Vector2(0, -44), L.t("l7.prompt_wheel", [Settings.key_label(1, "act")]), 3.8, Color("ffe6a0"))


func _draw_submerged(ci: CanvasItem) -> void:
	# вода поверх ніг — лише навколо героя (решту залу показує 3D-вода)
	for p in _g.players:
		if p.is_dead():
			continue
		var px: float = (p.global_position - O).x
		var y := surface(px)
		if (p.global_position - O).y < y:
			continue
		# занурена частина героя ховається: поверх неї — ті самі пікселі 3D-води з цього місця кадру
		var sub := Rect2(px - 18, y, 36, (p.global_position - O).y + 3 - y)
		if not U.draw_3d_pixels(_g, ci, sub):
			ci.draw_rect(sub, Color(0.05, 0.07, 0.09, 0.9))
		for k in 3:   # лінія води по тілу й брижі, що розходяться
			var rr := 7.0 + fmod(_t * 10.0 + k * 5.0, 15.0)
			var ra := 0.5 * (1.0 - (rr - 7.0) / 15.0)
			ci.draw_line(Vector2(px - rr, y), Vector2(px - rr + 4, y), Color(0.7, 0.8, 0.85, ra), 1.0)
			ci.draw_line(Vector2(px + rr - 4, y), Vector2(px + rr, y), Color(0.7, 0.8, 0.85, ra), 1.0)
		ci.draw_line(Vector2(px - 6, y + sin(_t * 3.0) * 0.4), Vector2(px + 6, y), Color(0.78, 0.88, 0.92, 0.7), 1.0)
