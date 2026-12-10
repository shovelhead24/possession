extends "res://benchmarks/profile_wilderness_play.gd"
## Use the isolated autumn fixture. Record every draw, including loading and entry.
var stage="load"
var draws=[]
var start_us=0
var active_stage=""
var last_us=0
var visited=0

func _initialize():
	super._initialize()
	if output.is_empty():return
	RenderingServer.frame_pre_draw.connect(begin_draw)
	RenderingServer.frame_post_draw.connect(end_draw)
	print("COVER_CLOCK ",Time.get_ticks_usec()," ",roundi(Time.get_unix_time_from_system()*1e6))

func begin_draw():
	start_us=Time.get_ticks_usec()
	active_stage=stage

func end_draw():
	var now=Time.get_ticks_usec()
	draws.append([active_stage,start_us,now,now-start_us,now-last_us if last_us else 0,OS.get_static_memory_usage(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	last_us=now

func phase(label: String):
	stage=label
	print("COVER_STEP ",label," ",Time.get_ticks_usec()," ",roundi(Time.get_unix_time_from_system()*1e6))

func capture(label):
	phase("capture_"+label)
	check(not arena.camera.has_node("ShaderSamples"),"startup samples still present")
	check(arena.cloud_review.mode==0 and not arena.daylight.environment.fog_enabled,"briefing weather")
	for i in arena.weapons.models.size():
		check(arena.weapons.models[i].visible==(i==arena.weapons.selected),"weapon visibility")
	programs("briefing")
	await super.capture(label)
	phase("entry")

func frames(count: int):
	for i in count:
		await process_frame
		await RenderingServer.frame_post_draw

func scenarios():
	aliens.health=100000
	var review=arena.cloud_review
	var tour=review.viewpoints
	arena.on_foot.test_controls=true
	await frames(24)
	phase("warthog")
	await park(9970,9130,0.0)
	kit.test_throttle=1;kit.test_brake=false
	var origin=kit.car.global_position
	await create_timer(5).timeout
	kit.test_throttle=0;kit.test_brake=true
	check(kit.car.global_position.distance_to(origin)>35,"drive")
	phase("squad")
	await park(10062,9183,0.0)
	contact(kit.car.global_position)
	await frames(35)
	var feet=aliens.safe_spawn(Ring.point(10061,520,9189))
	if feet==Vector3.INF:check(false,"missing ground");return
	arena.on_foot.activate_at(feet)
	arena.on_foot.yaw=0;arena.on_foot.pitch=-.15
	contact(feet)
	await frames(30)
	var weapons=arena.weapons
	check(weapons.models.size()==6,"six weapons")
	for i in weapons.models.size():
		phase("weapon_"+str(i))
		weapons.select_weapon(i)
		await frames(6)
		weapons.cooldown=0
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		check(weapons.fire(),"fire "+str(i))
		await frames(15)
	phase("grenade")
	arena.throw_grenade()
	await create_timer(3).timeout
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	phase("editor")
	arena.editor.toggle()
	await frames(8)
	arena.editor.select_tool("forge")
	for kind in ["wall","door_sliding","window","ramp"]:
		phase("forge_"+kind)
		arena.editor.start_new(kind)
		await frames(5)
	arena.editor.toggle()
	phase("settings")
	review.dialog.popup_centered()
	for tab in review.tabs.get_tab_count():
		review.tabs.current_tab=tab
		await frames(2)
	review.dialog.hide()
	phase("models")
	tour.begin()
	var actors=arena.actors
	for kind in ["mongoose","ghost","scorpion","tank","trex","crate"]:
		phase("model_"+kind)
		var record=actors.store.make(kind,Ring.point(9970,520,9130))
		if not actors.spawn_actor(record):
			check(false,"spawn "+kind);continue
		actors.applied[record.id]=record
		var body=actors.live[record.id]
		var point=body.global_position
		var up=Ring.up_at(point)
		tour.camera.global_position=point+up*4+Ring.spinward_at(point)*13
		tour.camera.look_at(point+up*1.5,up)
		await frames(8)
		actors.retire(record.id,false)
		actors.applied.erase(record.id)
	phase("tour")
	for i in tour.entries.size():
		var entry=tour.entries[i]
		phase("view_"+str(i)+"_"+entry.kind)
		await tour.visit(i)
		arena.showcases.refresh=0
		await frames(7 if entry.kind=="showcase" else 3)
		visited+=1
	for site in arena.showcases.instances.size():
		var view=arena.showcases.viewpoint(site)
		phase("grove_"+str(site))
		tour.camera.global_position=view.eye
		tour.camera.look_at(view.target,Ring.up_at(view.eye))
		arena.showcases.refresh=0
		await frames(8)
	for i in 10:
		phase("weather_"+str(i))
		review.weather.set_preset(i)
		await frames(9)
	phase("night")
	review.weather.set_preset(2)
	review.day_cycle.set_hour(0)
	await frames(16)
	phase("graphics")
	var graphics=arena.get_node("WildernessGraphics")
	for quality in [0,2,1]:
		graphics.set_quality(quality)
		await frames(5)
	if "--review-skies" in OS.get_cmdline_user_args():await optional_skies()
	phase("return")
	review.day_cycle.set_hour(12)
	tour.finish()
	await frames(25)
	phase("done")
	RenderingServer.frame_pre_draw.disconnect(begin_draw)
	RenderingServer.frame_post_draw.disconnect(end_draw)
	var file=FileAccess.open(output.path_join("draws.csv"),FileAccess.WRITE)
	if not file:check(false,"draw output");return
	file.store_line("stage,start_us,end_us,draw_us,interval_us,static_bytes,video_bytes,texture_bytes,buffer_bytes,draw_calls")
	for row in draws:file.store_csv_line(PackedStringArray(row))
	file.close()
	programs("finish")
	print("COVER_DONE frames=",draws.size()," views=",visited," shots=",weapons.shots)

# Godot 4.5 Compatibility GLSC v3. Skip the binary payload and keep the
# program's identity. Snapshot outside timed play, only in a private profile.
func programs(label: String):
	var directory="user://shader_cache"
	var file=FileAccess.open(output.path_join(label+"_programs.csv"),FileAccess.WRITE)
	if not file:check(false,"program output");return
	file.store_line("cache,mode,flags,bytes")
	if not DirAccess.dir_exists_absolute(directory):
		print("COVER_NO_CACHE ",label)
		return
	for kind in DirAccess.get_directories_at(directory):
		for version in DirAccess.get_directories_at(directory.path_join(kind)):
			var prefix=kind.path_join(version)
			for item in DirAccess.get_files_at(directory.path_join(prefix)):
				if not item.ends_with(".cache"):continue
				var key=prefix.path_join(item)
				var source=FileAccess.open(directory.path_join(key),FileAccess.READ)
				if not source or source.get_buffer(4).get_string_from_ascii()!="GLSC" or source.get_32()!=3:
					check(false,"unsupported shader cache "+key);continue
				var modes=source.get_32()
				if modes>256:check(false,"invalid mode count");continue
				for mode in modes:
					var count=source.get_32()
					if count>source.get_length()/12:check(false,"invalid variant count");break
					for i in count:
						var flags=source.get_64()
						var size=source.get_32()
						if not size:continue
						source.seek(source.get_position()+size+4)
						file.store_csv_line(PackedStringArray([key,str(mode),str(flags),str(size)]))
				check(source.get_position()==source.get_length(),"incomplete shader cache "+key)
	file.close()

func optional_skies():
	var review=arena.cloud_review
	review.light_shafts.enabled=true
	for i in arena.sky_comparison.preset_picker.item_count:
		phase("sky_"+str(i))
		arena.sky_comparison.apply_preset(i)
		await frames(12)
	review.light_shafts.enabled=false
	arena.sky_comparison.apply_preset(9)
