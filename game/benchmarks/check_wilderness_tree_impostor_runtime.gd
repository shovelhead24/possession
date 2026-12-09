extends SceneTree
const Impostor=preload("res://world/wilderness_tree_impostor.gd")
const WindAssets=preload("res://world/showcase_wind_assets.gd")
const Foliage=preload("res://mocks/tree_foliage.gdshader")
const Showcases=preload("res://world/performance_showcases.gd")
class CameraArena extends Node3D:
	var camera: Camera3D
var failed=false
var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var tree: MeshInstance3D
var environment: Environment
var sun: DirectionalLight3D
var reference_source: Mesh
func _initialize():
	root.title="Tree impostor runtime regression";root.size=Vector2i(256,256)
	create_timer(40).timeout.connect(func():push_error("IMPOSTOR_RUNTIME_TIMEOUT");quit(1))
	run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message)
func bake_from(albedo: Image, normal: Image) -> Resource:
	var bake=Resource.new()
	for item in [["schema",1],["id","synthetic"],["center",Vector3(0,.5,0)],["frame_size",1.6],["tile_size",128],["gutter",8],["views",8],["elevations",PackedFloat32Array([0,35,70])],["max_mip_level",0]]:bake.set_meta(item[0],item[1])
	bake.set_meta("albedo",ImageTexture.create_from_image(albedo));bake.set_meta("normals",ImageTexture.create_from_image(normal))
	return bake
func synthetic_bake() -> Resource:
	var albedo=Image.create(1024,384,false,Image.FORMAT_RGBA8);albedo.fill(Color.TRANSPARENT)
	var normal=Image.create(1024,384,false,Image.FORMAT_RGBA8);normal.fill(Color(.5,1,.5,1))
	for row in 3:
		var elevation=deg_to_rad(row*35.0)
		var root_y=.5+.5*cos(elevation)/1.6
		var crown_y=.5-.15*cos(elevation)/1.6
		for column in 8:
			var colour=Color((column+1)/10.0,(row+1)/5.0,.15,1)
			for y in 128:
				for x in 128:
					var uv=Vector2((x+.5)/128.0,(y+.5)/128.0)
					if pow((uv.x-.5)/.16,2)+pow((uv.y-crown_y)/(.16*cos(elevation)+.05*sin(elevation)),2)<=1:
						albedo.set_pixel(column*128+x,row*128+y,colour)
					if Vector2((uv.x-.5)*128,(uv.y-root_y)*128).length()<2.2:
						albedo.set_pixel(column*128+x,row*128+y,Color(.03,.03,.95,1))
	return bake_from(albedo,normal)
func render_image() -> Image:
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw;await process_frame
	return viewport.get_texture().get_image()
func statistics(image: Image) -> Dictionary:
	var blue=Vector2.ZERO;var blue_count=0;var crown=Vector2.ZERO;var count=0;var colour=Vector3.ZERO
	for y in image.get_height():
		for x in image.get_width():
			var c=image.get_pixel(x,y)
			if c.b>.25 and c.b>c.r*2 and c.b>c.g*2:blue+=Vector2(x+.5,y+.5);blue_count+=1
			elif c.r+c.g+c.b>.08:crown+=Vector2(x+.5,y+.5);colour+=Vector3(c.r,c.g,c.b);count+=1
	return {"blue":blue/maxi(1,blue_count),"blue_count":blue_count,"crown":crown/maxi(1,count),"count":count,"colour":colour/maxi(1,count)}
func view(azimuth: float, elevation: float, basis: Basis=Basis.IDENTITY):
	tree.transform=Transform3D(basis,Vector3.ZERO)
	var direction=Vector3(sin(azimuth)*cos(elevation),sin(elevation),cos(azimuth)*cos(elevation))
	var center=tree.to_global(Vector3(0,.5,0))
	camera.position=center+basis*direction*5;camera.look_at(center,basis.y.normalized())
func array_mesh(source: Mesh, material: Material) -> ArrayMesh:
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);surface.append_from(source,0,Transform3D(Basis.IDENTITY,Vector3(0,.5,0)))
	var mesh=surface.commit();mesh.surface_set_material(0,material);return mesh
func photometry():
	sun.show();environment.ambient_light_energy=0
	var image=Image.create(1024,384,false,Image.FORMAT_RGBA8);image.fill(Color(.3,.2,.1,1))
	var normals=Image.create(1024,384,false,Image.FORMAT_RGBA8);normals.fill(Color(.5,.5,1,0))
	var bake=bake_from(image,normals)
	var texture=ImageTexture.create_from_image(image)
	var bark=StandardMaterial3D.new();bark.albedo_texture=texture;bark.roughness=1;bark.specular_mode=BaseMaterial3D.SPECULAR_DISABLED;bark.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT
	var box=BoxMesh.new();box.size=Vector3(.4,1,.4)
	reference_source=array_mesh(box,bark);tree.mesh=reference_source;view(0,0)
	var reference=(await render_image()).get_pixel(96,96)
	var transition=Impostor.transition_material(bark,false);tree.mesh=array_mesh(box,transition)
	var transition_pixel=(await render_image()).get_pixel(96,96)
	tree.mesh=Impostor.from_bake(bake)
	var impostor_pixel=(await render_image()).get_pixel(96,96)
	var r=Vector3(reference.r,reference.g,reference.b);var t=Vector3(transition_pixel.r,transition_pixel.g,transition_pixel.b);var i=Vector3(impostor_pixel.r,impostor_pixel.g,impostor_pixel.b)
	check(t.distance_to(r)/maxf(r.length(),.001)<.045 and i.distance_to(r)/maxf(r.length(),.001)<.045,"Bark Lambert energy differs from the StandardMaterial reference")
	print("IMPOSTOR_BARK_LIGHT reference=",r," transition=",t," impostor=",i)
	var leaves=ShaderMaterial.new();leaves.shader=Foliage;leaves.set_shader_parameter("tex",texture)
	tree.mesh=array_mesh(box,leaves);var leaf_reference=(await render_image()).get_pixel(96,96)
	normals.fill(Color(.5,.5,1,1));bake=bake_from(image,normals);tree.mesh=Impostor.from_bake(bake)
	var leaf_impostor=(await render_image()).get_pixel(96,96)
	check(Vector3(leaf_impostor.r-leaf_reference.r,leaf_impostor.g-leaf_reference.g,leaf_impostor.b-leaf_reference.b).length()<.025,"Wrapped foliage light no longer matches the historical source shader")
	print("IMPOSTOR_FOLIAGE_LIGHT reference=",leaf_reference," impostor=",leaf_impostor)
func transition_coverage():
	sun.hide();environment.ambient_light_energy=1
	var image=Image.create(1024,384,false,Image.FORMAT_RGBA8);image.fill(Color.WHITE)
	var normals=Image.create(1024,384,false,Image.FORMAT_RGBA8);normals.fill(Color(.5,.5,1,0))
	var bake=bake_from(image,normals);var far=Impostor.from_bake(bake)
	var source=far.duplicate() as ArrayMesh;source.surface_set_material(0,StandardMaterial3D.new())
	var combined=Impostor.prepare_transition(source,far,false,0,1,false,true)
	check(combined.get_surface_count()==2,"Combined transition did not retain both surfaces")
	tree.hide();view(0,0)
	var draw=MultiMeshInstance3D.new();world.add_child(draw);var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=combined;mm.instance_count=1;draw.multimesh=mm;mm.set_instance_transform(0,Transform3D.IDENTITY)
	var counts=[]
	for blend in [0.0,.25,.5,.75,1.0]:
		mm.set_instance_custom_data(0,Color(0,0,0,blend));counts.append(statistics(await render_image()).count)
	check(counts[0]>1000,"Transition coverage fixture did not render a visible reference")
	for count in counts:check(absi(count-counts[0])<=2,"Complementary transition dither left holes in identical coverage")
	check(draw.multimesh.instance_count==1,"Transition created extra tree instances")
	print("IMPOSTOR_TRANSITION_COVERAGE_PASS oneMM/oneinstance five blends pixel_counts=",counts)
	draw.queue_free();tree.show();await process_frame
func showcase_band_selection(bake: Resource):
	var arena=CameraArena.new();world.add_child(arena);arena.camera=camera
	var manager=Showcases.new();arena.add_child(manager);manager.set_process(false);manager.arena=arena
	var wind=WindAssets.prepare(Impostor.from_bake(bake),3,reference_source)
	manager.wind_variants=[[reference_source,reference_source,reference_source,wind,Impostor.from_bake(bake)]]
	var draw=MultiMeshInstance3D.new();arena.add_child(draw);var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=wind;mm.instance_count=1;draw.multimesh=mm;var pose=Transform3D(Basis.IDENTITY,Vector3(1000,0,0));mm.set_instance_transform(0,pose)
	var batch={"node":draw,"species":0,"lod":3,"lod_bounds":AABB(Vector3(990,0,-10),Vector3(20,0,20))};manager.tree_batches=[batch]
	var identity=draw.get_instance_id()
	for scenario in [[Vector3(1000,0,0),2],[Vector3(1230,0,0),5],[Vector3(1300,0,0),3],[Vector3(3000,0,0),4]]:
		camera.position=scenario[0];manager.refresh=0;manager._process(.3)
		check(batch.lod==scenario[1],"Showcase selected a transition outside its batch root-distance band")
		check(draw.get_instance_id()==identity and mm.get_instance_transform(0)==pose,"Showcase LOD swap changed its MultiMesh or tree transform")
	print("IMPOSTOR_SHOWCASE_BAND_PASS near/combined/far/static retain oneMM and exact root transform")
	arena.queue_free();await process_frame
func run():
	RenderingServer.global_shader_parameter_set("ring_origin_offset",Vector3.ZERO)
	viewport=SubViewport.new();viewport.size=Vector2i(192,192);viewport.transparent_bg=true;viewport.own_world_3d=true;viewport.msaa_3d=Viewport.MSAA_DISABLED;root.add_child(viewport)
	world=Node3D.new();viewport.add_child(world)
	var env=WorldEnvironment.new();environment=Environment.new();environment.background_mode=Environment.BG_COLOR;environment.background_color=Color.BLACK;environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.ambient_light_color=Color.WHITE;environment.ambient_light_energy=1;environment.ambient_light_sky_contribution=0;env.environment=environment;world.add_child(env)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2;world.add_child(camera);camera.current=true
	sun=DirectionalLight3D.new();world.add_child(sun);sun.hide()
	tree=MeshInstance3D.new();world.add_child(tree)
	var bake=synthetic_bake();var mesh=Impostor.from_bake(bake);tree.mesh=mesh
	var colours=[]
	for scenario in [[0.0,0.0,Basis.IDENTITY],[PI*.5,0.0,Basis.IDENTITY],[PI*.5,0.0,Basis(Vector3.UP,1.1)],[PI*.5,0.0,Basis(Vector3.FORWARD,.42)*Basis(Vector3.UP,.9)],[PI*.5,deg_to_rad(35),Basis.IDENTITY],[PI*.5,deg_to_rad(70),Basis.IDENTITY],[PI*.5,deg_to_rad(20),Basis.IDENTITY]]:
		view(scenario[0],scenario[1],scenario[2]);var stats=statistics(await render_image());colours.append(stats.colour)
		check(stats.blue_count>0 and stats.count>20,"Impostor did not render its root/canopy")
		check(stats.blue.distance_to(camera.unproject_position(tree.global_position))<2.6,"Selected view moved the projected tree root")
	check(colours[1].x>colours[0].x+.08,"Azimuth column selection did not rotate around the tree")
	check(colours[1].distance_to(colours[2])<.015 and colours[1].distance_to(colours[3])<.015,"View selection ignored per-instance yaw or ring up")
	check(colours[4].y>colours[1].y+.07 and colours[5].y>colours[4].y+.07,"Elevation row selection failed")
	check(colours[6].distance_to(colours[4])<.015,"Nearest elevated row selection was inconsistent")
	print("IMPOSTOR_VIEW_ROOT_PASS seven azimuth/elevation/yaw/ring cases; projected root within2.6px")
	view(0,0);var wind_mesh=Impostor.from_bake(bake,true);tree.mesh=wind_mesh;var mat: ShaderMaterial=wind_mesh.surface_get_material(0)
	var field=Image.create(8,8,false,Image.FORMAT_RGBA8);field.fill(Color(.5,.5,.5,1));mat.set_shader_parameter("wind_field",ImageTexture.create_from_image(field));mat.set_shader_parameter("wind_strength",1.0);mat.set_shader_parameter("wind_gust",1.0);mat.set_shader_parameter("tree_bend_gain",3.0);mat.set_shader_parameter("wind_direction",Vector2(1,0));mat.set_shader_parameter("wind_time",0.0)
	var first=statistics(await render_image());mat.set_shader_parameter("wind_time",3.0);var second=statistics(await render_image())
	check(first.blue.distance_to(second.blue)<1.8 and first.crown.distance_to(second.crown)>.5,"Impostor wind failed to move the crown about a fixed root")
	tree.basis=Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO);var hidden=statistics(await render_image())
	check(hidden.count==0 and hidden.blue_count==0,"A zero-scale SDF-masked impostor reappeared")
	print("IMPOSTOR_WIND_MASK_PASS crown_delta=",first.crown.distance_to(second.crown)," root_delta=",first.blue.distance_to(second.blue)," zero_scale_pixels=",hidden.count)
	await photometry()
	await transition_coverage()
	var source=reference_source;var wind=WindAssets.prepare(Impostor.from_bake(bake),3,source)
	check(wind.has_meta("wilderness_transition") and wind.get_meta("wilderness_transition").get_surface_count()==source.get_surface_count()+1,"Showcase wind mesh lost its combined transition")
	await showcase_band_selection(bake)
	await RenderingServer.frame_post_draw;viewport.queue_free();await process_frame;await process_frame
	if failed:quit(1);return
	print("WILDERNESS_TREE_IMPOSTOR_RUNTIME_PASS views/root/yaw/ring/wind/zero-mask/source-light/transition")
	quit()
