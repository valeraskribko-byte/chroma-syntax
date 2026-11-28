extends SceneTree
## Потоп у каналізації (рівень 9): виліз на уступ — шлюз прориває; стоїш — накриває, погоня скидається;
## біжиш — встигаєш до вентиля й у колектор, потоп закінчено.
##   godot --headless --path . -s tests/flood_test.gd

var fails := 0
var main
var p
var lv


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
	lv = main.level.parts[0].lv
	p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	# 1) виліз на уступ — прорив
	await _climb()
	check(lv.flood_t >= 0.0, "виліз на уступ — шлюз прорвало")
	# 2) стоїш — накриває
	var died := false
	for i in 120 * 9:
		await physics_frame
		_clear()
		if p.is_dead():
			died = true
			break
	check(died, "стоїш — хвиля накриває")
	for i in 36:
		await physics_frame
		_clear()
	check(lv.flood_t < 0.0, "після загибелі вода спадає — погоня з початку")
	# 3) біжиш — встигаєш
	await create_timer(1.5).timeout
	p.spawn_t = 0.0
	await _climb()
	_key("p1_run", true)
	_key("p1_right", true)
	for i in 120 * 14:
		await physics_frame
		_clear(false)
		if p.global_position.x >= lv.VALVE_X - 2.0 and not lv.drain_open and p.is_on_floor():
			_key("p1_right", false)
			_key("p1_run", false)
			await _frames(10)
			lv.on_act(main, p)
			_key("p1_right", true)
		elif p.is_on_floor() and _gap_ahead():
			_key("p1_jump", true)
			await _frames(30)
			_key("p1_jump", false)
		if p.global_position.y > 360.0 or p.is_dead():
			break
	_key("p1_right", false)
	_key("p1_run", false)
	await _frames(60)
	check(not p.is_dead() and lv.flood_done and p.global_position.y > 360.0, "біг — встиг до вентиля й у колектор (y=%.0f)" % p.global_position.y)
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _climb() -> void:
	p.global_position = Vector2(1289, 200)
	p.velocity = Vector2.ZERO
	p.on_ladder = true
	_key("p1_jump", true)
	await _frames(150)
	_key("p1_jump", false)
	await _frames(30)


func _gap_ahead() -> bool:
	var x: float = p.global_position.x + 30.0
	var y: float = p.global_position.y + 4.0
	if x > 1985.0 and x < 2040.0:
		return false
	for r: Rect2 in main.solids_list:
		if r.has_point(Vector2(x, y)) or r.has_point(Vector2(x, y + 20.0)):
			return false
	return true


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		_clear(false)


func _clear(heal := true) -> void:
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
