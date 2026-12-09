extends SceneTree
## Small rendered fixture: force distance while keeping trees large enough to
## compare every pixel, then time original/optimized vertex work in ABBA order.
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/"
var materials=[]
var shaders=[]
func _initialize():
	create_timer(180).timeout.connect(func():push_error("WIND_COST_TIMEOUT");quit(1))
	run.call_deferred()
func wait_wall(seconds):
	var until=Time.get_ticks_usec()+int(seconds*1000000)
	while Time.get_ticks_usec()<until:await process_frame
func use_shader(which):
	for i in materials.size():materials[i].shader=shaders[i][which]
func configure(wind,distance_m):
	for material in materials:
		material.set_shader_parameter("wind_strength",wind)
		material.set_shader_parameter("test_distance",distance_m)
func frame_image():
	for frame in 4:await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func measure(which,label):
	use_shader(which);await wait_wall(.4)
	var start=Time.get_ticks_usec();var count=0
	while Time.get_ticks_usec()-start<2000000:await process_frame;count+=1
	print("WIND_COST ",JSON.stringify({"case":label,"shader":which,"frames":count,"mean_ms":(Time.get_ticks_usec()-start)/1000.0/count,"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"triangles":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}))
func run():
	root.size=Vector2i(1000,700);root.msaa_3d=Viewport.MSAA_2X
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.global_shader_parameter_set("ring_origin_offset",Vector3.ZERO)
	var scene=Node3D.new();root.add_child(scene)
	var env=WorldEnvironment.new();env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.2,.26,.32)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.55;scene.add_child(env)
	var light=DirectionalLight3D.new();light.rotation_degrees=Vector3(-45,-30,0);scene.add_child(light)
	var camera=Camera3D.new();scene.add_child(camera);camera.position=Vector3(17,11,29);camera.look_at(Vector3(0,6,0));camera.current=true
	var assets=preload("res://world/tree_patch_assets.gd").new().load_meshes()
	var names=assets.keys();names.sort()
	var field=(load("res://assets/showcases/terrain.res") as ShaderMaterial).get_shader_parameter("ground_breakup")
	var visuals=[]
	for level in [2,3]:
		var mesh=preload("res://world/showcase_wind_assets.gd").prepare(assets[names[0]][level],level)
		for surface in mesh.get_surface_count():
			var material=mesh.surface_get_material(surface)
			if not material is ShaderMaterial:continue
			var code=material.shader.code.replace("void vertex(){","uniform float test_distance=0.0;\nvoid vertex(){")
			code=code.replace("distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD)","test_distance")
			var original=Shader.new();var optimized=Shader.new()
			original.code=code.replace("res://world/showcase_tree_bend.gdshaderinc","res://benchmarks/performance_reference/showcase_tree_bend_unconditional.gdshaderinc")
			optimized.code=code
			materials.append(material);shaders.append([original,optimized]);material.shader=original
			material.set_shader_parameter("wind_time",17.0);material.set_shader_parameter("wind_field",field)
			material.set_shader_parameter("wind_direction",Vector2(.8,.6));material.set_shader_parameter("wind_gust",.85);material.set_shader_parameter("tree_bend_gain",3.0)
		var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=1
		mm.set_instance_transform(0,Transform3D(Basis(Vector3.UP,level*.7).scaled(Vector3.ONE*12),Vector3((level-2.5)*10,0,0)))
		var visual=MultiMeshInstance3D.new();visual.multimesh=mm;visual.extra_cull_margin=12;scene.add_child(visual);visuals.append(visual)
	for distance_m in [0.0,100.0,200.0,1599.0,1600.0,2000.0]:
		for wind in [0.0,1.0]:
			configure(wind,distance_m);use_shader(0);var a=await frame_image();use_shader(1);var b=await frame_image()
			assert(a.get_data()==b.get_data(),"Wind early exit changed pixels at distance "+str(distance_m)+", wind "+str(wind))
			print("WIND_COST_EQUIVALENT distance=",distance_m," wind=",wind)
	# Increase instances to expose vertex work, leaving materials/LOD unchanged.
	for visual in visuals:
		visual.multimesh.instance_count=200
		for i in 200:
			visual.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,i*.7).scaled(Vector3.ONE*3),Vector3((i%20-10)*1.2,0,(i/20-5)*1.2)))
	for sample in [[1.0,2000.0,"far"],[0.0,100.0,"calm"]]:
		configure(sample[0],sample[1]);use_shader(0);await wait_wall(1);use_shader(1);await wait_wall(1)
		for which in [0,1,1,0]:await measure(which,sample[2])
	print("WIND_COST_PASS");quit()
