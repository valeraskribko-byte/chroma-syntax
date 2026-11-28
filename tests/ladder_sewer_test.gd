extends SceneTree
## Драбина з каналізації нагору (рівень 5, x≈1289): тримаємо W біля драбини — маємо вилізти на уступ (y≈170).
##   godot --headless --path . -s tests/ladder_sewer_test.gd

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
	p.frozen = false
	p.spawn_t = 0.0
	for start_x in [1270.0, 1289.0]:
		p.global_position = Vector2(start_x, 228.0)
		p.velocity = Vector2.ZERO
		p.on_ladder = false
		for i in 60:
			await physics_frame
			_skip()
		var y0: float = p.global_position.y
		ev("p1_right", start_x < 1280)
		ev("p1_jump", true)
		var top := 999.0
		for i in 600:
			await physics_frame
			_skip()
			if i == 20:
				ev("p1_right", false)
			top = minf(top, p.global_position.y)
			if OS.has_environment("LDBG") and i % 30 == 0:
				print("x=%.0f y=%.1f lad=%s floor=%s v=%s" % [p.global_position.x, p.global_position.y, p.on_ladder, p.is_on_floor(), p.velocity])
		ev("p1_jump", false)
		await create_timer(0.5).timeout
		check(p.global_position.y < 175, "з x=%d (y0=%.0f) виліз нагору: y=%.0f, мін. y=%.0f" % [start_x, y0, p.global_position.y, top])
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _skip() -> void:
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
