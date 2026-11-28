extends SceneTree
## «Тюрма»: брат → слід сестри → люк → драбина вниз → багнюка повільна → драбина вгору → паркур → вихід.
var main
var lv
var p
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 5
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	lv = main.level
	p = main.players[0]
	p.spawn_t = 0.0
	p.global_position = Vector2(lv.CELLS[1], 99.5)
	await create_timer(0.2).timeout
	lv.on_act(main, p)
	skip()
	check(lv.talked, "поговорив із братом")
	p.global_position = Vector2(lv.CELLS[2], 99.5)
	await create_timer(0.2).timeout
	lv.on_act(main, p)
	skip()
	check(lv.note_read, "прочитав електричний слід сестри")
	p.global_position = Vector2(411, 99.5)
	await create_timer(0.2).timeout
	lv.on_act(main, p)
	skip()
	await create_timer(0.2).timeout
	check(lv.hatch_open, "люк відкрито")
	check(lv._low_k < 0.05, "нижній ярус схований, поки всі нагорі")
	# униз по драбині
	ev("p1_down", true)
	await create_timer(1.6).timeout
	ev("p1_down", false)
	check(p.global_position.y > 150 and not p.is_dead(), "спустився драбиною в підвал (y=%.0f)" % p.global_position.y)
	# нижній ряд камер: прохід ліворуч і в'язень
	p.global_position = Vector2(lv.LOW_CELLS[1], lv.BASE - 0.5)
	await create_timer(0.3).timeout
	check(absf(p.global_position.y - lv.BASE) < 2, "нижній ряд камер прохідний (y=%.0f)" % p.global_position.y)
	check(lv._low_k > 0.9, "нижній ярус відкрився, коли спустився")
	lv.on_act(main, p)
	skip()
	check(lv.prisoner_talked, "поговорив із в'язнем унизу")
	# у багнюку
	p.global_position = Vector2(900, lv.SEWER - 2)
	p.velocity = Vector2.ZERO
	await create_timer(0.3).timeout
	ev("p1_right", true)
	await create_timer(0.6).timeout
	var vm: float = absf(p.velocity.x)
	ev("p1_right", false)
	check(vm > 10 and vm < p.WALK * 0.6, "багнюка сповільнює (%.0f)" % vm)
	# драбиною на уступ
	p.global_position = Vector2(1289, 260)
	p.velocity = Vector2.ZERO
	await create_timer(0.2).timeout
	ev("p1_jump", true)
	await create_timer(2.0).timeout
	ev("p1_jump", false)
	ev("p1_right", true)
	await create_timer(0.5).timeout
	ev("p1_right", false)
	check(p.global_position.y <= 171 and p.global_position.x > 1300, "вибрався драбиною на уступ (%s)" % p.global_position)
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func skip() -> void:   # гортаємо діалог (світ стоїть, поки триває розмова)
	main.story.queue.clear()
	main.story.line = {}


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func ev(a: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(a):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
