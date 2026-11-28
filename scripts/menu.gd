extends Control
## Головне меню: продовжити, нова гра, розділи, налаштування.
## Аргументи командного рядка для тестів: --local, --level=N, --page=..., --shot=...

class FakeCam:
	var pos := Vector2(240, 135)
	func get_screen_center_position() -> Vector2:
		return pos

var _cam := FakeCam.new()
var _page := "main"
var _box: VBoxContainer
var _settings: SettingsPanel
var _t := 0.0
var _args := {}
var _built_lang := ""
static var reopen_settings := false


func _ready() -> void:
	theme = UiKit.theme()
	size = Vector2(480, 270)
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else true
	_build_background()
	rebuild()
	get_window().size_changed.connect(_on_resize)
	_on_resize()
	_autorun.call_deferred()


func _on_resize() -> void:
	var ws := Vector2(get_window().size)
	U.zoom = maxf(1.0, minf(ws.x / 480.0, ws.y / 270.0))


func _autorun() -> void:
	if _args.has("page"):
		_show(str(_args.page))
	if _args.has("shot"):   # для документації: --shot=user://menu.png
		await get_tree().create_timer(2.5).timeout
		get_viewport().get_texture().get_image().save_png(str(_args.shot))
		get_tree().quit()
		return
	if _args.has("level"):
		Settings.level = int(_args.level)
	if _args.has("local"):
		_start_local()


func _build_background() -> void:
	var bl := CanvasLayer.new()
	bl.layer = -1
	add_child(bl)
	var bd := Backdrop.new()
	bd.cam = _cam
	bl.add_child(bd)
	var fl := CanvasLayer.new()
	fl.layer = -1
	add_child(fl)
	var fg := Foreground.new()
	fg.cam = _cam
	fl.add_child(fg)
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.01, 0.03, 0.92))
	g.set_color(1, Color(0.01, 0.01, 0.03, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2.ZERO
	shade.size = Vector2(330, 270)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)


func rebuild(keep_settings := false) -> void:
	if _built_lang != "" and _built_lang != L.lang:
		# мову змінено — перезапускаємо меню, щоб фон і вивіски теж перекласти
		reopen_settings = true
		get_tree().reload_current_scene.call_deferred()
		return
	_built_lang = L.lang
	if reopen_settings:
		reopen_settings = false
		keep_settings = true
	for c in get_children():
		if c is CanvasLayer or c is TextureRect:
			continue
		c.queue_free()
	var t1 := UiKit.label("CHROMA-SYNTAX", 16, Color(U.C1, 0.7), U.pixel())
	t1.position = Vector2(25.5, 22)
	add_child(t1)
	var t2 := UiKit.label("CHROMA-SYNTAX", 16, U.C2, U.pixel())
	t2.position = Vector2(24, 21)
	add_child(t2)
	var sub := UiKit.label(L.t("menu.subtitle"), 7, U.INK)
	sub.position = Vector2(26, 44)
	add_child(sub)
	var hint := UiKit.label(L.t("menu.hint"), 5, U.DIM)
	hint.position = Vector2(26, 258)
	add_child(hint)
	_box = UiKit.vbox(3)
	_box.position = Vector2(24, 66)
	_box.custom_minimum_size = Vector2(230, 0)
	add_child(_box)
	_show("settings" if keep_settings else _page)


func _show(page: String) -> void:
	_page = page
	for c in _box.get_children():
		c.queue_free()
	_settings = null
	match page:
		"main":
			var last := Save.latest()
			if last > 0:
				_box.add_child(UiKit.button(L.t("menu.continue"), func(): _continue(last), 9))
				var sm := UiKit.label(Save.summary(last), 5, U.DIM)
				_box.add_child(sm)
			_box.add_child(UiKit.button(L.t("menu.new_game"), func(): _show("new"), 9))
			_box.add_child(UiKit.button(L.t("menu.chapters"), func(): _show("chapters"), 9))
			_box.add_child(UiKit.button(L.t("menu.settings"), func(): _show("settings"), 9))
			_box.add_child(UiKit.button(L.t("menu.quit"), func(): get_tree().quit(), 9))
		"local":
			_box.add_child(UiKit.label(L.t("menu.local_title"), 8, U.C1, U.pixel()))
			_box.add_child(_level_cycler())
			_box.add_child(UiKit.cycler(L.t("set.difficulty"), [0, 1, 2], [L.t("set.diff0"), L.t("set.diff1"), L.t("set.diff2")],
				Settings.difficulty, func(v): Settings.set_and_save("difficulty", v)))
			_box.add_child(UiKit.button("▶ " + L.t("menu.start"), _start_local, 9))
			_box.add_child(UiKit.button("← " + L.t("menu.back"), func(): _show("main")))
		"new":
			_box.add_child(UiKit.label(L.t("menu.new_title"), 8, U.C1, U.pixel()))
			_box.add_child(UiKit.cycler(L.t("set.difficulty"), [0, 1, 2], [L.t("set.diff0"), L.t("set.diff1"), L.t("set.diff2")],
				Settings.difficulty, func(v): Settings.set_and_save("difficulty", v)))
			_box.add_child(UiKit.label(L.t("menu.pick_slot"), 6, U.INK))
			for n in range(1, Save.SLOTS + 1):
				var txt := Save.summary(n) + ("  " + L.t("menu.overwrite") if Save.exists(n) else "")
				_box.add_child(UiKit.button(txt, func(): _new_game(n), 6))
			_box.add_child(UiKit.button("← " + L.t("menu.back"), func(): _show("main")))
		"chapters":
			_box.add_child(UiKit.label(L.t("menu.chapters_title"), 8, U.C1, U.pixel()))
			var sl := Save.slot if Save.slot > 0 else Save.latest()
			if sl > 0 and Save.slot != sl:
				Save.slot = sl
				Save.data = Save.read(sl)
			if sl > 0:
				_box.add_child(UiKit.label(Save.summary(sl), 5, U.DIM))
			var desc := UiKit.label("", 5, U.INK)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.custom_minimum_size = Vector2(230, 0)
			for c in Chapters.LIST:
				var title := L.t(c.title)
				var b: Button
				if not Chapters.playable(c.id):
					b = UiKit.button(L.t("menu.in_dev", [title]), func(): pass, 6)
					b.disabled = true
				elif sl <= 0 or c.id > Save.unlocked():
					b = UiKit.button(L.t("menu.locked", [title]), func(): desc.text = L.t("menu.no_save") if sl <= 0 else L.t(c.desc), 6)
				else:
					var cid: int = c.id
					b = UiKit.button("▶ " + title, func(): _play_chapter(cid), 6)
				var dk: String = c.desc
				b.focus_entered.connect(func(): desc.text = L.t(dk))
				_box.add_child(b)
			_box.add_child(desc)
			_box.add_child(UiKit.button("← " + L.t("menu.back"), func(): _show("main")))
		"settings":
			_settings = SettingsPanel.new()
			_settings.closed.connect(func(): _show("main"))
			_box.add_child(_settings)
	await get_tree().process_frame
	if _settings:
		_settings.focus()
	else:
		UiKit.focus_first(_box)


func _level_cycler() -> Button:
	var vals := []
	var names := []
	for i in range(1, Settings.LEVELS + 1):
		if i in [5, 6, 7, 8]:   # частини ярусу 1 — граються в складі рівня 9
			continue
		var open: bool = i <= Settings.unlocked or (i == 9 and Settings.unlocked >= 5)   # 9 — увесь ярус 1, відкритий разом із тюрмою
		if open and ResourceLoader.exists("res://scripts/levels/level_%02d.gd" % i):
			vals.append(i)
			var ch := Chapters.by_level(i)
			names.append(L.t(ch.title) if ch.level == i else L.t("l%d.title" % i))
	if not Settings.level in vals:
		Settings.level = 1
	return UiKit.cycler(L.t("menu.level"), vals, names, Settings.level, func(v): Settings.level = v)


func _continue(n: int) -> void:
	if Save.load_slot(n):
		_start_local(true)


func _new_game(n: int) -> void:
	Save.new_game(n)
	_start_local(true)


func _play_chapter(id: int) -> void:
	Save.start_chapter(id)
	_start_local(true)


func _start_local(with_save := false) -> void:
	if not with_save:
		Save.slot = 0       # швидкий старт (тести, --local): без збереження
	_go_game()


func _go_game() -> void:
	Settings.show_intro = true
	Settings.story_mode = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> void:
	_t += delta
	_cam.pos.x = 240 + _t * 12.0
	if Input.is_action_just_pressed("ui_cancel") and _page != "main" and (_settings == null or _settings._capture.is_empty()):
		_show("main")
