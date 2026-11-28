extends SceneTree
## Перевірка: усі звуки підвантажуються з audio/sfx (а не процедурні заглушки) і програються.
func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var au = root.get_node("Audio")
	var fails := 0
	for k in au.sounds.keys():
		var st = au.sounds[k]
		var from_file: bool = st.resource_path.begins_with("res://audio/sfx/")
		print(("PASS  " if from_file else "FAIL  ") + "%s ← %s (%.2f с)" % [k, st.resource_path if from_file else "процедурний", st.get_length()])
		if not from_file:
			fails += 1
		au.play(k)
	await create_timer(0.2).timeout
	print("RESULT: %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
