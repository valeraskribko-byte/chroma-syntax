extends Node
## CHROMA-SYNTAX · Рівень 01 «Точка входу».
## Збирає рівень у коді (щоб партнер-художник міг потім замінити заглушки на сцени/спрайти),
## керує кооп-камерою з динамічним розділенням екрана, логікою «синтаксису» та HUD.

const VW := 480.0
const VH := 270.0
const CAM_BOTTOM := 252.0      # нижня межа камери (трохи асфальту під ногами)
var cam_zoom := 1.6            # наскільки камера ближче за «весь рівень у кадрі» (Settings.cam_zoom)

const OPTS := {
	1: [{"t": "ADDR_LINK", "k": "link"}, {"t": "UNLINK", "k": "unlink"}, {"t": "VECTOR", "k": "lock"}],
	2: [{"t": "<< 1", "k": "shl", "n": 1}, {"t": "<< 2", "k": "shl", "n": 2}, {"t": "<< 5", "k": "shl", "n": 5},
		{"t": ">> 1", "k": "shr", "n": 1}, {"t": "NOT", "k": "lock"}],
}
const AMBIENT := Color(0.29, 0.31, 0.45)
const RES3D := 2.0   # пікселів арту 3D-сцени на світовий піксель (≈640×360)
const PIX_BLOCK := 2  # 3D рендериться ще в PIX_BLOCK× більшій роздільності й пікселізується з урахуванням глибини (outline3d.gdshader)
var world: Node2D
var canvas_mod: CanvasModulate
var svcs: Array[SubViewportContainer] = []
var svs: Array[SubViewport] = []
var cams: Array[Camera2D] = []
var bg_layers: Array[CanvasLayer] = []
var fg_layers: Array[CanvasLayer] = []
var backdrops: Array[Backdrop] = []
var foregrounds: Array[Foreground] = []
var post_mat: ShaderMaterial
var redraw_nodes: Array[CanvasItem] = []
var view_w := [VW, 0.0]

var players: Array[Player] = []
var gens: Array[Generator] = []
var doors: Array[Door] = []
var reflectors: Array[Reflector] = []
var lasers: Array[Hazard] = []
var debris: DebrisWall
var debris_alive := true
var conduits := []
var links := []
var menus := {}
var exit_rect := Rect2(1822, 168, 44, 62)
var walk_exit := false   # вихід без дверей — край локації, герой просто йде далі
const TRANS_T := 0.45     # перехід у наступний рівень розділу: затемнення, поки герой іде далі
var _trans := -1.0
var _fade := 0.0
var checkpoints := [Vector2(35, 230), Vector2(655, 230), Vector2(1241, 230)]
var lamp_lights: Array[PointLight2D] = []
var exit_light: PointLight2D

var started := false
var won := false
var run_time := 0.0
var exceptions := 0
var _obj_last := ""
var _obj_t := 0.0
var zone := 1
var zone_card := 0.0
var blackout := 0.0
var crawlers := []
var shake := 0.0          # «травма» 0..1: удари додають, згасає сама; зсув камери = травма²
var _shake_t := 0.0
var _hs_id := 0
var flash_w := 0.0
var particles := []
var rings := []
var popups := []
var msgs := []
var banner := {}

var dust := []
var director: Director
var vfx: Vfx
var surge_at := {}        # gen id -> час старту імпульсу енергії по променю
var gaps := []
var solids_list := []
var slick_rects := []   # стіни, по яких не можна лізти й відштовхуватись (рівень задає «slick»)
var lamps_list := []
var neon_list := []
# ---- поточний рівень (scripts/levels/level_NN.gd)
var level
var info := {}
var zones_list := []
var _term_closed_frame := -1
var _win_t := 0.0
const WIN_AUTO := 3.0   # с на екрані «РОЗДІЛ ПРОЙДЕНО» до автопереходу   # кадр, коли закрився термінал (та сама клавіша не діє двічі)
var scenes := []         # [[x0, тип сцени], ...] — див. scene_name
var districts := []      # район кожної зони (рівень задає «districts»): житловий/ринок/підстанція/склади
var covers := []
var unlock_vector := false
var unlock_not := false
var exit_is_open := false
var vpads: Array = []
var phases: Array = []
var gfields: Array = []
var cores: Array = []
var plates: Array = []
var pistons: Array = []
var consoles: Array = []
var scanners: Array = []
var cables: Array = []        # кабелі благодаті для SHIFT (Рейн)
var shift_count := 0
var story: Story
var dive: GridDive            # «пірнання в мережу» (Рейн лагодить обрив усередині кабелю)
var story_enabled := false
var saved_time := 0.0         # run_time на момент останнього збереження
var _saved_badge := 0.0       # значок «збережено»    # сюжетні діалоги (гра з меню, не тест і не зйомка)
var use3d := false
var env3d: Env3D
var env_vps: Array[SubViewport] = []
var cams3: Array[Camera3D] = []
var env_rects: Array[TextureRect] = []
var world_w := 1900.0
var world_h := 270.0        # висота світу: >270 — частини розділу стоять одна під одною (один рівень)
var _cam_look := Vector2.ZERO   # плавний зсув погляду камери з підказки рівня
var pos_off := Vector2.ZERO  # зсув частини складеного рівня — її спалахи/іскри в її власних координатах
var _by_id := {}
var _alert_shown := 0.0
var term := {}            # відкритий термінал синтаксису P2: {gen, op, num, t}
var kiosks := []          # термінали-підказки техніка
var hint := {}            # підказка, яку зараз читають
var hint_t := 0.0


# ---- HUD
var hud: CanvasLayer
var ui := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # пауза: світ зупиняється, меню працює
	randomize()
	_load_level()
	_build_viewports()
	vfx = Vfx.new()
	vfx.game = self
	add_child(vfx)
	director = Director.new()
	director.game = self
	add_child(director)
	_build_level()
	if use3d:
		env3d = Env3D.new()
		env_vps[0].add_child(env3d)
		env3d.build(self)
	for o in _objects():
		_by_id[o.id] = o
	_build_hud()
	get_window().size_changed.connect(_layout)
	_layout()
	_build_pause()
	Input.joy_connection_changed.connect(_on_joy)
	story_enabled = Settings.story_mode and not has_meta("trailer")
	var resumed := false
	if Save.pending_load:
		resumed = _restore_save()
		Save.pending_load = false
	var intro: Array = info.get("intro", [])
	if resumed:
		Settings.show_intro = false
	if Settings.show_intro and not intro.is_empty() and not has_meta("trailer"):
		Settings.show_intro = false
		story.play_intro(intro, _start)
	else:
		Settings.show_intro = false
		_start()


# =====================================================================  VIEWPORTS / CAMERA
func _build_viewports() -> void:
	use3d = Settings.graphics_3d and RenderingServer.get_rendering_device() != null
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://shaders/post.gdshader")
	world = Node2D.new()
	world.name = "World"
	for i in 1:
		var c := SubViewportContainer.new()
		c.stretch = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		c.name = "View%d" % (i + 1)
		var v := SubViewport.new()
		v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		c.add_child(v)
		add_child(c)
		v.add_child(world)
		var cam := Camera2D.new()
		cam.limit_left = 0
		cam.limit_right = int(world_w)
		cam.limit_top = 0
		cam.limit_bottom = int(world_h - (270.0 - CAM_BOTTOM))
		cam.position_smoothing_enabled = true
		cam.position_smoothing_speed = 6.0
		v.add_child(cam)
		cam.make_current()
		# фон із паралаксом — окремий CanvasLayer на кожен в'юпорт (у кожного своя камера)
		var bl := CanvasLayer.new()
		bl.layer = -1
		v.add_child(bl)
		var bd := Backdrop.new()
		bd.cam = cam
		bl.add_child(bd)
		backdrops.append(bd)
		# передній план (силуети, дощ, туман) — теж власний паралакс
		var fgl := CanvasLayer.new()
		fgl.layer = 1
		v.add_child(fgl)
		var fg := Foreground.new()
		fg.cam = cam
		fgl.add_child(fg)
		foregrounds.append(fg)
		fg_layers.append(fgl)
		# неон / UI у світових координатах — поза CanvasModulate, тому не темніє
		var fl := CanvasLayer.new()
		fl.layer = 2
		fl.follow_viewport_enabled = true
		v.add_child(fl)
		var add := Node2D.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		add.material = mat
		fl.add_child(add)
		add.draw.connect(_draw_fx_add.bind(add))
		var txt := Node2D.new()
		fl.add_child(txt)
		txt.draw.connect(_draw_fx_text.bind(txt))
		redraw_nodes.append_array([add, txt])
		c.material = post_mat
		svcs.append(c)
		svs.append(v)
		cams.append(cam)
		bg_layers.append(bl)
		if use3d:
			# 2.5D: 3D-оточення рендериться в окремий маленький в'юпорт і показується без згладжування
			var ev := SubViewport.new()
			ev.size = Vector2i(300, 169)
			ev.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			ev.msaa_3d = Viewport.MSAA_4X
			ev.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			ev.world_3d = World3D.new()
			add_child(ev)
			var c3 := Camera3D.new()
			c3.keep_aspect = Camera3D.KEEP_HEIGHT
			c3.near = 0.5
			c3.far = 200.0
			ev.add_child(c3)
			c3.current = true
			Env3D.add_outline(c3)
			var el := CanvasLayer.new()
			el.layer = -2
			v.add_child(el)
			var tr := TextureRect.new()
			tr.texture = ev.get_texture()
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			el.add_child(tr)
			# ШІ-панорама вулиці — у повній роздільності, під 3D-шаром (небо 3D прозоре)
			var pl := CanvasLayer.new()
			pl.layer = -3
			v.add_child(pl)
			var pano := Panorama.new()
			pano.cam = cam
			pano.game = self
			pl.add_child(pano)
			var bk := preload("res://scripts/backlight.gd").new()
			bk.game = self
			pl.add_child(bk)
			bl.visible = false
			env_vps.append(ev)
			cams3.append(c3)
			env_rects.append(tr)


func _layout() -> void:
	var ws := Vector2(get_window().size)
	var k := minf(ws.x / VW, ws.y / VH)
	if k <= 0:
		return
	cam_zoom = Settings.cam_zoom
	var z := k * cam_zoom
	U.zoom = z
	view_w = [VW]
	var bgz := 1.0 + (cam_zoom - 1.0) * 0.45     # фон наближається слабше — відчуття глибини
	for i in 1:
		var w: float = view_w[i]
		svcs[i].position = Vector2.ZERO
		svs[i].size = Vector2i(ceili(w * k), ceili(VH * k))
		svcs[i].scale = Vector2.ONE / k
		svcs[i].size = Vector2(svs[i].size)
		svcs[i].material = post_mat   # кіно-грейдинг завжди; post_fx вмикає лише дорогі ефекти
		post_mat.set_shader_parameter("fx", 1.0 if Settings.post_fx else 0.0)
		cams[i].zoom = Vector2(z, z)
		backdrops[i].view_w = w / bgz
		backdrops[i].set_meta("scale", k * bgz)
		foregrounds[i].view_w = w / cam_zoom
		if use3d:
			# 3D у подвійній роздільності світу (≈640×360, як у Replaced): дрібніший піксель, чіткіша глибина
			# кінематографічний світ: 3D у ПОВНІЙ роздільності вікна (піксельні лише герої й роботи)
			env_vps[i].size = svs[i].size
			env_rects[i].size = Vector2(svs[i].size)


## Вертикальний паралакс фону та переднього плану за камерою.
func _sync_layers() -> void:
	var ws := Vector2(get_window().size)
	var k := minf(ws.x / VW, ws.y / VH)
	var z := k * cam_zoom
	var vh_world := VH / cam_zoom
	for i in 1:
		var c := cams[i].get_screen_center_position()
		var top := c.y - vh_world / 2
		var t := clampf(top / maxf(1.0, world_h - (270.0 - CAM_BOTTOM) - vh_world), 0.0, 1.0)
		var bs: float = backdrops[i].get_meta("scale", k)
		bg_layers[i].transform = Transform2D(Vector2(bs, 0), Vector2(0, bs), Vector2(0, -(VH * bs - VH * k) * t))
		fg_layers[i].transform = Transform2D(Vector2(z, 0), Vector2(0, z), Vector2(0, -top * z))
		if use3d:
			env_vps[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS
			Env3D.setup_cam(cams3[i], c.round(), vh_world)


func _update_cameras(delta: float) -> void:
	shake = clampf(shake - delta * 1.4, 0.0, 1.0)
	_shake_t += delta * 30.0
	# плавна тряска (сума синусоїд), а не випадковий шум щокадру — той «дзижчить»
	var tr := shake * shake * (1.0 if Settings.juice else 0.25)
	var off := Vector2(sin(_shake_t * 1.7) + 0.5 * sin(_shake_t * 3.9), sin(_shake_t * 2.3) + 0.5 * sin(_shake_t * 4.7)) * tr * 6.0
	# при інвертованій гравітації дивимося «вниз» від гравця — так видно, куди він упаде
	var p: Player = players[0]
	# рівень може підказати камері: відійти (zoom < 1) і подивитися вбік/вниз — «розкриття» простору на переходах
	var hint: Dictionary = level.cam_hint(p.global_position) if level.has_method("cam_hint") else {}
	var tz: float = Settings.cam_zoom * float(hint.get("zoom", 1.0))
	if absf(cam_zoom - tz) > 0.002:
		cam_zoom = lerpf(cam_zoom, tz, minf(1.0, delta * 1.6))
		var ws := Vector2(get_window().size)
		var kz := minf(ws.x / VW, ws.y / VH) * cam_zoom
		cams[0].zoom = Vector2(kz, kz)
		U.zoom = kz
		foregrounds[0].view_w = VW / cam_zoom
	_cam_look = _cam_look.lerp(hint.get("look", Vector2.ZERO), minf(1.0, delta * 1.6))
	cams[0].position = Vector2(p.global_position.x, p.global_position.y + (10.0 if p.gdir < 0 else -34.0)) + _cam_look
	for c in cams:
		c.offset = off
	_sync_layers()


# =====================================================================  LEVEL
func _load_level() -> void:
	var n: int = Settings.level
	var path := "res://scripts/levels/level_%02d.gd" % n
	if not ResourceLoader.exists(path):
		n = 1
		path = "res://scripts/levels/level_01.gd"
		Settings.level = 1
	level = load(path).new()
	info = level.info()
	world_w = info.world_w
	world_h = info.get("world_h", 270.0)
	solids_list = info.solids
	slick_rects = info.get("slick", [])
	lamps_list = info.lamps
	neon_list = info.neon
	gaps = info.gaps
	checkpoints = info.checkpoints
	exit_rect = info.exit_rect
	walk_exit = info.get("walk_exit", false)
	zones_list = info.zones
	districts = info.get("districts", [])
	scenes = info.get("scenes", [])
	covers = info.get("covers", [])
	unlock_vector = info.get("unlock_vector", false)
	unlock_not = info.get("unlock_not", false)
	debris_alive = false


func by_id(id: String):
	return _by_id.get(id)


func _reg(o) -> void:
	_by_id[o.id] = o


func add_gen(id: String, pos: Vector2) -> Generator:
	var g := Generator.new()
	g.setup(id, pos, self)
	world.add_child(g)
	gens.append(g)
	_reg(g)
	return g


func add_door(id: String, r: Rect2, need: int, anchor_y: float) -> Door:
	var d := Door.new()
	d.setup(id, r, need, anchor_y, self)
	world.add_child(d)
	doors.append(d)
	_reg(d)
	return d


## Ворота, що відчинені лише поки натиснуті всі плити.
func add_gate(id: String, r: Rect2, p_plates: Array) -> Door:
	var d := add_door(id, r, 0, r.end.y - 30)
	d.plates = p_plates
	return d


func add_reflector(id: String, pos: Vector2) -> Reflector:
	var rf := Reflector.new()
	rf.setup(id, pos)
	world.add_child(rf)
	reflectors.append(rf)
	_reg(rf)
	return rf


func add_hazard(r: Rect2, kind: String) -> Hazard:
	var h := Hazard.new()
	h.setup(r, kind == "laser" or kind == "laser_h", self)
	h.style = kind
	world.add_child(h)
	if h.is_laser:
		lasers.append(h)
	return h


func add_debris(r: Rect2) -> DebrisWall:
	debris = DebrisWall.new()
	debris.setup(r)
	world.add_child(debris)
	debris_alive = true
	return debris


func add_conduit(from, to, pts: PackedVector2Array) -> void:
	conduits.append({"from": from, "to": to, "pts": pts})


func add_cable(id: String, pts: PackedVector2Array) -> Cable:
	var c := Cable.new()
	c.setup(id, pts)
	world.add_child(c)
	cables.append(c)
	_by_id[id] = c
	return c


## Рейн біля гнізда кабелю? → [кабель, кінець] або [].
func socket_for(p: Player) -> Array:
	if p.pid != 1 or p.is_dead() or p.shifting:
		return []
	for c in cables:
		var e: int = c.socket_near(p.center())
		if e >= 0:
			return [c, e]
	return []


func start_dive(p: Player, c) -> void:
	menus.clear()
	p.set_diving(true)
	dive.start(c, 0, c.dive_tier)
	if level.has_method("on_event"):
		level.on_event(self, "dive_start")


func _on_dive_finished(ok: bool) -> void:
	var p := players[0]
	p.set_diving(false)
	var c = dive.cable
	if ok:
		c.fix()
		shift_count += 1
		Save.checkpoint(self)
		msg(L.t("dive.fixed_msg"), U.GOOD, 3.0)
		burst(c.socket_pos(1), U.GOOD, 30, 140.0, 0.7, 0.0)
	else:
		director.mistake("short")
		msg(L.t("dive.fail_msg"), U.BAD, 3.0)
		shake = 0.8
	if level.has_method("on_event"):
		level.on_event(self, "dive_ok" if ok else "dive_fail")


## Під час пірнання: світ на паузі, керують обидва гравці.
func _dive_input(delta: float) -> void:
	for p in players:
		p.frozen = true
	dive.update(delta, held(1, "jump"), held(1, "down"), just(1, "jump"), just(1, "down"), just(1, "act"), Input.is_action_just_pressed("solo_lit"))


func on_shift(_p: Player) -> void:
	shift_count += 1


## Сюжетна сцена: грає локально й на клієнті.
func story_beat(id: String) -> void:
	if not level.has_method("story_lines"):
		return
	var lines: Array = level.story_lines(id)
	if lines.is_empty():
		return
	story.say(id, lines)


func add_vpad(id: String, pos: Vector2, ceiling := false, power := 460.0) -> VectorPad:
	var v := VectorPad.new()
	v.setup(id, pos, ceiling, power)
	world.add_child(v)
	vpads.append(v)
	_reg(v)
	return v


func add_phase(id: String, r: Rect2, group: String, solid: bool) -> PhaseBlock:
	var b := PhaseBlock.new()
	b.setup(id, r, group, solid, self)
	world.add_child(b)
	phases.append(b)
	_reg(b)
	return b


func add_grav(id: String, r: Rect2, console_pos: Vector2) -> GravityField:
	var f := GravityField.new()
	f.setup(id, r, console_pos)
	f.z_index = -2
	world.add_child(f)
	gfields.append(f)
	_reg(f)
	return f


func add_core(id: String, pos: Vector2) -> QuantumCore:
	var c := QuantumCore.new()
	c.setup(id, pos, self)
	c.z_index = 4
	world.add_child(c)
	cores.append(c)
	_reg(c)
	return c


func add_plate(id: String, pos: Vector2) -> PressurePlate:
	var pl := PressurePlate.new()
	pl.setup(id, pos)
	world.add_child(pl)
	plates.append(pl)
	_reg(pl)
	return pl


func add_piston(id: String, pos: Vector2, w: float) -> Piston:
	var ps := Piston.new()
	ps.setup(id, pos, w)
	world.add_child(ps)
	pistons.append(ps)
	_reg(ps)
	return ps


func add_console(id: String, pos: Vector2, target) -> RemoteConsole:
	var c := RemoteConsole.new()
	c.setup(id, pos, target)
	world.add_child(c)
	consoles.append(c)
	_reg(c)
	return c


func add_scanner(id: String, x0: float, x1: float, console_pos: Vector2) -> Scanner:
	var sc := Scanner.new()
	sc.setup(id, x0, x1, console_pos)
	world.add_child(sc)
	scanners.append(sc)
	_reg(sc)
	return sc


func _build_level() -> void:
	canvas_mod = CanvasModulate.new()
	canvas_mod.color = AMBIENT
	world.add_child(canvas_mod)

	var back := Node2D.new()
	back.name = "StreetProps"
	back.z_index = -10
	world.add_child(back)
	back.draw.connect(_draw_street.bind(back))

	var solid_art := Node2D.new()
	solid_art.name = "SolidArt"
	solid_art.z_index = -1
	world.add_child(solid_art)
	solid_art.draw.connect(_draw_solids.bind(solid_art))
	for r in solids_list:
		var sb := StaticBody2D.new()
		sb.collision_layer = 1
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		cs.shape = rs
		cs.position = r.position + r.size / 2
		sb.add_child(cs)
		world.add_child(sb)

	for lx in lamps_list:
		lamp_lights.append(U.make_light(world, Vector2(lx, lamp_head(lx) + 2), district_at(lx).lamp.lerp(Color.WHITE, 0.25), 6.0, 0.55))   # велика м'яка пляма світла
	for nz in neon_list:
		U.make_light(world, nz[0] + Vector2(0, 8), nz[2], 1.6, 0.8)
	kiosks = info.kiosks
	for k in kiosks:
		U.make_light(world, k.pos + Vector2(0, -16), Color("7dffb0"), 0.4, 0.8)
	for i in 40:
		dust.append(Vector3(randf() * world_w, randf_range(40, 225), randf() * 10))

	level.build(self)
	if not walk_exit:
		exit_light = U.make_light(world, exit_rect.get_center(), U.GOOD, 1.2, 0.3)

	# боти малюються у світі (затемнення + світло ліхтарів), трохи позаду героїв
	var bot_layer := Node2D.new()
	bot_layer.name = "Bots"
	bot_layer.z_index = 4
	world.add_child(bot_layer)
	bot_layer.draw.connect(func(): director.draw_bodies(bot_layer))
	redraw_nodes.append(bot_layer)
	var hero := Player.new()
	hero.setup(1, self, checkpoints[0])
	hero.z_index = 5
	world.add_child(hero)
	players.append(hero)


# =====================================================================  MAIN LOOP
func _process(delta: float) -> void:
	if not is_inside_tree():   # старий рівень у кадрі перезапуску — вже без вікна
		return
	if ui.pause.visible:
		return
	if Input.is_action_just_pressed("pause") and term.is_empty() and not won:
		_open_pause()
		return
	if Input.is_action_just_pressed("restart"):
		_restart()
		return
	if won:
		# «РОЗДІЛ ПРОЙДЕНО» без підказок: через WIN_AUTO с — далі сам (наступний рівень або меню);
		# Enter / дія / стрибок — одразу, Esc — меню
		_win_t += delta
		var go := Input.is_action_just_pressed("start") or just(1, "act") or just(1, "jump")
		if go or _win_t >= WIN_AUTO:
			if level.next_level() > 0:
				Settings.level = level.next_level()
				_restart()
			else:
				_to_menu()
			return
		if Input.is_action_just_pressed("pause"):
			_to_menu()
			return
	elif _trans >= 0.0:   # перехід у наступну частину розділу
		_trans -= delta
		_fade = clampf(1.0 - _trans / TRANS_T, 0.0, 1.0)
		for p in players:
			p.auto_walk = 0.1
			if p.global_position.y > 262.0:   # стрибок у люк/провал: під кадром не падаємо до смерті, поки темніє
				p.global_position.y = 262.0
				p.velocity.y = minf(p.velocity.y, 0.0)
		if _trans <= 0.0:
			Settings.walk_in = true
			_restart()
			return
	elif started:
		_fade = maxf(0.0, _fade - delta / TRANS_T)
		if story.talking():
			_story_input()      # розмова: світ на паузі, гравці гортають репліки
		elif dive.active:
			_dive_input(delta)  # Рейн у глибині мережі
		else:
			_play_update(delta)
	_update_weather_visuals(delta)
	_update_cameras(delta)
	_update_fx(delta)
	_update_hud(delta)
	for n in redraw_nodes:
		n.queue_redraw()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _on_joy(device: int, connected: bool) -> void:
	if connected:
		msg(L.t("msg.pad_on", [Input.get_joy_name(device)]), U.C1, 3.0)
	else:
		msg(L.t("msg.pad_off"), U.WARN, 3.0)


# ---------------------------------------------------------------- пауза
func _build_pause() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var root := Control.new()
	root.theme = UiKit.theme()
	root.size = Vector2(VW, VH)
	root.visible = false
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(root)
	ui.pause = root
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.03, 0.78)
	bg.size = Vector2(VW, VH)
	root.add_child(bg)
	var box := UiKit.vbox(3)
	box.position = Vector2(150, 60)
	box.custom_minimum_size = Vector2(180, 0)
	root.add_child(box)
	ui.pause_box = box


func _open_pause() -> void:
	var box: VBoxContainer = ui.pause_box
	for c in box.get_children():
		c.queue_free()
	box.position = Vector2(150, 60)
	box.add_child(UiKit.label(L.t("pause.title"), 12, U.C1, U.pixel()))
	box.add_child(UiKit.button(L.t("pause.resume"), _close_pause, 9))
	box.add_child(UiKit.button(L.t("menu.settings"), _pause_settings, 9))
	box.add_child(UiKit.button(L.t("pause.restart"), _restart, 9))
	box.add_child(UiKit.button(L.t("pause.menu"), _to_menu, 9))
	ui.pause.visible = true
	get_tree().paused = true
	await get_tree().process_frame
	UiKit.focus_first(box)


func _pause_settings() -> void:
	var box: VBoxContainer = ui.pause_box
	for c in box.get_children():
		c.queue_free()
	box.position = Vector2(90, 30)
	var sp := SettingsPanel.new()
	sp.closed.connect(_open_pause)
	box.add_child(sp)
	await get_tree().process_frame
	sp.focus()


## Викликається з SettingsPanel після зміни мови.
func rebuild(_keep := false) -> void:
	_pause_settings()


func _close_pause() -> void:
	ui.pause.visible = false
	get_tree().paused = false
	_layout()


func _unhandled_input(event: InputEvent) -> void:
	if ui.has("pause") and ui.pause.visible and event.is_action_pressed("ui_cancel"):
		_close_pause()
		get_viewport().set_input_as_handled()


## Під час діалогу: обидва гравці стоять; Enter / стрибок / дія — наступна репліка.
func _story_input() -> void:
	for p in players:
		p.frozen = true
	var go := Input.is_action_just_pressed("start")
	go = go or just(1, "jump") or just(1, "act")
	if go:
		story.advance()


## Відновити стан зі збереження: зона-чекпойнт, прапорці рівня, зіграні сцени. → true, якщо це продовження.
func _restore_save() -> bool:
	var d: Dictionary = Save.data
	var z := clampi(int(d.get("zone", 1)), 1, checkpoints.size())
	var flags: Dictionary = d.get("flags", {})
	var fired: Array = d.get("fired", [])
	if z <= 1 and flags.is_empty() and fired.is_empty():
		return false
	zone = z
	for p in players:
		p.global_position = checkpoints[z - 1] + Vector2((p.pid - 1) * 18, 0)
		p.velocity = Vector2.ZERO
	if level.has_method("restore"):
		level.restore(self, flags)
	for id in fired:
		if "_fired" in level:
			level._fired[id] = true
		story.played[id] = true
	for c in cams:
		c.reset_smoothing()
	return true


## Викликає Save після запису: показуємо значок у куті.
func on_saved() -> void:
	_saved_badge = 2.5


func _start() -> void:
	started = true
	if story_enabled and Chapters.by_level(Settings.level).level == Settings.level:   # продовження розділу — без картки
		story.chapter_card(Chapters.by_level(Settings.level))
	zone_card = 4.0
	if Settings.walk_in:   # прийшли з попередньої частини розділу — входимо з краю, без появи «променем»
		Settings.walk_in = false
		_fade = 1.0
		for p in players:
			p.global_position = info.get("entry", checkpoints[0])
			p.spawn_t = 0.0
			p.auto_walk = 0.55
			p.velocity = info.get("entry_v", Vector2(90.0, 0.0))   # зі спуску — падає згори
	else:
		sfx("start")
	for c in cams:
		c.reset_smoothing()


func _play_update(delta: float) -> void:
	run_time += delta

	_update_terminal(delta)
	_update_hints(delta)
	# радіальні меню (P1)
	for p in players:
		if (not term.is_empty() and term.get("p", p) == p) or p.is_dead():
			if p.is_dead() and not term.is_empty():
				term = {}   # загинув той, хто керував терміналом
			p.frozen = not term.is_empty()
			continue
		if p.is_dead():
			menus.erase(p.pid)
		elif menus.has(p.pid):
			var m: Dictionary = menus[p.pid]
			var n: int = m.opts.size()
			m.t += delta
			if just(p.pid, "left"):
				m.sel = (m.sel + n - 1) % n
				sfx("tick")
			if just(p.pid, "right"):
				m.sel = (m.sel + 1) % n
				sfx("tick")
			if just(p.pid, "act") or just(p.pid, "jump"):
				_confirm(p)
			elif just(p.pid, "dash"):
				menus.erase(p.pid)
				sfx("tick")
		elif just(p.pid, "act") and not p.shifting and Engine.get_process_frames() > _term_closed_frame + 1:
			if not (level.has_method("on_act") and level.on_act(self, p)):   # рівень може перехопити дію (NPC, предмети)
				_try_act(p)
		elif Input.is_action_just_pressed("solo_lit") and not p.shifting:
			_try_act(p, 2)   # F — літургія (термінал, НЕ)
		p.frozen = menus.has(p.pid)

	_update_power(delta)

	var mx := players[0].global_position.x
	var my := players[0].global_position.y
	var nz := 1
	for i in zones_list.size():
		if mx > zones_list[i].x and my >= zones_list[i].get("y", -INF):   # y — у складеному рівні частини одна під одною
			nz = i + 1
	if nz > zone:
		zone = nz
		zone_card = 4.0
		sfx("zone")
		Save.checkpoint(self)
	zone_card -= delta

	if blackout > 0:
		_update_blackout(delta)
	director.update(delta)

	level.update(self, delta)
	_update_mechanics(delta)
	exit_is_open = level.exit_open(self)
	if exit_is_open:
		if exit_light:
			exit_light.energy = 1.0 + sin(Time.get_ticks_msec() / 250.0) * 0.2
		var all_in := true
		for p in players:
			var inside := not p.is_dead() and exit_rect.intersects(p.hitbox())
			if inside and not p.at_exit:
				p.at_exit = true
				msg(L.t("msg.at_exit", [p.pid]), p.color, 2.5)
			all_in = all_in and inside
		if all_in:
			_win()


func _win() -> void:
	if _trans >= 0.0:
		return
	var nx: int = level.next_level()
	if nx > 0 and nx != Settings.level and nx in Chapters.by_level(Settings.level).get("more", []):
		# той самий розділ — одна безперервна локація: герой іде далі, екран темніє, з іншого боку він уже заходить
		Save.level_done(self, nx)
		Settings.set_and_save("unlocked", maxi(Settings.unlocked, nx))
		Settings.level = nx
		_trans = TRANS_T
		return
	won = true
	Save.chapter_done(self)
	if level.next_level() > 0:
		Settings.set_and_save("unlocked", maxi(Settings.unlocked, level.next_level()))
	for p in players:
		p.frozen = true
	ui.win_stats.text = L.t("win.stats", [_fmt_time(run_time), exceptions, int(director.max_alert)])
	ui.win.visible = true
	if ui.has("banner"):
		ui.banner.visible = false   # фінал — без банерів зон поверх
	sfx("win")


func respawn(p: Player) -> void:
	var pos: Vector2 = checkpoints[zone - 1] + Vector2((p.pid - 1) * 18, 0)
	p.revive(pos)
	vfx.spawn("beam_in", {"p": pos, "col": p.color})
	sfx("respawn")


func on_player_killed(p: Player, reason: String) -> void:
	menus.erase(p.pid)
	Save.death()
	vfx.spawn("dissolve", {"p": p.global_position, "col": p.color})
	director.mistake("death")
	Settings.vibrate(p.pid, 0.8, 0.6, 0.3)
	sfx("death")
	if reason != "":
		msg("P%d: %s" % [p.pid, reason], Color("ff4a6a"), 2.0)


# =====================================================================  POWER / LINKS
func _link_valid(nodes: Array) -> bool:
	for i in nodes.size() - 1:
		for lz in lasers:
			if U.seg_rect(nodes[i].anchor(), nodes[i + 1].anchor(), lz.rect()):
				return false
	return true


func _update_power(delta: float) -> void:
	for d in doors:
		d.power = 0
	for ps in pistons:
		ps.power = 0
	for c in conduits:
		if c.from.online():
			c.to.power += c.from.val
	for lk in links:
		lk.age += delta
		if lk.broken:
			continue
		if not _link_valid(lk.nodes):
			lk.broken = true
			lk.age = 0.0
			exceptions += 1
			msg(L.t("msg.segfault"), Color("ff4a6a"))
			vfx.spawn("segfault", {"pts": lk.nodes.map(func(n): return n.anchor())})
			director.mistake("segfault")
			sfx("segfault")
			continue
		var src = lk.nodes[0]
		var dst = lk.nodes[-1]
		if (dst is Door or dst is Piston) and src.online():
			dst.power += src.val
	links = links.filter(func(lk): return not (lk.broken and lk.age > 1.2))
	for d in doors:
		if d.is_gate():
			continue
		if not d.latched and d.power >= d.need:
			d.latched = true
			msg(L.t("msg.granted", [L.obj(d.id), d.power]), U.GOOD)
			vfx.spawn("door_open", {"rect": d.rect()})
			director.success()
			sfx("open")
			burst(Vector2(d.anchor().x, d.global_position.y + d.size.y - 6), U.GOOD, 24, 90.0, 0.6, 200.0)
		if not d.latched and d.power > 0 and d.power < d.need:
			if d.deny <= 0:
				msg(L.t("msg.lowpower", [L.obj(d.id), d.power, d.need]), U.WARN)
				sfx("deny")
			d.deny = 1.5


# =====================================================================  МЕХАНІКИ РОЗДІЛУ 2
## Напрямок гравітації в точці: поле гравітації з dir = -1 перевертає її.
func gravity_dir_at(pos: Vector2) -> int:
	for f in gfields:
		if f.dir < 0 and f.contains(pos):
			return -1
	return 1


## Фазовий блок став твердим: гравця всередині виштовхує вгору, а якщо нікуди — розчавлює.
func phase_eject(b) -> void:
	var r: Rect2 = b.rect()
	for p in players:
		if p.is_dead() or not r.intersects(p.hitbox().grow(-1)):
			continue
		if r.size.y < 20:   # тонкий міст — виштовхуємо на поверхню
			p.global_position.y = r.position.y - 0.5
			p.velocity.y = -120
		else:
			p.kill(L.t("msg.crushed"))
			director.mistake("crush")


func core_lost(c) -> void:
	c.respawn()
	vfx.spawn("beam_in", {"p": c.global_position + Vector2(0, 7), "col": U.C1})
	msg(L.t("msg.core_lost", [L.obj(c.id)]), U.WARN, 2.5)


func _hidden(p: Player) -> bool:
	if not p.crouching:
		return false
	for cv in covers:
		if cv.has_point(p.global_position + Vector2(0, -4)):
			return true
	return false


func _update_mechanics(delta: float) -> void:
	# --- векторні майданчики
	var bodies: Array = []
	for p in players:
		if not p.is_dead():
			bodies.append(p)
	bodies.append_array(cores)
	for pad in vpads:
		if pad.dir < 0:
			continue
		for b in bodies:
			if pad.cool.has(b):
				continue
			var feet: Vector2 = b.feet() if b is QuantumCore else b.global_position
			if pad.trigger_rect().has_point(feet):
				var imp: Vector2 = pad.impulse()
				b.launch(imp)
				pad.cool[b] = 0.5
				pad.flash = 1.0
				sfx("launch")
				vfx.sparks(feet, 16, 140.0, Color.WHITE, U.C1, 0.45, 0.0, PI * 0.7, imp.angle())
				vfx.spawn("jump_ring", {"p": feet, "col": U.C1})
				sfx("dash")
	# --- плити й ворота
	for pl in plates:
		var pr := false
		for c in cores:   # плиту тисне лише квантове ядро — гравці не важать достатньо
			if c.rect().grow(1).intersects(pl.rect()):
				pr = true
		if pr != pl.pressed:
			sfx("tick")
		pl.pressed = pr
	for d in doors:
		if d.is_gate():
			var was: bool = d.gate_open
			d.gate_open = d.plates.all(func(x): return x.pressed)
			var r: Rect2 = d.rect()
			d.hold_open = bodies.any(func(b): return (b.rect() if b is QuantumCore else b.hitbox()).intersects(r))
			if d.gate_open and not was:
				vfx.spawn("door_open", {"rect": r})
				sfx("open")
	# --- поршні: вистрілюють, коли живлення зростає
	for ps in pistons:
		# вистріл одразу, коли живлення зросло, далі — кожні PERIOD секунд, поки є живлення
		ps.fire_t -= delta
		var fire: bool = ps.power > 0 and (ps.power > ps.last_power or ps.fire_t <= 0)
		if fire:
			ps.fire_t = Piston.PERIOD
			var h: float = ps.launch_height()
			ps.ext = minf(h, 60.0)
			ps.hold = 0.35
			var top: Rect2 = ps.top_rect()
			for b in bodies:
				var feet: Vector2 = b.feet() if b is QuantumCore else b.global_position
				if feet.x > top.position.x - 4 and feet.x < top.end.x + 4 and absf(feet.y - top.position.y - 6) < 8:
					b.launch(Vector2(b.velocity.x, -sqrt(2.0 * 900.0 * h) * 1.02))
			shake = maxf(shake, 0.35)
			sfx("launch")
			vfx.sparks(ps.anchor(), 24, 160.0, Color(1, 0.9, 0.6), Color(1, 0.4, 0.1), 0.5, 300.0, PI * 0.6, -PI * 0.5)
			vfx.smoke(ps.global_position + Vector2(ps.width * 0.5, 0), 4, Color(0.5, 0.5, 0.55, 0.5), 1.2, 10.0)
			sfx("boom")
			if ps.power > ps.last_power:
				msg(L.t("msg.piston", [L.obj(ps.id), int(h)]), U.C1, 2.5)
		ps.last_power = ps.power
	# --- сканери охорони
	for sc in scanners:
		sc.update(delta, 1.0 + director.threat * 0.2)
		if not sc.active() or sc.alarm_t > 0:
			continue
		for p in players:
			if sc.scanning() and not p.is_dead() and absf(p.center().x - sc.bx) < Scanner.SCAN_R and not _hidden(p):
				sc.alarm_t = 3.0
				set_banner(L.t("l2.alarm"), L.t("l2.alarm_sub", [p.pid]), U.BAD, 2.2)
				director.mistake("detected")
				director.trigger("bots")
				Audio.play("alarm")
				break


# =====================================================================  ABILITIES (радіальне меню)
const P1_KINDS := ["gen", "rfl", "door", "piston", "vec", "core"]
const P2_KINDS := ["gen", "console", "phase", "grav", "scanner"]


func _objects() -> Array:
	var a: Array = []
	for arr in [gens, doors, reflectors, vpads, phases, gfields, cores, consoles, scanners, pistons]:
		a.append_array(arr)
	return a


func nearest_obj(p: Player, role := 0):
	var best = null
	var bd := 1e9
	var pc := p.center()
	var r_ := role if role > 0 else p.pid   # роль: 1 — інструменти Рейна, 2 — літургії Овена (у соло — теж Рейн)
	var kinds: Array = P1_KINDS if r_ == 1 else P2_KINDS
	for o in _objects():
		if not (o.kind() in kinds) or (o is Door and o.is_gate()):
			continue
		var r: Rect2 = o.rect()
		var dx := absf(o.anchor().x - pc.x)
		var dy := absf(r.get_center().y - pc.y)
		if dx < 26 + r.size.x / 2 and dy < 34 + r.size.y / 2 and dx + dy * 0.5 < bd:
			bd = dx + dy * 0.5
			best = o
	return best


func _try_act(p: Player, role := 0) -> void:
	if role == 0:
		role = p.pid
	var sock := socket_for(p) if role == 1 else []
	if not sock.is_empty():
		if sock[0].broken:
			start_dive(p, sock[0])
		else:
			p.start_shift(sock[0], sock[1])
		return
	var o = nearest_obj(p, role)
	if o == null:
		if role == 1 and not p.pending.is_empty():
			p.pending.clear()
			msg(L.t("msg.link_cancel"), U.C1)
			sfx("tick")
		else:
			msg(L.t("msg.no_obj", [p.pid]), U.DIM, 1.5)
		return
	if role == 2:
		match o.kind():
			"gen":
				term = {"gen": o, "op": 0, "num": "", "t": 0.0, "mode": "gen"}
			"console":
				term = {"gen": o.target, "op": 0, "num": "", "t": 0.0, "mode": "gen"}
			"phase", "grav", "scanner":
				term = {"gen": o, "op": 2, "num": "", "t": 0.0, "mode": "switch"}
			_:
				msg(L.t("msg.no_logic", [L.obj(o.id)]), U.C2, 2.0)
				sfx("deny")
				return
		term["p"] = p
		p.frozen = true
		sfx("menu")
		return
	if o.kind() == "vec" or o.kind() == "core":
		if not unlock_vector:
			msg(L.t("msg.locked", [L.t("opt.vector")]), U.DIM, 2.0)
			return
		var vopts := []
		for i in 8:
			vopts.append({"t": VectorPad.ARROWS[i], "k": "vdir", "d": i})
		if o.kind() == "vec":
			vopts.append({"t": "×", "k": "vdir", "d": -1})
		menus[p.pid] = {"obj": o, "opts": vopts, "sel": maxi(0, o.dir) if o.kind() == "vec" else 1, "t": 0.0}
		p.frozen = true
		sfx("menu")
		return
	var lopts: Array = OPTS[1].duplicate()
	if unlock_vector:
		lopts = lopts.filter(func(x): return x.t != "VECTOR")
	menus[p.pid] = {"obj": o, "opts": lopts, "sel": 0, "t": 0.0}
	p.frozen = true
	sfx("menu")


func _confirm(p: Player) -> void:
	var m: Dictionary = menus[p.pid]
	menus.erase(p.pid)
	var o = m.obj
	var opt: Dictionary = m.opts[m.sel]
	match opt.k:
		"lock":
			msg(L.t("msg.locked", [_opt_label(opt)]), U.DIM, 2.5)
			sfx("deny")
		"link":
			_do_link(p, o)
		"unlink":
			var before := links.size()
			links = links.filter(func(lk): return not lk.nodes.has(o))
			p.pending.clear()
			msg(L.t("msg.unlink", [L.obj(o.id), before - links.size()]), U.C1)
			sfx("tick")
		"shl", "shr":
			_do_shift(o, opt)
		"vdir":
			if o.kind() == "vec":
				o.dir = opt.d
				o.flash = 1.0
				msg(L.t("msg.vec_set", [L.obj(o.id), o.label()]), U.C1, 2.0)
			else:
				var d: Vector2 = VectorPad.DIRS[opt.d].normalized()
				o.launch(Vector2(d.x * 300.0, d.y * 380.0))
				msg(L.t("msg.vec_core", [L.obj(o.id), VectorPad.ARROWS[opt.d]]), U.C1, 2.0)
			vfx.sparks(o.anchor(), 12, 90.0, Color.WHITE, U.C1, 0.4, 0.0)
			sfx("link")


# =====================================================================  ТЕРМІНАЛ СИНТАКСИСУ (P2 вводить значення сам)
const TERM_OPS := ["<<", ">>", "NOT"]


## Розморозити того, хто керував терміналом (у коопі — Овен, у соло — Рейн).
func _unfreeze_term_owner() -> void:
	_term_closed_frame = Engine.get_process_frames()
	for pl in players:
		if not menus.has(pl.pid):
			pl.frozen = false

func _update_terminal(delta: float) -> void:
	if term.is_empty():
		return
	term.t += delta
	var p: Player = term.get("p", players[0])   # хто відкрив
	var tp := p.pid
	if term.t < 0.05:
		return
	if term.get("mode", "gen") == "switch":
		if just(tp, "act"):
			_term_execute()
		elif just(tp, "dash"):
			_term_close()
		p.frozen = not term.is_empty()
		return
	if just(tp, "left"):
		term.op = (term.op + TERM_OPS.size() - 1) % TERM_OPS.size()
		sfx("tick")
	if just(tp, "right"):
		term.op = (term.op + 1) % TERM_OPS.size()
		sfx("tick")
	if just(tp, "jump"):
		term.num = str(clampi(int(term.num) + 1 if term.num != "" else 1, 0, 31))
		sfx("tick")
	if just(tp, "down"):
		term.num = str(clampi(int(term.num) - 1, 0, 31)) if term.num != "" else "0"
		sfx("tick")
	if just(tp, "act"):
		_term_execute()
	elif just(tp, "dash"):
		_term_close()
	p.frozen = not term.is_empty()


## Клавіатурне введення цифр у термінал (працює на будь-якій розкладці — фізичні клавіші).
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode
	if not (k in TERM_KEYS or (k >= KEY_0 and k <= KEY_9) or (k >= KEY_KP_0 and k <= KEY_KP_9)):
		return
	if term.is_empty():
		return
	term_key(k)
	get_viewport().set_input_as_handled()


const TERM_KEYS := [KEY_BACKSPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]


## Обробка однієї клавіші терміналу (локально або від клієнта по мережі).
func term_key(k: int) -> void:
	if term.is_empty():
		return
	var digit := -1
	if k >= KEY_0 and k <= KEY_9:
		digit = k - KEY_0
	elif k >= KEY_KP_0 and k <= KEY_KP_9:
		digit = k - KEY_KP_0
	if digit >= 0:
		if term.num.length() < 2:
			term.num = str(int(term.num + str(digit))) if term.num != "0" else str(digit)
			sfx("key")
	elif k == KEY_BACKSPACE:
		term.num = term.num.substr(0, maxi(0, term.num.length() - 1))
		sfx("key")
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		_term_execute()
	elif k == KEY_ESCAPE:
		_term_close()


func _term_close() -> void:
	term = {}
	_unfreeze_term_owner()
	sfx("tick")


func _shift_value(g, op: String, n: int) -> int:
	match op:
		"<<":
			return g.val << n
		">>":
			return g.val >> n
	return (~g.val) & 0xFF


func _term_preview() -> Dictionary:
	if term.get("mode", "gen") == "switch":
		var o = term.gen
		return {"text": L.t("term.switch_res", [_switch_after(o)]), "col": U.C2, "v": 0}
	var g: Generator = term.gen
	var op: String = TERM_OPS[term.op]
	if op == "NOT" and not unlock_not:
		return {"text": L.t("term.locked"), "col": U.DIM, "v": -1}
	if term.num == "" and op != "NOT":
		return {"text": L.t("term.enter_num"), "col": U.DIM, "v": -1}
	var n := int(term.num) if term.num != "" else 0
	var v := _shift_value(g, op, n)
	var targets := gen_targets(g)
	var verdict := ""
	var col := U.INK
	if v > g.max_val:
		verdict = L.t("term.overflow", [g.max_val])
		col = U.BAD
	elif v < 1:
		verdict = L.t("term.underflow")
		col = Color("a090ff")
	elif targets.is_empty():
		verdict = L.t("term.unlinked")
		col = U.WARN
	else:
		var d = targets[0]
		if d is Piston:
			verdict = L.t("term.piston", [L.obj(d.id), int(v * Piston.PX_PER_KW)])
			col = U.C1
		elif d.latched:
			verdict = L.t("term.already", [L.obj(d.id)])
			col = U.DIM
		elif v >= d.need:
			verdict = L.t("term.ok", [L.obj(d.id), v, d.need])
			col = U.GOOD
		else:
			verdict = L.t("term.low", [L.obj(d.id), v, d.need])
			col = U.WARN
	return {"text": L.t("term.result", [U.bin8(v), v, verdict]), "col": col, "v": v}


func _switch_after(o) -> String:
	match o.kind():
		"phase":
			return L.t("state.phase") if o.solid else L.t("state.solid")
		"grav":
			return L.t("state.grav_up") if o.dir > 0 else L.t("state.grav_down")
		"scanner":
			return L.t("state.scan_hack") if o.active() else L.t("state.scan_on")
	return "?"


## «НЕ» на логічному об'єкті: фазова група, поле гравітації, сканер.
func logic_not(o) -> void:
	match o.kind():
		"phase":
			var to: bool = not o.solid
			for b in phases:
				if b.group == o.group:
					b.set_solid(to)
			vfx.sparks(o.anchor(), 20, 120.0, Color.WHITE, U.C2, 0.5, 0.0)
			sfx("phase")
		"grav":
			o.dir = -o.dir
			shake = maxf(shake, 0.25)
			sfx("gravity")
		"scanner":
			o.logic_not()
			sfx("shift")
	msg(L.t("msg.not_done", [L.obj(o.id), o.state_text()]), U.C2, 2.5)


func _term_execute() -> void:
	if term.get("mode", "gen") == "switch":
		var o = term.gen
		term = {}
		_unfreeze_term_owner()
		logic_not(o)
		return
	var g: Generator = term.gen
	var op: String = TERM_OPS[term.op]
	if op == "NOT":
		if not unlock_not:
			msg(L.t("term.locked"), U.DIM, 2.5)
			sfx("deny")
			return
		term = {}
		_unfreeze_term_owner()
		_do_shift(g, {"k": "not", "n": 0, "t": L.t("op.not")})
		return
	if term.num == "":
		msg(L.t("term.need_num"), U.C2, 1.5)
		sfx("deny")
		return
	var n := int(term.num)
	term = {}
	_unfreeze_term_owner()
	_do_shift(g, {"k": "shl" if op == "<<" else "shr", "n": n, "t": "%s %d" % [op, n]})


func _update_hints(delta: float) -> void:
	var best := {}
	for k in kiosks:
		for p in players:
			if not p.is_dead() and p.global_position.distance_to(k.pos) < 34:
				best = k
	if best != hint:
		hint = best
		hint_t = 0.0
		if not hint.is_empty():
			sfx("menu")
	hint_t += delta


func _do_link(p: Player, o) -> void:
	if p.pending.is_empty():
		if o.kind() != "gen":
			msg(L.t("msg.need_src"), U.C1)
			sfx("deny")
			return
		p.pending = [o]
		msg(L.t("msg.captured", [L.obj(o.id), int(o.global_position.x * 7) & 0xFFFF]), U.C1)
	elif p.pending.has(o):
		msg(L.t("msg.in_chain"), U.C1, 1.5)
		return
	elif o.kind() == "gen":
		p.pending = [o]
		msg(L.t("msg.new_src", [L.obj(o.id)]), U.C1)
	else:
		p.pending.append(o)
		if o.kind() == "door" or o.kind() == "piston":
			var lk := {"nodes": p.pending.duplicate(), "age": 0.0, "broken": false, "born": Vfx.now()}
			p.pending.clear()
			links.append(lk)
			if _link_valid(lk.nodes):
				msg(L.t("msg.linked", [" → ".join(PackedStringArray(lk.nodes.map(func(n): return L.obj(n.id))))]), U.C1)
				vfx.spawn("link_made", {"pts": [lk.nodes[-1].anchor()]})
		else:
			msg(L.t("msg.redirect", [L.obj(o.id)]), U.C1)
	sfx("link")
	burst(o.anchor(), U.C1, 14, 60.0, 0.5, 0.0)


func _do_shift(g: Generator, opt: Dictionary) -> void:
	if not g.online():
		msg(L.t("msg.rebooting", [L.obj(g.id)]), U.WARN, 1.5)
		return
	if g.charging:
		return
	var old := g.val
	var opname: String = {"shl": "<<", "shr": ">>"}.get(opt.k, "NOT")
	var v: int = _shift_value(g, opname, opt.n)
	vfx.spawn("shift", {"gen": g.id, "p": Vector2(g.anchor().x, g.global_position.y - 60), "old": old, "new": v, "n": opt.n,
		"op": opname, "max": g.max_val})
	vfx.sparks(g.anchor(), 14, 90.0, Color.WHITE, U.C2, 0.5, 0.0)
	if v > g.max_val or v < 1:
		_exception_sequence(g, v)
		return
	g.val = v
	g.flash = 1.0
	for d in gen_targets(g):
		if d is Door and not d.latched and v < d.need:
			director.mistake("wrong_shift")
	msg("P2: %s  %s %s → %s" % [L.obj(g.id), U.bin8(old), opt.t, U.bin8(v)], U.C2)
	sfx("shift")


# =====================================================================  EXCEPTIONS
## Біти зсуваються (анімація регістра) → генератор заряджається → виняток.
func _exception_sequence(g: Generator, v: int) -> void:
	g.charging = true
	menus.clear()
	await get_tree().create_timer(0.35).timeout
	if v > g.max_val:
		vfx.spawn("charge", {"p": g.global_position + Vector2(8, 11), "dur": 0.6})
		sfx("charge")
	await get_tree().create_timer(0.6).timeout
	g.charging = false
	if not is_inside_tree():
		return
	if v > g.max_val:
		_overflow(g, v)
	else:
		_underflow(g)
func _overflow(g: Generator, v: int) -> void:
	exceptions += 1
	set_banner(L.t("exc.overflow"), L.t("exc.overflow_sub", [L.obj(g.id), L.kw(v), L.kw(g.max_val)]), U.BAD, 3.2)
	Settings.vibrate(1, 1.0, 1.0, 0.6)
	Settings.vibrate(2, 1.0, 1.0, 0.6)
	if not level.overflow_intended(self, g):
		director.mistake("overflow")
	director.explode(g.global_position + Vector2(8, 11), 170.0)
	g.val = 0
	g.reboot = 3.5 * director.reboot_mult()
	shake = 0.9
	flash_w = 1.0
	var c := g.global_position + Vector2(8, 11)
	vfx.spawn("explosion", {"p": c})
	var boom := U.make_light(world, c, Color("ffb070"), 5.0, 3.0)
	var tw := create_tween()
	tw.tween_property(boom, "energy", 0.0, 1.4)
	tw.tween_callback(boom.queue_free)
	if debris_alive and debris:
		var r := debris.rect()
		var closest := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
		if closest.distance_to(c) < 170:
			debris_alive = false
			debris.shatter(c, world)
			get_tree().create_timer(0.6).timeout.connect(func(): msg(L.t("msg.wall_gone"), U.GOOD, 4.0))
	for p in players:
		var d := p.center() - c
		if d.length() < 140 and not p.is_dead():
			p.knockback(Vector2(signf(d.x if d.x != 0 else 1.0) * (320 - d.length()), -220))
	menus.clear()
	term = {}
	sfx("boom")


func _underflow(g: Generator) -> void:
	exceptions += 1
	set_banner(L.t("exc.underflow"), L.t("banner.underflow_sub", [L.obj(g.id)]), Color("7a6bff"), 3.0)
	g.val = 0
	g.reboot = 7.0 * director.reboot_mult()
	blackout = 7.0
	director.mistake("underflow")
	var tw := create_tween()
	tw.tween_property(canvas_mod, "color", Color(0.04, 0.03, 0.08), 0.4)
	for l in lamp_lights:
		l.visible = false
	var cx := players[0].global_position.x
	for i in 3:
		crawlers.append({"p": Vector2(clampf(cx + (i - 1) * 140 + randf_range(-20, 20), 20, world_w - 20), randf_range(60, 120)), "v": Vector2.ZERO, "blink": randf() * 3})
	sfx("underflow")


func _update_blackout(delta: float) -> void:
	blackout -= delta
	for k in crawlers:
		var tgt: Player = null
		var best := 1e9
		for p in players:
			if not p.is_dead() and p.center().distance_to(k.p) < best:
				best = p.center().distance_to(k.p)
				tgt = p
		if tgt:
			var dir: Vector2 = (tgt.center() - k.p).normalized()
			k.v = k.v.move_toward(dir * 42.0, delta * 80.0)
		k.p += k.v * delta
		k.blink -= delta
		if k.blink < -0.15:
			k.blink = randf_range(1, 4)
		for p in players:
			if not p.is_dead() and p.center().distance_to(k.p) < 9:
				p.hurt(Player.MAX_HP * director.bot_damage_frac(), k.p.x, L.t("msg.eaten"))
	if blackout <= 0:
		for k in crawlers:
			burst(k.p, Color("ff2040"), 10, 40.0, 0.5, 0.0)
		crawlers.clear()
		var tw := create_tween()
		tw.tween_property(canvas_mod, "color", Color(0.36, 0.33, 0.5), 0.8)
		for l in lamp_lights:
			l.visible = true
		msg(L.t("msg.power_back"), U.DIM, 2.0)


# =====================================================================  FX
func burst(pos: Vector2, col: Color, n := 12, speed := 80.0, life := 0.6, grav := 200.0, size := 1.0) -> void:
	pos += pos_off
	for i in n:
		var a := randf() * TAU
		var v := speed * randf_range(0.3, 1.3)
		vfx.emit(pos, Vector2(cos(a), sin(a)) * v, col.lightened(0.3), life * randf_range(0.5, 1.3),
			{"kind": "spark" if speed >= 60 else "px", "col2": col.darkened(0.4), "grav": grav, "drag": 1.2, "size": size, "glow": 0.4})
	return
	for i in n:
		var a := randf() * TAU
		var v := speed * randf_range(0.3, 1.3)
		var l := life * randf_range(0.5, 1.3)
		particles.append({"p": pos, "v": Vector2(cos(a), sin(a)) * v, "life": l, "max": l, "col": col, "grav": grav, "size": size})


func ring(pos: Vector2, r: float, col: Color, t: float) -> void:
	rings.append({"p": pos, "r": 0.0, "max": r, "t": t, "col": col})


func msg(text: String, col := U.INK, dur := 3.0) -> void:
	msgs.push_front({"text": text, "col": col, "t": dur})
	if msgs.size() > 4:
		msgs.resize(4)


func _update_fx(delta: float) -> void:
	vfx.update(delta)
	# іскри по краю стулки дверей, що відчиняються
	for d in doors:
		if d.latched and d.open < 1.0 and randf() < 0.7:
			var ey: float = d.global_position.y + d.size.y * (1.0 - d.open)
			vfx.sparks(Vector2(d.global_position.x + randf() * d.size.x, ey), 1, 60.0, Color(1, 0.9, 0.6), Color(1, 0.4, 0.1), 0.4, 300.0, PI * 0.6, PI * 0.5)
	for q in particles:
		q.v.y += q.grav * delta
		q.p += q.v * delta
		q.life -= delta
	particles = particles.filter(func(q): return q.life > 0)
	for r in rings:
		r.t -= delta
		r.r += (r.max - r.r) * minf(1.0, delta * 10.0)
	rings = rings.filter(func(r): return r.t > 0)
	for p in popups:
		p.t -= delta
		p.p.y -= delta * 10
	popups = popups.filter(func(p): return p.t > 0)
	for m in msgs:
		m.t -= delta
	msgs = msgs.filter(func(m): return m.t > 0)
	if not banner.is_empty():
		banner.t -= delta
		if banner.t <= 0:
			banner = {}
	flash_w = maxf(0.0, flash_w - delta * 2.5)


func _glow(ci: CanvasItem, pos: Vector2, r: float, col: Color, a: float) -> void:
	ci.draw_texture_rect(U.radial(64), Rect2(pos - Vector2(r, r), Vector2(r * 2, r * 2)), false, Color(col, a))


func _beam(ci: CanvasItem, pts: PackedVector2Array, col: Color, ok := true, pulse := true) -> void:
	if pts.size() < 2:
		return
	var c := col if ok else Color("ff2a4a")
	var draw_pts := pts
	if not ok:
		draw_pts = PackedVector2Array()
		for p in pts:
			draw_pts.append(p + Vector2(randf_range(-2, 2), randf_range(-2, 2)))
	ci.draw_polyline(draw_pts, Color(c, 0.18), 5.0)
	ci.draw_polyline(draw_pts, Color(c, 0.4), 3.0)
	ci.draw_polyline(draw_pts, Color(c, 1.0), 1.0)
	if pulse and ok:
		var total := 0.0
		var segs := []
		for i in pts.size() - 1:
			var l := pts[i].distance_to(pts[i + 1])
			segs.append(l)
			total += l
		var t := Time.get_ticks_msec() / 1000.0
		for k in 4:
			var d := fmod(t * 90.0 + k * total / 4.0, total)
			for i in segs.size():
				if d <= segs[i]:
					var pp := pts[i].lerp(pts[i + 1], d / segs[i])
					ci.draw_rect(Rect2(pp - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)
					break
				d -= segs[i]


func _vgrad(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color) -> void:
	ci.draw_polygon(pts, PackedColorArray([top, top, bot, bot]))


## Відблиск джерела світла на мокрому асфальті.
func _reflect(ci: CanvasItem, x: float, col: Color, a: float, w := 6.0, floor_y := 231.0) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var len := 34.0
	for i in 5:
		var y := floor_y + i * 7.0
		var wob := sin(t * 3.0 + x * 0.1 + i) * 1.5
		var ww := w * (1.0 - i * 0.12)
		ci.draw_rect(Rect2(x - ww / 2 + wob, y, ww, 4), Color(col, a * (1.0 - i / 5.0)))
	ci.draw_texture_rect(U.radial(64), Rect2(x - w * 2, floor_y - 2, w * 4, len * 0.6), false, Color(col, a * 0.5))


## Атмосфера: об'ємні промені, пил, неонові вивіски, відблиски.
func _draw_atmosphere(ci: Node2D) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var lamps_on := blackout <= 0 and not use3d
	# промені крізь отвори в естакаді (теплі, «закатні»)
	if lamps_on:
		for gp in gaps:
			var x0: float = gp[0]
			var w: float = gp[1]
			var warm := Color(1.0, 0.62, 0.32)
			_vgrad(ci, PackedVector2Array([Vector2(x0, 20), Vector2(x0 + w, 20), Vector2(x0 + w + 70, 230), Vector2(x0 + 30, 230)]), Color(warm, 0.22), Color(warm, 0.0))
			_vgrad(ci, PackedVector2Array([Vector2(x0 + w * 0.3, 20), Vector2(x0 + w * 0.6, 20), Vector2(x0 + w + 30, 230), Vector2(x0 + 34, 230)]), Color(warm, 0.18), Color(warm, 0.0))
			ci.draw_rect(Rect2(x0 + 30, 230, w + 40, 2), Color(warm, 0.25))
	# у 2.5D: великі м'які ореоли ліхтарів (кіно-світло, працює і без пост-обробки)
	if blackout <= 0 and use3d:
		for lx in lamps_list:
			var ground3 := lamp_ground(lx)
			var hy3 := lamp_head(lx)
			var c3: Color = district_at(lx).lamp
			var lx3 := float(lx) - 8
			ci.draw_texture_rect(U.radial(64), Rect2(lx3 - 100, hy3 - 70, 200, 150), false, Color(c3, 0.26))
			ci.draw_texture_rect(U.radial(64), Rect2(lx3 - 16, hy3 - 10, 32, 22), false, Color(1, 0.9, 0.7, 0.55))
			ci.draw_texture_rect(U.radial(64), Rect2(lx3 - 150, ground3 - 34, 300, 68), false, Color(c3, 0.34))
	if lamps_on:
		# конуси від ліхтарів
		for lx in lamps_list:
			var ground := lamp_ground(lx)
			var hy := lamp_head(lx)
			var c := Color(1.0, 0.82, 0.55)
			var lxf := float(lx) - 5
			_vgrad(ci, PackedVector2Array([Vector2(lxf - 3, hy + 1), Vector2(lxf + 3, hy + 1), Vector2(lxf + 34, ground), Vector2(lxf - 34, ground)]), Color(c, 0.26), Color(c, 0.03))
			ci.draw_texture_rect(U.radial(64), Rect2(lxf - 40, ground - 10, 80, 20), false, Color(c, 0.25))
			_glow(ci, Vector2(lxf, hy), 14, c, 0.6)
			if ground >= 230:
				_reflect(ci, lxf, c, 0.35, 8.0)
		# пил у променях
		for d in dust:
			var dx := fposmod(d.x + sin(t * 0.3 + d.z) * 8 + t * 2, world_w)
			var dy := fposmod(d.y + t * 3 + d.z, 190) + 40
			ci.draw_rect(Rect2(dx, dy, 1, 1), Color(1, 0.85, 0.6, 0.35 + sin(t * 2 + d.z) * 0.2))
	# неонові вивіски (у 2.5D це Label3D у сцені)
	for nz in ([] if use3d else neon_list):
		var c: Color = nz[2]
		var p: Vector2 = nz[0]
		var txt: String = L.t(nz[1])
		var flick := 1.0
		if nz[1] == "neon.exception":
			flick = 1.0 if fmod(t, 3.1) > 0.3 else (0.2 if fmod(t * 23.0, 1.0) > 0.5 else 1.0)
		if blackout > 0:
			flick *= 0.15
		flick *= director.neon_mult(t, p.x)
		var w := txt.length() * 6.4 + 16
		ci.draw_texture_rect(U.radial(64), Rect2(p.x - w * 0.75, p.y - 24, w * 1.5, 48), false, Color(c, 0.35 * flick))
		U.text(ci, p + Vector2(0, 0.5), txt, 7.2, Color(c, 0.4 * flick), 0, U.pixel())
		U.text(ci, p + Vector2(0, 0.5), txt, 6.4, Color(c.lightened(0.5), flick), 0, U.pixel())
		_reflect(ci, p.x, c, 0.25 * flick, w * 0.5)
	# екрани кіосків-підказок
	for k in kiosks:
		var kp: Vector2 = k.pos
		var on := 0.6 + sin(t * 3.0) * 0.3
		ci.draw_rect(Rect2(kp.x - 4, kp.y - 19, 8, 7), Color(0.3, 1.0, 0.6, 0.6 * on))
		_glow(ci, kp + Vector2(0, -16), 14, U.GOOD, 0.4 * on)
	# відблиски на асфальті від генераторів, лазера, дверей
	for g in gens:
		if g.online() and g.global_position.y > 200:
			_reflect(ci, g.anchor().x, g.value_color(), 0.3, 6.0)
	for lz in lasers:
		_reflect(ci, lz.rect().get_center().x, Color("ff2a5a"), 0.45, 5.0)
	for d in doors:
		if d.global_position.y + d.size.y >= 229:
			_reflect(ci, d.global_position.x - 3, d.status_color(), 0.3, 3.0)
	if exit_is_open and not walk_exit:
		_reflect(ci, exit_rect.get_center().x, U.GOOD, 0.35, 20.0)


## Адитивний шар: промені, ореоли, частинки, ударні хвилі.
func _view_rect(ci: CanvasItem) -> Rect2:
	var cam := ci.get_viewport().get_camera_2d()
	var sz := Vector2(VW / cam_zoom, VH / cam_zoom)
	return Rect2(cam.get_screen_center_position() - sz / 2, sz)


func _draw_fx_add(ci: Node2D) -> void:
	_draw_atmosphere(ci)
	var tt := Vfx.now()
	for sc in scanners:
		if sc.active():
			# М'ЯКЕ світло сканера (без прямих країв, ліній і конусів — домовленість про світло):
			# стовп із розмитими краями від лінзи дрона + пляма на землі. Відлік — таймлайн над дроном.
			var x: float = sc.bx
			var top: float = sc.drone_pos().y + 6.0
			var col := Color(1.0, 0.25, 0.3)
			var a := 0.18
			var hw := 10.0
			if sc.phase == Scanner.WARN:
				col = Color(1.0, 0.8, 0.25)
				a = 0.32 + 0.12 * sin(tt * 14.0)
				hw = Scanner.SCAN_R * 1.6
			elif sc.phase == Scanner.SCAN:
				a = 0.55 + 0.15 * sin(tt * 24.0)
				hw = Scanner.SCAN_R * 1.6
			# промінь у повітрі обривається на верху укриття, якщо падає на нього (укриття світло не пропускає);
			# пляму на землі й тінь за укриттям дає 3D-прожектор дрона (Env3D._scanner_lights)
			var bottom := 236.0
			for cv: Rect2 in covers:
				if x > cv.position.x - 2.0 and x < cv.end.x + 2.0:
					bottom = minf(bottom, cv.position.y + 2.0)
			ci.draw_texture_rect(U.soft_beam(), Rect2(x - hw * 1.5, top, hw * 3.0, bottom - top), false, Color(col, a))
			ci.draw_texture_rect(U.radial(64), Rect2(x - 9, top - 7, 18, 14), false, Color(col, 0.5 + a * 0.5))   # сяйво лінзи
			if sc.alarm_t > 0:
				_glow(ci, Vector2(x, 160), 120, col, sc.alarm_t * 0.15)
	for ph in phases:
		if ph.solid:
			_glow(ci, ph.rect().get_center(), maxf(ph.size.x, ph.size.y) * 0.4, U.C2, 0.12)
	for p in players:   # удар кулаком: м'який спалах біля кулака
		if p.punch_t > 0 and not p.is_dead():
			var fist: Vector2 = p.punch_rect().get_center()
			_glow(ci, fist + Vector2(p.face * 4, 0), 5.0, Color(1, 0.85, 0.6), p.punch_t / 0.16 * 0.45)
	for pad in vpads:
		if pad.dir >= 0:
			_glow(ci, pad.anchor(), 9 + pad.flash * 16, U.C1, 0.3 + pad.flash * 0.55)
			if pad.flash > 0.05:   # хвиля запуску: м'яке кільце світла, що розходиться
				var r: float = 6.0 + (1.0 - pad.flash) * 26.0
				ci.draw_texture_rect(U.radial(64), Rect2(pad.anchor() - Vector2(r, r * 0.45), Vector2(r * 2, r * 0.9)), false, Color(U.C1, pad.flash * 0.5))
	for c in cores:
		_glow(ci, c.global_position, 14, U.C1, 0.35)
	director.draw_add(ci, _view_rect(ci))
	var now := Vfx.now()
	for c in conduits:
		var on: bool = c.from.online()
		vfx.energy_beam(ci, c.pts, U.C1 if on else Color("3a3556"), 1.0, 0.75 if on else 0.25, _surge(c.from, now), false)
	for lk in links:
		if lk.broken:
			continue
		var pts := PackedVector2Array()
		for n in lk.nodes:
			pts.append(n.anchor())
		var grow := clampf((now - lk.get("born", 0.0)) / 0.35, 0.0, 1.0)
		var on: bool = lk.nodes[0].online()
		vfx.energy_beam(ci, pts, U.C1, grow, 1.0 if on else 0.3, _surge(lk.nodes[0], now))
		for i in lk.nodes.size():
			if grow >= float(i) / maxf(1, lk.nodes.size() - 1) - 0.01:
				vfx.node_ring(ci, lk.nodes[i].anchor(), U.C1, 1.0 if on else 0.4)
	for p in players:
		if not p.pending.is_empty() and not p.is_dead():
			var pts := PackedVector2Array()
			for n in p.pending:
				pts.append(n.anchor())
			pts.append(p.center())
			vfx.targeting(ci, pts, U.C1)
			for n in p.pending:
				vfx.node_ring(ci, n.anchor(), U.C1, 0.7)
		if p.dash_t > 0 and not p.is_dead():   # лінії швидкості під час ривка
			for k in 4:
				var yy := p.global_position.y - 4 - k * 5
				var x0 := p.global_position.x - p.face * (8 + randf() * 6)
				ci.draw_line(Vector2(x0, yy), Vector2(x0 - p.face * (10 + randf() * 14), yy), Color(p.color, 0.6), 1.0)
	for p in players:
		if not p.is_dead() and not p._sprite_ok():   # ШІ-спрайти мають власне освітлення — не фарбуємо їх
			_glow(ci, p.global_position + Vector2(p.face * 2, -15), 12, p.color, 0.35)
	for g in gens:
		if g.online():
			_glow(ci, g.anchor() + Vector2(0, 6), 12 + g.val * 2, U.C2 if g.val >= 4 else U.C1, 0.3)
	for lz in lasers:
		vfx.laser(ci, lz.rect())
	for r in reflectors:
		_glow(ci, r.anchor(), 16, U.C1, 0.35)
	if exit_is_open and not walk_exit:
		_glow(ci, exit_rect.get_center(), 50, U.GOOD, 0.3)
		var t := Time.get_ticks_msec() / 1000.0
		ci.draw_rect(Rect2(exit_rect.position + Vector2(0, -2), exit_rect.size + Vector2(0, 2)), Color(U.GOOD, 0.2 + sin(t * 4) * 0.08))
		for i in 3:
			ci.draw_rect(Rect2(exit_rect.position.x + randf() * exit_rect.size.x, exit_rect.position.y + fmod(t * 40 + i * 20, exit_rect.size.y), 1, 3), Color("b6ffd6"))
	vfx.draw_add(ci)
	for r in rings:
		ci.draw_arc(r.p, r.r, 0, TAU, 32, Color(r.col, clampf(r.t * 2, 0, 1)), 2.0)
		_glow(ci, r.p, r.r, Color("ff9a5a"), r.t)
	for k in crawlers:
		if k.blink > 0:
			_glow(ci, k.p, 8, Color("ff2040"), 0.6)
	if flash_w > 0:
		var c := cams[0].get_screen_center_position()
		ci.draw_rect(Rect2(c - Vector2(VW, VH), Vector2(VW * 2, VH * 2)), Color(1, 0.95, 0.88, flash_w * 0.35))


## Текстовий шар у світі: підписи, підказки, радіальні меню.
func _prompt(p: Player, o) -> String:
	var k := Settings.key_label(p.pid, "act")
	match o.kind():
		"vec", "core":
			return L.t("hud.prompt_vec", [k])
		"phase", "grav", "scanner":
			return L.t("hud.prompt_not", [k])
	return L.t("hud.prompt_p1", [k]) if p.pid == 1 else L.t("hud.prompt_p2", [k])


func _surge(g, now: float) -> float:
	if not surge_at.has(g.id):
		return -1.0
	var dt: float = now - surge_at[g.id]
	return dt * 260.0 if dt >= 0 and dt < 3.0 else -1.0


func _draw_fx_text(ci: Node2D) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	vfx.draw_normal(ci)
	director.draw_normal(ci, _view_rect(ci))
	for g in gens:
		_draw_gen_holo(ci, g)
	for d in doors:
		_draw_door_holo(ci, d)
	for r in reflectors:
		U.text(ci, r.anchor() + Vector2(0, -13), L.obj(r.id), 3.8, Color("9ff9ff"))
	if debris_alive and debris:
		U.text(ci, Vector2(debris.rect().get_center().x, 60), L.t("lbl.debris"), 4, Color("8a7a90"))
	for k in kiosks:
		var kp: Vector2 = k.pos
		U.text(ci, kp + Vector2(0, -30 + sin(t * 3.0) * 1.5), "?", 6, U.GOOD, 0, U.pixel())
	for pad in vpads:
		_draw_vec_arrow(ci, pad)
	director.draw_telegraphs(ci)
	for ps in pistons:
		var plines := [[L.obj(ps.id), U.DIM, 3.6], [L.t("l2.piston_rule"), U.INK, 3.8], [L.t("holo.now", [ps.power]) + "  →  " + L.t("l2.px", [int(ps.launch_height())]), U.C1, 3.8]]
		_holo_box(ci, ps.anchor() + Vector2(0, -58), plines, U.C1)
	for d in doors:
		if d.is_gate():
			_holo_box(ci, Vector2(d.global_position.x - 30, d.anchor().y - 40), [[L.obj(d.id), U.DIM, 3.6], [L.t("l2.gate_open") if d.gate_open else L.t("l2.gate_closed"), d.status_color(), 4.2]], d.status_color())
	for f in gfields:
		U.text(ci, f.anchor() + Vector2(0, -18), f.state_text(), 3.8, Color("b48cff"))
	for sc in scanners:
		U.text(ci, sc.anchor() + Vector2(0, -18), sc.state_text(), 3.8, U.BAD if sc.active() else U.GOOD)
		_draw_scan_timeline(ci, sc)
	for p in players:   # сховався за укриттям — значок над головою
		if not p.is_dead() and _hidden(p) and not scanners.is_empty():
			U.text(ci, p.global_position + Vector2(0, -p.hitbox().size.y - 19), L.t("cover.hidden"), 3.4, U.GOOD)
	if not walk_exit:
		U.text(ci, Vector2(exit_rect.get_center().x, exit_rect.position.y - 14), L.t("lbl.exit"), 6, U.GOOD if exit_is_open else Color("4a5a50"), 0, U.pixel())
	if not started:
		return
	for p in players:
		if p.is_dead():
			continue
		if p.shifting:
			continue
		U.text(ci, p.global_position + Vector2(0, -p.hitbox().size.y - 12), L.t("who.rein" if p.pid == 1 else "who.oven"), 4, p.color)
		if menus.has(p.pid):
			continue
		var sock := socket_for(p)
		if not sock.is_empty():
			var sp: Vector2 = sock[0].socket_pos(sock[1])
			ci.draw_arc(sp, 10.0 + sin(t * 6), 0, TAU, 20, p.color, 1.0)
			var pk: String = "hud.prompt_dive" if sock[0].broken else "hud.prompt_shift"
			U.text(ci, sp + Vector2(0, 14), L.t(pk, [Settings.key_label(1, "act")]), 3.8, Color("ff6a4a") if sock[0].broken else Color("ffcf6b"))
			continue
		var o = nearest_obj(p)
		if o:
			var b := 1.0 if sin(t * 6) > 0 else 0.0
			var r: Rect2 = o.rect().grow(3 + b)
			if o.kind() == "door":   # високі двері — підсвічуємо лише термінал
				r = Rect2(o.anchor() - Vector2(o.size.x / 2 + 3 + b, 12 + b), Vector2(o.size.x + 6 + b * 2, 24 + b * 2))
			ci.draw_rect(r, p.color, false, 1.0)
			U.text(ci, Vector2(o.anchor().x, r.end.y + 6), _prompt(p, o), 3.8, p.color)
	for pp in popups:
		U.text(ci, pp.p, pp.text, 5, pp.col)
	for k in crawlers:
		ci.draw_rect(Rect2(k.p - Vector2(6, 4), Vector2(12, 8)), Color(0.02, 0, 0.03, 0.6))
		if k.blink > 0:
			ci.draw_rect(Rect2(k.p + Vector2(-3, -1), Vector2(2, 1)), Color("ff2040"))
			ci.draw_rect(Rect2(k.p + Vector2(2, -1), Vector2(2, 1)), Color("ff2040"))
	for pid in menus:
		_draw_radial(ci, players[pid - 1], menus[pid])


## До яких дверей зараз іде живлення від генератора.
func gen_targets(g) -> Array:
	var out := []
	for c in conduits:
		if c.from == g and not out.has(c.to):
			out.append(c.to)
	for lk in links:
		if not lk.broken and lk.nodes[0] == g and (lk.nodes[-1] is Door or lk.nodes[-1] is Piston) and not out.has(lk.nodes[-1]):
			out.append(lk.nodes[-1])
	return out


func _holo_box(ci: CanvasItem, center_top: Vector2, lines: Array, border: Color) -> Rect2:
	var w := 0.0
	var h := 3.0
	for ln in lines:
		var sz: float = ln[2]
		w = maxf(w, U.mono().get_string_size(ln[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz * U.zoom)).x / U.zoom)
		h += sz + 2.0
	w += 8
	var r := Rect2(center_top.x - w / 2, center_top.y, w, h)
	ci.draw_rect(r, Color(0.02, 0.03, 0.06, 0.72))
	ci.draw_rect(r, Color(border, 0.55), false, 0.6)
	ci.draw_rect(Rect2(r.position, Vector2(2, 1)), border)
	ci.draw_rect(Rect2(Vector2(r.end.x - 2, r.position.y), Vector2(2, 1)), border)
	var y := r.position.y + 2.5
	for ln in lines:
		var sz: float = ln[2]
		U.text(ci, Vector2(r.get_center().x, y + sz * 0.5), ln[0], sz, ln[1])
		y += sz + 2.0
	return r


func _draw_gen_holo(ci: CanvasItem, g: Generator) -> void:
	var col := g.value_color()
	var targets := gen_targets(g)
	var feed := "→ " + ", ".join(PackedStringArray(targets.map(func(d): return L.obj(d.id)))) if not targets.is_empty() else L.t("holo.unlinked")
	var lines := [
		[L.obj(g.id), U.DIM, 3.6],
		[L.t("holo.reboot") if not g.online() else L.t("holo.out", [g.val]), U.BAD if not g.online() else col, 4.6],
		[U.bin8(g.val), Color(col, 0.7), 3.4],
		[L.t("holo.max_feed", [g.max_val, feed]), U.DIM if not targets.is_empty() else U.WARN, 3.2],
	]
	var r := _holo_box(ci, Vector2(g.anchor().x, g.global_position.y - 36), lines, col)
	ci.draw_line(Vector2(g.anchor().x, r.end.y), Vector2(g.anchor().x, g.global_position.y - 1), Color(col, 0.4), 0.5)


func _draw_door_holo(ci: CanvasItem, d: Door) -> void:
	if d.is_gate():
		return
	var col := d.status_color()
	var lines: Array
	if d.latched:
		lines = [[L.obj(d.id), U.DIM, 3.6], [L.t("holo.open"), U.GOOD, 4.6], [L.kw(d.power), U.GOOD, 3.4]]
	else:
		lines = [[L.obj(d.id), U.DIM, 3.6], [L.t("holo.need", [d.need]), U.INK, 4.6], [L.t("holo.now", [d.power]), col, 4.0], [" ", col, 3.0]]
	var top := Vector2(d.global_position.x - 30, d.anchor().y - 44)
	var r := _holo_box(ci, top, lines, col)
	if not d.latched:   # шкала живлення: клітинка на кожен потрібний kW
		var n := d.need
		var cw := minf(6.0, (r.size.x - 10) / n)
		var x0 := r.get_center().x - cw * n / 2
		for i in n:
			var filled := i < d.power
			ci.draw_rect(Rect2(x0 + i * cw + 0.5, r.end.y - 5, cw - 1, 3), col if filled else Color(1, 1, 1, 0.12))
	ci.draw_line(Vector2(r.end.x, r.get_center().y), Vector2(d.global_position.x - 3, d.anchor().y - 8), Color(col, 0.4), 0.5)


func _opt_label(o: Dictionary) -> String:
	match o.t:
		"ADDR_LINK":
			return L.t("opt.link")
		"UNLINK":
			return L.t("opt.unlink")
		"VECTOR":
			return L.t("opt.vector")
		"NOT":
			return L.t("op.not")
	return o.t


func _draw_radial(ci: CanvasItem, p: Player, m: Dictionary) -> void:
	var o = m.obj
	var c: Vector2 = o.anchor()
	var opts: Array = m.opts
	var n := opts.size()
	var rad := 30.0 * minf(1.0, m.t * 8.0 + 0.3)
	ci.draw_circle(c, rad + 14, Color(0.02, 0.016, 0.05, 0.8))
	ci.draw_arc(c, rad + 14, 0, TAU, 48, Color(p.color, 0.55), 0.6)
	ci.draw_arc(c, 10, 0, TAU, 24, Color(p.color, 0.35), 0.5)
	for i in n:
		var a := -PI / 2 + i * TAU / n
		var pos := c + Vector2(cos(a), sin(a)) * rad
		var o2: Dictionary = opts[i]
		var sel: bool = i == m.sel
		var locked: bool = o2.k == "lock"
		var w: float = _opt_label(o2).length() * 3.4 + 8.0
		var box := Rect2(pos - Vector2(w / 2, 5), Vector2(w, 10))
		ci.draw_rect(box, p.color if sel else Color(0.04, 0.03, 0.09, 0.95))
		ci.draw_rect(box, Color(p.color, 0.3 if locked else 0.85), false, 0.6)
		if sel:
			ci.draw_line(c, c.lerp(pos, 0.6), p.color, 0.8)
		U.text(ci, pos, ("× " if locked else "") + _opt_label(o2), 5.2, Color("05040c") if sel else (Color("5a5670") if locked else U.INK))
	U.text(ci, c + Vector2(0, -2), L.obj(o.id), 4.2, p.color)
	var opt: Dictionary = opts[m.sel]
	var pre := ""
	match opt.k:
		"shl", "shr":
			var v: int = (o.val << opt.n) if opt.k == "shl" else (o.val >> opt.n)
			pre = L.t("radial.preview", [o.val, v])
			if v > o.max_val:
				pre += "  ⚠ " + L.t("reg.overflow")
			elif v < 1:
				pre += "  ⚠ " + L.t("reg.underflow")
		"link":
			pre = L.t("radial.add", [L.obj(o.id)]) if not p.pending.is_empty() else L.t("radial.capture", [L.obj(o.id)])
		"unlink":
			pre = L.t("radial.unlink", [L.obj(o.id)])
		_:
			pre = L.t("radial.ch2")
	U.text(ci, c + Vector2(0, rad + 22), pre, 5, Color("ff6a4a") if pre.contains("⚠") else U.INK)
	var keys := L.t("radial.keys", [Settings.key_label(p.pid, "left"), Settings.key_label(p.pid, "right"), Settings.key_label(p.pid, "act"), Settings.key_label(p.pid, "dash")])
	U.text(ci, c + Vector2(0, rad + 29), keys, 3.6, U.DIM)


# =====================================================================  ART (заглушки під піксель-арт)
## Висота голови ліхтаря: на вулиці — нижче, щоб світло потрапляло в кадр наближеної камери.
## Земля під ліхтарем: верх найвищого solid-а під ним (дах контейнерів) або вулиця.


## Таймлайн сканера над дроном: зелене — безпечно, жовте — попередження, червоне — сканування,
## біла риска — «зараз». Під час зламу (НЕ) — сіра смужка, що спливає. Щоб розраховувати перебіжки.
func _draw_scan_timeline(ci: Node2D, sc: Scanner) -> void:
	var d: Vector2 = sc.drone_pos() + Vector2(0, -15)
	var w := 36.0
	var x0 := d.x - w / 2
	ci.draw_rect(Rect2(x0 - 1, d.y - 1, w + 2, 4), Color(0, 0, 0, 0.6))
	if not sc.active():
		var k: float = clampf(sc.off_t / Scanner.HACK_TIME, 0.0, 1.0)
		ci.draw_rect(Rect2(x0, d.y, w * k, 2), Color(0.55, 0.6, 0.7, 0.9))
		return
	var total := Scanner.SWEEP_T + Scanner.WARN_T + Scanner.SCAN_T
	var ws := w * Scanner.SWEEP_T / total
	var ww := w * Scanner.WARN_T / total
	ci.draw_rect(Rect2(x0, d.y, ws, 2), Color(U.GOOD, 0.85))
	ci.draw_rect(Rect2(x0 + ws, d.y, ww, 2), Color(1.0, 0.8, 0.2, 0.9))
	ci.draw_rect(Rect2(x0 + ws + ww, d.y, w - ws - ww, 2), Color(U.BAD, 0.95))
	var mx := x0 + w * sc.cycle_pos()
	ci.draw_rect(Rect2(mx - 0.5, d.y - 1.5, 1, 5), Color.WHITE)


## Голографічні шеврони над катапультою: показують напрямок поштовху й «біжать» у його бік.
## Вимкнено — без стрілки (стан показує червоний вогник на корпусі).
func _draw_vec_arrow(ci: Node2D, pad: VectorPad) -> void:
	if pad.dir < 0:
		return
	var d: Vector2 = VectorPad.DIRS[pad.dir].normalized()
	var base: Vector2 = pad.global_position + Vector2(0, 10 if pad.ceiling else -10)
	var side := Vector2(-d.y, d.x)
	var t := Time.get_ticks_msec() / 1000.0
	for k in 3:
		var ph := fmod(t * 1.6 + k / 3.0, 1.0)
		var c := base + d * (ph * 12.0)
		var a := sin(ph * PI) * (0.9 if pad.flash < 0.1 else 1.0)
		var tip := c + d * 2.5
		ci.draw_line(c - side * 3.0, tip, Color(U.C1, a), 1.0)
		ci.draw_line(c + side * 3.0, tip, Color(U.C1, a), 1.0)


## Удар кулаком (клавіша «удар»): боти в зоні перед героєм отримують шкоду.
func _exit_tree() -> void:
	Engine.time_scale = 1.0   # стоп-кадр не має пережити вихід у меню


## Стоп-кадр: на мить «заморожує» світ, щоб удар мав вагу. Таймер — у реальному часі;
## відновлює швидкість лише найновіший виклик (два удари поспіль не обрізають один одного).
func hit_stop(duration: float) -> void:
	if not Settings.juice:
		return
	_hs_id += 1
	var my := _hs_id
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	if my == _hs_id:
		Engine.time_scale = 1.0


## Відгук на подію за рівнем важливості: small / medium / large — щоб «сок» був пропорційний.
func feedback(pos: Vector2, tier: String, col := Color(1, 0.85, 0.6)) -> void:
	match tier:
		"small":
			shake = minf(1.0, shake + 0.12)
		"medium":
			shake = minf(1.0, shake + 0.32)
			hit_stop(0.05)
			burst(pos, col, 6, 70.0, 0.25, 60.0, 1.3)
		"large":
			shake = minf(1.0, shake + 0.55)
			hit_stop(0.11)
			burst(pos, col, 16, 130.0, 0.35, 80.0, 1.5)
			flash_w = maxf(flash_w, 0.35)


## Драбини рівня (info.ladders): прямокутник, у якому стоїть герой, або null.
func ladder_at(p) -> Variant:
	for r: Rect2 in info.get("ladders", []):
		if r.has_point(p.global_position + Vector2(0, -6)):
			return r
	return null


## Чи можна тут хапатися за край (рівень може заборонити — напр. у стовпі переходу між частинами).
func no_grab(pos: Vector2) -> bool:
	return level.has_method("no_grab") and level.no_grab(pos)


## Течія під ногами героя (px/с уздовж x; 0 — немає): рівень може «понести» героя (бурхливий потік у трубах).
func current_at(p) -> float:
	return level.current_at(p) if level.has_method("current_at") else 0.0


## Множник швидкості героя від рівня (багнюка, натовп тощо).
func speed_mult(p) -> float:
	return level.speed_mult(p) if level.has_method("speed_mult") else 1.0


func punch(p: Player) -> void:
	if level.has_method("on_punch") and level.on_punch(self, p):
		return
	var hits := director.punch_bots(p.punch_rect(), Player.PUNCH_DMG, p.global_position.x)
	sfx("land" if hits > 0 else "dash")
	if hits > 0:
		p.squash(Vector2(1.15, 0.9))

func is_slick(p: Vector2) -> bool:
	return slick_rects.any(func(r: Rect2): return r.has_point(p))


# ------------------------------------------------------------------ квартали (райони зон)
## Кожна зона рівня — свій квартал зі своїм світлом, туманом, реквізитом і фоном (як зміна сцен у Replaced).
const DISTRICTS := {
	"residential": {"lamp": Color(1.0, 0.72, 0.45), "amb": Color("2a3440"), "fog": Color(0.66, 0.72, 0.8), "pano": 1, "tint": Color(1, 1, 1)},
	"market":      {"lamp": Color(1.0, 0.5, 0.78),  "amb": Color("35263e"), "fog": Color(0.82, 0.62, 0.82), "pano": 2, "tint": Color(1.08, 0.82, 1.02)},
	"substation":  {"lamp": Color(1.0, 0.84, 0.42), "amb": Color("302a1e"), "fog": Color(0.86, 0.78, 0.58), "pano": 3, "tint": Color(1.08, 0.95, 0.72)},
	"warehouse":   {"lamp": Color(0.62, 0.82, 1.0), "amb": Color("1c2836"), "fog": Color(0.6, 0.72, 0.9), "pano": 4, "tint": Color(0.8, 0.9, 1.12)},
}


func district_name(x: float) -> String:
	var i := 0
	for k in zones_list.size():
		if x >= zones_list[k].x:
			i = k
	return districts[i] if i < districts.size() else "residential"


## scenes — список [x0, тип]: street / market / interior / rooftop / depot / tunnel / plaza / alley / canal.
func scene_name(x: float) -> String:
	var n := "street"
	for sp in scenes:
		if x >= sp[0]:
			n = sp[1]
	return n


func district_at(x: float) -> Dictionary:
	return DISTRICTS[district_name(x)]


## Плавне змішування параметра району біля меж зон (±BLEND px) — світло й туман перетікають.
func district_blend(x: float, key: String) -> Color:
	const BLEND := 140.0
	var c: Color = district_at(x)[key]
	for k in range(1, zones_list.size()):
		var bx: float = zones_list[k].x
		if absf(x - bx) < BLEND:
			var t := (x - bx + BLEND) / (2.0 * BLEND)
			return Color(district_at(bx - 1.0)[key]).lerp(district_at(bx + 1.0)[key], smoothstep(0.0, 1.0, t))
	return c

func lamp_ground(lx: float) -> float:
	var g := 230.0
	for r: Rect2 in solids_list:
		if r.position.y > 20 and r.position.y < g and r.size.x > 40 and lx >= r.position.x and lx <= r.end.x:
			g = r.position.y
	return g


func lamp_head(lx: float) -> float:
	var g := lamp_ground(lx)
	return g - 108.0 if g >= 230.0 else g - 48.0   # на дахах/уступах ліхтар нижчий (стеля близько)


func _in_gap(x: float) -> bool:
	for gp in gaps:
		if x >= gp[0] and x < gp[0] + gp[1]:
			return true
	return false


## Вулиця під естакадою: опори, балки, ліхтарі, вивіски, кіоски-підказки. Малюється один раз.
## Кіоски, рамка виходу, чекпоінти — потрібні і в 2D, і в 2.5D.
func _draw_street_common(ci: Node2D) -> void:
	for cv in ([] if use3d else covers):   # укриття від сканера (у 2.5D — 3D-блоки в Env3D)
		U.r(ci, cv.position.x, cv.position.y, cv.size.x, cv.size.y, Color("23202e"))
		U.r(ci, cv.position.x, cv.position.y, cv.size.x, 1, Color("6a6488"))
		for k in range(int(cv.position.x) + 2, int(cv.end.x) - 2, 6):
			U.r(ci, k, cv.position.y + 3, 3, 2, Color("8a6a1a"))
	# кіоски-підказки
	for k in kiosks:
		var p: Vector2 = k.pos
		U.r(ci, p.x - 6, p.y - 22, 12, 22, Color("1a1824"))
		U.r(ci, p.x - 6, p.y - 22, 12, 1, Color("3a3650"))
		U.r(ci, p.x - 4, p.y - 19, 8, 7, Color("06140e"))
		U.r(ci, p.x - 5, p.y - 3, 10, 3, Color("12111a"))
	var e := exit_rect
	if not walk_exit:
		U.r(ci, e.position.x - 5, e.position.y - 8, 5, e.size.y + 8, Color("1d1b2a"))
		U.r(ci, e.end.x, e.position.y - 8, 5, e.size.y + 8, Color("1d1b2a"))
		U.r(ci, e.position.x - 5, e.position.y - 8, e.size.x + 10, 5, Color("1d1b2a"))
	for cp in (checkpoints if info.get("street", true) else []):   # стовпчики чекпоінтів — лише на вулиці
		U.r(ci, cp.x - 2, 222, 4, 8, Color("2b2740"))
		U.r(ci, cp.x - 1, 222, 2, 2, U.GOOD)


func _draw_street(ci: Node2D) -> void:
	if use3d:
		_draw_street_common(ci)
		return
	var steel := Color("15141f")
	var steel_hi := Color("2a2840")
	# опори естакади
	var px := 140.0
	while px < world_w:
		if not _in_gap(px):
			U.r(ci, px - 8, 20, 16, 210, Color("0f0e17"))
			U.r(ci, px - 8, 20, 2, 210, Color("1d1b2c"))
			U.r(ci, px - 12, 20, 24, 6, steel)
			for y in range(40, 220, 22):
				U.r(ci, px - 6, y, 12, 1, Color("0a0910"))
				U.r(ci, px - 4, y + 3, 1, 1, steel_hi)
				U.r(ci, px + 3, y + 3, 1, 1, steel_hi)
		px += 300
	# балки під плитою естакади
	var bx := 0.0
	while bx < world_w:
		if not _in_gap(bx):
			U.r(ci, bx, 20, 40, 5, steel)
			U.r(ci, bx, 25, 40, 1, Color("0a0910"))
			ci.draw_line(Vector2(bx, 25), Vector2(bx + 20, 31), steel, 1.0)
			ci.draw_line(Vector2(bx + 20, 31), Vector2(bx + 40, 25), steel, 1.0)
			U.r(ci, bx + 19, 25, 2, 7, steel)
		bx += 40
	# ліхтарі
	for lx in lamps_list:
		var ground := lamp_ground(lx)
		var hy := lamp_head(lx)
		U.r(ci, lx - 1, hy, 2, ground - hy, Color("12111a"))
		U.r(ci, lx - 3, ground - 4, 6, 4, Color("12111a"))
		U.r(ci, lx - 10, hy - 4, 14, 3, Color("1c1a28"))
		U.r(ci, lx - 9, hy - 1, 8, 2, Color("2a2638"))
		U.r(ci, lx - 8, hy, 6, 1, Color("fff0d0"))
	# табло для неонових вивісок (підвішені до естакади)
	for nz in neon_list:
		var w: float = L.t(nz[1]).length() * 6.4 + 16
		var c: Vector2 = nz[0]
		U.r(ci, c.x - w / 2, c.y - 9, w, 18, Color("0b0a12"))
		U.r(ci, c.x - w / 2, c.y - 9, w, 1, Color("2a2638"))
		U.r(ci, c.x - w / 2 + 6, 20, 1, c.y - 29, Color("2a2638"))
		U.r(ci, c.x + w / 2 - 7, 20, 1, c.y - 29, Color("2a2638"))
	# дрібниці: бочки, бар'єри, сміттєві баки
	var g := U.rng(13)
	var dx := 40.0
	while dx < world_w:
		var ok := not (dx > 290 and dx < 430) and not (dx > 600 and dx < 660) and not (dx > 1180 and dx < 1240) and not (dx > 1440 and dx < 1540)
		var gy := 100.0 if (dx > 420 and dx < 640) else 230.0
		if ok:
			match g.randi() % 4:
				0:
					U.r(ci, dx, gy - 9, 7, 9, Color("2a1f1c"))
					U.r(ci, dx, gy - 7, 7, 1, Color("3d2e28"))
					U.r(ci, dx, gy - 3, 7, 1, Color("3d2e28"))
				1:
					U.r(ci, dx, gy - 6, 16, 6, Color("1c1a24"))
					for k in 4:
						U.r(ci, dx + k * 4, gy - 6, 2, 2, Color("8a6a1a"))
				2:
					U.r(ci, dx, gy - 10, 10, 10, Color("15201c"))
					U.r(ci, dx - 1, gy - 11, 12, 2, Color("1e2c26"))
		dx += g.randf_range(70, 160)
	# яма — край з попереджувальною стрічкою
	for k in range(300, 350, 6):
		U.r(ci, k, 231, 3, 2, Color("8a6a1a"))
	U.r(ci, 300, 233, 50, 40, Color("050408"))
	_draw_street_common(ci)


func _draw_solids(ci: Node2D) -> void:
	if use3d:
		return   # у 2.5D геометрію малює 3D-сцена
	for s: Rect2 in solids_list:
		if s.position.x < 0 or s.position.x >= world_w:
			continue
		var x := s.position.x
		var y := s.position.y
		var w := s.size.x
		var h := s.size.y
		if y == 0 and h == 20:   # плита естакади з отворами
			var sx := 0.0
			while sx < world_w:
				if not _in_gap(sx):
					U.r(ci, sx, 0, 4, 20, Color("0a0911"))
					U.r(ci, sx, 17, 4, 3, Color("1a1826"))
					U.r(ci, sx, 19, 4, 1, Color("2e2a44"))
				sx += 4
			continue
		if h >= 100 and w > 100:  # стос контейнерів
			var cols := [Color("1d2a2c"), Color("2c1d22"), Color("1f2033"), Color("2a2418")]
			var cy := y
			var ci_i := 0
			while cy < y + h:
				var ch := 26.0
				var cc: Color = cols[ci_i % cols.size()]
				U.r(ci, x, cy, w, ch, cc)
				U.r(ci, x, cy, w, 1, cc.lightened(0.25))
				U.r(ci, x, cy + ch - 1, w, 1, cc.darkened(0.5))
				var rx := x + 3
				while rx < x + w - 2:
					U.r(ci, rx, cy + 3, 1, ch - 6, cc.darkened(0.3))
					rx += 4
				U.r(ci, x + 8, cy + 6, 22, 7, cc.darkened(0.35))
				ci_i += 1
				cy += ch
			U.r(ci, x, y, w, 1, Color("6a6488"))
			continue
		if h > 30:   # мокрий асфальт
			U.r(ci, x, y, w, h, Color("0d0d15"))
			U.r(ci, x, y, w, 3, Color("23222f"))
			U.r(ci, x, y, w, 1, Color("4a4666"))
			var g := U.rng(int(x))
			for i in int(w / 30):
				var pw := g.randf_range(8, 30)
				U.r(ci, x + g.randf() * (w - pw), y + g.randf_range(6, 30), pw, 1, Color("1a1a28"))
			continue
		if w <= 20:  # вузька опора / стіна шахти
			U.r(ci, x, y, w, h, Color("12111b"))
			U.r(ci, x, y, 1, h, Color("2a2840"))
			U.r(ci, x + w - 1, y, 1, h, Color("08070d"))
			for yy in range(int(y) + 8, int(y + h), 12):
				U.r(ci, x + 2, yy, w - 4, 1, Color("1d1b2c"))
			continue
		# риштування / платформа
		U.r(ci, x, y, w, h, Color("191826"))
		U.r(ci, x, y, w, 1, Color("5a5480"))
		U.r(ci, x, y + h - 1, w, 1, Color("0b0a12"))
		var rx2 := x + 2
		while rx2 < x + w - 2:
			U.r(ci, rx2, y + 2, 1, h - 3, Color("0f0e18"))
			rx2 += 5
		U.r(ci, x + 2, y + h, 1, 230 - y - h if y + h < 230 else 0, Color("12111b"))
		U.r(ci, x + w - 3, y + h, 1, 230 - y - h if y + h < 230 else 0, Color("12111b"))


# =====================================================================  HUD
func _panel(parent: Control, r: Rect2, border: Color, left_bar := false, right_bar := false) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.024, 0.02, 0.055, 0.85)
	sb.border_color = border
	sb.set_border_width_all(1)
	if left_bar:
		sb.border_width_left = 3
	if right_bar:
		sb.border_width_right = 3
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _lbl(parent: Control, text: String, size: int, col: Color, pos: Vector2, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", font if font else U.mono())
	l.position = pos
	if w > 0 and text != "" and align != HORIZONTAL_ALIGNMENT_LEFT:
		# статичний текст: вирівнюємо вручну за виміряною шириною (надійно для дрібних кеглів)
		var tw := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		l.position.x = pos.x + ((w - tw) / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else w - tw)
	elif w > 0:
		l.custom_minimum_size = Vector2(w, 0)
		l.size = Vector2(w, 0)
		l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.size = Vector2(VW, VH)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	var C := HORIZONTAL_ALIGNMENT_CENTER
	var Rt := HORIZONTAL_ALIGNMENT_RIGHT

	var game := Control.new()
	game.size = Vector2(VW, VH)
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(game)
	ui.game = game
	var overlay := Node2D.new()
	overlay.z_index = 5
	game.add_child(overlay)
	overlay.draw.connect(_draw_hud_overlay.bind(overlay))
	ui.overlay = overlay

	ui.chain = _lbl(game, "", 5, U.C1, Vector2(8, 14))   # компактно: лише смужка здоров'я (керування — у паузі)

	_lbl(game, L.t(info.title), 4, U.DIM, Vector2(0, 6), VW, C)
	ui.zone = _lbl(game, L.t(zones_list[0].title), 6, U.INK, Vector2(0, 12), VW, C)
	ui.msgs = []
	for i in 4:
		ui.msgs.append(_lbl(game, "", 5, U.INK, Vector2(0, 31 + i * 7), VW, C))
	ui.blackout = _lbl(game, "", 5, Color("a090ff"), Vector2(0, 58), VW, C)

	var obj_panel := _panel(game, Rect2(80, VH - 24, VW - 160, 19), Color(1, 1, 1, 0.14))
	ui.obj_panel = obj_panel
	ui.objective = _lbl(obj_panel, "", 5, U.INK, Vector2(4, 1), VW - 168, C)
	ui.objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.objective.size = Vector2(VW - 168, 17)
	ui.objective.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.timer = _lbl(game, "", 4, Color("5a5670"), Vector2(0, VH - 32), VW, C)

	var zc := ColorRect.new()
	zc.color = Color(0.016, 0.012, 0.04, 0.7)
	zc.position = Vector2(0, 100)
	zc.size = Vector2(VW, 44)
	game.add_child(zc)
	ui.zone_card = zc
	ui.zone_card_title = _lbl(zc, "", 8, U.C2, Vector2(0, 10), VW, C, U.pixel())
	ui.zone_card_sub = _lbl(zc, "", 5, U.DIM, Vector2(0, 26), VW, C)

	var bn := ColorRect.new()
	bn.color = Color(0.04, 0.008, 0.024, 0.8)
	bn.position = Vector2(0, 98)
	bn.size = Vector2(VW, 42)
	bn.visible = false
	game.add_child(bn)
	ui.banner = bn
	ui.banner_shadow = _lbl(bn, "", 12, Color(U.C1, 0.5), Vector2(1, 6), VW, C, U.pixel())
	ui.banner_title = _lbl(bn, "", 12, U.BAD, Vector2(0, 6), VW, C, U.pixel())
	ui.banner_sub = _lbl(bn, "", 6, Color("ffd0c0"), Vector2(0, 26), VW, C)

	# ---- екран перемоги
	var win := ColorRect.new()
	win.color = Color(0.016, 0.012, 0.04, 0.82)
	win.size = Vector2(VW, VH)
	win.visible = false
	root.add_child(win)
	ui.win = win
	# коротко: розділ пройдено + назва + клавіші (без статистики й анонсів — як просив гравець)
	# лише «РОЗДІЛ ПРОЙДЕНО» (ENTER / ESC працюють як і раніше, просто без підписів)
	ui.win_title = _lbl(win, L.t("win.done"), 12, U.GOOD, Vector2(0, VH / 2 - 8), VW, C, U.pixel())
	ui.win_stats = _lbl(win, "", 6, U.INK, Vector2(0, 0), VW, C)
	ui.win_stats.visible = false

	dive = GridDive.new()
	dive.game = self
	dive.finished.connect(_on_dive_finished)
	root.add_child(dive)

	story = Story.new()
	story.game = self
	root.add_child(story)


func _update_hud(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	ui.game.visible = started
	_saved_badge = maxf(0.0, _saved_badge - delta)
	if not started:
		return
	if has_meta("trailer"):   # режим зйомки відео: прибираємо інтерфейс, лишаємо банери й термінал
		for c in ui.game.get_children():
			if c != ui.banner and c != ui.overlay:
				c.visible = false
		hint = {}
		story.visible = false
		if not has_meta("show_alert"):
			_alert_shown = 0.0
	ui.zone.text = L.t(zones_list[zone - 1].title)
	ui.chain.text = L.t("hud.chain", [" → ".join(PackedStringArray(players[0].pending.map(func(n): return L.obj(n.id))))]) if not players[0].pending.is_empty() else ""
	var my := 52.0 if story.talking() else 0.0      # повідомлення під діалогом
	for i in 4:
		var l: Label = ui.msgs[i]
		l.position.y = 31 + i * 7 + my
		if i < msgs.size():
			l.text = msgs[i].text
			l.add_theme_color_override("font_color", msgs[i].col)
			l.modulate.a = clampf(msgs[i].t * 2, 0, 1) * (1.0 - i * 0.18)
		else:
			l.text = ""
	var obj := _objective()   # підказка-мета: 3 с після зміни, далі зникає
	if obj != _obj_last:
		_obj_last = obj
		_obj_t = 3.5
	_obj_t = maxf(_obj_t - delta, 0.0)
	ui.objective.text = "▸ " + obj
	ui.obj_panel.visible = _obj_t > 0.0 and obj != "" and not has_meta("trailer")
	ui.obj_panel.modulate.a = clampf(_obj_t * 2.0, 0, 1)
	ui.overlay.queue_redraw()
	ui.timer.text = "%s  ·  %s" % [_fmt_time(run_time), L.t("hud.exc", [exceptions])]
	ui.timer.visible = term.is_empty() and not has_meta("trailer")
	ui.blackout.text = L.t("hud.blackout", [blackout]) if blackout > 0 else ""
	ui.zone_card.visible = zone_card > 0 and banner.is_empty() and not has_meta("trailer") and not story.talking() and story.card.is_empty()
	if ui.zone_card.visible:
		ui.zone_card.modulate.a = clampf(minf(zone_card, 4.0 - zone_card) * 2.0, 0, 1)
		ui.zone_card_title.text = L.t(zones_list[zone - 1].title)
		ui.zone_card_title.add_theme_color_override("font_color", [U.C2, U.C1, Color("ff6a4a"), Color("b48cff")][(zone - 1) % 4])
		ui.zone_card_sub.text = L.t(zones_list[zone - 1].sub)
	ui.banner.visible = not banner.is_empty()
	if ui.banner.visible:
		var gl := randf_range(-3, 3) if randf() < 0.2 else 0.0
		ui.banner_title.text = banner.title
		ui.banner_title.position.x = gl
		ui.banner_title.add_theme_color_override("font_color", banner.col)
		ui.banner_shadow.text = banner.title
		ui.banner_shadow.position.x = gl + 1.5
		ui.banner_sub.text = banner.sub


func _str(ci: CanvasItem, pos: Vector2, text: String, size: int, col: Color, font: Font = null) -> float:
	var f := font if font else U.mono()
	ci.draw_string(f, pos + Vector2(0, size * 0.85), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _draw_hud_overlay(ci: Node2D) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if _fade > 0.0:   # перехід між частинами розділу
		ci.draw_rect(Rect2(-10, -10, VW + 20, VH + 20), Color(0, 0, 0, _fade))
	# --- здоров'я (у режимі зйомки відео — без нього)
	for p in ([] if has_meta("trailer") else players):
		var k: float = clampf(p.hp / Player.MAX_HP, 0.0, 1.0)
		var w := 60.0
		var x0 := 8.0
		var col := U.GOOD if k > 0.5 else (Color(1.0, 0.75, 0.2) if k > 0.25 else U.BAD)
		ci.draw_rect(Rect2(x0 - 1, 7, w + 2, 4), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(x0, 8, w * k, 2), col)
	# --- значок автозбереження
	if _saved_badge > 0:
		var a := clampf(_saved_badge, 0, 1)
		var bp := Vector2(VW - 74, VH - 36)
		ci.draw_arc(bp + Vector2(4, 4), 3.5, t * 6.0, t * 6.0 + 4.0, 10, Color(U.GOOD, a), 1.2)
		_str(ci, bp + Vector2(11, 0.5), L.t("save.saved"), 5, Color(U.GOOD, a))
	# --- шкала тривоги системи (наслідки помилок)
	_alert_shown = lerpf(_alert_shown, director.alert, 0.1)
	if _alert_shown > 0.5 or not director.active.is_empty() or director.threat > 0:
		var bw := 90.0
		var bx := VW / 2 - bw / 2
		var by := 21.0
		var ac := U.GOOD.lerp(U.WARN, clampf(_alert_shown / 50.0, 0, 1)).lerp(U.BAD, clampf((_alert_shown - 50.0) / 50.0, 0, 1))
		ci.draw_rect(Rect2(bx, by, bw, 3), Color(1, 1, 1, 0.1))
		ci.draw_rect(Rect2(bx, by, bw * _alert_shown / 100.0, 3), ac)
		var lbl := "%s %d%%" % [L.t("hud.alert"), int(_alert_shown)]
		if director.threat > 0:
			lbl += "  ·  ▲%d" % director.threat
		_str(ci, Vector2(bx + bw + 4, by - 2.5), lbl, 4, ac)
		var evs := PackedStringArray()
		for ev in director.active:
			evs.append(L.t("ev." + ev))
		if not evs.is_empty():
			var et := " · ".join(evs)
			var ew := U.mono().get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, 4).x
			_str(ci, Vector2(VW / 2 - ew / 2, by + 4), et, 4, Color(1, 1, 1, 0.55 + sin(t * 4) * 0.2))
	# --- записка техніка
	if not hint.is_empty():
		var w := 176.0
		var body: String = L.t(hint.key)
		var shown := body.substr(0, int(hint_t * 70.0))
		var f := U.mono()
		var th := f.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, w - 12, 5).y
		var r := Rect2(6, 48, w, th + 18)
		ci.draw_rect(r, Color(0.01, 0.05, 0.03, 0.88))
		ci.draw_rect(r, Color(U.GOOD, 0.5), false, 1.0)
		ci.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), U.GOOD)
		_str(ci, r.position + Vector2(8, 3), L.t("note.title", [hint.n]), 5, U.GOOD)
		ci.draw_multiline_string(f, r.position + Vector2(8, 16), shown, HORIZONTAL_ALIGNMENT_LEFT, w - 12, 5, -1, Color("cfeedd"))
	# --- термінал синтаксису P2
	if term.is_empty():
		return
	if term.get("mode", "gen") == "switch":
		_draw_switch_terminal(ci, t)
		return
	var g: Generator = term.gen
	var cx := VW / 2
	var w2 := 300.0
	var r2 := Rect2(cx - w2 / 2, 172, w2, 64)
	ci.draw_rect(r2, Color(0.03, 0.01, 0.05, 0.93))
	ci.draw_rect(r2, Color(U.C2, 0.7), false, 1.0)
	ci.draw_rect(Rect2(r2.position, Vector2(w2, 10)), Color(U.C2, 0.85))
	_str(ci, r2.position + Vector2(5, 1.5), L.t("term.title", [L.obj(g.id)]), 6, Color("12020f"))
	var mx := L.t("term.max", [g.max_val])
	var mw := U.mono().get_string_size(mx, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
	_str(ci, Vector2(r2.end.x - mw - 5, r2.position.y + 2), mx, 5, Color("12020f"))
	var y := r2.position.y + 14
	_str(ci, Vector2(r2.position.x + 6, y), L.t("term.now", [U.bin8(g.val), g.val]), 5, U.DIM)
	y += 10
	var x := r2.position.x + 6
	x += _str(ci, Vector2(x, y), L.t("term.expr"), 8, U.INK)
	var op: String = L.t("op.not") if TERM_OPS[term.op] == "NOT" else TERM_OPS[term.op]
	var ow := U.mono().get_string_size(op, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	ci.draw_rect(Rect2(x - 1, y, ow + 2, 10), Color(U.C2, 0.9) if (TERM_OPS[term.op] != "NOT" or unlock_not) else Color(0.3, 0.3, 0.4))
	x += _str(ci, Vector2(x, y), op, 8, Color("12020f")) + 4
	x += _str(ci, Vector2(x, y), term.num, 8, Color.WHITE)
	if fmod(t, 0.8) < 0.45:
		ci.draw_rect(Rect2(x + 1, y + 1, 4, 8), U.C2)
	y += 14
	var pv := _term_preview()
	_str(ci, Vector2(r2.position.x + 6, y), pv.text, 5, pv.col)
	y += 11
	ci.draw_rect(Rect2(r2.position.x + 4, y - 2, w2 - 8, 0.6), Color(1, 1, 1, 0.12))
	_str(ci, Vector2(r2.position.x + 6, y), L.t("term.help", [Settings.key_label(2, "act"), Settings.key_label(2, "dash")]), 4, U.DIM)


## Логічний перемикач (P2 «НЕ» на фазовій групі, полі гравітації чи сканері).
func _draw_switch_terminal(ci: Node2D, t: float) -> void:
	var o = term.gen
	var cx := VW / 2
	var w2 := 260.0
	var r2 := Rect2(cx - w2 / 2, 178, w2, 54)
	ci.draw_rect(r2, Color(0.03, 0.01, 0.05, 0.93))
	ci.draw_rect(r2, Color(U.C2, 0.7), false, 1.0)
	ci.draw_rect(Rect2(r2.position, Vector2(w2, 10)), Color(U.C2, 0.85))
	_str(ci, r2.position + Vector2(5, 1.5), L.t("term.switch_title", [L.obj(o.id)]), 6, Color("12020f"))
	var y := r2.position.y + 14
	_str(ci, Vector2(r2.position.x + 6, y), L.t("term.state", [o.state_text()]), 5, U.DIM)
	y += 10
	var x := r2.position.x + 6
	x += _str(ci, Vector2(x, y), L.t("term.switch_expr"), 8, U.INK)
	var op := L.t("op.not")
	var ow := U.mono().get_string_size(op, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	ci.draw_rect(Rect2(x - 1, y, ow + 2, 10), Color(U.C2, 0.9))
	x += _str(ci, Vector2(x, y), op, 8, Color("12020f")) + 4
	x += _str(ci, Vector2(x, y), L.t("term.state_word"), 8, Color.WHITE)
	if fmod(t, 0.8) < 0.45:
		ci.draw_rect(Rect2(x + 1, y + 1, 4, 8), U.C2)
	y += 14
	var pv := _term_preview()
	_str(ci, Vector2(r2.position.x + 6, y), pv.text, 5, pv.col)
	y += 9
	_str(ci, Vector2(r2.position.x + 6, y), L.t("term.switch_help", [Settings.key_label(2, "act"), Settings.key_label(2, "dash")]), 4, U.DIM)


func _objective() -> String:
	return level.objective(self)


func _fmt_time(t: float) -> String:
	return "%d:%02d.%d" % [int(t / 60), int(t) % 60, int(t * 10) % 10]


func sfx(name: String) -> void:
	Audio.play(name)


# =====================================================================  ПОДІЇ
func popup(pos: Vector2, text: String, col: Color) -> void:
	popups.append({"p": pos, "text": text, "col": col, "t": 1.6})


func set_banner(title: String, sub: String, col: Color, t: float) -> void:
	banner = {"title": title, "sub": sub, "col": col, "t": t}


## Банер події погоди / наслідків (коротший, ніж банер винятку).
func event_banner(title: String, sub: String, col: Color) -> void:
	set_banner(title, sub, col, 2.6)


# ---------------------------------------------------------------- введення
func _lh(pid: int, a: String) -> bool:
	return Input.is_action_pressed("p%d_%s" % [pid, a])


func _lj(pid: int, a: String) -> bool:
	return Input.is_action_just_pressed("p%d_%s" % [pid, a])


## Утримується дія гравця.
func held(pid: int, a: String) -> bool:
	return _lh(pid, a)


func just(pid: int, a: String, _phys := false) -> bool:
	return _lj(pid, a)


# ---------------------------------------------------------------- погода → візуал
func _update_weather_visuals(delta: float) -> void:
	var storm := director.is_on("storm")
	var target := AMBIENT * (0.7 if storm else 1.0)
	if director.is_on("acid"):
		target = target.lerp(Color(0.3, 0.45, 0.25), 0.35)
	if blackout <= 0:
		canvas_mod.color = canvas_mod.color.lerp(target, minf(1.0, delta * 2.0))
	for fg in foregrounds:
		fg.rain_mult = director.rain_amount() if info.get("street", true) else 0.0   # під землею дощу нема
		fg.street = info.get("street", true)
		fg.acid = director.is_on("acid")
	for bd in backdrops:
		bd.fog_mult = 2.2 if director.is_on("fog") else 1.0
	if env3d:
		env3d.set_weather(2.2 if director.is_on("fog") else 1.0, director.is_on("storm"), director.is_on("acid"), flash_w)
	if post_mat:
		post_mat.set_shader_parameter("bloom_strength", 0.35 if use3d else 0.55)
		post_mat.set_shader_parameter("aberration", 6.0 if director.is_on("glitch") else 0.8)
		post_mat.set_shader_parameter("flash", flash_w * 0.12)
