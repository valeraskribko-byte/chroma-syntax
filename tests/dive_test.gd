extends SceneTree
## «Пірнання в мережу»: політ через перешкоди (автопілот натисканнями), ремонт-сплайс, провал за часом.
##   godot --headless --path . -s tests/dive_test.gd [-- --shots=<dir>]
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


## Автопілот польоту: проліт затискача (з урахуванням руху), іскри, печатки (Овен), сфери Сторожі (цілимося), їхні постріли.
static func pilot_goal(d) -> Array:
	var goal: float = (d.TOP + d.BOT) / 2
	var seal := false
	var busy := false
	for o in d.obstacles:
		var sx: float = o.x - d.dist
		if sx < d.FOX_X - 14 or sx > d.FOX_X + 150:
			continue
		var ahead: float = d.dist + (sx - d.FOX_X)
		if o.kind == "clamp":
			goal = o.gy + sin(ahead * 0.01 + o.ph) * o.move
		elif o.kind == "spark":
			var sy: float = (d.TOP + d.BOT) / 2 + sin(ahead * 0.012 + o.ph) * o.amp
			goal = d.BOT - 14 if sy < (d.TOP + d.BOT) / 2 else d.TOP + 14
		elif o.kind == "seal" and not o.open and sx < d.FOX_X + 120:
			seal = true
		busy = true
		break
	if not busy:
		for e in d.enemies:
			var ex: float = e.x - d.dist
			if e.alive and ex > d.FOX_X + 20 and ex < d.FOX_X + 320:
				goal = e.y
				break
	for sh in d.shots:
		if sh.x > d.FOX_X - 4 and sh.x < d.FOX_X + 50 and absf(sh.y - d.fox_y) < 14:
			goal = d.fox_y + (22.0 if sh.y <= d.fox_y else -22.0)
	return [clampf(goal, d.TOP + 10, d.BOT - 10), seal]


func autopilot(d, tag: String) -> void:
	var up := false
	var down := false
	var shot_done := false
	while d.phase == "fly" or d.phase == "enter":
		var g: Array = pilot_goal(d)
		if g[1]:
			await tap("solo_lit")
		var want_up: bool = d.fox_y > g[0] + 3
		var want_down: bool = d.fox_y < g[0] - 3
		if want_up != up:
			ev("p1_jump", want_up)
			up = want_up
		if want_down != down:
			ev("p1_down", want_down)
			down = want_down
		if not shot_done and d.phase == "fly" and d.dist > d.length * 0.45:
			shot_done = true
			await shot("dive_fly_" + tag)
		await process_frame
	ev("p1_jump", false)
	ev("p1_down", false)


func solve(d) -> void:
	for i in d.wires:
		if d.order[i] == d.target[i]:
			continue
		var j: int = d.order.find(d.target[i])
		while d.sel != i:
			await tap("p1_down")
		await tap("p1_act")
		while d.sel != j:
			await tap("p1_down")
		await tap("p1_act")


## Одне пірнання в лінію заданої складності.
func dive_tier(cable, tier: int) -> void:
	cable.broken = true
	cable.dive_tier = tier
	main.players[0].global_position = cable.socket_pos(0) + Vector2(0, 5)
	main.players[0].velocity = Vector2.ZERO
	await wait(0.5)
	await tap("p1_act")
	var d = main.dive
	await wait(0.2)
	check(d.active and d.tier == tier, "лінія %d: пірнання почалось (довжина %d, жил %d, %.0f с)" % [tier, d.length, d.wires, d.repair_time])
	await autopilot(d, str(tier))
	check(d.phase == "repair", "лінія %d: долетів до обриву (іскор %d/%d)" % [tier, d.hp, d.max_hp])
	if tier == 3:
		check(d.kills >= d.enemies.size() / 2, "лінія III: Рейн збив сфер Сторожі: %d/%d" % [d.kills, d.enemies.size()])
		check(d.hot.size() == 2, "лінія III: дві гарячі жили")
		# без заземлення гаряча жила б'є струмом
		var hot_row: int = d.order.find(d.hot[0])
		while d.sel != hot_row:
			await tap("p1_down")
		var t0: float = d.time_left
		await tap("p1_act")
		check(d.shock > 0 and d.time_left < t0 - 2.5, "гаряча жила без заземлення — удар струмом (−3 с)")
		await wait(1.1)
		await tap("solo_lit")
		check(d.ground > 0, "Овен заземлив — гарячі жили безпечні")
	elif tier == 2:
		await tap("solo_lit")
	await wait(0.4)
	await shot("dive_repair_" + str(tier))
	await solve(d)
	await wait(2.0)
	check(not d.active and not cable.broken, "лінія %d: обрив усунено" % tier)


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = true
	st.level = 1
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.4)
	main.debris_alive = false
	var cable = main.cables[2]
	check(cable.broken, "лінія підйомника розірвана")
	main.players[0].global_position = Vector2(1700, 229)
	await wait(0.4)
	await shot("dive_socket")
	for tier in [1, 2, 3]:
		await dive_tier(cable, tier)
	var d = main.dive
	# провал: не встиг за 30 с → коротке замикання
	cable.broken = true
	await wait(1.0)
	var alert0: float = main.director.alert
	main.players[0].global_position = Vector2(1700, 229)
	await wait(0.3)
	await tap("p1_act")
	await wait(1.0)
	d.debug_skip_fly()
	await wait(0.2)
	d.time_left = 0.5
	await wait(2.6)
	check(not d.active and cable.broken, "час вийшов → коротке замикання, лінія досі розірвана")
	check(main.director.alert > alert0, "коротке замикання підняло ТРИВОГУ (%.0f → %.0f)" % [alert0, main.director.alert])
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
