extends SceneTree
## Full scene regression. See docs/engineering/validation.md for isolated fixtures.
const Ring=preload("res://world/terrain_drive_ring.gd")
var arena
var output=""
var failures=0
func _initialize():
	var args={}
	for arg in OS.get_cmdline_user_args():
		var pair=arg.split("=",true,1)
		if pair.size()==2:
			if pair[0] in args:
				printerr("duplicate argument ",pair[0]);quit(1);return
			args[pair[0]]=pair[1].replace("\\","/").simplify_path()
	for key in ["--drive-edits-file","--tree-paint-file","--actors-file","--forge-file","--vehicle-tuning-dir","--devices-file","--aim-settings-file","--drive-trace-dir","--review-output"]:
		if key not in args or "/sky-test/" not in args[key] or not args[key].is_absolute_path():
			printerr("missing isolation ",key);quit(1);return
	output=args["--review-output"]
	for key in args:
		if key != "--review-output" and not args[key].begins_with(output+"/"):
			printerr("path outside test directory ",key);quit(1);return
	create_timer(500).timeout.connect(func():push_error("DRIVE_TIMEOUT");quit(1))
	run.call_deferred()

func capture(label):
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join(label+".png")) != OK:
		failures+=1

func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate()
	root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	await capture("briefing")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	print("SEAM_LOADED ",arena.destruction.cuts.size()," ",arena.showcase_edits.cuts.size()," ",arena.painted_trees.store.records.size()," actors ",arena.actors.store.records.size())
	# Exercise a saved start on the final tile before relocating the vehicle.
	# Use an in-memory record only. Do not write to the player start file.
	var player=arena.cloud_review.viewpoints.player_start
	var saved=player.start
	var height=arena.source.surface_height(Vector2(48540,220))
	player.start={"version":1,"arc_m":48540.0,"lateral_m":220.0,"height_m":height,"yaw":0.0}
	await player.apply_saved_start()
	player.start=saved
	var landed=Ring.coordinates(arena.on_foot.global_position)
	print("SEAM_SPAWN ",landed)
	if absf(landed.x-48540.0)>1.0 or absf(landed.z-220.0)>1.0:failures+=1
	arena.on_foot.deactivate()
	var kit=arena.vehicle_kit
	kit.select_vehicle(kit.original_car)
	kit.test_controls=true
	kit.test_throttle=0
	kit.test_brake=true
	kit.driving=true
	var car=kit.car
	for edge in [-41200.0,48600.0]:
		var dir=signf(edge)
		var lat=220.0
		var h=arena.source.surface_height(Vector2(edge,lat))
		kit.relocating=true
		car.set_stream_ready(false)
		await physics_frame
		var p=Ring.point(edge-dir*34,h+3,lat)
		arena.floating_origin.rebase(p)
		p=Ring.point(edge-dir*34,h+3,lat)
		car.global_position=p
		arena.camera.global_position=p+Ring.up_at(p)*2
		car.reset_physics_interpolation()
		arena.streamer.plan()
		var start=Time.get_ticks_msec()
		while (not arena.streamer.ready_at(p) or not arena.streamer.ready_at(Ring.point(edge,h,lat)) or not arena.streamer.ready_at(Ring.point(edge-dir*120,h,lat))) and Time.get_ticks_msec()-start<55000:
			await physics_frame
		print("SEAM_PREP ",edge," ",Ring.coordinates(car.global_position)," ready ",arena.streamer.ready_at(p)," ",arena.streamer.ready_at(Ring.point(edge,h,lat))," bodies ",arena.ring_landing.regions.size())
		for direction in [dir,-dir]:
			var x=edge-32*direction
			var cast=PhysicsRayQueryParameters3D.create(Ring.point(x,h+80,lat),Ring.point(x,h-80,lat),1)
			var ground=arena.get_world_3d().direct_space_state.intersect_ray(cast)
			if not ground:
				print("SEAM_FAIL missing ground ",x);failures+=1;continue
			kit.relocating=true;car.set_stream_ready(false)
			await physics_frame
			var origin=ground.position
			car.global_transform=Transform3D(Ring.tangent_basis(origin,direction*PI*.5),origin+Ring.up_at(origin)*.25)
			car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO
			car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO
			for corner in car.corners:corner.omega=0.0
			car.reset_physics_interpolation()
			kit.test_brake=true;kit.test_throttle=0;kit.relocating=false
			await create_timer(.8).timeout
			kit.test_brake=false;kit.test_throttle=1
			var freeze=0;var least=4;var ticks=0;var crossed=false
			var tag=str(int(edge))+"-"+str(int(direction))
			for tick in 780:
				await physics_frame
				var at=Ring.coordinates(car.global_position)
				if tick%120==0:print("SEAM_PROGRESS ",tag," ",at," velocity ",car.linear_velocity.length()," wheels ",car.grounded_count," freeze ",car.streaming_suspended)
				if car.streaming_suspended:freeze+=1
				if absf(at.x-edge)<5:
					ticks+=1;least=mini(least,car.grounded_count)
					if not crossed:
						crossed=true
						await capture(tag)
				if (at.x-edge)*direction>22:break
			kit.test_brake=true;kit.test_throttle=0
			var finish=Ring.coordinates(car.global_position)
			var ok=(finish.x-edge)*direction>=20 and freeze==0 and ticks>0 and least==4
			print("SEAM_DRIVE ",tag," passed ",ok," end ",finish," suspended ",freeze," min_wheels ",least," samples ",ticks)
			if not ok:failures+=1
			await create_timer(.2).timeout
	print("SEAM_RESULT failures ",failures)
	quit(0 if failures==0 else 1)
