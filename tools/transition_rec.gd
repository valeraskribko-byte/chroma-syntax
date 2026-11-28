extends SceneTree
## Кліп переходу між рівнями розділу: герой біля виходу рівня N іде праворуч і заходить у рівень N+1.
##   godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -s tools/transition_rec.gd -- <level> <x> <y> <sec_after> [drain]
## main — поточна сцена дерева, тож перезапуск (перехід на наступний рівень) відбувається як у грі.

const FPS := 30


func _initialize() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = int(a[0])
	st.cam_zoom = 1.8
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	current_scene = main
	await _wait(0.6)
	var lv = main.level
	if a.size() > 4 and a[4] == "drain":
		lv.drained = true; lv.drain_k = 1.0; lv._apply_water()
		lv.boss.state = "dead"; lv.boss.dead = 1.0
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	p.global_position = Vector2(float(a[1]), float(a[2]))
	p.velocity = Vector2.ZERO
	await _wait(0.4)
	_key("p1_right", true)
	var lvl0 := int(a[0])
	for i in FPS * 8:   # до переходу
		await _wait(1.0 / FPS)
		if int(st.level) != lvl0 and is_instance_valid(current_scene) and current_scene != main:
			break
	await _wait(float(a[3]))   # у новій локації — далі праворуч
	_key("p1_right", false)
	print("level now ", st.level)
	quit()


func _wait(t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		var m = current_scene
		if m != null and is_instance_valid(m) and "story" in m and m.story != null:
			m.set_meta("trailer", true)
			m.story.queue.clear()
			m.story.line = {}
			m.zone_card = 0.0
			for p in m.players:
				p.frozen = false


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
