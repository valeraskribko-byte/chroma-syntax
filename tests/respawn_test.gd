extends SceneTree
## Регресія «відродився — і одразу знову помер»:
## гравця кидаємо в кожну небезпеку (лазер, шипи) і на кожен чекпойнт;
## після смерті має бути рівно ОДНЕ відродження без повторної смерті.
var main
var fails := 0


func _initialize() -> void:
	_run()


func _boot(lv: int) -> void:
	if main:
		main.queue_free()
		await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = lv
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await physics_frame


func check(ok: bool, name: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1


## Скільки разів гравець помер за t секунд.
func deaths_during(p, t: float) -> int:
	var n := 0
	var was: bool = p.is_dead()
	var left := t
	while left > 0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
		var d: bool = p.is_dead()
		if d and not was:
			n += 1
		was = d
	return n


func _run() -> void:
	await process_frame
	for lv in [1, 2]:
		await _boot(lv)
		var p1 = main.players[0]
		var idx := 0
		for h in main.world.get_children().filter(func(n): return "is_laser" in n):
			var r: Rect2 = h.rect()
			# героя кидаємо в центр небезпеки — відроджується на чекпойнті й не гине вдруге
			p1.global_position = r.get_center() + Vector2(0, 8)
			p1.velocity = Vector2.ZERO
			var n: int = await deaths_during(p1, 3.0)
			check(n <= 1, "рівень %d · небезпека #%d (%s) → без повторної смерті (смертей: %d)" % [lv, idx, h.style, n])
			idx += 1
		# кожен чекпойнт: стоїмо 2 с — ніхто не вмирає
		for i in main.checkpoints.size():
			for p in main.players:
				p.global_position = main.checkpoints[i] + Vector2((p.pid - 1) * 18, 0)
				p.velocity = Vector2.ZERO
			var n1: int = await deaths_during(p1, 2.0)
			check(n1 == 0, "рівень %d · чекпойнт %d безпечний" % [lv, i + 1])
	# випадок із відео: загинув на лазері, чекпойнт — впритул до лазера
	await _boot(2)
	var b = main.players[0]
	b.global_position = Vector2(1300, 230)
	for i in 5:
		await physics_frame
	main.checkpoints[main.zone - 1] = Vector2(1296, 230)   # P2 з'явиться на x=1314, лазер починається з 1322
	b.global_position = Vector2(1400, 222)
	var n2: int = await deaths_during(b, 4.0)
	check(n2 == 1 and not b.is_dead(), "смерть на лазері → відродження поруч → живий (смертей: %d)" % n2)
	# захист після відродження: 1.2 с пастки не вбивають, потім — так
	check(b.spawn_t <= 0.0, "захист після відродження минає")
	b.revive(Vector2(1500, 222))
	await physics_frame
	await physics_frame
	check(not b.is_dead(), "у перші миті після відродження лазер не вбиває")
	var n3: int = await deaths_during(b, 2.0)
	check(n3 == 1, "після захисту лазер знову смертельний")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
