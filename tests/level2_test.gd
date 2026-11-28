extends SceneTree
## Автотест рівня 02 «Злам у реальному часі».
##   godot --headless --path . -s tests/level2_test.gd
## Без --headless зберігає скриншоти в user://shots_l2/.

var main
var fails := 0
var out := "user://shots_l2/"


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 2
	st.consequences = false
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func wait(t: float) -> void:
	await create_timer(t).timeout


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	root.get_texture().get_image().save_png(out + name + ".png")


func ev(a: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(a):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return


func tap(a: String) -> void:
	ev(a, true)
	await process_frame
	await process_frame
	await process_frame
	ev(a, false)
	await process_frame


func key(code: int) -> void:
	for pr in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pr
		Input.parse_input_event(e)
		await process_frame


func tp(pid: int, pos: Vector2) -> void:
	var p = main.players[0]
	p.global_position = pos
	p.velocity = Vector2.ZERO


func P(i: int):
	return main.players[0]   # кооп прибрано: обидві ролі — у Рейна


func O(id: String):
	return main.by_id(id)


## P1: радіальне меню на об'єкті → n разів «вправо» → підтвердити.
func p1_radial(rights: int) -> void:
	await tap("p1_act")
	await wait(0.1)
	for i in rights:
		await tap("p1_right")
	await tap("p1_act")
	await wait(0.1)


## P2: «НЕ» на логічному об'єкті поруч.
func p2_not() -> void:
	await tap("solo_lit")
	await wait(0.15)
	await key(KEY_ENTER)
	await wait(0.15)


func _run() -> void:
	await wait(1.0)
	check(main.info.n == 2 and main.unlock_vector and main.unlock_not, "рівень 02 завантажено, ВЕКТОР і НЕ відкриті")
	await shot("00_start")
	# ---------------- зона 1: катапульта через прірву
	tp(1, Vector2(206, 230))
	await wait(0.4)
	await p1_radial(1)   # ↑ → ↗
	check(O("VEC_01").dir == 1, "P1 задав катапульті напрямок ↗")
	await shot("01_vector_radial")
	tp(1, Vector2(228, 228))
	await wait(1.4)
	check(P(1).global_position.x > 400 and not P(1).is_dead(), "катапульта перекинула через прірву (x=%.0f)" % P(1).global_position.x)
	tp(1, Vector2(512, 230))
	await wait(0.4)
	await p1_radial(0)   # ↑
	check(O("VEC_02").dir == 0, "друга катапульта → ↑")
	tp(1, Vector2(530, 228))
	ev("p1_right", true)
	await wait(1.6)
	ev("p1_right", false)
	check(P(1).global_position.x > 582 and not P(1).is_dead(), "катапульта ↑ перекинула через стіну (x=%.0f)" % P(1).global_position.x)
	# ---------------- зона 2: фазові групи
	tp(1, Vector2(630, 230))
	tp(2, Vector2(645, 230))
	await wait(0.5)
	await p2_not()
	check(not O("PH_A1").solid and not O("PH_A2").solid, "НЕ на групі A: двері й міст прохідні")
	await shot("02_phase_open")
	tp(1, Vector2(705, 230))
	tp(2, Vector2(688, 230))
	await wait(0.4)
	await p2_not()
	check(O("PH_A2").solid and O("PH_A1").solid, "ще раз НЕ: міст і двері знову тверді")
	check(not P(1).is_dead() and not P(2).is_dead(), "нікого не розчавило")
	tp(1, Vector2(850, 228))
	await wait(0.4)
	check(P(1).is_on_floor() and not P(1).is_dead(), "по фазовому мосту можна йти")
	tp(1, Vector2(962, 230))
	tp(2, Vector2(1001, 230))
	await wait(0.4)
	await p2_not()
	await p1_radial(1)
	check(not O("PH_B1").solid and not O("PH_B2").solid and O("VEC_03").dir == 1, "група B прохідна, катапульта ↗")
	tp(1, Vector2(985, 228))
	await wait(1.4)
	check(P(1).global_position.x > 1150 and not P(1).is_dead(), "пролетів крізь фазові двері над прірвою (x=%.0f)" % P(1).global_position.x)
	# конфлікт: P2 всередині дверей, коли вони твердіють
	tp(2, Vector2(1017, 230))
	await wait(0.2)
	main.logic_not(O("PH_B1"))
	await wait(0.2)
	check(P(2).is_dead(), "конфлікт: гравця в дверях, що затверділи, розчавлено")
	await wait(1.5)
	# ---------------- зона 3: інверсія гравітації
	await wait(1.3)
	tp(1, Vector2(1302, 230))
	tp(2, Vector2(1290, 230))
	O("CORE_01").global_position = Vector2(1316, 222)
	await wait(0.5)
	await p2_not()
	check(O("GRV_01").dir == -1, "НЕ на полі: гравітація вгору")
	tp(2, Vector2(1303, 230))
	await wait(1.2)
	check(P(1).gdir == -1 and P(1).global_position.y < 40, "P1 «впав» на стелю (y=%.0f)" % P(1).global_position.y)
	check(O("CORE_01").global_position.y < 40, "ядро теж на стелі")
	await shot("03_gravity_up")
	tp(1, Vector2(1452, 20))
	await wait(0.4)
	await p1_radial(3)   # ↘
	check(O("VEC_04").dir == 3, "стельова катапульта → ↘")
	O("CORE_01").global_position = Vector2(1475, 27)
	O("CORE_01").velocity = Vector2.ZERO
	await wait(1.6)
	check(O("CORE_01").global_position.x > 1580 and O("CORE_01").global_position.y < 60, "ядро перелетіло діру в небо (x=%.0f)" % O("CORE_01").global_position.x)
	tp(1, Vector2(1475, 20))
	await wait(1.4)
	check(P(1).global_position.x > 1580 and not P(1).is_dead(), "P1 перелетів діру в небо (x=%.0f)" % P(1).global_position.x)
	# діра в небо вбиває
	tp(2, Vector2(1540, 21))
	await wait(1.0)
	check(P(2).is_dead(), "хто ступив у діру — падає в небо")
	await wait(1.5)
	# плита і ворота
	# гравець на плиті НЕ відчиняє ворота — тільки ядро
	tp(2, Vector2(1915, 230))
	await wait(0.4)
	check(not O("PLT_01").pressed and not O("GATE_01").gate_open, "гравець на плиті ворота не відчиняє")
	tp(2, Vector2(1880, 230))
	O("CORE_01").global_position = Vector2(1915, 215)
	O("CORE_01").velocity = Vector2.ZERO
	await wait(1.2)
	check(O("PLT_01").pressed and O("GATE_01").gate_open, "ядро на плиті — ворота відчинені")
	await shot("04_gate")
	O("CORE_01").global_position = Vector2(1880, 215)
	await wait(1.0)
	check(not O("GATE_01").gate_open, "ядро зняли — ворота зачиняються")
	O("CORE_01").global_position = Vector2(1915, 215)
	O("GRV_01").dir = 1
	await wait(1.0)
	# ---------------- зона 4: сканер, НЕ на генераторі, промінь, поршень
	# стіна уступу поршня слизька: не вчепитись (раніше на уступ залазили без поршня)
	tp(1, Vector2(2483, 190))
	P(1).velocity = Vector2(60, 0)
	ev("p1_right", true)
	await wait(0.1)
	check(P(1).wall == 0, "до стіни уступу не вчепитись (wall=%d)" % P(1).wall)
	ev("p1_right", false)
	tp(1, Vector2(2002, 230))
	tp(2, Vector2(2006, 230))
	await wait(0.5)
	var sc = O("SCN_01")
	# ухилення: сканер зупинився і сканує місце, де гравців уже немає — нікого не бачить
	sc.bx = 2160.0
	sc.alarm_t = 0.0
	sc.phase = sc.WARN
	sc.phase_t = sc.WARN_T
	await wait(sc.WARN_T + 0.3)
	check(sc.alarm_t == 0.0, "відбіг від жовтого кільця — сканер не помітив")
	tp(1, Vector2(2002, 230))
	tp(2, Vector2(2006, 230))
	sc.bx = P(1).center().x
	sc.alarm_t = 0.0
	sc.phase = sc.SCAN
	sc.phase_t = sc.SCAN_T
	await wait(0.3)
	check(sc.alarm_t > 0 and main.director.bots.size() > 0, "сканер помітив гравця → тривога і боти")
	main.director.active.erase("bots")
	main.director.bots.clear()
	await wait(3.2)
	tp(2, Vector2(2130, 230))
	ev("p1_down", true)
	await wait(0.3)
	sc.bx = 2130.0
	sc.dir = 1
	sc.alarm_t = 0.0
	sc.phase = sc.SCAN
	sc.phase_t = sc.SCAN_T
	await wait(0.15)
	check(sc.alarm_t == 0.0, "присів за укриттям — сканер не бачить")
	# спершу завершуємо фазу SCAN, лише тоді встаємо — інакше P2 інколи встає під променем,
	# його помічають, приходять боти й убивають обох (через це тест зони 4 був нестабільним)
	sc.phase = sc.SWEEP
	sc.phase_t = 5.0
	ev("p1_down", false)
	await wait(0.2)
	# сталий ритм дрона: після сканування — завжди рівно SWEEP_T безпечного руху (можна розрахувати перебіжку)
	sc.phase = sc.SCAN
	sc.phase_t = 0.01
	await wait(0.1)
	check(sc.phase == sc.SWEEP and absf(sc.phase_t - sc.SWEEP_T) < 0.15, "цикл дрона сталий: %.2f с безпечно" % sc.phase_t)
	sc.phase_t = 5.0
	tp(2, Vector2(1994, 230))
	# P1 — ПОЗА зоною сканера (2095–2420): інакше залишок фази SCAN або сканер, що ввімкнувся
	# після 7 с зламу, «бачить» P1 → боти → P1 гине → захоплення генератора падає (нестабільний тест)
	tp(1, Vector2(1990, 230))
	await wait(0.4)
	await p2_not()
	check(not sc.active(), "P2 зламав сканер (НЕ)")
	# далі перевіряємо головоломку (генератор → відбивач → поршень), а не втечу від ботів:
	# сканер вимкнено надовго, патруль прибрано — випадкова смерть більше не ламає ланцюжок
	sc.off_t = 30.0
	main.director.active.erase("bots")
	main.director.bots.clear()
	# побітове НЕ на генераторі → переповнення
	tp(2, Vector2(2076, 230))
	await wait(0.3)
	check(main._shift_value(O("GEN_04"), "NOT", 0) == 254, "НЕ 0000 0001 = 1111 1110 (254)")
	await tap("solo_lit")
	await wait(0.15)
	await tap("p1_right")
	await tap("p1_right")
	await key(KEY_ENTER)
	await wait(1.4)
	check(O("GEN_04").reboot > 0, "НЕ на генераторі → переповнення і вибух")
	var tw := 0.0
	while not O("GEN_04").online() and tw < 8.0:
		await wait(0.2)
		tw += 0.2
	sc.off_t = 30.0   # далі не заважає
	# промінь: генератор → відбивач на мосту → поршень
	tp(1, Vector2(2040, 230))
	await wait(0.3)
	await p1_radial(0)
	check(P(1).pending.size() == 1, "P1 захопив адресу ГЕНЕРАТОРА 04")
	tp(1, Vector2(2330, 112))
	await wait(0.4)
	await p1_radial(0)
	tp(1, Vector2(2445, 230))
	await wait(0.4)
	await p1_radial(0)
	var pst = O("PST_01")
	var linked: bool = main.links.any(func(lk): return not lk.broken and lk.nodes[-1] == pst)
	check(linked, "промінь ГЕНЕРАТОР 04 → ВІДБИВАЧ 02 → ПОРШЕНЬ 01 (через лазер не ріжеться)")
	await shot("05_link_piston")
	# поршень: 16 кВт — у стельові шипи
	tp(1, Vector2(2465, 230))
	tp(2, Vector2(2450, 230))
	await wait(0.4)
	await tap("solo_lit")
	await wait(0.15)
	await key(KEY_4)
	await key(KEY_ENTER)
	await wait(1.0)
	check(P(1).is_dead(), "16 кВт: підкинуло на 192 px — у стельові шипи")
	var tw2 := 0.0
	while (P(1).is_dead() or P(2).is_dead()) and tw2 < 6.0:
		await wait(0.2)
		tw2 += 0.2
	await wait(0.3)
	tp(2, Vector2(2450, 230))
	await wait(0.4)
	await tap("solo_lit")
	await wait(0.15)
	await tap("p1_right")
	await key(KEY_4)
	await key(KEY_ENTER)
	await wait(1.6)
	# поршень: 4 кВт — замало
	tp(1, Vector2(2465, 230))
	tp(2, Vector2(2450, 230))
	await wait(0.4)
	await tap("solo_lit")
	await wait(0.15)
	await key(KEY_2)
	await key(KEY_ENTER)
	await wait(1.5)
	check(P(1).global_position.y > 200, "4 кВт: підкинуло лише на 48 px — уступ недосяжний")
	# скидаємо в 1 кВт: >> 2
	await tap("solo_lit")
	await wait(0.15)
	await tap("p1_right")
	await key(KEY_2)
	await key(KEY_ENTER)
	await wait(0.6)
	check(O("GEN_04").val == 1, ">> 2 повернув 1 кВт")
	tp(1, Vector2(2465, 230))
	tp(2, Vector2(2452, 230))
	await wait(0.4)
	await tap("solo_lit")
	await wait(0.15)
	await key(KEY_3)
	ev("p1_right", true)
	ev("p1_right", true)
	await key(KEY_ENTER)
	await wait(0.25)
	await wait(1.6)
	ev("p1_right", false)
	ev("p1_right", false)
	await shot("06_piston_launch")
	check(P(1).global_position.x > 2490 and P(1).global_position.y < 145 and not P(1).is_dead(), "8 кВт: P1 на уступі (%.0f, %.0f)" % [P(1).global_position.x, P(1).global_position.y])
	check(P(2).global_position.x > 2490 and P(2).global_position.y < 145 and not P(2).is_dead(), "8 кВт: P2 на уступі (%.0f, %.0f)" % [P(2).global_position.x, P(2).global_position.y])
	# під живленням поршень підкидає знову кожні 4 с
	var pst4 = O("PST_01")
	pst4.fire_t = 0.05
	await wait(0.15)
	check(pst4.power > 0 and pst4.fire_t > 3.5, "поршень під живленням стріляє повторно (кожні %.0f с)" % pst4.PERIOD)
	# головний ввід Собору (лінія III) — без ремонту вихід мертвий
	check(not main.exit_is_open, "без лінії III вихід не працює")
	tp(1, Vector2(2540, 139))
	await wait(0.4)
	await tap("p1_act")
	await wait(1.1)
	var d = main.dive
	check(d.active and d.tier == 3 and d.enemies.size() > 0, "лінія III: пірнання зі сферами Сторожі")
	d.debug_skip_fly()
	await wait(0.2)
	await tap("solo_lit")      # Овен заземлює — гарячі жили безпечні
	for i in d.wires:
		if d.order[i] == d.target[i]:
			continue
		var j: int = d.order.find(d.target[i])
		while d.sel != i:
			await tap("p1_down")
		await tap("p1_act")
		while d.sel != j:
			await tap("p1_down")
		await tap("p1_act")
	await wait(2.0)
	check(main.exit_is_open, "лінію III полагоджено — вихід живий")
	# вихід
	tp(1, Vector2(2600, 140))
	tp(2, Vector2(2612, 140))
	await wait(0.8)
	check(main.won, "обидва на виході → рівень 02 пройдено")
	await shot("07_win")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(fails)
