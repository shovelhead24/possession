extends SceneTree
## Controlled source LOD2 / old atlas / generated impostor comparison.
## Fast fixture only: no Wilderness scene or player save is loaded.
const Loader=preload("res://world/wilderness_tree_assets.gd")
const Definitions=preload("res://world/wilderness_tree_catalog.gd")
const Settings=preload("res://world/wilderness_tree_impostor_settings.gd")
const Helper=preload("res://world/wilderness_tree_impostor.gd")
const PIXELS=[64,128]
const LIGHTS=["day","sunset","overcast"]
var output=""
var requested="wilderness_pine_umbrella"
var all_models=false
var rare_only=false
var enforce=false
var do_profile=false
var quick=false
var cut_override=-1.0
var view: SubViewport
var scene: Node3D
var visual: MeshInstance3D
var camera: Camera3D
var sun: DirectionalLight3D
var environment: Environment
var linear_lut=PackedFloat32Array()
var failures: Array[String]=[]
var results=[]

func _initialize():
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--tree-impostor-output="):output=value.trim_prefix("--tree-impostor-output=")
		if value.begins_with("--impostor-id="):requested=value.trim_prefix("--impostor-id=")
		if value=="--all-pine-impostors":all_models=true
		if value=="--all-rare-impostors":all_models=true;rare_only=true
		if value=="--enforce-impostor-gates":enforce=true
		if value=="--impostor-profile":do_profile=true
		if value=="--impostor-quick":quick=true
		if value.begins_with("--impostor-cut="):cut_override=float(value.trim_prefix("--impostor-cut="))
	create_timer(600).timeout.connect(func():push_error("TREE_IMPOSTOR_COMPARE_TIMEOUT");quit(1))
	run.call_deferred()

func check(condition: bool,message: String):
	if not condition:failures.append(message);push_error(message)

func setup_stage():
	root.size=Vector2i(768,512);Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=false
	RenderingServer.global_shader_parameter_set("ring_origin_offset",Vector3.ZERO)
	view=SubViewport.new();view.size=Vector2i(256,256);view.own_world_3d=true;view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_4X;view.render_target_update_mode=SubViewport.UPDATE_DISABLED;root.add_child(view)
	scene=Node3D.new();view.add_child(scene)
	var world=WorldEnvironment.new();environment=Environment.new();world.environment=environment;scene.add_child(world)
	environment.background_mode=Environment.BG_COLOR;environment.background_color=Color(0,0,0,0)
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.ambient_light_color=Color.WHITE;environment.ambient_light_sky_contribution=0
	environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	sun=DirectionalLight3D.new();sun.shadow_enabled=false;scene.add_child(sun)
	visual=MeshInstance3D.new();visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scene.add_child(visual)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.near=.01;camera.far=100;camera.current=true;scene.add_child(camera)
	for value in 256:linear_lut.append(Color(float(value)/255,0,0).srgb_to_linear().r)

func lighting(label: String):
	match label:
		"day":
			environment.ambient_light_energy=.3;environment.ambient_light_color=Color(.83,.9,1)
			sun.light_color=Color(1,.96,.86);sun.light_energy=1.0;sun.rotation_degrees=Vector3(-45,-30,0)
		"sunset":
			environment.ambient_light_energy=.22;environment.ambient_light_color=Color(.65,.73,.88)
			sun.light_color=Color(1,.56,.28);sun.light_energy=.85;sun.rotation_degrees=Vector3(-8,60,0)
		"overcast":
			environment.ambient_light_energy=.8;environment.ambient_light_color=Color(.82,.87,.94);sun.light_energy=0

func frame_camera(reference: Mesh,azimuth: float,elevation: float,pixels: int):
	var az=deg_to_rad(azimuth);var el=deg_to_rad(elevation)
	var outward=Vector3(sin(az)*cos(el),sin(el),cos(az)*cos(el))
	camera.position=Vector3(0,.5,0)+outward*10;camera.look_at(Vector3(0,.5,0),Vector3.UP)
	var low=INF;var high=-INF
	for surface in reference.get_surface_count():
		for point in reference.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var height: float=point.dot(camera.global_basis.y);low=minf(low,height);high=maxf(high,height)
	camera.size=(high-low)*float(view.size.y)/pixels

func render_mesh(mesh: Mesh) -> Image:
	visual.mesh=mesh
	for frame in 2:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await process_frame
		camera.force_update_transform();sun.force_update_transform();visual.force_update_transform()
		RenderingServer.force_draw(false)
	var image=view.get_texture().get_image();image.convert(Image.FORMAT_RGBA8)
	return image

func comparison(reference: Image,old: Image,current: Image,pixels: int) -> Dictionary:
	var buffers=[reference.get_data(),old.get_data(),current.get_data()]
	var coverage=[0.0,0.0,0.0];var luma=[0.0,0.0,0.0];var xsum=[0.0,0.0,0.0];var ysum=[0.0,0.0,0.0]
	var intersection=[0.0,0.0];var union=[0.0,0.0]
	var root_pixel=camera.unproject_position(Vector3.ZERO)
	var root_distance=[INF,INF,INF];var root_points=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
	var width=reference.get_width();var pixel_count=width*reference.get_height()
	for pixel in pixel_count:
		var offset=pixel*4
		var a_reference=float(buffers[0][offset+3])/255.0;var a_old=float(buffers[1][offset+3])/255.0;var a_current=float(buffers[2][offset+3])/255.0
		for sample in 3:
			var buffer: PackedByteArray=buffers[sample];var a=float(buffer[offset+3])/255.0
			coverage[sample]+=a
			if a>.001:
				# Transparent Compatibility MSAA resolves premultiplied encoded RGB.
				var r=clampi(roundi(buffer[offset]/a),0,255);var g=clampi(roundi(buffer[offset+1]/a),0,255);var b=clampi(roundi(buffer[offset+2]/a),0,255)
				luma[sample]+=(linear_lut[r]*.2126+linear_lut[g]*.7152+linear_lut[b]*.0722)*a
				xsum[sample]+=float(pixel%width)*a;ysum[sample]+=floorf(float(pixel)/width)*a
			if a>.25:
				var point=Vector2(float(pixel%width)+.5,floorf(float(pixel)/width)+.5)
				var distance=point.distance_squared_to(root_pixel)
				if distance<root_distance[sample]:root_distance[sample]=distance;root_points[sample]=point
		intersection[0]+=minf(a_reference,a_old);union[0]+=maxf(a_reference,a_old)
		intersection[1]+=minf(a_reference,a_current);union[1]+=maxf(a_reference,a_current)
	check(coverage[0]>8,"Reference tree did not render enough foreground pixels")
	check(coverage[2]>8,"Generated impostor did not render foreground pixels")
	var metrics=[]
	for sample in 3:
		metrics.append({"coverage_pixels":coverage[sample],"mean_linear_luma":luma[sample]/maxf(coverage[sample],.0001),"integrated_luma":luma[sample]/pixel_count,"centroid":Vector2(xsum[sample],ysum[sample])/maxf(coverage[sample],.0001)})
	var pair=[]
	for sample in [1,2]:
		var root_delta=(root_points[sample]-root_points[0]).abs()
		pair.append({"iou":intersection[sample-1]/maxf(union[sample-1],.0001),"coverage_ratio":coverage[sample]/maxf(coverage[0],.0001),"brightness_relative_error":absf(metrics[sample].mean_linear_luma-metrics[0].mean_linear_luma)/maxf(metrics[0].mean_linear_luma,.02),"centroid_error_fraction":metrics[sample].centroid.distance_to(metrics[0].centroid)/pixels,"root_mask_error_fraction":root_points[sample].distance_to(root_points[0])/pixels,"root_mask_axis_error_fraction":maxf(root_delta.x,root_delta.y)/pixels,"mean_linear_luma":metrics[sample].mean_linear_luma})
	return {"reference":metrics[0],"old":pair[0],"generated":pair[1]}

func one_pixel_support(reference: Image, current: Image) -> float:
	# A subpixel twig's native MSAA samples and filtered atlas can occupy adjacent
	# pixels. Measure missing/extra branches within a one-pixel raster tolerance,
	# retaining exact fractional-alpha IoU and total coverage as separate metrics.
	var buffers=[reference.get_data(),current.get_data()];var totals=[0.,0.];var matched=[0.,0.]
	var width=reference.get_width();var height=reference.get_height()
	for sample in 2:
		var data: PackedByteArray=buffers[sample];var other: PackedByteArray=buffers[1-sample]
		for y in height:
			for x in width:
				var alpha=float(data[(y*width+x)*4+3])/255.
				if alpha<=.004:continue
				totals[sample]+=alpha;var found=false
				for dy in range(-1,2):
					for dx in range(-1,2):
						var sx=x+dx;var sy=y+dy
						if sx>=0 and sy>=0 and sx<width and sy<height and other[(sy*width+sx)*4+3]>1:found=true;break
					if found:break
				if found:matched[sample]+=alpha
	var recall=matched[0]/maxf(totals[0],.0001);var precision=matched[1]/maxf(totals[1],.0001)
	return 2*recall*precision/maxf(recall+precision,.0001)

func strip(images: Array,filename: String):
	var size: Vector2i=images[0].get_size();var sheet=Image.create(size.x*3,size.y,false,Image.FORMAT_RGBA8);sheet.fill(Color(.22,.27,.31))
	for i in 3:
		var data=images[i].get_data()
		for pixel in size.x*size.y:
			var offset=pixel*4;var alpha=float(data[offset+3])/255.0
			if alpha<=0 or alpha>=1:continue
			for channel in 3:data[offset+channel]=clampi(roundi(data[offset+channel]/alpha),0,255)
		var straight=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,data)
		sheet.blend_rect(straight,Rect2i(Vector2i.ZERO,size),Vector2i(i*size.x,0))
	check(sheet.save_png(output.path_join(filename))==OK,"Could not write comparison strip")

func median(values: Array) -> float:
	values.sort();return values[values.size()/2]

func summarize(rows: Array) -> Dictionary:
	var old_iou=[];var new_iou=[];var old_brightness=[];var new_brightness=[];var coverage_errors=[];var centroid_errors=[];var root_errors=[]
	for row in rows:
		old_iou.append(row.old.iou);new_iou.append(row.generated.iou)
		old_brightness.append(row.old.brightness_relative_error);new_brightness.append(row.generated.brightness_relative_error)
		coverage_errors.append(absf(row.generated.coverage_ratio-1));centroid_errors.append(row.generated.centroid_error_fraction)
		root_errors.append(row.generated.root_mask_error_fraction)
	var before=median(old_iou);var after=median(new_iou);var improvement=(after-before)/maxf(1.0-before,.00001)
	var result={"cases":rows.size(),"old_median_iou":before,"generated_median_iou":after,"silhouette_error_reduction":improvement,"old_median_brightness_error":median(old_brightness),"generated_median_brightness_error":median(new_brightness),"generated_median_coverage_error":median(coverage_errors),"generated_max_centroid_error":centroid_errors.max()}
	var lighting_groups={};var response_old=[];var response_new=[]
	for row in rows:
		var key="%s/%s/%s" % [row.pixels,row.azimuth,row.elevation]
		if not lighting_groups.has(key):lighting_groups[key]={}
		lighting_groups[key][row.light]=row
	for group in lighting_groups.values():
		if not group.has("overcast"):continue
		for light in ["day","sunset"]:
			if not group.has(light):continue
			var reference_response=group[light].reference.mean_linear_luma/maxf(group.overcast.reference.mean_linear_luma,.02)
			for entry in [["old",response_old],["generated",response_new]]:
				var response=group[light][entry[0]].mean_linear_luma/maxf(group.overcast[entry[0]].mean_linear_luma,.02)
				entry[1].append(absf(response-reference_response)/maxf(reference_response,.02))
	result["old_median_lighting_response_error"]=median(response_old)
	result["generated_median_lighting_response_error"]=median(response_new)
	result["silhouette_gate"]=improvement>=.35
	result["brightness_gate"]=result.generated_median_brightness_error<=.2 and result.generated_median_brightness_error<=result.old_median_brightness_error
	result["coverage_gate"]=result.generated_median_coverage_error<=.2
	result["generated_max_root_mask_error"]=root_errors.max()
	result["alignment_gate"]=true
	for row in rows:
		# Visible alpha support is quantized to raster pixels. The authored-root
		# marker fixture independently verifies geometric registration.
		if row.generated.root_mask_axis_error_fraction>ceilf(.03*row.pixels)/row.pixels+.00001:result.alignment_gate=false
	return result

func compare_model(id: String,source: Array,bake: Resource) -> Dictionary:
	var generated=Helper.from_bake(bake,false);var rows=[]
	var previous: Mesh=source[3];var sparse=id.begins_with("wilderness_rare_")
	if sparse:
		previous=Helper.from_bake(bake,false)
		previous.surface_get_material(0).shader=Helper.ImpostorShader
	if cut_override>=0:generated.surface_get_material(0).set_shader_parameter("cut",cut_override)
	check(source[2].get_aabb().position.y>-.03,"Source LOD2 root was not normalized")
	var elevations=[0.0,35.0] if quick else [0.0,17.5,35.0,70.0]
	var azimuths=[0.0,90.0] if quick else [0.0,22.5,45.0,67.5,90.0,135.0]
	for pixels in PIXELS:
		for elevation in elevations:
			for azimuth in azimuths:
				frame_camera(source[2],azimuth,elevation,pixels)
				for light in LIGHTS:
					lighting(light)
					var reference=await render_mesh(source[2]);var old=await render_mesh(previous);var current=await render_mesh(generated)
					var row=comparison(reference,old,current,pixels);row.merge({"pixels":pixels,"azimuth":azimuth,"elevation":elevation,"light":light});rows.append(row)
					if sparse:row.generated["one_pixel_support_f1"]=one_pixel_support(reference,current)
					if (azimuth==0 and elevation==0) or (azimuth==90 and elevation==35 and pixels==64) or (azimuth==45 and elevation==70 and pixels==128):
						strip([reference,old,current],"%s-%s-az%d-el%d-%dpx-ref-old-new.png" % [id,light,int(azimuth),int(elevation),pixels])
	var summary=summarize(rows);summary["id"]=id
	if sparse:
		var supports=[]
		for row in rows:supports.append(row.generated.one_pixel_support_f1)
		summary["baseline"]="same_atlas_hard_cutout"
		summary["one_pixel_support_median_f1"]=median(supports)
		summary["one_pixel_support_minimum_f1"]=supports.min()
		summary.silhouette_gate=median(supports)>=.98 and supports.min()>=.95
		summary.brightness_gate=summary.generated_median_brightness_error<=.2
	print("TREE_IMPOSTOR_COMPARE ",JSON.stringify(summary))
	if enforce:
		for gate in ["silhouette_gate","brightness_gate","coverage_gate","alignment_gate"]:check(summary[gate],id+" failed "+gate)
	return {"id":id,"summary":summary,"cases":rows}

func profile_mesh(mesh: Mesh,label: String) -> Dictionary:
	visual.hide();view.size=Vector2i(1024,640);camera.projection=Camera3D.PROJECTION_PERSPECTIVE;camera.fov=65
	camera.position=Vector3(0,35,190);camera.look_at(Vector3(0,5,0),Vector3.UP);camera.far=500
	var node=MultiMeshInstance3D.new();node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scene.add_child(node)
	var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=400;node.multimesh=mm
	for index in 400:
		var x=float(index%20-10)*8;var z=float(index/20-10)*8;var size=9.0+float(index%7)
		mm.set_instance_transform(index,Transform3D(Basis(Vector3.UP,index*.721).scaled(Vector3.ONE*size),Vector3(x,0,z)))
	lighting("day");view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for frame in 20:
		await process_frame
		camera.force_update_transform();node.force_update_transform();RenderingServer.force_draw(false);RenderingServer.force_sync()
	var times=[];var draws=0.0;var primitives=0.0
	for frame in 60:
		await process_frame
		var previous=Time.get_ticks_usec();RenderingServer.force_draw(false);RenderingServer.force_sync()
		times.append((Time.get_ticks_usec()-previous)/1000.0)
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME);primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	times.sort();var result={"label":label,"instances":400,"median_ms":times[30],"p95_ms":times[57],"mean_draw_calls":draws/60,"mean_primitives":primitives/60}
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED;node.free();await process_frame
	print("TREE_IMPOSTOR_PROFILE ",JSON.stringify(result));return result

func run():
	check(not output.is_empty(),"Pass --tree-impostor-output=<isolated output folder>")
	if output.is_empty():quit(1);return
	DirAccess.make_dir_recursive_absolute(output)
	setup_stage()
	var source=Loader.new().load_source_meshes();var selected=[]
	for definition in Definitions.DEFINITIONS:
		if rare_only and definition.profile.pack!="rare":continue
		if definition.profile.pack!="fir" and (all_models or definition.id==requested):selected.append(definition.id)
	check(not selected.is_empty(),"No pine impostor selected")
	for id in selected:
		var path=Settings.path_for(id)
		check(FileAccess.file_exists(path),"Missing baked impostor: "+path)
		if not FileAccess.file_exists(path):continue
		var bake=load(path)
		check(Settings.valid(bake,id,Settings.source_signature()),"Baked impostor signature is invalid: "+id)
		results.append(await compare_model(id,source[id],bake))
	var profiles=[]
	if do_profile and not selected.is_empty() and FileAccess.file_exists(Settings.path_for(selected[0])):
		var id: String=selected[0];var generated=Helper.from_bake(load(Settings.path_for(id)),false)
		profiles.append(await profile_mesh(source[id][2],"source_lod2"));profiles.append(await profile_mesh(source[id][3],"old_atlas"));profiles.append(await profile_mesh(generated,"matched_impostor"))
		check(profiles[2].mean_primitives<profiles[0].mean_primitives*.05,"Impostor did not substantially reduce geometry")
	var file=FileAccess.open(output.path_join("impostor-comparison.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"columns":["source_lod2","old_atlas","generated"],"colour_measurement":"encoded RGB unassociated from MSAA alpha, converted to linear luma, then coverage weighted once","profile_method":"one explicit offscreen draw plus GPU sync per sample; no display swap or idle-frame time","results":results,"profiles":profiles,"failures":failures},"\t"));file.close()
	visual.mesh=null;view.free();view=null;visual=null;scene=null;camera=null;sun=null;environment=null;source.clear()
	Helper.sparse_coverage_shader=null
	await process_frame;RenderingServer.force_draw(false);RenderingServer.force_sync();await process_frame
	print("TREE_IMPOSTOR_COMPARISON_COMPLETE models=",results.size()," failures=",failures.size()," enforced=",enforce," output=",output)
	quit(0 if failures.is_empty() else 1)
