class_name U
## Спільні хелпери: палітра, шрифти, піксельне малювання, текст без розмиття.

const C1 := Color("2ef2ff")      # P1 · Pointer Shifter (cyan)
const C2 := Color("ff3df0")      # P2 · Logic Shifter (magenta)
const GOOD := Color("7dffb0")
const WARN := Color("ffb03d")
const BAD := Color("ff4a3d")
const DIM := Color("8a86a8")
const INK := Color("e8f6ff")

## Масштаб від «логічних» пікселів (480×270) до реальних пікселів вікна.
static var zoom := 3.0
static var _mono: Font
static var _pixel: Font
static var _tex := {}


static func mono() -> Font:
	if _mono == null:
		_mono = _font("res://fonts/JetBrainsMono.ttf")
	return _mono


static func pixel() -> Font:
	if _pixel == null:
		_pixel = _font("res://fonts/PressStart2P-Regular.ttf")
	return _pixel


static func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f = load(path)
		if f is Font:
			return f
	var ff := FontFile.new()
	if ff.load_dynamic_font(path) == OK:
		return ff
	return ThemeDB.fallback_font


## Текст у світових координатах, який рендериться у повній роздільності (не розмивається при зумі камери).
## align: 0 — по центру, -1 — зліва, 1 — справа.
static func text(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, align := 0, font: Font = null) -> void:
	var f := font if font else mono()
	var fs := maxi(1, int(round(size * zoom)))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / zoom
	var x := pos.x
	if align == 0:
		x -= w * 0.5
	elif align == 1:
		x -= w
	ci.draw_set_transform(Vector2(x, pos.y + size * 0.36), 0.0, Vector2.ONE / zoom)
	ci.draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func r(ci: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	ci.draw_rect(Rect2(round(x), round(y), round(w), round(h)), col)


## М'яка вертикальна смуга світла: по ширині — розмиті краї (0 → 1 → 0), згори вниз — згасання.
## Для променів без прямих різких країв (домовленість: жодних «жорстких» конусів світла).
static func soft_beam() -> Texture2D:
	if _tex.has("beam"):
		return _tex["beam"]
	# альфа = (м'які краї по ширині, точно 0 на межах) × (згасання донизу) — без жодних прямих країв
	var w := 64
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var fy := pow(1.0 - float(y) / (h - 1), 0.7)
		for x in w:
			var u := absf(float(x) / (w - 1) * 2.0 - 1.0)
			var fx := pow(maxf(0.0, 1.0 - u), 1.8)
			img.set_pixel(x, y, Color(1, 1, 1, fx * (0.25 + 0.75 * fy)))
	var t := ImageTexture.create_from_image(img)
	_tex["beam"] = t
	return t


## Радіальна текстура для PointLight2D і неонових ореолів.
static func radial(size := 128) -> GradientTexture2D:
	if _tex.has(size):
		return _tex[size]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	_tex[size] = t
	return t


static func make_light(parent: Node, pos: Vector2, col: Color, scale := 1.0, energy := 1.0) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = radial(128)
	l.texture_scale = scale
	l.color = col
	l.energy = energy
	l.range_item_cull_mask = 3     # світить і на світ (шар 1), і на героїв (шар 2)
	l.height = 28.0                 # для псевдонормалей героїв (hero_rim): світло трохи «перед» площиною
	l.position = pos
	parent.add_child(l)
	return l


## Перетин відрізка з прямокутником (Liang–Barsky) — для перевірки, чи лазер ріже промінь.
static func seg_rect(a: Vector2, b: Vector2, rc: Rect2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - rc.position.x, rc.end.x - a.x, a.y - rc.position.y, rc.end.y - a.y]
	for i in 4:
		if is_zero_approx(p[i]):
			if q[i] < 0:
				return false
		else:
			var t: float = q[i] / p[i]
			if p[i] < 0:
				if t > t1:
					return false
				t0 = maxf(t0, t)
			else:
				if t < t0:
					return false
				t1 = minf(t1, t)
	return true


static func bin8(v: int) -> String:
	var s := ""
	for i in range(7, -1, -1):
		s += "1" if (v >> i) & 1 else "0"
		if i == 4:
			s += " "
	return s


## Детермінований генератор випадкових чисел для процедурного декору.
static func rng(s: int) -> RandomNumberGenerator:
	var g := RandomNumberGenerator.new()
	g.seed = s
	return g


## Перемалювати прямокутник світу пікселями 3D-шару (вода з відбиттями) — так частина героя під водою зникає.
## ci має бути на CanvasLayer без CanvasModulate. → false, якщо 3D немає.
static func draw_3d_pixels(g, ci: CanvasItem, r: Rect2) -> bool:
	if g.env_vps.is_empty():
		return false
	var xf: Transform2D = ci.get_global_transform_with_canvas()
	var a: Vector2 = xf * r.position
	var b: Vector2 = xf * r.end
	ci.draw_texture_rect_region(g.env_vps[0].get_texture(), r, Rect2(a, b - a))
	return true
