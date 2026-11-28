extends SceneTree
## Кліп труб (рівень 9) для --write-movie:  ... -s tools/rapids_rec.gd -- <x0> <sec>
## Герой від x0 (глобальні px, перша труба) біжить праворуч і сам перестрибує ями й завали.

const FPS := 30
var main
var p


func _initialize() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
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
	p.global_position = Vector2(float(a[0]), 399)
	p.velocity = Vector2.ZERO
	await _wait(0.8)
	_key("p1_run", true)
	_key("p1_right", true)
	for i in int(float(a[1]) * FPS):
		await _wait(1.0 / FPS)
		if p.is_on_floor() and _block_ahead():
			_key("p1_jump", true)
			await _wait(0.2)
			_key("p1_jump", false)
	_key("p1_right", false)
	_key("p1_run", false)
	quit()


## Попереду яма або завал — стрибати.
func _block_ahead() -> bool:
	var x: float = p.global_position.x + 34.0
	var y: float = p.global_position.y
	var ground := false
	for r: Rect2 in main.solids_list:
		if r.has_point(Vector2(x, y - 6.0)) and r.size.y < 30.0:
			return true   # завал на рівні ніг
		if r.has_point(Vector2(x, y + 4.0)) or r.has_point(Vector2(x, y + 24.0)):
			ground = true
	var lx := x - 1974.0
	if not ground and not (lx > 540.0 and lx < 700.0) and not (lx > 1480.0 and lx < 1640.0):
		return true   # яма (окрім колодязів між трубами — туди падаємо)
	return false


func _wait(t: float) -> void:
	for i in maxi(1, int(round(t * FPS))):
		await process_frame
		main.story.queue.clear()
		main.story.line = {}
		main.zone_card = 0.0
		if p != null:
			p.hp = p.MAX_HP


func _key(action: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(action):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
