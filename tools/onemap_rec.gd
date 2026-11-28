extends SceneTree
## Кліпи «ярус 1 — одна карта» (рівень 9) для --write-movie:
##   ... -s tools/onemap_rec.gd -- run <x> <y> <sec> [drain]   — герой іде праворуч від (x, y): спуск крізь перехід без склейки
##   ... -s tools/onemap_rec.gd -- fly <sec> <zoom>            — камера пролітає всю карту згори донизу (герой схований)

const FPS := 30
const PATH := [Vector2(250, 100), Vector2(1300, 160), Vector2(2008, 160), Vector2(2008, 390), Vector2(3300, 470),
	Vector2(4465, 500), Vector2(4465, 730), Vector2(5200, 760), Vector2(5835, 770), Vector2(5835, 1030), Vector2(6900, 1030)]


func _initialize() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 9
	st.cam_zoom = float(a[2]) if a[0] == "fly" else 1.8
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	current_scene = main
	await _wait(main, 0.6)
	var p = main.players[0]
	if a.size() > 4 and a[4] == "drain":
		var cis = main.level.parts[2].lv
		cis.drained = true; cis.drain_k = 1.0; cis._apply_water(); cis.boss.state = "dead"; cis.boss.dead = 1.0
	if a[0] == "fly":
		p.visible = false
		p.frozen = true
		var total := 0.0
		for i in PATH.size() - 1:
			total += PATH[i].distance_to(PATH[i + 1])
		var n := int(float(a[1]) * FPS)
		for f in n + FPS:
			var d := minf(1.0, float(f) / n) * total
			var k := 0
			while k < PATH.size() - 2 and d > PATH[k].distance_to(PATH[k + 1]):
				d -= PATH[k].distance_to(PATH[k + 1])
				k += 1
			p.global_position = PATH[k].move_toward(PATH[k + 1], d)
			p.velocity = Vector2.ZERO
			await _wait(main, 1.0 / FPS)
	else:
		p.frozen = false
		p.spawn_t = 0.0
		p.global_position = Vector2(float(a[1]), float(a[2]))
		p.velocity = Vector2.ZERO
		await _wait(main, 0.6)
		_key("p1_right", true)
		await _wait(main, float(a[3]))
		_key("p1_right", false)
		await _wait(main, 0.5)
	quit()


func _wait(main, t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		main.story.queue.clear()
		main.story.line = {}
		main.zone_card = 0.0
		main.players[0].hp = main.players[0].MAX_HP


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
