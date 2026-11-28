extends SceneTree
## Кліпи «після правок» ярусу 1 (рівень 9) для --write-movie:  ... -s tools/fix_rec.gd -- <mode>
## hatch · torches · monolog · pipe2 · breach · winch · drained · ossuary

const FPS := 30
var main
var p
var _clear := true


func _initialize() -> void:
	_run()


func _run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 9
	st.cam_zoom = 1.8
	main = load("res://scenes/main.tscn").instantiate()
	if mode != "monolog":
		main.set_meta("trailer", true)
	root.add_child(main)
	await _wait(0.6)
	p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	var lv = main.level
	var cis = lv.parts[2].lv
	match mode:
		"hatch":   # знизу драбиною — кришка люка відкидається
			await _tp(Vector2(411, 184))
			_key("p1_jump", true)
			await _wait(3.2)
			_key("p1_jump", false)
			await _wait(0.6)
		"torches":
			await _tp(Vector2(1832, 169))
			await _hold("p1_right", 2.6)
			await _wait(0.4)
		"monolog":
			await _tp(Vector2(2470, 169))
			_clear = false   # монолог героя має лишитися в кадрі
			await _hold("p1_right", 1.2)
			await _wait(3.4)
		"pipe2":
			await _tp(Vector2(1974 + 740, 270 + 199))
			await _hold("p1_right", 3.2)
		"breach":
			await _tp(Vector2(1974 + 1700, 270 + 239))
			_key("p1_run", true)
			_key("p1_right", true)
			for i in FPS * 3:
				await _wait(1.0 / FPS)
				if p.global_position.x > 1974 + 1786 and p.is_on_floor():
					_tap("p1_jump")
			_key("p1_right", false)
			_key("p1_run", false)
			await _wait(0.5)
		"winch":
			await _tp(Vector2(4441 + 470, 540 + 229))
			await _wait(0.3)
			p.global_position = Vector2(4441 + 505, 540 + 188)
			await _wait(0.6)
			_tap("p1_act")
			await _wait(3.4)
		"drained":
			cis.drained = true; cis.drain_k = 1.0; cis._apply_water(); cis.boss.state = "dead"; cis.boss.dead = 1.0
			await _tp(Vector2(4441 + 700, 540 + 229))
			await _hold("p1_right", 3.0)
		"ossuary":
			for h in lv.parts[3].lv.hunters:
				h.cd = 99.0
			await _tp(Vector2(5811 + 120, 810 + 229))
			await _hold("p1_right", 3.4)
	quit()


func _tp(pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	await _wait(0.9)


func _hold(key: String, t: float) -> void:
	_key(key, true)
	await _wait(t)
	_key(key, false)


func _tap(key: String) -> void:
	_key(key, true)
	await process_frame
	_key(key, false)


func _wait(t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		if _clear:
			main.story.queue.clear()
			main.story.line = {}
		main.zone_card = 0.0
		if p != null:
			p.hp = p.MAX_HP


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
