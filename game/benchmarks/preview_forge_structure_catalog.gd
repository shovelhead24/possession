extends SceneTree
## Render every catalogue recipe without loading or writing a player's world.
const Parts=preload("res://world/forge_parts.gd")
const World=preload("res://world/forge_world.gd")
var output=""
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--structure-output="):output=arg.trim_prefix("--structure-output=")
	assert(not output.is_empty());DirAccess.make_dir_recursive_absolute(output)
	create_timer(120).timeout.connect(func():push_error("STRUCTURE_PREVIEW_TIMEOUT");quit(1))
	run.call_deferred()
func run():
	root.size=Vector2i(1600,1200);root.msaa_3d=Viewport.MSAA_4X
	var scene=Node3D.new();root.add_child(scene)
	var environment=WorldEnvironment.new();scene.add_child(environment);environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.025,.035,.05)
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color(.75,.84,1);environment.environment.ambient_light_energy=.7
	var sun=DirectionalLight3D.new();scene.add_child(sun);sun.rotation=Vector3(-.6,-.5,0);sun.light_energy=1.6
	var camera=Camera3D.new();scene.add_child(camera);camera.position=Vector3(0,0,100);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.current=true
	var forge=World.new();scene.add_child(forge);forge.set_physics_process(false)
	for color in Parts.COLORS:
		var solid=StandardMaterial3D.new();solid.albedo_color=color;solid.roughness=.7;forge.materials.append(solid)
		var glass=StandardMaterial3D.new();glass.albedo_color=Color(.15,.65,.9,.3);glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;glass.cull_mode=BaseMaterial3D.CULL_DISABLED;forge.glass_materials.append(glass)
	var ui=CanvasLayer.new();root.add_child(ui)
	for category in Parts.Catalog.CATEGORIES:
		var entries=Parts.Catalog.ENTRIES.filter(func(entry):return entry.category==category)
		var objects=Node3D.new();scene.add_child(objects)
		var screen=Control.new();ui.add_child(screen)
		var title=Label.new();screen.add_child(title);title.position=Vector2(24,14);title.text=category+" · "+str(entries.size())+" parts";title.add_theme_font_size_override("font_size",28)
		var caption=Label.new();screen.add_child(caption);caption.position=Vector2(24,52);caption.text="Procedural Structure counterparts · preview scales vary · dimensions below are metres"
		var columns=mini(5,entries.size());var rows=ceili(float(entries.size())/columns)
		camera.size=maxf(rows*9.0+6,columns*10.0/(1600.0/1200.0)+6)
		for i in entries.size():
			var entry: Dictionary=entries[i];var part=Parts.get_part(entry.id)
			var node=MeshInstance3D.new();objects.add_child(node);node.mesh=forge.render_mesh(entry.id,0)
			var scale_value=minf(6.8/part.size.x,minf(4.5/part.size.y,5.5/part.size.z))
			node.rotation=Vector3(.27,-.48,0);node.scale=Vector3.ONE*scale_value
			node.position=Vector3((i%columns-(columns-1)*.5)*10,((rows-1)*.5-floori(float(i)/columns))*9+1,0)
			var label=Label.new();screen.add_child(label);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			label.position=camera.unproject_position(node.position+Vector3(0,-3.4,0))-Vector2(150,0);label.size=Vector2(300,70)
			label.text=entry.name+"\n%.1f × %.1f × %.1f" % [part.size.x,part.size.y,part.size.z]
			label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.add_theme_font_size_override("font_size",18)
		for i in 5:await process_frame
		await RenderingServer.frame_post_draw
		var filename=category.to_lower().replace(",","").replace(" ","-")+".png"
		assert(root.get_texture().get_image().save_png(output.path_join(filename))==OK)
		print("STRUCTURE_PREVIEW ",category," ",entries.size())
		objects.free();screen.free()
	print("STRUCTURE_PREVIEW_PASS 112 procedural models / 8 category sheets")
	quit()
