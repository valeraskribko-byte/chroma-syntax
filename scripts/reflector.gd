extends Node2D
class_name Reflector
## Вузол-відбивач: проміжна адреса для Address_Link, дає змогу обігнути лазер.

var id := "RFL"
var spin := 0.0


func setup(p_id: String, pos: Vector2) -> void:
	id = p_id
	position = pos
	name = p_id


func _ready() -> void:
	U.make_light(self, Vector2(8, 5), U.C1, 0.45, 1.0)


func kind() -> String:
	return "rfl"


func anchor() -> Vector2:
	return global_position + Vector2(8, 5)


func rect() -> Rect2:
	return Rect2(global_position, Vector2(16, 18))


func _process(delta: float) -> void:
	spin += delta
	queue_redraw()


func _draw() -> void:
	U.r(self, 6, 10, 4, 8, Color("2b2740"))
	U.r(self, 3, 16, 10, 2, Color("3a3556"))
	var s := absf(sin(spin * 1.5)) * 5.0 + 1.0
	draw_colored_polygon(PackedVector2Array([Vector2(8, -1), Vector2(8 + s, 5), Vector2(8, 11), Vector2(8 - s, 5)]), Color("9ff9ff"))
