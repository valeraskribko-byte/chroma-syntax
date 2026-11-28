extends CharacterBody2D
class_name Player
## Контролер персонажа: ходьба, біг, присід (зменшує CollisionShape2D), стрибок, подвійний стрибок,
## ривок/перекат, ковзання та лазіння по стіні, стрибок від стіни.
## Початок координат — посередині між ступнями.

const WALK := 74.0
const RUN := 128.0
const CROUCH_SPEED := 34.0
const ACC_GROUND := 1100.0
const ACC_AIR := 700.0
const GRAVITY := 900.0
const JUMP_V := -268.0
const DOUBLE_JUMP_V := -238.0
const WALL_JUMP := Vector2(140, -250)
const DASH_SPEED := 230.0   # короткий ухил (≈30 px), а не політ
const DASH_TIME := 0.13
const DASH_COOLDOWN := 0.55
const WALL_SLIDE_MAX := 46.0
const CLIMB_SPEED := -52.0
const MAX_FALL := 430.0
const STAND_H := 22.0
const CROUCH_H := 14.0
const W := 10.0

var pid := 1
var color := U.C1
var main: Node
var frozen := true

var jumps := 0
var coyote := 0.0
var jump_buf := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var wall_lock := 0.0
var wall := 0
var face := 1
var crouching := false
const CLIMB_LADDER := 62.0      # px/с по драбині
var on_ladder := false
var ladder_cd := 0.0          # після зіскоку драбина не чіпляє знову, поки тримаєш стрибок
const DOUBLE_JUMP := false      # подвійного стрибка немає: лис — один стрибок, заєць — один, але вдвічі вищий
const MANTLE_TIME := 0.24
# ---- форми-перетворення: затиснути «біг» на місці → колесо форм; ←/→ — вибір, відпустити — прийняти
const FORMS := ["fox", "hare"]
const FORM_HOLD := 0.3          # скільки тримати «біг» без руху, щоб відкрилося колесо
const HARE_SPEED := 2.0         # заєць: удвічі швидший
const HARE_SCALE := 0.6        # розмір спрайта зайця (кадр 48×32)
const HARE_H := 13.0            # і вдвічі менший (колізія) — пролазить під низькими перешкодами
const HARE_STRIDE := 56.0       # px шляху на цикл галопу
const HARE_JUMP := 1.414        # заєць стрибає вдвічі вище (висота ∝ швидкість²) і, з подвійною швидкістю, ще далі
var form := "fox"
var wheel_open := false
var wheel_sel := 0
var _wheel_t := 0.0
var sq := Vector2.ONE          # сплющення/витягування спрайта (пружина, повертається до 1)
var _sq_v := Vector2.ZERO
var hang_side := 0            # вис на краю: -1 / 1, 0 — ні
var hang_t := 0.0
var hang_corner := Vector2.ZERO
var regrab_cd := 0.0
var mantle_t := -1.0          # підтягування: ≥ 0 — триває
var mantle_from := Vector2.ZERO
var mantle_to := Vector2.ZERO
var stamina := 1.0
# паркур як у REPLACED: з розбігу — перескок через низьку перешкоду, «вниз» на бігу — підкат,
# важке приземлення з напрямком — перекид без зупинки
const VAULT_MIN := 5.0          # px: нижче — просто переступає
const VAULT_MAX := 18.0         # px: вище — тільки стрибок і вис на краю
const SLIDE_TIME := 0.75
const ROLL_TIME := 0.42
var slide_t := 0.0
var roll_t := 0.0
var vault_t := -1.0
var vault_dur := 0.3
var vault_from := Vector2.ZERO
var vault_to := Vector2.ZERO
var vault_arc := 0.0
var vault_vx := 0.0
var _spin := 0.0                # оберт/нахил спрайта (перекид, підкат, перескок)
var anim := 0.0
var dead_t := 0.0
## SHIFT (лише Рейн, P1): тіло стає струмом і мчить кабелем благодаті.
var shifting := false
var shift_cable = null
var shift_d := 0.0
var shift_dir := 1
var shift_trail: Array = []     # останні позиції струму (глобальні) — для малювання
var diving := false             # Рейн у глибині мережі (GridDive): тіла немає
## Захист після відродження (с): пастки й вороги не вбивають, гравець мигає.
var spawn_t := 0.0
var auto_walk := 0.0         # >0 — заходить у нову локацію сам (перехід між рівнями розділу)
const SPAWN_GRACE := 1.2
var pending: Array = []        # P1: незавершений ланцюг Address_Link
var trail: Array = []
var at_exit := false
var gdir := 1                  # 1 — гравітація вниз, -1 — вгору (поле гравітації, Розділ 2)
var launch_t := 0.0            # після катапульти: менше керування в повітрі
var boost_t := 0.0             # до верхньої точки польоту — без «короткого стрибка»

var _shape: CollisionShape2D
var _rect: RectangleShape2D
var _light: PointLight2D


func setup(p_id: int, p_main: Node, pos: Vector2) -> void:
	pid = p_id
	main = p_main
	color = U.C1
	position = pos
	name = "P%d" % pid


func _ready() -> void:
	var rim_mat := ShaderMaterial.new()   # освітлений спрайт: бік до ліхтаря світліший
	rim_mat.shader = load("res://shaders/hero_rim.gdshader")
	material = rim_mat
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 3.0
	_rect = RectangleShape2D.new()
	_rect.size = Vector2(W, STAND_H)
	_shape = CollisionShape2D.new()
	_shape.shape = _rect
	_shape.position = Vector2(0, -STAND_H / 2)
	add_child(_shape)
	# власне світло героя: майже нейтральне — інакше детальний спрайт фарбується в колір гравця
	_light = U.make_light(self, Vector2(0, -14), color.lerp(Color.WHITE, 0.85), 1.1, 0.6)
	# власне світло героя освітлює довкілля, але не його спрайт (інакше спрайт «вигорає»)
	_light.range_item_cull_mask = 1
	light_mask = 2


func act(n: String) -> String:
	return "p%d_%s" % [pid, n]


func center() -> Vector2:
	return global_position + Vector2(0, -_rect.size.y / 2 * gdir)


func hitbox() -> Rect2:
	if gdir < 0:
		return Rect2(global_position + Vector2(-W / 2, 0), Vector2(W, _rect.size.y))
	return Rect2(global_position + Vector2(-W / 2, -_rect.size.y), Vector2(W, _rect.size.y))


## Катапульта / поршень / вибух: миттєва швидкість, коротко без керування горизонталлю.
func launch(v: Vector2) -> void:
	velocity = v
	dash_t = 0
	launch_t = 0.45 * clampf(absf(v.x) / maxf(1.0, v.length()), 0.0, 1.0) + 0.05
	boost_t = absf(v.y) / GRAVITY
	jumps = 1
	coyote = 0


func _set_gravity(g: int, keep_body := true) -> void:
	if g == gdir:
		return
	gdir = g
	# тіло лишається на місці: «ноги» переїжджають на протилежний бік хітбоксу
	# (інакше при поверненні гравітації під стелею тіло опинялось у стелі й виштовхувалось НАД неї)
	if keep_body:
		global_position.y += _rect.size.y * gdir
	up_direction = Vector2(0, -gdir)
	_shape.position.y = -_rect.size.y / 2 * gdir
	velocity.y *= 0.4


# --- бій
const MAX_HP := 100.0
const HURT_GRACE := 0.7      # невразливість після удару
const REGEN_DELAY := 4.0     # регенерація починається через 4 с без шкоди
const REGEN_RATE := 10.0     # HP за секунду
const PUNCH_CD := 0.32
const PUNCH_DMG := 26.0
var hp := MAX_HP
var hurt_t := 0.0            # таймер невразливості й червоного спалаху
var since_hurt := 99.0
var punch_t := 0.0           # >0 — триває удар (анімація випаду)
var punch_cd := 0.0
var punch_side := 1          # почергово ліва/права рука
# комбо удару: джеб → крос → аперкот (art/sprites/rein/attack.png, tools/draw_attack.py). hit — коли кулак долітає
const ATK := [
	{"dur": 0.26, "hit": 0.06, "push": 35.0, "lunge": 2.0},
	{"dur": 0.30, "hit": 0.075, "push": 70.0, "lunge": 4.0},
	{"dur": 0.40, "hit": 0.11, "push": 45.0, "lunge": 3.0},
]
const ATK_CHAIN := 0.25      # стільки після кінця удару ще можна продовжити серію
const ATK_STRIKE := 0.09     # тримаємо кадр удару (разом із хіт-стопом)
var atk_step := -1           # який удар серії (-1 — не б'є)
var atk_t := 9.0
var _atk_hit := true
var _atk_buf := 0.0          # натискання наперед: удар піде, щойно можна


func is_dead() -> bool:
	return dead_t > 0


func on_floor() -> bool:
	return is_on_floor()


func _process(delta: float) -> void:
	# пружина сплющення: k — жорсткість, d — згасання (легкий переліт за 1 і назад)
	if form == "hare":
		_update_scarf(delta)
	_punch_anim = maxf(0.0, _punch_anim - delta)
	_land_t = maxf(0.0, _land_t - delta)
	_sq_v += ((Vector2.ONE - sq) * 520.0 - _sq_v * 34.0) * delta   # згасання ≈0.75 від критичного: один м'який переліт, без «желе»
	_blend = maxf(0.0, _blend - delta / BLEND_TIME)
	sq += _sq_v * delta


## Шкода від ворогів (не від пасток — ті смертельні). Невразливість після удару, відкидання.
func hurt(amount: float, from_x: float, reason := "") -> void:
	if is_dead() or shifting or diving or hurt_t > 0 or spawn_t > 0 or dash_t > 0:   # ривок — невразливість (ухил)
		return
	hp -= amount
	hurt_t = HURT_GRACE
	since_hurt = 0.0
	var away := signf(global_position.x - from_x)
	if away == 0:
		away = -face
	velocity = Vector2(away * 150.0, -120.0 * gdir)
	main.burst(center(), Color(1, 0.3, 0.3), 10, 70.0, 0.35, 120.0)
	main.feedback(center(), "medium", Color(1, 0.35, 0.3))
	squash(Vector2(1.15, 0.88))
	main.sfx("zap")
	Settings.vibrate(pid, 0.5, 0.7, 0.2)
	if hp <= 0:
		kill(reason, true)


func _update_combat(delta: float) -> void:
	hurt_t = maxf(0.0, hurt_t - delta)
	punch_t = maxf(0.0, punch_t - delta)
	punch_cd = maxf(0.0, punch_cd - delta)
	since_hurt += delta
	if since_hurt > REGEN_DELAY and hp < MAX_HP:
		hp = minf(MAX_HP, hp + REGEN_RATE * delta)
	atk_t += delta
	_atk_buf = maxf(0.0, _atk_buf - delta)
	if not frozen and Input.is_action_just_pressed(act("punch")):
		_atk_buf = 0.25
	if atk_step >= 0:
		var cur: Dictionary = ATK[atk_step]
		if not _atk_hit and atk_t >= cur.hit:   # кулак долетів — тут і влучання
			_atk_hit = true
			punch_t = 0.16
			_punch_anim = 0.4
			punch_side = -punch_side
			if is_on_floor():
				velocity.x = face * cur.push   # крок уперед за ударом
			main.punch(self)
		if atk_t > cur.dur + ATK_CHAIN:
			atk_step = -1
	var can_hit: bool = atk_step < 0 or (_atk_hit and atk_t >= ATK[atk_step].hit + ATK_STRIKE)
	if _atk_buf > 0 and punch_cd <= 0 and can_hit and not frozen:
		_atk_buf = 0.0
		var chain: bool = atk_step >= 0 and atk_step < ATK.size() - 1 and atk_t < ATK[atk_step].dur + ATK_CHAIN
		atk_step = atk_step + 1 if chain else 0
		atk_t = 0.0
		_atk_hit = false
		punch_cd = 0.1


func attacking() -> bool:
	return atk_step >= 0 and atk_t < ATK[atk_step].dur


## Зона удару — перед героєм.
func punch_rect() -> Rect2:
	return Rect2(global_position + Vector2((2 if face > 0 else -18), -18 if gdir > 0 else 4), Vector2(16, 14))


func _physics_process(delta: float) -> void:
	for t in trail:
		t.t -= delta
	trail = trail.filter(func(t): return t.t > 0)
	if dead_t > 0:
		dead_t -= delta
		if dead_t <= 0:
			main.respawn(self)
		queue_redraw()
		return
	spawn_t = maxf(0.0, spawn_t - delta)
	_update_combat(delta)
	if shifting:
		_shift_step(delta)
		return
	if diving:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	var dir := 0
	var jp := false
	var jh := false
	var down := false
	var up := false   # угору по драбині: стрибок, а на геймпаді ще й стік/хрестовина вгору
	var run := false
	var dashp := false
	if not frozen:
		dir = int(main.held(pid, "right")) - int(main.held(pid, "left"))
		jp = main.just(pid, "jump", true)
		jh = main.held(pid, "jump")
		down = main.held(pid, "down")
		var dev: int = Settings.pad_for.get(pid, -1)
		up = jh or (dev >= 0 and (Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) < -0.5 or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
		run = main.held(pid, "run")
		dashp = main.just(pid, "dash", true)
	if auto_walk > 0.0:   # заходить у нову частину розділу сам
		auto_walk -= delta
		dir = 1
	_update_form_wheel(delta, dir, run)
	if wheel_open:   # поки вибираєш форму — стоїш
		dir = 0
		jp = false
		dashp = false
		run = false

	_set_gravity(main.gravity_dir_at(global_position + Vector2(0, -11 * gdir)))
	var on_floor := is_on_floor()
	launch_t -= delta
	boost_t -= delta

	# --- течія (рівень може дати потік під ногами): несе в підкаті, стрибати можна, зупинитися — ні
	var cur: float = main.current_at(self) if main.has_method("current_at") else 0.0
	if cur != 0.0 and on_floor and dash_t <= 0 and not jp:
		if slide_t <= 0.0:
			face = int(signf(cur))
			squash(Vector2(1.15, 0.88))
		slide_t = maxf(slide_t, 0.2)
	# --- підкат: «вниз» на бігу — ковзає вперед низько, під трубами й балками
	if down and on_floor and not crouching and slide_t <= 0 and roll_t <= 0 and form == "fox" and absf(velocity.x) > WALK * 1.1:
		slide_t = SLIDE_TIME
		velocity.x = signf(velocity.x) * maxf(absf(velocity.x), RUN * 1.15)
		squash(Vector2(1.2, 0.85))
		main.sfx("dash")
		main.burst(global_position, Color("6d6a8a"), 6, 40.0, 0.3, 20.0)
	if jp and slide_t > 0 and _can_stand():
		slide_t = 0.0   # стрибок прямо з підкату
		_set_crouch(false)
		down = false
	# --- присід: зменшуємо колізійну форму
	var want_crouch := (down and on_floor and dash_t <= 0) or slide_t > 0 or roll_t > 0
	if want_crouch and not crouching:
		_set_crouch(true)
	elif not want_crouch and crouching and _can_stand():
		_set_crouch(false)

	# --- ривок / перекат
	dash_cd -= delta
	if dashp and dash_cd <= 0:
		dash_t = DASH_TIME
		dash_cd = DASH_COOLDOWN
		var dd := dir if dir != 0 else face
		face = dd
		velocity = Vector2(dd * DASH_SPEED, 0)
		squash(Vector2(1.16, 0.9))
		main.sfx("dash")
		main.vfx.sparks(center(), 10, 80.0, Color.WHITE, color, 0.35, 0.0, PI * 0.6, PI if dd > 0 else 0.0)

	var max_speed: float = (CROUCH_SPEED if crouching else (RUN if run else WALK)) * (HARE_SPEED if form == "hare" else 1.0) * (main.speed_mult(self) if main.has_method("speed_mult") else 1.0)
	if dash_t > 0:
		dash_t -= delta
		velocity.y = 0
		if dash_t <= 0:   # кінець ухилу — гасимо інерцію, щоб не «вилітати»
			velocity.x = clampf(velocity.x, -WALK, WALK) * 0.35
		if Engine.get_physics_frames() % 2 == 0:
			trail.append({"p": global_position, "h": _rect.size.y, "t": 0.25})
	elif slide_t > 0 or roll_t > 0:
		if roll_t > 0:   # перекид: швидкість бігу зберігається
			roll_t -= delta
			velocity.x = face * maxf(absf(velocity.x), RUN * 0.9)
			_spin = face * TAU * (1.0 - maxf(roll_t, 0.0) / ROLL_TIME)
		elif cur != 0.0:  # течія: несе зі швидкістю потоку, «вліво/вправо» — гальмуєш або підганяєш
			slide_t -= delta
			velocity.x = move_toward(velocity.x, cur + dir * 60.0, 520.0 * delta)
			_spin = -face * 0.18
		else:            # підкат: тертя гасить швидкість
			slide_t -= delta
			velocity.x = move_toward(velocity.x, 0.0, 110.0 * delta)
			_spin = -face * 0.22
			if absf(velocity.x) < CROUCH_SPEED or not on_floor:
				slide_t = 0.0
			if Engine.get_physics_frames() % 4 == 0:
				main.burst(global_position + Vector2(face * 5, 0), Color("6d6a8a"), 1, 25.0, 0.25, 10.0)
		if slide_t <= 0 and roll_t <= 0:
			_spin = 0.0
	else:
		wall_lock -= delta
		if wall_lock <= 0 and launch_t <= 0:
			if on_floor or dir != 0:
				velocity.x = move_toward(velocity.x, dir * max_speed, (ACC_GROUND if on_floor else ACC_AIR) * delta)
			else:
				# у повітрі без натискань інерція зберігається (важливо для катапульт)
				velocity.x = move_toward(velocity.x, 0.0, 90.0 * delta)
		if dir != 0:
			face = dir

	# --- драбина: W/S — вгору/вниз, стрибок убік — зіскочити
	var lad = main.ladder_at(self) if main.has_method("ladder_at") else null
	ladder_cd -= delta
	if lad == null:
		if on_ladder and up:   # кінець драбини — підскок на уступ поруч (не назад у люк)
			velocity = Vector2((dir if dir != 0 else face) * WALK, -170.0 * gdir)
			ladder_cd = 0.4
		on_ladder = false
	elif not on_ladder and ladder_cd <= 0 and (up and not on_floor or down or (up and (not jh or absf(global_position.x - lad.get_center().x) < 6))):   # стік угору хапає драбину й із землі
		on_ladder = true
	if on_ladder:
		if jp and dir != 0:
			on_ladder = false
			ladder_cd = 0.4
			face = dir
			velocity = Vector2(dir * WALK, JUMP_V * 0.7 * gdir)
		else:
			var vy := (-1.0 if up else (1.0 if down else 0.0)) * CLIMB_LADDER
			velocity = Vector2(dir * 30.0, vy)
			global_position.x = move_toward(global_position.x, lad.get_center().x, 60.0 * delta)
			if on_floor and vy > 0:
				on_ladder = false
			move_and_slide()
			anim += delta * 0.6
			queue_redraw()
			return

	# --- перескок: дуга над перешкодою, швидкість бігу не втрачається
	if vault_t >= 0.0:
		vault_t += delta
		var kv := minf(1.0, vault_t / vault_dur)
		global_position = vault_from.lerp(vault_to, kv) + Vector2(0, -vault_arc * sin(kv * PI))
		velocity = Vector2(vault_vx, 0)
		_spin = face * 0.45 * sin(kv * PI)   # тіло лягає над перешкодою
		if kv >= 1.0:
			vault_t = -1.0
			_spin = 0.0
			squash(Vector2(1.1, 0.92))
			main.sfx("land")
		queue_redraw()
		return
	if on_floor and dir != 0 and form == "fox" and not crouching and dash_t <= 0 and absf(velocity.x) > WALK * 0.8 and gdir > 0:
		_try_vault(dir)
		if vault_t >= 0.0:
			queue_redraw()
			return

	# --- край: вис і підтягування (жовта фарба на маршруті позначає, за що можна вхопитись)
	regrab_cd -= delta
	if mantle_t >= 0.0:
		mantle_t += delta
		var k := minf(1.0, mantle_t / MANTLE_TIME)
		global_position = mantle_from.lerp(mantle_to, k) + Vector2(0, -6.0 * sin(k * PI))
		velocity = Vector2.ZERO
		if k >= 1.0:
			mantle_t = -1.0
		queue_redraw()
		return
	if hang_side != 0:
		hang_t += delta
		velocity = Vector2.ZERO
		wall = hang_side
		face = hang_side
		if down:
			hang_side = 0
			regrab_cd = 0.35
		elif jp and dir == -hang_side:
			velocity = Vector2(-hang_side * WALL_JUMP.x, WALL_JUMP.y)
			face = -hang_side
			hang_side = 0
			regrab_cd = 0.3
			wall_lock = 0.14
			main.sfx("walljump")
		elif hang_t > 0.08 and (jp or dir == hang_side):
			mantle_from = global_position
			mantle_to = Vector2(hang_corner.x + hang_side * (W / 2 + 2), hang_corner.y - 0.5)
			mantle_t = 0.0
			hang_side = 0
			main.sfx("land")
		queue_redraw()
		return
	if not on_floor and gdir > 0 and dir != 0 and regrab_cd <= 0 and velocity.y > -80 and not crouching and dash_t <= 0:
		_try_grab(dir)
		if hang_side != 0:
			queue_redraw()
			return

	# --- контакт зі стіною
	wall = 0
	if not on_floor:
		if test_move(global_transform, Vector2(-1, 0)):
			wall = -1
		elif test_move(global_transform, Vector2(1, 0)):
			wall = 1
		if wall != 0 and main.is_slick(global_position + Vector2(wall * (W / 2 + 1), -_rect.size.y / 2 * gdir)):
			wall = 0   # слизька стіна: не вчепитись, не лізти, не відштовхнутись

	# --- стрибки (буфер + «час койота»)
	if jp:
		jump_buf = 0.12
	else:
		jump_buf -= delta
	if on_floor:
		coyote = 0.09
		jumps = 0
		stamina = 1.0
	else:
		coyote -= delta
		if coyote <= 0 and jumps == 0:
			jumps = 1
	if jump_buf > 0 and not crouching:
		if coyote > 0:
			velocity.y = JUMP_V * gdir * (HARE_JUMP if form == "hare" else 1.0)
			coyote = 0
			jumps = 1
			jump_buf = 0
			squash(Vector2(0.88, 1.13))
			main.sfx("jump")
		elif wall != 0:
			velocity = Vector2(-wall * WALL_JUMP.x, WALL_JUMP.y * gdir)
			face = -wall
			wall_lock = 0.14
			jumps = 1
			jump_buf = 0
			dash_t = 0
			main.burst(global_position + Vector2(wall * W / 2, -9), Color("9aa4c4"), 6, 40.0, 0.3, 50.0)
			main.sfx("walljump")
		elif jumps < 2 and DOUBLE_JUMP:
			velocity.y = DOUBLE_JUMP_V * gdir * (HARE_JUMP if form == "hare" else 1.0)
			jumps = 2
			jump_buf = 0
			main.vfx.spawn("jump_ring", {"p": global_position, "col": color})
			main.vfx.sparks(global_position, 6, 50.0, Color.WHITE, color, 0.3, 0.0, PI * 0.8, PI * 0.5)
			squash(Vector2(0.9, 1.1))
			main.sfx("djump")

	if dash_t <= 0:
		velocity.y += GRAVITY * gdir * delta * (2.2 if (not jh and velocity.y * gdir < 0 and boost_t <= 0) else 1.0)

	# --- ковзання та лазіння по стіні
	if wall != 0 and dir == wall:
		if velocity.y * gdir > 0:
			velocity.y = minf(velocity.y * gdir, WALL_SLIDE_MAX) * gdir
		if run and stamina > 0:
			velocity.y = CLIMB_SPEED * gdir
			stamina -= delta * 0.9
	velocity.y = minf(velocity.y * gdir, MAX_FALL) * gdir

	var fall_speed := velocity.y * gdir
	move_and_slide()
	# штовхаємо квантові ядра
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other = col.get_collider()
		if other is QuantumCore and absf(col.get_normal().x) > 0.7 and dir != 0:
			other.push(dir * 70.0)
	if dash_t > 0 and is_on_wall():
		dash_t = 0
	if is_on_floor() and not on_floor and fall_speed > 120:
		var k := clampf((fall_speed - 120.0) / 300.0, 0.0, 1.0)   # що вище падав — то сильніше сплющує
		if fall_speed > 260 and dir != 0 and form == "fox" and slide_t <= 0:
			roll_t = ROLL_TIME   # з напрямком — перекид уперед замість присіду
			face = dir
			_set_crouch(true)
			main.sfx("dash")
		elif fall_speed > 260:
			_land_t = 0.32   # важке приземлення — анімація присіду
		squash(Vector2(1.0 + 0.2 * k, 1.0 - 0.18 * k))
	if is_on_floor() and not on_floor and fall_speed > 200:
		main.burst(global_position, Color("6d6a8a"), 6, 30.0, 0.3, 30.0)
		main.sfx("land")
		if fall_speed > 380:
			main.feedback(global_position, "small")
	anim += delta * absf(velocity.x) / 60.0
	if global_position.y > main.world_h + 30.0 or global_position.y < -40:
		kill(L.t("msg.fall"), true)
	queue_redraw()


## Шукає край перешкоди біля голови з боку side; верх має бути вільним, щоб стати.
func _try_grab(side: int) -> void:
	if main.has_method("no_grab") and main.no_grab(global_position):   # у люк/пролом падаєш, а не чіпляєшся за край
		return
	var p := global_position
	var head := p.y - STAND_H
	for r: Rect2 in main.solids_list:
		if r.position.y <= 20 or r.size.x < 14:
			continue
		var face_x := r.position.x if side > 0 else r.end.x
		if absf(face_x - (p.x + side * W / 2)) > 3.0:
			continue
		if r.position.y < head - 6 or r.position.y > head + 12:
			continue
		var stand := Rect2(face_x + (0.0 if side > 0 else -W - 4), r.position.y - STAND_H - 1, W + 4, STAND_H)
		if main.solids_list.any(func(o: Rect2): return o != r and o.intersects(stand)):
			continue
		hang_side = side
		hang_t = 0.0
		hang_corner = Vector2(face_x, r.position.y)
		global_position = Vector2(face_x - side * (W / 2 + 0.5), r.position.y + STAND_H - 3)
		velocity = Vector2.ZERO
		return


## Низька перешкода попереду (VAULT_MIN..VAULT_MAX над ступнями): вузька — перелітає на той бік,
## широка — заскакує нагору. Над нею має бути місце для пригнутого тіла.
func _try_vault(side: int) -> void:
	var p := global_position
	var solids: Array = main.solids_list
	for r: Rect2 in solids:
		var face_x := r.position.x if side > 0 else r.end.x
		var gap := (face_x - (p.x + side * W / 2)) * side
		if gap < -1.0 or gap > 7.0:
			continue
		var h := p.y - r.position.y
		if h < VAULT_MIN or h > VAULT_MAX or r.end.y < p.y - 2.0:
			continue
		var over := Rect2(minf(r.position.x, r.end.x), r.position.y - CROUCH_H - 2.0, r.size.x, CROUCH_H)
		if solids.any(func(o: Rect2): return o != r and o.intersects(over)):
			continue
		var far_x := r.end.x if side > 0 else r.position.x
		var land := Vector2(far_x + side * (W / 2 + 3), p.y)
		var land_box := Rect2(land.x - W / 2, land.y - STAND_H, W, STAND_H - 0.5)
		var ground := Rect2(land.x - 2, land.y + 0.5, 4, 2)
		var over_ok := r.size.x <= 34.0 \
			and not solids.any(func(o: Rect2): return o.intersects(land_box)) \
			and solids.any(func(o: Rect2): return o.intersects(ground))
		if over_ok:
			vault_to = land
			vault_arc = h + 5.0
		else:   # широка — заскок нагору, якщо там є де стати
			vault_to = Vector2(face_x + side * (W / 2 + 3), r.position.y)
			var top_box := Rect2(vault_to.x - W / 2, vault_to.y - STAND_H, W, STAND_H - 0.5)
			if solids.any(func(o: Rect2): return o.intersects(top_box)):
				continue
			vault_arc = 4.0
		vault_from = p
		vault_vx = side * maxf(absf(velocity.x), RUN * 0.9)
		vault_dur = clampf(absf(vault_to.x - p.x) / absf(vault_vx), 0.2, 0.42)
		vault_t = 0.0
		face = side
		squash(Vector2(0.9, 1.1))
		main.sfx("jump")
		return


## Миттєво деформувати спрайт; пружина сама поверне до норми з легким перельотом.
func squash(s: Vector2) -> void:
	sq = s
	_sq_v = Vector2.ZERO


func _update_form_wheel(delta: float, dir: int, run: bool) -> void:
	if wheel_open:
		if main.just(pid, "left"):
			wheel_sel = (wheel_sel + FORMS.size() - 1) % FORMS.size()
			main.sfx("tick")
		if main.just(pid, "right"):
			wheel_sel = (wheel_sel + 1) % FORMS.size()
			main.sfx("tick")
		if not main.held(pid, "run"):
			wheel_open = false
			_wheel_t = 0.0
			set_form(FORMS[wheel_sel])
		return
	if run and dir == 0 and is_on_floor() and not crouching and not frozen:
		_wheel_t += delta
		if _wheel_t >= FORM_HOLD:
			wheel_open = true
			wheel_sel = FORMS.find(form)
			main.sfx("menu")
	else:
		_wheel_t = 0.0


func set_form(f: String) -> void:
	if f == form:
		return
	if f == "fox" and not _can_stand():
		main.msg(L.t("form.no_room"), U.DIM, 1.5)   # над зайцем низько — лисом не вміститися
		return
	form = f
	_set_crouch(false)
	main.burst(center(), Color("e8e4dc") if f == "hare" else Color("ff8a3a"), 22, 110.0, 0.5, 40.0)
	main.feedback(center(), "small")
	squash(Vector2(0.75, 1.3))
	main.sfx("phase")
	main.msg(L.t("form." + f), Color("e8e4dc") if f == "hare" else Color("ff9a4a"), 1.5)


func _set_crouch(v: bool) -> void:
	crouching = v
	var h := HARE_H if form == "hare" else (CROUCH_H if v else STAND_H)
	_rect.size.y = h
	_shape.position.y = -h / 2 * gdir


func _can_stand() -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var s := RectangleShape2D.new()
	s.size = Vector2(W - 1, STAND_H)
	q.shape = s
	q.transform = Transform2D(0, global_position + Vector2(0, (-STAND_H / 2 - 0.5) * gdir))
	q.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## force — смерть, від якої захист не рятує (випав за межі світу).
func kill(reason := "", force := false) -> void:
	if dead_t > 0 or shifting or diving:
		return
	if spawn_t > 0 and not force:
		return
	main.burst(center(), color, 30, 120.0, 0.8, 100.0)
	main.feedback(center(), "large", color)
	main.on_player_killed(self, reason)
	dead_t = 1.1
	pending.clear()
	velocity = Vector2.ZERO
	_light.visible = false
	_shape.set_deferred("disabled", true)


# ---------------------------------------------------------------- SHIFT
func start_shift(c, from_end: int) -> void:
	shifting = true
	shift_cable = c
	shift_dir = 1 if from_end == 0 else -1
	shift_d = 0.0 if from_end == 0 else c.length
	shift_trail.clear()
	velocity = Vector2.ZERO
	dash_t = 0
	_set_crouch(false)
	_set_gravity(1)
	_shape.set_deferred("disabled", true)
	main.burst(center(), Color("ffcf6b"), 24, 110.0, 0.5, 0.0)
	main.sfx("surge_in")
	main.on_shift(self)


func _shift_step(delta: float) -> void:
	var c = shift_cable
	shift_d += shift_dir * c.SPEED * delta
	c.busy = 1.0
	var done: bool = shift_d <= 0.0 or shift_d >= c.length
	global_position = c.point_at(shift_d)
	shift_trail.push_front(global_position)
	if shift_trail.size() > 14:
		shift_trail.pop_back()
	if Engine.get_physics_frames() % 3 == 0:
		main.burst(global_position, Color("ffcf6b") if randf() < 0.5 else U.C1, 2, 30.0, 0.3, 0.0)
	if done:
		_end_shift()
	queue_redraw()


func _end_shift() -> void:
	var c = shift_cable
	var s: Vector2 = c.socket_pos(1 if shift_dir > 0 else 0)
	shifting = false
	shift_cable = null
	shift_trail.clear()
	global_position = s + Vector2(0, 5)        # гніздо стоїть над підлогою — виходимо на неї
	velocity = Vector2(0, -150)
	spawn_t = maxf(spawn_t, 0.35)
	_shape.set_deferred("disabled", false)
	main.burst(center(), U.C1, 28, 120.0, 0.5, 0.0)
	main.sfx("surge_out")


## GridDive: тіло розчиняється в гнізді; після — виходить з нього.
func set_diving(on: bool) -> void:
	diving = on
	velocity = Vector2.ZERO
	_shape.set_deferred("disabled", on)
	_light.visible = not on
	if not on:
		spawn_t = maxf(spawn_t, 0.6)
		velocity = Vector2(0, -140)
		main.burst(center(), U.C1, 28, 120.0, 0.5, 0.0)


func revive(pos: Vector2) -> void:
	_set_gravity(1)
	global_position = pos
	velocity = Vector2.ZERO
	hang_side = 0
	mantle_t = -1.0
	spawn_t = SPAWN_GRACE
	vault_t = -1.0
	slide_t = 0.0
	roll_t = 0.0
	_spin = 0.0
	hp = MAX_HP
	hurt_t = 0.0
	_set_crouch(false)
	_light.visible = true
	_shape.set_deferred("disabled", false)
	main.burst(center(), color, 20, 60.0, 0.5, 0.0)


func knockback(v: Vector2) -> void:
	velocity = v
	dash_t = 0
	wall_lock = 0.25


# ---------------------------------------------------------------- процедурний піксель-арт (заглушка під спрайти)
## Малюємо дзеркально відносно напрямку погляду: x > 0 — «вперед».
var _f := 1


func _p(x: float, y: float, w: float, h: float, c: Color) -> void:
	var rx := x if _f > 0 else -x - w
	draw_rect(Rect2(round(rx), round(y), round(w), round(h)), c)


func _draw() -> void:
	if dead_t > 0:
		return
	if shifting:
		_draw_surge()
		return
	if diving:
		return
	# мигання під час захисту після відродження
	modulate.a = 0.35 if spawn_t > 0 and fmod(spawn_t, 0.16) < 0.08 else 1.0
	_f = face
	if gdir < 0:   # гравітація вгору — малюємо догори ногами
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, -1))
	for t in trail:
		var lp: Vector2 = t.p - global_position
		draw_rect(Rect2(lp.x - 4, lp.y - t.h + 2, 8, t.h - 2), Color(Color("e8e4dc") if form == "hare" else color, t.t * 1.6))
	# тінь на підлозі
	if on_floor():
		draw_rect(Rect2(-6, -1, 12, 1), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(-4, 0, 8, 1), Color(0, 0, 0, 0.3))
	if wheel_open:
		_draw_wheel()
	if form == "hare" and _hare_ok():
		_draw_hare()
		return
	if _sprite_ok():
		_draw_sprite()
		return
	if dash_t > 0 and on_floor():
		_draw_roll()
		return
	var tt := Time.get_ticks_msec() / 1000.0
	var moving := absf(velocity.x) > 8 and on_floor()
	var ph := anim * 6.5
	var stride := (3.0 if absf(velocity.x) > 100 else 2.0) if moving else 0.0
	var s1 := sin(ph) * stride
	var bob := (absf(sin(ph)) * 1.0) if moving else (sin(tt * 2.2) * 0.5 + 0.5) * 0.6
	var cr := 7.0 if crouching else 0.0
	var air := not on_floor()
	var wall_pose := air and wall != 0 and wall == face
	_draw_pointer(s1, bob, cr, air, wall_pose, tt)


func _legs(s1: float, cr: float, air: bool, pants: Color, boot: Color, sole: Color) -> void:
	if crouching:
		_p(-4, -5, 3, 3, pants); _p(1, -4, 4, 2, pants)
		_p(-5, -2, 4, 2, boot); _p(2, -2, 4, 2, boot)
		_p(-5, -1, 4, 1, sole); _p(2, -1, 4, 1, sole)
		return
	if air:
		_p(-3, -10, 2, 6, pants); _p(1, -10, 2, 4, pants); _p(2, -7, 2, 3, pants)
		_p(-4, -4, 3, 2, boot); _p(2, -5, 3, 2, boot)
		return
	var a := s1
	var b := -s1
	_p(-3 + a, -10, 2, 8, pants)
	_p(1 + b, -10, 2, 8, pants)
	_p(-4 + a, -2, 4, 2, boot)
	_p(0 + b, -2, 4, 2, boot)
	_p(-4 + a, -1, 4, 1, sole)
	_p(0 + b, -1, 4, 1, sole)


## Піксельний спрайт за сіткою символів: кожен символ — колір з палітри, «.» — прозоро.
## (x0, y0) — лівий верхній кут сітки у локальних координатах (x — «вперед»).
func _grid(x0: float, y0: float, rows: Array, pal: Dictionary) -> void:
	for j in rows.size():
		var row: String = rows[j]
		var i := 0
		while i < row.length():
			var ch := row[i]
			if ch == "." or not pal.has(ch):
				i += 1
				continue
			var n := 1         # зливаємо однакові сусідні пікселі в один прямокутник
			while i + n < row.length() and row[i + n] == ch:
				n += 1
			_p(x0 + i, y0 + j, n, 1, pal[ch])
			i += n


## Палітра Рейна — з концепт-арту (art/busts/rein.png).
const REIN_PAL := {
	"K": Color("140a0a"),   # контур
	"O": Color("d65a1e"),   # руде хутро
	"o": Color("8e3412"),   # тінь хутра
	"H": Color("f5923a"),   # відблиск чуба
	"W": Color("f2e6d6"),   # біла морда / груди
	"w": Color("bfa996"),   # тінь білого
	"P": Color("e9b9a0"),   # всередині вуха
	"A": Color("ffb428"),   # бурштинове око
	"S": Color("c23a16"),   # шарф
	"s": Color("7e2210"),   # тінь шарфа
	"J": Color("21505e"),   # куртка
	"j": Color("123440"),   # тінь куртки
	"C": Color("46eaf6"),   # світловідбивна смуга
	"T": Color("3a3a44"),   # футболка
	"B": Color("4e3620"),   # ремінь сумки
	"b": Color("b08a4a"),   # пряжка
	"G": Color("18141a"),   # рукавичка
	"c": Color("d4843e"),   # мідні витки
}

## Голова (піксель = 0.5 одиниці). Лис дивиться праворуч.
const REIN_HEAD := [
	"....KK.......KK...",
	"...KoOK.....KOOK..",
	"...KoPOK...KOPPOK.",
	"..KoOPPOKKKOOPPOK.",
	"..KOOOPOHHHOOPOOK.",
	".KHOOOOHHHHHOOOOK.",
	"KHOHOOOOOHOOOOOOK.",
	".KOOOOOOOOOOKKOOOK",
	".KOOOOOOOOOWAKOOOK",
	"..KOOOOOOOWWAWWWWKK",
	"..KOOOOOOWWWWWWWWWK",
	"..KoOOOOWWWWWWWWKKK",
	"...KoOOWWWWWwwwK..",
	"....KoOWWWWWwKK...",
	".....KKWWWWwK.....",
	".......KKKKK......",
]

## Хвіст (піксель = 0.5): білий кінчик позаду.
const REIN_TAIL := [
	"..KKKK........",
	".KOHOOKK......",
	"KWWOOOOOKK....",
	"KWWWOOOOOOKK..",
	"KWWWOOOOOOOoK.",
	".KWWOOOOOOooK.",
	"..KKKOOOooKK..",
	".....KKKKK....",
]

## Тулуб: шарф на шиї, куртка зі смугою, футболка, ремінь сумки, звисаючий кінець шарфа.
const REIN_TORSO := [
	"..KKKKKKKKKKKK..",
	".KsSSSSSSSSSSsK.",
	".KSSSSSSSSSSSSK.",
	"KJJKsSSSSSSsKJJK",
	"KJJJJWWSSTTJJJJK",
	"KJJJJTTSSTTJJJJK",
	"KCCJJTTSsTTJJJJK",
	"KCCJBBTSsTTJJJJK",
	"KJJJJBBSsTTJJJJK",
	"KJJJJTbBsTTJJJJK",
	"KJJJJTTBBTTJJJJK",
	"KjJJJTTTBBTJJJjK",
	"KjjjjjjjjjjjjjjK",
	".KKKKKKKKKKKKKK.",
]


## Піксель у піводиниці (детальніший за світ), з дзеркаленням за напрямком погляду.
func _q(x: float, y: float, w: float, h: float, c: Color) -> void:
	var rx := x if _f > 0 else -x - w
	draw_rect(Rect2(snappedf(rx, 0.5), snappedf(y, 0.5), w, h), c)


## Прямокутник із темним контуром 0.5.
func _qo(x: float, y: float, w: float, h: float, c: Color) -> void:
	_q(x - 0.5, y - 0.5, w + 1.0, h + 1.0, REIN_PAL.K)
	_q(x, y, w, h, c)


func _grid2(x0: float, y0: float, rows: Array, pal: Dictionary) -> void:
	for j in rows.size():
		var row: String = rows[j]
		var i := 0
		while i < row.length():
			var ch := row[i]
			if ch == "." or not pal.has(ch):
				i += 1
				continue
			var n := 1
			while i + n < row.length() and row[i + n] == ch:
				n += 1
			_q(x0 + i * 0.5, y0 + j * 0.5, n * 0.5, 0.5, pal[ch])
			i += n


func _rein_legs(s1: float, air: bool, y0: float) -> void:
	var pants := Color("2a2a34")
	var pants_dk := Color("1c1c24")
	var boot := Color("3a2618")
	var sole := Color(U.C1, 0.7)
	if crouching:
		_qo(-4, -5 + y0 * 0, 3, 3, pants); _qo(1, -4, 4, 2, pants)
		_qo(-5, -2, 4, 2, boot); _qo(2, -2, 4, 2, boot)
		return
	if air:
		_qo(-3, -10, 2, 6, pants_dk); _qo(1, -10, 2, 4, pants); _qo(2, -7, 2, 3, pants)
		_qo(-4, -4, 3, 2, boot); _qo(2, -5, 3, 2, boot)
		return
	var a := s1
	var b := -s1
	_qo(-3 + a, -10, 2, 8, pants_dk)
	_qo(1 + b, -10, 2, 8, pants)
	_qo(-4 + a, -2.5, 4, 2.5, boot)
	_qo(0 + b, -2.5, 4, 2.5, boot)
	_q(-4 + a, -0.5, 4, 0.5, sole)
	_q(0 + b, -0.5, 4, 0.5, sole)


## РЕЙН — лис-перевертень, як на концепт-арті (подвійна деталізація + контур).
func _draw_pointer(s1: float, bob: float, cr: float, air: bool, wall_pose: bool, tt: float) -> void:
	var pal := REIN_PAL
	var y0 := -bob + cr
	var moving := absf(velocity.x) > 8
	# --- хвіст: пухнастий, гойдається, у стрибку піднімається
	var sway := sin(tt * 4.0 + anim * 3.0) * 1.0 + clampf(absf(velocity.x) / 70.0, 0.0, 2.5)
	var lift := clampf(-velocity.y / 110.0, -2.5, 2.5) if air else 0.0
	_qo(-6, -12.5 + y0, 3, 2.5, pal.o)                              # корінь хвоста
	_grid2(-11 - sway * 0.8, -16 + y0 - lift * 0.8, REIN_TAIL, pal)
	# --- довгий рваний шарф позаду (під тулубом)
	var wind := 1.6 + clampf(absf(velocity.x) / 45.0, 0.0, 3.5) + (1.5 if air else 0.0)
	for i in 6:
		var wy := sin(tt * 9.0 - i * 1.1) * (0.4 + i * 0.35)
		var seg := 2.5 if i < 4 else 1.5
		_qo(-3.5 - i * wind * 0.8, -17.5 + y0 + wy + i * 0.5, seg, 1.0, pal.S if i % 2 == 0 else pal.s)
	# --- ноги
	_rein_legs(s1, air, y0)
	# --- задня рука
	var arm := -s1 * 0.8
	_qo(-4 + arm, -16 + y0, 2, 5.5, pal.j)
	_q(-4 + arm, -14.5 + y0, 2, 1, Color(pal.C, 0.55))
	_q(-4 + arm, -11 + y0, 2, 1.5, pal.G)
	# --- тулуб і голова
	_grid2(-4, -18 + y0, REIN_TORSO, pal)
	_grid2(-4.5, -25.5 + y0, REIN_HEAD, pal)
	if fmod(tt, 3.7) < 0.12:   # кліпає
		_q(1.5, -21.5 + y0, 1.5, 0.5, pal.O)
	# --- передня рука: рукав зі смугою, чорна рукавичка з мідними витками
	var hx := 1.0 + s1 * 0.8
	var hy := -16.0
	if wall_pose:
		hx = 3.0
		hy = -20.0
	elif air:
		hx = 2.5
		hy = -18.5
	_qo(hx, hy + y0, 2.5, 5, pal.J)
	_q(hx, hy + 1.5 + y0, 2.5, 1, pal.C)
	_qo(hx, hy + 5 + y0, 2.5, 2, pal.G)
	_q(hx + 0.5, hy + 5.5 + y0, 1.5, 0.5, pal.c)
	_q(hx + 0.5, hy + 6.5 + y0, 1.5, 0.5, pal.c)
	# іскри благодаті довкола рукавички (частіше, коли біжить)
	if int(tt * 12.0) % (3 if moving else 6) == 0:
		var sp := Vector2(hx + 3.0, hy + 4.5 + sin(tt * 30.0) * 1.5)
		_q(sp.x, sp.y + y0, 1, 0.5, Color("f4ff7a"))
		_q(sp.x + 0.5, sp.y - 0.5 + y0, 0.5, 1.5, Color("f4ff7a"))
		_q(hx - 1.0, hy + 7.5 + y0, 0.5, 0.5, Color(U.C1, 0.9))


## SHIFT: лис зі світла, що мчить кабелем, і хвіст-блискавка.
func _draw_surge() -> void:
	modulate.a = 1.0
	var t := Time.get_ticks_msec() / 1000.0
	var gold := Color("ffcf6b")
	var n := shift_trail.size()
	for i in range(n - 1):
		var a: Vector2 = shift_trail[i] - global_position
		var b: Vector2 = shift_trail[i + 1] - global_position
		var k := 1.0 - float(i) / n
		draw_line(a, b, Color(U.C1, k * 0.8), 1.0 + k * 3.0)
		draw_line(a + Vector2(0, sin(t * 40 + i) * 1.5), b, Color(gold, k * 0.7), 1.0)
	draw_circle(Vector2.ZERO, 7.0, Color(U.C1, 0.18))
	draw_circle(Vector2.ZERO, 4.0, Color(gold, 0.45))
	# голова лиса: вуха + морда
	var f := -1.0 if shift_dir < 0 else 1.0
	# віддзеркалюємо ВСЮ фігуру (раніше лише кінчик морди — контур перехрещувався при русі «назад»,
	# і Godot сипав «Invalid polygon data, triangulation failed»)
	var head := PackedVector2Array()
	for v in [Vector2(-3, -1), Vector2(-3, -6), Vector2(-1, -3), Vector2(1, -3), Vector2(3, -6), Vector2(3, -1), Vector2(5, 1), Vector2(0, 3)]:
		head.append(Vector2(v.x * f, v.y))
	draw_colored_polygon(head, Color(1, 0.97, 0.85, 0.95))
	draw_circle(Vector2(1.5 * f, -1), 0.8, U.C1)


func _draw_roll() -> void:
	var c := Color("e07a32")
	var a := Time.get_ticks_msec() / 60.0
	draw_circle(Vector2(0, -6), 6, c)
	draw_arc(Vector2(0, -6), 6, a, a + 2.0, 12, color, 1.5)
	draw_rect(Rect2(-6, -1, 12, 1), Color(0, 0, 0, 0.4))


# ---------------------------------------------------------------- спрайти героїв (ШІ-арт, tools/sprite_slice.py)
## Стрічки кадрів art/sprites/<герой>/<анім>.png. Спрайт у 2× щільності світу (як 3D-арт),
## тому малюється з масштабом SPRITE_K. Немає файлів — лишається процедурний малюнок.
const SPRITES := {
	# Рейн — класичні кадри; біг: 12 намальованих + проміжні (tools/sprite_tween.py) = 48
	1: {"dir": "rein", "anims": {"idle": 4, "run": 48, "jump": 4, "misc": 4, "attack": 9}},
}
const SPRITE_K := 0.5
const RUN_STRIDE := 75.0   # світових px шляху на повний цикл (два кроки): бігом ≈1.9 циклу/с, кроком ≈1.1 — спокійно, без метушні
var _spr_tex := {}
const BLEND_TIME := 0.09      # перехід між станами (спокій → біг → стрибок): попередній кадр плавно гасне
var _cur := ["idle", 0]
var _prev := ["idle", 0]
var _blend := 0.0
var _run_t := 0.0


func _sprite_ok() -> bool:
	if _spr_tex.is_empty():
		var cfg: Dictionary = SPRITES[pid]
		for a in cfg.anims:
			var path := "res://art/sprites/%s/%s.png" % [cfg.dir, a]
			if not ResourceLoader.exists(path):
				_spr_tex = {"_none": true}
				return false
			_spr_tex[a] = load(path)
			var npath := "res://art/sprites/%s/%s_n.png" % [cfg.dir, a]
			if ResourceLoader.exists(npath):   # normal map: ліхтарі й неон (PointLight2D) освітлюють об'єм героя
				var ct := CanvasTexture.new()
				ct.diffuse_texture = _spr_tex[a]
				ct.normal_texture = load(npath)
				_spr_tex[a] = ct
	return not _spr_tex.has("_none")


func _draw_sprite() -> void:
	var tt := Time.get_ticks_msec() / 1000.0
	var a := "idle"
	var i := int(tt * 5.0) % int(SPRITES[pid].anims.idle)
	if vault_t >= 0.0:
		a = "jump"; i = 1
	elif roll_t > 0 or slide_t > 0:
		a = "misc"; i = 0
	elif dash_t > 0:
		a = "misc"; i = 1
	elif crouching:
		a = "misc"; i = 0
	elif not on_floor():
		if wall != 0 and wall == face:
			a = "misc"; i = 2
		else:
			# кадр стрибка — за вертикальною швидкістю: відрив → політ угору → вершина → падіння
			var vy := velocity.y * gdir
			a = "jump"; i = 0 if vy < -200 else (1 if vy < -50 else (2 if vy < 120 else 3))
	elif absf(velocity.x) > 8:
		# кадр прив'язаний до пройденого шляху: повний цикл (два кроки) = RUN_STRIDE px — ноги не ковзають
		var nr: int = SPRITES[pid].anims.run
		var ph := anim * 60.0 / RUN_STRIDE * nr
		a = "run"; i = int(ph) % nr
		_run_t = ph - floorf(ph)   # частка до наступного кадру — для плавного перетікання
	var lunge := 0.0
	if attacking() and vault_t < 0.0 and roll_t <= 0 and slide_t <= 0 and dash_t <= 0:
		# удар: замах → кадр удару (тримається ATK_STRIKE) → повернення; тіло підається вперед і плавно назад
		var cur: Dictionary = ATK[atk_step]
		a = "attack"
		if atk_t < cur.hit:
			i = atk_step * 3
			lunge = -1.0
		elif atk_t < cur.hit + ATK_STRIKE:
			i = atk_step * 3 + 1
			lunge = cur.lunge
		else:
			i = atk_step * 3 + 2
			lunge = cur.lunge * (1.0 - (atk_t - cur.hit - ATK_STRIKE) / (cur.dur - cur.hit - ATK_STRIKE))
	var breathe := 1.0
	if a == "idle":
		# спокій: ОДНА поза + плавне дихання (ШІ-кадри спокою різні між собою — тіло «їздило»)
		i = 0
		breathe = 1.0 + 0.022 * (0.5 + 0.5 * sin(tt * 2.4 + pid))
	if a != _cur[0]:   # змінився стан — запам'ятати попередній кадр для плавного переходу
		_prev = _cur.duplicate()
		_blend = 1.0
	_cur = [a, i]
	var tint := Color(1, 0.45, 0.45) if hurt_t > HURT_GRACE - 0.18 else Color.WHITE   # спалах від удару
	if form == "hare" and tint == Color.WHITE:
		tint = Color(1.0, 0.93, 0.86)   # заєць: світліше, сіро-біле хутро
	if form == "hare" and absf(velocity.x) > RUN * 1.1 and Engine.get_frames_drawn() % 3 == 0:
		trail.append({"p": global_position, "h": _rect.size.y, "t": 0.18})   # слід швидкості
	var piv := Vector2(0, -_rect.size.y * 0.5)   # оберт (перекид/підкат/перескок) — навколо центру тіла
	draw_set_transform_matrix(Transform2D(0.0, piv) * Transform2D(_spin, Vector2.ZERO) * Transform2D(0.0, -piv) \
		* Transform2D(0.0, Vector2(face * sq.x, (-1.0 if gdir < 0 else 1.0) * breathe * sq.y), 0.0, Vector2(lunge * face, 0)))   # точка опори — ступні
	if _blend > 0.0:   # попередній стан гасне під новим — перехід без ривка
		_frame(_prev[0], _prev[1], Color(tint, _blend * 0.6))
	_frame(a, i, tint)
	if form == "hare":   # довгі заячі вуха над головою
		var hy := -float(_spr_tex[a].get_height()) * SPRITE_K + 1.0
		for k in 2:
			var ex := 1.0 + k * 2.5
			var tilt := -2.0 if a == "run" else 0.0
			draw_colored_polygon(PackedVector2Array([Vector2(ex, hy + 2), Vector2(ex + 1.6, hy + 2), Vector2(ex + 1.2 + tilt, hy - 8), Vector2(ex + tilt, hy - 8.5)]), Color("d8d0c4"))
			draw_rect(Rect2(ex + 0.5 + tilt * 0.5, hy - 5, 0.7, 5), Color("e8a8a0"))
	if a == "run":   # біг: наступний кадр проступає поступово — рух ніг без ривків між кадрами
		_frame(a, (i + 1) % int(SPRITES[pid].anims.run), Color(tint, smoothstep(0.0, 1.0, _run_t)))
	draw_set_transform(Vector2.ZERO)


## Запечений 3D-герой: стан → анімація. Ходьба/біг/крадькома — кадр за пройденим шляхом (ноги не ковзають),
## спокій — за часом, удар/приземлення/підтягування — за таймером дії.
var _land_t := 0.0
var _punch_anim := 0.0
const WALK_STRIDE := 64.0
const RUN_CYCLE := 92.0
const SNEAK_STRIDE := 40.0


var _hare_tex := {}
# живий шарф зайця: ланцюжок точок (Verlet) — звисає під вагою й летить позаду на бігу
const SCARF_N := 7
const SCARF_SEG := 2.75
var _scarf := PackedVector2Array()
var _scarf_prev := PackedVector2Array()


func _scarf_anchor() -> Vector2:
	return global_position + Vector2(1.8 * face, -7.8 * gdir)   # шия біля голови


func _update_scarf(_delta: float) -> void:
	# кероване звисання: від шиї вниз-назад; на бігу відхиляється назад, хвиля біжить до кінчика
	var a := _scarf_anchor()
	_scarf.resize(SCARF_N)
	var t := Time.get_ticks_msec() / 1000.0
	var spd := clampf(absf(velocity.x) / 220.0, 0.0, 1.0)
	var lift := clampf(-velocity.y * gdir / 300.0, -0.6, 0.6)   # у стрибку кінчик трохи піднімається/опускається
	var p := a
	_scarf[0] = a
	for i in range(1, SCARF_N):
		var k := float(i) / (SCARF_N - 1)
		var base := lerpf(deg_to_rad(80.0), deg_to_rad(165.0), spd)   # 90° — прямо вниз, 180° — прямо назад
		var wave := sin(t * (6.0 + 8.0 * spd) - i * 0.9) * (0.12 + 0.28 * spd) * k
		var ang := base + wave - lift * k
		var dir := Vector2(cos(ang) * face, sin(ang) * gdir)   # cos(>90°) < 0 → назад від напрямку погляду
		p += Vector2(-absf(dir.x) * face if ang > PI * 0.5 else dir.x, dir.y) * SCARF_SEG
		_scarf[i] = p


func _draw_scarf() -> void:
	if _scarf.size() != SCARF_N:
		return
	var pts := PackedVector2Array()
	for p in _scarf:
		pts.append(p - global_position)
	draw_polyline(pts, Color("c4342a"), 1.6)
	draw_polyline(pts.slice(SCARF_N - 3), Color("82201c"), 1.2)   # темніший кінчик


func _hare_ok() -> bool:
	if _hare_tex.is_empty():
		for a in ["idle", "run", "jump"]:
			var path := "res://art/sprites/hare/%s.png" % a
			if not ResourceLoader.exists(path):
				_hare_tex = {"_none": true}
				return false
			_hare_tex[a] = load(path)
	return not _hare_tex.has("_none")


## Заєць: галоп за пройденим шляхом, стрибок за вертикальною швидкістю, у спокої — смикає вухами.
func _draw_hare() -> void:
	var a := "idle"
	var n := 4
	var i := int(Time.get_ticks_msec() / 1000.0 * 3.0) % 4
	if not on_floor():
		a = "jump"; n = 2; i = 0 if velocity.y * gdir < 0 else 1
	elif absf(velocity.x) > 8:
		a = "run"; n = 8; i = int(anim * 60.0 / HARE_STRIDE * 8.0) % 8
	var tex: Texture2D = _hare_tex[a]
	var fw := float(tex.get_width()) / n
	var fh := float(tex.get_height())
	var tint := Color(1, 0.45, 0.45) if hurt_t > HURT_GRACE - 0.18 else Color.WHITE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(face * sq.x, (-1.0 if gdir < 0 else 1.0) * sq.y))
	draw_set_transform(Vector2.ZERO)
	_draw_scarf()   # шарф — позаду зайця
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(face * sq.x, (-1.0 if gdir < 0 else 1.0) * sq.y))
	draw_texture_rect_region(tex, Rect2(-fw * HARE_SCALE * 0.5 - 4.0 * HARE_SCALE, -30.0 * HARE_SCALE, fw * HARE_SCALE, fh * HARE_SCALE), Rect2(i * fw, 0, fw, fh), tint)   # земля в кадрі — y=30
	draw_set_transform(Vector2.ZERO)


func _draw_wheel() -> void:
	var y := -40.0
	U.r(self, -34, y - 7, 68, 14, Color(0.02, 0.03, 0.05, 0.8))
	for k in FORMS.size():
		var x := -17.0 + k * 34.0
		var on := k == wheel_sel
		if on:
			U.r(self, x - 15, y - 6, 30, 12, Color(1, 0.85, 0.5, 0.25))
		U.text(self, Vector2(x, y), L.t("form." + FORMS[k]), 4.0, Color("ffe6a0") if on else U.DIM)


func _frame(a: String, i: int, col: Color) -> void:
	var tex: Texture2D = _spr_tex[a]
	var n: int = SPRITES[pid].anims[a]
	var fw := float(tex.get_width()) / n
	var fh := float(tex.get_height())
	i = clampi(i, 0, n - 1)
	draw_texture_rect_region(tex, Rect2(-fw * SPRITE_K / 2.0, -fh * SPRITE_K + 0.5, fw * SPRITE_K, fh * SPRITE_K), Rect2(i * fw, 0, fw, fh), col)
