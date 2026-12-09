extends SceneTree
## Offline-only impostor recipe. Uses unbaked normalized LOD2 sources and never
## instantiates the game arena or opens player layouts. Generated resources are
## reproducible from source hashes, exact mesh data and capture settings.
const Settings=preload("res://world/wilderness_tree_impostor_settings.gd")
const Definitions=preload("res://world/wilderness_tree_catalog.gd")
const Capture=preload("res://benchmarks/tree_impostor_bake/capture.gdshader")
static var force_rebuild=false

func _initialize() -> void:
	create_timer(1800).timeout.connect(func():push_error("TREE_IMPOSTOR_BAKE_TIMEOUT");quit(1))
	run.call_deferred()

func run() -> void:
	var output=Settings.DIRECTORY;var only=""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--impostor-output="):output=argument.trim_prefix("--impostor-output=")
		elif argument.begins_with("--only-id="):only=argument.trim_prefix("--only-id=")
		elif argument=="--force":force_rebuild=true
	if DisplayServer.get_name()=="headless":
		push_error("Impostor baking requires the rendered Compatibility backend; omit --headless.");quit(1);return
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var script=load("res://world/wilderness_tree_assets.gd")
	if not script or not script.can_instantiate():push_error("Unbaked source loader could not compile");quit(1);return
	var loader=script.new()
	var result=await build(loader.load_source_meshes(),output,only)
	print("WILDERNESS_TREE_BAKE_", "PASS" if result.ok else "FAIL", " ",JSON.stringify(result))
	quit(0 if result.ok else 1)

static func build(variants: Dictionary,output_dir: String,only_id: String="") -> Dictionary:
	var result={"ok":true,"models":[],"errors":[]}
	if DisplayServer.get_name() in ["headless","dummy"]:
		result.ok=false;result.errors.append("A rendered backend is required to bake valid impostor images");return result
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))!=OK:
		result.ok=false;result.errors.append("Cannot create bake output directory");return result
	var tree=Engine.get_main_loop() as SceneTree
	var viewport=SubViewport.new();viewport.size=Vector2i.ONE*(Settings.TILE*Settings.SUPERSAMPLE)
	viewport.transparent_bg=true;viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	viewport.msaa_3d=Viewport.MSAA_DISABLED;viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED;viewport.use_debanding=false
	tree.root.add_child(viewport)
	var scene=Node3D.new();viewport.add_child(scene)
	var environment=WorldEnvironment.new();environment.environment=Environment.new();scene.add_child(environment)
	environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(0,0,0,0)
	environment.environment.ambient_light_energy=0;environment.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	var draw=MeshInstance3D.new();scene.add_child(draw)
	var camera=Camera3D.new();scene.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.near=.01;camera.far=8
	var calibration=await calibrate(viewport,draw,camera)
	if not calibration.ok:
		viewport.free();result.ok=false;result.errors.append(calibration.message);return result
	var signature=Settings.source_signature();var found=false
	for definition in Definitions.DEFINITIONS:
		if definition.profile.pack=="fir" or (not only_id.is_empty() and definition.id!=only_id):continue
		found=true
		var existing_path=output_dir.path_join(definition.id+".res")
		var existing=ResourceLoader.load(existing_path,"",ResourceLoader.CACHE_MODE_IGNORE) if FileAccess.file_exists(existing_path) else null
		if not force_rebuild and Settings.valid(existing,definition.id,signature):
			result.models.append({"id":definition.id,"path":existing_path,"cached":true});continue
		if not variants.has(definition.id) or variants[definition.id].size()<3:
			result.ok=false;result.errors.append("Missing source LOD2: "+definition.id);continue
		var mesh: Mesh=variants[definition.id][2]
		var started=Time.get_ticks_msec()
		var baked=await bake_model(viewport,draw,camera,definition,mesh,output_dir,signature)
		if not baked.ok:result.ok=false;result.errors.append(baked.get("error","Model bake failed"))
		else:
			result.models.append({"id":definition.id,"path":baked.path,"ms":Time.get_ticks_msec()-started})
			print("TREE_IMPOSTOR_MODEL ",definition.id," ",baked.path," ",Time.get_ticks_msec()-started,"ms")
	viewport.free()
	if not found:result.ok=false;result.errors.append("No matching pine definition")
	return result

static func capture(viewport: SubViewport) -> Image:
	for frame in 2:
		viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
		await (Engine.get_main_loop() as SceneTree).process_frame
		for node in viewport.find_children("*","Node3D",true,false):node.force_update_transform()
		# Offscreen bakes must also advance when the game window is minimized.
		RenderingServer.force_draw(false)
	var image=viewport.get_texture().get_image();image.convert(Image.FORMAT_RGBA8)
	return image

static func calibrate(viewport: SubViewport,draw: MeshInstance3D,camera: Camera3D) -> Dictionary:
	var quad=QuadMesh.new();quad.size=Vector2(.4,.4);draw.mesh=quad;draw.position=Settings.CENTER
	var material=ShaderMaterial.new();material.shader=Capture;material.set_shader_parameter("foliage",false);material.set_shader_parameter("pass_mode",1)
	draw.material_override=material;camera.size=1.0;camera.position=Settings.CENTER+Vector3(0,0,2);camera.look_at(Settings.CENTER,Vector3.UP)
	var image=await capture(viewport)
	var pixel=image.get_pixel(image.get_width()/2,image.get_height()/2)
	var correct=absf(pixel.r-.5)<.015 and absf(pixel.g-.5)<.015 and absf(pixel.b-1.0)<.015 and pixel.a>.99
	material.set_shader_parameter("pass_mode",2);material.set_shader_parameter("foliage",true)
	var type_image=await capture(viewport);var white=type_image.get_pixel(type_image.get_width()/2,type_image.get_height()/2)
	material.set_shader_parameter("foliage",false)
	type_image=await capture(viewport);var black=type_image.get_pixel(type_image.get_width()/2,type_image.get_height()/2)
	correct=correct and white.r>.99 and white.a>.99 and black.r<.01 and black.a>.99 and image.get_pixel(0,0).a<.01
	print("TREE_IMPOSTOR_CALIBRATION normal=",pixel," foliage=",white," bark=",black)
	draw.material_override=null;draw.position=Vector3.ZERO
	return {"ok":correct,"message":"Normal atlas encoding calibration failed: "+str(pixel)}

static func bake_material(source: Material) -> ShaderMaterial:
	var material=ShaderMaterial.new();material.shader=Capture
	if source is ShaderMaterial:
		material.set_shader_parameter("foliage",true)
		material.set_shader_parameter("source_tex",source.get_shader_parameter("tex"));material.set_shader_parameter("has_texture",true)
		material.set_shader_parameter("cut",source.get_shader_parameter("cut"));material.set_shader_parameter("source_tint",source.get_shader_parameter("tint"))
	elif source is BaseMaterial3D:
		material.set_shader_parameter("foliage",false);material.set_shader_parameter("source_colour",source.albedo_color)
		material.set_shader_parameter("two_sided",source.cull_mode==BaseMaterial3D.CULL_DISABLED)
		material.set_shader_parameter("has_texture",source.albedo_texture!=null)
		if source.albedo_texture:material.set_shader_parameter("source_tex",source.albedo_texture)
		material.set_shader_parameter("uv_scale",Vector2(source.uv1_scale.x,source.uv1_scale.y));material.set_shader_parameter("uv_offset",Vector2(source.uv1_offset.x,source.uv1_offset.y))
	return material

static func mesh_signature(mesh: Mesh) -> String:
	var context=HashingContext.new();context.start(HashingContext.HASH_SHA256)
	for surface in mesh.get_surface_count():
		context.update(var_to_bytes(mesh.surface_get_arrays(surface)))
		var material=mesh.surface_get_material(surface)
		if material is ShaderMaterial:
			context.update(var_to_bytes([material.get_shader_parameter("cut"),material.get_shader_parameter("tint")]))
			var texture: Texture2D=material.get_shader_parameter("tex")
			if texture:context.update(texture.get_image().get_data())
		elif material is BaseMaterial3D:
			context.update(var_to_bytes([material.albedo_color,material.uv1_scale,material.uv1_offset]))
			if material.albedo_texture:context.update(material.albedo_texture.get_image().get_data())
	return context.finish().hex_encode()

static func bake_model(viewport: SubViewport,draw: MeshInstance3D,camera: Camera3D,definition: Dictionary,source: Mesh,output: String,signature: String) -> Dictionary:
	draw.mesh=source
	var materials=[]
	for surface in source.get_surface_count():
		var material=bake_material(source.surface_get_material(surface));materials.append(material);draw.set_surface_override_material(surface,material)
	var bounds=source.get_aabb();var radius=0.0
	for x in [bounds.position.x,bounds.end.x]:
		for y in [bounds.position.y,bounds.end.y]:
			for z in [bounds.position.z,bounds.end.z]:radius=maxf(radius,Vector3(x,y,z).distance_to(Settings.CENTER))
	var frame_size=2.0*radius*1.04*Settings.TILE/float(Settings.TILE-Settings.GUTTER*2)
	camera.size=frame_size
	var width=Settings.TILE*Settings.VIEWS;var height=Settings.TILE*Settings.ELEVATIONS.size()
	var albedo=Image.create(width,height,false,Image.FORMAT_RGBA8);var normals=Image.create(width,height,false,Image.FORMAT_RGBA8)
	var qa=[];var references=[]
	for row in Settings.ELEVATIONS.size():
		var elevation=deg_to_rad(Settings.ELEVATIONS[row])
		for column in Settings.VIEWS:
			var azimuth=TAU*float(column)/Settings.VIEWS
			var direction=Vector3(sin(azimuth)*cos(elevation),sin(elevation),cos(azimuth)*cos(elevation))
			camera.position=Settings.CENTER+direction*3;camera.look_at(Settings.CENTER,Vector3.UP)
			viewport.size=Vector2i.ONE*(Settings.TILE*Settings.SUPERSAMPLE);viewport.msaa_3d=Viewport.MSAA_DISABLED
			for material in materials:material.set_shader_parameter("source_lod_bias",log(float(Settings.SUPERSAMPLE))/log(2.0))
			var images=[]
			for mode in 3:
				for material in materials:material.set_shader_parameter("pass_mode",mode)
				images.append(await capture(viewport))
			var tile=downsample_capture(images[0],images[1],images[2])
			# Capture actual source visibility at each usable mip resolution. Fixed
			# coverage preservation makes distant cards fuller than the source mesh,
			# whose leaf texture mips deliberately become more open with distance.
			var reference=[];var targets=[]
			for mip in Settings.MIP_LEVELS:
				var pixels=maxi(1,Settings.TILE>>mip);viewport.size=Vector2i.ONE*pixels;viewport.msaa_3d=Viewport.MSAA_4X
				for material in materials:material.set_shader_parameter("source_lod_bias",0.0);material.set_shader_parameter("pass_mode",0)
				var native=await capture(viewport);reference.append(native)
				var native_data=native.get_data();var count=0
				for pixel in pixels*pixels:count+=int(native_data[pixel*4+3]>=128)
				targets.append(float(count)/(pixels*pixels))
			references.append(reference)
			albedo.blit_rect(tile.albedo,Rect2i(Vector2i.ZERO,Vector2i.ONE*Settings.TILE),Vector2i(column,row)*Settings.TILE)
			normals.blit_rect(tile.normals,Rect2i(Vector2i.ZERO,Vector2i.ONE*Settings.TILE),Vector2i(column,row)*Settings.TILE)
			qa.append({"view":column,"elevation":Settings.ELEVATIONS[row],"supersampled_coverage":tile.coverage,"supersampled_covered_pixels":tile.covered,"foliage_pixels":tile.foliage,"native_mip_coverage":targets})
			if tile.covered==0:return {"ok":false,"error":"Empty captured tile: "+definition.id+"/"+str(row)+"/"+str(column)}
	var mipmaps=make_mipmaps(albedo,normals,references)
	var metadata={"schema":Settings.SCHEMA,"id":definition.id,"signature":signature,"mesh_signature":mesh_signature(source),"center":Settings.CENTER,"frame_size":frame_size,"views":Settings.VIEWS,"elevations":PackedFloat32Array(Settings.ELEVATIONS),"tile_size":Settings.TILE,"gutter":Settings.GUTTER,"source_lod":2,"max_mip_level":Settings.MIP_LEVELS-1,"supersample":Settings.SUPERSAMPLE,"cut":Settings.ATLAS_CUT,"albedo":ImageTexture.create_from_image(mipmaps.albedo),"normals":ImageTexture.create_from_image(mipmaps.normals)}
	var resource=Resource.new()
	for key in metadata:resource.set_meta(key,metadata[key])
	var path=output.path_join(definition.id+".res")
	if ResourceSaver.save(resource,path,ResourceSaver.FLAG_COMPRESS)!=OK:return {"ok":false,"error":"Could not save "+path}
	if mipmaps.albedo.save_png(output.path_join(definition.id+"-albedo.png"))!=OK or mipmaps.normals.save_png(output.path_join(definition.id+"-normals.png"))!=OK:return {"ok":false,"error":"Could not save companion atlases"}
	var manifest=metadata.duplicate();manifest.erase("albedo");manifest.erase("normals")
	manifest.center=[Settings.CENTER.x,Settings.CENTER.y,Settings.CENTER.z];manifest.elevations=Settings.ELEVATIONS
	manifest.source=definition.source;manifest.source_file="res://assets/performance_trees/pine_lods.glb";manifest.source_sha256=FileAccess.get_sha256(manifest.source_file)
	manifest.capture={"azimuth":"i*TAU/8; 0=+Z","up":"+Y","normal_rgb":"object_space_normal*.5+.5","normal_alpha":"1 foliage, 0 bark; coverage in albedo alpha","neutral_colour":true,"foliage_tint_included":true,"supersample_texture_lod_bias":2.0,"mips":"native LOD2 alpha masks at each view/resolution (256/128/64/32/16/8/4), coverage-weighted colour/normal, alpha-edge bleed","readback":"two explicit offscreen draws; encoded-premultiplied native colour unassociated before storing"}
	manifest.tiles=qa
	var file=FileAccess.open(output.path_join(definition.id+".json"),FileAccess.WRITE)
	if not file:return {"ok":false,"error":"Could not save bake manifest"}
	file.store_string(JSON.stringify(manifest,"  "));file.close()
	return {"ok":true,"path":path}

static func linear(value: float) -> float:return value/12.92 if value<=.04045 else pow((value+.055)/1.055,2.4)
static func encoded(value: float) -> float:return value*12.92 if value<=.0031308 else 1.055*pow(value,1.0/2.4)-.055

static func downsample_capture(albedo: Image,normals: Image,types: Image) -> Dictionary:
	var a=albedo.get_data();var n=normals.get_data();var t=types.get_data();var size=Settings.TILE;var factor=Settings.SUPERSAMPLE;var source_width=albedo.get_width()
	var out_a=PackedByteArray();var out_n=PackedByteArray();out_a.resize(size*size*4);out_n.resize(size*size*4)
	var lookup=[]
	for i in 256:lookup.append(linear(float(i)/255))
	var covered=0;var foliage=0
	for y in size:
		for x in size:
			var weight=0.0;var colour=Vector3.ZERO;var normal=Vector3.ZERO;var leaf=0.0
			for sy in factor:
				for sx in factor:
					var index=((y*factor+sy)*source_width+x*factor+sx)*4
					var alpha=float(a[index+3])/255
					if alpha==0:continue
					weight+=alpha;colour+=Vector3(lookup[a[index]],lookup[a[index+1]],lookup[a[index+2]])*alpha
					normal+=Vector3(float(n[index])/255*2-1,float(n[index+1])/255*2-1,float(n[index+2])/255*2-1)*alpha;leaf+=float(t[index])/255*alpha
			var target=(y*size+x)*4
			if weight>0:
				colour/=weight;normal=normal.normalized()
				out_a[target]=clampi(roundi(encoded(colour.x)*255),0,255);out_a[target+1]=clampi(roundi(encoded(colour.y)*255),0,255);out_a[target+2]=clampi(roundi(encoded(colour.z)*255),0,255)
				out_a[target+3]=clampi(roundi(weight/(factor*factor)*255),0,255)
				out_n[target]=clampi(roundi((normal.x*.5+.5)*255),0,255);out_n[target+1]=clampi(roundi((normal.y*.5+.5)*255),0,255);out_n[target+2]=clampi(roundi((normal.z*.5+.5)*255),0,255);out_n[target+3]=255 if leaf/weight>=.5 else 0
				if out_a[target+3]>=128:covered+=1;foliage+=int(out_n[target+3]==255)
	return {"albedo":Image.create_from_data(size,size,false,Image.FORMAT_RGBA8,out_a),"normals":Image.create_from_data(size,size,false,Image.FORMAT_RGBA8,out_n),"covered":covered,"foliage":foliage,"coverage":float(covered)/(size*size)}

static func make_mipmaps(albedo: Image,normals: Image,references: Array) -> Dictionary:
	var width=albedo.get_width();var height=albedo.get_height();var tile=Settings.TILE
	var calibrated=reference_masks(albedo.get_data(),normals.get_data(),width,height,tile,references,0)
	var border=bleed_edges(calibrated.albedo,calibrated.normals,width,height)
	var a: PackedByteArray=border.albedo;var n: PackedByteArray=border.normals;var all_a=a.duplicate();var all_n=n.duplicate()
	var level=0
	while width>1 or height>1:
		var next_w=maxi(1,width/2);var next_h=maxi(1,height/2);var next_a=PackedByteArray();var next_n=PackedByteArray();next_a.resize(next_w*next_h*4);next_n.resize(next_a.size())
		for y in next_h:
			for x in next_w:
				var weight=0.0;var colour=Vector3.ZERO;var normal=Vector3.ZERO;var leaf=0.0;var count=0
				for dy in 2:
					for dx in 2:
						var sx=mini(width-1,x*2+dx);var sy=mini(height-1,y*2+dy);var index=(sy*width+sx)*4;var alpha=float(a[index+3])/255;count+=1
						weight+=alpha;colour+=Vector3(linear(float(a[index])/255),linear(float(a[index+1])/255),linear(float(a[index+2])/255))*alpha
						normal+=Vector3(float(n[index])/255*2-1,float(n[index+1])/255*2-1,float(n[index+2])/255*2-1)*alpha;leaf+=float(n[index+3])/255*alpha
				var target=(y*next_w+x)*4
				if weight>0:
					colour/=weight;normal=normal.normalized()
					next_a[target]=clampi(roundi(encoded(colour.x)*255),0,255);next_a[target+1]=clampi(roundi(encoded(colour.y)*255),0,255);next_a[target+2]=clampi(roundi(encoded(colour.z)*255),0,255);next_a[target+3]=clampi(roundi(weight/count*255),0,255)
					next_n[target]=clampi(roundi((normal.x*.5+.5)*255),0,255);next_n[target+1]=clampi(roundi((normal.y*.5+.5)*255),0,255);next_n[target+2]=clampi(roundi((normal.z*.5+.5)*255),0,255);next_n[target+3]=255 if leaf/weight>=.5 else 0
		if tile>=2:
			tile/=2
		level+=1
		if level<Settings.MIP_LEVELS:
			calibrated=reference_masks(next_a,next_n,next_w,next_h,tile,references,level);next_a=calibrated.albedo;next_n=calibrated.normals
		border=bleed_edges(next_a,next_n,next_w,next_h);next_a=border.albedo;next_n=border.normals
		all_a.append_array(next_a);all_n.append_array(next_n);a=next_a;n=next_n;width=next_w;height=next_h
	return {"albedo":Image.create_from_data(albedo.get_width(),albedo.get_height(),true,Image.FORMAT_RGBA8,all_a),"normals":Image.create_from_data(normals.get_width(),normals.get_height(),true,Image.FORMAT_RGBA8,all_n)}

static func reference_masks(albedo: PackedByteArray,normals: PackedByteArray,width: int,_height: int,tile: int,references: Array,level: int) -> Dictionary:
	var original=albedo.duplicate()
	for row in Settings.ELEVATIONS.size():
		for column in Settings.VIEWS:
			var reference: PackedByteArray=references[row*Settings.VIEWS+column][level].get_data()
			for y in tile:
				for x in tile:
					var pixel=((row*tile+y)*width+column*tile+x)*4;var source=(y*tile+x)*4
					albedo[pixel+3]=reference[source+3]
					if reference[source+3]==0 or original[pixel+3]!=0:continue
					# A native visibility sample can catch a twig missed by the
					# supersampled average. Keep its source colour and borrow the
					# nearest covered normal/type from this same view only.
					var coverage=float(reference[source+3])/255.0
					# Compatibility MSAA resolves encoded RGB premultiplied by alpha.
					# The stored atlas must contain straight colour before filtering.
					for channel in 3:albedo[pixel+channel]=clampi(roundi(reference[source+channel]/coverage),0,255)
					var nearest=-1;var best=INF
					for dy in range(-4,5):
						for dx in range(-4,5):
							var sx=x+dx;var sy=y+dy
							if sx<0 or sy<0 or sx>=tile or sy>=tile:continue
							var other=((row*tile+sy)*width+column*tile+sx)*4
							var distance=dx*dx+dy*dy
							if original[other+3]>0 and distance<best:best=distance;nearest=other
					if nearest>=0:
						for channel in 4:normals[pixel+channel]=normals[nearest+channel]
					else:
						normals[pixel]=128;normals[pixel+1]=255;normals[pixel+2]=128;normals[pixel+3]=255
	return {"albedo":albedo,"normals":normals}

static func bleed_edges(albedo: PackedByteArray,normals: PackedByteArray,width: int,height: int) -> Dictionary:
	var colour=Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,albedo);colour.fix_alpha_edges()
	# Normal alpha stores surface TYPE, so it cannot be used as coverage during
	# edge dilation. Temporarily borrow albedo coverage, then restore every type.
	var data=normals.duplicate()
	for pixel in width*height:data[pixel*4+3]=albedo[pixel*4+3]
	var direction=Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,data);direction.fix_alpha_edges();data=direction.get_data()
	for pixel in width*height:data[pixel*4+3]=normals[pixel*4+3]
	return {"albedo":colour.get_data(),"normals":data}
