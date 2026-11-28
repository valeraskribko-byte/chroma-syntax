extends SceneTree
## Паркур як у REPLACED: перескок з розбігу через низьку перешкоду, підкат, перекид після падіння.
##   godot --headless --path . -s tests/parkour_test.gd

var main
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 5
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(3.5).timeout   # банер назви зони гасне
	var p = main.players[0]
	p.frozen = false
	# низька перешкода (12 px) на уступі праворуч (видима — для кадрів)
	var box := Rect2(1400, 158, 16, 12)
	main.solids_list.append(box)
	var sb := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = box.size
	cs.shape = rs
	cs.position = box.get_center()
	sb.add_child(cs)
	main.world.add_child(sb)
	var vis := ColorRect.new()
	vis.color = Color("5a4a3a")
	vis.position = box.position
	vis.size = box.size
	main.world.add_child(vis)

	# 1) перескок
	p.global_position = Vector2(1340, 169)
	p.velocity = Vector2.ZERO
	p.spawn_t = 0.0
	await create_timer(0.2).timeout
	ev("p1_run", true)
	ev("p1_right", true)
	var vaulted := false
	for i in 90:
		await physics_frame
		vaulted = vaulted or p.vault_t >= 0.0
		if p.vault_t > 0.12 and p.vault_t < 0.15:
			snap("vault")
	ev("p1_right", false)
	ev("p1_run", false)
	await create_timer(0.3).timeout
	check(vaulted, "перескок запустився")
	check(p.global_position.x > box.end.x, "опинився за перешкодою (x=%.0f)" % p.global_position.x)

	# 2) підкат
	p.global_position = Vector2(1490, 169)
	p.velocity = Vector2.ZERO
	await create_timer(0.2).timeout
	ev("p1_run", true)
	ev("p1_left", true)
	await create_timer(0.35).timeout
	ev("p1_down", true)
	var slid := false
	var low := false
	for i in 20:
		await physics_frame
		slid = slid or p.slide_t > 0
		if i == 8:
			snap("slide")
		low = low or p.crouching
	ev("p1_down", false)
	ev("p1_left", false)
	ev("p1_run", false)
	await create_timer(0.8).timeout
	check(slid and low, "підкат: низько й ковзає")
	check(p.slide_t <= 0 and not p.crouching, "після підкату встав")

	# 3) перекид після високого падіння
	p.global_position = Vector2(1320, 60)
	p.velocity = Vector2.ZERO
	ev("p1_right", true)
	var rolled := false
	for i in 120:
		await physics_frame
		rolled = rolled or p.roll_t > 0
		if p.roll_t > 0.18 and p.roll_t < 0.22:
			snap("roll")
	ev("p1_right", false)
	check(rolled, "перекид при приземленні")
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


## Без --headless зберігає кадр (перевірка вигляду): art/source/parkour_<name>.png
func snap(n: String) -> void:
	if DisplayServer.get_name() != "headless":
		var img := root.get_viewport().get_texture().get_image()
		var c: Vector2 = main.players[0].get_global_transform_with_canvas().origin   # кадр навколо героя
		var r := Rect2i(Vector2i(c) - Vector2i(200, 160), Vector2i(400, 220)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img.get_region(r).save_png("res://art/source/parkour_%s.png" % n)


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func ev(a: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(a):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
