extends SceneTree
## Аркуш моделей черепів і кісток (art/models/bones.glb): ряд черепів анфас, ряд у 3/4, ряд кісток.
##   godot --path . -s tools/bones_preview.gd -- <out.png>
func _initialize() -> void:
	_run()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1800, 1000)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15120f")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("4a4038")
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.8, 0.6)
	key.light_energy = 1.6
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.shadow_enabled = true
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 0.85)
	fill.light_energy = 0.5
	fill.rotation_degrees = Vector3(-15, -120, 0)
	vp.add_child(fill)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	var scene: Node = load("res://art/models/bones.glb").instantiate()
	var meshes := {}
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		meshes[String(mi.name)] = mi.mesh
	for i in 10:
		for row in 2:   # анфас і 3/4
			var m := MeshInstance3D.new()
			m.mesh = meshes["skull_%02d" % i]
			m.material_override = mat
			m.position = Vector3(-1.13 + i * 0.25, 0.42 - row * 0.3, 0)
			m.rotation_degrees.y = 0.0 if row == 0 else -40.0
			vp.add_child(m)
	for i in 11:
		var m := MeshInstance3D.new()
		m.mesh = meshes["bone_%02d" % i] if i < 10 else meshes["bone_end"]
		m.material_override = mat
		m.position = Vector3(-1.15 + i * 0.23, -0.3, 0)
		m.rotation_degrees = Vector3(0, 30, 0) if i < 10 else Vector3(0, -30, 0)
		vp.add_child(m)
	var cam := Camera3D.new()
	cam.fov = 40
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.08, 2.35), Vector3(0, 0.06, 0), Vector3.UP)
	cam.make_current()
	for i in 8:
		await process_frame
	vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("bones preview ok")
	quit()
