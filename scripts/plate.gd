extends Node2D
class_name PressurePlate
## Нажимна плита: натиснута, поки на ній стоїть гравець або квантове ядро.

var id := "PLT"
var pressed := false
var _t := 0.0


func setup(p_id: String, pos: Vector2) -> void:
	id = p_id
	position = pos     # центр плити на підлозі
	name = p_id


func kind() -> String:
	return "plate"


func rect() -> Rect2:
	return Rect2(global_position + Vector2(-12, -6), Vector2(24, 7))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var dy := 1.0 if pressed else 0.0
	draw_rect(Rect2(-13, -1, 26, 1), Color("2a2638"))
	draw_rect(Rect2(-11, -3 + dy, 22, 3 - dy), Color("3a3550"))
	draw_rect(Rect2(-9, -3 + dy, 18, 1), U.GOOD if pressed else Color(U.BAD, 0.6 + 0.4 * sin(_t * 5.0)))
