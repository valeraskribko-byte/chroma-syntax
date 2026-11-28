extends RefCounted
class_name RatPack
## Зграя щурів (рівні «Труби», «Цистерна»): біжать на героя, підстрибують і кусають; гинуть від удару,
## підкату, перекиду, перескоку чи стрибка згори. Малюються 2D-спрайтами (tools/draw_rat.py → art/sprites/rat).

const FRAMES := {"run": 6, "idle": 2, "bite": 2, "dead": 1}
var list: Array = []          # {x, y, vx, lo, hi, cd, dead, face, hop, think, spr?}
var speed := 92.0             # бігом (128) від щурів можна втекти, кроком (74) — ні
var bite := 9.0
var bite_key := "l6.bitten"
var climb: Array = []         # Rect2-завали, через які щур перелазить
var scale := 0.32             # розмір спрайта: до коліна героя
var _tex := {}
var _t := 0.0


func spawn(x: float, y: float, lo: float, hi: float) -> Dictionary:
	var r := {"x": x, "y": y, "vx": 0.0, "lo": lo, "hi": hi, "cd": 0.0, "dead": 0.0, "face": -1.0, "hop": 0.0, "think": randf()}
	list.append(r)
	return r


func rect(r: Dictionary) -> Rect2:
	var s := scale / 0.32
	return Rect2(r.x - 6 * s, r.y - 6 * s - r.hop, 12 * s, 6 * s)


func alive() -> Array:
	return list.filter(func(r): return r.dead <= 0)


func step(g, live: Array, delta: float) -> void:
	_t += delta
	for r in list:
		_step_one(g, r, live, delta)
	for r in list:   # загиблі зникають — прибираємо й спрайти
		if r.dead >= 1.2 and r.has("spr"):
			r.spr.queue_free()
	list = list.filter(func(r): return r.dead < 1.2)
	for r in list:
		_place(g, r)


func _step_one(g, r: Dictionary, live: Array, delta: float) -> void:
	if r.dead > 0:
		r.dead += delta
		return
	r.cd -= delta
	r.think -= delta
	r.hop = maxf(0.0, r.hop - 40.0 * delta)
	var target = null
	var best := 150.0
	for p in live:
		var d: Vector2 = p.global_position - Vector2(r.x, r.y)
		if absf(d.y) < 30 and absf(d.x) < best:
			best = absf(d.x)
			target = p
	if target != null:
		var dx: float = target.global_position.x - r.x
		r.vx = move_toward(r.vx, signf(dx) * speed, 600.0 * delta)
		if absf(dx) < 26 and r.cd <= 0 and r.hop <= 0:
			r.hop = 7.0   # стрибок на героя
	elif r.think <= 0:
		r.think = randf_range(0.6, 1.6)
		r.vx = [0.0, -30.0, 30.0][randi() % 3]
	r.x = clampf(r.x + r.vx * delta, r.lo, r.hi)
	if r.x <= r.lo or r.x >= r.hi:
		r.vx = -r.vx * 0.5
	for d: Rect2 in climb:   # через завал щур перелазить, а не проходить крізь
		if r.x > d.position.x - 2 and r.x < d.end.x + 2 and absf(r.y - d.end.y) < 2:
			r.hop = maxf(r.hop, d.size.y + 1.0)
	if absf(r.vx) > 4:
		r.face = signf(r.vx)
	for p in live:
		if not p.hitbox().intersects(rect(r).grow(1.0)):
			continue
		# підкат, перекид чи стрибок згори — щура збито
		var stomp: bool = p.velocity.y > 60 and p.global_position.y < r.y - 3
		if p.slide_t > 0 or p.roll_t > 0 or p.vault_t >= 0.0 or stomp:
			kill(g, r)
			if stomp:
				p.velocity.y = -170.0
			return
		if r.cd <= 0:
			r.cd = 0.9
			p.hurt(bite, r.x, L.t(bite_key))
			r.vx = -signf(p.global_position.x - r.x) * 120.0
			g.burst(Vector2(r.x, r.y - 6), Color("a02020"), 5, 50.0, 0.3, 120.0)


func kill(g, r: Dictionary) -> void:
	r.dead = 0.001
	g.burst(Vector2(r.x, r.y - 4), Color("6a5040"), 10, 80.0, 0.4, 200.0)
	g.feedback(Vector2(r.x, r.y - 4), "small")
	g.sfx("land")


## Удар кулаком: збиває всіх щурів у зоні удару. → true, якщо влучив.
func on_punch(g, p) -> bool:
	var hit := false
	for r in list:
		if r.dead <= 0 and p.punch_rect().intersects(rect(r).grow(2.0)):
			kill(g, r)
			hit = true
	return hit


func _place(g, r: Dictionary) -> void:
	if _tex.is_empty():
		for a in FRAMES:
			_tex[a] = load("res://art/sprites/rat/%s.png" % a)
	if not r.has("spr"):
		var s := Sprite2D.new()
		s.region_enabled = true
		s.scale = Vector2(scale, scale)
		s.offset = Vector2(0, -11)          # ступні (y=22 кадру) — на підлозі
		s.z_index = 4                       # трохи позаду героя
		g.world.add_child(s)
		r.spr = s
	var spr: Sprite2D = r.spr
	var a := "idle"
	var i := int(_t * 2.0 + r.x * 0.01) % 2
	if r.dead > 0:
		a = "dead"; i = 0
	elif r.cd > 0.6 or r.hop > 2.0:
		a = "bite"; i = 0 if r.hop > 2.0 else 1
	elif absf(r.vx) > 20:
		a = "run"; i = int(_t * 14.0 + r.x * 0.05) % 6
	spr.texture = _tex[a]
	spr.region_rect = Rect2(i * 48, 0, 48, 24)
	spr.flip_h = r.face < 0
	spr.position = Vector2(r.x, r.y - r.hop)
	spr.modulate.a = 1.0 - clampf(r.dead / 1.2, 0.0, 1.0)
