extends StaticBody2D
class_name PhaseBlock
## Фазовий блок (Розділ 2, інструмент P2 «НЕ»). Блоки однієї групи перемикаються разом:
## тверде ↔ прохідне. Якщо блок стає твердим, а всередині гравець — його виштовхує (або розчавлює).

var id := "PH"
var group := "A"
var size := Vector2(14, 210)
var solid := true
var main: Node
var _cs: CollisionShape2D
var _t := 0.0


func setup(p_id: String, r: Rect2, p_group: String, p_solid: bool, p_main: Node) -> void:
	id = p_id
	position = r.position
	size = r.size
	group = p_group
	solid = p_solid
	main = p_main
	name = p_id


func _ready() -> void:
	collision_layer = 1
	_cs = CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size
	_cs.shape = rs
	_cs.position = size / 2
	_cs.disabled = not solid
	add_child(_cs)


func kind() -> String:
	return "phase"


func anchor() -> Vector2:
	return rect().get_center()


func rect() -> Rect2:
	return Rect2(global_position, size)


func state_text() -> String:
	return L.t("state.solid") if solid else L.t("state.phase")


func set_solid(v: bool) -> void:
	if v == solid:
		return
	solid = v
	_cs.set_deferred("disabled", not v)
	if v and main:
		main.phase_eject(self)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := U.C2
	if solid:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.07, 0.22, 0.95))
		var y := 3.0
		while y < size.y:   # штрихування
			draw_rect(Rect2(1, y, size.x - 2, 1), Color(c, 0.16))
			y += 5.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.9), false, 1.0)
	else:
		var a := 0.35 + 0.25 * sin(_t * 9.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.06))
		var d := 0.0
		var per := 2.0 * (size.x + size.y)
		var off := fmod(_t * 20.0, 6.0)
		d = off
		while d < per:   # пунктирний контур
			var p := _perim(d)
			draw_rect(Rect2(p - Vector2(0.5, 0.5), Vector2(1.5, 1.5)), Color(c, a))
			d += 6.0
	U.text(self, Vector2(size.x * 0.5, minf(10.0, size.y * 0.5)), group, 4.5, Color(c, 0.9 if solid else 0.5), 0, U.pixel())


func _perim(d: float) -> Vector2:
	if d < size.x:
		return Vector2(d, 0)
	d -= size.x
	if d < size.y:
		return Vector2(size.x, d)
	d -= size.y
	if d < size.x:
		return Vector2(size.x - d, size.y)
	d -= size.x
	return Vector2(0, size.y - d)
