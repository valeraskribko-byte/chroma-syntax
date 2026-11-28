extends SceneTree
## Рендер моделі для перевірки: нічна вулиця, 3/4 ракурс і прямий фасад.
##   godot --path . -s tools/model_preview.gd -- <out.png> [model=tenement]
func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("101624")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("3a4258")
	e.ambient_light_energy = 1.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.2
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.08
	e.fog_enabled = true
	e.fog_light_color = Color("1a2236")
	e.fog_density = 0.012
	env.environment = e
	vp.add_child(env)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("9fb4ff")
	moon.light_energy = 0.5
	moon.rotation_degrees = Vector3(-35, 30, 0)
	moon.shadow_enabled = true
	vp.add_child(moon)
	var street := MeshInstance3D.new()   # асфальт і тротуар
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 40)
	street.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("26262a")
	sm.roughness = 0.35
	street.material_override = sm
	vp.add_child(street)
	var walk := MeshInstance3D.new()
	var bmw := BoxMesh.new()
	bmw.size = Vector3(30, 0.15, 3)
	walk.mesh = bmw
	walk.position = Vector3(0, 0.075, 6)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("4a4a4c")
	walk.material_override = wm
	vp.add_child(walk)
	var which: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "tenement"
	var shots := [[Vector3(-16, 5, 26), Vector3(0, 10, 4), 46.0], [Vector3(0, 10, 38), Vector3(0, 10, 4), 40.0]]
	if which == "sewer":
		var sd := SewerDrain.new()
		vp.add_child(sd)
		var sd2 := SewerDrain.new()
		sd2.open_front = true
		sd2.position = Vector3(0, 0, 60)
		vp.add_child(sd2)
		street.visible = false
		walk.visible = false
		e.background_color = Color("050404")
		e.ambient_light_color = Color("2a2e36")
		e.ambient_light_energy = 0.4
		e.fog_light_color = Color("141614")
		e.fog_density = 0.012
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.012
		e.volumetric_fog_albedo = Color(0.7, 0.72, 0.68)
		e.ssr_enabled = true
		moon.light_energy = 0.1
		moon.light_color = Color("7a90c8")
		shots = [[Vector3(-4.6, 2.7, 2.6), Vector3(2.5, 1.0, -2.4), 66.0], [Vector3(24, 3.4, 125), Vector3(24, 2.6, 58), 32.0, 0.1], [Vector3(14.0, 3.0, 2.4), Vector3(24.0, 1.6, -2.4), 66.0], [Vector3(-7.4, 5.6, 1.0), Vector3(-9.6, 4.9, -3.0), 58.0]]
	elif which == "cistern":
		var ch := CisternHall.new()
		vp.add_child(ch)
		var ch2 := CisternHall.new()   # копія без передньої стелі — вид гри збоку
		ch2.open_front = true
		ch2.position = Vector3(0, 0, 60)
		vp.add_child(ch2)
		street.visible = false
		walk.visible = false
		e.background_color = Color("030405")
		e.ambient_light_color = Color("2a3440")
		e.ambient_light_energy = 0.6
		e.fog_light_color = Color("0e1418")
		e.fog_density = 0.02
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.02
		e.volumetric_fog_albedo = Color(0.75, 0.8, 0.85)
		e.ssr_enabled = true
		moon.light_energy = 0.0
		shots = [[Vector3(-0.5, 2.6, 0.6), Vector3(12.0, 3.6, -7.0), 72.0], [Vector3(19, 5.0, 79), Vector3(19, 4.2, 56), 52.0, 0.15],
			[Vector3(13.0, 3.4, -6.4), Vector3(15.8, 3.0, -12.0), 64.0], [Vector3(30.5, 5.6, -5.5), Vector3(35.5, 4.0, -11.5), 58.0]]
	elif which == "ossuary":
		var oh := OssuaryHall.new()
		vp.add_child(oh)
		var oh2 := OssuaryHall.new()   # копія без передньої стіни й половини склепіння — вид гри збоку
		oh2.open_front = true
		oh2.position = Vector3(0, 0, 60)
		vp.add_child(oh2)
		street.visible = false
		walk.visible = false
		e.background_color = Color("030303")
		e.ambient_light_color = Color("1e2228")
		e.ambient_light_energy = 0.18
		e.fog_light_color = Color("0c0d10")
		e.fog_density = 0.05
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.07
		e.volumetric_fog_albedo = Color(0.85, 0.78, 0.7)
		moon.light_energy = 0.0
		shots = [[Vector3(1.2, 1.5, -0.4), Vector3(12.0, 1.3, -1.6), 70.0], [Vector3(20, 2.1, 72), Vector3(20, 1.5, 58.5), 52.0, 0.2],
			[Vector3(4.0, 1.25, 0.9), Vector3(4.0, 1.1, -3.6), 60.0], [Vector3(20, 1.5, 0.8), Vector3(20, 1.9, -4.3), 66.0]]
	elif which == "foundry":
		var ft := FoundryTower.new()
		vp.add_child(ft)
		var ft2 := FoundryTower.new()   # копія без передньої стіни — вид гри збоку
		ft2.open_front = true
		ft2.position = Vector3(0, 0, 60)
		vp.add_child(ft2)
		street.visible = false
		walk.visible = false
		e.background_color = Color("040303")
		e.ambient_light_color = Color("2a2420")
		e.ambient_light_energy = 0.3
		e.fog_light_color = Color("1a120c")
		e.fog_density = 0.03
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.035
		e.volumetric_fog_albedo = Color(0.85, 0.75, 0.65)
		moon.light_energy = 0.0
		shots = [[Vector3(2.5, 8.5, 2.6), Vector3(14.0, 5.0, -3.5), 72.0], [Vector3(12, 16, 108), Vector3(12, 16, 58), 42.0, 0.15],
			[Vector3(9.5, 2.4, 2.4), Vector3(4.6, 1.6, -2.4), 64.0], [Vector3(15.5, 3.4, 2.6), Vector3(19.4, 2.8, -3.4), 66.0]]
	elif which == "prison":
		var pb := PrisonBlock.new()
		vp.add_child(pb)
		var pb2 := PrisonBlock.new()   # друга копія — відкрита спереду, як у грі (вид збоку)
		pb2.open_front = true
		pb2.position = Vector3(0, 0, 60)
		vp.add_child(pb2)
		street.visible = false
		walk.visible = false
		e.background_color = Color("050403")
		e.ambient_light_color = Color("3a3028")
		e.ambient_light_energy = 0.35
		e.fog_light_color = Color("1a120c")
		e.fog_density = 0.04
		moon.light_energy = 0.12            # холодне заповнення — камінь не плаский
		moon.light_color = Color("7a90c8")
		e.ambient_light_color = Color("2a2e3a")
		shots = [[Vector3(-8.2, 1.65, 1.3), Vector3(-2.0, 1.4, -1.6), 62.0], [Vector3(0, 3.0, 70), Vector3(0, 2.0, 58), 44.0], [Vector3(1.6, 1.55, 1.7), Vector3(0, 1.5, -2.1), 55.0]]
	else:
		var model := Tenement.new()
		model.floors = 5
		model.width = 11.0
		model.seed_i = 3
		vp.add_child(model)
	var lamp := OmniLight3D.new()   # вуличний ліхтар перед будинком
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 0.0 if which in ["prison", "sewer", "cistern", "ossuary", "foundry"] else 6.0   # під землею вуличного ліхтаря немає
	lamp.omni_range = 14.0
	lamp.position = Vector3(6.5, 5.5, 8.5)
	lamp.shadow_enabled = true
	vp.add_child(lamp)
	var lamp2 := OmniLight3D.new()   # другий ліхтар — заповнює фасад теплим світлом
	lamp2.light_color = Color(1.0, 0.7, 0.42)
	lamp2.light_energy = 0.0 if which in ["prison", "sewer", "cistern", "ossuary", "foundry"] else 7.0
	lamp2.omni_range = 18.0
	lamp2.position = Vector3(-7.0, 6.0, 9.0)
	lamp2.shadow_enabled = true
	vp.add_child(lamp2)
	var fog0 := e.fog_density
	var vfog0 := e.volumetric_fog_density
	var cam := Camera3D.new()
	vp.add_child(cam)
	var imgs: Array[Image] = []
	for sh in shots:
		cam.fov = sh[2]
		var fm: float = sh[3] if sh.size() > 3 else 1.0   # далекий вид збоку — менше туману
		e.fog_density = fog0 * fm
		e.volumetric_fog_density = vfog0 * fm
		cam.look_at_from_position(sh[0], sh[1], Vector3.UP)
		cam.make_current()
		for i in 6:
			await process_frame
		imgs.append(vp.get_texture().get_image())
	imgs[0].save_png(out)
	imgs[1].save_png(out.replace(".png", "_front.png"))
	if imgs.size() > 2:
		imgs[2].save_png(out.replace(".png", "_door.png"))
	if imgs.size() > 3:
		imgs[3].save_png(out.replace(".png", "_pipe.png"))
	print("preview ok")
	quit()
