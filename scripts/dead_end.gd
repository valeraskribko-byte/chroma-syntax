extends RefCounted
class_name DeadEnd
## Бічна гілка переходу між частинами ярусу: прохід «далі» замість спуску закінчується тупиком (обвал або
## заварена решітка); дійшовши, герой сам коротко коментує (монолог). Рівень викликає update, 3D — build_3d.

var x: float          # кінець проходу (тупик), світові px
var floor_y: float
var ceil_y: float
var beat: String      # сцена-записка в story_lines рівня
var kind: String      # "rubble" — обвал, "grate" — заварена решітка
var read := false


func _init(p_x: float, p_floor: float, p_ceil: float, p_beat: String, p_kind := "rubble") -> void:
	x = p_x
	floor_y = p_floor
	ceil_y = p_ceil
	beat = p_beat
	kind = p_kind


func note_x() -> float:
	return x - 30.0


## Дійшов до тупика — герой сам коротко каже, що бачить (монолог, без записок і кнопок). Викликає рівень з update.
func update(g) -> void:
	if read:
		return
	for p in g.players:
		if not p.is_dead() and absf(p.global_position.x - note_x()) < 80.0 and absf(p.global_position.y - floor_y) < 8.0:   # видно завал — герой коментує
			read = true
			g.story_beat(beat)
			return


func on_act(_g, _p) -> bool:
	return false


func draw_prompt(_ci: CanvasItem, _g, _off := Vector2.ZERO) -> void:
	pass


func build_3d(e) -> void:
	var S: float = Env3D.S
	var stone = e._tmat("cat_stone", "brick", 3.2, Color(0.66, 0.58, 0.5), 1.0)
	var iron = e._mat("de_iron", Color("1c1c22"), 0.5, Color.BLACK, 0.0, 0.8)
	var h := (floor_y - ceil_y) / S
	if kind == "grate":   # решітка на всю висоту проходу, прути приварені
		for k in 9:
			e._box(Vector3(0.09, h, 0.09), Env3D.to3(x - 4, (floor_y + ceil_y) * 0.5, -2.0 + k * 0.45), iron)
		for yy in [floor_y - 10.0, (floor_y + ceil_y) * 0.5, ceil_y + 8.0]:
			e._box(Vector3(0.12, 0.12, 4.0), Env3D.to3(x - 4, yy, -0.2), iron)
		e._box(Vector3(0.3, 0.3, 0.3), Env3D.to3(x - 4, floor_y - 30, 0.6), e._mat("de_weld", Color("3a2a20"), 0.7, Color("ff7030"), 0.4))
	else:   # обвал: каміння до стелі, балка навскіс
		var rng := RandomNumberGenerator.new()
		rng.seed = int(x)
		for k in 26:
			var t := rng.randf()
			var hy := floor_y - rng.randf() * (floor_y - ceil_y) * (1.0 - t * 0.5)
			var b = e._box(Vector3(rng.randf_range(0.5, 1.1), rng.randf_range(0.4, 0.8), rng.randf_range(0.6, 1.2)),
				Env3D.to3(x - 4 - t * 40.0, hy, rng.randf_range(-2.4, 0.6)), stone)
			b.rotation = Vector3(rng.randf() * 0.6, rng.randf() * PI, rng.randf_range(-0.5, 0.5))
		var beam = e._box(Vector3(0.25, h * 1.2, 0.25), Env3D.to3(x - 22, (floor_y + ceil_y) * 0.5, -0.8), e._tmat("rt_wood", "wood", 1.0, Color(0.5, 0.4, 0.3), 0.9))
		beam.rotation.z = 0.7
	e._soft_omni(Env3D.to3(x - 30, floor_y - 18, -0.8), Color(1.0, 0.7, 0.4), 2.4, 7.0)   # трохи світла — видно, що тут глухо
