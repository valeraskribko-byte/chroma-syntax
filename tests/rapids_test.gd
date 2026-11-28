extends SceneTree
## Бурхливий потік у трубах (рівень 9): без жодного натискання течія несе героя в підкаті; хто вчасно стрибає
## через завали й пролом — проходить усю ділянку до водовипуску живим.
##   godot --headless --path . -s tests/rapids_test.gd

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
	p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	var x0 := 1974.0 + 90.0
	p.global_position = Vector2(x0, 399)
	p.velocity = Vector2.ZERO
	await _frames(180)
	check(p.global_position.x - x0 > 150.0 and p.slide_t > 0.0, "течія несе без натискань, у підкаті (зсув %.0f px)" % (p.global_position.x - x0))
	# бот: стрибає, коли попереду завал або яма
	p.global_position = Vector2(x0, 399)
	p.velocity = Vector2.ZERO
	await _frames(20)
	var t := 0
	for i in 120 * 20:
		await physics_frame
		_clear()
		if p.is_on_floor() and _block_ahead():
			_key("p1_jump", true)
			for k in 24:
				await physics_frame
			_key("p1_jump", false)
		if p.global_position.x > 1974.0 + 2360.0 or p.is_dead():
			t = i
			break
	check(not p.is_dead() and p.global_position.x > 1974.0 + 2360.0, "пройшов потік до водовипуску (x=%.0f, %.1f с)" % [p.global_position.x - 1974.0, t / 120.0])
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _block_ahead() -> bool:
	var x: float = p.global_position.x + 40.0
	var y: float = p.global_position.y
	var ground := false
	for r: Rect2 in main.solids_list:
		if r.has_point(Vector2(x, y - 6.0)) and r.size.y < 30.0:
			return true
		if r.has_point(Vector2(x, y + 4.0)) or r.has_point(Vector2(x, y + 24.0)):
			ground = true
	var lx := x - 1974.0
	return not ground and not (lx > 540.0 and lx < 700.0) and not (lx > 1480.0 and lx < 1640.0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		_clear()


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
