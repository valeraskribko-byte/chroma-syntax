extends Node
class_name Vfx
## Система візуальних ефектів: частинки зі шлейфами, енергетичні промені, анімація зсуву бітів,
## заряд і вибух OVERFLOW, розсипання/збирання персонажа, осколки SEGFAULT, відчинення дверей, лазер.
## Ефекти запускаються через spawn(тип, дані); у мережевій грі хост дублює їх клієнту.

var game: Node
var parts := []     # частинки
var fx := []        # активні ефекти {type, t, dur, ...}


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func ease_io(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


# ------------------------------------------------------------------ частинки
## kind: "spark" (лінія-шлейф), "px" (піксель), "smoke" (дим), "glyph" (біт 0/1), "ember" (жаринка)
func emit(p: Vector2, v: Vector2, col: Color, life: float, opts := {}) -> void:
	parts.append({
		"p": p, "pp": p, "v": v, "col": col, "col2": opts.get("col2", col), "life": life, "max": life,
		"size": opts.get("size", 1.0), "grav": opts.get("grav", 0.0), "drag": opts.get("drag", 0.0),
		"kind": opts.get("kind", "px"), "glow": opts.get("glow", 0.0), "txt": opts.get("txt", ""),
		"grow": opts.get("grow", 0.0), "wob": randf() * TAU,
	})


func sparks(c: Vector2, n: int, speed: float, col: Color, col2: Color, life := 0.6, grav := 300.0, spread := TAU, dir := 0.0) -> void:
	for i in n:
		var a := dir + randf_range(-spread * 0.5, spread * 0.5)
		var s := speed * randf_range(0.35, 1.2)
		emit(c, Vector2(cos(a), sin(a)) * s, col, life * randf_range(0.5, 1.2),
			{"col2": col2, "kind": "spark", "grav": grav, "drag": 1.6, "size": randf_range(0.8, 1.6), "glow": 0.5})


func smoke(c: Vector2, n: int, col := Color(0.12, 0.11, 0.16), life := 2.2, r := 6.0) -> void:
	for i in n:
		emit(c + Vector2(randf_range(-r, r), randf_range(-r, r)), Vector2(randf_range(-20, 20), randf_range(-30, -8)), col, life * randf_range(0.7, 1.3),
			{"kind": "smoke", "size": randf_range(3, 6), "grow": randf_range(6, 11), "drag": 1.4})


func glyphs(c: Vector2, n: int, col: Color, speed := 60.0, life := 1.0) -> void:
	for i in n:
		var a := randf() * TAU
		emit(c, Vector2(cos(a), sin(a) - 0.6) * speed * randf_range(0.4, 1.0), col, life * randf_range(0.6, 1.2),
			{"kind": "glyph", "txt": "1" if randf() < 0.6 else "0", "grav": 60.0, "drag": 1.0, "size": randf_range(3.5, 5.0)})


func update(delta: float) -> void:
	for q in parts:
		q.pp = q.p
		q.v.y += q.grav * delta
		q.v *= maxf(0.0, 1.0 - q.drag * delta)
		q.p += q.v * delta
		q.life -= delta
		q.size += q.grow * delta
	parts = parts.filter(func(q): return q.life > 0)
	for f in fx:
		f.t += delta
		_tick(f, delta)
	fx = fx.filter(func(f): return f.t < f.dur)


# ------------------------------------------------------------------ запуск ефектів
func spawn(type: String, d: Dictionary) -> void:
	var f := d.duplicate()
	f.type = type
	f.t = 0.0
	match type:
		"shift":
			f.dur = 1.9
			if game:
				game.surge_at[d.gen] = now() + 0.95
		"charge":
			f.dur = d.get("dur", 0.9)
		"explosion":
			f.dur = 1.6
			_explosion_burst(d.p)
		"dissolve":
			f.dur = 0.5
			_dissolve(d.p, d.col)
		"beam_in":
			f.dur = 0.7
		"segfault":
			f.dur = 1.3
			_shatter_beam(d.pts)
		"door_open":
			f.dur = 0.8
		"link_made":
			f.dur = 0.6
			for p in d.pts:
				sparks(p, 10, 90.0, Color.WHITE, U.C1, 0.4, 0.0)
		"jump_ring":
			f.dur = 0.35
		_:
			f.dur = 1.0
	fx.append(f)


func _tick(f: Dictionary, delta: float) -> void:
	match f.type:
		"charge":
			if randf() < 0.5:
				glyphs(f.p + Vector2(randf_range(-6, 6), -6), 1, Color(1, 0.3, 0.3), 50.0, 0.8)
			if game:
				game.shake = maxf(game.shake, f.t / f.dur * 0.25)
		"beam_in":
			if f.t < 0.45 and randf() < 0.9:
				var a := randf() * TAU
				var r := randf_range(14, 22)
				var p0: Vector2 = f.p + Vector2(cos(a) * r, sin(a) * r * 0.6 - 11)
				emit(p0, (f.p + Vector2(0, -11) - p0) * 3.0, f.col, 0.3, {"kind": "spark", "glow": 0.6})
		"door_open":
			if f.t < 0.5 and randf() < 0.6:
				smoke(Vector2(f.rect.position.x + f.rect.size.x * 0.5, f.rect.position.y + 2), 1, Color(0.5, 0.55, 0.6, 0.35), 1.4, 4.0)


func _explosion_burst(c: Vector2) -> void:
	sparks(c, 70, 380.0, Color(1, 0.95, 0.7), Color(1, 0.25, 0.1), 0.9, 420.0)
	sparks(c, 30, 220.0, U.C2, Color(0.4, 0.1, 0.6), 0.7, 200.0)
	for i in 40:
		emit(c + Vector2(randf_range(-20, 20), randf_range(-14, 8)), Vector2(randf_range(-60, 60), randf_range(-120, -20)), Color(1, 0.6, 0.2), randf_range(1.2, 2.6),
			{"kind": "ember", "col2": Color(0.8, 0.1, 0.05), "grav": 60.0, "drag": 0.8, "size": 1.0, "glow": 0.7})
	smoke(c, 9, Color(0.18, 0.15, 0.2, 0.75), 2.8, 10.0)
	glyphs(c, 18, U.C2, 160.0, 1.3)


func _dissolve(p: Vector2, col: Color) -> void:
	# персонаж розсипається на пікселі, що злітають угору
	for y in range(0, 22, 2):
		for x in range(-5, 5, 2):
			var c := col if randf() < 0.35 else Color(0.12, 0.13, 0.2)
			emit(p + Vector2(x, -y), Vector2(randf_range(-20, 20) + x * 3.0, randf_range(-70, -10)), c, randf_range(0.5, 1.1),
				{"kind": "px", "col2": col.lightened(0.5), "drag": 1.5, "grav": -30.0, "size": 2.0, "glow": 0.3 if c == col else 0.0})
	sparks(p + Vector2(0, -11), 16, 120.0, Color.WHITE, col, 0.5, 0.0)


func _shatter_beam(pts: Array) -> void:
	# промінь розпадається на червоні осколки
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 8.0)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / maxf(1, n))
			var dirv := (b - a).normalized()
			emit(p, Vector2(randf_range(-40, 40), randf_range(-60, 10)), Color(1, 0.25, 0.35), randf_range(0.6, 1.2),
				{"kind": "spark", "col2": Color(0.5, 0.0, 0.1), "grav": 260.0, "drag": 0.6, "size": 1.4, "glow": 0.6})
			if randf() < 0.3:
				emit(p, dirv.orthogonal() * randf_range(-30, 30), Color.WHITE, 0.2, {"kind": "spark", "glow": 1.0})


# ------------------------------------------------------------------ малювання
func _glow(ci: CanvasItem, pos: Vector2, r: float, col: Color, a: float) -> void:
	if a <= 0.003 or r <= 0.5:
		return
	ci.draw_texture_rect(U.radial(64), Rect2(pos - Vector2(r, r), Vector2(r * 2, r * 2)), false, Color(col, a))


## Адитивний шар.
func draw_add(ci: CanvasItem) -> void:
	var t := now()
	for f in fx:
		match f.type:
			"explosion":
				_draw_explosion(ci, f)
			"charge":
				_draw_charge(ci, f, t)
			"beam_in":
				var k: float = 1.0 - f.t / f.dur
				var top := Vector2(f.p.x, f.p.y - 160)
				ci.draw_polygon(PackedVector2Array([top + Vector2(-3, 0), top + Vector2(3, 0), f.p + Vector2(7, 0), f.p + Vector2(-7, 0)]),
					PackedColorArray([Color(f.col, 0.0), Color(f.col, 0.0), Color(f.col, 0.7 * k), Color(f.col, 0.7 * k)]))
				ci.draw_rect(Rect2(f.p.x - 1, f.p.y - 160, 2, 160), Color(1, 1, 1, 0.5 * k))
				for i in 2:
					var rr: float = 6.0 + (f.t * 30.0 + i * 8.0)
					ci.draw_arc(f.p + Vector2(0, -1), rr, 0, TAU, 24, Color(f.col, k * 0.8), 1.0)
				_glow(ci, f.p + Vector2(0, -11), 24, f.col, 0.6 * k)
			"door_open":
				var r: Rect2 = f.rect
				var k: float = f.t / f.dur
				var sy := r.position.y + r.size.y * ease_io(k * 1.6)
				if k < 0.62:
					ci.draw_rect(Rect2(r.position.x - 3, sy, r.size.x + 6, 1), Color(U.GOOD, 0.9))
					_glow(ci, Vector2(r.get_center().x, sy), 10, U.GOOD, 0.5)
				var ca: float = 1.0 - k
				var cc := Vector2(r.position.x - 3, r.end.y - 22)
				for i in 6:
					var a := t * 3.0 + i * TAU / 6
					ci.draw_line(cc + Vector2(cos(a), sin(a)) * (6 + k * 10), cc + Vector2(cos(a + 0.6), sin(a + 0.6)) * (6 + k * 10), Color(U.GOOD, ca), 1.0)
			"jump_ring":
				var k: float = f.t / f.dur
				ci.draw_arc(f.p, 3 + k * 12, PI * 0.05, PI * 0.95, 12, Color(f.col, 1.0 - k), 1.5)
				ci.draw_arc(f.p, 2 + k * 7, PI * 0.1, PI * 0.9, 10, Color(1, 1, 1, (1.0 - k) * 0.7), 1.0)
	for q in parts:
		var a: float = clampf(q.life / q.max * 1.4, 0.0, 1.0)
		var c: Color = q.col2.lerp(q.col, clampf(q.life / q.max, 0.0, 1.0))
		match q.kind:
			"spark":
				var tail: Vector2 = q.p - (q.p - q.pp) * 3.0
				ci.draw_line(tail, q.p, Color(c, a), q.size)
				if q.glow > 0:
					_glow(ci, q.p, 3.0 + q.size * 2.0, c, a * q.glow * 0.5)
			"ember":
				var fl := 0.6 + 0.4 * sin(t * 20.0 + q.wob)
				ci.draw_rect(Rect2(q.p.round(), Vector2.ONE), Color(c, a * fl))
				_glow(ci, q.p, 4.0, c, a * 0.35 * fl)
			"px":
				ci.draw_rect(Rect2(q.p.round(), Vector2(q.size, q.size)), Color(c, a))
				if q.glow > 0:
					_glow(ci, q.p, 3.0, c, a * q.glow)


## Звичайний шар (дим, біти, регістр зсуву).
func draw_normal(ci: CanvasItem) -> void:
	for q in parts:
		var a: float = clampf(q.life / q.max, 0.0, 1.0)
		if q.kind == "smoke":
			# м'який клуб диму: радіальний градієнт без жорсткого краю,
			# тож сусідні клуби плавно зливаються в одну хмару, а не накладаються колами
			var c: Color = q.col
			var r: float = q.size * 1.8
			var fade: float = a * a * minf(1.0, (q.max - q.life) / 0.2)
			ci.draw_texture_rect(U.radial(64), Rect2(q.p - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), false, Color(c, c.a * fade * 0.32))
		elif q.kind == "glyph":
			U.text(ci, q.p, q.txt, q.size, Color(q.col, a), 0, U.pixel())
	for f in fx:
		if f.type == "shift":
			_draw_register(ci, f)


# ------------------------------------------------------------------ окремі ефекти
func _draw_explosion(ci: CanvasItem, f: Dictionary) -> void:
	var t: float = f.t
	var c: Vector2 = f.p
	# вогняна куля: шари від білого ядра до червоного краю
	_glow(ci, c, 12 + 50 * ease_io(t / 0.25), Color(1, 1, 0.9), clampf(1.0 - t / 0.3, 0, 1))
	_glow(ci, c, 30 + 80 * ease_io(t / 0.5), Color(1, 0.6, 0.2), clampf(1.0 - t / 0.7, 0, 1) * 0.9)
	_glow(ci, c, 50 + 110 * ease_io(t / 0.9), Color(1, 0.2, 0.15), clampf(1.0 - t / 1.1, 0, 1) * 0.6)
	_glow(ci, c, 40 + 60 * ease_io(t / 0.6), U.C2, clampf(1.0 - t / 0.8, 0, 1) * 0.4)
	# ударні хвилі
	for i in 2:
		var tt := t - i * 0.08
		if tt <= 0:
			continue
		var k := ease_io(tt / 0.55)
		var r := 8 + k * (190 - i * 60)
		var aa := clampf(1.0 - tt / 0.55, 0, 1)
		ci.draw_arc(c, r, 0, TAU, 48, Color(Color(1, 0.9, 0.7) if i == 0 else U.C2, aa), maxf(1.0, (1.0 - k) * 5.0))
	# пиловий вал по землі
	var gk := ease_io(t / 0.7)
	var ga := clampf(1.0 - t / 0.9, 0, 1)
	ci.draw_rect(Rect2(c.x - gk * 150, 226, gk * 300, 4), Color(1, 0.7, 0.4, ga * 0.4))
	# короткі промені-спалахи
	if t < 0.25:
		for i in 10:
			var a: float = i * TAU / 10 + f.p.x
			ci.draw_line(c, c + Vector2(cos(a), sin(a)) * (40 + t * 300), Color(1, 0.95, 0.8, (0.25 - t) * 3.0), 1.5)


func _draw_charge(ci: CanvasItem, f: Dictionary, t: float) -> void:
	var k: float = f.t / f.dur
	var c: Vector2 = f.p
	_glow(ci, c, 10 + k * 26, Color(1, 0.2 + 0.3 * (1.0 - k), 0.2), 0.4 + k * 0.6)
	# електричні дуги навколо генератора
	var g := U.rng(int(t * 16.0))
	for i in 3 + int(k * 5):
		var a := g.randf() * TAU
		var r := g.randf_range(10, 18 + k * 18)
		var end := c + Vector2(cos(a), sin(a)) * r
		var pts := PackedVector2Array([c])
		for s in 4:
			pts.append(c.lerp(end, (s + 1) / 5.0) + Vector2(g.randf_range(-3, 3), g.randf_range(-3, 3)))
		pts.append(end)
		ci.draw_polyline(pts, Color(1, 0.6, 1.0, 0.35), 3.0)
		ci.draw_polyline(pts, Color(1, 1, 1, 0.9), 1.0)
	ci.draw_arc(c, 26 - k * 18, 0, TAU, 24, Color(1, 0.3, 0.3, k), 1.0)


## 8-бітний регістр над генератором: біти фізично зсуваються на N позицій.
func _draw_register(ci: CanvasItem, f: Dictionary) -> void:
	var t: float = f.t
	var old: int = f.old
	var n: int = f.n
	var left: bool = f.op == "<<"
	if f.op == "NOT":
		n = 0
	var mx: int = f.max
	var cw := 7.0
	var x0: float = f.p.x - cw * 4
	var y: float = f.p.y
	var appear := ease_io(t / 0.18)
	var vanish := 1.0 - ease_io((t - 1.55) / 0.35)
	var a := appear * vanish
	if a <= 0:
		return
	var max_bit := 0
	while (1 << (max_bit + 1)) <= mx:
		max_bit += 1
	# рамка регістра
	var frame := Rect2(x0 - 3, y - 2, cw * 8 + 6, 12 * appear)
	ci.draw_rect(frame, Color(0.03, 0.02, 0.06, 0.85 * a))
	ci.draw_rect(frame, Color(U.C2, 0.8 * a), false, 0.6)
	for i in 8:
		var cx := x0 + (7 - i) * cw
		var over := i > max_bit
		ci.draw_rect(Rect2(cx + 0.5, y, cw - 1, 8), Color(1, 0.2, 0.25, 0.18 * a) if over else Color(1, 1, 1, 0.06 * a))
	var k := ease_io((t - 0.2) / 0.6)
	var shift := n * k * (1 if left else -1)
	var src := old
	if f.op == "NOT" and t > 0.5:   # інверсія: біти «перевертаються»
		src = int(f.new)
	for i in 8:
		var bit := (src >> i) & 1
		if bit == 0:
			continue
		var pos := i + shift
		var cx := x0 + (7 - pos) * cw
		var fell := pos > 7.5 or pos < -0.5
		var yy := y
		var col := Color(1, 1, 1)
		if fell:
			var ft := maxf(0.0, t - 0.5)
			yy += ft * ft * 90.0
			col = Color(1, 0.25, 0.3)
		elif pos > max_bit + 0.5:
			col = Color(1, 0.35, 0.35) if fmod(t * 8.0, 1.0) > 0.4 else Color(1, 1, 1)
		U.text(ci, Vector2(cx + cw * 0.5, yy + 4), "1", 5.0, Color(col, a), 0, U.pixel())
		# шлейф руху
		if k > 0.02 and k < 0.98:
			for s in 3:
				var tp := pos - (1 if left else -1) * (s + 1) * 0.25 * n * 0.3
				U.text(ci, Vector2(x0 + (7 - tp) * cw + cw * 0.5, yy + 4), "1", 5.0, Color(U.C2, a * (0.35 - s * 0.1)), 0, U.pixel())
	# нулі, що «в'їжджають» на звільнені місця
	var newv: int = f.new
	if t > 0.75:
		var za := ease_io((t - 0.75) / 0.25) * a
		for i in 8:
			if (newv >> i) & 1 == 0:
				U.text(ci, Vector2(x0 + (7 - i) * cw + cw * 0.5, y + 4), "0", 5.0, Color(1, 1, 1, 0.35 * za), 0, U.pixel())
		var lbl := L.t("reg.result", [newv]) if newv <= mx and newv >= 1 else (L.t("reg.overflow") if newv > mx else L.t("reg.underflow"))
		var lc := U.GOOD if newv <= mx and newv >= 1 else U.BAD
		U.text(ci, Vector2(f.p.x, y + 15), lbl, 5.0, Color(lc, za), 0)
	U.text(ci, Vector2(f.p.x, y - 6), L.t("op.not") if f.op == "NOT" else "%s %d" % [f.op, n], 4.0, Color(U.C2, a))


## Енергетичний промінь: м'яке світіння, ядро, дві спіралі, пакети даних, біти, іскри.
## grow 0..1 — анімація «пострілу», surge >= 0 — позиція імпульсу енергії (px від джерела).
func energy_beam(ci: CanvasItem, pts_in: PackedVector2Array, col: Color, grow := 1.0, intensity := 1.0, surge := -1.0, helix := true) -> void:
	if pts_in.size() < 2:
		return
	var t := now()
	# обрізаємо ламану за grow
	var total := 0.0
	var lens := []
	for i in pts_in.size() - 1:
		var l := pts_in[i].distance_to(pts_in[i + 1])
		lens.append(l)
		total += l
	var want := total * clampf(grow, 0.0, 1.0)
	var pts := PackedVector2Array([pts_in[0]])
	var acc := 0.0
	for i in lens.size():
		if acc + lens[i] >= want:
			pts.append(pts_in[i].lerp(pts_in[i + 1], (want - acc) / maxf(lens[i], 0.001)))
			break
		pts.append(pts_in[i + 1])
		acc += lens[i]
	var pulse := 0.85 + sin(t * 14.0) * 0.15
	var ii := intensity * pulse
	ci.draw_polyline(pts, Color(col, 0.07 * ii), 9.0)
	ci.draw_polyline(pts, Color(col, 0.16 * ii), 5.0)
	ci.draw_polyline(pts, Color(col, 0.45 * ii), 2.5)
	ci.draw_polyline(pts, Color(col.lerp(Color.WHITE, 0.7), 0.95 * intensity), 1.0)
	# спіралі та іскри вздовж відрізків
	var s0 := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var l := a.distance_to(b)
		if l < 1:
			continue
		var dir := (b - a) / l
		var nrm := dir.orthogonal()
		if helix:
			var h1 := PackedVector2Array()
			var h2 := PackedVector2Array()
			var steps := int(l / 3.0) + 1
			for s in steps + 1:
				var d := l * s / float(steps)
				var ph := (s0 + d) * 0.22 - t * 9.0
				var amp := 2.6 * minf(1.0, minf(d, l - d) / 8.0 + 0.3)
				h1.append(a + dir * d + nrm * sin(ph) * amp)
				h2.append(a + dir * d - nrm * sin(ph) * amp)
			ci.draw_polyline(h1, Color(col, 0.55 * intensity), 1.0)
			ci.draw_polyline(h2, Color(col.lerp(U.C2, 0.35), 0.4 * intensity), 1.0)
		var g := U.rng(int(t * 20.0) + i * 97)
		for k in int(l / 24.0):
			var d := g.randf() * l
			ci.draw_rect(Rect2(a + dir * d + nrm * g.randf_range(-5, 5), Vector2.ONE), Color(1, 1, 1, 0.8 * intensity))
		s0 += l
	# пакети даних зі шлейфом
	var drawn := s0
	if drawn > 4:
		for k in 5:
			var d := fmod(t * 110.0 + k * drawn / 5.0, drawn)
			for tr in 4:
				var p := _along(pts, d - tr * 3.0)
				ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, (1.0 - tr * 0.25) * intensity))
			_glow(ci, _along(pts, d), 5, col, 0.5 * intensity)
	# імпульс енергії від генератора після зсуву
	if surge >= 0 and surge <= drawn + 10:
		var sp := _along(pts, surge)
		_glow(ci, sp, 18, Color.WHITE, 0.8)
		_glow(ci, sp, 30, col, 0.6)
		for tr in 10:
			var p := _along(pts, surge - tr * 4.0)
			ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, 1.0 - tr * 0.1))
	# вістря під час «пострілу»
	if grow < 1.0:
		var tip := pts[pts.size() - 1]
		_glow(ci, tip, 14, Color.WHITE, 0.9)
		_glow(ci, tip, 24, col, 0.6)


static func _along(pts: PackedVector2Array, d: float) -> Vector2:
	if d <= 0:
		return pts[0]
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if d <= l:
			return pts[i].lerp(pts[i + 1], d / maxf(l, 0.001))
		d -= l
	return pts[pts.size() - 1]


## Вузол зв'язку: обертовий шестикутник + пульсуюче коло.
func node_ring(ci: CanvasItem, p: Vector2, col: Color, intensity := 1.0) -> void:
	var t := now()
	for ring in 2:
		var r := 7.0 + ring * 3.0
		var rot := t * (1.5 if ring == 0 else -1.0)
		var hex := PackedVector2Array()
		for i in 7:
			var a := rot + i * TAU / 6.0
			hex.append(p + Vector2(cos(a), sin(a)) * r)
		ci.draw_polyline(hex, Color(col, (0.8 if ring == 0 else 0.35) * intensity), 1.0)
	var pr := fmod(t * 1.4, 1.0)
	ci.draw_arc(p, 4 + pr * 12, 0, TAU, 20, Color(col, (1.0 - pr) * 0.6 * intensity), 1.0)
	_glow(ci, p, 12, col, 0.55 * intensity)


## Наведення незавершеного ланцюга: «мурашки» + приціл біля гравця.
func targeting(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var t := now()
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var l := a.distance_to(b)
		var dir := (b - a) / maxf(l, 0.001)
		var d := fmod(t * 30.0, 6.0)
		while d < l:
			ci.draw_line(a + dir * d, a + dir * minf(d + 3.0, l), Color(col, 0.85), 1.0)
			d += 6.0
	var e := pts[pts.size() - 1]
	var rot := t * 3.0
	for k in 4:
		var a := rot + k * TAU / 4
		ci.draw_arc(e, 7, a, a + 0.8, 6, Color(col, 0.9), 1.0)
	_glow(ci, e, 8, col, 0.4)


## Лазерний бар'єр: живий промінь зі смугами, іскрами та свіченням.
func laser(ci: CanvasItem, r: Rect2) -> void:
	var t := now()
	var cx := r.get_center().x
	var flick := 0.85 + randf() * 0.15
	ci.draw_texture_rect(U.radial(64), Rect2(cx - 22, r.position.y - 10, 44, r.size.y + 20), false, Color(1, 0.15, 0.3, 0.45 * flick))
	ci.draw_rect(Rect2(r.position.x - 1, r.position.y, r.size.x + 2, r.size.y), Color(1, 0.2, 0.35, 0.35 * flick))
	# ядро з нерівною шириною
	var y := r.position.y
	while y < r.end.y:
		var w := 2.0 + sin(y * 0.7 + t * 30.0) * 0.8
		ci.draw_rect(Rect2(cx - w * 0.5, y, w, 2), Color(1, 0.75, 0.85, flick))
		y += 2
	ci.draw_rect(Rect2(cx - 0.5, r.position.y, 1, r.size.y), Color(1, 1, 1, flick))
	# смуги, що біжать униз
	for k in 3:
		var by := r.position.y + fmod(t * 90.0 + k * r.size.y / 3.0, r.size.y)
		ci.draw_rect(Rect2(r.position.x - 2, by, r.size.x + 4, 2), Color(1, 0.9, 0.95, 0.7))
	# точка удару об підлогу
	_glow(ci, Vector2(cx, r.end.y), 14, Color(1, 0.3, 0.4), 0.7 * flick)
	ci.draw_rect(Rect2(cx - 8, r.end.y - 1, 16, 1), Color(1, 0.6, 0.7, 0.8))
	if randf() < 0.35:
		sparks(Vector2(cx, r.end.y - 1), 1, 70.0, Color(1, 0.9, 0.9), Color(1, 0.2, 0.3), 0.35, 300.0, PI * 0.8, -PI * 0.5)
	if randf() < 0.15:
		sparks(Vector2(cx, r.position.y), 1, 40.0, Color.WHITE, Color(1, 0.2, 0.3), 0.3, 200.0)
