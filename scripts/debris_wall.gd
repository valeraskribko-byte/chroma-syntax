extends StaticBody2D
class_name DebrisWall
## Стіна уламків. Руйнується вибухом OVERFLOW на фізичні уламки (RigidBody2D).

var size := Vector2(50, 210)
var alive := true


func setup(r: Rect2) -> void:
	position = r.position
	size = r.size
	name = "DebrisWall"


func _ready() -> void:
	collision_layer = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size
	cs.shape = rs
	cs.position = size / 2
	add_child(cs)


func rect() -> Rect2:
	return Rect2(global_position, size)


func shatter(origin: Vector2, parent: Node) -> void:
	if not alive:
		return
	alive = false
	var g := U.rng(5)
	for i in 46:
		var b := RigidBody2D.new()
		b.collision_layer = 4
		b.collision_mask = 1 | 4
		var w := g.randf_range(4, 11)
		var h := g.randf_range(3, 9)
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(w, h)
		cs.shape = rs
		b.add_child(cs)
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(-w / 2, -h / 2), Vector2(w / 2, -h / 2), Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2)])
		poly.color = [Color("2a2433"), Color("342d40"), Color("3d3549"), Color("4f475e")][g.randi() % 4]
		b.add_child(poly)
		b.position = global_position + Vector2(g.randf() * size.x, g.randf() * size.y)
		b.mass = w * h * 0.02
		parent.add_child(b)
		var away := (b.position - origin).normalized()
		b.apply_central_impulse((away * g.randf_range(120, 300) + Vector2(0, -g.randf_range(40, 160))) * b.mass)
		b.angular_velocity = g.randf_range(-12, 12)
	queue_free()


## Завантаження збереження: стіни вже немає (без уламків).
func remove_quiet() -> void:
	alive = false
	queue_free()


func _draw() -> void:
	var g := U.rng(99)
	U.r(self, 4, 0, size.x - 8, size.y, Color("1a1622"))
	for i in 70:
		var w := 6 + g.randf() * 16
		var h := 5 + g.randf() * 12
		var x := g.randf() * (size.x - w)
		var y := g.randf() * (size.y - h)
		U.r(self, x, y, w, h, [Color("2a2433"), Color("342d40"), Color("3d3549"), Color("231e2b")][g.randi() % 4])
		U.r(self, x, y, w, 1, Color("4a4258"))
	for i in 6:
		var x := g.randf() * size.x
		draw_line(Vector2(x, g.randf() * size.y), Vector2(x + g.randf() * 10 - 5, g.randf() * size.y), Color("6b4a3a"), 1.0)
