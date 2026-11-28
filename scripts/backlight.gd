extends Node2D
## Велике м'яке сяйво позаду сцени (серпанок неба, заграва вогню, неон) — дальній план світлий,
## ближні шари лягають на нього темними силуетами. Колір і сила — з настрою сцени (Env3D.MOODS).

var game: Node
var _col := Color(0, 0, 0, 0)


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(delta: float) -> void:
	var want := Color(0, 0, 0, 0)
	if game != null and game.scenes.size() > 0 and game.cams.size() > 0:
		var cx: float = game.cams[0].get_screen_center_position().x
		want = Env3D.mood_at(game, cx).glow
	_col = _col.lerp(want, minf(1.0, delta * 2.0))
	queue_redraw()


func _draw() -> void:
	if _col.a <= 0.01:
		return
	var vs := get_viewport_rect().size
	var t := U.radial(256)
	draw_texture_rect(t, Rect2(vs.x * -0.25, vs.y * -0.35, vs.x * 1.5, vs.y * 1.2), false, _col)
	draw_texture_rect(t, Rect2(vs.x * 0.2, vs.y * 0.05, vs.x * 0.6, vs.y * 0.55), false, Color(_col, _col.a * 0.8))
