extends SceneTree
## Рівень 7 «Цистерна»: брід уповільнює, у глибокій воді тонеш, ворот спускає воду в другому залі,
## щуряча матка вразлива лише оглушеною, після неї відкривається вихід.
##   godot --headless --path . -s tests/cistern_test.gd

var main
var lv
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 7
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	lv = main.level
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	var in_a: int = lv.rats.filter(func(r): return r.x < lv.HALL).size()
	check(in_a == 0 and lv.boss.state == "sleep", "у першому залі (у воді) щурів немає, матка спить (%d)" % in_a)
	_clear_rats()
	# 1) брід — повільніше
	tp(p, Vector2(100, lv.FLOOR - 1))
	await wait(0.3)
	check(lv.speed_mult(p) < 1.0, "у воді по коліна — повільніше (%.2f)" % lv.speed_mult(p))
	# 2) глибоко — тонеш
	tp(p, Vector2(lv.HALL + 90, lv.FLOOR - 1))
	var died := false
	for i in 200:
		await physics_frame
		_skip()
		died = died or p.is_dead()
	check(died, "у залитому залі герой тоне")
	await wait(1.6)
	# 3) з броду на колону з воротом можна вибратись (стрибок + вис і підтягування)
	p.hp = p.MAX_HP
	_clear_rats()
	tp(p, Vector2(lv.WHEEL_X - 40, lv.FLOOR - 1))
	await wait(0.3)
	ev("p1_right", true)
	ev("p1_jump", true)
	var e := 0.0
	while e < 2.0:   # як гравець: щойно стоїш нагорі — відпускаєш напрямок
		await physics_frame
		_skip()
		e += 1.0 / 120.0
		if p.is_on_floor() and p.global_position.y < lv.FLOOR - 30:
			break
	ev("p1_jump", false)
	ev("p1_right", false)
	await wait(0.4)
	check(p.global_position.y < lv.FLOOR - 2.6 * lv.S + 2 and absf(p.global_position.x - lv.WHEEL_X) < 14, "виліз на колону з воротом (%.0f, %.0f)" % [p.global_position.x, p.global_position.y])
	# ворот спускає воду
	tp(p, Vector2(lv.WHEEL_X, lv.FLOOR - 2.6 * lv.S - 1))
	await wait(0.3)
	check(lv.on_act(main, p) and lv.drained, "ворот повернуто — шлюз відкрито")
	await wait(lv.DRAIN_TIME + 0.5)
	check(lv.surface(lv.HALL + 50) > lv.FLOOR, "вода в другому залі спала — дно сухе")
	_clear_rats()
	tp(p, Vector2(lv.HALL + 90, lv.FLOOR - 1))
	await wait(1.2)
	check(not p.is_dead(), "по мілкому другому залу можна йти")
	# 4) матка прокидається
	tp(p, Vector2(lv.HALL + 300, lv.FLOOR - 1))
	for i in 60:
		await physics_frame
		_skip()
	check(lv.boss.state != "sleep", "щуряча матка прокинулась (%s)" % lv.boss.state)
	# 5) не оглушена — удар не шкодить; оглушена — шкодить
	var b: Dictionary = lv.boss
	b.state = "stalk"
	b.vx = 0.0
	b.t = 0.0
	tp(p, Vector2(b.x - 18, lv.FLOOR - 1))
	p.face = 1
	var hp0: int = b.hp
	lv.on_punch(main, p)
	check(b.hp == hp0, "без оглушення матку не пробити")
	var guard := 0
	while b.dead <= 0 and guard < 12:
		guard += 1
		b.state = "stun"
		b.t = 0.0
		b.vx = 0.0
		p.hp = p.MAX_HP
		tp(p, Vector2(b.x - 18, lv.FLOOR - 1))
		p.face = 1
		lv.on_punch(main, p)
		await wait(0.05)
	check(b.dead > 0 and guard == hp0, "оглушену матку добито за %d ударів" % guard)
	check(lv.exit_open(main), "після матки вихід відкрито")
	# 6) таран ранить (нова матка для перевірки)
	b.dead = 0.0
	b.hp = 3
	b.state = "charge"
	b.t = 0.0
	b.face = -1.0
	b.vx = -240.0
	p.hp = p.MAX_HP
	tp(p, Vector2(b.x - 30, lv.FLOOR - 1))
	var hpp: float = p.hp
	for i in 40:
		await physics_frame
		_skip()
	check(p.hp < hpp, "таран матки ранить (%.0f → %.0f)" % [hpp, p.hp])
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func tp(p, pos: Vector2) -> void:
	p.vault_t = -1.0
	p.global_position = pos
	p.velocity = Vector2.ZERO


func wait(t: float) -> void:
	var e := 0.0
	while e < t:
		await physics_frame
		_skip()
		e += 1.0 / 120.0


func _clear_rats() -> void:
	for q in lv.rats:
		q.dead = 0.5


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
