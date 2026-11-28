extends SceneTree
## Кліп удару для девлогу (рівень 8): герой підходить до Мисливця спереду й б'є серію з трьох ударів до нокауту.
##   godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -s tools/attack_rec.gd
## Мисливцю не дають бити у відповідь — у кадрі лише удари героя.

const FPS := 30
var _h: Dictionary


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 8
	st.cam_zoom = 2.6
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	await _wait(main, 0.6)
	var lv = main.level
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	_h = lv.hunters[0]
	for q in lv.hunters:
		if q != _h:
			q.x = lv.HALL + 400.0; q.a = lv.HALL + 300.0; q.b = lv.HALL + 600.0
	_h.x = 300.0; _h.a = 300.0; _h.b = 300.0; _h.dir = -1.0; _h.state = "patrol"; _h.sus = 0.0
	p.global_position = Vector2(236, lv.FLOOR - 1)
	p.velocity = Vector2.ZERO
	await _wait(main, 0.5)
	_key("p1_right", true)
	for i in FPS * 3:
		if _h.x - p.global_position.x <= 15:
			break
		await _wait(main, 1.0 / FPS)
	_key("p1_right", false)
	await _wait(main, 0.35)
	for k in 3:
		_key("p1_punch", true)
		await _wait(main, 1.0 / FPS)
		_key("p1_punch", false)
		await _wait(main, 0.42)   # у вікні серії: джеб → крос → аперкот
		print("step ", main.players[0].atk_step if "atk_step" in main.players[0] else -1)
	print("hunter: ", _h.state, " hp ", _h.hp)
	await _wait(main, 1.6)
	quit()


func _wait(main, t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		main.story.queue.clear()
		main.story.line = {}
		main.zone_card = 0.0
		if not _h.is_empty() and _h.state != "ko":
			_h.cd = 9.0   # не відповідає гаком
			_h.x = 300.0


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
