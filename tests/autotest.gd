extends SceneTree
## Автотест-проходження рівня 01. Запуск:
##   godot --path . -s tests/autotest.gd            (зі скриншотами у user://shots)
##   godot --headless --path . -s tests/autotest.gd (лише перевірка логіки)

var main
var out := "user://shots/"
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame   # спершу автозавантаження Settings читає settings.cfg гравця — потім перекриваємо
	root.get_node("Settings").consequences = false   # випадкові події заважали б детермінованим перевіркам
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func wait(t: float) -> void:
	await create_timer(t).timeout


## Емулює справжню клавішу, прив'язану до дії (як фізичне натискання на клавіатурі).
func ev(a: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(a):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return


func key(code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame


func type_shift(n: String, op_right := 0) -> void:
	await tap("solo_lit")
	await wait(0.15)
	for i in op_right:
		await tap("p1_right")
	for ch in n:
		await key(KEY_0 + int(ch))
	await wait(0.1)


func tap(a: String) -> void:
	ev(a, true)
	await process_frame
	await process_frame
	await process_frame
	ev(a, false)
	await process_frame


func tp(pid: int, pos: Vector2) -> void:
	var p = main.players[0]
	p.global_position = pos
	p.velocity = Vector2.ZERO


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	root.get_texture().get_image().save_png(out + name + ".png")


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _run() -> void:
	await wait(1.0)
	await shot("00_title")
	await tap("start")
	await wait(0.5)
	# рух
	ev("p1_right", true)
	await wait(0.7)
	await tap("p1_jump")
	await wait(0.5)
	ev("p1_right", false)
	await shot("01_zone1")
	check(main.players[0].global_position.x > 80, "P1 рухається вправо (%s)" % main.players[0].global_position)
	# шахта: стрибки від стін
	tp(1, Vector2(405, 230))
	await wait(0.2)
	ev("p1_right", true)
	for i in 16:
		await tap("p1_jump")
		await wait(0.09)
	await wait(0.5)
	ev("p1_right", false)
	var p1 = main.players[0]
	check(p1.global_position.x > 420 and p1.global_position.y <= 101, "шахта пройдена стрибками від стін (%s)" % p1.global_position)
	# присід
	tp(1, Vector2(150, 230))
	await wait(0.3)
	ev("p1_down", true)
	await wait(0.2)
	check(p1.crouching and is_equal_approx(p1.hitbox().size.y, 14.0), "присід зменшує колізію")
	ev("p1_down", false)
	await wait(0.2)
	check(not p1.crouching, "встав після присіду")
	# зона 1: << 1
	tp(1, Vector2(440, 100))
	tp(2, Vector2(452, 100))
	await wait(0.4)
	await type_shift("1")
	await shot("02_terminal")
	await key(KEY_ENTER)
	await wait(1.6)
	check(main.gens[0].val == 2 and main.doors[0].latched, "GEN_01 << 1 = 2 kW → DOOR_01 відчинено")
	await shot("03_door1_open")
	# зона 2: прямий промінь ріжеться лазером
	tp(1, Vector2(672, 230))
	tp(2, Vector2(660, 230))
	await wait(0.4)
	await tap("p1_act")
	await tap("p1_act")
	tp(1, Vector2(1185, 230))
	await wait(0.3)
	var exc0: int = main.exceptions
	await tap("p1_act")
	await tap("p1_act")
	await wait(0.1)
	await shot("04_segfault")
	check(main.exceptions == exc0 + 1, "прямий промінь → SEGFAULT")
	await wait(1.4)
	# правильний ланцюг через відбивач
	tp(1, Vector2(672, 230))
	await wait(0.3)
	await tap("p1_act")
	await tap("p1_act")
	tp(1, Vector2(890, 130))
	await wait(0.4)
	await tap("p1_act")
	await tap("p1_act")
	tp(1, Vector2(1185, 230))
	await wait(0.4)
	await tap("p1_act")
	await tap("p1_act")
	await wait(0.15)
	await shot("05a_link_shoot")
	await wait(0.2)
	check(main.doors[1].power == 1 and not main.doors[1].latched, "Address_Link GEN_02 → RFL_01 → DOOR_02 (1/4 kW)")
	tp(1, Vector2(660, 230))   # до GEN_02 (у коопі тут чекав Овен)
	await wait(0.3)
	await type_shift("2")
	await key(KEY_ENTER)
	await wait(0.8)
	check(main.gens[1].val == 4 and main.doors[1].latched, "GEN_02 << 2 = 4 kW → DOOR_02 відчинено")
	await shot("05_zone2_link")
	await wait(1.0)
	# зона 3: OVERFLOW
	tp(1, Vector2(1300, 230))
	tp(2, Vector2(1355, 230))
	await wait(0.6)
	await shot("06_zone3")
	await type_shift("5")
	await shot("07_overflow_preview")
	await key(KEY_ENTER)
	await wait(0.5)
	await shot("08a_shift_register")
	await wait(0.62)
	await shot("08_overflow_boom")
	await wait(1.2)
	await shot("09_after_boom")
	check(not main.debris_alive, "OVERFLOW зруйнував стіну уламків")
	# UNDERFLOW після перезавантаження GEN_03
	var tw := 0.0
	while (not main.gens[2].online() or main.gens[2].charging) and tw < 12.0:
		await wait(0.2)
		tw += 0.2
	await wait(0.3)
	tp(2, Vector2(1355, 230))
	await wait(0.3)
	await type_shift("1", 1)
	await key(KEY_ENTER)
	await wait(2.0)
	check(main.blackout > 0 and main.crawlers.size() == 3, "UNDERFLOW → блекаут і вороги з нічним зором (blackout=%.1f, crawlers=%d, gen=%d)" % [main.blackout, main.crawlers.size(), main.gens[2].val])
	await shot("10_underflow")
	await wait(7.0)
	check(main.blackout <= 0, "блекаут закінчився")
	# підйомник знеструмлено → Рейн пірнає в мережу й лагодить обрив (GridDive)
	tp(1, Vector2(1700, 229))
	await wait(0.4)
	check(not main.exit_is_open, "без ремонту лінії підйомник не працює")
	await tap("p1_act")
	await wait(1.1)
	check(main.dive.active and main.players[0].diving, "Рейн пірнув у розірвану лінію")
	main.dive.debug_skip_fly()
	await wait(0.2)
	check(main.dive.phase == "repair", "дістався місця обриву → ремонт")
	await shot("12_dive_repair")
	var d = main.dive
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
	check(not d.active and not main.cables[2].broken, "жили розставлено → обрив усунено")
	check(main.exit_is_open, "підйомник ожив — вихід відкрито")
	# вихід
	tp(1, Vector2(1838, 230))
	tp(2, Vector2(1852, 230))
	await wait(0.8)
	check(main.won, "обидва біля EXIT → рівень пройдено")
	await shot("13_win")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	print("shots: ", ProjectSettings.globalize_path(out))
	quit(fails)
