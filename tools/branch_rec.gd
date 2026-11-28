extends SceneTree
## Кліп розвилки між частинами розділу (разом із --write-movie):
##   godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -s tools/branch_rec.gd -- <level> <x> <y> <mode> <sec> [drain]
## mode = drop — іде праворуч і спускається (люк / провал / сходи) у наступний рівень, sec — скільки йти там;
## mode = note — іде до записки в тупику, читає її (діалог у кадрі), sec — скільки показувати.

const FPS := 30
var _quiet := true    # режим зйомки (без HUD)
var _clear := true    # прибирати діалоги рівня (до читання записки)


func _initialize() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = int(a[0])
	st.cam_zoom = 1.8
	var mode: String = a[3]
	_quiet = mode != "note"
	var main = load("res://scenes/main.tscn").instantiate()
	if _quiet:
		main.set_meta("trailer", true)
	root.add_child(main)
	current_scene = main
	await _wait(0.6)
	var lv = main.level
	if a.size() > 5 and a[5] == "drain":
		lv.drained = true; lv.drain_k = 1.0; lv._apply_water()
		lv.boss.state = "dead"; lv.boss.dead = 1.0
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	p.global_position = Vector2(float(a[1]), float(a[2]))
	p.velocity = Vector2.ZERO
	await _wait(0.5)
	_key("p1_right", true)
	if mode == "drop":
		var lvl0 := int(a[0])
		for i in FPS * 8:
			await _wait(1.0 / FPS)
			if int(st.level) != lvl0 and current_scene != main:
				break
		await _wait(float(a[4]))
	else:
		for i in FPS * 14:   # щурі на шляху — відбивається на ходу
			await _wait(1.0 / FPS)
			if i % 9 == 0:
				_key("p1_punch", true)
			elif i % 9 == 1:
				_key("p1_punch", false)
			if OS.has_environment("DBG") and i % 15 == 0:
				print("x=%.0f y=%.0f vx=%.0f hurt=%.2f atk=%d frozen=%s" % [p.global_position.x, p.global_position.y, p.velocity.x, p.hurt_t, p.atk_step, p.frozen])
			if p.global_position.x >= lv.dead.note_x() - 12.0:
				break
		_key("p1_right", false)
		await _wait(0.3)
		_clear = false
		_key("p1_act", true)
		await _wait(1.0 / FPS)
		_key("p1_act", false)
		await _wait(float(a[4]))
	_key("p1_right", false)
	quit()


func _wait(t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		var m = current_scene
		if m != null and is_instance_valid(m) and "story" in m and m.story != null:
			m.zone_card = 0.0
			if _quiet:
				m.set_meta("trailer", true)
			if _clear:
				m.story.queue.clear()
				m.story.line = {}
			for p in m.players:
				p.hurt_t = maxf(p.hurt_t, 0.0)
				p.hp = p.MAX_HP   # щури в тупику не збивають кадр смертю


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
