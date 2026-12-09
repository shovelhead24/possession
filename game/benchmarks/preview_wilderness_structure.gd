extends SceneTree
func _initialize():run.call_deferred()
func run():
	root.size=Vector2i(800,600)
	var world=Node3D.new();root.add_child(world)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.30,.39,.44);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.7,.75,.8);env.environment.ambient_light_energy=.7;world.add_child(env)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-35,-30,0);world.add_child(sun)
	var landmark=preload("res://world/wilderness_landmarks.gd").new();world.add_child(landmark)
	landmark.stone=StandardMaterial3D.new();landmark.stone.albedo_color=Color(.35,.39,.40);landmark.stone.metallic=.45;landmark.stone.roughness=.68
	landmark.dark=StandardMaterial3D.new();landmark.dark.albedo_color=Color(.075,.11,.13);landmark.dark.metallic=.6
	landmark.glow=StandardMaterial3D.new();landmark.glow.albedo_color=Color(.1,.62,.68);landmark.glow.emission_enabled=true;landmark.glow.emission=Color(.05,.8,.9);landmark.glow.emission_energy_multiplier=1.5
	var model=Node3D.new();world.add_child(model);landmark.build_structure(model,78)
	var camera=Camera3D.new();world.add_child(camera);camera.position=Vector3(50,60,-160);camera.look_at(Vector3(0,35,0),Vector3.UP);camera.make_current()
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/wilderness-structure-model.png")
	print("STRUCTURE_PREVIEW_PASS");quit()
