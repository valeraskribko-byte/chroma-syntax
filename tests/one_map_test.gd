extends SceneTree
## Ярус 1 — одна карта (рівень 9): люк → труба, пролом → цистерна, сходи → костниця, без перезапуску сцени.
## Падіння в провал не крізь перехід — загибель. Записки й дії частин працюють у складеному рівні.
##   godot --headless --path . -s tests/one_map_test.gd

var fails := 0
var main
var p


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 9
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.8).timeout
	var lv = main.level
	p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	check(lv.parts.size() == 4 and main.world_h == 1080.0, "чотири частини, світ на 1080 px углиб")
	var scene0 = main
	# 1) водоскид: без вентиля ґрата тримає; повернув вентиль — падаєш за водою в першу трубу
	await _walk(Vector2(1975, 169), 1.2)
	check(not p.is_dead() and p.global_position.y < 175, "ґрата водоскиду замкнена — стоїш на ній (y=%.0f)" % p.global_position.y)
	tp(Vector2(1952, 169))
	await _skip(0.2)
	check(lv.on_act(main, p) and lv.parts[0].lv.drain_open, "вентиль повернуто — водоскид відкрито")
	await _walk(Vector2(1975, 169), 3.0)
	check(not p.is_dead() and p.global_position.y > 360 and p.global_position.y < 410, "за водою — упав у першу трубу (y=%.0f)" % p.global_position.y)
	# 2) записка в тупику тунелю (частина 5) — дія працює через складений рівень
	tp(Vector2(lv.parts[0].lv.dead.note_x(), 169))
	await _skip(0.3)
	await _skip(0.5)
	check(lv.parts[0].lv.dead.read, "дійшов до тупика тунелю — монолог героя")
	# 3) пролом третьої труби → виступ цистерни
	await _walk(Vector2(1974 + 2440, 270 + 239), 3.5)
	check(not p.is_dead() and p.global_position.y > 540 + 150 and p.global_position.y < 540 + 232, "пролом → упав у цистерну (y=%.0f)" % p.global_position.y)
	# 4) сходи → костниця
	var cis = lv.parts[2].lv
	cis.drained = true; cis.drain_k = 1.0; cis._apply_water(); cis.boss.state = "dead"; cis.boss.dead = 1.0
	tp(Vector2(4441 + 1336, 540 + 229))
	await _skip(0.2)
	var dirk := "p1_right"
	_key(dirk, true)
	for i in 120 * 12:   # марші туди-сюди: на майданчику розвертаємось
		await physics_frame
		_clear()
		if p.global_position.y >= 1034.0:
			break
		if OS.has_environment("DBG") and i % 60 == 0:
			print("x=%.0f y=%.0f floor=%s dir=%s" % [p.global_position.x, p.global_position.y, p.is_on_floor(), dirk])
		if p.is_on_floor() and dirk == "p1_right" and p.global_position.y > 870.0 and p.global_position.y < 900.0:
			_key(dirk, false); dirk = "p1_left"; _key(dirk, true)   # зіскочив на марш B — ліворуч
		elif p.is_on_floor() and dirk == "p1_left" and p.global_position.y > 975.0:
			_key(dirk, false); dirk = "p1_right"; _key(dirk, true)  # зіскочив на марш C — праворуч
	_key(dirk, false)
	await _skip(0.3)
	check(not p.is_dead() and absf(p.global_position.y - (810 + 230)) < 8, "сходи до крипти → у костниці (y=%.0f)" % p.global_position.y)
	check(main == scene0 and is_instance_valid(main), "без перезапуску сцени")
	# 5) провал не крізь перехід (яма з ґратами в каналізації) — загибель
	tp(Vector2(1625, 120))   # між ґратами над ямою
	var died := false
	for i in 360:
		await physics_frame
		_clear()
		died = died or p.is_dead()
	check(died, "провал не крізь перехід — загибель")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _walk(from: Vector2, sec: float) -> void:
	tp(from)
	await _skip(0.2)
	_key("p1_right", true)
	await _skip(sec)
	_key("p1_right", false)
	await _skip(0.4)


func tp(pos: Vector2) -> void:
	p.vault_t = -1.0
	p.slide_t = 0.0
	p.global_position = pos
	p.velocity = Vector2.ZERO


func _skip(t: float) -> void:
	var e := 0.0
	while e < t:
		await physics_frame
		_clear()
		e += 1.0 / 120.0


func _clear() -> void:
	main.story.queue.clear()
	main.story.line = {}
	p.hp = p.MAX_HP


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
