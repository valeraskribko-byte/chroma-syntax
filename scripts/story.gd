extends Node2D
class_name Story
## Сюжет: вступна заставка (слайди) і діалоги з портретами під час гри.
## Ілюстрації та портрети: res://art/story/<art>.png і res://art/portraits/<who>.png,
## якщо файлу немає — малюємо процедурну заглушку.

const VW := 480.0
const VH := 270.0
const ART := "res://art/story/%s.png"
const PORTRAIT := "res://art/portraits/%s.png"
const BUST := "res://art/busts/%s.png"
const BUST_H := 102.0            # висота бюста на екрані (у координатах 480×270) — удвічі менший
const COLORS := {
	"rein": Color("ff9a4a"), "oven": Color("ffd27a"), "lira": Color("ffc2e0"), "lira_voice": Color("ffc2e0"),
	"metis": Color("9ff7ff"), "deya": Color("ff5a5a"), "severin": Color("fff2c0"), "narrator": Color("cfc8e8"), "tech": Color("8fd8c0"), "brother": Color("ffd27a"), "prisoner": Color("b8b0a0"),
}

var game
# --- вступ
var slides: Array = []
var slide := -1
var slide_t := 0.0
var on_done: Callable
# --- діалоги (візуальна новела: два бюсти, пергамент, табличка з іменем)
var queue: Array = []        # [{who, key}]
var line := {}
var line_t := 0.0
var line_idx := -1           # номер репліки в поточній сцені (для мережі)
var played := {}             # які сцени вже були
var left_actor := ""         # Рейн — завжди ліворуч
var right_actor := ""        # співрозмовник — праворуч
var active_side := 0         # 0 ліворуч, 1 праворуч
var scene_t := 0.0           # час від початку сцени (поява)
var _side_lit := [0.0, 0.0]  # плавне підсвічування того, хто говорить
var _tex := {}
var card := {}               # заставка розділу на старті
var card_t := 0.0


func _ready() -> void:
	z_index = 50


## Назва розділу на старті рівня (не зупиняє гру).
func chapter_card(ch: Dictionary) -> void:
	card = ch
	card_t = 0.0


func talking() -> bool:
	return not line.is_empty()


func playing_intro() -> bool:
	return slide >= 0


# ---------------------------------------------------------------- вступ
func play_intro(p_slides: Array, done: Callable) -> void:
	slides = p_slides
	on_done = done
	slide = 0
	slide_t = 0.0
	Audio.play("zone")


func _end_intro() -> void:
	slide = -1
	slides = []
	if on_done.is_valid():
		on_done.call()


func _next_slide() -> void:
	var s: Dictionary = slides[slide]
	var full: String = L.t(s.key)
	if slide_t * 45.0 < full.length():      # спершу дописуємо текст повністю
		slide_t = full.length() / 45.0 + 0.01
		return
	slide += 1
	slide_t = 0.0
	if slide >= slides.size():
		_end_intro()
	else:
		Audio.play("menu")


# ---------------------------------------------------------------- діалоги
## Сцена діалогу: lines = [[who, key], ...]. Кожна сцена грає лише раз.
func say(id: String, lines: Array) -> void:
	if played.has(id):
		return
	played[id] = true
	lines = lines.filter(func(l): return not String(l[0]).begins_with("oven"))   # Овен не мандрує з Рейном — репліки напарника пропускаємо
	if lines.is_empty():
		return
	var fresh := line.is_empty() and queue.is_empty()
	for l in lines:
		queue.append({"who": l[0], "key": l[1]})
	if fresh:
		left_actor = ""
		right_actor = ""
		for l in lines:      # обидва учасники з'являються одразу, як у новелі
			if l[0] == "rein":
				left_actor = "rein"
			elif right_actor == "":
				right_actor = l[0]
		scene_t = 0.0
		line_idx = -1
		Audio.play("phase", 1.2)
	if line.is_empty():
		_next_line()


func _next_line() -> void:
	if queue.is_empty():
		line = {}
		return
	line = queue.pop_front()
	line_t = 0.0
	line_idx += 1
	if line.who == "rein":
		left_actor = "rein"
		active_side = 0
	else:
		right_actor = line.who
		active_side = 1
	Audio.play("key", 0.8)


func _typed_all() -> bool:
	return line_t * 55.0 >= L.t(line.key).length()


## Гравець натиснув «далі»: спершу дописуємо репліку, потім наступна. → true, якщо перейшли.
func advance() -> bool:
	if line.is_empty():
		return false
	if not _typed_all():
		line_t = L.t(line.key).length() / 55.0 + 0.01
		return false
	_next_line()
	return true


## Клієнт: хост перейшов до репліки idx.
func sync_to(idx: int) -> void:
	while not line.is_empty() and line_idx < idx:
		_next_line()


func _line_dur(l: Dictionary) -> float:
	return 1.8 + L.t(l.key).length() * 0.05


func _process(delta: float) -> void:
	if not card.is_empty():
		card_t += delta
		if card_t > 4.5:
			card = {}
	if slide >= 0:
		slide_t += delta
		if Input.is_action_just_pressed("pause"):
			_end_intro()
		elif Input.is_action_just_pressed("start") or Input.is_action_just_pressed("p1_jump") \
				or Input.is_action_just_pressed("p1_act"):
			_next_slide()
	elif not line.is_empty():
		line_t += delta
		scene_t += delta
		for i in 2:
			_side_lit[i] = move_toward(_side_lit[i], 1.0 if i == active_side else 0.0, delta * 5.0)
	queue_redraw()


# ---------------------------------------------------------------- малювання
func _texture(path: String):
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


func _str(pos: Vector2, text: String, size: int, col: Color, font: Font = null) -> void:
	draw_string(font if font else U.mono(), pos + Vector2(0, size * 0.85), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw() -> void:
	if slide >= 0:
		_draw_slide()
	elif not line.is_empty():
		_draw_line()
	elif not card.is_empty():
		_draw_card()


func _draw_card() -> void:
	modulate.a = 1.0
	var a := clampf(card_t * 2.0, 0, 1) * clampf((4.5 - card_t) * 1.5, 0, 1)
	var gold := Color("d8b46a")
	var y := 92.0
	draw_rect(Rect2(0, y - 10, VW, 62), Color(0.02, 0.012, 0.04, 0.78 * a))
	draw_rect(Rect2(0, y - 10, VW, 1), Color(gold, 0.6 * a))
	draw_rect(Rect2(0, y + 51, VW, 1), Color(gold, 0.6 * a))
	var title: String = L.t(card.title)
	var f := U.pixel()
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(f, Vector2(VW / 2 - w / 2 + 1, y + 16), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(U.C1, 0.5 * a))
	draw_string(f, Vector2(VW / 2 - w / 2, y + 15), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Color("f3e2b8"), a))
	var sub: String = L.t(card.sub)
	var sw := U.mono().get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(U.mono(), Vector2(VW / 2 - sw / 2, y + 34), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(gold, a))


func _draw_slide() -> void:
	var s: Dictionary = slides[slide]
	var t := slide_t
	var fade := clampf(t * 2.5, 0.0, 1.0)
	draw_rect(Rect2(0, 0, VW, VH), Color("05040a"))
	var tex = _texture(ART % s.art)
	if tex:
		# повільний «наїзд камери» на ілюстрацію
		var sc := maxf(VW / tex.get_width(), (VH - 50) / tex.get_height()) * (1.0 + t * 0.012)
		var sz := Vector2(tex.get_width(), tex.get_height()) * sc
		draw_texture_rect(tex, Rect2(Vector2(VW / 2, (VH - 50) / 2) - sz / 2, sz), false, Color(1, 1, 1, fade))
	else:
		_paint(s.art, t, fade)
	# смуги кіно
	draw_rect(Rect2(0, 0, VW, 16), Color("05040a"))
	draw_rect(Rect2(0, VH - 62, VW, 62), Color(0.02, 0.016, 0.04, 0.96))
	draw_rect(Rect2(0, VH - 62, VW, 1), Color(U.C2, 0.4))
	_str(Vector2(10, 4), L.t("story.prologue"), 5, Color(U.C2, 0.8), U.pixel())
	var who: String = s.get("who", "narrator")
	var x := 20.0
	if who != "narrator":
		if _texture(PORTRAIT % who.replace("_voice", "").replace("brother", "oven")):
			_portrait(Rect2(14, VH - 56, 40, 40), who)
			x = 62.0
		_str(Vector2(x, VH - 56), L.t("who." + who), 6, COLORS.get(who, U.INK), U.pixel())
	var full: String = L.t(s.key)
	var shown := full.substr(0, int(t * 45.0))
	var ty := VH - 56 + (12 if who != "narrator" else 4)
	draw_multiline_string(U.mono(), Vector2(x, ty + 7), shown, HORIZONTAL_ALIGNMENT_LEFT, VW - x - 20, 8, -1,
		Color(1, 1, 1, fade) if who == "narrator" else Color("f4ecff"))
	var hint := L.t("story.skip")
	var hw := U.mono().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x
	_str(Vector2(VW - hw - 8, VH - 9), hint, 4, Color(1, 1, 1, 0.35 + 0.2 * sin(t * 4)))
	# індикатор слайдів
	for i in slides.size():
		draw_rect(Rect2(VW - 10 - (slides.size() - i) * 7, 6, 5, 2), U.C2 if i <= slide else Color(1, 1, 1, 0.15))


func _draw_line() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var appear := clampf(scene_t * 4.0, 0.0, 1.0)
	modulate.a = 1.0
	# затемнення світу
	draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.012, 0.05, 0.6 * appear))
	for i in 10:   # віньєтка знизу
		draw_rect(Rect2(0, VH - 90 + i * 9, VW, 9), Color(0, 0, 0, 0.05 * i * appear))
	# бюсти: неактивний — за активним
	var order := [1 - active_side, active_side]
	for side in order:
		var who: String = left_actor if side == 0 else right_actor
		if who != "":
			_draw_bust(who, side, appear, t)
	_draw_box(t, appear)


func _draw_bust(who: String, side: int, appear: float, t: float) -> void:
	var id := who.replace("_voice", "").replace("brother", "oven")
	var lit: float = _side_lit[side]
	var voice := who.ends_with("_voice") or who == "metis"
	var tex = _texture(BUST % id)
	var slide := (1.0 - appear) * 60.0
	var dim := lerpf(0.38, 1.0, lit)
	var col := Color(dim, dim, dim * 1.05, appear)
	if voice:   # голос у кабелях — примарний, з перешкодами
		col = Color(0.75 + 0.25 * lit, 0.95, 1.0, appear * (0.72 + 0.1 * sin(t * 7)))
	var sc_k := lerpf(0.94, 1.0, lit)
	if tex:
		var sc: float = BUST_H / tex.get_height() * sc_k
		var sz: Vector2 = Vector2(tex.get_width(), tex.get_height()) * sc
		var y: float = VH - sz.y + 14 + (1.0 - lit) * 8 + sin(t * 1.6 + side) * 1.2
		if side == 0:
			draw_texture_rect(tex, Rect2(Vector2(-18 - slide, y), sz), false, col)
		else:
			# праворуч дзеркалимо, щоб персонаж дивився до центру
			draw_set_transform(Vector2(VW + 18 + slide, y), 0.0, Vector2(-1, 1))
			draw_texture_rect(tex, Rect2(Vector2.ZERO, sz), false, col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if voice:
			var x0: float = -18.0 if side == 0 else VW - sz.x - 18
			for i in 6:
				var yy: float = y + fmod(t * 40.0 + i * 37.0, sz.y)
				draw_rect(Rect2(x0, yy, sz.x, 1.5), Color(0.6, 0.95, 1.0, 0.18 * appear))
	# AI-арту ще немає — бюст не показуємо (лише табличка з іменем і текст)


## Пергамент із золотою облямівкою і табличкою з іменем.
func _draw_box(t: float, appear: float) -> void:
	var who: String = line.who
	var r := Rect2(140, 214, 200, 46)   # удвічі менше вікно (було 272×66)
	r.position.y += (1.0 - appear) * 20.0
	var ink := Color("2a1c12")
	var parch := Color("eee3c8")
	var gold := Color("c89a48")
	# тінь
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.45 * appear))
	# пергамент з легким градієнтом
	for i in 8:
		var k := i / 8.0
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * k, r.size.x, r.size.y / 8.0 + 0.5), Color(parch.lerp(Color("d9c9a4"), k * 0.8), appear))
	draw_rect(r, Color(Color("3a2614"), appear), false, 2.0)
	draw_rect(r.grow(-3), Color(gold, 0.8 * appear), false, 1.0)
	# золоті «печатки» на кутах
	for c in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), Color(gold, appear))
	# табличка з іменем
	var name := L.t("who." + who)
	var f := U.pixel()
	var nw := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x + 18
	var nx := r.position.x + 14 if active_side == 0 else r.end.x - 14 - nw
	var nr := Rect2(nx, r.position.y - 9, nw, 14)
	draw_rect(nr, Color(Color("2b1d12"), appear))
	draw_rect(nr, Color(gold, appear), false, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(nr.position.x - 4, nr.get_center().y), Vector2(nr.position.x, nr.position.y), Vector2(nr.position.x, nr.end.y)]), Color(gold, appear))
	draw_colored_polygon(PackedVector2Array([Vector2(nr.end.x + 4, nr.get_center().y), Vector2(nr.end.x, nr.position.y), Vector2(nr.end.x, nr.end.y)]), Color(gold, appear))
	draw_string(f, nr.position + Vector2(9, 10), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(Color("f3e2b8"), appear))
	# текст
	var full: String = L.t(line.key)
	var shown := full.substr(0, int(line_t * 55.0))
	var voice := who.ends_with("_voice") or who == "metis"
	draw_multiline_string(U.mono(), r.position + Vector2(10, 15), shown, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 6, -1,
		Color(Color("1d4a66") if voice else ink, appear))
	# «далі»
	if _typed_all():
		var bob := sin(t * 6.0) * 1.5
		var c := Vector2(r.end.x - 12, r.end.y - 9 + bob)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -2), c + Vector2(4, -2), c + Vector2(0, 3)]), Color(Color("8a5a24"), appear))


## Портрет: AI-арт, якщо є, інакше піксельна заглушка.
func _portrait(r: Rect2, who: String) -> void:
	var id := who.replace("_voice", "").replace("brother", "oven")
	var tex = _texture(PORTRAIT % id)
	draw_rect(r, Color(0.06, 0.04, 0.1))
	if tex:
		draw_texture_rect(tex, r, false)
	else:
		_pixel_portrait(r, id)
	var col: Color = COLORS.get(who, U.INK)
	if who.ends_with("_voice") or who == "metis":   # голос у кабелях — «перешкоди»
		var t := Time.get_ticks_msec() / 1000.0
		for i in 4:
			var yy := r.position.y + fmod(t * 30.0 + i * 9.0, r.size.y)
			draw_rect(Rect2(r.position.x, yy, r.size.x, 1), Color(col, 0.35))
	draw_rect(r, Color(col, 0.8), false, 1.0)


func _pixel_portrait(r: Rect2, id: String) -> void:
	var u := r.size.x / 12.0
	var o := r.position
	var px := func(x: float, y: float, w: float, h: float, c: Color) -> void:
		draw_rect(Rect2(o + Vector2(x, y) * u, Vector2(w, h) * u), c)
	match id:
		"tech":   # кібер-технік: окуляр-імплант, неголений, порваний плащ
			px.call(3, 2, 6, 7, Color("c89a78"))
			px.call(3, 1, 6, 2, Color("2a2420"))
			px.call(4, 4, 2, 1, Color("40ffd0")); px.call(4, 4, 2, 1, Color("40ffd0"))       # кібер-окуляр
			px.call(7, 4, 1, 1, Color("2a1a10"))
			px.call(4, 7, 4, 2, Color("6a5a50"))                                           # щетина
			px.call(1, 9, 10, 3, Color("3a3a44")); px.call(5, 10, 1, 2, Color("8a2a2a"))     # плащ, кров
		"rein":
			px.call(2, 1, 2, 3, Color("d9692a")); px.call(8, 1, 2, 3, Color("d9692a"))      # вуха
			px.call(3, 2, 1, 1, Color("2a1206")); px.call(8, 1, 1, 1, Color("2a1206"))      # надірване вухо
			px.call(2, 3, 8, 6, Color("e07a32"))                                           # голова
			px.call(4, 6, 4, 4, Color("fff0e0"))                                           # морда
			px.call(3, 5, 2, 1, Color("ffb000")); px.call(7, 5, 2, 1, Color("ffb000"))      # бурштинові очі
			px.call(5, 8, 2, 1, Color("1a0a06"))
			px.call(1, 10, 10, 2, Color("e0592a"))                                         # шарф
		"lira":
			px.call(3, 2, 2, 3, Color("f0a060")); px.call(7, 2, 2, 3, Color("f0a060"))
			px.call(3, 4, 6, 5, Color("f4b070"))
			px.call(4, 6, 4, 3, Color("fff4ea"))
			px.call(4, 5, 1, 1, Color("6a3a20")); px.call(7, 5, 1, 1, Color("6a3a20"))
			px.call(2, 4, 1, 3, Color("3a3a50")); px.call(9, 4, 1, 3, Color("3a3a50"))      # навушники
			px.call(2, 9, 8, 3, Color("3a4a7a")); px.call(5, 10, 1, 1, Color("ffe080"))     # худі із зіркою
		"oven":
			px.call(3, 1, 6, 8, Color("c89a7a"))                                           # голена голова
			px.call(3, 1, 6, 1, Color("ffd27a")); px.call(2, 2, 1, 2, Color("ffd27a")); px.call(9, 2, 1, 2, Color("ffd27a"))  # ореол-схема
			px.call(4, 4, 2, 2, Color("40e0ff")); px.call(7, 4, 1, 1, Color("2a1a14"))       # монокль
			px.call(5, 7, 2, 1, Color("6a4a3a"))
			px.call(1, 9, 10, 3, Color("ece2c8")); px.call(5, 9, 2, 3, Color("ffd27a"))      # ряса
		"metis":
			var t := Time.get_ticks_msec() / 400.0
			for i in 6:
				var a := t + i * TAU / 6.0
				px.call(6 + cos(a) * 3 - 1, 6 + sin(a) * 3 - 1, 2, 2, Color(0.6, 0.97, 1.0, 0.6))
			px.call(4, 4, 4, 4, Color("fff6c8"))
			px.call(5, 5, 2, 2, Color.WHITE)
		"deya":
			px.call(2, 1, 8, 8, Color("1a1a22"))
			px.call(3, 4, 6, 1, Color("ff3030"))                                           # візор
			px.call(2, 0, 2, 2, Color("8a8a96")); px.call(8, 0, 2, 2, Color("8a8a96"))      # вовчі вуха
			px.call(3, 9, 6, 1, Color("ffd060"))                                           # Нашийник Псалму
			px.call(1, 9, 10, 3, Color("23232c")); px.call(5, 10, 2, 1, Color("ffd060"))
		"severin":
			px.call(3, 2, 6, 7, Color("d8c0a8"))
			px.call(2, 0, 8, 1, Color("fff2c0"))                                           # ореол
			px.call(4, 5, 1, 1, Color("3a3040")); px.call(7, 5, 1, 1, Color("3a3040"))
			px.call(1, 9, 10, 3, Color("f4ecd8")); px.call(5, 9, 2, 3, Color("ffd060"))
		_:
			px.call(3, 3, 6, 6, Color("8a86a8"))


# ---------------------------------------------------------------- процедурні ілюстрації вступу
func _paint(art: String, t: float, fade: float) -> void:
	var h := VH - 62.0
	var gold := Color("ffcf6b")
	var sky_top := Color("0a0718")
	var sky_bot := Color("3a1636")
	for i in 24:
		var k := i / 24.0
		draw_rect(Rect2(0, h * k, VW, h / 24.0 + 1), sky_top.lerp(sky_bot, k) * Color(1, 1, 1, fade))
	var rng := RandomNumberGenerator.new()
	rng.seed = art.hash()
	match art:
		"city", "church":
			# промінь Собору і місто
			var cx := 240.0
			for i in 6:
				var w := 30.0 + i * 22.0
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 6, 30), Vector2(cx + 6, 30), Vector2(cx + w, h), Vector2(cx - w, h)]), Color(gold, 0.035 * fade))
			draw_rect(Rect2(cx - 10, 40, 20, h - 40), Color(0.1, 0.08, 0.16, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 10, 40), Vector2(cx, 14), Vector2(cx + 10, 40)]), Color(0.12, 0.1, 0.18, fade))
			draw_arc(Vector2(cx, 34), 14 + sin(t * 2) * 1.5, 0, TAU, 32, Color(gold, 0.8 * fade), 1.5)
			draw_circle(Vector2(cx, 70), 5, Color(gold, fade))
			for b in 26:
				var bx := rng.randf_range(0, VW)
				var bw := rng.randf_range(16, 40)
				var bh := rng.randf_range(40, 130)
				draw_rect(Rect2(bx, h - bh, bw, bh), Color(0.05, 0.04, 0.09, fade))
				for wy in range(int(h - bh + 6), int(h - 4), 7):
					for wx in range(int(bx + 3), int(bx + bw - 3), 6):
						if rng.randf() < 0.35:
							draw_rect(Rect2(wx, wy, 2, 3), Color(gold if rng.randf() < 0.6 else U.C1, 0.7 * fade))
			if art == "church":
				for i in 3:
					draw_arc(Vector2(cx, 34), 22 + i * 10 + fmod(t * 8, 10), 0, TAU, 40, Color(gold, (0.3 - i * 0.08) * fade), 1.0)
		"core":
			var c := Vector2(240, h / 2)
			draw_rect(Rect2(c.x - 40, 14, 80, h - 14), Color(0.3, 0.8, 1.0, 0.07 * fade))
			draw_rect(Rect2(c.x - 40, 14, 80, h - 14), Color(U.C1, 0.5 * fade), false, 1.0)
			for i in 7:
				var a := t * 0.8 + i * TAU / 7.0
				draw_circle(c + Vector2(cos(a) * 18, sin(a * 1.3) * 26), 7, Color(1, 0.95, 0.75, 0.25 * fade))
			draw_circle(c, 14 + sin(t * 3) * 2, Color(1, 0.96, 0.8, 0.85 * fade))
			for i in 5:
				var y := 30.0 + i * 30.0
				draw_line(Vector2(c.x - 40, y), Vector2(c.x + 40, y + 10), Color(gold, 0.6 * fade), 1.0)
			for sx in [90.0, 150.0, 330.0, 390.0]:
				draw_rect(Rect2(sx - 10, 60, 20, 60), Color(0.9, 0.95, 1.0, 0.08 * fade))
				draw_rect(Rect2(sx - 10, 60, 20, 60), Color(U.C1, 0.4 * fade), false, 1.0)
				draw_circle(Vector2(sx, 80), 4, Color(0.2, 0.15, 0.25, fade))
				draw_line(Vector2(sx, 120), Vector2(c.x - 40 if sx < 240 else c.x + 40, h / 2), Color(gold, 0.4 * fade), 1.0)
		"window":
			draw_rect(Rect2(120, 30, 240, h - 40), Color(0.03, 0.02, 0.06, fade))
			draw_rect(Rect2(150, 50, 180, 120), Color(0.08, 0.1, 0.2, fade))
			for i in 40:
				var rx := rng.randf_range(150, 330)
				var ry := fmod(rng.randf_range(0, 120) + t * 120.0, 120.0) + 50
				draw_line(Vector2(rx, ry), Vector2(rx - 2, ry + 6), Color(0.6, 0.7, 1.0, 0.35 * fade), 1.0)
			draw_rect(Rect2(238, 50, 4, 120), Color(0.03, 0.02, 0.06, fade))
			draw_circle(Vector2(200, 168), 60, Color(1, 0.7, 0.35, 0.08 * fade))
			# силует Ліри з навушниками
			draw_rect(Rect2(190, 140, 22, 40), Color(0.02, 0.01, 0.03, fade))
			draw_circle(Vector2(201, 132), 10, Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(193, 126), Vector2(195, 114), Vector2(199, 124)]), Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(203, 124), Vector2(207, 114), Vector2(209, 126)]), Color(0.02, 0.01, 0.03, fade))
			draw_arc(Vector2(201, 132), 11, PI, TAU, 12, Color(1, 0.6, 0.8, 0.6 * fade), 1.5)
			for i in 3:   # нотки пісні
				var nx := 220.0 + i * 12 + sin(t * 2 + i) * 3
				var ny := 120.0 - fmod(t * 10 + i * 12, 36)
				draw_circle(Vector2(nx, ny), 1.5, Color(1, 0.8, 0.9, 0.7 * fade))
		"door":
			draw_rect(Rect2(170, 24, 140, h - 24), Color(0.06, 0.05, 0.08, fade))
			draw_rect(Rect2(190, 40, 100, h - 40), Color(0.1, 0.08, 0.12, fade))
			var sp := 0.6 + 0.4 * sin(t * 4)
			draw_circle(Vector2(240, 100), 22, Color(1, 1, 1, 0.12 * sp * fade))
			draw_arc(Vector2(240, 100), 16, 0, TAU, 32, Color(1, 1, 1, 0.9 * fade), 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(240, 88), Vector2(250, 104), Vector2(230, 104)]), Color(1, 1, 1, 0.9 * fade))
			# силует Деї з червоним візором
			draw_rect(Rect2(330, 90, 30, h - 90), Color(0.02, 0.02, 0.03, fade))
			draw_circle(Vector2(345, 82), 11, Color(0.02, 0.02, 0.03, fade))
			draw_rect(Rect2(338, 80, 14, 2), Color(1, 0.2, 0.2, fade))
			draw_rect(Rect2(356, 120, 8, 40), Color(0.15, 0.12, 0.1, fade))
		"transport":
			for i in 30:
				draw_rect(Rect2(rng.randf_range(0, VW), rng.randf_range(10, h * 0.6), 1, 1), Color(1, 1, 1, 0.4 * fade))
			var tx := 300.0 + t * 8.0
			var ty := 90.0 - t * 10.0
			draw_rect(Rect2(tx - 26, ty - 6, 52, 12), Color(0.85, 0.85, 0.9, fade))
			draw_rect(Rect2(tx - 26, ty + 4, 52, 2), Color(gold, fade))
			draw_rect(Rect2(tx - 30, ty - 2, 4, 4), Color(1, 0.3, 0.3, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(tx - 10, ty + 6), Vector2(tx + 10, ty + 6), Vector2(tx + 40, h), Vector2(tx - 40, h)]), Color(1, 1, 0.9, 0.06 * fade))
			draw_rect(Rect2(0, h - 30, VW, 30), Color(0.04, 0.03, 0.07, fade))
			# Рейн на даху — силует із вухами і хвостом
			draw_rect(Rect2(120, h - 52, 8, 22), Color(0.02, 0.01, 0.03, fade))
			draw_circle(Vector2(124, h - 56), 5, Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(119, h - 58), Vector2(120, h - 66), Vector2(123, h - 59)]), Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(125, h - 59), Vector2(128, h - 66), Vector2(129, h - 58)]), Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(120, h - 36), Vector2(104, h - 30), Vector2(110, h - 40)]), Color(0.02, 0.01, 0.03, fade))
			draw_rect(Rect2(126, h - 48, 14, 2), Color(1, 0.45, 0.15, fade))     # шарф на вітрі
		"rein":
			draw_circle(Vector2(240, h + 30), 120, Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(160, 70), Vector2(175, -10), Vector2(210, 50)]), Color(0.02, 0.01, 0.03, fade))
			draw_colored_polygon(PackedVector2Array([Vector2(270, 50), Vector2(305, -10), Vector2(320, 70)]), Color(0.02, 0.01, 0.03, fade))
			var glow := 0.6 + 0.4 * sin(t * 5)
			draw_rect(Rect2(205, 110, 18, 5), Color(1, 0.7, 0.1, glow * fade))
			draw_rect(Rect2(257, 110, 18, 5), Color(1, 0.7, 0.1, glow * fade))
			for i in 8:   # струм, що біжить по ньому
				var a := rng.randf_range(0, TAU)
				var p0 := Vector2(240, 150) + Vector2(cos(a), sin(a)) * rng.randf_range(40, 110)
				var p1 := p0 + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12))
				draw_line(p0, p1, Color(U.C1, (0.3 + 0.5 * absf(sin(t * 7 + i))) * fade), 1.0)
