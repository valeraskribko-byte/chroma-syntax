extends SceneTree
## Скриншоти ярусу 1 (рівень 9) у заданих точках:  ... -s tools/shots9.gd -- <out_dir> x:y[:drain] x:y ...
## drain — цистерна спущена, матка переможена. Файли: <out_dir>/p_<x>_<y>.png

func _initialize() -> void:
	_run()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var st = root.get_node("Settings")
	st.consequences = false
	st.level = 9
	st.cam_zoom = 1.8
	var main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("trailer", true)
	root.add_child(main)
	for i in 40:
		await process_frame
	var p = main.players[0]
	p.frozen = true
	for spec in a.slice(1):
		var f: PackedStringArray = spec.split(":")
		if f.size() > 2 and f[2] == "drain":
			var cis = main.level.parts[2].lv
			cis.drained = true; cis.drain_k = 1.0; cis._apply_water(); cis.boss.state = "dead"; cis.boss.dead = 1.0
		p.global_position = Vector2(float(f[0]), float(f[1]))
		p.velocity = Vector2.ZERO
		for i in 70:
			await process_frame
			main.story.queue.clear()
			main.story.line = {}
			main.zone_card = 0.0
		root.get_texture().get_image().save_png("%s/p_%s_%s.png" % [a[0], f[0], f[1]])
	quit()
