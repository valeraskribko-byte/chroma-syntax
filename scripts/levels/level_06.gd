extends RefCounted
## РІВЕНЬ 06 · ЯРУС 1 «ТРУБИ» — після тюрми. Не підйом, а шлях усередині великих стічних труб, що йдуть
## уступами вниз. Щурі чують кров і нападають зграями. Паркур як у REPLACED: перескок через завали,
## підкат під просілою трубою, перекид після падіння в нижню трубу, стрибок над проломом зі стоком.

const W := 2900.0
# труби: [x0, x1, підлога, стеля]
const PIPES := [[0.0, 560.0, 130.0, 66.0], [560.0, 1500.0, 200.0, 136.0], [1500.0, W, 240.0, 176.0]]
const SHAFTS := [Vector2(560, 680), Vector2(1500, 1620)]   # колодязі між трубами: падаєш у нижню
const DEBRIS := [Rect2(300, 118, 16, 12), Rect2(1050, 188, 18, 12), Rect2(2000, 228, 16, 12)]
const BREACH := Vector2(1800, 1840)          # пролом у дні третьої труби — стік
const RAPIDS := Vector2(70.0, 2380.0)       # бурхливий потік: після потопу стік несе героя трубами (x від — до)
const RAPIDS_SPEED := 205.0                  # px/с: швидше за біг — тільки стрибай вчасно
const DROP := Vector2(2470, 2512)           # провал у дні над цистерною — спуск у рівень 7
const NEST := Vector2(1250, 200)             # гніздо щурів у стіні

var pack := RatPack.new()    # щурі (scripts/rats.gd)
var rats: Array:
	get:
		return pack.list
var _layer: Node2D
var _front: Node2D
var _built3d := false
var _hint := {}
var _t := 0.0
var _nest_t := 0.0
var _g
var _spray_t := 0.0
var O := Vector2.ZERO        # зсув частини в складеному рівні (рівень 9: увесь ярус 1 — одна карта)
var dead := DeadEnd.new(W, 240.0, 176.0, "l6.dead", "grate")   # далі за провалом — заварена решітка й записка


func info() -> Dictionary:
	var props := [
		[Rect2(0, 20, 680, 46), "none"],                     # товща над першою трубою і колодязем (3D — сама труба)
		[Rect2(0, 130, 560, 140), "wall"],                   # дно першої труби
		[Rect2(680, 20, 820, 116), "none"],                  # над другою
		[Rect2(560, 200, 940, 70), "wall"],                  # дно другої
		[Rect2(1500, 20, 120, 116), "none"],                 # над другим колодязем
		[Rect2(1620, 20, W - 1620, 156), "none"],            # над третьою
		[Rect2(1500, 240, BREACH.x - 1500, 30), "wall"],
		[Rect2(BREACH.y, 240, DROP.x - BREACH.y, 30), "wall"],
		[Rect2(DROP.y, 240, W - DROP.y, 30), "wall"],
	]
	for d in DEBRIS:
		props.append([d, "pile"])
	var solids := [Rect2(-20, 0, 20, 270), Rect2(W, 0, 20, 270), Rect2(0, 0, W, 20)]
	for pr in props:
		solids.append(pr[0])
	return {
		"n": 6,
		"title": "l6.title",
		"street": false,
		"paint": false,
		"world_w": W,
		"solids": solids,
		"props": props,
		"ladders": [],
		"lamps": [],
		"neon": [],
		"gaps": [],
		"checkpoints": [Vector2(60, 130), Vector2(620, 200), Vector2(1560, 240)],
		"entry": Vector2(34, 74),   # згори, з люка службового тунелю — падаєш у першу трубу
		"entry_v": Vector2(30.0, 60.0),
		"exit_rect": Rect2(DROP.x, 250, DROP.y - DROP.x, 20),   # стрибок у провал = спуск у «Цистерну»
		"walk_exit": true,
		"districts": ["substation", "warehouse"],
		"scenes": [[0.0, "sewer"]],
		"zones": [
			{"x": 0.0, "title": "l6.zone1", "sub": "l6.zone1_sub"},
			{"x": 1150.0, "title": "l6.zone2", "sub": "l6.zone2_sub"},
		],
		"kiosks": [],
		"covers": [],
		"unlock_vector": false,
		"unlock_not": false,
		"win_next": "l6.win_next",
	}


func story_lines(id: String) -> Array:
	match id:
		"l6.dead":
			return [["rein", "dlg.l6.m1"], ["rein", "dlg.l6.m2"]]
		"l6.enter":
			return [["rein", "dlg.l6.r1"]]
		"l6.nest":
			return [["rein", "dlg.l6.r2"]]
	return []


func build(g) -> void:
	_g = g
	_layer = Node2D.new()
	_layer.z_index = 3
	g.world.add_child(_layer)
	_layer.draw.connect(_draw_back.bind(_layer))
	_front = Node2D.new()
	_front.z_index = 6
	g.world.add_child(_front)
	_front.draw.connect(_draw_front.bind(_front))
	pack.climb = DEBRIS
	for x in [700.0, 980.0, 1150.0, 1650.0, 1720.0, 2100.0, 2180.0]:   # на вході — тиша, перші щурі після колодязя
		_spawn_rat(x)
	for x in [2620.0, 2720.0, 2810.0]:   # бічний тупик за провалом
		pack.spawn(x, 240.0, DROP.y + 12.0, W - 24.0)


func _seg(x: float) -> Array:
	for pp in PIPES:
		if x >= pp[0] and x < pp[1]:
			return pp
	return PIPES[-1]


func _spawn_rat(x: float) -> void:
	var pp := _seg(x)
	pack.spawn(x, pp[2], pp[0] + 6.0, pp[1] - 6.0)


# ------------------------------------------------------------------ 3D: внутрішність труби
func _build_3d(e) -> void:
	var S: float = Env3D.S
	var conc = e._tmat("l6_conc", "concrete", 1.6, Color(0.5, 0.52, 0.46), 0.85)
	var rust = e._tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4)
	for pp in PIPES:
		var fl := []
		for ex in [pp[0], pp[1]]:
			if ex > 0.0 and ex < W:
				fl.append(ex)
		e.pipe(pp[0], pp[1], pp[2], pp[3], fl)
	# вхід: звідти прийшов — тепле світло смолоскипів каналізації за спиною
	e._soft_omni(Env3D.to3(4, 100, 0.5), Color(1.0, 0.6, 0.3), 5.0, 8.0)
	# бурхливий потік: швидка пінна вода по дну труб, водоспади в колодязях між трубами
	for pp in PIPES:
		var a0: float = maxf(pp[0], RAPIDS.x)
		var a1: float = minf(pp[1], RAPIDS.y)
		if a1 <= a0:
			continue
		e.flow(Vector3((a1 - a0) / S, 0.16, 1.6), Env3D.to3((a0 + a1) * 0.5, pp[2] - 1.0, -0.4), Color(0.26, 0.3, 0.2), Vector2(3.2, 0.0), Vector2(8.0, 1.0))
		e.flow(Vector3((a1 - a0) / S, 0.05, 1.7), Env3D.to3((a0 + a1) * 0.5, pp[2] - 2.2, -0.4), Color(0.52, 0.56, 0.44), Vector2(4.0, 0.0), Vector2(12.0, 2.0))   # піна по краю
	for sh in SHAFTS:   # потік зривається вниз
		var top: float = 130.0 if sh.x < 1000 else 200.0
		var bot: float = 200.0 if sh.x < 1000 else 240.0
		e.flow(Vector3(1.2, (bot - top) / S + 0.4, 1.4), Env3D.to3(sh.x + 10.0, (top + bot) * 0.5, -0.4), Color(0.4, 0.44, 0.33), Vector2(0.0, 3.0), Vector2(1.0, 6.0))
	# вхід: люк у склепінні першої труби — темна шахта вгору, звідти тепле світло тунелю
	e._box2d(Rect2(22, 20, 24, 46), -1.4, 0.8, e._mat("l6_shaft", Color("060504"), 1.0))
	e._soft_omni(Env3D.to3(34, 60, 0.0), Color(1.0, 0.65, 0.35), 3.0, 6.0)
	# провал над цистерною: зламане дно, знизу холодне світло й шум води, крізь отвір ллється стік
	var dx := (DROP.x + DROP.y) * 0.5
	e._box2d(Rect2(DROP.x, 240, DROP.y - DROP.x, 30), -1.6, 1.0, e._mat("l6_drop", Color("0a1018"), 0.3, Color("1a2a40"), 0.6))
	e._soft_omni(Env3D.to3(dx, 262, 0.0), Color(0.55, 0.72, 1.0), 7.0, 10.0)
	e.flow(Vector3(1.0, 1.6, 0.4), Env3D.to3(dx, 258, -0.8), Color(0.2, 0.24, 0.26), Vector2(0.0, 1.6), Vector2(1.0, 4.0))
	var rust2 = e._tmat("tn_rust", "rust", 1.0, Color(0.8, 0.75, 0.7), 0.6, 0.4)
	for k in 5:   # загнуті краї розірваного дна
		var fx: float = DROP.x + (DROP.y - DROP.x) * (0.1 + 0.2 * k)
		var lip = e._box(Vector3(0.3, 0.06, 0.8), Env3D.to3(fx, 241 + (k % 2) * 3, -0.6 + k * 0.15), rust2)
		lip.rotation = Vector3(0.0, 0.4 * k, 0.6 if k % 2 else -0.5)
	dead.build_3d(e)
	# колодязі між трубами: цегляна шахта — задня стіна й бічні, з теплою лампою, щоб перехід читався
	var brick = e._tmat("cat_stone", "brick", 3.2, Color(0.7, 0.6, 0.5), 1.0)
	for sh in SHAFTS:
		var top: float = 20.0
		var bot: float = 270.0
		e._box2d(Rect2(sh.x, top, sh.y - sh.x, bot - top), -3.4, -2.6, brick)
		for k in 4:   # скоби-сходинки в стіні шахти
			e._box(Vector3(0.6, 0.06, 0.25), Env3D.to3((sh.x + sh.y) * 0.5, 120 + k * 28, -2.4), rust)
		var lamp_y: float = 90.0 if sh.x < 1000 else 160.0
		e._box(Vector3(0.3, 0.4, 0.3), Env3D.to3((sh.x + sh.y) * 0.5, lamp_y, -2.4), e._mat("l6_lamp", Color("ffd090"), 0.3, Color("ffa050"), 4.0))
		e._soft_omni(Env3D.to3((sh.x + sh.y) * 0.5, lamp_y + 6, -1.2), Color(1.0, 0.7, 0.4), 5.0, 10.0)
	# завали: купи битої цегли й уламок труби — те, через що героя перекидає, має бути видно
	for d: Rect2 in DEBRIS:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(d.position.x)
		for k in 7:
			var w := rng.randf_range(0.35, 0.7)
			var b = e._box(Vector3(w, rng.randf_range(0.2, 0.4), rng.randf_range(0.5, 1.0)),
				Env3D.to3(d.position.x + rng.randf_range(2, d.size.x - 2), d.end.y - rng.randf_range(2, d.size.y - 1), rng.randf_range(-1.0, 0.4)), brick if k % 3 else conc)
			b.rotation = Vector3(rng.randf() * 0.5, rng.randf() * PI, rng.randf_range(-0.4, 0.4))
		e._cyl(0.35, 1.3, Env3D.to3(d.get_center().x, d.end.y - 5, -0.3), rust, Vector3(0, 30, 80))   # уламок труби
		e._soft_omni(Env3D.to3(d.get_center().x, d.position.y - 10, 0.8), Color(0.8, 0.85, 0.6), 1.6, 4.0)
	# гніздо: темна діра в стіні з рудим відблиском очей
	e._cyl(0.9, 0.3, Env3D.to3(NEST.x, NEST.y - 10, -1.9), e._mat("l6_hole", Color("060504"), 1.0), Vector3(90, 0, 0))
	e._soft_omni(Env3D.to3(NEST.x, NEST.y - 14, -1.0), Color(1.0, 0.35, 0.2), 1.6, 4.0)
	# пролом — тече вниз
	var bx := (BREACH.x + BREACH.y) * 0.5
	e._box2d(Rect2(BREACH.x, 240, BREACH.y - BREACH.x, 30), -1.6, 1.0, e._mat("l6_hole", Color("030302"), 1.0))   # темна діра
	var rust3 = e._tmat("tn_rust", "rust", 1.0, Color(0.95, 0.85, 0.75), 0.6, 0.4)
	for side in [BREACH.x, BREACH.y]:   # рвані, загнуті вниз краї дна — видно, що підлога тут обривається
		for k in 4:
			var lip = e._box(Vector3(0.35, 0.06, 0.55), Env3D.to3(side + (4.0 if side == BREACH.x else -4.0) * (k % 2), 241.0 + k * 1.5, -1.2 + k * 0.55), rust3)
			lip.rotation = Vector3(0.2 * k, 0.3 * k, (0.7 if side == BREACH.x else -0.7))
	e.flow(Vector3(0.6, 1.8, 0.3), Env3D.to3(bx, 262, -0.8), Color(0.2, 0.22, 0.12), Vector2(0.0, 2.0), Vector2(1.0, 5.0))   # стік зривається в діру
	e._soft_omni(Env3D.to3(bx, 252, 0.3), Color(0.5, 0.65, 0.4), 1.4, 3.5)   # знизу ледь світить — пролом видно, якщо придивитися


# ------------------------------------------------------------------ логіка
func update(g, delta: float) -> void:
	_t += delta
	if not _built3d and g.env3d != null:
		_built3d = true
		_build_3d(g.env3d)
	var live: Array = g.players.filter(func(p): return not p.is_dead())
	for p in live:
		var pos: Vector2 = p.global_position
		if not _hint.has("enter"):
			_hint["enter"] = true
			g.story_beat("l6.enter")
		if not _hint.has("rat") and absf(pos.x - 380) < 110:
			_hint["rat"] = true
			g.msg(L.t("l6.rat_hint"), Color("e0a080"), 4.0)
		if not _hint.has("roll") and pos.x > 500 and pos.x < 560:
			_hint["roll"] = true
			g.msg(L.t("l6.roll_hint"), U.C1, 3.5)
		if not _hint.has("breach") and pos.x > BREACH.x - 90.0 and pos.x < BREACH.x and absf(pos.y - 240.0) < 6:
			_hint["breach"] = true
			g.msg(L.t("l6.breach_hint"), Color("e0a080"), 3.5)
		if not _hint.has("drop") and absf(pos.x - DROP.x) < 90 and absf(pos.y - 240.0) < 6:
			_hint["drop"] = true
			g.msg(L.t("l6.drop_hint"), U.C1, 4.0)
		if not _hint.has("nest") and absf(pos.x - NEST.x) < 160:
			_hint["nest"] = true
			g.story_beat("l6.nest")
	# гніздо: поки поруч герой — нові щурі, але не більше 4 живих біля нього
	_nest_t -= delta
	var near_nest: bool = live.any(func(p): return absf(p.global_position.x - NEST.x) < 260)
	var nest_count := rats.filter(func(r): return r.dead <= 0 and absf(r.x - NEST.x) < 300).size()
	if near_nest and _nest_t <= 0 and nest_count < 4:
		_nest_t = 2.6
		_spawn_rat(NEST.x)
		g.burst(Vector2(NEST.x, NEST.y - 8), Color("5a4a3a"), 6, 50.0, 0.4, 120.0)
	pack.step(g, live, delta)
	_spray_t -= delta
	for p in live:   # потік: бризки з-під героя, шум, підказка на початку
		var pos: Vector2 = p.global_position
		if pos.x > RAPIDS.x and pos.x < RAPIDS.y and p.is_on_floor():
			if not _hint.has("rapids"):
				_hint["rapids"] = true
				g.msg(L.t("l6.rapids"), U.C1, 4.0)
			if _spray_t <= 0.0:
				_spray_t = 0.05
				g.burst(pos + Vector2(-6, -2), Color(0.6, 0.66, 0.5), 3, 70.0, 0.4, 260.0)
				if randf() < 0.12:
					g.sfx("splash")
	dead.update(g)
	_layer.queue_redraw()
	_front.queue_redraw()


func on_punch(g, p) -> bool:
	var hit := pack.on_punch(g, p)
	if hit:
		p.squash(Vector2(1.15, 0.9))
	return hit


func current_at(p) -> float:
	var pos: Vector2 = p.global_position
	if pos.x < RAPIDS.x or pos.x > RAPIDS.y:
		return 0.0
	return RAPIDS_SPEED * clampf((RAPIDS.y - pos.x) / 120.0, 0.25, 1.0)   # під кінець потік слабне — гальмуєш перед водовипуском


func cam_hint(pos: Vector2) -> Dictionary:
	if pos.x > RAPIDS.x and pos.x < RAPIDS.y - 60.0:
		return {"zoom": 0.74, "look": Vector2(90, 4)}   # на швидкості видно, що попереду
	return {}


func on_act(g, p) -> bool:
	return dead.on_act(g, p)


func objective(g) -> String:
	var x: float = g.players[0].global_position.x
	if x < 560:
		return L.t("l6.obj.down")
	if x < 1500:
		return L.t("l6.obj.nest")
	if x > BREACH.y:
		return L.t("l6.obj.drop")
	return L.t("l6.obj.out")


func save_flags(_g) -> Dictionary:
	return {}


func restore(_g, _f: Dictionary) -> void:
	pass


func exit_open(_g) -> bool:
	return true


func overflow_intended(_g, _gen) -> bool:
	return false


func next_level() -> int:
	return 7   # → «Цистерна»


# ------------------------------------------------------------------ 2D
func _draw_back(ci: CanvasItem) -> void:
	dead.draw_prompt(ci, _g, O)   # щурі — 2D-спрайти (RatPack)


func _draw_front(ci: CanvasItem) -> void:
	# струмок відходів по дну труб: напівпрозора смуга з брижами поверх ступнів
	for pp in PIPES:
		var x0: float = pp[0]
		var x1: float = pp[1]
		var y: float = pp[2]
		ci.draw_rect(Rect2(x0, y - 2, x1 - x0, 2), Color(0.3, 0.32, 0.16, 0.55))
		var xx := x0 + fmod(_t * 20.0, 14.0)
		while xx < x1:
			if ((xx < BREACH.x or xx > BREACH.y) and (xx < DROP.x or xx > DROP.y)) or y != 240.0:
				ci.draw_line(Vector2(xx, y - 2), Vector2(xx + 5, y - 2), Color(0.5, 0.5, 0.28, 0.5), 1.0)
			xx += 14.0
