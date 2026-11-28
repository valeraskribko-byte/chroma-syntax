extends Node
## Автозавантаження «Settings»: налаштування гравця + InputMap.
## Зберігається в user://settings.cfg (Windows: %APPDATA%/Godot/app_userdata/<проєкт>/).

signal changed

const PATH := "user://settings.cfg"
const ACTIONS := ["left", "right", "jump", "down", "run", "dash", "act", "punch"]
const DEFAULT_KEYS := {
	1: {"left": [KEY_A], "right": [KEY_D], "jump": [KEY_W, KEY_SPACE], "down": [KEY_S], "run": [KEY_SHIFT], "dash": [KEY_Q], "act": [KEY_E], "punch": [KEY_C]},
}
const PAD_BUTTONS := {
	"jump": [JOY_BUTTON_A], "dash": [JOY_BUTTON_B], "act": [JOY_BUTTON_X], "run": [JOY_BUTTON_RIGHT_SHOULDER], "punch": [JOY_BUTTON_LEFT_SHOULDER],
	"left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT], "down": [JOY_BUTTON_DPAD_DOWN],
}

var lang := "uk"
var volume := 0.8
var fullscreen := false
var post_fx := true
var juice := true             # тряска камери й стоп-кадри при влучаннях (вимкнути — доступність)
var graphics_3d := true        # 2.5D-оточення (3D-сцена в піксельній роздільності)
var cam_zoom := 1.6            # 1.3 — далеко, 1.6 — звичайно, 2.0 — близько
var difficulty := 1            # 0 — легка, 1 — звичайна, 2 — хардкор
var consequences := true
var walk_in := false          # не зберігається: наступний рівень розділу — герой входить із лівого краю ходою
var vibration := true
var pad_for := {1: 0}          # індекс геймпада; -1 — без геймпада
var keys := {}                 # 1 -> action -> [physical keycodes]
var level := 1                 # поточний рівень (не зберігається)
var show_intro := false        # показати сюжетну заставку на старті рівня (ставить меню)
var story_mode := false        # сюжетні діалоги під час гри (гра з меню; автотести — без них)
var unlocked := 5              # найвищий відкритий рівень (для тестів відкрито все)
const LEVELS := 9


func _enter_tree() -> void:
	keys = DEFAULT_KEYS.duplicate(true)
	load_cfg()
	apply()
	Input.joy_connection_changed.connect(func(_d, _c): changed.emit())


func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	lang = c.get_value("general", "lang", lang)
	volume = c.get_value("general", "volume", volume)
	fullscreen = c.get_value("general", "fullscreen", fullscreen)
	post_fx = c.get_value("general", "post_fx", post_fx)
	juice = c.get_value("general", "juice", juice)
	graphics_3d = c.get_value("general", "graphics_3d", graphics_3d)
	cam_zoom = c.get_value("general", "cam_zoom", cam_zoom)
	difficulty = c.get_value("general", "difficulty", difficulty)
	consequences = c.get_value("general", "consequences", consequences)
	vibration = c.get_value("pads", "vibration", vibration)
	pad_for[1] = c.get_value("pads", "p1", pad_for[1])
	unlocked = c.get_value("progress", "unlocked", unlocked)
	for pid in [1]:
		for a in ACTIONS:
			var v = c.get_value("keys_p%d" % pid, a, null)
			if v is Array and not v.is_empty():
				keys[pid][a] = v


func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("general", "lang", lang)
	c.set_value("general", "volume", volume)
	c.set_value("general", "fullscreen", fullscreen)
	c.set_value("general", "post_fx", post_fx)
	c.set_value("general", "juice", juice)
	c.set_value("general", "graphics_3d", graphics_3d)
	c.set_value("general", "cam_zoom", cam_zoom)
	c.set_value("general", "difficulty", difficulty)
	c.set_value("general", "consequences", consequences)
	c.set_value("pads", "vibration", vibration)
	c.set_value("pads", "p1", pad_for[1])
	c.set_value("progress", "unlocked", unlocked)
	for pid in [1]:
		for a in ACTIONS:
			c.set_value("keys_p%d" % pid, a, keys[pid][a])
	c.save(PATH)


func apply() -> void:
	L.set_lang(lang)
	_apply_input_map()
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	changed.emit()


func set_and_save(prop: String, value) -> void:
	set(prop, value)
	apply()
	save_cfg()


# ------------------------------------------------------------------ InputMap
func _apply_input_map() -> void:
	for pid in [1]:
		for a in ACTIONS:
			var name := "p%d_%s" % [pid, a]
			if InputMap.has_action(name):
				InputMap.action_erase_events(name)
			else:
				InputMap.add_action(name, 0.4)
			for k in keys[pid][a]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(name, ev)
			if pid == 1 and a == "punch":   # удар Рейна — ліва кнопка миші (і C)
				var mb := InputEventMouseButton.new()
				mb.button_index = MOUSE_BUTTON_LEFT
				InputMap.action_add_event(name, mb)
			var dev: int = pad_for[pid]
			if dev < 0:
				continue
			for b in PAD_BUTTONS.get(a, []):
				var jb := InputEventJoypadButton.new()
				jb.device = dev
				jb.button_index = b
				InputMap.action_add_event(name, jb)
			if a in ["left", "right", "down", "jump"]:
				var m := InputEventJoypadMotion.new()
				m.device = dev
				m.axis = JOY_AXIS_LEFT_X if a in ["left", "right"] else JOY_AXIS_LEFT_Y
				m.axis_value = -1.0 if a in ["left", "jump"] else 1.0
				if a != "jump":   # стік угору не стрибає, але працює в терміналі (див. term_up)
					InputMap.action_add_event(name, m)
			if a == "run":
				var t := InputEventJoypadMotion.new()
				t.device = dev
				t.axis = JOY_AXIS_TRIGGER_RIGHT
				t.axis_value = 1.0
				InputMap.action_add_event(name, t)
	_ensure("restart", [KEY_R], [])
	_ensure("solo_lit", [KEY_F], [JOY_BUTTON_Y])   # F — літургія (термінал, НЕ)
	_ensure("start", [KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_START, JOY_BUTTON_A])
	_ensure("pause", [KEY_ESCAPE], [JOY_BUTTON_START])


func _ensure(name: String, k: Array, pad: Array) -> void:
	if InputMap.has_action(name):
		InputMap.action_erase_events(name)
	else:
		InputMap.add_action(name, 0.4)
	for code in k:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		InputMap.action_add_event(name, ev)
	for b in pad:
		var jb := InputEventJoypadButton.new()
		jb.device = -1
		jb.button_index = b
		InputMap.action_add_event(name, jb)


func rebind(pid: int, action: String, physical_keycode: int) -> void:
	# одна клавіша — одна дія: прибираємо її з інших дій
	for p in [1]:
		for a in ACTIONS:
			keys[p][a] = keys[p][a].filter(func(k): return k != physical_keycode)
			if keys[p][a].is_empty() and not (p == pid and a == action):
				keys[p][a] = DEFAULT_KEYS[p][a].filter(func(k): return k != physical_keycode).slice(0, 1)
	keys[pid][action] = [physical_keycode]
	apply()
	save_cfg()


func reset_keys() -> void:
	keys = DEFAULT_KEYS.duplicate(true)
	apply()
	save_cfg()


func key_label(pid: int, action: String) -> String:
	if pid == 1 and action == "punch":
		return "ЛКМ"
	if pid == 2:   # колишні підказки другого гравця: дію робить Рейн (F)
		return "F" if action == "act" else key_label(1, action)
	var arr: Array = keys[pid][action]
	if arr.is_empty():
		return "—"
	var k: int = arr[0]
	var shown := DisplayServer.keyboard_get_keycode_from_physical(k) if DisplayServer.get_name() != "headless" else k
	var s := OS.get_keycode_string(shown)
	match s:
		"Left":
			return "←"
		"Right":
			return "→"
		"Up":
			return "↑"
		"Down":
			return "↓"
	return s if s != "" else "?"


func pad_name(dev: int) -> String:
	return Input.get_joy_name(dev) if dev in Input.get_connected_joypads() else "—"


func vibrate(pid: int, weak: float, strong: float, dur: float) -> void:
	if not vibration:
		return
	var dev: int = pad_for.get(pid, -1)
	if dev >= 0 and dev in Input.get_connected_joypads():
		Input.start_joy_vibration(dev, weak, strong, dur)
