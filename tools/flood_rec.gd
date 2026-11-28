extends SceneTree
## Кліп ділянки «Потоп» (рівень 9, каналізація) для --write-movie:  ... -s tools/flood_rec.gd -- <run|wait>
## run  — від драбини з води біжить праворуч, сам перестрибує ями, крутить вентиль і стрибає в колектор.
## wait — вилазить і стоїть: хвиля накриває (показати, що загроза справжня).

const FPS := 30
var main
var p


func _initialize() -> void:
	_run()


func _run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	if OS.has_environment("LANG_EN"):
		st.lang = "en"
	st.level = 9
	st.cam_zoom = 1.8
	main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	await _wait(0.6)
	p = main.players[0]
	p.frozen = false
	p.spawn_t = 0.0
	p.global_position = Vector2(1289, 200)   # на драбині з води
	p.on_ladder = true
	await _wait(0.4)
	_key("p1_jump", true)   # вилазить нагору
	await _wait(1.0)
	_key("p1_jump", false)
	if mode == "wait":
		await _wait(7.0)
		quit()
		return
	_key("p1_run", true)
	_key("p1_right", true)
	var lv = main.level.parts[0].lv
	for i in FPS * 14:
		await _wait(1.0 / FPS)
		if p.global_position.x >= lv.VALVE_X - 2.0 and not lv.drain_open and p.is_on_floor():
			_key("p1_right", false)
			_key("p1_run", false)
			await _wait(0.15)
			_key("p1_act", true)
			await _wait(1.0 / FPS)
			_key("p1_act", false)
			await _wait(0.5)
			_key("p1_right", true)
		elif p.is_on_floor() and _gap_ahead():
			_key("p1_jump", true)
			await _wait(0.25)
			_key("p1_jump", false)
		if p.global_position.y > 330.0:
			break
	await _wait(1.5)
	_key("p1_right", false)
	_key("p1_run", false)
	quit()


## Попереду яма (немає опори на 26..40 px уперед) — пора стрибати. Над водоскидом не стрибаємо.
func _gap_ahead() -> bool:
	var x: float = p.global_position.x + 30.0
	var y: float = p.global_position.y + 4.0
	if x > 1985.0 and x < 2040.0:
		return false
	for r: Rect2 in main.solids_list:
		if r.has_point(Vector2(x, y)) or r.has_point(Vector2(x, y + 20.0)):
			return false
	return true


func _wait(t: float) -> void:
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
