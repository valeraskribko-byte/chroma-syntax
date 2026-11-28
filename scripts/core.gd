extends CharacterBody2D
class_name QuantumCore
## Квантове ядро: важкий рухомий куб. Його штовхають гравці, кидають векторні майданчики та «ВЕКТОР» P1,
## на нього діє гравітаційне поле, ним натискають плити. Якщо загубилось — повертається на місце появи.

const SIZE := 14.0
var id := "CORE"
var spawn := Vector2.ZERO
var main: Node
var gdir := 1
var air_t := 0.0
var _t := 0.0


func setup(p_id: String, pos: Vector2, p_main: Node) -> void:
	id = p_id
	spawn = pos
	position = pos
	main = p_main
	name = p_id


func _ready() -> void:
	collision_layer = 1 | 8
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(SIZE, SIZE)
	cs.shape = rs
	add_child(cs)
	U.make_light(self, Vector2.ZERO, U.C1, 0.35, 0.9)


func kind() -> String:
	return "core"


func anchor() -> Vector2:
	return global_position


func rect() -> Rect2:
	return Rect2(global_position - Vector2(SIZE, SIZE) * 0.5, Vector2(SIZE, SIZE))


## Точка «ступень» з боку гравітації.
func feet() -> Vector2:
	return global_position + Vector2(0, SIZE * 0.5 * gdir)


func push(vx: float) -> void:
	if is_on_floor():
		velocity.x = vx


func launch(v: Vector2) -> void:
	velocity = v
	air_t = 0.5


func _physics_process(delta: float) -> void:
	var g: int = main.gravity_dir_at(global_position)
	if g != gdir:
		gdir = g
		up_direction = Vector2(0, -gdir)
	velocity.y += 900.0 * gdir * delta
	velocity.y = clampf(velocity.y, -430, 430)
	air_t -= delta
	if is_on_floor() and air_t <= 0:
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
	move_and_slide()
	if global_position.y > 300 or global_position.y < -40:
		main.core_lost(self)


func respawn() -> void:
	global_position = spawn
	velocity = Vector2.ZERO


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var h := SIZE * 0.5
	draw_rect(Rect2(-h, -h, SIZE, SIZE), Color("1d2a3a"))
	draw_rect(Rect2(-h, -h, SIZE, SIZE), Color(U.C1, 0.9), false, 1.0)
	draw_rect(Rect2(-h + 2, -h + 2, SIZE - 4, 1), Color(1, 1, 1, 0.25))
	var p := 0.6 + 0.4 * sin(_t * 4.0)
	draw_rect(Rect2(-3, -3, 6, 6), Color(U.C1, p))
	draw_rect(Rect2(-1, -1, 2, 2), Color.WHITE)
