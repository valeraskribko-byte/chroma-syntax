extends Node2D
class_name GravityField
## Поле гравітації (Розділ 2, «НЕ»): усередині поля гравітація вниз ↔ вгору.
## Керується з консолі біля краю поля.

var id := "GRV"
var field := Rect2()
var console_pos := Vector2.ZERO
var dir := 1
var _t := 0.0


func setup(p_id: String, r: Rect2, p_console: Vector2) -> void:
	id = p_id
	field = r
	console_pos = p_console
	name = p_id


func kind() -> String:
	return "grav"


func anchor() -> Vector2:
	return console_pos + Vector2(0, -14)


func rect() -> Rect2:
	return Rect2(console_pos + Vector2(-6, -22), Vector2(12, 22))


func state_text() -> String:
	return L.t("state.grav_down") if dir > 0 else L.t("state.grav_up")


func contains(p: Vector2) -> bool:
	return field.has_point(p)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# консоль
	var cp := console_pos
	draw_rect(Rect2(cp + Vector2(-6, -22), Vector2(12, 22)), Color("1c1830"))
	draw_rect(Rect2(cp + Vector2(-4, -19), Vector2(8, 6)), Color(U.C2, 0.6))
	U.text(self, cp + Vector2(0, -16), "↓" if dir > 0 else "↑", 4.0, Color.WHITE, 0, U.pixel())
	# межі поля
	var c := Color("b48cff")
	var vis := Rect2(field.position.x, maxf(field.position.y, 20.0), field.size.x, field.end.y - maxf(field.position.y, 20.0))
	draw_rect(vis, Color(c, 0.05))
	draw_line(vis.position, Vector2(vis.position.x, vis.end.y), Color(c, 0.4), 1.0)
	draw_line(Vector2(vis.end.x, vis.position.y), vis.end, Color(c, 0.4), 1.0)
	# стрілки потоку
	var g := U.rng(3)
	for i in 40:
		var x := vis.position.x + g.randf() * vis.size.x
		var sp := g.randf_range(30, 60)
		var y := fposmod(g.randf() * vis.size.y + _t * sp * dir, vis.size.y) + vis.position.y
		var a := 0.25 + 0.2 * sin(_t * 3.0 + i)
		draw_line(Vector2(x, y), Vector2(x, y - 6 * dir), Color(c, a), 1.0)
		draw_rect(Rect2(x - 0.5, y - 0.5, 1, 1), Color(c, a + 0.3))
