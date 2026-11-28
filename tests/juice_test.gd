extends SceneTree
## «Сок»: стоп-кадр відновлює час (і при накладанні), тряска згасає, сплющення повертається до 1,
## вимикач у налаштуваннях прибирає стоп-кадр.
##   godot --headless --path . -s tests/juice_test.gd

var main
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 5
	st.consequences = false
	st.juice = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var p = main.players[0]

	main.feedback(Vector2(200, 200), "large")
	await process_frame
	check(Engine.time_scale < 0.5, "великий удар — стоп-кадр (time_scale=%.2f)" % Engine.time_scale)
	await create_timer(0.3, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "стоп-кадр минув — час відновлено")

	main.feedback(Vector2(200, 200), "large")
	await create_timer(0.06, true, false, true).timeout
	main.feedback(Vector2(200, 200), "medium")   # другий удар посеред першого стоп-кадру
	await create_timer(0.3, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "накладені стоп-кадри — час відновлено")

	check(main.shake > 0.3, "тряска набрала «травму» (%.2f)" % main.shake)
	await create_timer(1.2, true, false, true).timeout
	check(main.shake < 0.05, "тряска згасла сама (%.2f)" % main.shake)

	p.squash(Vector2(1.3, 0.7))
	await create_timer(0.6, true, false, true).timeout
	check(p.sq.distance_to(Vector2.ONE) < 0.03, "сплющення повернулось до норми (%s)" % p.sq)

	st.juice = false
	main.feedback(Vector2(200, 200), "large")
	await process_frame
	check(is_equal_approx(Engine.time_scale, 1.0), "вимкнено в налаштуваннях — без стоп-кадру")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1
