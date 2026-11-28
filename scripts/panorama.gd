extends Node2D
class_name Panorama
## Кінематографічний фон у ПОВНІЙ роздільності: ШІ-панорами вулиці (art/bg/street_N.png)
## малюються в екранних координатах під 3D-шаром (у 3D-сцені вони б стиснулись до ~300 px).
## Паралакс — як у площини на глибині DEPTH_Z перед 3D-камерою (Env3D), тож фон рухається
## узгоджено з вулицею, естакадою й ліхтарями.

const DEPTH_Z := -13.5        # де «стоїть» фасад (м, як у Env3D)
const H_M := 24.0             # висота панорами, м
const SINK_M := 1.5           # низ панорами (її тротуар) ховається під нашим тротуаром

var cam: Camera2D
var game: Node                 # для кварталів: main.district_at(x)
var _texs: Array[Texture2D] = []
var _by_idx := {}               # номер панорами (street_N) → текстура


static func textures() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for i in range(1, 9):
		var path := "res://art/bg/street_%d.png" % i
		if ResourceLoader.exists(path):
			out.append(load(path))
	return out


func _ready() -> void:
	_texs = textures()
	for i in range(1, 9):
		var path := "res://art/bg/street_%d.png" % i
		if ResourceLoader.exists(path):
			_by_idx[i] = load(path)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/panorama.gdshader")
	material = m


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _texs.is_empty() or cam == null:
		return
	var vs := get_viewport_rect().size
	var z: float = cam.zoom.x                                   # екранних px на світовий px площини гри
	var f := Env3D.CAM_DIST / (Env3D.CAM_DIST - DEPTH_Z)        # перспективне зменшення на глибині
	var c := cam.get_screen_center_position()
	# центр кадру на глибині зсунутий униз через піднятий об'єктив (CAM_RAISE)
	var cy := c.y + Env3D.CAM_RAISE * (1.0 / f - 1.0) * Env3D.S
	var s := z * f                                               # екранних px на світовий px глибини
	var h := H_M * Env3D.S
	var bottom := Env3D.FLOOR_Y + SINK_M * Env3D.S
	var y := vs.y / 2 + (bottom - h - cy) * s
	var x := -30.0 * Env3D.S
	var i := 0
	var right := c.x + vs.x / 2 / s
	const OV := 0.2   # частка плитки, на якій сусідні фони плавно перетікають
	while x < right:
		# фон плитки: фон сцени (art/bg/scene_<тип>.png), інакше — панорама кварталу
		var t: Texture2D = _texs[i % _texs.size()]
		var tint := Color.WHITE
		if game != null:
			var d: Dictionary = game.district_at(x + h * 1.2)
			t = _by_idx.get(d.pano, _by_idx.get(1, t))
			tint = d.tint
			if not game.scenes.is_empty():
				var st: Texture2D = _scene_tex(game.scene_name(x + h * 1.2))
				if st != null:
					t = st
					tint = Color.WHITE
		var w := h * t.get_width() / t.get_height()
		if x + w > c.x - vs.x / 2 / s:
			var sx := vs.x / 2 + (x - c.x) * s
			_tile(t, sx, y, w * s, h * s, i % 2 == 1, tint, OV * w * s if i > 0 else 0.0)
		x += w * (1.0 - OV)
		i += 1


var _scene_cache := {}


func _scene_tex(name: String) -> Texture2D:
	if not _scene_cache.has(name):
		var path := "res://art/bg/scene_%s.png" % name
		_scene_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _scene_cache[name]


## Плитка фону: кожна друга — дзеркально (стики без швів), ліва смуга fade — з прозорості в повну.
func _tile(t: Texture2D, sx: float, y: float, ws: float, hs: float, flip: bool, tint: Color, fade: float) -> void:
	var u := func(lx: float) -> float: return 1.0 - lx / ws if flip else lx / ws
	var clear := Color(tint, 0.0)
	if fade > 0.0:
		draw_polygon(PackedVector2Array([Vector2(sx, y), Vector2(sx + fade, y), Vector2(sx + fade, y + hs), Vector2(sx, y + hs)]),
			PackedColorArray([clear, tint, tint, clear]),
			PackedVector2Array([Vector2(u.call(0.0), 0), Vector2(u.call(fade), 0), Vector2(u.call(fade), 1), Vector2(u.call(0.0), 1)]), t)
	draw_polygon(PackedVector2Array([Vector2(sx + fade, y), Vector2(sx + ws, y), Vector2(sx + ws, y + hs), Vector2(sx + fade, y + hs)]),
		PackedColorArray([tint, tint, tint, tint]),
		PackedVector2Array([Vector2(u.call(fade), 0), Vector2(u.call(ws), 0), Vector2(u.call(ws), 1), Vector2(u.call(fade), 1)]), t)
