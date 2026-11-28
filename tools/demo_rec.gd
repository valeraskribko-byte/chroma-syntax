extends SceneTree
## Запис короткого геймплейного кліпу для девлогу (разом із --write-movie):
##   godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -s tools/demo_rec.gd -- <level> <x> <y> <dir> <sec> [drain]
## Герой стає в (x, y) і йде в бік dir (-1/0/1) sec секунд; drain — у цистерні вода спущена, матка переможена.

func _initialize() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = int(a[0])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
		_quiet(main)
	var lv = main.level
	if a.size() > 5 and a[5] == "drain":
		lv.drained = true
		lv.drain_k = 1.0
		lv._apply_water()
		lv.boss.state = "dead"
		lv.boss.dead = 1.0
	var p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	p.global_position = Vector2(float(a[1]), float(a[2]))
	p.velocity = Vector2.ZERO
	for i in 15:   # камера доїжджає
		await process_frame
		_quiet(main)
	var dir := int(a[3])
	var key := "p1_right" if dir > 0 else "p1_left"
	if dir != 0:
		_key(key, true)
	for i in int(float(a[4]) * 30.0):
		await process_frame
		_quiet(main)
	if dir != 0:
		_key(key, false)
	quit()


func _quiet(main) -> void:   # без діалогів і картки зони поверх кадру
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
