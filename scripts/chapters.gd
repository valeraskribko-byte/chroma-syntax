extends RefCounted
class_name Chapters
## Структура сюжетних розділів (див. STORY.md). level = номер рівня-файлу, 0 — ще в розробці.

const LIST := [
	{"id": 0, "level": 9, "title": "chT.title", "sub": "chT.sub", "desc": "chT.desc"},   # ярус 1 — одна карта: Тюрма → Труби → Цистерна → Костниця (level_09 складає рівні 5–8)
	{"id": 1, "level": 0, "title": "chA.title", "sub": "chA.sub", "desc": "chA.desc"},   # «Провулок» видалено; слот лишено, щоб не зсунути номери розділів у сейвах
	{"id": 2, "level": 1, "title": "ch0.title", "sub": "ch0.sub", "desc": "ch0.desc"},
	{"id": 3, "level": 2, "title": "ch1.title", "sub": "ch1.sub", "desc": "ch1.desc"},
	{"id": 4, "level": 3, "title": "ch2.title", "sub": "ch2.sub", "desc": "ch2.desc"},   # заготовка: довга локація для бігу
	{"id": 5, "level": 0, "title": "ch3.title", "sub": "ch3.sub", "desc": "ch3.desc"},
	{"id": 6, "level": 0, "title": "ch4.title", "sub": "ch4.sub", "desc": "ch4.desc"},
]


static func by_level(level: int) -> Dictionary:
	for c in LIST:
		if c.level == level or level in c.get("more", []):
			return c
	return LIST[0]


static func playable(id: int) -> bool:
	return id >= 0 and id < LIST.size() and LIST[id].level > 0


## Наступний розділ, що має рівень (або -1).
static func next_of(id: int) -> int:
	for c in LIST:
		if c.id > id and c.level > 0:
			return c.id
	return -1
