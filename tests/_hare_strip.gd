extends SceneTree
## Знімає серію кадрів героя (розгін → біг → стрибок → приземлення) для перевірки плавності.
##   godot --path . -s tests/_anim_strip.gd -- <каталог>
func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 5
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	for i in 40:
		await process_frame
	var p = main.players[0]
	p.global_position = Vector2(760, 229)
	p.set_form("hare")
	for i in 30:
		await process_frame
	var out: String = OS.get_cmdline_user_args()[0]
	var k := 0
	ev("p1_right", true)
	ev("p1_run", true)
	for f in 84:
		if f == 40:
			ev("p1_jump", true)
		if f == 52:
			ev("p1_jump", false)
		await process_frame
		if f % 3 == 0:
			var sp: Vector2 = p.get_global_transform_with_canvas().origin
			var img := root.get_texture().get_image()
			var vs := img.get_size()
			var sc := float(vs.y) / 270.0
			var c := Vector2(sp.x * sc, sp.y * sc) if sp.y < 300 else Vector2(sp.x, sp.y)
			var r := Rect2i(int(c.x - 60 * sc), int(c.y - 50 * sc), int(120 * sc), int(64 * sc))
			img.get_region(r).save_png("%s/a_%02d.png" % [out, k])
			k += 1
	ev("p1_right", false)
	ev("p1_run", false)
	quit()


func ev(a: String, pressed: bool) -> void:
	for src in InputMap.action_get_events(a):
		if src is InputEventKey:
			var e := InputEventKey.new()
			e.physical_keycode = src.physical_keycode
			e.pressed = pressed
			Input.parse_input_event(e)
			return
