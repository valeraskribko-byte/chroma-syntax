extends RefCounted
## ПРОЛОГ · «Ніч Служіння» (рівень 01). Сюжет — STORY.md.
## Рейн (P1): SHIFT кабелями + нитка благодаті (Address_Link). Овен (P2): літургія зсуву.

const W := 1900.0


func info() -> Dictionary:
	return {
		"n": 1,
		"title": "hud.level",
		"world_w": W,
		"solids": [
			Rect2(-20, 0, 20, 270), Rect2(W, 0, 20, 270), Rect2(0, 0, W, 20),
			Rect2(0, 230, 300, 40), Rect2(350, 230, 70, 40), Rect2(420, 100, 220, 170), Rect2(640, 230, W - 640, 40),
			Rect2(120, 196, 44, 7), Rect2(205, 170, 44, 7), Rect2(384, 20, 14, 165),
			Rect2(780, 188, 40, 7), Rect2(868, 130, 64, 7), Rect2(1600, 196, 40, 7),
		],
		"lamps": [60, 250, 560, 760, 1060, 1290, 1600, 1780],
		"neon": [
			[Vector2(190, 96), "neon.entry", Color("ff3df0")],
			[Vector2(1090, 92), "neon.district", Color("2ef2ff")],
			[Vector2(1660, 96), "neon.exception", Color("ff4a3d")],
		],
		"gaps": [[330, 40], [700, 36], [1110, 44], [1400, 30]],
		"checkpoints": [Vector2(35, 230), Vector2(655, 230), Vector2(1241, 230)],
		"exit_rect": Rect2(1822, 168, 44, 62),
		"districts": ["residential", "market", "warehouse"],   # квартал кожної зони
		"zones": [
			{"x": 0.0, "title": "zone1", "sub": "zone1_sub"},
			{"x": 642.0, "title": "zone2", "sub": "zone2_sub"},
			{"x": 1222.0, "title": "zone3", "sub": "zone3_sub"},
		],
		"kiosks": [
			{"pos": Vector2(92, 230), "key": "note.1", "n": 1},
			{"pos": Vector2(540, 100), "key": "note.2", "n": 2},
			{"pos": Vector2(745, 230), "key": "note.3", "n": 3},
			{"pos": Vector2(1110, 230), "key": "note.5", "n": 4},
			{"pos": Vector2(1290, 230), "key": "note.4", "n": 5},
		],
		"covers": [],
		"unlock_vector": false,
		"unlock_not": false,
		"win_next": "win.next",
		# вступна заставка: ілюстрація (art/story/<art>.png або процедурна) + текст
		"intro": [
			{"art": "city", "key": "intro.1"},
			{"art": "church", "key": "intro.2"},
			{"art": "core", "key": "intro.3"},
			{"art": "window", "key": "intro.4"},
			{"art": "door", "key": "intro.5", "who": "deya"},
			{"art": "transport", "key": "intro.6"},
			{"art": "rein", "key": "intro.7", "who": "rein"},
		],
	}


## Сюжетні сцени прологу: [хто, ключ тексту].
const BEATS := {
	"start": [["rein", "dlg.start.1"], ["oven", "dlg.start.2"], ["rein", "dlg.start.3"], ["oven", "dlg.start.4"],
		["rein", "dlg.start.5"], ["oven", "dlg.start.6"]],
	"cable": [["oven", "dlg.cable.1"], ["rein", "dlg.cable.2"]],
	"shift": [["rein", "dlg.shift.1"], ["lira_voice", "dlg.shift.2"], ["rein", "dlg.shift.3"]],
	"door1": [["oven", "dlg.door1.1"]],
	"door1open": [["oven", "dlg.door1open.1"], ["rein", "dlg.door1open.2"]],
	"zone2": [["oven", "dlg.zone2.1"], ["rein", "dlg.zone2.2"]],
	"linked": [["rein", "dlg.linked.1"], ["oven", "dlg.linked.2"]],
	"zone3": [["oven", "dlg.zone3.1"], ["rein", "dlg.zone3.2"], ["oven", "dlg.zone3.3"], ["rein", "dlg.zone3.4"]],
	"overflow": [["oven", "dlg.overflow.1"], ["metis", "dlg.overflow.2"], ["rein", "dlg.overflow.3"], ["oven", "dlg.overflow.4"]],
	"exit": [["lira_voice", "dlg.exit.1"], ["rein", "dlg.exit.2"], ["oven", "dlg.exit.3"]],
	"lift": [["oven", "dlg.lift.1"], ["rein", "dlg.lift.2"], ["oven", "dlg.lift.3"]],
	"fixed": [["rein", "dlg.fixed.1"], ["oven", "dlg.fixed.2"]],
	"divefail": [["oven", "dlg.divefail.1"]],
}

var lift_fixed := false

var _fired := {}
var _t := 0.0


func story_lines(id: String) -> Array:
	return BEATS.get(id, [])


func build(g) -> void:
	var g1 = g.add_gen("GEN_01", Vector2(466, 78))
	g.add_gen("GEN_02", Vector2(684, 208))
	g.add_gen("GEN_03", Vector2(1374, 208))
	var d1 = g.add_door("DOOR_01", Rect2(620, 20, 14, 80), 2, 86)
	g.add_door("DOOR_02", Rect2(1200, 20, 16, 210), 4, 200)
	g.add_reflector("RFL_01", Vector2(892, 112))
	g.add_hazard(Rect2(957, 176, 6, 54), "laser")
	g.add_hazard(Rect2(300, 256, 50, 14), "spikes")
	g.add_debris(Rect2(1470, 20, 50, 210))
	g.add_conduit(g1, d1, PackedVector2Array([Vector2(474, 99), Vector2(612, 99), Vector2(612, 88), Vector2(620, 88)]))
	# кабелі благодаті для SHIFT: з вулиці на дах і на вежу Сторожі
	g.add_cable("CBL_01", PackedVector2Array([Vector2(258, 224), Vector2(258, 60), Vector2(440, 60), Vector2(440, 94)]))
	g.add_cable("CBL_02", PackedVector2Array([Vector2(800, 224), Vector2(800, 96), Vector2(922, 96), Vector2(922, 124)]))
	# лінія живлення підйомника — перебита вибухом; Рейн лагодить її зсередини (GridDive)
	var lift = g.add_cable("CBL_LIFT", PackedVector2Array([Vector2(1700, 224), Vector2(1700, 120), Vector2(1844, 120), Vector2(1844, 160)]))
	lift.broken = true
	lift.on_fixed = func(): lift_fixed = true


func objective(g) -> String:
	var d1 = g.doors[0]
	var d2 = g.doors[1]
	if g.zone == 1:
		var on_plateau: bool = g.players.any(func(p): return p.global_position.x > 420 and p.global_position.y <= 101)
		if not on_plateau:
			return L.t("obj.z1a")
		if not d1.latched:
			return L.t("obj.z1b", [Settings.key_label(2, "act")])
		return L.t("obj.z1c")
	if g.zone == 2:
		if d2.latched:
			return L.t("obj.z2c")
		var has_link: bool = g.links.any(func(lk): return not lk.broken and lk.nodes[-1] == d2)
		if not has_link:
			return L.t("obj.z2a", [Settings.key_label(1, "act")])
		return L.t("obj.z2b")
	if g.debris_alive:
		return L.t("obj.z3a")
	if not lift_fixed:
		return L.t("obj.z3c", [Settings.key_label(1, "act")])
	return L.t("obj.z3b")


func exit_open(g) -> bool:
	return not g.debris_alive and lift_fixed


## Збереження: що вже зроблено на рівні.
func save_flags(g) -> Dictionary:
	return {"debris": not g.debris_alive, "lift": lift_fixed}


func restore(g, f: Dictionary) -> void:
	if f.get("debris", false) and g.debris_alive:
		g.debris_alive = false
		g.debris.remove_quiet()
	if f.get("lift", false):
		g.by_id("CBL_LIFT").fix()


func on_event(g, ev: String) -> void:
	if not g.story_enabled:
		return
	match ev:
		"dive_ok":
			_beat(g, "fixed")
		"dive_fail":
			_beat(g, "divefail")


func overflow_intended(g, gen) -> bool:
	return gen.id == "GEN_03"


func _beat(g, id: String) -> void:
	if _fired.has(id):
		return
	_fired[id] = true
	g.story_beat(id)


func update(g, delta: float) -> void:
	if not g.story_enabled:
		return
	_t += delta
	var p1 = g.players[0]
	if _t > 4.2:      # після заставки розділу
		_beat(g, "start")
	if _fired.has("start") and _t > 12.0 and p1.global_position.distance_to(Vector2(258, 224)) < 70:
		_beat(g, "cable")
	if g.shift_count > 0:
		_beat(g, "shift")
	var d1 = g.doors[0]
	var on_plateau: bool = g.players.any(func(p): return p.global_position.x > 420 and p.global_position.y <= 101)
	if on_plateau and not d1.latched:
		_beat(g, "door1")
	if d1.latched:
		_beat(g, "door1open")
	if g.zone >= 2:
		_beat(g, "zone2")
	if g.links.any(func(lk): return not lk.broken and lk.nodes[-1] == g.doors[1]):
		_beat(g, "linked")
	if g.zone >= 3:
		_beat(g, "zone3")
	if not g.debris_alive and not _fired.has("overflow"):
		_beat(g, "overflow")
		g.director.trigger("neon")      # гасне світло кварталу — ціна шляху
	if not g.debris_alive and g.players.any(func(p): return p.global_position.x > 1560):
		_beat(g, "lift")
	if g.exit_is_open and g.players.any(func(p): return not p.is_dead() and g.exit_rect.intersects(p.hitbox())):
		_beat(g, "exit")


func next_level() -> int:
	return 2
