extends RefCounted
## РІВЕНЬ 08 · ЯРУС 1 «КОСТНИЦЯ» — після цистерни. Два зали катакомб (модель OssuaryHall): стіни з кісток,
## ніші з мощами, каплиця, бічні ходи. Тут уже ходять Мисливці — ті, що забрали сестру: з ліхтарем і гаком.
## Стелс: Мисливець бачить героя попереду; «?» — підозра, «!» — погоня. Сховатися — у ніші, каплиці
## чи бічному ході (присісти або завмерти). Ззаду — тихе оглушення одним ударом; у відкритому бою він
## витримує три удари, а гак б'є боляче. Лаз під обвалом — підкатом/присідом; колодязь — перестрибнути.
## Слід сестри на стіні — сюжет.

const S := 16.0
const HALL := 640.0                         # довжина залу (40 м)
const W := HALL * 2.0
const FLOOR := 230.0
const CEIL := 151.0                         # склепіння над площиною гри
const NICHES := [4.0, 11.0, 26.0, 33.0]     # м, у межах залу (як у моделі)
const PASSAGES := [7.5, 23.9]
const CHAPEL := Vector2(17.5, 22.5)
const CRAWL := Vector2(29.0, 31.0)
const SHAFT := Vector2(36.2, 37.8)          # колодязь у підлозі — провалля
const TRACE_X := 25.0 * 16.0                # слід сестри (перший зал)
const VIEW := 110.0                         # як далеко бачить Мисливець перед собою
const H_WALK := 34.0
const H_RUN := 96.0                         # бігом (128) від погоні можна відірватися, кроком (74) — ні
const H_HOOK := 30.0

var hunters: Array = []                     # {x, y, dir, a, b, state, t, sus, hp, cd, lost, spr, lamp}
var trace_read := false
var _tex := {}
var _front: Node2D
var _built3d := false
var _hint := {}
var _t := 0.0
var _g
var rock_gap := Vector2.ZERO  # проміжок у породі над першим залом (м) — під сходи згори в рівні 9
var O := Vector2.ZERO        # зсув частини в складеному рівні (рівень 9: увесь ярус 1 — одна карта)


func info() -> Dictionary:
	var props := []
	var solids := [Rect2(-20, 0, 20, 270), Rect2(W, 0, 20, 270), Rect2(0, 0, W, CEIL)]
	var x := 0.0
	for h in 2:   # підлога з дірами колодязів
		var a: float = h * HALL + SHAFT.x * S
		var b: float = h * HALL + SHAFT.y * S
		props.append([Rect2(x, FLOOR, a - x, 40), "none"])
		x = b
		props.append([Rect2(h * HALL + CRAWL.x * S, FLOOR - 1.5 * S, (CRAWL.y - CRAWL.x) * S, 8), "none"])   # просіла плита над лазом
	props.append([Rect2(x, FLOOR, W - x, 40), "none"])
	for pr in props:
		solids.append(pr[0])
	return {
		"n": 8,
		"title": "l8.title",
		"street": false,
		"paint": false,
		"world_w": W,
		"solids": solids,
		"props": props,
		"ladders": [],
		"lamps": [],
		"neon": [],
		"gaps": [],
		"checkpoints": [Vector2(24, FLOOR), Vector2(HALL + 30, FLOOR)],
		"entry": Vector2(6, FLOOR),   # звідки заходиш із попередньої частини розділу
		"exit_rect": Rect2(W - 24, 0, 24, 270),
		"walk_exit": true,
		"districts": ["substation", "warehouse"],
		"scenes": [[0.0, "ossuary"]],
		"zones": [
			{"x": 0.0, "title": "l8.zone1", "sub": "l8.zone1_sub"},
			{"x": HALL, "title": "l8.zone2", "sub": "l8.zone2_sub"},
		],
		"kiosks": [],
		"covers": [],
		"unlock_vector": false,
		"unlock_not": false,
		"win_next": "l8.win_next",
	}


func story_lines(id: String) -> Array:
	match id:
		"l8.enter":
			return [["rein", "dlg.l8.r1"]]
		"l8.hunters":
			return [["rein", "dlg.l8.r2"]]
		"l8.trace":
			return [["rein", "dlg.l8.r3"], ["rein", "dlg.l8.r4"]]
	return []


func build(g) -> void:
	_g = g
	_front = Node2D.new()
	_front.z_index = 6
	g.world.add_child(_front)
	_front.draw.connect(_draw_front.bind(_front))
	for a in ["walk", "idle", "alert", "attack", "ko"]:
		_tex[a] = load("res://art/sprites/hunter/%s.png" % a)
	# патрулі: [звідки, куди] у світових px
	for pt in [[150.0, 330.0], [505.0, 570.0], [HALL + 90.0, HALL + 300.0], [HALL + 350.0, HALL + 455.0]]:   # маршрути не перетинають лаз під обвалом
		_spawn_hunter(pt[0], pt[1])


func _spawn_hunter(a: float, b: float) -> void:
	var spr := Sprite2D.new()
	spr.region_enabled = true
	spr.scale = Vector2(0.5, 0.5)
	spr.offset = Vector2(0, -30)        # ступні (y=62 кадру) — на підлозі
	spr.z_index = 4
	_g.world.add_child(spr)
	var lamp := U.make_light(_g.world, Vector2(a, FLOOR - 12), Color(0.75, 0.88, 1.0), 0.9, 0.9)
	hunters.append({"x": a, "y": FLOOR, "dir": 1.0, "a": a, "b": b, "state": "patrol", "t": 0.0, "sus": 0.0,
		"hp": 3, "cd": 0.0, "lost": 0.0, "spr": spr, "lamp": lamp})


func _build_3d(e) -> void:
	var ha := OssuaryHall.new()
	ha.rock_gap = rock_gap
	ha.open_front = true
	ha.for_game = true
	ha.right_wall = false
	e.add_child(ha)
	var hb := OssuaryHall.new()
	hb.open_front = true
	hb.for_game = true
	hb.left_wall = false
	hb.seed_i = 13
	hb.position = Vector3(HALL / S, 0, 0)
	e.add_child(hb)
	var fire := OmniLight3D.new()   # тепле світло від сходів, якими спустився
	fire.light_color = Color(1.0, 0.62, 0.32)
	fire.light_energy = 3.0
	fire.omni_range = 7.0
	fire.light_volumetric_fog_energy = 0.0
	fire.position = Vector3(1.0, 2.2, -1.6)
	e.add_child(fire)


# ------------------------------------------------------------------ укриття
## Герой схований: у ніші, каплиці чи бічному ході — і присів або завмер.
func hidden(p, gx := INF) -> bool:   # gx — x героя в координатах рівня (з малювання, де герой не зсунутий)
	if not (p.crouching or absf(p.velocity.x) < 6.0):
		return false
	var lx := fmod(p.global_position.x if gx == INF else gx, HALL) / S
	for nx in NICHES:
		if absf(lx - nx) < 0.65:
			return true
	for px in PASSAGES:
		if absf(lx - px) < 0.6:
			return true
	return lx > CHAPEL.x + 0.4 and lx < CHAPEL.y - 0.4


func update(g, delta: float) -> void:
	_t += delta
	if not _built3d and g.env3d != null:
		_built3d = true
		_build_3d(g.env3d)
	var live: Array = g.players.filter(func(p): return not p.is_dead())
	for p in live:
		if not _hint.has("enter"):
			_hint["enter"] = true
			g.story_beat("l8.enter")
	for h in hunters:
		_hunter_step(g, h, live, delta)
	_front.queue_redraw()


func _sees(h: Dictionary, p) -> bool:
	if hidden(p):
		return false
	var dx: float = p.global_position.x - h.x
	return absf(p.global_position.y - h.y) < 26.0 and dx * h.dir > -8.0 and absf(dx) < VIEW


func _hunter_step(g, h: Dictionary, live: Array, delta: float) -> void:
	h.t += delta
	h.cd -= delta
	if h.state == "ko":
		_draw_hunter(h)
		return
	var target = null
	for p in live:
		if target == null or absf(p.global_position.x - h.x) < absf(target.global_position.x - h.x):
			target = p
	var seen: bool = target != null and _sees(h, target)
	if seen and not _hint.has("hunters"):
		_hint["hunters"] = true
		g.story_beat("l8.hunters")
	# чує біг поруч — обертається
	if target != null and h.state == "patrol" and absf(target.velocity.x) > 90.0 and absf(target.global_position.x - h.x) < 60.0 and not hidden(target):
		h.dir = signf(target.global_position.x - h.x)
	match h.state:
		"patrol", "suspicious":
			if seen:
				var dx: float = absf(target.global_position.x - h.x)
				h.sus = minf(1.0, h.sus + delta * (2.2 - dx / VIEW * 1.5))
			else:
				h.sus = maxf(0.0, h.sus - delta * 0.35)
			if h.sus >= 1.0:
				h.state = "chase"
				h.lost = 0.0
				g.sfx("alarm")
			elif h.sus > 0.35:
				h.state = "suspicious"   # завмирає й вдивляється
			else:
				h.state = "patrol"
				var goal: float = h.b if h.dir > 0 else h.a
				if absf(goal - h.x) < 2.0:
					if h.t > 1.2:          # постояв на краю маршруту — розвертається
						h.dir = -h.dir
						h.t = 0.0
				else:
					h.t = 0.0
					h.x = move_toward(h.x, goal, H_WALK * delta)
		"chase":
			if target == null:
				h.state = "patrol"
			else:
				var dx: float = target.global_position.x - h.x
				h.dir = signf(dx) if absf(dx) > 2.0 else h.dir
				if seen or (absf(dx) < 140.0 and not hidden(target)):
					h.lost = 0.0
				else:
					h.lost += delta
				if h.lost > 2.5:   # загубив — повертається на маршрут
					h.state = "patrol"
					h.sus = 0.3
				elif absf(dx) < 20.0 and absf(target.global_position.y - h.y) < 22.0 and h.cd <= 0.0:
					h.state = "attack"
					h.t = 0.0
				else:
					h.x = move_toward(h.x, target.global_position.x - h.dir * 14.0, H_RUN * delta)   # зупиняється на відстані удару, а не в героя
		"attack":
			if h.t > 0.22 and h.t - delta <= 0.22 and target != null and absf(target.global_position.x - h.x) < 26.0 and absf(target.global_position.y - h.y) < 24.0:
				target.hurt(H_HOOK, h.x, L.t("l8.hooked"))
				g.burst(target.global_position + Vector2(0, -12), Color("a02020"), 10, 80.0, 0.35, 150.0)
				g.shake = maxf(g.shake, 0.4)
			if h.t > 0.5:
				h.state = "chase"
				h.cd = 0.9
	h.x = clampf(h.x, 10.0, W - 10.0)
	for hh in 2:   # крізь обвал над лазом Мисливець не проходить — зупиняється біля нього
		var c0: float = hh * HALL + CRAWL.x * S - 8.0
		var c1: float = hh * HALL + CRAWL.y * S + 8.0
		if h.x > c0 and h.x < c1:
			h.x = c0 if absf(h.x - c0) < absf(h.x - c1) else c1
	_draw_hunter(h)


## Удар: ззаду по необізнаному — тихе оглушення; інакше — звичайна шкода (3 удари).
func on_punch(g, p) -> bool:
	for h in hunters:
		if h.state == "ko" or absf(p.global_position.x - h.x) > 22.0 or absf(p.global_position.y - h.y) > 22.0:
			continue
		var behind: bool = signf(p.global_position.x - h.x) == -h.dir
		if behind and h.state in ["patrol", "suspicious"]:
			_knock_out(g, h)
			if not _hint.has("takedown"):
				_hint["takedown"] = true
				g.msg(L.t("l8.takedown"), U.GOOD, 3.0)
		else:
			h.hp -= 1
			h.state = "chase"
			h.sus = 1.0
			h.x += signf(h.x - p.global_position.x) * 5.0   # відкидає від удару
			h["flash"] = 0.12
			g.feedback(Vector2(h.x, h.y - 16), "small")
			if h.hp <= 0:
				_knock_out(g, h)
		p.squash(Vector2(1.15, 0.9))
		return true
	return false


func _knock_out(g, h: Dictionary) -> void:
	h.state = "ko"
	h.lamp.energy = 0.35   # ліхтар випав, ледь світить
	g.burst(Vector2(h.x, h.y - 14), Color("6a5848"), 12, 70.0, 0.4, 200.0)
	g.feedback(Vector2(h.x, h.y - 14), "large")
	g.sfx("land")


func on_act(g, p) -> bool:
	if trace_read or absf(p.global_position.x - TRACE_X) > 30.0:
		return false
	trace_read = true
	g.story_beat("l8.trace")
	return true


func _draw_hunter(h: Dictionary) -> void:
	var spr: Sprite2D = h.spr
	var a := "idle"
	var i := int(_t * 2.0) % 2
	match h.state:
		"patrol":
			if absf((h.b if h.dir > 0 else h.a) - h.x) > 2.0:
				a = "walk"; i = int(_t * 8.0) % 6
		"suspicious":
			a = "alert"; i = 0
		"chase":
			a = "walk"; i = int(_t * 16.0) % 6
		"attack":
			a = "attack"; i = mini(2, int(h.t / 0.5 * 3.0))
		"ko":
			a = "ko"; i = 0
	spr.texture = _tex[a]
	spr.region_rect = Rect2(i * 48, 0, 48, 64)
	spr.flip_h = h.dir < 0
	spr.position = Vector2(h.x, h.y)
	h["flash"] = maxf(0.0, h.get("flash", 0.0) - 1.0 / 60.0)
	spr.modulate = Color(2.2, 1.9, 1.7) if h.flash > 0.0 else Color.WHITE   # білий спалах від удару
	var lamp_off := Vector2(h.dir * 5.0, -12.0) if a != "alert" else Vector2(h.dir * 5.0, -22.0)
	if a == "ko":
		lamp_off = Vector2(-4.0 * h.dir, -2.0)
	h.lamp.position = Vector2(h.x, h.y) + lamp_off


func objective(_g2) -> String:
	if not trace_read:
		return L.t("l8.obj.trace")
	return L.t("l8.obj.out")


func save_flags(_g2) -> Dictionary:
	return {"trace": trace_read}


func restore(_g2, f: Dictionary) -> void:
	trace_read = f.get("trace", false)


func exit_open(_g2) -> bool:
	return true


func overflow_intended(_g2, _gen) -> bool:
	return false


func next_level() -> int:
	return 0   # кінець розділу (далі — Ливарня, коли буде рівень)


# ------------------------------------------------------------------ 2D: значки уваги, підказки
func _draw_front(ci: CanvasItem) -> void:
	for h in hunters:
		if h.state == "suspicious":
			U.text(ci, Vector2(h.x, h.y - 40), "?", 6.0, Color(1.0, 0.85, 0.4, 0.5 + 0.5 * h.sus))
		elif h.state in ["chase", "attack"]:
			U.text(ci, Vector2(h.x, h.y - 40), "!", 6.0, U.BAD)
	for p in _g.players:
		if p.is_dead():
			continue
		if hidden(p, (p.global_position - O).x):
			U.text(ci, (p.global_position - O) + Vector2(0, -p.hitbox().size.y - 19), L.t("cover.hidden"), 3.4, U.GOOD)
		if not trace_read and absf((p.global_position - O).x - TRACE_X) < 30.0:
			U.text(ci, (p.global_position - O) + Vector2(0, -44), L.t("l8.prompt_trace", [Settings.key_label(1, "act")]), 3.8, Color("ffe6a0"))
