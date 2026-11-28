extends Node2D
class_name Foreground
## Передній план для одного в'юпорта: темні силуети стовпів і кабелів (паралакс 1.25),
## великі краплі дощу та приземний туман.

const VH := 270.0
const WORLD_W := 1900.0
const K := 1.25

var cam   # Camera2D або будь-що з get_screen_center_position()
var view_w := 480.0
var _static: Node2D
var _dyn: Node2D
var _rain := []
var rain_mult := 1.0
var acid := false
var street := true   # під землею — без вуличних стовпів, кабелів, огорож і синього туману


func _ready() -> void:
	_static = Node2D.new()
	add_child(_static)
	_static.draw.connect(_draw_static.bind(_static))
	_dyn = Node2D.new()
	add_child(_dyn)
	_dyn.draw.connect(_draw_dyn.bind(_dyn))
	for i in 160:
		_rain.append(Vector3(randf() * 480, randf() * VH, randf_range(380, 560)))


func _process(_d: float) -> void:
	if cam == null:
		return
	var cx: float = cam.get_screen_center_position().x - view_w / 2
	_static.position.x = -cx * K
	_static.visible = street
	_dyn.queue_redraw()


func _draw_static(ci: Node2D) -> void:
	var g := U.rng(31)
	var x := 260.0
	var prev := Vector2(-100, 40)
	while x < WORLD_W * K + 600:
		var kind := g.randi() % 3
		var dark := Color(0.012, 0.012, 0.025, 0.96)
		if kind == 0:   # стовп з кабелем
			ci.draw_rect(Rect2(x, 0, 7, VH), dark)
			ci.draw_rect(Rect2(x - 8, 34, 23, 3), dark)
			var top := Vector2(x + 3, 36)
			var pts := PackedVector2Array()
			for s in 13:
				var t := s / 12.0
				pts.append(prev.lerp(top, t) + Vector2(0, sin(t * PI) * 26))
			ci.draw_polyline(pts, dark, 1.5)
			prev = top
		elif kind == 1:  # огорожа внизу
			for k in 6:
				ci.draw_rect(Rect2(x + k * 9, 236, 2, 34), dark)
			ci.draw_rect(Rect2(x - 2, 238, 58, 2), dark)
			ci.draw_rect(Rect2(x - 2, 252, 58, 2), dark)
		else:            # кабель, що звисає згори
			var pts2 := PackedVector2Array()
			for s in 10:
				var t := s / 9.0
				pts2.append(Vector2(x + t * 90, sin(t * PI) * 30))
			ci.draw_polyline(pts2, dark, 2.0)
		x += g.randf_range(300, 520)


func _draw_dyn(ci: Node2D) -> void:
	var tt := Time.get_ticks_msec() / 1000.0
	var cx := 0.0
	if cam:
		cx = cam.get_screen_center_position().x
	var pts := PackedVector2Array()
	var n := int(60 * rain_mult)
	for i in mini(n, _rain.size()):
		var d: Vector3 = _rain[i]
		var y := fmod(d.y + tt * d.z, VH + 20) - 10
		var x := fposmod(d.x - cx * 1.3 - tt * 60, 480)
		if x > view_w:
			continue
		pts.append(Vector2(x, y))
		pts.append(Vector2(x - 1.5, y + 7))
	if pts.size() > 0:
		# тонкі (1 екранний піксель) напівпрозорі краплі — не «палички»
		ci.draw_multiline(pts, Color(0.65, 1.0, 0.3, 0.22) if acid else Color(0.75, 0.85, 1.0, 0.09 + (rain_mult - 1.0) * 0.04), -1.0)
	if not street:
		return
	# приземний туман
	var c0 := Color(0.45, 0.5, 0.68, 0.0)
	var c1 := Color(0.45, 0.5, 0.68, 0.16)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 200), Vector2(view_w, 200), Vector2(view_w, VH), Vector2(0, VH)]),
		PackedColorArray([c0, c0, c1, c1]))
	for i in 4:
		var mx := fposmod(i * 170.0 - cx * 1.1 + tt * 9.0, view_w + 240) - 120
		ci.draw_texture_rect(U.radial(64), Rect2(mx, 215, 220, 50), false, Color(0.55, 0.6, 0.78, 0.12))
