extends SceneTree
## Validate and render the exact Wilderness loader, without a game arena or saves.
const Definitions=preload("res://world/wilderness_tree_variants.gd")
const Original=preload("res://world/tree_patch_assets.gd")
const AssetsPath="res://world/wilderness_tree_assets.gd"
var output=""
var failures: Array[String]=[]
var variants={}
var audit=[]
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tree-variant-output="):output=arg.trim_prefix("--tree-variant-output=")
	create_timer(120).timeout.connect(func():push_error("WILDERNESS_TREE_PREVIEW_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool,message: String) -> bool:
	if not condition:failures.append(message);push_error(message)
	return condition
func arrays(mesh: Mesh) -> Array:
	var result=[]
	for surface in mesh.get_surface_count():result.append(mesh.surface_get_arrays(surface))
	return result
func triangles(mesh: Mesh) -> int:
	var count=0
	for surface in mesh.get_surface_count():
		var data=mesh.surface_get_arrays(surface);var indices: Variant=data[Mesh.ARRAY_INDEX]
		count+=floori(float(indices.size() if indices!=null and not indices.is_empty() else data[Mesh.ARRAY_VERTEX].size())/3)
	return count
func bark_base(mesh: Mesh) -> Vector3:
	var low=Vector3(INF,INF,INF);var high=Vector3(-INF,-INF,-INF)
	var floor_y=mesh.get_aabb().position.y
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface) is ShaderMaterial:continue
		for vertex in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if vertex.y<floor_y+.0005:low=low.min(vertex);high=high.max(vertex)
	return Vector3((low.x+high.x)*.5,floor_y,(low.z+high.z)*.5)
func run() -> void:
	if not check(ResourceLoader.exists(AssetsPath),"Wilderness tree loader is not available yet"):
		quit(1);return
	var script=load(AssetsPath)
	if not check(script!=null and script.can_instantiate(),"Wilderness tree loader failed to compile"):
		quit(1);return
	variants=script.new().load_meshes()
	check(Definitions.DEFINITIONS.size()==10 and variants.size()==22,"Wilderness must retain ten regular tree variants alongside twelve rare forms")
	var originals=Original.new().load_meshes();var ids={};var sources={};var weight=0.0;var signatures=[]
	for index in Definitions.DEFINITIONS.size():
		var definition=Definitions.DEFINITIONS[index];var id: String=definition.id
		check(not ids.has(id) and not sources.has(definition.source),"Tree definitions must use distinct IDs and authored source shapes")
		ids[id]=true;sources[definition.source]=true;weight+=float(definition.weight)
		if not check(variants.has(id),"Wilderness loader omitted "+id):continue
		var lods: Array=variants[id]
		check(lods.size()==4,"Every tree must have all four LODs: "+id)
		var entry={"id":id,"name":definition.name,"source":definition.source,"weight":definition.weight,"lods":[]}
		var root=Vector3.ZERO
		for level in 4:
			var mesh: Mesh=lods[level];var bounds=mesh.get_aabb()
			var generated=mesh.has_meta("wilderness_impostor")
			if generated:
				var bake: Resource=mesh.get_meta("impostor_bake")
				check(level==3 and bake.get_meta("source_lod")==2 and bake.get_meta("center")==Vector3(0,.5,0),"Generated impostor lost its source or root frame: "+id)
				check(bounds.has_point(Vector3.ZERO) and bounds.has_point(Vector3.UP),"Generated impostor culling bounds exclude the source tree")
			else:check(bounds.size.y>.94 and bounds.size.y<1.05 and bounds.position.y>-.025,"Tree height/base changes between LODs: "+id+"/"+str(level))
			check(mesh.get_surface_count()>0 and triangles(mesh)>0,"Empty tree mesh: "+id)
			if definition.profile.pack=="fir":
				check(arrays(mesh)==arrays(originals[id][level]),"Current fir geometry or UVs changed: "+id+"/"+str(level))
			elif level<3:
				var base=bark_base(mesh)
				if level==0:root=base
				check(base.is_finite() and base.length()<.025 and base.distance_to(root)<.025,"Pine trunk moves at a LOD transition: "+id+"/"+str(level))
			var leaf_surfaces=0
			for surface in mesh.get_surface_count():
				var material=mesh.surface_get_material(surface)
				if material is ShaderMaterial:
					leaf_surfaces+=1
					if generated:
						check(material.get_shader_parameter("albedo_atlas") is Texture2D and material.get_shader_parameter("normal_atlas") is Texture2D,"Generated impostor lost its colour/normal textures: "+id)
					else:check(material.get_shader_parameter("tex") is Texture2D,"Foliage/billboard lost its authored texture: "+id)
					if definition.profile.pack=="pine" and not generated:
						var tint: Variant=material.get_shader_parameter("tint")
						var tint_vector=Vector3.ZERO
						if tint is Vector3:tint_vector=tint
						elif tint is Color:tint_vector=Vector3(tint.r,tint.g,tint.b)
						check(tint!=null and tint_vector.is_equal_approx(definition.profile.tint),"Pine tint differs between LODs: "+id+"/"+str(level))
			check(leaf_surfaces==1,"Expected one foliage/billboard surface per tree LOD: "+id)
			entry.lods.append({"level":level,"triangles":triangles(mesh),"bounds":str(bounds),"surfaces":mesh.get_surface_count()})
		var signature=arrays(lods[0]);check(signature not in signatures,"Two tree variants have identical structural geometry");signatures.append(signature);audit.append(entry)
		for level in 3:check(triangles(lods[level])>=triangles(lods[level+1]),"Tree LOD detail increases with distance: "+id)
	check(is_equal_approx(weight,100.0),"Default tree weights should sum to 100 percent")
	for index in 3:check(Definitions.DEFINITIONS[index].id==["Christmas tree","Christmas tree_2","Christmas tree_3"][index],"Legacy saved tree IDs or ordering changed")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		FileAccess.open(output.path_join("selected-ten-loader-audit.json"),FileAccess.WRITE).store_string(JSON.stringify(audit,"  "))
		if DisplayServer.get_name()!="headless":
			for level in [0,2,3]:await render_sheet(level)
	if failures.is_empty():print("WILDERNESS_TREE_PREVIEW_PASS: ten unique authored shapes, unchanged legacy fir geometry/UVs, matching textured/tinted LOD0..3, stable pine trunk roots and 100% default weights")
	else:print("WILDERNESS_TREE_PREVIEW_FAIL: ",failures)
	quit(0 if failures.is_empty() else 1)
func render_sheet(level: int) -> void:
	root.size=Vector2i(1800,1100);root.msaa_3d=Viewport.MSAA_4X
	var scene=Node3D.new();root.add_child(scene)
	var environment=WorldEnvironment.new();environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.18,.23,.27)
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.7;scene.add_child(environment)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-35,-30,0);sun.light_energy=1.1;scene.add_child(sun)
	var camera=Camera3D.new();scene.add_child(camera);camera.position=Vector3(0,0,80);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=27;camera.current=true
	var ui=CanvasLayer.new();root.add_child(ui)
	var title=Label.new();ui.add_child(title);title.position=Vector2(24,12);title.add_theme_font_size_override("font_size",28);title.text="Wilderness evergreens · ten authored silhouettes · LOD"+str(level)
	var caption=Label.new();ui.add_child(caption);caption.position=Vector2(24,53);caption.text="Common height for comparison · current dense firs 75% / seven pine accents 25% · exact Wilderness materials and LODs"
	for index in Definitions.DEFINITIONS.size():
		var definition=Definitions.DEFINITIONS[index]
		var model=MeshInstance3D.new();model.mesh=variants[definition.id][level];model.scale=Vector3.ONE*7.0
		model.position=Vector3((index%5-2)*8,2.3-floori(float(index)/5)*11,0);scene.add_child(model)
		var label=Label.new();ui.add_child(label);label.add_theme_font_size_override("font_size",22);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.text=definition.name+"\n"+str(int(definition.weight))+"% · "+("current fir" if index<3 else "pine accent")
		label.size=Vector2(340,70);label.position=camera.unproject_position(model.position-Vector3.UP*.45)-Vector2(170,0)
	for frame in 8:
		await process_frame
		camera.force_update_transform();RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var path=output.path_join("selected-ten-lod"+str(level)+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Failed to save selected-tree preview")
	print("WILDERNESS_TREE_PREVIEW ",path)
	scene.free();ui.free()
