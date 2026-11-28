extends StaticBody2D
class_name Door
## Броньовані двері. Відчиняються, коли подана потужність ≥ need. Після відчинення фіксуються.

var id := "DOOR"
var size := Vector2(14, 80)
var need := 2
var power := 0
var latched := false
var open := 0.0
var deny := 0.0
var anchor_y := 0.0
var plates: Array = []      # ворота: відчинені, поки натиснуті всі плити
var gate_open := false
var hold_open := false     # не зачиняти, поки в проході є тіло
var main: Node
var _cs: CollisionShape2D
var _rs: RectangleShape2D
var _lamp: PointLight2D


func setup(p_id: String, r: Rect2, p_need: int, p_anchor_y: float, p_main: Node) -> void:
	id = p_id
	position = r.position
	size = r.size
	need = p_need
	anchor_y = p_anchor_y
	main = p_main
	name = p_id


func _ready() -> void:
	collision_layer = 1
	_rs = RectangleShape2D.new()
	_cs = CollisionShape2D.new()
	_cs.shape = _rs
	add_child(_cs)
	_lamp = U.make_light(self, Vector2(-3, size.y - 22), U.BAD, 0.3, 1.2)
	_apply()


func kind() -> String:
	return "door"


func anchor() -> Vector2:
	return Vector2(global_position.x + size.x / 2, anchor_y)


func rect() -> Rect2:
	return Rect2(global_position, size)


func status_color() -> Color:
	if is_gate():
		return U.GOOD if gate_open else U.BAD
	if latched:
		return U.GOOD
	return U.WARN if power > 0 else U.BAD


func _apply() -> void:
	var h := size.y * (1.0 - open)
	_cs.disabled = h < 1.0
	_rs.size = Vector2(size.x, maxf(h, 1.0))
	_cs.position = Vector2(size.x / 2, maxf(h, 1.0) / 2)


func is_gate() -> bool:
	return not plates.is_empty()


func _process(delta: float) -> void:
	if is_gate():
		var target := 1.0 if (gate_open or (hold_open and open > 0.0)) else 0.0
		if not is_equal_approx(open, target):
			open = move_toward(open, target, delta * 2.2)
			_apply()
	elif latched and open < 1.0:
		open = minf(1.0, open + delta * 0.9)
		_apply()
	deny -= delta
	_lamp.color = status_color()
	queue_redraw()


func _draw() -> void:
	var h := size.y * (1.0 - open)
	if h > 0:
		U.r(self, 0, 0, size.x, h, Color("1a1726"))
		var y := h - 6
		while y > 0:
			U.r(self, 1, y, size.x - 2, 1, Color("100e18"))
			y -= 6
		var yy := h - 4
		while yy > h - 10 and yy > 0:
			var xx := 0.0
			while xx < size.x:
				U.r(self, xx + (int(yy / 2) & 1) * 2, yy, 2, 2, Color("c9a227"))
				xx += 4
			yy -= 2
		U.r(self, 0, h - 1, size.x, 1, Color("c9a227"))
	U.r(self, -4, size.y - 26, 3, 6, Color("2b2740"))
	U.r(self, -3, size.y - 25, 1, 4, status_color())
