extends SceneTree
## Перетворення Рейна: затиснути «біг» на місці → колесо форм → «ЗАЄЦЬ» → швидший біг; назад — «ЛИС».
var main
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
	var p = main.players[0]
	p.global_position = Vector2(760, 229)
	await create_timer(0.3).timeout
	var v_fox := await _run_speed(p)
	ev("p1_run", true)
	await create_timer(0.5).timeout
	check(p.wheel_open, "затиснутий «біг» на місці відкрив колесо форм")
	ev("p1_right", true)
	await create_timer(0.1).timeout
	ev("p1_right", false)
	await create_timer(0.05).timeout
	ev("p1_run", false)
	await create_timer(0.1).timeout
	check(p.form == "hare" and not p.wheel_open, "вибрано зайця, колесо закрилось (%s)" % p.form)
	p.global_position = Vector2(760, 229)
	await create_timer(0.3).timeout
	var v_hare := await _run_speed(p)
	check(v_hare > v_fox * 1.8, "заєць біжить швидше (%.0f проти %.0f)" % [v_hare, v_fox])
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _run_speed(p) -> float:
	ev("p1_right", true)
	ev("p1_run", true)
	await create_timer(0.5).timeout
	var v: float = absf(p.velocity.x)
	ev("p1_right", false)
	ev("p1_run", false)
	await create_timer(0.4).timeout
	return v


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
