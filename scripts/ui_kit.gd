class_name UiKit
## Спільні елементи інтерфейсу в неоновому стилі (меню, пауза, налаштування).

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = U.mono()
	t.default_font_size = 7
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.02, 0.02, 0.05, 0.55)
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	var focus := normal.duplicate()
	focus.bg_color = Color(U.C1, 0.18)
	focus.border_color = U.C1
	focus.border_width_left = 3
	var pressed := focus.duplicate()
	pressed.bg_color = Color(U.C1, 0.35)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0, 0, 0, 0.3)
	for cls in ["Button", "CheckButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, focus)
		t.set_stylebox("focus", cls, focus)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_color("font_color", cls, U.INK)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_focus_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, Color.WHITE)
		t.set_color("font_disabled_color", cls, U.DIM)
		t.set_constant("h_separation", cls, 4)
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.03, 0.03, 0.07, 0.9)
	le.border_color = Color(U.C1, 0.5)
	le.set_border_width_all(1)
	le.content_margin_left = 4
	t.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate()
	lef.border_color = U.C1
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_color("caret_color", "LineEdit", U.C1)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(1, 1, 1, 0.15)
	sl.content_margin_top = 1
	sl.content_margin_bottom = 1
	t.set_stylebox("slider", "HSlider", sl)
	var gr := StyleBoxFlat.new()
	gr.bg_color = U.C1
	gr.content_margin_top = 1
	gr.content_margin_bottom = 1
	t.set_stylebox("grabber_area", "HSlider", gr)
	t.set_stylebox("grabber_area_highlight", "HSlider", gr)
	var pn := StyleBoxFlat.new()
	pn.bg_color = Color(0.02, 0.02, 0.05, 0.82)
	pn.border_color = Color(U.C1, 0.35)
	pn.set_border_width_all(1)
	t.set_stylebox("panel", "PanelContainer", pn)
	t.set_stylebox("panel", "Panel", pn)
	t.set_color("font_color", "Label", U.INK)
	_theme = t
	return t


static func label(text: String, size := 7, col := U.INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font:
		l.add_theme_font_override("font", font)
	return l


static func button(text: String, cb: Callable, size := 7) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func(): Audio.play("menu"); cb.call())
	b.focus_entered.connect(func(): Audio.play("tick"))
	return b


## Кнопка-перемикач значень: Enter/клік — наступне, ←/→ — назад/вперед.
static func cycler(caption: String, values: Array, names: Array, current, on_change: Callable, size := 7) -> Button:
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	var idx := [maxi(0, values.find(current))]
	var refresh := func(): b.text = "%s:  ◀ %s ▶" % [caption, names[idx[0]]]
	refresh.call()
	var step := func(d: int):
		idx[0] = (idx[0] + d + values.size()) % values.size()
		refresh.call()
		Audio.play("tick")
		on_change.call(values[idx[0]])
	b.pressed.connect(func(): step.call(1))
	b.gui_input.connect(func(e: InputEvent):
		if e.is_action_pressed("ui_left"):
			step.call(-1)
			b.accept_event()
		elif e.is_action_pressed("ui_right"):
			step.call(1)
			b.accept_event())
	b.focus_entered.connect(func(): Audio.play("tick"))
	return b


static func vbox(sep := 2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


## Перший доступний для фокусу нащадок.
static func focus_first(root: Node) -> void:
	for c in root.find_children("*", "Control", true, false):
		if c is Control and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			c.grab_focus()
			return
