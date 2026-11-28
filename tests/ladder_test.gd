extends SceneTree
## Драбина в тюрмі: підйом із нижнього ярусу нагору через люк і зіскок убік стрибком.
##   godot --headless --path . -s tests/ladder_test.gd

var main
var lv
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
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	# 0) знизу: лізеш драбиною під закритий люк — кришка відкидається, вилазиш нагору
	p.global_position = Vector2(411, lv.BASE - 0.5)
	p.velocity = Vector2.ZERO
	await create_timer(0.3).timeout
	ev("p1_jump", true)
	for i in 500:
		await physics_frame
		_skip()
	ev("p1_jump", false)
	await create_timer(0.5).timeout
	check(lv.hatch_open and absf(p.global_position.y - lv.UP) < 3, "знизу відкинув кришку люка й виліз (y=%.0f)" % p.global_position.y)
	lv.hatch_open = false   # далі — як раніше: відчиняємо згори
	p.global_position = Vector2(lv.HATCH.get_center().x, lv.UP - 0.5)   # відчиняємо люк як у грі — дією згори
	await create_timer(0.3).timeout
	check(lv.on_act(main, p) and lv.hatch_open, "люк відчинено згори")
	for sx in [402.0, 406.0, 416.0, 420.0]:
		_skip()
		p.global_position = Vector2(sx, lv.BASE - 0.5)
		p.velocity = Vector2.ZERO
		p.on_ladder = false
		await create_timer(0.3).timeout
		ev("p1_jump", true)
		for i in 500:
			await physics_frame
			_skip()
		ev("p1_jump", false)
		await create_timer(0.5).timeout
		check(absf(p.global_position.y - lv.UP) < 3, "x=%d виліз нагору через люк (y=%.0f)" % [sx, p.global_position.y])
	# 2) з середини драбини стрибок убік — відпускає драбину
	p.global_position = Vector2(411, 150)
	p.velocity = Vector2.ZERO
	p.on_ladder = true
	await create_timer(0.2).timeout
	ev("p1_right", true)
	ev("p1_jump", true)
	await create_timer(0.25).timeout
	ev("p1_jump", false)
	await create_timer(0.6).timeout
	ev("p1_right", false)
	check(not p.on_ladder and p.global_position.x > 425, "зіскочив із драбини (x=%.0f, on_ladder=%s)" % [p.global_position.x, p.on_ladder])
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
