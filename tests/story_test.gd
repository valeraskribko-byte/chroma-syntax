extends SceneTree
## Пролог: вступна заставка, діалоги, SHIFT кабелями.
##   godot --headless --path . -s tests/story_test.gd
##   godot --path . -s tests/story_test.gd -- --shots=<dir>   (зі скриншотами)
var main
var fails := 0
var shots := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	_run()


func check(ok: bool, name: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1


func wait(t: float) -> void:
	await create_timer(t).timeout


func ev(a: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(a):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return


func tap(a: String) -> void:
	ev(a, true)
	for i in 3:
		await process_frame
	ev(a, false)
	await process_frame


func shot(name: String) -> void:
	if shots == "":
		return
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


## Прогортати всі репліки поточної розмови (Enter).
func drain() -> int:
	var n := 0
	while main.story.talking() and n < 60:
		await tap("start")
		await wait(0.05)
		n += 1
	return n


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 1
	st.show_intro = true
	st.story_mode = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.5)
	check(main.story.playing_intro(), "вступна заставка грає на старті прологу")
	check(not main.started, "гра чекає кінця заставки")
	await shot("intro_1")
	var n: int = main.story.slides.size()
	for i in n:
		await tap("start")          # дописати текст
		await wait(0.1)
		await tap("start")          # наступний слайд
		await wait(0.6)
		if i == 4:
			await shot("intro_5")
	check(not main.story.playing_intro() and main.started, "після %d слайдів гра стартувала" % n)
	await wait(1.0)
	await shot("chapter_card")
	check(not main.story.card.is_empty(), "заставка розділу «Пролог · Ніч Служіння»")
	await wait(3.8)
	check(main.story.played.has("start"), "сцена «start» (Рейн і Овен знайомляться)")
	check(main.story.talking(), "діалог іде")
	var x0: float = main.players[0].global_position.x
	ev("p1_right", true)
	await wait(0.5)
	ev("p1_right", false)
	check(absf(main.players[0].global_position.x - x0) < 1.0, "під час розмови світ на паузі (герой не рухається)")
	await wait(1.5)
	await shot("dialog")
	await tap("start")
	await wait(1.6)
	await shot("dialog2")
	var taps: int = await drain()
	check(not main.story.talking() and taps >= 2, "репліки гортаються Enter (натискань: %d)" % taps)
	# SHIFT
	var p1 = main.players[0]
	p1.global_position = Vector2(258, 229)
	p1.velocity = Vector2.ZERO
	await wait(0.3)
	await drain()
	check(not main.socket_for(p1).is_empty(), "Рейн біля гнізда кабелю — доступний SHIFT")
	await tap("p1_act")
	await wait(0.35)
	check(p1.shifting, "SHIFT: Рейн став струмом")
	await shot("shift")
	p1.kill("test")
	check(not p1.is_dead(), "у кабелі Рейна не вбити")
	await wait(1.6)
	check(not p1.shifting and p1.global_position.distance_to(Vector2(440, 99)) < 12, "вийшов з гнізда на даху (%s)" % p1.global_position)
	await wait(0.4)
	check(main.story.played.has("shift"), "сцена «shift»: голос Ліри в кабелі")
	await wait(1.4)
	await shot("voice")
	await drain()
	main.players[0].global_position = Vector2(150, 229)
	for c in main.cams:
		c.reset_smoothing()
	await wait(0.8)
	await shot("heroes")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
