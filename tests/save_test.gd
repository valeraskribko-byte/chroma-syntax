extends SceneTree
## Збереження: автозбереження на чекпойнті, відновлення зони й прапорців, відкриття наступного розділу.
var main
var fails := 0
const SLOT := 3


func _initialize() -> void:
	_run()


func check(ok: bool, name: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1


func wait(t: float) -> void:
	await create_timer(t).timeout


func boot() -> void:
	if main:
		main.queue_free()
		await process_frame
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.4)


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	var sv = root.get_node("Save")
	st.consequences = false
	var backup: Dictionary = sv.read(SLOT)
	sv.new_game(SLOT)
	check(sv.exists(SLOT) and st.level == 1, "нова гра: слот створено, старт із прологу")
	await boot()
	# дійти до зони 3 → автозбереження
	for p in main.players:
		p.global_position = Vector2(1260, 229)
	await wait(0.5)
	var d: Dictionary = sv.read(SLOT)
	check(int(d.get("zone", 0)) == 3, "чекпойнт: зону 3 збережено (%s)" % d.get("zone"))
	# зруйнувати стіну й полагодити підйомник → зберегти
	main.debris_alive = false
	main.debris.remove_quiet()
	main.level.lift_fixed = true
	main.by_id("CBL_LIFT").broken = false
	main.level._fired["start"] = true
	sv.checkpoint(main)
	d = sv.read(SLOT)
	check(d.flags.get("debris", false) and d.flags.get("lift", false), "прапорці рівня збережено: стіна, підйомник")
	check("start" in d.get("fired", []), "зіграні сцени збережено")
	# «Продовжити»
	check(sv.load_slot(SLOT), "завантаження слота")
	await boot()
	check(main.zone == 3 and main.players[0].global_position.x > 1200, "продовження з чекпойнта зони 3 (x=%.0f)" % main.players[0].global_position.x)
	check(not main.debris_alive and main.level.lift_fixed and not main.by_id("CBL_LIFT").broken, "стіни немає, підйомник полагоджено")
	check(main.story.played.has("start") and main.level._fired.has("start"), "сцена «start» не повторюється")
	# пройти розділ → відкрито Розділ 1
	for p in main.players:
		p.global_position = Vector2(1844, 229)
	await wait(0.8)
	check(main.won, "пролог пройдено")
	d = sv.read(SLOT)
	check(int(d.get("chapter", -1)) == 1 and int(d.get("unlocked", 0)) == 1, "відкрито Розділ 1, продовження з нього")
	check(float(d.get("time", 0)) > 0.0, "час гри враховано (%.1f с)" % float(d.get("time", 0)))
	sv.load_slot(SLOT)
	check(st.level == 2, "«Продовжити» веде на рівень Розділу 1")
	# прибрати за собою
	sv.delete(SLOT)
	if not backup.is_empty():
		var f := FileAccess.open(sv.path(SLOT), FileAccess.WRITE)
		f.store_string(JSON.stringify(backup))
	sv.slot = 0
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
