extends SceneTree
## Рівень 8 «Костниця»: Мисливець помічає героя на відкритому, не бачить у ніші; ззаду — тихе оглушення;
## гак ранить; лаз проходиться підкатом; колодязь — провалля; слід сестри — сюжет.
##   godot --headless --path . -s tests/ossuary_test.gd

var main
var lv
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 8
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	lv = main.level
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	check(lv.hunters.size() == 4, "у костниці четверо Мисливців")
	var h: Dictionary = lv.hunters[0]
	_park_others(h)
	# 1) у ніші, присівши, — не бачить, навіть коли проходить поруч
	h.x = 150.0; h.dir = 1.0; h.state = "patrol"; h.sus = 0.0
	tp(p, Vector2(11.0 * lv.S, lv.FLOOR - 1))   # ніша на 11 м = 176 px
	ev("p1_down", true)
	await wait(2.0)
	check(lv.hidden(p) and h.state != "chase", "у ніші не помітив (%s)" % h.state)
	ev("p1_down", false)
	# 2) на відкритому перед ним — погоня
	h.x = 300.0; h.dir = 1.0; h.state = "patrol"; h.sus = 0.0; h.a = 280.0; h.b = 420.0
	tp(p, Vector2(360, lv.FLOOR - 1))
	await wait(1.6)
	check(h.state in ["chase", "attack"], "на відкритому помітив і погнався (%s)" % h.state)
	# 3) гак ранить
	await wait(0.8)   # минає невразливість після попереднього удару
	p.hp = p.MAX_HP
	var hp0: float = p.hp
	tp(p, Vector2(h.x + 12, lv.FLOOR - 1))
	h.state = "chase"; h.cd = 0.0
	await wait(2.2)
	check(p.hp < hp0, "гак ранить (%.0f → %.0f)" % [hp0, p.hp])
	# 4) ззаду по необізнаному — тихе оглушення одним ударом
	p.hp = p.MAX_HP
	var h2: Dictionary = lv.hunters[1]
	h2.state = "patrol"; h2.sus = 0.0; h2.dir = 1.0; h2.x = 500.0; h2.a = 480.0; h2.b = 600.0
	h.state = "ko"
	tp(p, Vector2(h2.x - 14, lv.FLOOR - 1))
	p.face = 1
	await wait(0.05)
	lv.on_punch(main, p)
	check(h2.state == "ko", "тихе оглушення ззаду (%s)" % h2.state)
	# 5) спереду — не оглушення, а бій
	var h3: Dictionary = lv.hunters[2]
	h3.state = "patrol"; h3.sus = 0.0; h3.dir = -1.0; h3.x = lv.HALL + 200.0
	tp(p, Vector2(h3.x - 14, lv.FLOOR - 1))
	lv.on_punch(main, p)
	check(h3.state == "chase" and h3.hp == 2, "спереду — бій, а не оглушення (%s, hp %d)" % [h3.state, h3.hp])
	h3.state = "ko"
	lv.hunters[3].state = "ko"
	# 6) лаз під обвалом: стоячи не пройти, підкатом — так
	p.hp = p.MAX_HP
	var cx: float = lv.CRAWL.x * lv.S
	tp(p, Vector2(cx - 60, lv.FLOOR - 1))
	await wait(0.2)
	ev("p1_right", true)
	await wait(1.2)
	check(p.global_position.x < cx + 2, "стоячи під обвал не пролізти (x=%.0f)" % p.global_position.x)
	ev("p1_run", true)
	tp(p, Vector2(cx - 90, lv.FLOOR - 1))
	await wait(0.4)
	ev("p1_down", true)
	await wait(1.3)
	ev("p1_down", false)
	ev("p1_run", false)
	ev("p1_right", false)
	check(p.global_position.x > lv.CRAWL.y * lv.S, "підкатом проліз під обвалом (x=%.0f)" % p.global_position.x)
	# 7) колодязь — провалля
	tp(p, Vector2((lv.SHAFT.x + lv.SHAFT.y) * 0.5 * lv.S, lv.FLOOR - 4))
	var died := false
	for i in 300:
		await physics_frame
		_skip()
		died = died or p.is_dead()
	check(died, "у колодязь — загинув")
	await wait(1.6)
	# 8) слід сестри
	tp(p, Vector2(lv.TRACE_X, lv.FLOOR - 1))
	await wait(0.2)
	check(lv.on_act(main, p) and lv.trace_read, "торкнувся сліду сестри")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _park_others(keep: Dictionary) -> void:
	for q in lv.hunters:
		if q != keep:
			q.state = "ko"


func tp(p, pos: Vector2) -> void:
	p.vault_t = -1.0
	p.slide_t = 0.0
	p.global_position = pos
	p.velocity = Vector2.ZERO


func wait(t: float) -> void:
	var e := 0.0
	while e < t:
		await physics_frame
		_skip()
		e += 1.0 / 120.0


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
