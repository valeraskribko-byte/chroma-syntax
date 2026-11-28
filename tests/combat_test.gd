extends SceneTree
## Автотест бою: удар кулаком, HP героя, шкода ботів залежно від складності й сили.
##   godot --headless --path . -s tests/combat_test.gd

var main
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 2
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _run()
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func wait(t: float) -> void:
	await create_timer(t).timeout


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
	for i in 3:
		await process_frame
	ev(a, false)
	await process_frame


func _run() -> void:
	await wait(1.0)
	var d = main.director
	var p1 = main.players[0]
	p1.global_position = Vector2(470, 230)
	p1.spawn_t = 0.0
	d.trigger("bots")
	await wait(0.1)
	check(d.bots.size() > 0, "з'явився патруль")
	var b = d.bots[0]
	b.p.x = 488.0
	b.stun = 5.0                     # бот стоїть — б'ємо його
	p1.face = 1
	var hp0: float = b.hp
	await tap("p1_punch")
	await wait(0.05)
	check(b.hp < hp0, "удар кулаком знімає HP бота (%.0f → %.0f)" % [hp0, b.hp])
	var n := 0
	while b.alive and n < 12:
		b.p.x = p1.global_position.x + 16.0
		await wait(p1.PUNCH_CD + 0.02)
		await tap("p1_punch")
		n += 1
	check(not b.alive, "кілька ударів знищують бота (%d)" % (n + 1))
	# замах із попередженням → удар (відсоток HP, не ваншот)
	d.bots.clear()
	d.active.erase("bots")
	d.trigger("bots")
	await wait(0.1)
	var b2 = d.bots[0]
	b2.power = 1.0
	b2.stun = 0.0
	b2.atk = 0.0
	p1.hp = p1.MAX_HP
	p1.hurt_t = 0.0
	p1.spawn_t = 0.0
	b2.p.x = p1.global_position.x + 14.0
	await wait(0.1)
	check(b2.wind > 0, "бот замахується (видно попередження над головою)")
	check(p1.hp == p1.MAX_HP, "під час замаху шкоди ще немає")
	await wait(d.windup_time() + 0.1)
	var expect: float = p1.MAX_HP * d.bot_damage_frac()
	check(not p1.is_dead() and absf(p1.MAX_HP - p1.hp - expect) < 1.0, "удар бота: −%.0f HP (%.0f%%), герой живий" % [p1.MAX_HP - p1.hp, d.bot_damage_frac() * 100])
	check([0.15, 0.25, 0.38][d.dif()] <= d.bot_damage_frac(), "шкода залежить від складності")
	# ухил: ривок під час удару
	p1.hp = p1.MAX_HP
	p1.hurt_t = 0.0
	b2.atk = 0.0
	b2.wind = 0.05
	b2.wtype = 0
	p1.dash_t = 0.2
	await wait(0.1)
	check(p1.hp == p1.MAX_HP, "ривок під час удару — ухилився")
	# контрудар у жовте вікно
	p1.dash_t = 0.0
	p1.face = 1
	b2.p.x = p1.global_position.x + 14.0
	b2.wind = 0.2
	b2.wtype = 0
	b2.hp = b2.max_hp
	var hpc: float = b2.hp
	await tap("p1_punch")
	await wait(0.15)   # урон — коли долітає кулак (замах до 0.11 с)
	check(b2.stun > 0.5 and b2.hp < hpc - 40.0, "контрудар: бот оглушений, велика шкода (%.0f)" % (hpc - b2.hp))
	# червоний замах не контриться
	if b2.alive:
		b2.stun = 0.0
		b2.wind = 0.2
		b2.wtype = 1
		p1.punch_cd = 0.0
		var hpr: float = b2.hp
		await tap("p1_punch")
		await wait(0.02)
		check(b2.hp == hpr and b2.wind > 0, "червоний замах ударом не перебити")
	# регенерація після паузи без шкоди
	d.bots.clear()
	p1.hp = 50.0
	var hp_low: float = p1.hp
	p1.since_hurt = p1.REGEN_DELAY + 0.1
	await wait(0.5)
	check(p1.hp > hp_low, "HP відновлюється без шкоди")
