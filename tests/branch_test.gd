extends SceneTree
## Частини ярусу 1 окремо (як будівельні блоки рівня 9): спуск (люк / провал / сходи) — вихід частини,
## а прохід далі — тупик із запискою, яку можна прочитати. Сам ярус як одна карта — tests/one_map_test.gd.
##   godot --headless --path . -s tests/branch_test.gd

var fails := 0
var st


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	st = root.get_node("Settings")
	st.consequences = false
	# [рівень, старт біля спуску, підлога, наступний, злити воду]
	for c in [[5, 1960.0, 169.0, 6, false], [6, 2440.0, 239.0, 7, false], [7, 1216.0 + 120.0, 229.0, 8, true]]:
		var main = await _boot(c[0], c[4])
		# записка в тупику
		var lv = main.level
		var p = main.players[0]
		p.global_position = Vector2(lv.dead.note_x(), c[2])
		p.velocity = Vector2.ZERO
		await _frames(main, 20)
		check(lv.dead.read, "рівень %d: у тупику — монолог героя" % c[0])
		main.story.queue.clear(); main.story.line = {}
		if c[0] == 5:   # водоскид: спершу вентиль
			p.global_position = Vector2(lv.VALVE_X, c[2])
			await _frames(main, 10)
			check(lv.on_act(main, p) and lv.drain_open, "рівень 5: вентиль повернуто")
		# спуск
		p.global_position = Vector2(c[1], c[2])
		p.velocity = Vector2.ZERO
		_key("p1_right", true)
		var ok := false
		for i in 360:
			await physics_frame
			if main.won or int(st.level) == c[3]:
				ok = true
				break
		_key("p1_right", false)
		check(ok and not p.is_dead(), "рівень %d: спуск — вихід частини" % c[0])
		await create_timer(0.8).timeout
		if is_instance_valid(current_scene):
			current_scene.queue_free()
		await process_frame
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _boot(lvl: int, drain: bool):
	st.level = lvl
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(0.6).timeout
	if drain:
		main.level.drained = true; main.level.drain_k = 1.0; main.level._apply_water()
		main.level.boss.state = "dead"; main.level.boss.dead = 1.0
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	return main


func _frames(main, n: int) -> void:
	for i in n:
		await physics_frame
		main.story.queue.clear()
		main.story.line = {}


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
