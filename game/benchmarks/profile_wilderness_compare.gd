extends SceneTree
## Use a private project/profile and all eight overrides. See validation.md.
const Ring=preload("res://world/terrain_drive_ring.gd")
const SEED=9102026
var arena
var output=""
var failures=0
var kit
var aliens

func _initialize():
	var args={}
	for arg in OS.get_cmdline_user_args():
		var pair=arg.split("=",true,1)
		if pair.size()!=2:continue
		if args.has(pair[0]):
			printerr("Duplicate option ",pair[0]);quit(1);return
		args[pair[0]]=pair[1].replace("\\","/").simplify_path()
	output=args.get("--review-output","")
	if not output.is_absolute_path() or "/sky-test/" not in output or not DirAccess.dir_exists_absolute(output) or OS.get_user_data_dir().get_file()=="Possession":
		printerr("Use an isolated Godot profile and an existing sky-test directory");quit(1);return
	for key in ["--drive-edits-file","--tree-paint-file","--forge-file","--actors-file","--vehicle-tuning-dir","--devices-file","--aim-settings-file","--drive-trace-dir"]:
		var path=args.get(key,"")
		if not path.begins_with(output+"/") and not (key=="--vehicle-tuning-dir" and path==output):
			printerr("Missing or unsafe ",key);quit(1);return
		if key in ["--drive-edits-file","--tree-paint-file","--forge-file","--actors-file"] and not FileAccess.file_exists(path):
			printerr("Missing layout ",key);quit(1);return
	create_timer(510).timeout.connect(func():push_error("PROFILE_TIMEOUT");quit(1))
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failures+=1
		printerr("PROFILE_FAILED ",message)

func capture(label):
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,label)

func measure(label,seconds=5.0):
	# Keep file I/O, screenshots, sorting and formatting outside timed frames.
	var rows=[]
	var times=[]
	var hp=aliens.health
	var shots=arena.weapons.shots
	var peak_bolts=0
	var cpu=aliens.telemetry()
	var start_pos=kit.car.global_position
	var refresh=arena.showcases.refresh
	var ticks=Engine.get_physics_frames()
	var start=Time.get_ticks_usec()
	var prev=start
	while prev-start<seconds*1000000:
		await process_frame
		var now=Time.get_ticks_usec()
		var dt=(now-prev)*.001
		var bolts=aliens.bolts.bolts.size()
		peak_bolts=maxi(peak_bolts,bolts)
		var coord=Ring.coordinates(kit.car.global_position if kit.driving else arena.camera.global_position)
		var frame=Engine.get_physics_frames()
		rows.append([dt,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000,frame-ticks,
			OS.get_static_memory_usage()/1048576.0,arena.showcases.refresh>refresh,
			coord.x,coord.z,kit.car.linear_velocity.length(),kit.car.grounded_count,
			kit.car.streaming_suspended,aliens.enemies.size(),bolts,hp-aliens.health,
			arena.weapons.shots-shots,arena.streamer.last_phase,arena.streamer.last_phase_at,now,arena.streamer.last_phase_ms,arena.tile_entries.size(),arena.streamer.pending.size(),arena.destruction.warming])
		prev=now;refresh=arena.showcases.refresh;ticks=frame
		times.append(dt)
	var after=aliens.telemetry()
	var n=times.size()
	times.sort()
	var result={"case":label,"frames":n,"mean":(prev-start)*.001/n,"median":times[n/2],
		"p95":times[int(n*.95)],"p99":times[int(n*.99)],"max":times[-1],
		"actor_ms_per_frame":(after.actor_usec_total-cpu.actor_usec_total)*.001/n,
		"bolts":peak_bolts,"damage":hp-aliens.health,"shots":arena.weapons.shots-shots,
		"metres":start_pos.distance_to(kit.car.global_position) if kit.driving else 0,
		"camera":str(arena.camera.global_transform)}
	var file=FileAccess.open(output.path_join(label+".csv"),FileAccess.WRITE)
	if not file:
		check(false,"trace output");return result
	file.store_line("ms,draws,primitives,physics_ms,ticks,static_mib,lod_refresh,arc,lateral,speed,wheels,suspended,enemies,bolts,damage,shots,stream_phase,phase_us,now_us,phase_ms,resident,pending,warming")
	for row in rows:file.store_csv_line(PackedStringArray(row))
	file.close()
	print("PROFILE_CASE ",JSON.stringify(result))
	return result

func run():
	root.size=Vector2i(1366,768)
	seed(SEED)
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	arena=load("res://world/wilderness_demo.tscn").instantiate()
	root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	await capture("briefing")
	arena.loading.close()
	Engine.max_fps=0
	kit=arena.vehicle_kit;aliens=arena.aliens
	var review=arena.cloud_review
	while not review.defaults_started or not review.viewpoints.player_start.startup_checked or review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	review.weather.set_preset(2);review.day_cycle.set_hour(12)
	review.playing=false;review.cloud_time=0
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	print("PROFILE_CONFIG ",JSON.stringify({"scene":arena.scene_file_path,"engine":Engine.get_version_info().string,
		"seed":SEED,"weather":review.weather_profile.name,"hour":review.day_cycle.hour,
		"msaa":root.msaa_3d,"scale":root.scaling_3d_scale,"window":str(root.size),
		"vsync":DisplayServer.window_get_vsync_mode(),"edits":arena.destruction.cuts.size(),
		"showcase_edits":arena.showcase_edits.cuts.size(),"painted":arena.painted_trees.store.records.size(),
		"actors":arena.actors.store.records.size(),"ai_debug":arena.ai_debug.enabled}))
	check(root.size==Vector2i(1366,768) and root.msaa_3d==Viewport.MSAA_2X and root.scaling_3d_scale==1.0,"viewport")
	await scenarios()
	print("PROFILE_FINISHED failures=",failures)
	quit(1 if failures else 0)

func stationary(compare: bool,label="static"):
	var tour=arena.cloud_review.viewpoints
	for i in tour.entries.size():
		var entry=tour.entries[i]
		if entry.kind=="showcase" and entry.index==0:
			await tour.visit(i)
			break
	await create_timer(3).timeout
	var site=arena.showcases.instances[0]
	var regular=[]
	var rare=[]
	var scatter=[]
	var original={}
	for batch in arena.showcases.tree_batches:
		if batch.node.get_parent()==site:regular.append(batch.node)
	for node in site.get_children():
		if node is MultiMeshInstance3D:
			original[node]=node.visible
			if node.has_meta("forest_rare_pool"):rare.append(node)
			elif node not in regular:scatter.append(node)
	for group in [regular,rare,scatter]:
		var count=0
		for node in group:
			if node.is_visible_in_tree():count+=node.multimesh.instance_count
		print("PROFILE_GROUP batches=",group.size()," instances=",count)
		check(count>0,"empty forest group")
	await capture(label)
	await create_timer(1).timeout
	await measure(label)
	if compare:
		for pair in [["no_showcase_trees",regular+rare],["no_rare",rare],["no_other_showcase_scatter",scatter]]:
			for node in pair[1]:node.hide()
			await create_timer(1.5).timeout
			await measure(pair[0])
			for node in pair[1]:
				check(not node.visible,"unexpected reactivation")
				node.visible=original[node]
		var sun=arena.daylight.sun
		var shadows=sun.shadow_enabled
		sun.shadow_enabled=false
		await create_timer(1.5).timeout
		await measure("no_sun_shadows")
		sun.shadow_enabled=shadows
		var trace=arena.jitter_trace
		var was_process=trace.is_processing()
		var was_physics=trace.is_physics_processing()
		trace.set_process(false);trace.set_physics_process(false)
		await create_timer(1.5).timeout
		await measure("no_diagnostics")
		trace.set_process(was_process);trace.set_physics_process(was_physics)
		var msaa=root.msaa_3d
		root.msaa_3d=Viewport.MSAA_DISABLED
		await create_timer(1.5).timeout
		await measure("no_msaa")
		root.msaa_3d=msaa
		await create_timer(1.5).timeout
		await measure("static_repeat")
	tour.finish()

func scenarios():
	await stationary(true)
