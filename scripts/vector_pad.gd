extends Node2D
class_name VectorPad
## Векторний майданчик (Розділ 2, інструмент P1 «ВЕКТОР»).
## P1 задає напрямок імпульсу (8 напрямків або вимкнено). Гравець чи квантове ядро, що стає на майданчик,
## отримує імпульс. Майданчик може бути змонтований на стелі — для інвертованої гравітації.

const DIRS := [Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1)]
const ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]

var id := "VEC"
var dir := -1             # -1 — вимкнено
var ceiling := false
var power := 460.0
var flash := 0.0
var cool := {}            # тіло -> залишок перезарядки


func setup(p_id: String, pos: Vector2, p_ceiling := false, p_power := 460.0) -> void:
	id = p_id
	position = pos      # центр робочої поверхні (на підлозі y=230 або на стелі y=20)
	ceiling = p_ceiling
	power = p_power
	name = p_id


func kind() -> String:
	return "vec"


func anchor() -> Vector2:
	return global_position + Vector2(0, 5 if ceiling else -5)


func rect() -> Rect2:
	return Rect2(global_position + Vector2(-11, 0 if ceiling else -4), Vector2(22, 4))


## Зона, де «ступні» тіла активують майданчик.
func trigger_rect() -> Rect2:
	return Rect2(global_position + Vector2(-11, 0 if ceiling else -7), Vector2(22, 7))


func impulse() -> Vector2:
	if dir < 0:
		return Vector2.ZERO
	var d: Vector2 = DIRS[dir]
	if d.x != 0 and d.y != 0:
		d = d.normalized()
	return Vector2(d.x * power * 0.85, d.y * power)


func label() -> String:
	return "×" if dir < 0 else ARROWS[dir]


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 3.0)
	for k in cool.keys():
		cool[k] -= delta
		if cool[k] <= 0:
			cool.erase(k)
	queue_redraw()


func _draw() -> void:
	# механічна катапульта, утоплена в підлогу (пікселі по 0.5 — щільність як у героїв)
	var sy := -1.0 if ceiling else 1.0          # на стелі все дзеркально по вертикалі
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, sy))
	var on := dir >= 0
	var plate := Color("232633")
	var bevel := Color("4a5068")
	var dark := Color("12131b")
	# корпус із фаскою
	draw_rect(Rect2(-13, -4.5, 26, 4.5), dark)
	draw_rect(Rect2(-12.5, -4.5, 25, 4), plate)
	draw_rect(Rect2(-12.5, -4.5, 25, 0.5), bevel)
	# жовто-чорні смуги по краях
	for k in 3:
		var c := Color("c9a020") if k % 2 == 0 else Color("1a1a1a")
		draw_rect(Rect2(-12.5 + k * 1.5, -4, 1.5, 3), c)
		draw_rect(Rect2(8 + k * 1.5, -4, 1.5, 3), c)
	# болти
	for bx in [-7.5, 7.0]:
		draw_rect(Rect2(bx, -3.5, 0.5, 0.5), Color("8a8fa8"))
		draw_rect(Rect2(bx, -1.5, 0.5, 0.5), Color("8a8fa8"))
	# ґратка котушки
	var t := Time.get_ticks_msec() / 1000.0
	for i in 5:
		var pulse := 0.5 + 0.5 * sin(t * 6.0 - i * 0.9)
		var c := Color(U.C1, 0.35 + 0.35 * pulse + 0.3 * flash) if on else Color(0.22, 0.24, 0.3)
		draw_rect(Rect2(-5.5 + i * 2.5, -3.5, 1.5, 2.5), c)
	draw_rect(Rect2(-6, -1, 12, 0.5), Color(U.C1, 0.5 + 0.5 * flash) if on else Color(0.18, 0.18, 0.24))
	# вогник стану: бірюзовий — готово, червоний — вимкнено (очікує напрямок)
	var led := Color(U.C1) if on else (Color(1, 0.25, 0.25) if int(t * 2.0) % 2 == 0 else Color(0.35, 0.1, 0.1))
	draw_rect(Rect2(-0.5, -4.5, 1, 0.5), led)
	draw_set_transform(Vector2.ZERO)
