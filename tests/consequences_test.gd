extends SceneTree
## Тест «режисера наслідків»: godot --headless --path . -s tests/consequences_test.gd

var main
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame   # спершу Settings читає settings.cfg гравця — потім перекриваємо
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func wait(t: float) -> void:
	await create_timer(t).timeout


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_texture().get_image().save_png("user://shots/" + name + ".png")


func tp(pid: int, pos: Vector2) -> void:
	if pid != 1:
		return   # кооп прибрано: другого гравця немає, Рейн лишається на місці
	var p = main.players[0]
	p.global_position = pos
	p.velocity = Vector2.ZERO


func _run() -> void:
	await wait(0.6)
	var d = main.director
	var a0: float = d.alert
	# неправильне значення в терміналі: GEN_01 >> 0 = 1 kW < 2 kW
	tp(1, Vector2(440, 100))
	tp(2, Vector2(452, 100))
	await wait(0.3)
	main._do_shift(main.gens[0], {"k": "shl", "n": 0, "t": "<< 0"})
	check(d.alert > a0, "помилкове значення підвищує тривогу (%.0f → %.0f)" % [a0, d.alert])
	# гроза: гравець під отвором естакади
	var gap: Array = main.gaps[0]
	var gx: float = gap[0] + gap[1] * 0.5 + 18
	tp(1, Vector2(gx, 230))
	tp(2, Vector2(60, 230))
	d.trigger("storm")
	d.strikes.append({"x": gx, "t": 0.8, "hit": false})
	await wait(0.5)
	await shot("c1_storm_warning")
	await wait(0.4)
	check(main.players[0].is_dead(), "блискавка вбиває гравця під відкритим небом")
	d.active.erase("storm")
	d.active.erase("rain")
	await wait(1.5)
	# кислотний дощ: під отвором помирає, під естакадою — ні
	tp(1, Vector2(gx, 230))
	tp(2, Vector2(560, 100))
	d.trigger("acid")
	await wait(0.8)
	await shot("c3_acid")
	await wait(1.2)
	check(main.players[0].is_dead(), "кислотний дощ вбиває під відкритим небом")
	d.active.erase("acid")
	await wait(1.5)
	# боти
	tp(1, Vector2(1000, 230))
	tp(2, Vector2(560, 100))
	d.trigger("bots")
	check(d.bots.size() >= 2, "з'явився патруль ботів (%d)" % d.bots.size())
	await wait(1.2)
	# бот спавниться випадково (інколи за дверима) — ставимо одного поруч, щоб тест був детермінованим
	d.bots[0].p.x = 1060.0
	d.bots[0].stun = 0.0
	# швидкість: бот у погоні не швидший за половину кроку героя (WALK = 74 → ≤ 37 px/с)
	var bx0: float = d.bots[0].p.x
	await wait(0.5)
	var bot_v: float = absf(d.bots[0].p.x - bx0) / 0.5
	check(bot_v > 5.0 and bot_v <= 74.0 * 0.5 + 3.0, "бот удвічі повільніший за героя (%.0f px/с)" % bot_v)
	await shot("c2_bots")
	var tt := 0.0
	while not main.players[0].is_dead() and tt < 14.0:
		await wait(0.2)
		tt += 0.2
	check(main.players[0].is_dead() or main.players[0].global_position.x != 1000, "бот дістав гравця на вулиці")
	d.trigger("bots")
	await wait(0.3)
	var n: int = d.bots.size()
	for b in d.bots:
		d.explode(b.p, 50)
	await wait(0.2)
	check(n > 0 and d.bots.size() == 0, "вибух знищує ботів")
	# підвищення загрози
	var th: int = d.threat
	d.trigger("threat")
	check(d.threat == th + 1 and d.reboot_mult() > 1.0, "рівень загрози підвищено → довші перезавантаження")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(fails)
