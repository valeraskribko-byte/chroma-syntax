extends Node2D
class_name RemoteConsole
## Віддалений пульт генератора: P2 відкриває термінал генератора, не підходячи до нього.

var id := "CON"
var target: Node


func setup(p_id: String, pos: Vector2, p_target: Node) -> void:
	id = p_id
	position = pos
	target = p_target
	name = p_id


func kind() -> String:
	return "console"


func anchor() -> Vector2:
	return global_position + Vector2(0, -14)


func rect() -> Rect2:
	return Rect2(global_position + Vector2(-6, -22), Vector2(12, 22))


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-6, -22, 12, 22), Color("1c1830"))
	draw_rect(Rect2(-6, -22, 12, 1), Color("3a3650"))
	var on: bool = target and target.online()
	draw_rect(Rect2(-4, -19, 8, 6), Color(U.C2, 0.7 if on else 0.2))
	draw_rect(Rect2(-3, -10, 6, 1), Color(U.C2, 0.5))
	draw_rect(Rect2(-3, -8, 6, 1), Color(U.C2, 0.5))
