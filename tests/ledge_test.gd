extends SceneTree
## Вис на краю й підтягування: герой із розбігу стрибає на вагон (46 px) і має опинитися на даху.
##   godot --headless --path . -s tests/ledge_test.gd

var main
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 3
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var p = main.players[0]
	var r: Rect2
	for pr in main.info.props:
		if pr[1] == "train":
			r = pr[0]
			break
	check(r.size.x > 0, "на маршруті є вагон")
	p.global_position = Vector2(r.position.x - 30, 229)
	p.spawn_t = 0.0
	await create_timer(0.3).timeout
	ev("p1_right", true)
	await create_timer(0.15).timeout
	ev("p1_jump", true)
	await create_timer(0.1).timeout
	ev("p1_jump", false)
	var hung := false
	for i in 90:
		await physics_frame
		hung = hung or p.hang_side != 0 or p.mantle_t >= 0.0
	ev("p1_right", false)
	await create_timer(0.3).timeout
	check(hung, "вхопився за край вагона")
	check(p.global_position.y <= r.position.y + 1 and p.global_position.x > r.position.x, "підтягнувся на дах (y=%.0f, дах %.0f)" % [p.global_position.y, r.position.y])
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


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
