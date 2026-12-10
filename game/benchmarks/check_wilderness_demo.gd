extends SceneTree
const Ring=preload("res://world/terrain_drive_ring.gd")
var output_dir := ""
func _initialize():
	create_timer(420).timeout.connect(func():push_error("WILDERNESS_TIMEOUT");quit(1))
	var required := ["--drive-edits-file=", "--tree-paint-file=", "--forge-file=", "--actors-file=", "--vehicle-tuning-dir=", "--devices-file=", "--aim-settings-file=", "--review-output="]
	var remaining := required.duplicate()
	for argument in OS.get_cmdline_user_args():
		for prefix in required:
			if not argument.begins_with(prefix):
				continue
			var path := String(argument).trim_prefix(prefix).replace("\\", "/").simplify_path()
			if not remaining.has(prefix) or not path.is_absolute_path() or "/sky-test/" not in path:
				push_error("Expected isolated review path for "+prefix)
				quit(1)
				return
			if prefix == "--review-output=":
				output_dir = path
			remaining.erase(prefix)
	if not remaining.is_empty() or not DirAccess.dir_exists_absolute(output_dir):
		push_error("Supply all isolated layout and settings flags plus an existing --review-output= directory under sky-test")
		quit(1)
		return
	run.call_deferred()
func capture(name: String):
	await RenderingServer.frame_post_draw
	var result = root.get_texture().get_image().save_png(output_dir.path_join(name+".png"))
	if result != OK:
		push_error("Capture failed: "+name)
		quit(1)
func lock_input(node: Node):
	node.set_process_input(false);node.set_process_unhandled_input(false);node.set_process_unhandled_key_input(false)
	for child in node.get_children():lock_input(child)
func timing(label: String):
	await create_timer(2).timeout
	var samples=[];var start=Time.get_ticks_usec();var last=start
	while Time.get_ticks_usec()-start<3000000:
		await process_frame
		var now=Time.get_ticks_usec();samples.append((now-last)/1000.0);last=now
	samples.sort();var total=0.0
	for value in samples:total+=value
	print("WILDERNESS_AA ",label," frames=",samples.size()," mean_ms=",total/samples.size()," p95_ms=",samples[int(samples.size()*.95)])
func run():
	root.size=Vector2i(1366,768)
	var arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	assert(OS.get_user_data_dir().get_file()=="Possession","Check the project user-data directory")
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	assert("sky-test" in arena.destruction.save_path and "sky-test" in arena.forge.store.path and "sky-test" in arena.actors.store.path and "sky-test" in arena.painted_grass.store.path)
	await capture("wilderness-brief")
	assert(root.msaa_3d==Viewport.MSAA_2X)
	assert(arena.showcases.instances.size()==4)
	var landmarks=arena.get_node("WildernessLandmarks")
	assert(landmarks.structures.size()==4)
	var graphics=arena.get_node("WildernessGraphics")
	graphics.set_quality(5)
	var captured_aa: Dictionary=arena.jitter_trace.frame_context().anti_aliasing
	assert(captured_aa.msaa_3d==Viewport.MSAA_2X and is_equal_approx(captured_aa.render_scale,1.25))
	graphics.set_quality(1)
	for index in landmarks.structures.size():
		var building=landmarks.structures[index]
		var coord=Ring.coordinates(building.global_position)
		assert(absf(coord.x-(-75000.0+50000.0*index))<1.0)
		assert(absf(coord.z)<.01)
		assert(building.scale.y*78.0>=3599)
	arena.loading.close()
	lock_input(arena)
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	await create_timer(5).timeout
	var review=arena.cloud_review
	review.dialog.popup_centered()
	for i in review.tabs.get_tab_count():
		if review.tabs.get_tab_title(i)=="Graphics":review.tabs.current_tab=i
	await capture("wilderness-graphics")
	review.dialog.hide()
	review.weather.set_cycling(false);review.day_cycle.animate=false;review.playing=false
	arena.showcases.set_wind_preset(0)
	for index in 4:
		for i in review.viewpoints.entries.size():
			var entry=review.viewpoints.entries[i]
			if entry.kind=="showcase" and entry.index==index:
				await review.viewpoints.visit(i)
				break
		await create_timer(2).timeout
		assert(review.viewpoints.active)
		for building in landmarks.structures:
			var coord=Ring.coordinates(building.global_position)
			assert(absf(coord.x-float(building.get_meta("ring_arc")))<1.0)
			assert(absf(coord.z-float(building.get_meta("ring_lateral")))<1.0)
		await capture("wilderness-vista-"+str(index))
		if index==0:
			if not "--landmark-only" in OS.get_cmdline_user_args():
				graphics.set_quality(0);await timing("off");await capture("wilderness-aa-off")
				graphics.set_quality(1);await timing("2x");await capture("wilderness-aa-2x")
				graphics.set_quality(3);assert(is_equal_approx(root.scaling_3d_scale,1.25));await timing("supersampling-125");await capture("wilderness-aa-125")
				graphics.set_quality(5);await timing("combined-2x-125");await capture("wilderness-aa-combined")
				graphics.set_quality(1);assert(is_equal_approx(root.scaling_3d_scale,1.0))
			review.weather.set_preset(9);landmarks.update_haze()
			assert(is_equal_approx(float(landmarks.stone.get_shader_parameter("haze_cap")),1.0))
			review.weather.set_preset(2);landmarks.update_haze()
			assert(float(landmarks.stone.get_shader_parameter("haze_cap"))<.8)
			var building=landmarks.structures[0]
			var up=Ring.up_at(building.global_position)
			arena.camera.global_position=building.global_position-building.global_basis.z.normalized()*10500+up*2600
			arena.camera.look_at(building.global_position+up*1800,up)
			await create_timer(1).timeout;await capture("wilderness-structure-detail")
		review.viewpoints.finish()
	print("WILDERNESS_REVIEW_PASS")
	quit()
