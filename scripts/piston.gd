extends Node2D
class_name Piston
## Поршневий катапультер: споживач енергії. Коли живлення зростає, платформа вистрілює
## і підкидає все, що на ній стоїть, на висоту «кВт × PX_PER_KW».

const PX_PER_KW := 12.0
var id := "PST"
var width := 60.0
var power := 0
var last_power := 0
const PERIOD := 4.0       # під живленням поршень підкидає кожні 4 с
var fire_t := 0.0
var ext := 0.0            # видиме висунення (px)
var hold := 0.0


func setup(p_id: String, pos: Vector2, w := 60.0) -> void:
	id = p_id
	position = pos       # лівий край, верх платформи на рівні підлоги
	width = w
	name = p_id


func kind() -> String:
	return "piston"


func anchor() -> Vector2:
	return global_position + Vector2(width * 0.5, -6)


func rect() -> Rect2:
	return Rect2(global_position + Vector2(0, -8), Vector2(width, 8))


func top_rect() -> Rect2:
	return Rect2(global_position + Vector2(0, -6), Vector2(width, 8))


func launch_height() -> float:
	return power * PX_PER_KW


func _process(delta: float) -> void:
	if hold > 0:
		hold -= delta
	else:
		ext = move_toward(ext, 0.0, delta * 120.0)
	queue_redraw()


func _draw() -> void:
	var e := ext
	# шток
	if e > 1:
		for i in 3:
			var w := 10.0 - i * 2.0
			draw_rect(Rect2(width * 0.5 - w * 0.5, -e + e * i / 3.0, w, e / 3.0 + 1), Color("3a3a48").lightened(i * 0.08))
	# платформа
	draw_rect(Rect2(0, -e - 6, width, 6), Color("2a2836"))
	draw_rect(Rect2(0, -e - 6, width, 1), Color("7a7498"))
	var k := 0
	var x := 2.0
	while x < width - 4:
		draw_rect(Rect2(x, -e - 4, 4, 3), Color("c9a227") if k % 2 == 0 else Color("1a1820"))
		x += 4
		k += 1
	draw_rect(Rect2(-2, 0, width + 4, 3), Color("15141c"))
