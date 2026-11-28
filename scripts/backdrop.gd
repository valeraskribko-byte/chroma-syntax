extends Node2D
class_name Backdrop
## Задній план для одного в'юпорта: небо, хмарочоси, цегляні будинки з неоном, вулиця з натовпом,
## туман і дрони. Статичні шари малюються один раз і лише зсуваються (паралакс),
## динамічні (натовп, неон, дрони, туман) перемальовуються щокадру.

const VH := 270.0
const WORLD_W := 1900.0

var cam   # Camera2D або будь-що з get_screen_center_position()
var view_w := 480.0
var fog_mult := 1.0

var _sky: Node2D
var _far: Node2D
var _far_add: Node2D
var _fog1: Node2D
var _mid: Node2D
var _mid_dyn: Node2D
var _near: Node2D
var _near_dyn: Node2D
var _fog2: Node2D
var _add_mat: CanvasItemMaterial

static var data := {}


func _ready() -> void:
	if data.is_empty() or data.get("lang", "") != L.lang:
		_generate()
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sky = _layer(_draw_sky, false)
	_far = _layer(_draw_far, false)
	_far_add = _layer(_draw_far_add, true)
	_fog1 = _layer(_draw_fog.bind(0), false)
	_mid = _layer(_draw_mid, false)
	_mid_dyn = _layer(_draw_mid_dyn, true)
	_near = _layer(_draw_near, false)
	_near_dyn = _layer(_draw_near_dyn, false)
	_fog2 = _layer(_draw_fog.bind(1), false)
	# повітряна перспектива: що далі — то темніше й холодніше
	_far.modulate = Color(0.55, 0.6, 0.8)
	_mid.modulate = Color(0.62, 0.6, 0.72)
	_mid_dyn.modulate = Color(0.75, 0.75, 0.85)
	_near.modulate = Color(0.55, 0.55, 0.65)


func _layer(cb: Callable, additive: bool) -> Node2D:
	var n := Node2D.new()
	if additive:
		n.material = _add_mat
	add_child(n)
	n.draw.connect(cb.bind(n))
	return n


func _process(_d: float) -> void:
	if cam == null:
		return
	var cx: float = cam.get_screen_center_position().x - view_w / 2
	_far.position.x = -cx * 0.1
	_far_add.position.x = _far.position.x
	_mid.position.x = -cx * 0.35
	_mid_dyn.position.x = _mid.position.x
	_near.position.x = -cx * 0.62
	_near_dyn.position.x = _near.position.x
	for n in [_far_add, _fog1, _mid_dyn, _near_dyn, _fog2]:
		n.queue_redraw()


# ------------------------------------------------------------------ генерація
static func _generate() -> void:
	var g := U.rng(2077)
	var far := []
	var x := -60.0
	while x < WORLD_W * 0.1 + 700:
		var w := g.randf_range(18, 46)
		var t := {"x": x, "w": w, "top": g.randf_range(10, 120), "win": [], "ant": g.randf() < 0.5, "bill": ""}
		var cols := int(w / 4)
		for c in cols:
			if g.randf() < 0.35:
				var y0: float = t.top + g.randf_range(4, 30)
				var y1 := y0 + g.randf_range(20, 120)
				t.win.append([x + 2 + c * 4, y0, minf(y1, 230)])
		if g.randf() < 0.22:
			var bills := L.t("billboards").split("|")
			t.bill = bills[g.randi() % bills.size()]
		far.append(t)
		x += w + g.randf_range(-4, 10)
	var mid := []
	x = -80.0
	var signs := L.t("signs").split("|")
	var neon_cols := [U.C1, U.C2, Color("ff9a3d"), Color("7dffb0"), Color("ff4a6a")]
	while x < WORLD_W * 0.35 + 700:
		var w := g.randf_range(70, 140)
		var b := {"x": x, "w": w, "top": g.randf_range(40, 110),
			"col": [Color("2a1c22"), Color("1f1a26"), Color("262030"), Color("2b2026")][g.randi() % 4],
			"wins": [], "escape": g.randf() < 0.5, "sign": "", "scol": U.C1, "svert": false, "shop": g.randf() < 0.7,
			"shopcol": [Color("ffb36b"), Color("6ad6ff"), Color("ff7ad9")][g.randi() % 3], "ph": g.randf() * 10, "ac": []}
		var ry: float = b.top + 12
		while ry < 180:
			var cx := x + 8
			while cx < x + w - 10:
				var r := g.randf()
				b.wins.append([cx, ry, 2 if r < 0.28 else (1 if r < 0.5 else 0)])
				cx += 16
			ry += 24
		if g.randf() < 0.75:
			b.sign = signs[g.randi() % signs.size()]
			b.scol = neon_cols[g.randi() % neon_cols.size()]
			b.svert = g.randf() < 0.4
		for i in g.randi() % 4:
			b.ac.append([x + g.randf_range(6, w - 12), g.randf_range(b.top + 20, 170)])
		mid.append(b)
		x += w + g.randf_range(14, 40)
	var people := []
	for i in 46:
		people.append({"x": g.randf() * (WORLD_W * 0.62 + 700), "v": g.randf_range(5, 14) * (1 if g.randf() < 0.5 else -1),
			"h": g.randf_range(9, 12), "umb": g.randf() < 0.3, "acc": g.randf() < 0.25, "ph": g.randf() * 10,
			"accc": [U.C1, U.C2, Color("ffb36b")][g.randi() % 3]})
	var cars := []
	x = 40.0
	while x < WORLD_W * 0.62 + 700:
		cars.append({"x": x, "w": g.randf_range(26, 34), "col": [Color("1a1d2a"), Color("231a22"), Color("16202a")][g.randi() % 3], "lit": g.randf() < 0.6})
		x += g.randf_range(120, 320)
	var drones := []
	for i in 3:
		drones.append({"x": g.randf() * 900, "y": g.randf_range(50, 95), "v": g.randf_range(8, 16), "ph": g.randf() * 10})
	data = {"far": far, "mid": mid, "people": people, "cars": cars, "drones": drones, "lang": L.lang}


# ------------------------------------------------------------------ малювання
func _grad(ci: CanvasItem, r: Rect2, top: Color, bot: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))


func _draw_sky(ci: Node2D) -> void:
	_grad(ci, Rect2(0, 0, 480, 120), Color("06070f"), Color("1a1630"))
	_grad(ci, Rect2(0, 120, 480, 150), Color("1a1630"), Color("3a2030"))
	ci.draw_texture_rect(U.radial(128), Rect2(-160, 40, 420, 260), false, Color(1.0, 0.55, 0.25, 0.32))
	ci.draw_texture_rect(U.radial(128), Rect2(260, -40, 320, 240), false, Color(U.C2, 0.16))
	var g := U.rng(11)
	for i in 14:   # хмари / дим
		var w := g.randf_range(80, 200)
		ci.draw_rect(Rect2(g.randf_range(-40, 480), g.randf_range(10, 110), w, g.randf_range(3, 9)), Color(0.05, 0.05, 0.1, 0.45))


func _draw_far(ci: Node2D) -> void:
	for t in data.far:
		ci.draw_rect(Rect2(t.x, t.top, t.w, VH - t.top), Color("10121f"))
		ci.draw_rect(Rect2(t.x, t.top, 1, VH - t.top), Color("181b2e"))
		for wc in t.win:
			var y: float = wc[1]
			while y < wc[2]:
				ci.draw_rect(Rect2(wc[0], y, 1, 1), Color(0.3, 0.55, 0.7, 0.55))
				y += 3
		if t.ant:
			ci.draw_rect(Rect2(t.x + t.w / 2, t.top - 14, 1, 14), Color("181b2e"))


func _draw_far_add(ci: Node2D) -> void:
	var tt := Time.get_ticks_msec() / 1000.0
	for t in data.far:
		if t.ant and fmod(tt + t.x * 0.1, 2.0) < 0.9:
			ci.draw_rect(Rect2(t.x + t.w / 2, t.top - 15, 1, 1), Color(1, 0.2, 0.2))
			ci.draw_texture_rect(U.radial(64), Rect2(t.x + t.w / 2 - 4, t.top - 19, 8, 8), false, Color(1, 0.2, 0.2, 0.6))
		if t.bill != "":
			var c := U.C1 if int(t.x) % 2 else U.C2
			var by: float = t.top + 16
			ci.draw_rect(Rect2(t.x + 2, by, t.w - 4, 9), Color(c, 0.25))
			U.text(ci, Vector2(t.x + t.w / 2, by + 4.5), t.bill, 3.2, Color(c, 0.9))


func _draw_fog(ci: Node2D, idx: int) -> void:
	var tt := Time.get_ticks_msec() / 1000.0
	var y := 150.0 if idx == 0 else 175.0
	var c := Color(0.32, 0.38, 0.55, 0.0)
	var c2 := Color(0.32, 0.38, 0.55, (0.28 if idx == 0 else 0.22) * fog_mult)
	_grad(ci, Rect2(0, y - 40, view_w, 40), c, c2)
	_grad(ci, Rect2(0, y, view_w, 80), c2, Color(0.32, 0.38, 0.55, 0.05))
	for i in 5:
		var x := fposmod(i * 140.0 + tt * (6.0 + idx * 4) , view_w + 200) - 100
		ci.draw_texture_rect(U.radial(64), Rect2(x, y - 30, 180, 60), false, Color(0.5, 0.55, 0.7, 0.10))


func _draw_mid(ci: Node2D) -> void:
	for b in data.mid:
		var x: float = b.x
		var w: float = b.w
		var top: float = b.top
		var base: Color = b.col
		var mort := base.darkened(0.4)
		ci.draw_rect(Rect2(x, top, w, VH - top), base)
		var row := 0
		var y := top + 3
		while y < 232:
			ci.draw_rect(Rect2(x, y, w, 1), mort)
			var bx := x + (3 if row % 2 else 0)
			while bx < x + w:
				ci.draw_rect(Rect2(bx, y - 2, 1, 2), mort)
				bx += 6
			y += 3
			row += 1
		ci.draw_rect(Rect2(x - 2, top - 3, w + 4, 3), base.lightened(0.12))
		ci.draw_rect(Rect2(x - 2, top, w + 4, 1), base.darkened(0.5))
		ci.draw_rect(Rect2(x, top, 2, VH - top), base.lightened(0.08))
		for wn in b.wins:
			var wx: float = wn[0]
			var wy: float = wn[1]
			var lit: int = wn[2]
			var fill := Color("ffb36b") if lit == 2 else (Color("1d3846") if lit == 1 else Color("0c0b12"))
			ci.draw_rect(Rect2(wx - 1, wy - 1, 10, 15), base.darkened(0.55))
			ci.draw_rect(Rect2(wx, wy + 3, 8, 11), fill)
			ci.draw_circle(Vector2(wx + 4, wy + 4), 4, fill)
			ci.draw_rect(Rect2(wx + 3.5, wy, 1, 14), base.darkened(0.55))
			if lit == 2:
				ci.draw_rect(Rect2(wx, wy + 10, 8, 4), Color("c9733f"))
		if b.escape:   # пожежна драбина
			var ex := x + w * 0.55
			var fy := top + 30.0
			while fy < 190:
				ci.draw_rect(Rect2(ex - 14, fy, 30, 1), Color("08080d"))
				ci.draw_line(Vector2(ex - 12, fy), Vector2(ex + 12, fy + 24), Color("08080d"), 1.0)
				for k in 6:
					ci.draw_rect(Rect2(ex - 14 + k * 6, fy - 4, 1, 4), Color("08080d"))
				fy += 24
		for a in b.ac:
			ci.draw_rect(Rect2(a[0], a[1], 8, 6), Color("3a3640"))
			ci.draw_rect(Rect2(a[0] + 1, a[1] + 1, 6, 1), Color("4e4a56"))
		if b.shop:
			ci.draw_rect(Rect2(x + 6, 198, w - 12, 30), Color("0d0c12"))
			var sc: Color = b.shopcol
			ci.draw_rect(Rect2(x + 9, 205, w - 18, 22), Color(sc, 0.75))
			for k in range(int(x + 12), int(x + w - 12), 10):
				ci.draw_rect(Rect2(k, 205, 1, 22), Color(0, 0, 0, 0.5))
			var stripe := 0
			var ax := x + 4
			while ax < x + w - 4:   # маркіза
				ci.draw_rect(Rect2(ax, 194, 6, 5), Color("6a2a2a") if stripe % 2 else Color("2a2030"))
				ax += 6
				stripe += 1
		if b.sign != "":
			var s: String = b.sign
			if b.svert:
				ci.draw_rect(Rect2(x + w - 16, top + 18, 12, s.length() * 8 + 6), Color("0a0910"))
			else:
				ci.draw_rect(Rect2(x + w / 2 - s.length() * 3.2 - 6, top + 8, s.length() * 6.4 + 12, 13), Color("0a0910"))


func _draw_mid_dyn(ci: Node2D) -> void:
	var tt := Time.get_ticks_msec() / 1000.0
	for b in data.mid:
		var x: float = b.x
		var w: float = b.w
		var top: float = b.top
		for wn in b.wins:
			if wn[2] == 2:
				ci.draw_texture_rect(U.radial(64), Rect2(wn[0] - 6, wn[1] - 4, 20, 22), false, Color(1.0, 0.6, 0.3, 0.18))
		if b.shop:
			ci.draw_texture_rect(U.radial(64), Rect2(x - 10, 180, w + 20, 70), false, Color(b.shopcol, 0.25))
		if b.sign != "":
			var flick: float = 1.0 if fmod(tt * 1.3 + b.ph, 7.0) > 0.25 else (0.25 if fmod(tt * 31.0, 1.0) > 0.5 else 1.0)
			var c: Color = b.scol
			var s: String = b.sign
			if b.svert:
				for i in s.length():
					var p := Vector2(x + w - 10, top + 26 + i * 8)
					U.text(ci, p, s[i], 6, Color(c, 0.35 * flick), 0, U.pixel())
					U.text(ci, p, s[i], 5, Color(c.lightened(0.4), flick), 0, U.pixel())
				ci.draw_texture_rect(U.radial(64), Rect2(x + w - 30, top + 10, 40, s.length() * 8 + 30), false, Color(c, 0.3 * flick))
			else:
				var p := Vector2(x + w / 2, top + 14.5)
				ci.draw_texture_rect(U.radial(64), Rect2(p.x - s.length() * 5 - 14, p.y - 18, s.length() * 10 + 28, 36), false, Color(c, 0.35 * flick))
				U.text(ci, p, s, 6.6, Color(c, 0.35 * flick), 0, U.pixel())
				U.text(ci, p, s, 6, Color(c.lightened(0.45), flick), 0, U.pixel())
	for d in data.drones:   # дрони з прожекторами
		var dx: float = fposmod(d.x + tt * d.v, WORLD_W * 0.35 + 600)
		var dy: float = d.y + sin(tt * 0.8 + d.ph) * 4
		var sweep := sin(tt * 0.5 + d.ph) * 30
		ci.draw_polygon(PackedVector2Array([Vector2(dx - 1, dy + 2), Vector2(dx + 1, dy + 2), Vector2(dx + sweep + 26, 232), Vector2(dx + sweep - 26, 232)]),
			PackedColorArray([Color(1, 0.3, 0.4, 0.3), Color(1, 0.3, 0.4, 0.3), Color(1, 0.3, 0.4, 0.0), Color(1, 0.3, 0.4, 0.0)]))
		ci.draw_rect(Rect2(dx - 4, dy, 8, 2), Color(0.25, 0.25, 0.3))
		ci.draw_rect(Rect2(dx - 6, dy - 1, 3, 1), Color(0.5, 0.5, 0.6))
		ci.draw_rect(Rect2(dx + 3, dy - 1, 3, 1), Color(0.5, 0.5, 0.6))
		ci.draw_rect(Rect2(dx - 5, dy + 1, 1, 1), Color(1, 0.2, 0.2) if int(tt * 2) % 2 else Color(0.2, 1, 0.4))


func _draw_near(ci: Node2D) -> void:
	var w := WORLD_W * 0.62 + 700
	ci.draw_rect(Rect2(-20, 224, w + 40, 46), Color("101019"))
	ci.draw_rect(Rect2(-20, 224, w + 40, 1), Color("2a2a3a"))
	var x := 0.0
	var g := U.rng(5)
	while x < w:   # ліхтарі та стовпи вулиці позаду
		ci.draw_rect(Rect2(x, 150, 2, 75), Color("0b0b12"))
		ci.draw_rect(Rect2(x - 6, 150, 10, 2), Color("0b0b12"))
		ci.draw_rect(Rect2(x - 6, 152, 5, 1), Color("ffd9a0"))
		x += g.randf_range(140, 230)
	for c in data.cars:
		var cx: float = c.x
		var cw: float = c.w
		ci.draw_rect(Rect2(cx, 215, cw, 8), c.col)
		ci.draw_rect(Rect2(cx + 5, 209, cw - 12, 7), c.col)
		ci.draw_rect(Rect2(cx + 7, 210, cw - 16, 4), Color("2a3448"))
		ci.draw_rect(Rect2(cx + 3, 222, 5, 3), Color("050508"))
		ci.draw_rect(Rect2(cx + cw - 8, 222, 5, 3), Color("050508"))


func _draw_near_dyn(ci: Node2D) -> void:
	var tt := Time.get_ticks_msec() / 1000.0
	var w := WORLD_W * 0.62 + 700
	for p in data.people:
		var px: float = fposmod(p.x + tt * p.v, w)
		var h: float = p.h
		var step := sin(tt * 6.0 + p.ph)
		var body := Color("0a0b13")
		ci.draw_rect(Rect2(px - 1 + step * 0.8, 224 - 4, 1, 4), body)
		ci.draw_rect(Rect2(px + 1 - step * 0.8, 224 - 4, 1, 4), body)
		ci.draw_rect(Rect2(px - 2, 224 - h, 4, h - 3), body)
		ci.draw_rect(Rect2(px - 1, 224 - h - 3, 3, 3), body)
		if p.umb:
			ci.draw_rect(Rect2(px - 5, 224 - h - 6, 11, 2), Color("15151f"))
			ci.draw_rect(Rect2(px, 224 - h - 5, 1, 3), body)
		if p.acc:
			ci.draw_rect(Rect2(px + (1 if p.v > 0 else -2), 224 - h + 3, 1, 1), p.accc)
	for c in data.cars:
		if c.lit:
			var cx: float = c.x
			ci.draw_rect(Rect2(cx, 217, 2, 2), Color(1, 0.15, 0.2))
			ci.draw_rect(Rect2(cx + c.w - 2, 217, 2, 2), Color(1, 0.95, 0.8))
	var x := 0.0
	var g := U.rng(5)
	while x < w:
		ci.draw_texture_rect(U.radial(64), Rect2(x - 22, 146, 40, 40), false, Color(1, 0.8, 0.5, 0.35))
		x += g.randf_range(140, 230)
