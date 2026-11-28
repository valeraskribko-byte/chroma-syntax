extends Node
class_name Director
## «Режисер наслідків»: кожна помилка гравців підвищує ТРИВОГУ системи й може викликати подію.
## Події бувають лише візуальні (злива, туман, збій неону, гліч) та небезпечні
## (гроза з блискавками, кислотний дощ, патруль ботів, підвищення рівня загрози).
## Працює лише на хості / в локальній грі; клієнт отримує стан через знімок і тільки малює.

const EVENTS := {
	#  назва     тривалість  небезпечна
	"rain":   {"dur": 30.0, "danger": false, "col": Color("6ad6ff")},
	"fog":    {"dur": 25.0, "danger": false, "col": Color("9aa4c4")},
	"neon":   {"dur": 20.0, "danger": false, "col": Color("ff9a3d")},
	"glitch": {"dur": 4.0,  "danger": false, "col": Color("ff3df0")},
	"storm":  {"dur": 30.0, "danger": true,  "col": Color("c9d6ff")},
	"acid":   {"dur": 18.0, "danger": true,  "col": Color("9dff3d")},
	"bots":   {"dur": 45.0, "danger": true,  "col": Color("ff4a3d")},
	"threat": {"dur": 0.0,  "danger": true,  "col": Color("ff4a3d")},
}
## Скільки тривоги додає кожен тип помилки (до множника складності).
const MISTAKE_ALERT := {"wrong_shift": 12.0, "segfault": 10.0, "overflow": 22.0, "underflow": 18.0, "death": 5.0, "wrong_link": 6.0, "detected": 15.0, "crush": 6.0, "short": 12.0}
const DIFF_MULT := [0.6, 1.0, 1.5]

var game: Node
var alert := 0.0
var max_alert := 0.0
var threat := 0
var active := {}          # подія -> залишок часу
var strikes := []         # {x, t, hit}  t>0 — попередження, t<=0 — удар
var bots := []            # {p, v, dir, alive, scan}
var wrecks := []          # {p, dir, t} — анімація руйнування бота
var acid_exposure := {1: 0.0, 2: 0.0}
var since_mistake := 99.0
var _storm_timer := 2.0
var _ambient_timer := 90.0
var _bolts := []          # візуальні блискавки {x, t, seg}
var _scorch := []         # випалені сліди {x, t}


func is_on(ev: String) -> bool:
	return active.has(ev)


func dif() -> int:
	return clampi(Settings.difficulty, 0, 2)


## Множник часу перезавантаження генераторів (рівень загрози).
func reboot_mult() -> float:
	return 1.0 + threat * 0.35


# ------------------------------------------------------------------ вхідні сигнали від гри
func mistake(kind: String) -> void:
	since_mistake = 0.0
	var add: float = MISTAKE_ALERT.get(kind, 5.0) * DIFF_MULT[dif()]
	alert = clampf(alert + add, 0.0, 100.0)
	max_alert = maxf(max_alert, alert)
	if kind == "wrong_shift":
		game.msg(L.t("ev.wrong_shift", [int(add)]), U.WARN, 2.0)
	if not Settings.consequences:
		return
	var chance := 0.35 + alert / 180.0 + dif() * 0.08
	if kind == "death":
		chance *= 0.4
	if randf() < chance:
		trigger(_pick_event())


func success() -> void:
	alert = maxf(0.0, alert - 8.0)


func _pick_event() -> String:
	var table: Dictionary
	if alert < 30:
		table = {"rain": 40, "fog": 25, "neon": 20, "glitch": 10, "storm": 5}
	elif alert < 60:
		table = {"rain": 18, "fog": 12, "neon": 8, "glitch": 5, "storm": 25, "bots": 22, "acid": 6, "threat": 4}
	else:
		table = {"rain": 6, "glitch": 8, "storm": 28, "bots": 28, "acid": 12, "threat": 18}
	var total := 0
	for k in table:
		total += table[k]
	var r := randi() % total
	for k in table:
		r -= table[k]
		if r < 0:
			return k
	return "rain"


func trigger(ev: String) -> void:
	if ev == "threat":
		if threat >= 3:
			ev = "bots"
		else:
			threat += 1
			_announce("threat", L.t("ev.threat_sub", [threat]))
			Audio.play("alarm")
			return
	if ev == "bots" and is_on("bots"):
		return   # патруль уже йде — не нашаровуємо нових ботів (інакше нескінченний спавн)
	var d: Dictionary = EVENTS[ev]
	active[ev] = maxf(active.get(ev, 0.0), d.dur * (1.0 + threat * 0.15))
	match ev:
		"bots":
			_spawn_bots(2 + threat + (1 if dif() == 2 else 0))
			Audio.play("alarm")
		"storm":
			_storm_timer = 2.5
			active["rain"] = maxf(active.get("rain", 0.0), active[ev])
		"acid":
			active.erase("rain")
		"glitch":
			game.shake = maxf(game.shake, 0.3)
	_announce(ev, L.t("ev.%s_sub" % ev))


func _announce(ev: String, sub: String) -> void:
	var col: Color = EVENTS[ev].col
	game.event_banner(L.t("ev." + ev), sub, col)


# ------------------------------------------------------------------ оновлення
func update(delta: float) -> void:
	since_mistake += delta
	if since_mistake > 12.0:
		alert = maxf(0.0, alert - delta * 0.6)
	for ev in active.keys():
		active[ev] -= delta
		if active[ev] <= 0:
			active.erase(ev)
			if ev == "bots":
				for b in bots:
					if b.alive:
						game.burst(b.p + Vector2(0, -6), Color("ff4a3d"), 10, 50.0, 0.4, 0.0)
				bots.clear()
			if active.is_empty():
				game.msg(L.t("ev.clear"), U.DIM, 2.0)
	# випадкова погода навіть без помилок (лише візуальна, рідко)
	_ambient_timer -= delta
	if _ambient_timer <= 0:
		_ambient_timer = randf_range(70, 130)
		if Settings.consequences and randf() < 0.2 and active.is_empty():
			trigger(["rain", "fog"][randi() % 2])
	if is_on("storm"):
		_update_storm(delta)
	_update_strikes(delta)
	if is_on("acid"):
		_update_acid(delta)
	else:
		for k in acid_exposure:
			acid_exposure[k] = maxf(0.0, acid_exposure[k] - delta)
	_update_bots(delta)
	for w in wrecks:
		w.t += delta
	wrecks = wrecks.filter(func(w): return w.t < BOT_DEATH_T + 0.3)
	for b in _bolts:
		b.t -= delta
	_bolts = _bolts.filter(func(b): return b.t > 0)
	for sc in _scorch:
		sc.t -= delta
	_scorch = _scorch.filter(func(sc): return sc.t > 0)


func _open_x(x: float) -> bool:
	for gp in game.gaps:
		if x >= gp[0] - 6 and x < gp[0] + gp[1] + 40:
			return true
	return false


func _gap_x_near(x: float) -> float:
	var best := 0.0
	var bd := 1e9
	for gp in game.gaps:
		var cx: float = gp[0] + gp[1] * 0.5 + 18
		if absf(cx - x) < bd:
			bd = absf(cx - x)
			best = cx
	return best


func _update_storm(delta: float) -> void:
	_storm_timer -= delta
	if _storm_timer > 0:
		return
	_storm_timer = randf_range(2.2, 4.5) / (1.0 + threat * 0.2 + dif() * 0.15)
	var x: float
	var exposed: Array = game.players.filter(func(p): return not p.is_dead() and _open_x(p.global_position.x))
	if not exposed.is_empty() and randf() < 0.65:
		x = exposed[randi() % exposed.size()].global_position.x + randf_range(-8, 8)
	else:
		x = _gap_x_near(randf() * game.world_w) + randf_range(-14, 14)
	strikes.append({"x": x, "t": 1.15 - dif() * 0.15, "hit": false})
	Audio.play("zap", 0.6)


func _update_strikes(delta: float) -> void:
	for s in strikes:
		s.t -= delta
		if s.t <= 0 and not s.hit:
			s.hit = true
			_bolts.append({"x": s.x, "t": 0.35, "seed": randi()})
			game.flash_w = maxf(game.flash_w, 0.55)
			game.shake = maxf(game.shake, 0.5)
			Audio.play("thunder")
			game.burst(Vector2(s.x, 229), Color("c9d6ff"), 30, 160.0, 0.6, 300.0)
			_scorch.append({"x": s.x, "t": 4.0})
			if game.vfx:
				game.vfx.smoke(Vector2(s.x, 226), 5, Color(0.2, 0.2, 0.26, 0.7), 1.8, 6.0)
			for p in game.players:
				if not p.is_dead() and absf(p.global_position.x - s.x) < 14 and p.global_position.y > 150:
					p.kill(L.t("ev.lightning_hit"))
					Settings.vibrate(p.pid, 1.0, 1.0, 0.5)
			for b in bots:
				if b.alive and absf(b.p.x - s.x) < 18:
					_kill_bot(b)
	strikes = strikes.filter(func(s): return s.t > -0.4)


func _update_acid(delta: float) -> void:
	for p in game.players:
		if p.is_dead():
			continue
		if _open_x(p.global_position.x) and p.global_position.y > 150:
			acid_exposure[p.pid] += delta
			if randf() < 0.15:
				game.burst(p.center(), Color("9dff3d"), 3, 20.0, 0.4, 0.0)
			if acid_exposure[p.pid] > 1.4 - dif() * 0.25:
				acid_exposure[p.pid] = 0.0
				p.kill(L.t("ev.acid_hit"))
		else:
			acid_exposure[p.pid] = maxf(0.0, acid_exposure[p.pid] - delta * 0.5)


# ------------------------------------------------------------------ боти-охоронці
func _floor_ok(x: float) -> bool:
	# суцільна вулиця на рівні y=230 (без ями і без стосу контейнерів)
	return (x > 12 and x < 296) or (x > 652 and x < game.world_w - 12)


func _spawn_bots(n: int) -> void:
	for i in n:
		var base: Player = game.players[0]
		for attempt in 12:
			var x := base.global_position.x + (1 if randf() < 0.5 else -1) * randf_range(150, 260)
			if _floor_ok(x) and not _blocked(x):
				var power := randf_range(0.8, 1.35)   # «сила» бота: сильніші й міцніші, і б'ють більше
				var mhp := (60.0 + threat * 15.0 + dif() * 15.0) * power
				bots.append({"p": Vector2(x, 230), "dir": -1 if x > base.global_position.x else 1, "alive": true, "scan": randf() * TAU, "stun": 0.6,
					"hp": mhp, "max_hp": mhp, "power": power, "atk": 0.0, "flash": 0.0, "wind": 0.0, "wtype": 0})
				game.burst(Vector2(x, 222), Color("ff4a3d"), 14, 60.0, 0.5, 0.0)
				break


func _blocked(x: float) -> bool:
	var box := Rect2(x - 5, 214, 10, 15)
	for d in game.doors:
		if d.open < 0.9 and box.intersects(d.rect()):
			return true
	if game.debris_alive and box.intersects(game.debris.rect()):
		return true
	return false


## Бій як у Replaced: бот зупиняється й ЗАМАХУЄТЬСЯ (попередження над головою), потім б'є.
## Жовтий замах — можна контрнути ударом у вікно COUNTER_WIN або ухилитись ривком.
## Червоний (сильні боти) — лише ухилитись: удар у відповідь його не зупиняє.
const ATTACK_RANGE := 22.0
const STRIKE_RANGE := 20.0
const COUNTER_WIN := 0.4


func windup_time() -> float:
	return 1.0   # секунда між «!» і ударом (на будь-якій складності)


func _update_bots(delta: float) -> void:
	var speed := 30.0 + threat * 9.0 + dif() * 6.0
	for b in bots:
		if not b.alive:
			continue
		b.scan += delta * 2.0
		b.stun -= delta
		b.atk = maxf(0.0, b.get("atk", 0.0) - delta)
		b.flash = maxf(0.0, b.get("flash", 0.0) - delta)
		if b.stun > 0:
			b.wind = 0.0
			continue
		if b.get("wind", 0.0) > 0:   # замах: стоїть, потім б'є
			b.wind -= delta
			if b.wind <= 0:
				_bot_strike(b)
			continue
		var tgt: Player = null
		var best := 1e9
		for p in game.players:
			var d: float = absf(p.global_position.x - b.p.x)
			if not p.is_dead() and absf(p.global_position.y - 230) < 30 and d < 170 and d < best:
				best = d
				tgt = p
		if tgt:
			var sd := signf(tgt.global_position.x - b.p.x)
			if sd != 0:   # dir = 0 (герой точно над ботом) повертав промінь сенсора вертикально — «смуга»
				b.dir = sd
			if best < ATTACK_RANGE and b.atk <= 0:
				b.wind = windup_time()
				b.wtype = 1 if b.get("power", 1.0) > 1.12 and randf() < 0.6 else 0
				continue
		# ворог удвічі повільніший за героя (навіть за його крок): втекти можна завжди
		var v := minf(speed * (1.4 if tgt else 0.6), Player.WALK * BOT_SPEED_K)
		var nx: float = b.p.x + b.dir * v * delta
		if absf(nx - (tgt.global_position.x if tgt else 1e9)) < 10.0:
			continue   # не заходить у героя впритул
		if not _floor_ok(nx) or _blocked(nx):
			b.dir = -b.dir
		else:
			b.p.x = nx
	bots = bots.filter(func(b): return b.alive)


func _bot_strike(b: Dictionary) -> void:
	b.atk = 1.0
	for p in game.players:
		var dx: float = p.global_position.x - b.p.x
		if p.is_dead() or absf(p.global_position.y - 230) > 26 or absf(dx) > STRIKE_RANGE or (signf(dx) != b.dir and absf(dx) > 4):
			continue
		if p.dash_t > 0:   # ухилився ривком
			game.msg(L.t("combat.dodge"), U.C1, 0.8)
			continue
		# не ваншот: відсоток HP від складності, загрози й «сили» конкретного бота
		p.hurt(Player.MAX_HP * bot_damage_frac() * b.get("power", 1.0) * (1.25 if b.get("wtype", 0) == 1 else 1.0), b.p.x, L.t("ev.bot_hit"))
		if p.is_dead():
			_kill_bot(b)   # бот-камікадзе: не чатує на чекпоінті
			return


func _kill_bot(b: Dictionary) -> void:
	b.alive = false
	game.feedback(b.p + Vector2(0, -7), "large", Color("ff6a4a"))
	wrecks.append({"p": b.p, "dir": b.dir, "t": 0.0})
	game.burst(b.p + Vector2(0, -7), Color("ff4a3d"), 24, 120.0, 0.6, 250.0)
	game.burst(b.p + Vector2(0, -7), Color("ffd38a"), 10, 80.0, 0.4, 0.0)
	Audio.play("bot")


## Частка HP героя за один удар бота: легка 15%, звичайна 25%, хардкор 38% (+3% за рівень загрози).
func bot_damage_frac() -> float:
	return [0.15, 0.25, 0.38][dif()] + threat * 0.03


## Удар кулаком по ботах у зоні rect: шкода, оглушення, відкидання.
func punch_bots(rect: Rect2, dmg: float, from_x: float) -> int:
	var hit := 0
	for b in bots:
		if b.alive and rect.intersects(Rect2(b.p.x - 6, 212, 12, 18)):
			var w: float = b.get("wind", 0.0)
			if w > 0 and b.get("wtype", 0) == 1:
				continue   # червоний замах не перебити — лише ухилятись
			if w > 0 and w <= COUNTER_WIN:   # КОНТРУДАР: вчасний удар у жовте вікно
				b.wind = 0.0
				b.hp = b.get("hp", 60.0) - dmg * 2.2
				b.stun = 1.4
				b.atk = 1.4
				b.flash = 0.3
				var aw := signf(b.p.x - from_x)
				var cx: float = b.p.x + aw * 16.0
				if _floor_ok(cx) and not _blocked(cx):
					b.p.x = cx
				game.msg(L.t("combat.counter"), Color(1, 0.85, 0.4), 1.0)
				game.burst(b.p + Vector2(0, -8), Color(1, 0.9, 0.6), 18, 110.0, 0.4, 120.0)
				game.feedback(b.p + Vector2(0, -9), "large", Color(1, 0.9, 0.6))   # контрудар — найсильніший відгук
				hit += 1
				if b.hp <= 0:
					_kill_bot(b)
				continue
			b.wind = 0.0   # звичайний удар перебиває ранній замах
			b.hp = b.get("hp", 60.0) - dmg
			b.stun = 0.3
			b.flash = 0.15
			var away := signf(b.p.x - from_x)
			var nx: float = b.p.x + away * 7.0
			if _floor_ok(nx) and not _blocked(nx):
				b.p.x = nx
			game.burst(b.p + Vector2(0, -8), Color(1, 0.8, 0.5), 8, 60.0, 0.3, 100.0)
			game.feedback(b.p + Vector2(0, -9), "medium")
			hit += 1
			if b.hp <= 0:
				_kill_bot(b)
	return hit


## Вибух OVERFLOW знищує ботів поруч.
func explode(c: Vector2, r: float) -> void:
	for b in bots:
		if b.alive and b.p.distance_to(c) < r:
			_kill_bot(b)


# ------------------------------------------------------------------ мережа
func snapshot() -> Dictionary:
	var bl := []
	for b in bots:
		bl.append([b.p.x, b.dir, b.scan])
	var sl := []
	for s in strikes:
		sl.append([s.x, s.t])
	var bo := []
	for b in _bolts:
		bo.append([b.x, b.t, b.seed])
	return {"a": alert, "m": max_alert, "th": threat, "ac": active, "b": bl, "s": sl, "bo": bo, "ax": acid_exposure}


func apply(d: Dictionary) -> void:
	alert = d.a
	max_alert = d.m
	threat = d.th
	active = d.ac
	acid_exposure = d.ax
	bots = []
	for b in d.b:
		bots.append({"p": Vector2(b[0], 230), "dir": b[1], "scan": b[2], "alive": true, "stun": 0.0})
	strikes = []
	for s in d.s:
		strikes.append({"x": s[0], "t": s[1], "hit": s[1] <= 0})
	_bolts = []
	for b in d.bo:
		_bolts.append({"x": b[0], "t": b[1], "seed": b[2]})


# ------------------------------------------------------------------ малювання
## Адитивний шар (у світових координатах).
func draw_add(ci: CanvasItem, view: Rect2) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# вода / кислота, що ллється крізь отвори естакади
	var wet := is_on("rain") or is_on("storm") or is_on("acid")
	if wet:
		var col := Color("9dff3d") if is_on("acid") else Color(0.7, 0.82, 1.0)
		for gp in game.gaps:
			var x0: float = gp[0]
			var w: float = gp[1]
			var pts := PackedVector2Array()
			for i in int(w * 0.8):
				var x := x0 + fmod(i * 7.3, w) + fmod(t * 20.0 + i, 30)
				var y := fmod(i * 37.0 + t * 380.0, 210.0) + 20
				pts.append(Vector2(x, y))
				pts.append(Vector2(x - 2, y + 8))
			ci.draw_multiline(pts, Color(col, 0.22 if is_on("acid") else 0.12), -1.0)
			ci.draw_rect(Rect2(x0 + 26, 229, w + 30, 2), Color(col, 0.35))
	# попередження про удар блискавки
	for s in strikes:
		if not s.hit:
			var k := 1.0 - clampf(s.t, 0.0, 1.2) / 1.2
			var a := 0.4 + 0.6 * (1.0 if fmod(t * 10.0, 1.0) > 0.5 else 0.3)
			ci.draw_rect(Rect2(s.x - 14, 226, 28, 4), Color(0.8, 0.85, 1.0, a * 0.5))
			ci.draw_arc(Vector2(s.x, 228), 14 - k * 8, 0, TAU, 20, Color(0.8, 0.85, 1.0, a), 1.0)
			ci.draw_line(Vector2(s.x, 20), Vector2(s.x, 228), Color(0.8, 0.85, 1.0, 0.08 + k * 0.15), 1.0)
	# блискавки: головний розряд + відгалуження, світіння, відблиск на землі
	for b in _bolts:
		var rng := U.rng(b.seed)
		var a: float = clampf(b.t / 0.35, 0, 1)
		var flick := 1.0 if fmod(b.t * 40.0, 1.0) > 0.25 else 0.4
		var main_pts := _bolt_path(rng, Vector2(b.x + rng.randf_range(-40, 40), -10), Vector2(b.x, 229), 14.0)
		_draw_bolt(ci, main_pts, a * flick, 1.0)
		for k in 3:
			var from: Vector2 = main_pts[rng.randi_range(1, maxi(1, main_pts.size() - 3))]
			var to := from + Vector2(rng.randf_range(-50, 50), rng.randf_range(25, 70))
			_draw_bolt(ci, _bolt_path(rng, from, to, 8.0), a * flick * 0.7, 0.55)
		ci.draw_texture_rect(U.radial(64), Rect2(b.x - 70, 180, 140, 100), false, Color(0.7, 0.8, 1.0, a * 0.8))
		ci.draw_texture_rect(U.radial(64), Rect2(b.x - 160, -40, 320, 260), false, Color(0.5, 0.6, 1.0, a * 0.25))
	for sc in _scorch:
		var k: float = clampf(sc.t / 4.0, 0, 1)
		for i in 5:
			var ex: float = sc.x + sin(i * 2.3 + sc.t * 3.0) * 8
			ci.draw_rect(Rect2(ex, 228, 1, 1), Color(1, 0.5, 0.2, k * (0.5 + 0.5 * sin(sc.t * 9.0 + i))))
	# сканери ботів
	for b in bots:
		var dir: float = b.dir if b.dir != 0 else 1.0
		var sw := sin(b.scan) * 0.25
		var o: Vector2 = b.p + Vector2(dir * 3, -11)
		# м'який промінь-сканер (без різкого трикутника): розмита смуга від ока бота вперед
		ci.draw_set_transform(o, -PI / 2.0 * dir + sw * dir, Vector2.ONE)
		ci.draw_texture_rect(U.soft_beam(), Rect2(-14, 0, 28, 62), false, Color(1, 0.2, 0.25, 0.05))
		ci.draw_set_transform(Vector2.ZERO)
		ci.draw_texture_rect(U.radial(64), Rect2(o - Vector2(3, 3), Vector2(6, 6)), false, Color(1, 0.2, 0.25, 0.3))
	# туман (згущення по всьому кадру)
	if is_on("fog"):
		var fa := clampf(active.fog, 0.0, 3.0) / 3.0
		ci.draw_rect(view, Color(0.25, 0.28, 0.38, 0.0))
		for i in 6:
			var fx := view.position.x + fmod(i * 97.0 + t * 8.0, view.size.x + 200) - 100
			ci.draw_texture_rect(U.radial(64), Rect2(fx - 60, 120 + i * 18, 260, 90), false, Color(0.5, 0.55, 0.7, 0.16 * fa))


func _bolt_path(rng: RandomNumberGenerator, from: Vector2, to: Vector2, jag: float) -> PackedVector2Array:
	var pts := PackedVector2Array([from])
	var steps := maxi(3, int(from.distance_to(to) / 14.0))
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / steps)
		pts.append(p + Vector2(rng.randf_range(-jag, jag), rng.randf_range(-3, 3)))
	pts.append(to)
	return pts


func _draw_bolt(ci: CanvasItem, pts: PackedVector2Array, a: float, w: float) -> void:
	ci.draw_polyline(pts, Color(0.45, 0.55, 1.0, a * 0.25), 9.0 * w)
	ci.draw_polyline(pts, Color(0.6, 0.7, 1.0, a * 0.5), 4.0 * w)
	ci.draw_polyline(pts, Color(1, 1, 1, a), 1.5 * w)


## Звичайний шар: тіла ботів і туманна завіса.
func draw_normal(ci: CanvasItem, view: Rect2) -> void:
	if is_on("fog"):
		var fa := clampf(active.fog, 0.0, 3.0) / 3.0
		var c0 := Color(0.35, 0.38, 0.5, 0.0)
		var c1 := Color(0.35, 0.38, 0.5, 0.38 * fa)
		var r := view
		ci.draw_polygon(PackedVector2Array([r.position + Vector2(0, 60), Vector2(r.end.x, r.position.y + 60), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([c0, c0, c1, c1]))
	var t := Time.get_ticks_msec() / 1000.0
	for sc in _scorch:   # випалена пляма на асфальті
		var k: float = clampf(sc.t / 4.0, 0, 1)
		ci.draw_rect(Rect2(sc.x - 12, 229, 24, 2), Color(0.02, 0.02, 0.03, 0.8 * k))
		ci.draw_rect(Rect2(sc.x - 7, 228, 14, 1), Color(0.05, 0.04, 0.05, 0.7 * k))
	for b in bots:   # HP бота — лише коли вже поранений
		var mh: float = b.get("max_hp", 0.0)
		if mh > 0 and b.get("hp", mh) < mh:
			var k: float = clampf(b.hp / mh, 0.0, 1.0)
			ci.draw_rect(Rect2(b.p.x - 7, 204, 14, 2), Color(0, 0, 0, 0.7))
			ci.draw_rect(Rect2(b.p.x - 7, 204, 14 * k, 2), Color(1, 0.3, 0.3))
		if b.get("flash", 0.0) > 0:   # білий спалах від удару
			ci.draw_rect(Rect2(b.p.x - 6, 211, 12, 18), Color(1, 1, 1, 0.5))
	# кислота на гравці
	for p in game.players:
		var e: float = acid_exposure.get(p.pid, 0.0)
		if e > 0.05 and not p.is_dead():
			U.text(ci, p.global_position + Vector2(0, -36), "☣ %d%%" % int(e / (1.4 - dif() * 0.25) * 100), 4.5, Color("9dff3d"))



## Тіла ботів — у СВІТІ (під затемненням і світлом ліхтарів, як герої), а не в шарі HUD:
## інакше бот завжди яскравий і виглядає «наклеєним» поверх гри. Плюс тінь під ногами.
func draw_bodies(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for b in bots:
		ci.draw_rect(Rect2(b.p.x - 7, 229, 14, 1), Color(0, 0, 0, 0.45))
		ci.draw_rect(Rect2(b.p.x - 5, 230, 10, 1), Color(0, 0, 0, 0.3))
	if _bot_sprites_ok():
		_draw_bot_sprites(ci, t)
	for b in ([] if _bot_sprites_ok() else bots):
		var x: float = b.p.x
		var dir: float = b.dir
		var bob := absf(sin(t * 9.0 + x)) * 1.0
		ci.draw_rect(Rect2(x - 6, 216 - bob, 12, 9), Color("23202e"))
		ci.draw_rect(Rect2(x - 6, 216 - bob, 12, 1), Color("4a4560"))
		ci.draw_rect(Rect2(x - 4, 211 - bob, 8, 5), Color("1a1824"))
		ci.draw_rect(Rect2(x + (0 if dir > 0 else -4), 213 - bob, 4, 1), Color("ff2a3a"))
		var leg := sin(t * 12.0 + x) * 2
		ci.draw_rect(Rect2(x - 5 + leg, 225 - bob, 2, 5 + bob), Color("15131c"))
		ci.draw_rect(Rect2(x + 3 - leg, 225 - bob, 2, 5 + bob), Color("15131c"))
		ci.draw_rect(Rect2(x - 1, 208 - bob, 1, 3), Color("4a4560"))
		ci.draw_rect(Rect2(x - 1, 207 - bob, 1, 1), Color("ff2a3a") if int(t * 4) % 2 else Color("550000"))


# ------------------------------------------------------------------ спрайти ботів (ШІ-арт, tools/sprite_slice.py)
## art/sprites/bot/{walk,attack,death}.png — стрічки кадрів у 2× щільності світу.
## Немає файлів — лишається процедурний бот (коробка з червоним оком).
const BOT_ANIMS := {"walk": 7, "attack": 4, "death": 4}
const BOT_SPEED_K := 0.5      # максимальна швидкість бота = половина кроку героя
const BOT_K := 0.5
const BOT_STEP := 3.0         # світових px шляху на кадр ходьби
const BOT_DEATH_T := 0.5
var _bot_tex := {}


func _bot_sprites_ok() -> bool:
	if _bot_tex.is_empty():
		for a in BOT_ANIMS:
			var path := "res://art/sprites/bot/%s.png" % a
			if not ResourceLoader.exists(path):
				_bot_tex = {"_none": true}
				return false
			_bot_tex[a] = load(path)
	return not _bot_tex.has("_none")


func _bot_frame(ci: CanvasItem, a: String, i: int, p: Vector2, dir: float, tint := Color.WHITE) -> void:
	var tex: Texture2D = _bot_tex[a]
	var n: int = BOT_ANIMS[a]
	var fw := float(tex.get_width()) / n
	var fh := float(tex.get_height())
	ci.draw_set_transform(p, 0.0, Vector2(dir, 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-fw * BOT_K / 2.0, -fh * BOT_K + 0.5, fw * BOT_K, fh * BOT_K), Rect2(i * fw, 0, fw, fh), tint)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_bot_sprites(ci: CanvasItem, t: float) -> void:
	for b in bots:
		var near := false
		for p in game.players:
			if not p.is_dead() and absf(p.global_position.x - b.p.x) < 28 and absf(p.global_position.y - b.p.y) < 20:
				near = true
		if b.get("wind", 0.0) > 0:   # замах: кадри атаки синхронно з відліком
			_bot_frame(ci, "attack", mini(3, int((1.0 - b.wind / windup_time()) * 4.0)), b.p, b.dir)
		elif near:
			_bot_frame(ci, "attack", 0, b.p, b.dir)
		else:      # кадр ходьби прив'язаний до пройденого шляху (працює й на клієнті)
			_bot_frame(ci, "walk", int(absf(b.p.x) / BOT_STEP) % BOT_ANIMS.walk, b.p, b.dir)
	for w in wrecks:
		var i := mini(3, int(w.t / BOT_DEATH_T * 4.0))
		_bot_frame(ci, "death", i, w.p, w.dir)

## Попередження замаху над ботом — у шарі без затемнення (видно в темряві).
func draw_telegraphs(ci: CanvasItem) -> void:
	for b in bots:   # ПОПЕРЕДЖЕННЯ замаху: «!» над головою + кільце відліку; у вікні контрудару — біле
		var w: float = b.get("wind", 0.0)
		if w > 0:
			var red: bool = b.get("wtype", 0) == 1
			var col := Color(1, 0.25, 0.25) if red else Color(1, 0.8, 0.2)
			var hp_: Vector2 = b.p + Vector2(0, -27)
			var k: float = 1.0 - w / windup_time()
			var cw: bool = not red and w <= COUNTER_WIN
			if cw:
				col = Color(1, 1, 0.9)
			ci.draw_texture_rect(U.radial(64), Rect2(hp_ - Vector2(9, 9), Vector2(18, 18)), false, Color(col, 0.35 + 0.25 * k))
			U.text(ci, hp_ + Vector2(0, 0), "!", 8, col, 0, U.pixel())


## Візуальні параметри для фону, переднього плану і пост-обробки.
func rain_amount() -> float:
	return 2.2 if (is_on("storm") or is_on("rain") or is_on("acid")) else 1.0


func neon_mult(t: float, ph: float) -> float:
	if not is_on("neon"):
		return 1.0
	return 0.15 if fmod(t * 3.0 + ph, 2.0) > 0.6 or fmod(t * 29.0 + ph, 1.0) > 0.7 else 0.9
