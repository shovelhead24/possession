extends SceneTree
## Calibrate transparent MSAA readback before measuring foreground luminance.
func _initialize():run.call_deferred()
func run():
	var view=SubViewport.new();view.size=Vector2i(128,128);view.own_world_3d=true;view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_4X;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(view)
	var scene=Node3D.new();view.add_child(scene)
	var world=WorldEnvironment.new();var env=Environment.new();world.environment=env;scene.add_child(world)
	env.background_mode=Environment.BG_COLOR;env.background_color=Color(0,0,0,0);env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	var camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.0;camera.position=Vector3(0,0,3);camera.current=true;scene.add_child(camera)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.827,-.757,0),Vector3(.793,-.673,0),Vector3(-.153,.819,0)])
	var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var shader=Shader.new();shader.code="shader_type spatial;render_mode unshaded,cull_disabled,fog_disabled;void fragment(){ALBEDO=vec3(.18,.48,.72);}"
	var material=ShaderMaterial.new();material.shader=shader;mesh.surface_set_material(0,material)
	var instance=MeshInstance3D.new();instance.mesh=mesh;scene.add_child(instance)
	for frame in 4:await process_frame;await RenderingServer.frame_post_draw
	var image=view.get_texture().get_image();image.convert(Image.FORMAT_RGBA8)
	var full_raw=Vector3.ZERO;var full_linear=Vector3.ZERO;var count=0;var edges=[]
	for y in image.get_height():
		for x in image.get_width():
			var pixel=image.get_pixel(x,y)
			if pixel.a>.999 and pixel.r>.01:full_raw+=rgb(pixel);full_linear+=rgb(pixel.srgb_to_linear());count+=1
			elif pixel.a>.05 and pixel.a<.95:edges.append(pixel)
	if count==0 or edges.is_empty():push_error("ALPHA_PROBE no full/partial pixels");quit(1);return
	full_raw/=float(count);full_linear/=float(count)
	var errors={"raw_straight":0.0,"raw_premultiplied":0.0,"linear_straight":0.0,"linear_premultiplied":0.0};var samples=[]
	for pixel in edges:
		var colour=rgb(pixel);var linear=rgb(pixel.srgb_to_linear())
		errors.raw_straight+=colour.distance_to(full_raw)/full_raw.length()
		errors.raw_premultiplied+=colour.distance_to(full_raw*pixel.a)/full_raw.length()
		errors.linear_straight+=linear.distance_to(full_linear)/full_linear.length()
		errors.linear_premultiplied+=linear.distance_to(full_linear*pixel.a)/full_linear.length()
		if samples.size()<8:samples.append({"alpha":pixel.a,"raw":colour,"linear":linear})
	for key in errors:errors[key]/=float(edges.size())
	print("ALPHA_RESOLVE_PROBE ",JSON.stringify({"full_raw":full_raw,"full_linear":full_linear,"edge_count":edges.size(),"errors":errors,"samples":samples}))
	view.queue_free();await process_frame;await process_frame;await process_frame
	quit(0)
func rgb(colour: Color)->Vector3:return Vector3(colour.r,colour.g,colour.b)
