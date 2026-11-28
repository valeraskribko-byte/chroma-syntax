extends SceneTree
## Скриншоти сцен рівня 3: аргументи — каталог і список x (через кому). Друкує FPS.
func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = int(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 else 3
	if OS.get_cmdline_user_args().size() > 4:
		st.cam_zoom = float(OS.get_cmdline_user_args()[4])
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	for i in 30:
		await process_frame
	var args := OS.get_cmdline_user_args()
	for xs in args[1].split(","):
		var x := float(xs)
		for p in main.players:
			p.global_position = Vector2(x, float(args[3]) if args.size() > 3 else 229.0)
		for i in 60:
			await process_frame
		var t0 := Time.get_ticks_msec()
		for i in 30:
			await process_frame
		print("x=%d %s fps=%.0f" % [x, main.scene_name(x), 30000.0 / maxf(1, Time.get_ticks_msec() - t0)])
		root.get_texture().get_image().save_png("%s/s_%d.png" % [args[0], int(x)])
	quit()
