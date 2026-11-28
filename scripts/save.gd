extends Node
## Автозавантаження «Save»: 3 слоти збереження (user://save_N.json).
## Зберігаємо: розділ, зону-чекпойнт, прапорці рівня (що вже полагоджено/зруйновано),
## зіграні сюжетні сцени, відкриті розділи, час і кількість смертей.
## Автозбереження — на кожному чекпойнті (нова зона), після ремонту в мережі й після розділу.

const SLOTS := 3
const VERSION := 1

var slot := 0                 # активний слот (0 — гра без збереження: тести, мережа)
var data := {}                # стан активного слота
var pending_load := false     # main має відновити стан зі збереження


func path(n: int) -> String:
	return "user://save_%d.json" % n


func exists(n: int) -> bool:
	return FileAccess.file_exists(path(n))


func read(n: int) -> Dictionary:
	if not exists(n):
		return {}
	var f := FileAccess.open(path(n), FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _write() -> void:
	if slot <= 0:
		return
	data.version = VERSION
	data.updated = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))


func delete(n: int) -> void:
	if exists(n):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(n)))


## Найсвіжіший слот (для «Продовжити») або 0.
func latest() -> int:
	var best := 0
	var t := -1
	for n in range(1, SLOTS + 1):
		var d := read(n)
		if not d.is_empty() and int(d.get("updated", 0)) > t:
			t = int(d.get("updated", 0))
			best = n
	return best


## Нова гра в слоті n.
func new_game(n: int) -> void:
	slot = n
	data = {"chapter": 0, "zone": 1, "flags": {}, "fired": [], "unlocked": 0,
		"time": 0.0, "deaths": 0, "created": int(Time.get_unix_time_from_system())}
	_write()
	pending_load = false
	_apply_to_settings()


## Завантажити слот n (main відновить зону й прапорці).
func load_slot(n: int) -> bool:
	var d := read(n)
	if d.is_empty():
		return false
	slot = n
	data = d
	pending_load = true
	_apply_to_settings()
	return true


## Почати розділ (із меню «Розділи») у поточному слоті.
func start_chapter(ch: int) -> void:
	data.chapter = ch
	data.erase("level")
	data.zone = 1
	data.flags = {}
	data.fired = []
	pending_load = false
	_write()
	_apply_to_settings()


func _apply_to_settings() -> void:
	var ch: Dictionary = Chapters.LIST[clampi(int(data.get("chapter", 0)), 0, Chapters.LIST.size() - 1)]
	Settings.level = ch.level if ch.level > 0 else 1
	if int(data.get("level", 0)) in ch.get("more", []):   # усередині розділу — з того рівня, де зупинився
		Settings.level = int(data.level)


## Наступний рівень того самого розділу: продовжувати з нього (без «РОЗДІЛ ПРОЙДЕНО»).
func level_done(g, next: int) -> void:
	if slot <= 0:
		return
	data.time = float(data.get("time", 0.0)) + g.run_time - g.saved_time
	g.saved_time = g.run_time
	data.level = next
	data.zone = 1
	data.flags = {}
	data.fired = []
	_write()


func unlocked() -> int:
	return int(data.get("unlocked", 0)) if not data.is_empty() else 0


# ---------------------------------------------------------------- виклики з гри
## Чекпойнт: зберегти зону, прапорці рівня та зіграні сцени.
func checkpoint(g) -> void:
	if slot <= 0:
		return
	data.zone = g.zone
	data.flags = g.level.save_flags(g) if g.level.has_method("save_flags") else {}
	data.fired = g.level._fired.keys() if "_fired" in g.level else []
	data.time = float(data.get("time", 0.0)) + g.run_time - g.saved_time
	g.saved_time = g.run_time
	_write()
	g.on_saved()


func death() -> void:
	if slot > 0:
		data.deaths = int(data.get("deaths", 0)) + 1


## Розділ пройдено: відкрити наступний і зберегти його як точку продовження.
func chapter_done(g) -> void:
	if slot <= 0:
		return
	data.time = float(data.get("time", 0.0)) + g.run_time - g.saved_time
	g.saved_time = g.run_time
	var cur := int(data.get("chapter", 0))
	var nxt := Chapters.next_of(cur)
	if nxt >= 0:
		data.unlocked = maxi(unlocked(), nxt)
		data.chapter = nxt
		data.erase("level")
		data.zone = 1
		data.flags = {}
		data.fired = []
	else:
		data.done = true
	_write()


## Короткий опис слота для меню.
func summary(n: int) -> String:
	var d := read(n)
	if d.is_empty():
		return L.t("save.empty", [n])
	var ch: Dictionary = Chapters.LIST[clampi(int(d.get("chapter", 0)), 0, Chapters.LIST.size() - 1)]
	var t := int(d.get("time", 0.0))
	return L.t("save.slot", [n, L.t(ch.title), t / 3600, (t / 60) % 60, int(d.get("deaths", 0))])
