extends SceneTree
var arena
func _initialize():
	create_timer(420).timeout.connect(func(): push_error("PROFILE_TIMEOUT");quit(1))
	run.call_deferred()
func measure(label):
	await create_timer(1.5).timeout
	var samples=[];var start=Time.get_ticks_usec();var previous=start
	while Time.get_ticks_usec()-start<3500000:
		await process_frame
		var now=Time.get_ticks_usec();samples.append((now-previous)/1000.0);previous=now
	samples.sort();var sum=0.0
	for t in samples:sum+=t
	print("PROFILE_CASE ",JSON.stringify({"case":label,"frames":samples.size(),"mean_ms":sum/samples.size(),"p95_ms":samples[int(samples.size()*.95)],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"triangles":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"msaa":root.msaa_3d,"scale":root.scaling_3d_scale}))
func run():
	root.size=Vector2i(1366,768)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	assert("sky-test" in arena.destruction.save_path and "sky-test" in arena.forge.store.path and "sky-test" in arena.actors.store.path and "sky-test" in arena.painted_grass.store.path)
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	var review=arena.cloud_review
	for i in review.viewpoints.entries.size():
		var entry=review.viewpoints.entries[i]
		if entry.kind=="showcase" and entry.index==0:
			await review.viewpoints.visit(i);break
	await create_timer(5).timeout
	review.weather.set_cycling(false);review.day_cycle.animate=false;review.playing=false
	var scenery=arena.showcases.instances[0]
	var tree_nodes=[];var other_scatter_nodes=[]
	for batch in arena.showcases.tree_batches:
		if batch.node.get_parent()==scenery:tree_nodes.append(batch.node)
	for child in scenery.get_children():
		if child is MultiMeshInstance3D and child not in tree_nodes:other_scatter_nodes.append(child)
	print("PROFILE_CONFIG ",JSON.stringify({"tree_batches":tree_nodes.size(),"other_scatter_batches":other_scatter_nodes.size(),"camera":str(arena.camera.global_position),"quality":root.msaa_3d,"scale":root.scaling_3d_scale,"window":str(DisplayServer.window_get_size()),"vsync":DisplayServer.window_get_vsync_mode()}))
	await measure("baseline")
	for n in tree_nodes:n.visible=false
	await measure("no_showcase_trees")
	for n in tree_nodes:n.visible=true
	for n in other_scatter_nodes:n.visible=false
	await measure("no_other_showcase_scatter")
	for n in other_scatter_nodes:n.visible=true
	arena.daylight.sun.shadow_enabled=false
	await measure("no_sun_shadows")
	arena.daylight.sun.shadow_enabled=true
	arena.jitter_trace.set_process(false);arena.jitter_trace.set_physics_process(false)
	await measure("no_diagnostics")
	arena.jitter_trace.set_process(true);arena.jitter_trace.set_physics_process(true)
	root.msaa_3d=Viewport.MSAA_DISABLED
	await measure("no_msaa")
	root.msaa_3d=Viewport.MSAA_2X
	await measure("baseline_repeat")
	print("PROFILE_FINISHED");quit()
