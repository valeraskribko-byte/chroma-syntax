extends SceneTree
## Кліпи переходів ярусу 1 (рівень 9) для --write-movie:  ... -s tools/onemap2_rec.gd -- <t1|t2|t3>
##   t1 — водоскид: до вентиля, повернути, ґрата падає, за водою вниз у трубу
##   t2 — водовипуск: з труби на драбину й униз по стіні цистерни (камера відходить)
##   t3 — сходи до крипти: марші туди-сюди до костниці

const FPS := 30
var main
var p


func _initialize() -> void:
	_run()


func _run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	if OS.has_environment("LANG_EN"):
		st.lang = "en"
	st.level = 9
	st.cam_zoom = 1.8
	main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	await _wait(0.6)
	p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	var lv = main.level
	match mode:
		"t1":
			await _tp(Vector2(1880, 169))
			await _walk_to("p1_right", func(): return p.global_position.x >= 1950.0)
			_tap("p1_act")
			await _wait(1.4)
			await _walk_to("p1_right", func(): return p.global_position.y > 395.0, 5.0)
			await _hold("p1_right", 1.2)
		"t2":
			await _tp(Vector2(4380, 509))
			await _walk_to("p1_right", func(): return p.global_position.x >= 4462.0)
			_key("p1_down", true)
			for i in FPS * 6:
				await _wait(1.0 / FPS)
				if p.global_position.y > 730.0:
					break
			_key("p1_down", false)
			await _hold("p1_right", 1.0)
		"t3":
			var cis = lv.parts[2].lv
			cis.drained = true; cis.drain_k = 1.0; cis._apply_water(); cis.boss.state = "dead"; cis.boss.dead = 1.0
			await _tp(Vector2(5740, 769))
			var d := "p1_right"
			_key(d, true)
			for i in FPS * 12:
				await _wait(1.0 / FPS)
				if p.global_position.y >= 1036.0 and p.global_position.x > 5960.0:
					break
				if p.is_on_floor() and d == "p1_right" and p.global_position.y > 870.0 and p.global_position.y < 900.0:
					_key(d, false); d = "p1_left"; _key(d, true)
				elif p.is_on_floor() and d == "p1_left" and p.global_position.y > 975.0:
					_key(d, false); d = "p1_right"; _key(d, true)
			_key(d, false)
			await _wait(0.6)
	quit()


func _tp(pos: Vector2) -> void:
	p.global_position = pos
	p.velocity = Vector2.ZERO
	await _wait(0.8)


func _walk_to(key: String, done: Callable, limit := 4.0) -> void:
	_key(key, true)
	for i in int(limit * FPS):
		await _wait(1.0 / FPS)
		if done.call():
			break
	_key(key, false)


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
