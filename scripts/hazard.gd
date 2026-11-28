extends Area2D
class_name Hazard
## Небезпечна зона: лазерний бар'єр (ріже також промені Address_Link) або шипи.

var size := Vector2(6, 54)
var is_laser := true
var style := "laser"       # laser (вертикальний) · laser_h (горизонтальний) · spikes · spikes_down
var main: Node


func setup(r: Rect2, laser: bool, p_main: Node) -> void:
	position = r.position
	size = r.size
	is_laser = laser
	main = p_main


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size
	cs.shape = rs
	cs.position = size / 2
	add_child(cs)
	body_entered.connect(_on_body)
	if is_laser:
		U.make_light(self, Vector2(size.x / 2, size.y / 2), Color("ff2a5a"), 0.7 if size.x < 40 else 2.0, 1.4)


func rect() -> Rect2:
	return Rect2(global_position, size)


func _on_body(b: Node) -> void:
	# перевіряємо реальне перетинання: список перекриттів Area2D може бути застарілим
	# (тіло вимкнули на місці смерті й перенесли на чекпойнт) — інакше гравець гинув одразу після відродження
	if b is Player and not b.is_dead() and rect().intersects(b.hitbox().grow(-1)):
		b.kill(L.t("msg.laser") if is_laser else L.t("msg.spikes"))


func _physics_process(_d: float) -> void:
	for b in get_overlapping_bodies():
		_on_body(b)


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if style == "laser_h":
		U.r(self, -4, -1, 4, size.y + 2, Color("2b2740"))
		U.r(self, size.x, -1, 4, size.y + 2, Color("2b2740"))
		return
	if style == "spikes_down":
		var xd := 0.0
		U.r(self, 0, 0, size.x, 3, Color("1a1824"))
		while xd < size.x:
			draw_colored_polygon(PackedVector2Array([Vector2(xd, 2), Vector2(xd + 2.5, size.y), Vector2(xd + 5, 2)]), Color("5a1a2a"))
			xd += 5
		return
	if not is_laser:
		var x := 0.0
		while x < size.x:
			draw_colored_polygon(PackedVector2Array([Vector2(x, size.y), Vector2(x + 2.5, 0), Vector2(x + 5, size.y)]), Color("5a1a2a"))
			x += 5
		return
	# корпус випромінювачів; сам промінь малює Vfx.laser() в адитивному шарі
	U.r(self, -3, -6, size.x + 6, 6, Color("2b2740"))
	U.r(self, -2, -2, size.x + 4, 1, Color("ff2a5a"))
	U.r(self, -3, size.y, size.x + 6, 3, Color("2b2740"))
