extends StaticBody2D
class_name Generator
## Генератор живлення. P2 застосовує до нього побітові зсуви (<< / >>).
## Значення > max_val → OVERFLOW (вибух), < 1 → UNDERFLOW (блекаут).

var id := "GEN"
var val := 1
var max_val := 16
var reboot := 0.0
var flash := 0.0
var charging := false     # іде анімація зсуву / заряду перед винятком
var main: Node
var _light: PointLight2D
const SIZE := Vector2(16, 22)


func setup(p_id: String, pos: Vector2, p_main: Node) -> void:
	id = p_id
	position = pos
	main = p_main
	name = p_id


func _ready() -> void:
	collision_layer = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(14, 18)
	cs.shape = rs
	cs.position = Vector2(8, 13)
	add_child(cs)
	_light = U.make_light(self, Vector2(8, 10), U.C1, 0.5, 1.0)


func kind() -> String:
	return "gen"


func anchor() -> Vector2:
	return global_position + Vector2(8, 6)


func rect() -> Rect2:
	return Rect2(global_position, SIZE)


func online() -> bool:
	return reboot <= 0


func value_color() -> Color:
	if reboot > 0:
		return Color("5a5070")
	if val >= 8:
		return Color.WHITE
	if val >= 4:
		return Color("ff7af5")
	if val >= 2:
		return U.C2
	return U.C1


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.0)
	position.x = round(position.x) + ((randf() - 0.5) * 1.5 if charging else 0.0)
	if reboot > 0:
		reboot -= delta
		if reboot <= 0:
			val = 1
			main.msg(L.t("msg.rebooted", [L.obj(id)]), U.DIM)
	_light.color = value_color()
	_light.texture_scale = 0.35 + (0.0 if reboot > 0 else val * 0.06)
	_light.energy = 0.3 if reboot > 0 else 1.0
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var col := value_color()

	var pct := 0.0 if reboot > 0 else clampf(log(val + 1.0) / log(max_val + 1.0), 0.0, 1.0)
	U.r(self, 0, 4, 16, 18, Color("1d1a2b"))
	U.r(self, 0, 4, 16, 1, Color("4d4670"))
	U.r(self, -1, 20, 18, 2, Color("2b2740"))
	U.r(self, 4, 7, 8, 11, Color("08070e"))
	var c := col
	c.a = 0.7 + sin(t * 10.0) * 0.3
	U.r(self, 5, 17 - pct * 9, 6, maxf(1, pct * 9), c)
	U.r(self, 6, 0, 4, 4, Color("2b2740"))
	U.r(self, 7, 1, 2, 2, (U.BAD if int(t * 6) % 2 else Color("330000")) if reboot > 0 else col)
	if flash > 0:
		U.r(self, -2, -2, 20, 26, Color(1, 1, 1, flash))
