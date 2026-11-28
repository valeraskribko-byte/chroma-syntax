extends RefCounted
## РІВЕНЬ 02 · «Злам у реальному часі» — Розділ 2: ВЕКТОР (P1) + НЕ (P2).
##
## Зона 1 · Векторний перехід — катапульта через прірву, друга катапульта через стіну.
## Зона 2 · Фазовий зсув — групи фазових блоків: двері ↔ міст; конфлікт «відчинив двері — зник міст».
## Зона 3 · Інверсія гравітації — підлога-лазер, хід стелею, діра в небо, квантове ядро на плиту воріт.
## Зона 4 · Реальний час — сканер охорони, промінь через відбивач на мосту, поршень-катапульта (рівно 8 кВт).

const W := 2650.0


func info() -> Dictionary:
	return {
		"n": 2,
		"title": "l2.title",
		"world_w": W,
		"solids": [
			Rect2(-20, 0, 20, 270), Rect2(W, 0, 20, 270),
			Rect2(0, 0, 1500, 20), Rect2(1580, 0, W - 1580, 20),            # стеля з дірою в небо 1500–1580
			# зона 1
			Rect2(0, 230, 250, 40), Rect2(400, 230, 260, 40), Rect2(560, 118, 22, 112),
			# зона 2
			Rect2(660, 230, 100, 40), Rect2(900, 230, 130, 40), Rect2(1150, 230, 850, 40),
			# зона 4
			Rect2(2000, 230, 425, 40), Rect2(2485, 230, 5, 40), Rect2(2490, 140, W - 2490, 130),
			Rect2(2280, 112, 100, 7),                                     # міст над лазером
			Rect2(2425, 230, 60, 40),                                     # платформа поршня (у спокої — частина підлоги)
		],
		"lamps": [80, 470, 720, 960, 1220, 1880, 2080, 2560],
		"neon": [
			[Vector2(300, 96), "l2.neon1", Color("2ef2ff")],
			[Vector2(1700, 96), "l2.neon2", Color("b48cff")],
			[Vector2(2200, 70), "l2.neon3", Color("ff4a3d")],
		],
		"gaps": [[1500, 80], [820, 36]],
		"checkpoints": [Vector2(40, 230), Vector2(620, 230), Vector2(1200, 230), Vector2(2010, 230)],
		"exit_rect": Rect2(2585, 78, 44, 62),
		"districts": ["residential", "market", "substation", "warehouse"],   # квартал кожної зони
		"zones": [
			{"x": 0.0, "title": "l2.zone1", "sub": "l2.zone1_sub"},
			{"x": 640.0, "title": "l2.zone2", "sub": "l2.zone2_sub"},
			{"x": 1250.0, "title": "l2.zone3", "sub": "l2.zone3_sub"},
			{"x": 1990.0, "title": "l2.zone4", "sub": "l2.zone4_sub"},
		],
		"kiosks": [
			{"pos": Vector2(130, 230), "key": "l2.note.1", "n": 1},
			{"pos": Vector2(610, 230), "key": "l2.note.2", "n": 2},
			{"pos": Vector2(940, 230), "key": "l2.note.3", "n": 3},
			{"pos": Vector2(1230, 230), "key": "l2.note.4", "n": 4},
			{"pos": Vector2(2075, 230), "key": "l2.note.5", "n": 5},
		],
		# укриття від дрона: від одного до іншого — одна перебіжка за безпечну фазу (2,4 с)
		"covers": [Rect2(2115, 212, 30, 18), Rect2(2185, 212, 30, 18), Rect2(2288, 212, 30, 18), Rect2(2384, 212, 28, 18)],
		"slick": [Rect2(2486, 136, 8, 96)],                             # стіна уступу поршня: нагору лише поршнем
		"unlock_vector": true,
		"unlock_not": true,
		"win_next": "l2.win_next",
	}


func build(g) -> void:
	# --- зона 1: катапульти
	g.add_vpad("VEC_01", Vector2(228, 230))
	g.add_vpad("VEC_02", Vector2(530, 230))
	g.add_hazard(Rect2(250, 256, 150, 14), "spikes")
	# --- зона 2: фазові групи
	g.add_phase("PH_A1", Rect2(660, 20, 14, 210), "A", true)
	g.add_phase("PH_A2", Rect2(760, 230, 140, 8), "A", true)
	g.add_hazard(Rect2(760, 256, 140, 14), "spikes")
	g.add_vpad("VEC_03", Vector2(985, 230))
	g.add_phase("PH_B1", Rect2(1010, 20, 14, 210), "B", true)
	g.add_phase("PH_B2", Rect2(1030, 230, 120, 8), "B", true)
	g.add_hazard(Rect2(1030, 256, 120, 14), "spikes")
	# --- зона 3: гравітація
	g.add_grav("GRV_01", Rect2(1300, -60, 560, 290), Vector2(1282, 230))
	g.add_hazard(Rect2(LASER_X0, 222, 1840 - LASER_X0, 8), "laser_h")   # 1300–1350: безпечна смуга для ядра + гравця
	g.add_vpad("VEC_04", Vector2(1475, 20), true)
	g.add_core("CORE_01", Vector2(1268, 222))
	var plt = g.add_plate("PLT_01", Vector2(1915, 230))
	g.add_gate("GATE_01", Rect2(1965, 20, 16, 210), [plt])
	# --- зона 4: сканер, міст, поршень
	g.add_scanner("SCN_01", 2095.0, 2420.0, Vector2(1997, 230))   # генератор і записка (2000–2095) — поза зоною сканера
	var g4 = g.add_gen("GEN_04", Vector2(2052, 208))
	g.add_vpad("VEC_05", Vector2(2255, 230), false, 500.0)
	g.add_hazard(Rect2(2327, 119, 6, 111), "laser")
	g.add_reflector("RFL_02", Vector2(2342, 94))
	var pst = g.add_piston("PST_01", Vector2(2425, 230), 60.0)
	g.add_console("CON_01", Vector2(2440, 224), g4)
	g.add_hazard(Rect2(2400, 20, 250, 14), "spikes_down")
	# --- пірнання в мережу
	# лінія II: підстанція «Тихих» (необов'язкова) — полагодиш, і тривога в кварталі спадає
	var sub = g.add_cable("CBL_SUB", PackedVector2Array([Vector2(1170, 224), Vector2(1170, 64), Vector2(1244, 64), Vector2(1244, 224)]))
	sub.broken = true
	sub.dive_tier = 2
	sub.on_fixed = func():
		g.director.alert = maxf(0.0, g.director.alert - 30.0)
		g.msg(L.t("l2.sub_fixed"), U.GOOD, 4.0)
	# лінія III: головний ввід Собору над виходом — без неї вихід мертвий; усередині — сфери Сторожі
	var core = g.add_cable("CBL_CORE", PackedVector2Array([Vector2(2540, 134), Vector2(2540, 50), Vector2(2607, 50), Vector2(2607, 72)]))
	core.broken = true
	core.dive_tier = 3
	core.on_fixed = func(): core_fixed = true


func _past(g, x: float) -> bool:
	return g.players.any(func(p): return not p.is_dead() and p.global_position.x > x)


func _all_past(g, x: float) -> bool:
	return g.players.all(func(p): return p.global_position.x > x)


func objective(g) -> String:
	var k1 := Settings.key_label(1, "act")
	var k2 := Settings.key_label(2, "act")
	match g.zone:
		1:
			var p1 = g.by_id("VEC_01")
			if p1.dir < 0:
				return L.t("l2.obj.1a", [k1])
			if not _all_past(g, 400):
				return L.t("l2.obj.1b")
			return L.t("l2.obj.1c", [k1])
		2:
			if not _past(g, 680):
				return L.t("l2.obj.2a", [k2])
			if not _all_past(g, 905):
				return L.t("l2.obj.2b", [k2])
			if not _all_past(g, 1150):
				return L.t("l2.obj.2c", [k1, k2])
			return L.t("l2.obj.2d")
		3:
			var core = g.by_id("CORE_01")
			var grv = g.by_id("GRV_01")
			if core.global_position.x > 1870:
				return L.t("l2.obj.3d")
			if grv.dir > 0:
				return L.t("l2.obj.3a", [k2])
			if core.global_position.x < 1590:
				return L.t("l2.obj.3b", [k1])
			return L.t("l2.obj.3c")
		_:
			if _all_past(g, 2489) and not core_fixed:
				return L.t("l2.obj.4c", [k1])
			var pst = g.by_id("PST_01")
			var linked: bool = g.links.any(func(lk): return not lk.broken and lk.nodes[-1] == pst)
			if not linked:
				return L.t("l2.obj.4a", [k2, k1])
			return L.t("l2.obj.4b", [k2])


var core_fixed := false


func save_flags(g) -> Dictionary:
	return {"sub": not g.by_id("CBL_SUB").broken, "core": core_fixed}


func restore(g, f: Dictionary) -> void:
	if f.get("sub", false):
		g.by_id("CBL_SUB").broken = false
	if f.get("core", false):
		g.by_id("CBL_CORE").fix()


func exit_open(_g) -> bool:
	return core_fixed


func overflow_intended(_g, _gen) -> bool:
	return false


const LASER_X0 := 1350.0
var _core_burn := 0.0


func update(g, delta: float) -> void:
	# ядро, що лежить на лазерній підлозі при гравітації вниз, недосяжне — повертаємо на місце появи
	var c = g.by_id("CORE_01")
	var on_laser: bool = c.gdir > 0 and c.is_on_floor() and c.global_position.x > LASER_X0 - 4 and c.global_position.x < 1840 and c.global_position.y > 200
	_core_burn = _core_burn + delta if on_laser else 0.0
	if _core_burn > 1.5:
		_core_burn = 0.0
		g.core_lost(c)


func next_level() -> int:
	return 3   # Розділ 2 (заготовка — довга локація)
