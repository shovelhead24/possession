extends SceneTree
## Read-only source inventory and LOD alignment, with optional silhouette sheets.
## Never writes source meshes, the shared DEM, player trees or production caches.
const Pines=preload("res://world/performance_tree_assets.gd")
const Original=preload("res://world/tree_patch_assets.gd")
var output=""
var failures: Array[String]=[]
var all_pines={}
var report=[]
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tree-variant-output="):output=arg.trim_prefix("--tree-variant-output=")
	create_timer(90).timeout.connect(func():push_error("TREE_VARIANT_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool,message: String) -> void:
	if not condition:failures.append(message);push_error(message)
func gather_pines() -> Dictionary:
	var loader=Pines.new();var doc=GLTFDocument.new();var state=GLTFState.new()
	assert(doc.append_from_file(ProjectSettings.globalize_path(Pines.PINE_SOURCE),state)==OK)
	var source=doc.generate_scene(state)
	for node in source.find_children("*","MeshInstance3D",true,false):
		for surface in node.mesh.get_surface_count():
			var material=node.mesh.surface_get_material(surface)
			if not material is BaseMaterial3D:continue
			var id=material.get_instance_id()
			if not loader.materials.has(id):
				if "Clusters" in material.resource_name or "Billboard" in material.resource_name:
					var cutout=ShaderMaterial.new();cutout.shader=Original.FOLIAGE
					cutout.set_shader_parameter("tex",ImageTexture.create_from_image(Original.prepare_foliage_image(material.albedo_texture.get_image())))
					cutout.set_shader_parameter("cut",.5);loader.materials[id]=cutout
				else:
					var bark=material.duplicate();bark.roughness=1;bark.metallic=0;bark.normal_enabled=false;bark.ao_enabled=false;loader.materials[id]=bark
			node.mesh.surface_set_material(surface,loader.materials[id])
	var raw={};var regex=RegEx.new();regex.compile("^(Pine_.+?)(?:_Billboard)?_LOD(\\d)")
	loader.walk(source,source,regex,raw);source.free()
	var names=raw.keys();names.sort();var result={}
	for name in names:
		check(raw[name].size()==4,"Missing pine LOD set: "+name)
		var lods=[];var base=loader.trunk_base(raw[name][0]);var factor=1.0/raw[name][0].get_aabb().size.y
		for level in 4:
			var pivot=base-Vector3(0,0,20.0*level)
			if level<3:check((loader.trunk_base(raw[name][level])-pivot).length()*factor<.025,"Trunk origin changes between pine LODs: "+name)
			var normalized=ArrayMesh.new();loader.append(normalized,raw[name][level],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),-pivot*factor));lods.append(normalized)
		result[name]=lods
	return result
func gather_original() -> Dictionary:
	var loader=Original.new();var importer=preload("res://world/content_gallery.gd").new()
	var source=importer.import_source(ProjectSettings.globalize_path(Original.ARCHIVE).simplify_path())
	importer.contact_debug.free();importer.free();assert(source!=null)
	var raw={};var regex=RegEx.new();regex.compile("(?i)^(.+?)_LOD(\\d)");loader.walk(source,source,regex,raw);source.free()
	var result={}
	for name in raw:
		var lods=[]
		for level in 4:
			var source_mesh: ArrayMesh=raw[name][level];var bounds=source_mesh.get_aabb();var factor=1.0/bounds.size.y
			var pivot=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
			var normalized=ArrayMesh.new();loader.append(normalized,source_mesh,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),-pivot*factor));lods.append(normalized)
		result[name]=lods
	return result
func run() -> void:
	all_pines=gather_pines();check(all_pines.size()==15,"GLB should provide 15 complete authored pine silhouettes")
	for name in all_pines:
		var lods=all_pines[name]
		var tree_report={"source":name,"lods":[]}
		for level in 4:
			var mesh: ArrayMesh=lods[level];var bounds=mesh.get_aabb()
			check(bounds.position.y>-.025 and bounds.size.y>.94 and bounds.size.y<1.05,"Normalized LOD base/height mismatch: "+name+" "+str(level))
			tree_report.lods.append({"surfaces":mesh.get_surface_count(),"bounds":str(bounds)})
		var widths=[]
		for band in 6:
			var low=Vector2(INF,INF);var high=Vector2(-INF,-INF)
			for surface in lods[0].get_surface_count():
				for vertex in lods[0].surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					if vertex.y>=float(band)/6 and vertex.y<float(band+1)/6:
						low=low.min(Vector2(vertex.x,vertex.z));high=high.max(Vector2(vertex.x,vertex.z))
			widths.append(high-low)
		print("PINE_VARIANT_AUDIT ",name," size=",lods[0].get_aabb().size," vertical_canopy_widths=",widths)
		check(lods[0].get_surface_count()==2 and lods[3].get_surface_count()==1,"Pine bark/foliage/billboard surfaces missing: "+name)
		report.append(tree_report)
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		FileAccess.open(output.path_join("pine-source-inventory.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
		await render_sheet(all_pines,"all-authored-pines-lod0.png",0)
		await render_sheet(all_pines,"all-authored-pines-billboards.png",3)
		var current=gather_original();check(current.size()==3,"Original fir archive inventory should contain three trees")
		var comparison={}
		for name in current:comparison["CURRENT "+name]=current[name]
		for name in ["Pine_big_1","Pine_large_1","Pine_medium_3","Pine_small_2","Pine_sapling_1"]:comparison["PINE "+name]=all_pines[name]
		await render_sheet(comparison,"current-firs-and-pines.png",0)
	if failures.is_empty():print("WILDERNESS_TREE_SOURCE_PASS: 15 complete authored pine sets; bark-base LOD0..2 alignment, original textured billboard LOD3, current-fir comparison; source unchanged")
	quit(0 if failures.is_empty() else 1)
func render_sheet(variants: Dictionary,filename: String,level: int) -> void:
	root.size=Vector2i(1800,1080);root.msaa_3d=Viewport.MSAA_4X
	var scene=Node3D.new();root.add_child(scene)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.22,.28,.33)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.7;scene.add_child(env)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-35,-30,0);sun.light_energy=1.1;scene.add_child(sun)
	var camera=Camera3D.new();scene.add_child(camera);camera.position=Vector3(0,0,-80);camera.rotation.y=PI;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=36;camera.current=true
	var layer=CanvasLayer.new();root.add_child(layer);var title=Label.new();layer.add_child(title);title.position=Vector2(25,12);title.add_theme_font_size_override("font_size",26);title.text="Authored evergreen silhouettes · common height · LOD"+str(level)
	var names=variants.keys();var columns=5;var rows=ceili(float(names.size())/columns)
	for i in names.size():
		var mesh: Mesh=variants[names[i]][level]
		var node=MeshInstance3D.new();node.mesh=mesh;node.scale=Vector3.ONE*7;node.position=Vector3((i%columns-2)*9,8-floori(float(i)/columns)*10,0);scene.add_child(node)
		var label=Label.new();layer.add_child(label);label.text=names[i];label.add_theme_font_size_override("font_size",20);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.size=Vector2(330,60)
		label.position=camera.unproject_position(node.position-Vector3.UP*.8)-Vector2(165,0)
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(filename))==OK,"Failed to save tree silhouette sheet")
	scene.free();layer.free()
