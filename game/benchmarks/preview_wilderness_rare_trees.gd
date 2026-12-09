extends SceneTree
const Rare=preload("res://world/wilderness_rare_tree_variants.gd")
const Assets=preload("res://world/wilderness_tree_assets.gd")
var output=""
var failed=false
var variants={}
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rare-output="):output=arg.trim_prefix("--rare-output=")
	create_timer(300).timeout.connect(func():push_error("RARE_PREVIEW_TIMEOUT");quit(1))
	run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message)
func run():
	if output.is_empty():quit(1);return
	DirAccess.make_dir_recursive_absolute(output)
	var source=Assets.new().load_source_meshes()
	variants=source if "--source-only" in OS.get_cmdline_user_args() else Assets.new().load_meshes()
	check(variants.size()==22,"Expected ten regular and twelve rare models")
	var signatures={};var audit=[]
	for definition in Rare.DEFINITIONS:
		var meshes: Array=source[definition.id];var details=[]
		for level in 3:
			var mesh: Mesh=meshes[level];var box=mesh.get_aabb();var count=0
			check(box.position.y>=-.025 and box.size.y>.80 and box.end.y<1.10,"Rare tree LOD height/root mismatch: "+definition.id+str(level))
			for surface in mesh.get_surface_count():
				var arrays=mesh.surface_get_arrays(surface);var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				count+=vertices.size()/3
				for i in vertices.size():check(vertices[i].is_finite() and normals[i].is_finite() and absf(normals[i].length()-1)<.01,"Invalid geometry/normal "+definition.id)
			details.append({"level":level,"triangles":count,"bounds":str(box)})
		var signature=preload("res://benchmarks/bake_wilderness_tree_impostors.gd").mesh_signature(meshes[0])
		check(not signatures.has(signature),"Duplicate rare model geometry");signatures[signature]=true
		if "--source-only" not in OS.get_cmdline_user_args():check(variants[definition.id][3].has_meta("wilderness_impostor"),"Missing rare impostor "+definition.id)
		audit.append({"id":definition.id,"family":definition.family,"source":definition.source,"lods":details})
	for level in ([0,2] if "--source-only" in OS.get_cmdline_user_args() else [0,2,3]):
		for yaw in [0.,65.]:await render_sheet(level,yaw)
	FileAccess.open(output.path_join("rare-model-audit.json"),FileAccess.WRITE).store_string(JSON.stringify({"pass":not failed,"models":audit},"  "))
	print("WILDERNESS_RARE_MODELS ",JSON.stringify({"pass":not failed,"models":audit.size(),"unique_geometry":signatures.size()}));quit(1 if failed else 0)
func render_sheet(level: int, yaw: float):
	root.size=Vector2i(1800,1350);root.msaa_3d=Viewport.MSAA_4X
	var scene=Node3D.new();root.add_child(scene)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.18,.23,.27)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.7;scene.add_child(env)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-35,-30,0);sun.light_energy=1.1;scene.add_child(sun)
	var camera=Camera3D.new();camera.position=Vector3(0,0,80);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=45;camera.current=true;scene.add_child(camera)
	var layer=CanvasLayer.new();root.add_child(layer)
	var title=Label.new();title.position=Vector2(24,12);title.add_theme_font_size_override("font_size",28);title.text="Twelve rare silhouettes · LOD%d · %d°" % [level,int(yaw)];layer.add_child(title)
	var caption=Label.new();caption.position=Vector2(24,54);caption.text="Forked / wind-bent / broken-topped / old sparse · equal height · combined 4.5% target";layer.add_child(caption)
	for i in 12:
		var draw=MeshInstance3D.new();draw.mesh=variants[Rare.DEFINITIONS[i].id][level];draw.scale=Vector3.ONE*7;draw.rotation.y=deg_to_rad(yaw)
		draw.position=Vector3((i%3-1)*15,11-floori(float(i)/3)*10,0);scene.add_child(draw)
		var label=Label.new();label.text=Rare.DEFINITIONS[i].name;label.add_theme_font_size_override("font_size",22);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.size=Vector2(450,45)
		layer.add_child(label);label.position=camera.unproject_position(draw.position-Vector3.UP*.65)-Vector2(225,0)
	for frame in 4:
		await process_frame
		for node in scene.find_children("*","Node3D",true,false):node.force_update_transform()
		RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	check(root.get_texture().get_image().save_png(output.path_join("rare-lod%d-yaw%d.png" % [level,int(yaw)]))==OK,"Could not save rare contact sheet")
	scene.free();layer.free()
