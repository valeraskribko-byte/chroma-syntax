extends PanelContainer
class_name SettingsPanel
## Панель налаштувань: Загальні / Керування (перепризначення клавіш) / Геймпади.
## Використовується в головному меню і в паузі.

signal closed

var _tab := 0
var _body: VBoxContainer
var _tabs_row: HBoxContainer
var _capture := {}           # {pid, action, button} — очікуємо натискання клавіші
var _pad_lit := {}           # device -> час підсвітки
var _pad_labels := {}


func _ready() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(300, 196)
	var root := UiKit.vbox(4)
	add_child(root)
	var head := UiKit.hbox(6)
	root.add_child(head)
	head.add_child(UiKit.label(L.t("menu.settings"), 8, U.C1, U.pixel()))
	_tabs_row = UiKit.hbox(2)
	root.add_child(_tabs_row)
	for i in 3:
		var key: String = ["set.tab_general", "set.tab_controls", "set.tab_pads"][i]
		var b := UiKit.button(L.t(key), _set_tab.bind(i), 6)
		_tabs_row.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = UiKit.vbox(2)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	root.add_child(UiKit.button("← " + L.t("menu.back"), func(): closed.emit(), 7))
	Input.joy_connection_changed.connect(func(_d, _c): _on_settings_changed())
	_build()


func _on_settings_changed() -> void:
	if _tab == 2:
		_build()


func _set_tab(i: int) -> void:
	_tab = i
	_build()
	await get_tree().process_frame
	UiKit.focus_first(_body)


func focus() -> void:
	UiKit.focus_first(self)


func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()
	_capture = {}
	_pad_labels = {}


func _build() -> void:
	_clear()
	for i in _tabs_row.get_child_count():
		var b: Button = _tabs_row.get_child(i)
		b.add_theme_color_override("font_color", U.C1 if i == _tab else U.DIM)
	match _tab:
		0:
			_build_general()
		1:
			_build_controls()
		2:
			_build_pads()


func _build_general() -> void:
	var langs: Array = L.LANGS
	var names := langs.map(func(c): return L.NAMES[c])
	_body.add_child(UiKit.cycler(L.t("set.language"), langs, names, Settings.lang, func(v):
		Settings.set_and_save("lang", v)
		_rebuild_all.call_deferred()))
	var vol_row := UiKit.hbox(6)
	vol_row.add_child(UiKit.label(L.t("set.master"), 7))
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 1
	sl.step = 0.05
	sl.value = Settings.volume
	sl.custom_minimum_size = Vector2(120, 8)
	sl.focus_mode = Control.FOCUS_ALL
	sl.value_changed.connect(func(v): Settings.set_and_save("volume", v); Audio.play("tick"))
	vol_row.add_child(sl)
	_body.add_child(vol_row)
	var onoff := [L.t("off"), L.t("on")]
	_body.add_child(UiKit.cycler(L.t("set.fullscreen"), [false, true], onoff, Settings.fullscreen, func(v): Settings.set_and_save("fullscreen", v)))
	_body.add_child(UiKit.cycler(L.t("set.graphics_3d"), [true, false], [L.t("set.g3d_on"), L.t("set.g3d_off")], Settings.graphics_3d, func(v): Settings.set_and_save("graphics_3d", v)))
	_body.add_child(UiKit.cycler(L.t("set.postfx"), [false, true], onoff, Settings.post_fx, func(v): Settings.set_and_save("post_fx", v)))
	_body.add_child(UiKit.cycler(L.t("set.cam_zoom"), [1.3, 1.6, 2.0], [L.t("set.zoom0"), L.t("set.zoom1"), L.t("set.zoom2")],
		Settings.cam_zoom, func(v): Settings.set_and_save("cam_zoom", v)))
	_body.add_child(UiKit.cycler(L.t("set.difficulty"), [0, 1, 2], [L.t("set.diff0"), L.t("set.diff1"), L.t("set.diff2")],
		Settings.difficulty, func(v): Settings.set_and_save("difficulty", v)))
	_body.add_child(UiKit.cycler(L.t("set.juice"), [false, true], onoff, Settings.juice, func(v): Settings.set_and_save("juice", v)))
	_body.add_child(UiKit.cycler(L.t("set.consequences"), [false, true], onoff, Settings.consequences, func(v): Settings.set_and_save("consequences", v)))


func _rebuild_all() -> void:
	# мову змінено — перебудовуємо батьківське меню повністю
	var p := get_parent()
	while p and not p.has_method("rebuild"):
		p = p.get_parent()
	if p:
		p.rebuild(true)


func _build_controls() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	_body.add_child(grid)
	grid.add_child(UiKit.label("", 6))
	grid.add_child(UiKit.label(L.t("role.p1_short"), 6, U.C1))
	for a in Settings.ACTIONS:
		grid.add_child(UiKit.label(L.t("act." + a), 6))
		for pid in [1]:
			var b := Button.new()
			b.text = "[ %s ]" % Settings.key_label(pid, a)
			b.custom_minimum_size = Vector2(70, 0)
			b.add_theme_font_size_override("font_size", 6)
			b.focus_mode = Control.FOCUS_ALL
			b.pressed.connect(_start_capture.bind(pid, a, b))
			grid.add_child(b)
	_body.add_child(UiKit.label(L.t("set.pad_layout"), 5, U.DIM))
	_body.add_child(UiKit.button(L.t("set.reset"), func(): Settings.reset_keys(); _build(), 6))


func _start_capture(pid: int, action: String, b: Button) -> void:
	_capture = {"pid": pid, "action": action, "button": b}
	b.text = L.t("set.press_key")


func _input(event: InputEvent) -> void:
	if not _capture.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.physical_keycode != KEY_ESCAPE:
			Settings.rebind(_capture.pid, _capture.action, event.physical_keycode)
			Audio.play("link")
		var a: String = _capture.action
		var pid: int = _capture.pid
		_capture = {}
		_build()
		await get_tree().process_frame
		for c in _body.find_children("*", "Button", true, false):
			if c.text == "[ %s ]" % Settings.key_label(pid, a):
				c.grab_focus()
				break
		return
	if event is InputEventJoypadButton and event.pressed:
		_pad_lit[event.device] = 0.6


func _process(delta: float) -> void:
	for d in _pad_lit.keys():
		_pad_lit[d] -= delta
	for d in _pad_labels:
		var l: Label = _pad_labels[d]
		l.add_theme_color_override("font_color", U.GOOD if _pad_lit.get(d, 0.0) > 0 else U.INK)


func _build_pads() -> void:
	var pads := Input.get_connected_joypads()
	_body.add_child(UiKit.label(L.t("set.pads_found", [pads.size()]), 7, U.C1))
	for d in pads:
		var l := UiKit.label("  #%d  %s" % [d, Input.get_joy_name(d)], 6)
		_pad_labels[d] = l
		_body.add_child(l)
	_body.add_child(UiKit.label(L.t("set.pad_test"), 5, U.DIM))
	var values := [-1, 0, 1, 2, 3]
	var names := [L.t("set.pad_none")]
	for i in 4:
		names.append(L.t("set.pad_n", [i, Settings.pad_name(i)]))
	for pid in [1]:
		_body.add_child(UiKit.cycler(L.t("set.pad_for", ["P%d" % pid]), values, names, Settings.pad_for[pid], func(v):
			var pf: Dictionary = Settings.pad_for.duplicate()
			pf[pid] = v
			Settings.set_and_save("pad_for", pf), 6))
	var onoff := [L.t("off"), L.t("on")]
	_body.add_child(UiKit.cycler(L.t("set.vibration"), [false, true], onoff, Settings.vibration, func(v):
		Settings.set_and_save("vibration", v)
		Settings.vibrate(1, 0.5, 0.5, 0.25), 6))
	_body.add_child(UiKit.label(L.t("set.pad_layout"), 5, U.DIM))
