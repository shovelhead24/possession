extends "res://world/vehicle_trace.gd"
## Uses the workshop recorder's bounded pre-roll and physics-rate wheel probes.
var file: FileAccess
var path := ""
var marker_id := 0
var status := "F8: begin jitter capture (includes preceding 5s)"
var writer: Thread
var mutex := Mutex.new()
var signal_work := Semaphore.new()
var events: Array=[]
var dropped := 0
func origin_shifted(delta: Vector3):
	previous.clear();cached_context.clear();context_elapsed=INF
	write_event("origin_shift",{"delta":vector(delta),"origin_offset":[preload("res://world/terrain_drive_ring.gd").origin_x,preload("res://world/terrain_drive_ring.gd").origin_y,preload("res://world/terrain_drive_ring.gd").origin_z]})

func save_events(output: FileAccess) -> void:
	var flushed := Time.get_ticks_usec()
	while true:
		signal_work.wait()
		mutex.lock()
		var batch := events
		events=[]
		mutex.unlock()
		for row in batch:
			if row.get("event")=="writer_close":
				output.flush();return
			output.store_line(JSON.stringify(row))
		if Time.get_ticks_usec()-flushed>1000000:
			output.flush();flushed=Time.get_ticks_usec()

func _process(delta: float) -> void:
	super._process(delta)
	if writer and not writer.is_alive():
		writer.wait_to_finish();writer=null
		status="Capture saved · F8: start another" if dropped==0 else "Capture saved with dropped log batches: %d" % dropped
		print("DRIVE_TRACE_SAVED ",path," dropped_batches=",dropped)

func traced_vehicles() -> Array:
	return arena.vehicle_kit.vehicles if arena.ready_to_play else []

func terrain_context() -> Dictionary:
	var stream: Node=arena.streamer
	return {"jobs":stream.pending.size(),"worker_active":stream.worker!=null,"resident_chunks":arena.tile_entries.size(),"generated":stream.builds,"cache_hits":stream.hits,"phase":stream.last_phase,"phase_ms":stream.last_phase_ms,"phase_at_usec":stream.last_phase_at,"relocating":arena.vehicle_kit.relocating,"stage_key":str(stream.stage.get("key","")),"collision_done":stream.stage.get("next_collision",0),"collision_total":stream.stage.get("face_groups",[]).size(),"publish_pending":not stream.publish.is_empty(),"edit_pending":arena.destruction.pending.size(),"edit_worker":arena.destruction.worker!=null,"edit_revision":arena.destruction.revision,"edit_applied_revision":arena.destruction.applied_revision,"edit_notice":arena.destruction.notice}

func frame_context() -> Dictionary:
	var car: Node3D=arena.vehicle_kit.car
	var context := {"physics_frame":Engine.get_physics_frames(),"interpolation_fraction":Engine.get_physics_interpolation_fraction(),"car_position":vector(car.global_position),"car_render_position":vector(car.get_global_transform_interpolated().origin),"camera_position":vector(arena.camera.global_position),"camera_rotation":vector(arena.camera.global_rotation),"camera_mode":arena.vehicle_kit.menu.settings.camera_mode,"terrain":terrain_context()}

	context["camera_assist"]={"idle_seconds":arena.vehicle_kit.camera_input_idle,"manual_look":str(arena.vehicle_kit.driver_look),"close_view":arena.vehicle_kit.camera_close_view,"lead":vector(arena.vehicle_kit.look_spring_offset)}
	context["max_fps"]=Engine.max_fps
	if arena.has_method("ring_position_data"):context["ring_position"]=arena.ring_position_data()
	var showcase: Node=arena.get("showcase_edits")
	if showcase:
		context["showcase_terrain"]={"edits":showcase.completed,"revision":showcase.revision,"applied_revision":showcase.applied_revision,"pending":showcase.pending.size(),"worker_active":showcase.worker!=null,"preview_chunks":showcase.preview_keys.size(),"active_strokes":showcase.active_brushes.size(),"last_build":showcase.last_profiles,"notice":showcase.notice}
	var viewport_size=arena.get_viewport().get_visible_rect().size
	var window_size=DisplayServer.window_get_size()
	context["runtime"]={"viewport_size":[viewport_size.x,viewport_size.y],"window_size":[window_size.x,window_size.y],"window_focused":DisplayServer.window_is_focused(),"vsync_mode":DisplayServer.window_get_vsync_mode()}
	var viewport=arena.get_viewport()
	context["anti_aliasing"]={"msaa_3d":viewport.msaa_3d,"screen_space_aa":viewport.screen_space_aa,"render_scale":viewport.scaling_3d_scale,"scaling_mode":viewport.scaling_3d_mode}
	if arena.get("cloud_review"):
		var review: Node=arena.cloud_review
		context["environment_review"]={"settings_open":review.dialog.visible,"weather":str(review.weather_profile.get("name","")),"weather_cycling":review.weather.cycling,"fog_density":float(review.weather_profile.get("fog_density",0.0)),"hour":review.day_cycle.hour,"day_animating":review.day_cycle.animate}
	context["physics_world"]={"active_objects":Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),"collision_pairs":Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),"islands":Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)}
	if arena.get("daylight"):
		var light: Node=arena.daylight
		context["lighting"]={"shadows":light.sun.shadow_enabled,"quality":light.shadow_quality,"range":light.sun.directional_shadow_max_distance,"baseline":light.baseline,"sun":light.sun.light_energy,"split_1":light.sun.directional_shadow_split_1,"blend_splits":light.sun.directional_shadow_blend_splits,"filter":light.shadow_filter,"normal_bias":light.sun.shadow_normal_bias,"sun_rotation":vector(light.sun.rotation_degrees),"ambient":light.environment.ambient_light_energy}
		context["trees"]={"enabled":arena.trees.enabled,"painted_enabled":arena.painted_trees.enabled,"painted_count":arena.painted_trees.store.records.size(),"painted_active":arena.painted_trees.count_limit,"painted_cells":arena.painted_trees.active_cells.size(),"painted_queued":arena.painted_trees.activation_queue.size()-arena.painted_trees.activation_head,"tree_cell_checks":arena.painted_trees.last_stream_checks,"demo_lods":arena.trees.counts.duplicate(),"painted_lods":arena.painted_trees.counts.duplicate(),"proxy_count":light.proxies.tree_count,"proxies_visible":light.proxies.visible}
	if arena.get("edited_render_lods"):
		context["edited_lods"]={"enabled":arena.edited_render_lods.enabled,"published":arena.edited_render_lods.published,"worker_active":arena.edited_render_lods.worker!=null,"generated_tiles":arena.edited_render_lods.generated_tiles,"requested_tiles":arena.edited_render_lods.requested.size(),"hidden_edit_tiles":arena.edited_render_lods.hidden_keys.size()}
	if arena.get("on_foot"):
		context["movement_mode"]=("editor" if arena.editor.opened else ("on_foot" if arena.on_foot.active else ("driving" if arena.vehicle_kit.driving else "observer")))
	if arena.get("collision_debug"):
		context["collision_debug"]={"wireframe":arena.collision_debug.enabled,"hud_hidden":arena.collision_debug.hud_hidden,"drawn_shapes":arena.collision_debug.overlays.size(),"queued_shapes":arena.collision_debug.queued.size()}
	if arena.get("weapons"):
		var w: Node=arena.weapons
		context["weapons"]={"selected":w.selected,"shots":w.shots,"held":w.trigger_held,"view_redraws":w.view_redraws,"trace_usec":w.trace_usec,"trace_count":w.trace_count,"bolts":w.plasma.bolts.size() if w.plasma else 0}
		context["weapons"]["aim"]={"strength":w.aim_assist.strength,"cone":w.aim_assist.cone(w.selected),"range":w.aim_assist.RANGES[w.selected],"friction":w.aim_assist.friction,"adhesion":w.aim_assist.adhesion,"red":w.aim_state.get("on_enemy",false),"last_shot":w.last_shot_aim.duplicate()}
	if arena.get("painted_trees") and arena.painted_trees.foliage_budget:
		var b=arena.painted_trees.foliage_budget
		context["foliage_budget"]={"enabled":b.enabled,"density_adjusted":b.dense_adjusted,"cap_adjusted":b.budget_adjusted,"selection_usec":b.update_usec}
		if b.authored_field:
			var field=b.authored_field
			context["foliage_budget"].merge({"authored_trees":field.entries.size(),"density_revision":field.revision,"last_density_cells":field.last_cells,"loaded_cache":field.loaded_cache})
	if arena.get("aliens"):
		var a=arena.aliens
		context["aliens"]={"squads":a.squads.size(),"actors":a.enemies.size(),"bolts":a.bolts.bolts.size(),"manager_usec":a.physics_usec,"health":a.health}
		context["aliens"].merge(a.telemetry())
		if is_instance_valid(a.trex): context["trex"]=a.trex.telemetry()
	if arena.get("actors"): context["actors"]=arena.actors.telemetry()
	if arena.get("ai_debug"): context["ai"]=arena.ai_debug.telemetry()
	if arena.get("devices"): context["devices"]=arena.devices.telemetry()
	if arena.get("controller"): context["controller"]={"id":arena.controller.device,"name":arena.controller.device_name,"active":arena.controller.using_controller,"connection_changes":arena.controller.connections_changed}
	return context

func write_event(event: String, data: Dictionary) -> void:
	if not file: return
	var row := {"event":event,"time_usec":Time.get_ticks_usec()}
	row.merge(data)
	mutex.lock()
	if events.size()<600 or event=="writer_close": events.append(row)
	else: dropped+=1
	mutex.unlock()
	signal_work.post()

func toggle() -> void:
	if active_id:
		mark(active_id,false)
		write_event("capture_end",{"marker_id":marker_id})
		write_event("writer_close",{})
		file=null
		status="Finishing capture…"
	else:
		if writer: return
		var directory := OS.get_user_data_dir().path_join("terrain-drive-traces")
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--drive-trace-dir="): directory=arg.trim_prefix("--drive-trace-dir=")
		DirAccess.make_dir_recursive_absolute(directory)
		path=directory.path_join("jitter-"+Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_usec())+".jsonl")
		file=FileAccess.open(path,FileAccess.WRITE)
		if not file:
			status="Capture failed: cannot open trace file";push_error(status+" "+path);return
		dropped=0;signal_work=Semaphore.new();writer=Thread.new()
		if writer.start(save_events.bind(file))!=OK:
			writer=null;file=null;status="Capture failed: writer unavailable";return
		marker_id+=1
		write_event("capture_begin",{"marker_id":marker_id,"schema":1,"physics_ticks_per_second":Engine.physics_ticks_per_second,"max_fps":Engine.max_fps,"physics_interpolation":get_tree().physics_interpolation,"tuning":arena.vehicle_kit.saved_values,"engine_timing_monitor_semantics":"previous reporting interval maximum, not average per-frame cost"})
		if arena.get("ai_debug"): write_event("ai_preroll",{"samples":arena.ai_debug.preroll.duplicate(true),"recent_transitions":arena.ai_debug.transitions.duplicate(true)})
		mark(marker_id,true)
		status="RECORDING AI + MOTION · F8: stop and save"
		print("DRIVE_TRACE_STARTED ",path)

func _exit_tree() -> void:
	if active_id: toggle()
	if writer: writer.wait_to_finish();writer=null
