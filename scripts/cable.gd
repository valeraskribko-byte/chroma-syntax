extends Node2D
class_name Cable
## Магістральний кабель благодаті. Рейн (P1) біля гнізда на будь-якому кінці
## тисне [дія] → SHIFT: стає живим струмом і мчить кабелем до іншого гнізда.

const SOCKET_R := 15.0        # відстань до гнізда, з якої можна пірнути
const SPEED := 300.0          # px/с у мережі

var id := ""
var pts := PackedVector2Array()
var length := 0.0
var busy := 0.0               # світіння, поки хтось усередині
## Знеструмлена лінія з обривом усередині: Рейн пірнає в неї (GridDive) і лагодить.
var broken := false
var fault_at := 0.55          # де обрив (частка довжини)
var dive_tier := 1            # складність пірнання: I / II / III (залежить від локації)
var on_fixed: Callable        # що вмикається після ремонту
var _seg: Array[float] = []   # накопичена довжина


func setup(p_id: String, p_pts: PackedVector2Array) -> void:
	id = p_id
	pts = p_pts
	_seg = [0.0]
	length = 0.0
	for i in range(1, pts.size()):
		length += pts[i - 1].distance_to(pts[i])
		_seg.append(length)
	z_index = -1


func kind() -> String:
	return "cable"


func anchor() -> Vector2:
	return pts[0]


## Точка на кабелі на відстані d від початку.
func point_at(d: float) -> Vector2:
	d = clampf(d, 0.0, length)
	for i in range(1, pts.size()):
		if d <= _seg[i]:
			var k := (d - _seg[i - 1]) / maxf(0.001, _seg[i] - _seg[i - 1])
			return pts[i - 1].lerp(pts[i], k)
	return pts[pts.size() - 1]


## Найближче гніздо до точки: 0 — початок, 1 — кінець, -1 — далеко.
func socket_near(pos: Vector2) -> int:
	if pos.distance_to(pts[0]) < SOCKET_R:
		return 0
	if pos.distance_to(pts[pts.size() - 1]) < SOCKET_R:
		return 1
	return -1


func socket_pos(end: int) -> Vector2:
	return pts[0] if end == 0 else pts[pts.size() - 1]


func _process(delta: float) -> void:
	busy = maxf(0.0, busy - delta * 1.5)
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var grace := Color("ffcf6b")
	var cyan := U.C1
	# сам кабель: темна оплітка + тонка жила
	draw_polyline(pts, Color("0c0a12"), 3.0)
	draw_polyline(pts, Color(grace.lerp(cyan, 0.4), 0.35 + busy * 0.6), 1.0)
	# хребці кріплень
	for i in range(1, pts.size() - 1):
		draw_rect(Rect2(pts[i] - Vector2(2, 2), Vector2(4, 4)), Color("2a2436"))
	if broken:
		_draw_broken(t, grace, cyan)
		return
	# імпульси благодаті біжать кабелем
	for k in 3:
		var d := fmod(t * 70.0 + k * length / 3.0, length)
		var p := point_at(d)
		draw_circle(p, 1.4 + busy, Color(grace, 0.75))
	# гнізда-реліквії на кінцях
	for e in 2:
		var s := socket_pos(e)
		var pulse := 0.5 + 0.5 * sin(t * 3.0 + e)
		draw_circle(s, 6.0, Color(0.05, 0.03, 0.08, 0.9))
		draw_arc(s, 6.0, 0, TAU, 18, Color(grace, 0.6 + pulse * 0.4), 1.0)
		draw_arc(s, 8.5 + pulse * 1.5, t * 2.0, t * 2.0 + 2.2, 10, Color(cyan, 0.5), 1.0)
		# лисячий знак Метіса
		draw_colored_polygon(PackedVector2Array([s + Vector2(-3, -1), s + Vector2(-2, -4), s + Vector2(0, -1),
			s + Vector2(2, -4), s + Vector2(3, -1), s + Vector2(0, 3)]), Color(grace, 0.55 + pulse * 0.45))


func fix() -> void:
	broken = false
	busy = 1.0
	if on_fixed.is_valid():
		on_fixed.call()


func _draw_broken(t: float, grace: Color, cyan: Color) -> void:
	var red := Color("ff4a3a")
	# мертва жила, іскрить у місці обриву
	var fp := point_at(length * fault_at)
	for i in 3:
		draw_circle(fp, 6.0 + i * 4.0 + sin(t * 9.0) * 1.5, Color(red, 0.12))
	if randf() < 0.5:
		for i in 3:
			var a := randf() * TAU
			draw_line(fp, fp + Vector2(cos(a), sin(a)) * randf_range(4, 9), Color("f4ff7a"), 1.0)
	for e in 2:
		var s := socket_pos(e)
		var pulse := 0.5 + 0.5 * sin(t * 4.0 + e)
		draw_circle(s, 6.0, Color(0.05, 0.03, 0.08, 0.9))
		draw_arc(s, 6.0, 0, TAU, 18, Color(red, 0.5 + pulse * 0.5), 1.0)
		draw_arc(s, 9.0 + pulse * 2.0, 0, TAU, 18, Color(red, 0.25), 1.0)
		draw_colored_polygon(PackedVector2Array([s + Vector2(-3, -1), s + Vector2(-2, -4), s + Vector2(0, -1),
			s + Vector2(2, -4), s + Vector2(3, -1), s + Vector2(0, 3)]), Color(grace, 0.3 + pulse * 0.4))
