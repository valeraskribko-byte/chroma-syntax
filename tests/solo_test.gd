extends SceneTree
## Автотест соло-режиму: лише Рейн, уміє і свої інструменти, і літургії Овена (F).
##   godot --headless --path . -s tests/solo_test.gd

var main
var fails := 0


func _initialize() -> void:
	_boot()


func _boot() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.level = 2
	st.consequences = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _run()
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	quit()


func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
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


func P1():
	return main.players[0]


func O(id: String):
	return main.by_id(id)


func tp(pos: Vector2) -> void:
	P1().global_position = pos
	P1().velocity = Vector2.ZERO


func _run() -> void:
	await wait(1.0)
	check(main.players.size() == 1, "один герой — без коопу")
	check(not P1().is_dead(), "соло: Рейн у грі")
	# НЕ на пульті гравітації — клавішею F (у коопі це робить Овен)
	tp(Vector2(1282, 230))
	await wait(0.4)
	await tap("solo_lit")
	await wait(0.15)
	check(not main.term.is_empty() and main.term.get("p") == P1(), "F відкриває пульт для Рейна")
	await tap("p1_act")
	await wait(0.2)
	check(O("GRV_01").dir == -1, "Рейн зробив НЕ: гравітація вгору")
	check(main.term.is_empty() and not P1().frozen, "після пульта Рейн знову рухається")
	O("GRV_01").dir = 1
	await wait(0.5)
	# термінал генератора — теж F
	tp(Vector2(2040, 230))
	await wait(0.4)
	await tap("solo_lit")
	await wait(0.15)
	check(not main.term.is_empty() and main.term.get("mode") == "gen", "F біля генератора — термінал літургій")
	await tap("p1_dash")
	await wait(0.15)
	check(main.term.is_empty() and not P1().frozen, "ривок закриває термінал")
	# власні інструменти Рейна (E) на місці: нитка благодаті з генератора
	await tap("p1_act")
	await wait(0.1)
	await tap("p1_act")
	await wait(0.2)
	check(P1().pending.size() == 1, "E біля генератора — нитка Рейна, як і в коопі")
