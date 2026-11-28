extends SceneTree
## Кліп «А що якщо сховатися в ніші від Мисливця?» (рівень 8, Костниця) — для --write-movie:
##   godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -s tools/whatif_niche_rec.gd
## Герой забігає в нішу (11 м) і присідає; Мисливець проходить повз; герой виходить ззаду — тихий нокаут.

const FPS := 30


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 8
	st.cam_zoom = 2.2
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)   # без HUD
	root.add_child(main)
	await _wait(main, 0.6)
	var lv = main.level
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	var h: Dictionary = lv.hunters[0]
	for q in lv.hunters:   # решта — далеко в другому залі
		if q != h:
			q.x = lv.HALL + 400.0
			q.a = lv.HALL + 300.0
			q.b = lv.HALL + 600.0
	h.x = 0.0; h.a = 0.0; h.b = 600.0; h.dir = 1.0; h.state = "patrol"; h.sus = 0.0
	var niche: float = lv.NICHES[1] * lv.S
	p.global_position = Vector2(niche - 60, lv.FLOOR - 1)
	p.velocity = Vector2.ZERO
	await _wait(main, 0.3)
	# 1) забіг у нішу й присів
	_key("p1_right", true)
	for i in FPS * 3:
		if p.global_position.x >= niche - 2:
			break
		await _wait(main, 1.0 / FPS)
	_key("p1_right", false)
	_key("p1_down", true)
	# 2) Мисливець проходить повз і відходить на кілька кроків
	var guard := 0
	while h.x < niche + 80 and guard < FPS * 20:
		await _wait(main, 1.0 / FPS)
		guard += 1
		if guard % FPS == 0 and OS.has_environment("DBG"):
			print("t=%d h.x=%.0f st=%s sus=%.2f hidden=%s px=%.0f" % [guard / FPS, h.x, h.state, h.sus, lv.hidden(p), p.global_position.x])
	_key("p1_down", false)
	await _wait(main, 0.3)
	# 3) ззаду, кроком — і удар
	_key("p1_right", true)
	guard = 0
	while h.x - p.global_position.x > 16 and guard < FPS * 6:
		await _wait(main, 1.0 / FPS)
		guard += 1
	_key("p1_right", false)
	_key("p1_punch", true)
	await _wait(main, 0.1)
	_key("p1_punch", false)
	print("hunter state: ", h.state)
	await _wait(main, 3.0)
	quit()


func _wait(main, t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		main.story.queue.clear()
		main.story.line = {}
		main.zone_card = 0.0


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
