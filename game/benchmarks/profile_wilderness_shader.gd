extends SceneTree
## Same full scene and viewport for each shader. No save writes; test paths only.
const Ring=preload("res://world/terrain_drive_ring.gd")
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/"
const ORIGINAL=preload("res://benchmarks/performance_reference/showcase_terrain_unconditional.gdshader")
const OPTIMIZED=preload("res://world/showcase_terrain.gdshader")
var arena
var materials=[]
var frozen_shaders={}
func _initialize():
	create_timer(480).timeout.connect(func():push_error("SHADER_PROFILE_TIMEOUT");quit(1))
	run.call_deferred()
func wait_wall(seconds):
	var until=Time.get_ticks_usec()+int(seconds*1000000)
	while Time.get_ticks_usec()<until:await process_frame
func set_shader(which):
	for material in materials:material.shader=ORIGINAL if which=="A" else OPTIMIZED
func measure(which,index):
	set_shader(which);await wait_wall(1.5)
	var samples=[];var start=Time.get_ticks_usec();var previous=start
	while Time.get_ticks_usec()-start<5000000:
		await process_frame
		var now=Time.get_ticks_usec();samples.append((now-previous)/1000.0);previous=now
	samples.sort();var sum=0.0
	for t in samples:sum+=t
	print("SHADER_PAIR ",JSON.stringify({"shader":which,"index":index,"frames":samples.size(),"mean_ms":sum/samples.size(),"median_ms":samples[samples.size()/2],"p95_ms":samples[int(samples.size()*.95)],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"triangles":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"msaa":root.msaa_3d,"scale":root.scaling_3d_scale}))
func freeze_material(material):
	if not material is ShaderMaterial or not material.shader or not "TIME" in material.shader.code:return
	var original: Shader=material.shader
	if not frozen_shaders.has(original):
		var fixed=Shader.new();var pattern=RegEx.new();pattern.compile("\\bTIME\\b")
		fixed.code=pattern.sub(original.code,"17.0",true);frozen_shaders[original]=fixed
	material.shader=frozen_shaders[original]
func freeze_scene(node):
	if node is GeometryInstance3D:freeze_material(node.material_override);freeze_material(node.material_overlay)
	var mesh=null
	if node is MeshInstance3D:
		mesh=node.mesh
		for surface in node.get_surface_override_material_count():freeze_material(node.get_surface_override_material(surface))
	if node is MultiMeshInstance3D and node.multimesh:mesh=node.multimesh.mesh
	if mesh:
		for surface in mesh.get_surface_count():freeze_material(mesh.surface_get_material(surface))
	if node is WorldEnvironment and node.environment and node.environment.sky:freeze_material(node.environment.sky.sky_material)
	if node is RigidBody3D:node.freeze=true
	for child in node.get_children():freeze_scene(child)
func capture(label):
	for which in ["A","B"]:
		set_shader(which)
		await wait_wall(.3);await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"shader-"+label+"-"+which+".png")
func run():
	root.size=Vector2i(1366,768);DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	assert("sky-test" in arena.destruction.save_path and "sky-test" in arena.forge.store.path and "sky-test" in arena.actors.store.path and "sky-test" in arena.painted_grass.store.path)
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	var review=arena.cloud_review
	for i in review.viewpoints.entries.size():
		var entry=review.viewpoints.entries[i]
		if entry.kind=="showcase" and entry.index==0:await review.viewpoints.visit(i);break
	await wait_wall(5)
	review.weather.set_cycling(false);review.day_cycle.animate=false;review.playing=false
	arena.showcases.set_wind_time(17.0)
	materials=arena.showcases.terrain_materials.duplicate()
	assert(materials.size()>0)
	freeze_scene(arena);arena.process_mode=Node.PROCESS_MODE_DISABLED
	arena.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	print("SHADER_CONFIG ",JSON.stringify({"camera":str(arena.camera.global_transform),"window":str(DisplayServer.window_get_size()),"quality":root.msaa_3d,"scale":root.scaling_3d_scale,"materials":materials.size(),"frozen_snapshot":true,"frozen_shader_count":frozen_shaders.size()}))
	# Warm both pipelines before the ABBA runs.
	set_shader("A");await wait_wall(5);set_shader("B");await wait_wall(5)
	await capture("vista")
	var sequence=["A","B","B","A","B","A","A","B"]
	for i in sequence.size():await measure(sequence[i],i)
	# Inspect the close/fading range with the same untouched terrain and lighting.
	var source=preload("res://world/showcase_height_source.gd").new()
	var site=arena.showcases.sites[0];assert(source.load_site(site,arena.showcases.instances[0]))
	for distance in [4.0,16.0,34.0,45.0]:
		var target=Vector2(site.arc+6,site.lateral-850)
		var eye=Vector2(target.x,target.y-distance)
		arena.camera.global_position=Ring.point(eye.x,source.surface_height(eye)+3,eye.y)
		arena.camera.look_at(Ring.point(target.x,source.surface_height(target),target.y),Ring.up_at(arena.camera.global_position))
		await capture("near-"+str(distance))
	print("SHADER_PROFILE_FINISHED");quit()
