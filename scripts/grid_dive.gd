extends Node2D
class_name GridDive
## «Пірнання в мережу» (SHIFT-Глибина). Рейн заходить у знеструмлену лінію:
##   1) ПОЛІТ — мчить усередині кабелю, оминаючи перешкоди (≈14 с);
##   2) РЕМОНТ «СПЛАЙС» — у місці обриву розставляє жили в правильному порядку (30 с).
## Овен (P2) допомагає ззовні: [дія] — зламати печатку Церкви в полоті, «заземлити» сплески в ремонті.
## Деталі механіки — GRID_DIVE.md.

const VW := 480.0
const VH := 270.0
const TOP := 62.0              # стінки кабелю зсередини
const BOT := 212.0
const FOX_X := 110.0
const FOX_R := 5.5
const GROUND_TIME := 6.0
const GROUND_CD := 10.0
const WIRE_COLS := [Color("ff5a3a"), Color("ffd24a"), Color("46eaf6"), Color("b46cff"), Color("7dff8a"), Color("ff8ad8"), Color("e8e8ff")]
## Рівні складності (кожна лінія має свій — залежить від локації).
const TIERS := {
	1: {"speed": 130.0, "length": 1700.0, "hp": 3, "gap": [52.0, 62.0], "move": 0.0, "enemies": 0,
		"kinds": ["clamp", "spark", "clamp", "seal", "clamp", "spark", "clamp"],
		"wires": 4, "time": 35.0, "surge": 0.0, "hot": 0},
	2: {"speed": 150.0, "length": 2100.0, "hp": 3, "gap": [42.0, 54.0], "move": 0.0, "enemies": 0,
		"kinds": ["clamp", "clamp", "spark", "clamp", "seal", "spark", "clamp", "spark", "seal", "clamp"],
		"wires": 5, "time": 30.0, "surge": 9.0, "hot": 0},
	3: {"speed": 165.0, "length": 2900.0, "hp": 4, "gap": [40.0, 48.0], "move": 20.0, "enemies": 8,
		"kinds": ["clamp", "spark", "clamp", "seal", "spark", "clamp", "spark", "clamp", "seal", "clamp", "spark", "clamp"],
		"wires": 7, "time": 32.0, "surge": 6.0, "hot": 2},
}
const FIRE_EVERY := 0.28       # автоматичний вогонь Рейна (рівень III)
const BOLT_SPEED := 420.0

signal finished(success: bool)

var game
var cable = null
var active := false
var phase := ""                # enter / fly / repair / done
var t := 0.0                   # час у фазі
var seed_v := 0
var tier := 1
var speed := 150.0
var length := 2100.0
var wires := 5
var repair_time := 30.0
var surge_every := 9.0
var max_hp := 3
var hot: Array = []            # «гарячі» жили (рівень III): брати лише під заземленням
var shock := 0.0
# --- вороги в мережі (рівень III): сфери Сторожі; Рейн стріляє сам
var enemies: Array = []        # {x, y, hp, ph, fire, alive, boom}
var bolts: Array = []          # постріли Рейна (екранні координати)
var shots: Array = []          # постріли сфер
var fire_t := 0.0
var kills := 0
# --- політ
var dist := 0.0
var fox_y := 137.0
var fox_v := 0.0
var hp := 3
var hurt := 0.0
var obstacles: Array = []      # {kind, x, gy, gap, open, amp, ph}
var trail: Array = []
# --- ремонт
var order: Array = []          # який дріт (індекс кольору/символу) стоїть у рядку i
var target: Array = []         # який потрібен у рядку i
var sel := 0
var held := -1                 # рядок, з якого підняли жилу
var time_left := 30.0
var surge_t := 9.0
var ground := 0.0              # заземлення від Овена активне
var ground_cd := 0.0
var shake := 0.0
var flash := 0.0
var result := ""               # fixed / short / ejected
var _local := true             # false на клієнті (стан приходить зі знімка)


func _ready() -> void:
	z_index = 60
	visible = false


# ================================================================ старт / кінець
func start(c, p_seed := 0, p_tier := 1) -> void:
	cable = c
	_set_tier(p_tier)
	active = true
	visible = true
	phase = "enter"
	t = 0.0
	seed_v = p_seed if p_seed != 0 else randi()
	dist = 0.0
	fox_y = (TOP + BOT) / 2
	fox_v = 0.0
	hp = max_hp
	hurt = 0.0
	kills = 0
	bolts.clear()
	shots.clear()
	result = ""
	trail.clear()
	_build_route()
	Audio.play("surge_in")


func _set_tier(p_tier: int) -> void:
	tier = clampi(p_tier, 1, 3)
	var c: Dictionary = TIERS[tier]
	speed = c.speed
	length = c.length
	wires = c.wires
	repair_time = c.time
	surge_every = c.surge
	max_hp = c.hp


func _build_route() -> void:
	var c: Dictionary = TIERS[tier]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	obstacles.clear()
	var kinds: Array = c.kinds
	var step: float = (length - 520.0) / kinds.size()
	var x := 420.0
	for k in kinds:
		var o := {"kind": k, "x": x, "gy": rng.randf_range(TOP + 34, BOT - 34), "gap": rng.randf_range(c.gap[0], c.gap[1]),
			"open": false, "amp": rng.randf_range(30, 55), "ph": rng.randf_range(0, TAU), "move": c.move}
		obstacles.append(o)
		x += step * rng.randf_range(0.85, 1.15)
	# сфери Сторожі — між перешкодами
	enemies.clear()
	for i in c.enemies:
		var ex: float = 560.0 + (length - 900.0) * (i + 0.5) / c.enemies
		enemies.append({"x": ex, "y": rng.randf_range(TOP + 24, BOT - 24), "hp": 2, "ph": rng.randf_range(0, TAU),
			"fire": rng.randf_range(0.6, 1.4), "alive": true, "boom": 0.0})


## Вертикаль затискача з урахуванням руху (рівень III — затискачі «дихають»).
func clamp_gy(o: Dictionary) -> float:
	return o.gy + sin(dist * 0.01 + o.ph) * o.move


func _start_repair() -> void:
	phase = "repair"
	t = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 7
	target = range(wires)
	_shuffle(target, rng)
	order = target.duplicate()
	# переплутуємо так, щоб правильними лишились максимум 1-2 жили
	while _correct_count() > 1:
		var a := rng.randi() % wires
		var b := rng.randi() % wires
		var tmp = order[a]
		order[a] = order[b]
		order[b] = tmp
	sel = 0
	held = -1
	time_left = repair_time
	surge_t = surge_every if surge_every > 0 else 1e9
	hot.clear()
	var hp_ids: Array = range(wires)
	_shuffle(hp_ids, rng)
	for i in TIERS[tier].hot:
		hot.append(hp_ids[i])
	shock = 0.0
	ground = 0.0
	ground_cd = 0.0
	Audio.play("zap", 0.6)


func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _correct_count() -> int:
	var n := 0
	for i in wires:
		if order[i] == target[i]:
			n += 1
	return n


func _finish(res: String) -> void:
	result = res
	phase = "done"
	t = 0.0
	match res:
		"fixed":
			Audio.play("win")
		"short":
			Audio.play("segfault")
		_:
			Audio.play("death")


# ================================================================ кадр
## Вхід із main: обидва гравці (P2 — через мережу на хості).
## up/down — утримання (політ), up_j/down_j — натискання (вибір жили).
func update(delta: float, up: bool, down: bool, up_j: bool, down_j: bool, p1_act: bool, lit_act: bool) -> void:
	t += delta
	flash = maxf(0.0, flash - delta * 3.0)
	shake = maxf(0.0, shake - delta * 2.0)
	match phase:
		"enter":
			if t > 0.9:
				phase = "fly"
				t = 0.0
		"fly":
			_fly(delta, up, down, p1_act or lit_act)
		"repair":
			_repair(delta, up_j, down_j, p1_act, lit_act)
		"done":
			if t > 1.6:
				active = false
				visible = false
				finished.emit(result == "fixed")
	queue_redraw()


func _fly(delta: float, up: bool, down: bool, open: bool) -> void:
	dist += speed * delta
	var want := (-1.0 if up else 0.0) + (1.0 if down else 0.0)
	fox_v = move_toward(fox_v, want * 150.0, 900.0 * delta)
	fox_y = clampf(fox_y + fox_v * delta, TOP + 8, BOT - 8)
	trail.push_front(Vector2(FOX_X, fox_y))
	if trail.size() > 18:
		trail.pop_back()
	hurt = maxf(0.0, hurt - delta)
	# [дія] будь-кого з гравців — ламає найближчу печатку попереду
	if open:
		for o in obstacles:
			var sx: float = o.x - dist
			if o.kind == "seal" and not o.open and sx > FOX_X and sx < FOX_X + 150:
				o.open = true
				flash = 0.6
				Audio.play("phase")
				break
	if hurt <= 0.0:
		for o in obstacles:
			if _hits(o):
				hp -= 1
				hurt = 1.1
				shake = 1.0
				flash = 0.5
				Audio.play("zap")
				fox_v = 0.0
				if hp <= 0:
					_finish("ejected")
					return
				break
	if not enemies.is_empty():
		_combat(delta)
		if phase != "fly":
			return
	if dist >= length:
		_start_repair()


## Рівень III: Рейн стріляє автоматично; сфери Сторожі пливуть назустріч і стріляють у відповідь.
func _combat(delta: float) -> void:
	fire_t -= delta
	if fire_t <= 0.0:
		fire_t = FIRE_EVERY
		bolts.append({"x": FOX_X + 8, "y": fox_y})
		Audio.play("tick", 1.6)
	for b in bolts:
		b.x += BOLT_SPEED * delta
	for e in enemies:
		if e.boom > 0:
			e.boom -= delta
		if not e.alive:
			continue
		var sx: float = e.x - dist
		if sx < -30:
			e.alive = false
			continue
		if sx > VW + 30:
			continue
		# пливе до висоти Рейна, але повільно
		e.y = move_toward(e.y, fox_y + sin(t * 2.0 + e.ph) * 20.0, 40.0 * delta)
		e.fire -= delta
		if e.fire <= 0.0 and sx > FOX_X + 60:
			e.fire = 1.5
			shots.append({"x": sx - 8, "y": e.y, "vy": (fox_y - e.y) * 0.4})
		for b in bolts:
			if b.x < VW + 20 and Vector2(b.x, b.y).distance_to(Vector2(sx, e.y)) < 10:
				b.x = 9999
				e.hp -= 1
				if e.hp <= 0:
					e.alive = false
					e.boom = 0.5
					kills += 1
					Audio.play("zap", 0.7)
				break
		if hurt <= 0.0 and Vector2(sx, e.y).distance_to(Vector2(FOX_X, fox_y)) < FOX_R + 9:
			_hurt()
			e.alive = false
			e.boom = 0.5
	bolts = bolts.filter(func(b): return b.x < VW + 20)
	for sh in shots:
		sh.x -= 190.0 * delta
		sh.y += sh.vy * delta
		if hurt <= 0.0 and Vector2(sh.x, sh.y).distance_to(Vector2(FOX_X, fox_y)) < FOX_R + 3:
			sh.x = -999
			_hurt()
	shots = shots.filter(func(sh): return sh.x > -20)


func _hurt() -> void:
	hp -= 1
	hurt = 1.1
	shake = 1.0
	flash = 0.5
	Audio.play("zap")
	fox_v = 0.0
	if hp <= 0:
		_finish("ejected")


func _hits(o: Dictionary) -> bool:
	var sx: float = o.x - dist
	if absf(sx - FOX_X) > 16:
		return false
	match o.kind:
		"clamp":
			return absf(sx - FOX_X) < 6 + FOX_R and absf(fox_y - clamp_gy(o)) > o.gap / 2 - FOX_R
		"spark":
			var sy: float = (TOP + BOT) / 2 + sin(dist * 0.012 + o.ph) * o.amp
			return Vector2(sx, sy).distance_to(Vector2(FOX_X, fox_y)) < FOX_R + 7
		"seal":
			return not o.open and absf(sx - FOX_X) < 5 + FOX_R
	return false


func _repair(delta: float, up: bool, down: bool, p1_act: bool, lit_act: bool) -> void:
	time_left -= delta
	ground = maxf(0.0, ground - delta)
	ground_cd = maxf(0.0, ground_cd - delta)
	shock = maxf(0.0, shock - delta)
	if up:
		sel = (sel + wires - 1) % wires
		Audio.play("tick")
	if down:
		sel = (sel + 1) % wires
		Audio.play("tick")
	# «гаряча» жила без заземлення б'є струмом: −3 с і секунда паралічу
	if p1_act and shock <= 0.0 and ground <= 0.0 and order[sel] in hot:
		shock = 1.0
		time_left -= 3.0
		shake = 1.0
		flash = 0.6
		held = -1
		Audio.play("zap", 0.8)
		p1_act = false
	if p1_act and shock > 0.0:
		p1_act = false
	if p1_act:
		if held < 0:
			held = sel
			Audio.play("key")
		else:
			var tmp = order[held]
			order[held] = order[sel]
			order[sel] = tmp
			var ok: bool = order[sel] == target[sel]
			Audio.play("link" if ok else "key")
			held = -1
	if lit_act and ground_cd <= 0.0:
		ground = GROUND_TIME
		ground_cd = GROUND_CD
		Audio.play("phase", 0.7)
	# сплеск: одна з правильних жил вискакує (якщо Овен не заземлив)
	surge_t -= delta
	if surge_t <= 0.0:
		surge_t = surge_every
		if ground <= 0.0 and _correct_count() < wires:
			var good := []
			for i in wires:
				if order[i] == target[i]:
					good.append(i)
			if not good.is_empty():
				var a: int = good[int(seed_v + int(t * 10)) % good.size()]
				var b := (a + 1 + int(t) % (wires - 1)) % wires
				var tmp = order[a]
				order[a] = order[b]
				order[b] = tmp
				held = -1
				shake = 1.0
				flash = 0.4
				Audio.play("zap", 1.3)
	if _correct_count() == wires:
		_finish("fixed")
	elif time_left <= 0.0:
		_finish("short")


## Для тестів: одразу до місця обриву.
func debug_skip_fly() -> void:
	if phase == "enter" or phase == "fly":
		dist = length
		phase = "fly"


# ================================================================ мережа (клієнт малює стан хоста)
# ================================================================ малювання
func _str(pos: Vector2, text: String, size: int, col: Color, font: Font = null) -> void:
	draw_string(font if font else U.mono(), pos + Vector2(0, size * 0.85), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _center(y: float, text: String, size: int, col: Color, font: Font = null) -> void:
	var f := font if font else U.mono()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_str(Vector2(VW / 2 - w / 2, y), text, size, col, f)


func _draw() -> void:
	if not active:
		return
	var tt := Time.get_ticks_msec() / 1000.0
	var off := Vector2(randf_range(-2, 2), randf_range(-2, 2)) * shake * 3.0
	draw_set_transform(off, 0.0, Vector2.ONE)
	draw_rect(Rect2(-10, -10, VW + 20, VH + 20), Color("05030b"))
	match phase:
		"enter":
			_draw_enter(tt)
		"fly":
			_draw_tunnel(tt)
			_draw_obstacles(tt)
			_draw_enemies(tt)
			_draw_fox(tt)
			_draw_fly_hud(tt)
		"repair":
			_draw_repair(tt)
		"done":
			_draw_done(tt)
	if flash > 0:
		draw_rect(Rect2(-10, -10, VW + 20, VH + 20), Color(1, 0.95, 0.8, flash * 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_enter(tt: float) -> void:
	# «зум» у гніздо: кільця, що розходяться
	var k := clampf(t / 0.9, 0, 1)
	for i in 8:
		var r := fmod(k * 400.0 + i * 50.0, 400.0)
		draw_arc(Vector2(VW / 2, VH / 2), r, 0, TAU, 48, Color(Color("ffcf6b") if i % 2 else U.C1, 0.6 * (1.0 - r / 400.0)), 2.0)
	_center(VH / 2 - 8, L.t("dive.enter"), 10, Color(U.C1, k), U.pixel())


func _draw_tunnel(tt: float) -> void:
	var gold := Color("ffcf6b")
	# внутрішність кабелю: мідні кільця-ребра, що пролітають повз
	for y in range(int(TOP), int(BOT), 6):
		var k := absf(y - (TOP + BOT) / 2) / ((BOT - TOP) / 2)
		draw_rect(Rect2(0, y, VW, 6), Color(0.06 + 0.06 * k, 0.04 + 0.02 * k, 0.1, 1))
	for i in 14:
		var x := fposmod(-dist * 1.0 + i * 40.0, VW + 40) - 20
		draw_rect(Rect2(x, TOP - 6, 3, BOT - TOP + 12), Color(0.55, 0.32, 0.14, 0.18))
	# струмені благодаті — паралакс
	for i in 26:
		var sp := 1.6 + (i % 4) * 0.6
		var x := fposmod(-dist * sp + i * 97.0, VW + 60) - 30
		var y := TOP + 10 + fmod(i * 37.0, BOT - TOP - 20)
		draw_line(Vector2(x, y), Vector2(x + 18 * sp, y), Color(gold if i % 3 else U.C1, 0.25), 1.0)
	# стінки ізоляції
	draw_rect(Rect2(0, TOP - 10, VW, 10), Color("1c1424"))
	draw_rect(Rect2(0, BOT, VW, 10), Color("1c1424"))
	draw_line(Vector2(0, TOP), Vector2(VW, TOP), Color(U.C1, 0.6), 1.0)
	draw_line(Vector2(0, BOT), Vector2(VW, BOT), Color(U.C1, 0.6), 1.0)
	# обрив попереду — червоне світло наприкінці
	var left := length - dist
	if left < VW:
		var fx := FOX_X + left
		for i in 5:
			draw_circle(Vector2(fx, (TOP + BOT) / 2), 30.0 + i * 14.0, Color(1, 0.25, 0.15, 0.1))
		draw_line(Vector2(fx, TOP), Vector2(fx, BOT), Color(1, 0.3, 0.2, 0.8), 2.0)


func _draw_obstacles(tt: float) -> void:
	for o in obstacles:
		var sx: float = o.x - dist
		if sx < -40 or sx > VW + 40:
			continue
		match o.kind:
			"clamp":
				var g0: float = clamp_gy(o) - o.gap / 2
				var g1: float = clamp_gy(o) + o.gap / 2
				draw_rect(Rect2(sx - 6, TOP, 12, g0 - TOP), Color("3a2a3e"))
				draw_rect(Rect2(sx - 6, g1, 12, BOT - g1), Color("3a2a3e"))
				draw_rect(Rect2(sx - 6, g0 - 3, 12, 3), Color(U.C2, 0.9))
				draw_rect(Rect2(sx - 6, g1, 12, 3), Color(U.C2, 0.9))
				for yy in [g0 - 20, g1 + 14]:
					draw_rect(Rect2(sx - 4, yy, 8, 2), Color(0.8, 0.8, 0.9, 0.3))
			"spark":
				var sy: float = (TOP + BOT) / 2 + sin(dist * 0.012 + o.ph) * o.amp
				for i in 6:
					var a := tt * 20.0 + i * TAU / 6.0
					draw_line(Vector2(sx, sy), Vector2(sx, sy) + Vector2(cos(a), sin(a)) * randf_range(6, 12), Color("f4ff7a"), 1.0)
				draw_circle(Vector2(sx, sy), 6.0, Color(1, 1, 0.7, 0.9))
				draw_circle(Vector2(sx, sy), 11.0, Color(1, 1, 0.5, 0.15))
			"seal":
				if o.open:
					continue
				var c := Vector2(sx, (TOP + BOT) / 2)
				draw_rect(Rect2(sx - 4, TOP, 8, BOT - TOP), Color(1, 0.9, 0.6, 0.25))
				draw_circle(c, 26.0, Color("2b1d12"))
				draw_arc(c, 26.0, 0, TAU, 40, Color("d8b46a"), 2.0)
				draw_arc(c, 20.0, tt, tt + PI * 1.5, 30, Color("d8b46a"), 1.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(10, 8), c + Vector2(-10, 8)]), Color("f3e2b8"))
				if sx > FOX_X and sx < FOX_X + 150:
					_center(BOT + 14, L.t("dive.seal_hint"), 6, Color(Color("f3e2b8"), 0.6 + 0.4 * sin(tt * 8)))


## Сфери Сторожі: біла броня, червоне «око»-сканер; постріли — червоні краплі.
func _draw_enemies(tt: float) -> void:
	for e in enemies:
		var sx: float = e.x - dist
		if sx < -30 or sx > VW + 30:
			continue
		var c := Vector2(sx, e.y)
		if e.boom > 0:
			var k: float = 1.0 - e.boom / 0.5
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * k * 6, c + Vector2(cos(a), sin(a)) * (6 + k * 14), Color(1, 0.7, 0.3, 1.0 - k), 1.5)
			draw_circle(c, 10.0 * (1.0 - k), Color(1, 0.9, 0.6, 0.6 * (1.0 - k)))
		if not e.alive:
			continue
		draw_circle(c, 13.0, Color(1, 0.2, 0.2, 0.12))
		draw_circle(c, 9.0, Color("e8e2d6"))
		draw_arc(c, 9.0, 0, TAU, 20, Color("2a1d12"), 1.5)
		draw_arc(c, 11.5, tt * 3.0, tt * 3.0 + 2.0, 12, Color("d8b46a"), 1.5)       # золоте кільце
		draw_circle(c + Vector2(-3, 0), 3.5, Color("1a0a0a"))
		draw_circle(c + Vector2(-3, 0), 2.0, Color(1, 0.2, 0.2, 0.7 + 0.3 * sin(tt * 10)))
		for i in e.hp:
			draw_rect(Rect2(c.x - 6 + i * 4, c.y - 15, 3, 2), Color(1, 0.4, 0.3))
	for b in bolts:
		draw_line(Vector2(b.x - 8, b.y), Vector2(b.x, b.y), Color("ffcf6b"), 2.0)
		draw_circle(Vector2(b.x, b.y), 1.8, Color(1, 1, 0.85))
	for sh in shots:
		draw_circle(Vector2(sh.x, sh.y), 3.0, Color(1, 0.25, 0.2))
		draw_circle(Vector2(sh.x, sh.y), 5.5, Color(1, 0.25, 0.2, 0.25))


func _draw_fox(tt: float) -> void:
	var gold := Color("ffcf6b")
	var n := trail.size()
	for i in range(n - 1):
		var a: Vector2 = trail[i] - Vector2(i * 4.0, 0)
		var b: Vector2 = trail[i + 1] - Vector2((i + 1) * 4.0, 0)
		var k := 1.0 - float(i) / n
		draw_line(a, b, Color(U.C1, k * 0.8), 1.0 + k * 4.0)
		draw_line(a + Vector2(0, sin(tt * 40 + i) * 2), b, Color(gold, k * 0.7), 1.0)
	var p := Vector2(FOX_X, fox_y)
	var blink := hurt > 0 and fmod(hurt, 0.2) < 0.1
	if blink:
		return
	draw_circle(p, 12.0, Color(U.C1, 0.15))
	draw_circle(p, 7.0, Color(gold, 0.4))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -1), p + Vector2(-5, -9), p + Vector2(-2, -4), p + Vector2(2, -4),
		p + Vector2(5, -9), p + Vector2(5, -1), p + Vector2(9, 2), p + Vector2(0, 5)]), Color(1, 0.97, 0.85))
	draw_circle(p + Vector2(3, -1), 1.2, U.C1)


func _draw_fly_hud(tt: float) -> void:
	_str(Vector2(10, 10), L.t("dive.title"), 7, U.C1, U.pixel())
	for i in max_hp:
		var c := Color("ff6a4a") if i < hp else Color(1, 1, 1, 0.15)
		draw_rect(Rect2(VW - 18 - i * 12, 10, 9, 9), c)
	_tier_badge(Vector2(VW - 18 - max_hp * 12 - 40, 9))
	# прогрес до обриву
	var w := 260.0
	var x0 := VW / 2 - w / 2
	draw_rect(Rect2(x0, 34, w, 3), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(x0, 34, w * clampf(dist / length, 0, 1), 3), U.C1)
	draw_rect(Rect2(x0 + w - 3, 31, 6, 9), Color(1, 0.3, 0.2))
	_center(42, L.t("dive.to_fault", [int(maxf(0, length - dist) / 10)]), 5, U.DIM)
	if not enemies.is_empty():
		_str(Vector2(10, 22), L.t("dive.kills", [kills, enemies.size()]), 5, Color("ff8a6a"))
	_center(BOT + 30, L.t("dive.fly_help", [Settings.key_label(1, "jump"), Settings.key_label(1, "down"), Settings.key_label(1, "act"), Settings.key_label(2, "act")]), 5, Color(1, 1, 1, 0.5))


func _draw_repair(tt: float) -> void:
	var gold := Color("ffcf6b")
	_str(Vector2(10, 10), L.t("dive.repair_title"), 7, Color("ff6a4a"), U.pixel())
	_tier_badge(Vector2(VW - 52, 9))
	# таймер
	var w := 300.0
	var x0 := VW / 2 - w / 2
	var k := clampf(time_left / repair_time, 0, 1)
	var tc := U.GOOD.lerp(U.WARN, 1.0 - k).lerp(U.BAD, clampf((0.35 - k) * 3.0, 0, 1))
	draw_rect(Rect2(x0, 30, w, 5), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(x0, 30, w * k, 5), tc)
	_center(38, "%.1f" % maxf(0, time_left), 8, tc)
	# панелі: ліворуч жили, праворуч клеми з символами
	var lx := 120.0
	var rx := 360.0
	var y0 := 70.0
	var dy := minf(30.0, 150.0 / wires)
	draw_rect(Rect2(lx - 30, y0 - 18, 40, dy * wires + 6), Color("1c1424"))
	draw_rect(Rect2(rx - 10, y0 - 18, 40, dy * wires + 6), Color("1c1424"))
	for i in wires:
		var y := y0 + i * dy
		var wid: int = order[i]
		var ok: bool = wid == target[i]
		var col: Color = WIRE_COLS[wid]
		# дріт від жили до клеми
		var a := Vector2(lx, y)
		var b := Vector2(rx, y)
		var pts := PackedVector2Array()
		for s in 13:
			var u := s / 12.0
			var sag := sin(u * PI) * (6.0 if ok else 14.0)
			var jitter := 0.0 if ok else sin(tt * 30.0 + i * 3 + u * 9) * 1.5
			pts.append(a.lerp(b, u) + Vector2(0, sag + jitter))
		draw_polyline(pts, Color(0.05, 0.03, 0.06), 6.0)
		draw_polyline(pts, Color(col, 0.95 if ok else 0.5), 3.0)
		if ok:   # струм біжить правильною жилою
			var f := fmod(tt * 1.5 + i * 0.2, 1.0)
			draw_circle(pts[int(f * 12)], 2.5, gold)
		else:
			if randf() < 0.3:
				var sp := pts[6] + Vector2(randf_range(-6, 6), randf_range(-6, 6))
				draw_line(pts[6], sp, Color("f4ff7a"), 1.0)
		# штекер жили з її символом
		_glyph(Vector2(lx - 12, y), wid, col, 1.0)
		if wid in hot:   # «гаряча» жила: блискавка поруч — брати лише під заземленням
			var hc := Color(1, 0.3, 0.2, 0.6 + 0.4 * sin(tt * 12.0 + i)) if ground <= 0 else Color(U.C2, 0.8)
			draw_colored_polygon(PackedVector2Array([Vector2(lx - 30, y - 7), Vector2(lx - 25, y - 7), Vector2(lx - 27, y - 1),
				Vector2(lx - 23, y - 1), Vector2(lx - 31, y + 8), Vector2(lx - 29, y + 1), Vector2(lx - 32, y + 1)]), hc)
		# клема з потрібним символом
		_glyph(Vector2(rx + 10, y), target[i], WIRE_COLS[target[i]], 0.9)
		draw_circle(Vector2(rx, y), 3.0, Color(gold if ok else Color(1, 0.3, 0.2)))
		# курсор / піднята жила
		if i == sel:
			draw_rect(Rect2(lx - 30, y - 13, 46, 26), Color(U.C1, 0.9), false, 1.5)
		if i == held:
			draw_rect(Rect2(lx - 32, y - 15, 50, 30), Color(gold, 0.6 + 0.4 * sin(tt * 10)), false, 2.0)
	# заземлення Овена
	var gy := y0 + dy * wires + 8
	if shock > 0:
		_center(gy - 16, L.t("dive.shock"), 7, Color(1, 0.35, 0.25), U.pixel())
	if ground > 0:
		_center(gy, L.t("dive.grounded", [ground]), 6, U.C2)
		draw_rect(Rect2(lx - 30, y0 - 18, rx - lx + 70, dy * wires + 6), Color(U.C2, 0.25 + 0.15 * sin(tt * 6)), false, 2.0)
	elif surge_every > 0:
		_center(gy, L.t("dive.surge_in", [surge_t]), 6, Color(1, 0.6, 0.3, 0.8))
	elif not hot.is_empty():
		_center(gy, L.t("dive.hot_hint"), 6, Color(1, 0.6, 0.3, 0.8))
	_center(gy + 12, L.t("dive.repair_help", [Settings.key_label(1, "jump"), Settings.key_label(1, "down"), Settings.key_label(1, "act"), Settings.key_label(2, "act")]), 5, Color(1, 1, 1, 0.5))
	if ground_cd > 0 and ground <= 0:
		_center(gy + 22, L.t("dive.ground_cd", [ground_cd]), 4, U.DIM)


## Літургійні символи на жилах: коло, трикутник, ромб, квадрат, зірка.
func _glyph(c: Vector2, id: int, col: Color, a: float) -> void:
	draw_circle(c, 9.0, Color(0.05, 0.03, 0.08, a))
	draw_arc(c, 9.0, 0, TAU, 20, Color(col, a), 1.5)
	var cc := Color(col, a)
	match id:
		0:
			draw_arc(c, 4.0, 0, TAU, 16, cc, 2.0)
		1:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 4), c + Vector2(-5, 4)]), cc)
		2:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)]), cc)
		3:
			draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), cc)
		4:
			for i in 4:
				var ang := i * PI / 4.0
				draw_line(c - Vector2(cos(ang), sin(ang)) * 5.0, c + Vector2(cos(ang), sin(ang)) * 5.0, cc, 1.5)
		5:   # шестикутник
			var hx := PackedVector2Array()
			for i in 7:
				var ang := i * TAU / 6.0
				hx.append(c + Vector2(cos(ang), sin(ang)) * 5.0)
			draw_polyline(hx, cc, 1.5)
		6:   # хрест
			draw_rect(Rect2(c - Vector2(1.2, 5), Vector2(2.4, 10)), cc)
			draw_rect(Rect2(c - Vector2(5, 1.2), Vector2(10, 2.4)), cc)


func _draw_done(tt: float) -> void:
	var ok := result == "fixed"
	var col := U.GOOD if ok else U.BAD
	for i in 6:
		var r := t * 220.0 + i * 30.0
		draw_arc(Vector2(VW / 2, VH / 2), r, 0, TAU, 48, Color(col, maxf(0.0, 0.5 - r / 600.0)), 2.0)
	_center(VH / 2 - 14, L.t("dive." + result), 11, col, U.pixel())
	_center(VH / 2 + 6, L.t("dive." + result + "_sub"), 6, U.INK)


## Значок рівня складності лінії: I / II / III.
func _tier_badge(pos: Vector2) -> void:
	var col: Color = [U.GOOD, U.WARN, U.BAD][tier - 1]
	var txt := L.t("dive.tier", ["I".repeat(tier)])
	var w := U.pixel().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x + 12
	draw_rect(Rect2(pos - Vector2(w - 34, 0), Vector2(w, 11)), Color(col, 0.2))
	draw_rect(Rect2(pos - Vector2(w - 34, 0), Vector2(w, 11)), col, false, 1.0)
	_str(pos - Vector2(w - 38, -2), txt, 5, col, U.pixel())
