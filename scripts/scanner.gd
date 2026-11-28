extends Node2D
class_name Scanner
## Сканер охорони (Розділ 2, «реальний час»): вертикальний промінь ходить туди-сюди.
## Помітив гравця, що не сховався (присів за укриттям) — тривога: боти і зростання тривоги.
## P2 може «НЕ»-нути сканер з його пульта: вимкнено на HACK_TIME секунд.
## Цикл: SWEEP (тьмяний промінь їде, нікого не бачить) → WARN (зупинився, жовте кільце — тікай!)
## → SCAN (червоний, бачить усіх у кільці, хто не сховався). Від сканування можна ухилитись.

const HACK_TIME := 7.0
var id := "SCN"
var x0 := 0.0
var x1 := 100.0
var speed := 80.0
var bx := 0.0
var dir := 1
var off_t := 0.0
var console_pos := Vector2.ZERO
var alarm_t := 0.0
const DRONE_Y := 128.0     # висота польоту дрона: ~6 м над вулицею, нижче за HUD
enum { SWEEP, WARN, SCAN }
const SWEEP_T := 2.4
const WARN_T := 0.8
const SCAN_T := 0.5
const SCAN_R := 12.0          # півширина кільця сканування
var phase := SWEEP
var phase_t := 2.0


func scanning() -> bool:
	return active() and phase == SCAN


func setup(p_id: String, p_x0: float, p_x1: float, p_console: Vector2, p_speed := 80.0) -> void:
	id = p_id
	x0 = p_x0
	x1 = p_x1
	bx = p_x0
	console_pos = p_console
	speed = p_speed
	name = p_id


func kind() -> String:
	return "scanner"


func active() -> bool:
	return off_t <= 0


func anchor() -> Vector2:
	return console_pos + Vector2(0, -14)


func rect() -> Rect2:
	return Rect2(console_pos + Vector2(-6, -22), Vector2(12, 22))


func state_text() -> String:
	return L.t("state.scan_on") if active() else L.t("state.scan_off", [off_t])


func logic_not() -> void:
	off_t = 0.0 if off_t > 0 else HACK_TIME
	phase = SWEEP
	phase_t = 2.0


func update(delta: float, speed_mult := 1.0) -> void:
	alarm_t = maxf(0.0, alarm_t - delta)
	if off_t > 0:
		off_t -= delta
		return
	phase_t -= delta * (speed_mult if phase == SWEEP else 1.0)
	if phase_t <= 0:
		match phase:
			SWEEP:
				phase = WARN
				phase_t = WARN_T
			WARN:
				phase = SCAN
				phase_t = SCAN_T
			_:
				phase = SWEEP
				phase_t = SWEEP_T   # сталий ритм: гравці можуть вивчити й розрахувати перебіжки
	if phase != SWEEP:
		return
	bx += dir * speed * speed_mult * delta
	if bx > x1:
		bx = x1
		dir = -1
	elif bx < x0:
		bx = x0
		dir = 1


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cp := console_pos
	draw_rect(Rect2(cp + Vector2(-6, -22), Vector2(12, 22)), Color("1c1830"))
	draw_rect(Rect2(cp + Vector2(-4, -19), Vector2(8, 6)), Color(U.BAD, 0.7) if active() else Color(U.GOOD, 0.7))
	# дрон-сканер Церкви висить над вулицею (замість рейки під стелею)
	var d := drone_pos()
	var t := Time.get_ticks_msec() / 1000.0
	var hull := Color("1d1b26")
	var lit := Color("4a4560")
	draw_rect(Rect2(d + Vector2(-10, -4), Vector2(20, 7)), hull)                # корпус
	draw_rect(Rect2(d + Vector2(-10, -4), Vector2(20, 1)), lit)                 # кромка згори
	draw_rect(Rect2(d + Vector2(-8, -2), Vector2(2, 3)), Color("c9a24a"))       # золота церковна смуга
	draw_rect(Rect2(d + Vector2(-5, 3), Vector2(10, 3)), hull)                  # черево з лінзою
	draw_rect(Rect2(d + Vector2(-16, -7), Vector2(6, 1)), lit)                  # штанги гвинтів
	draw_rect(Rect2(d + Vector2(10, -7), Vector2(6, 1)), lit)
	draw_rect(Rect2(d + Vector2(-14, -7), Vector2(1, 4)), lit)
	draw_rect(Rect2(d + Vector2(13, -7), Vector2(1, 4)), lit)
	var blade := 4.0 + 3.0 * absf(sin(t * 40.0))                                # гвинти крутяться
	draw_rect(Rect2(d + Vector2(-13.5 - blade, -8), Vector2(blade * 2, 1)), Color(0.6, 0.6, 0.7, 0.5))
	draw_rect(Rect2(d + Vector2(13.5 - blade, -8), Vector2(blade * 2, 1)), Color(0.6, 0.6, 0.7, 0.5))
	draw_rect(Rect2(d + Vector2(-2, 5), Vector2(4, 2)), U.BAD if active() else Color(0.3, 0.3, 0.4))   # лінза
	if int(t * 3.0) % 2 == 0:
		draw_rect(Rect2(d + Vector2(7, -2), Vector2(2, 1)), Color("ff3a3a"))     # навігаційний вогник

## Де висить дрон: над променем, з легким погойдуванням (промінь іде від його лінзи).
func drone_pos() -> Vector2:
	var t := Time.get_ticks_msec() / 1000.0
	return Vector2(bx + sin(t * 1.3 + x0) * 1.5, DRONE_Y + sin(t * 2.1) * 2.0)


## Позиція в циклі 0..1 (рух → попередження → сканування) — для таймлайну над дроном.
func cycle_pos() -> float:
	var total := SWEEP_T + WARN_T + SCAN_T
	match phase:
		SWEEP:
			return clampf((SWEEP_T - phase_t) / total, 0.0, 1.0)
		WARN:
			return clampf((SWEEP_T + WARN_T - phase_t) / total, 0.0, 1.0)
		_:
			return clampf((total - phase_t) / total, 0.0, 1.0)
