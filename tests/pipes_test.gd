extends SceneTree
## Рівень 6 «Труби»: щурі кусають і гинуть від удару/підкату, перекид при падінні в нижню трубу,
## прохід другою трубою без підкату, стрибок над проломом.
##   godot --headless --path . -s tests/pipes_test.gd      (без --headless — ще й кадри art/source/pipes_*.png)

var main
var lv
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 6
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	lv = main.level
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	check(lv.rats.size() >= 9, "у трубах є щурі (%d)" % lv.rats.size())

	# 1) щур підбігає й кусає того, хто стоїть
	_skip_dialog()
	p.global_position = Vector2(2650, 239)   # у трубах тепер течія несе героя — кусають у бічному тупику, де течії нема
	p.velocity = Vector2.ZERO
	var hp0: float = p.hp
	for i in 150:
		await physics_frame
		_skip_dialog()
	check(p.hp < hp0, "щур укусив (hp %.0f → %.0f)" % [hp0, p.hp])
	snap("rats")

	# 2) удар кулаком убиває щура перед героєм
	var r: Dictionary = lv.rats.filter(func(q): return q.dead <= 0)[0]
	p.global_position = Vector2(r.x - 10, lv._seg(r.x)[2] - 1)
	p.face = 1
	r.vx = 0.0
	main.punch(p)
	check(r.dead > 0, "удар убив щура")

	# 3) падіння з першої труби в другу з напрямком — перекид
	_clear_rats()
	p.hp = p.MAX_HP
	p.global_position = Vector2(470, 129)
	p.velocity = Vector2.ZERO
	await create_timer(0.2).timeout
	ev("p1_run", true)
	ev("p1_right", true)
	var rolled := false
	for i in 260:   # фізика — 120 Гц
		await physics_frame
		_skip_dialog()
		rolled = rolled or p.roll_t > 0
	check(rolled, "перекид при падінні в нижню трубу")

	# 4) друга труба прохідна без підкату (просілу ділянку прибрано)
	_clear_rats()
	p.hp = p.MAX_HP
	p.global_position = Vector2(700, 199)
	p.velocity = Vector2.ZERO
	await create_timer(0.1).timeout
	ev("p1_right", true)
	for i in 400:
		await physics_frame
		_skip_dialog()
	ev("p1_right", false)
	check(p.global_position.x > 930, "друга труба прохідна без підкату (x=%.0f)" % p.global_position.x)

	# 5) стрибок над проломом
	_clear_rats()
	p.hp = p.MAX_HP
	p.vault_t = -1.0   # перескок через завал міг ще тривати — він сам веде позицію
	p.global_position = Vector2(1700, 239)
	p.velocity = Vector2.ZERO
	await create_timer(0.1).timeout
	ev("p1_run", true)
	ev("p1_right", true)
	var jumped := -1
	for i in 240:
		await physics_frame
		_skip_dialog()
		if jumped < 0 and p.global_position.x > 1788:
			jumped = i
			ev("p1_jump", true)
		if jumped >= 0 and i == jumped + 40:
			ev("p1_jump", false)
	ev("p1_right", false)
	ev("p1_run", false)
	ev("p1_jump", false)
	await create_timer(0.4).timeout
	check(p.global_position.x > lv.BREACH.y and p.global_position.y < 241 and not p.is_dead(), "перестрибнув пролом (x=%.0f y=%.0f)" % [p.global_position.x, p.global_position.y])
	snap("breach")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func _clear_rats() -> void:
	for q in lv.rats:
		q.dead = 0.5


func _skip_dialog() -> void:
	main.story.queue.clear()   # репліки ставлять світ на паузу — у тесті гортаємо одразу
	main.story.line = {}


func snap(n: String) -> void:
	if DisplayServer.get_name() != "headless":
		root.get_viewport().get_texture().get_image().save_png("res://art/source/pipes_%s.png" % n)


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
