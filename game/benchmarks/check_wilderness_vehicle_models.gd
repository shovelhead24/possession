extends SceneTree
## Model contracts and optional rendered comparison with the actual Warthog.
## This fixture creates no arena, tuning files, actors or player save paths.
const Models=preload("res://world/wilderness_vehicle_models.gd")
const Wishbone=preload("res://world/wishbone_vehicle.gd")
const Importer=preload("res://world/arena_live_content.gd")
var output=""
var failures: Array[String]=[]
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--vehicle-model-output="):output=arg.trim_prefix("--vehicle-model-output=")
	create_timer(75).timeout.connect(func():push_error("VEHICLE_MODELS_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool,message: String) -> void:
	if not condition:failures.append(message);push_error(message)
func bounds(node: Node3D) -> AABB:
	var result=AABB();var first=true;var stack=[[node,Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item=stack.pop_back();var child: Node=item[0];var pose: Transform3D=item[1]
		if child is Node3D:pose*=child.transform
		if child is MeshInstance3D:
			var box: AABB=pose*child.mesh.get_aabb();result=box if first else result.merge(box);first=false
		for descendant in child.get_children():stack.append([descendant,pose])
	return result
func run() -> void:
	var scene=Node3D.new();root.add_child(scene);var models=[]
	for kind in ["mongoose","ghost","scorpion"]:
		var model=Models.build(kind);scene.add_child(model);models.append(model)
		var box=bounds(model);var spec=Models.specs(kind)
		check(box.position.y>-.08 and box.end.y<3.0,"Ground origin or height changed: "+kind)
		check(box.size.x>1.7 and box.size.z>2.6,"Vehicle silhouette collapsed: "+kind)
		for key in ["name","seat","camera_distance","camera_height","hull_size","hull_center","mass"]:check(spec.has(key),"Missing factory spec: "+kind+" "+key)
		var count=0;var triangles=0
		for node in model.find_children("*","MeshInstance3D",true,false):
			count+=1;check(node.material_override!=null,"Missing vehicle material")
			for surface in node.mesh.get_surface_count():
				var arrays=node.mesh.surface_get_arrays(surface)
				var indices: Variant=arrays[Mesh.ARRAY_INDEX]
				triangles+=floori(float(indices.size() if indices!=null and not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size())/3)
		check(count<100 and triangles>700,"Vehicle detail/batching contract changed: "+kind)
		print("VEHICLE_MODEL ",kind," bounds=",box," draws=",count," triangles=",triangles)
	var paint=Models.palette().paint
	check(paint.albedo_color==Color(.19,.235,.13) and is_equal_approx(paint.roughness,.43) and is_equal_approx(paint.metallic,.12),"Human armour must match Warthog's exact paint finish")
	check(is_equal_approx(Models.palette().alien.roughness,paint.roughness) and is_equal_approx(Models.palette().alien.metallic,paint.metallic),"Ghost must retain the same physical finish scale")
	var quad: Node3D=models[0]
	var candidates=[]
	for node in quad.find_children("*","",true,false):
		if String(node.name).to_lower().begins_with("wheel"):candidates.append(node)
	check(candidates.size()==4,"Mongoose must expose exactly four Wheel-prefixed roots")
	var suspension=Wishbone.new();suspension.freeze=true;scene.add_child(suspension)
	quad.reparent(suspension);suspension.setup(quad,Callable(self,"bounds"))
	check(suspension.corners.size()==4,"Wishbone could not find the Mongoose's four wheels")
	# Return the tested quad to a complete static presentation pose.
	for i in suspension.corners.size():
		var corner=suspension.corners[i]
		var wheel: Node3D=corner.spin.get_child(0);wheel.reparent(quad,true)
	quad.reparent(scene);suspension.free()
	var ghost: Node3D=models[1]
	for id in ["MuzzleLeft","MuzzleRight"]:
		var muzzle=ghost.get_node_or_null(id)
		check(muzzle!=null and muzzle.position.z< -2.0,"Ghost forward cannon marker missing: "+id)
	var tank: Node3D=models[2];var turret=tank.get_node("Turret");var barrel=tank.get_node("Turret/Barrel");var muzzle=tank.get_node("Turret/Barrel/Muzzle")
	check(turret.position==Vector3(0,1.25,.25) and barrel.position==Vector3(0,.35,-.75),"Scorpion articulation pivots changed")
	var original=muzzle.global_position;turret.rotation.y=.6;barrel.rotation.x=.2
	check(muzzle.global_position.distance_to(original)>1.0,"Scorpion muzzle does not follow turret and elevation")
	turret.rotation=Vector3.ZERO;barrel.rotation=Vector3.ZERO
	var pods=[];var rollers=[]
	for node in tank.find_children("*","",true,false):
		if node.has_meta("track_pod"):pods.append(node)
		if node.has_meta("track_wheel_radius"):rollers.append(node)
	check(pods.size()==4 and rollers.size()==16,"Scorpion must expose four separate track pods and 16 roller pivots")
	if not output.is_empty():await preview(scene,models)
	scene.free()
	if failures.is_empty():print("WILDERNESS_VEHICLE_MODELS_PASS: coherent finish, batched detail, real four-wheel Wishbone scan, Scorpion articulation/track pivots, Ghost muzzles")
	quit(0 if failures.is_empty() else 1)
func preview(scene: Node3D,models: Array) -> void:
	DirAccess.make_dir_recursive_absolute(output);root.size=Vector2i(1600,1000);root.msaa_3d=Viewport.MSAA_4X
	var importer=Importer.new()
	var warthog=importer.import_source(ProjectSettings.globalize_path("res://../assets/halo_warthog.zip").simplify_path())
	if warthog:
		warthog.name="Current Warthog"
		for animation in warthog.find_children("*","AnimationPlayer",true,false):animation.stop()
		var box=bounds(warthog)
		if box.size.x>box.size.z:warthog.rotate_y(-PI*.5)
		warthog.rotate_y(PI);box=bounds(warthog);warthog.scale*=4.8/maxf(box.size.x,box.size.z);box=bounds(warthog)
		warthog.position-=Vector3(box.get_center().x,box.position.y,box.get_center().z)
		scene.add_child(warthog);preload("res://world/warthog_finish.gd").finish(warthog,Callable(importer,"model_bounds"));models.append(warthog)
	else:check(false,"Actual Warthog source unavailable for style comparison")
	importer.contact_debug.free();importer.free()
	var environment=WorldEnvironment.new();scene.add_child(environment);environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.035,.045,.055)
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color(.68,.75,.85);environment.environment.ambient_light_energy=.65
	var sun=DirectionalLight3D.new();scene.add_child(sun);sun.rotation=Vector3(-.7,-.6,0);sun.light_energy=1.7
	var fill=DirectionalLight3D.new();scene.add_child(fill);fill.rotation=Vector3(.45,2.7,0);fill.light_energy=.45
	var camera=Camera3D.new();scene.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=14.5;camera.position=Vector3(0,0,100);camera.current=true
	var layer=CanvasLayer.new();root.add_child(layer)
	var title=Label.new();layer.add_child(title);title.position=Vector2(30,18);title.text="Wilderness vehicles · shared Warthog finish";title.add_theme_font_size_override("font_size",28)
	var subtitle=Label.new();layer.add_child(subtitle);subtitle.position=Vector2(30,55);subtitle.text="Original procedural counterparts beside the current Warthog · preview scales vary"
	for i in models.size():
		var model: Node3D=models[i];var box=bounds(model)
		var holder=Node3D.new();scene.add_child(holder);model.reparent(holder);model.position-=box.get_center()
		holder.rotation=Vector3(-.41,PI-.55,0)
		var scale_value=minf(5.9/box.size.x,minf(3.7/box.size.y,6.3/box.size.z));holder.scale=Vector3.ONE*scale_value
		holder.position=Vector3(-5.4 if i%2==0 else 5.4,3.0 if i<2 else -3.4,0)
		var caption=Label.new();layer.add_child(caption);caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;caption.size=Vector2(640,75)
		caption.position=Vector2(80 if i%2==0 else 880,440 if i<2 else 905);caption.add_theme_font_size_override("font_size",23)
		caption.text=String(model.name)+"\n%.1f × %.1f × %.1f m"%[box.size.x,box.size.y,box.size.z]
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	var path=output.path_join("vehicle-models-warthog-comparison.png")
	check(root.get_texture().get_image().save_png(path)==OK,"Vehicle comparison screenshot failed")
	print("VEHICLE_MODEL_PREVIEW ",path)
	layer.free()
