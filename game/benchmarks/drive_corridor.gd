extends SceneTree
## Full Wilderness drive of both corridor routes. Isolation rules and arguments
## are the same as drive_regional_join.gd. Gully out, ridge back, then views.
## `--views-only` skips both drives and only takes the pictures.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Terrain=preload("res://world/corridor_terrain.gd")
var arena
var output=""
var failures=0
func _initialize():
	var args={}
	for arg in OS.get_cmdline_user_args():
		var pair=arg.split("=",true,1)
		if pair.size()==2:args[pair[0]]=pair[1].replace("\\","/").simplify_path()
	for key in ["--drive-edits-file","--tree-paint-file","--actors-file","--forge-file","--vehicle-tuning-dir","--devices-file","--aim-settings-file","--drive-trace-dir","--review-output"]:
		if key not in args or "/sky-test/" not in args[key] or not args[key].is_absolute_path():
			printerr("missing isolation ",key);quit(1);return
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	output=args["--review-output"]
	create_timer(500).timeout.connect(func():push_error("DRIVE_TIMEOUT");quit(1))
	run.call_deferred()

func capture(label):
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join(label+".png"))!=OK:failures+=1

func look(label,from: Vector3,to: Vector3):
	# Coordinates are arc, height above ground, lateral.
	var view=arena.cloud_review.viewpoints
	view.begin()
	var a=Ring.point(from.x,start_height(Vector2(from.x,from.z))+from.y,from.z)
	view.camera.global_position=a
	view.camera.look_at(Ring.point(to.x,start_height(Vector2(to.x,to.z))+to.y,to.z),Ring.up_at(a))
	for i in 30:await process_frame
	await capture(label)
	view.finish()

func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate()
	root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	print("CORRIDOR_LOADED seconds ",Time.get_ticks_msec()/1000.0," attached ",arena.corridor.terrain!=null," edits ",arena.destruction.cuts.size()," ",arena.showcase_edits.cuts.size())
	if arena.corridor.terrain==null:quit(1);return
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	arena.on_foot.deactivate()
	var kit=arena.vehicle_kit
	kit.select_vehicle(kit.original_car)
	kit.test_controls=true;kit.test_throttle=0;kit.test_brake=true;kit.driving=true
	arena.hud.hide()
	arena.cloud_review.day_cycle.animate=false;arena.cloud_review.day_cycle.set_enabled(true);arena.cloud_review.day_cycle.set_hour(10.0)
	var driving="--views-only" not in OS.get_cmdline_user_args()
	if driving:await drive("gully",-1.0,false)
	else:
		await place(Vector2(12900,8800),0.0);await settle()
	await look("gully-floor",Vector3(12711,3,8625),Vector3(12990,14,9110))
	if driving:await drive("ridge",1.0,true)
	await look("ridge-crest",Vector3(12760,7,7990),Vector3(13350,0,8950))
	await look("aerial",Vector3(12560,330,7000),Vector3(13050,0,8900))
	await look("autumn-exit",Vector3(12300,9,7690),Vector3(12900,30,8300))
	await look("cover",Vector3(12618,1.7,8440),Vector3(12720,1,8640))
	await look("groves",Vector3(12500,60,10000),Vector3(13000,0,11000))
	await scenery()
	# Stand on the outer slope with its own tiles loaded.
	await place(Vector2(13000,7150),PI)
	await settle()
	await look("outer-slope-up",Vector3(13000,6,7000),Vector3(13000,10,7700))
	await look("outer-slope-down",Vector3(13000,6,7300),Vector3(13000,10,6300))
	print("CORRIDOR_RESULT failures ",failures)
	quit(0 if failures==0 else 1)

func expect(ok: bool,label: String):
	print("CORRIDOR_SCENE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func scenery():
	# Real physics and the real edit path, in memory only.
	var show=arena.corridor.scenery;var space=arena.get_world_3d().direct_space_state
	var stopped=0;var tested=0
	for rock in show.plan.rocks:
		if rock.radius<1.7:continue
		var h=arena.source.surface_height(rock.p)+.8;tested+=1
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(Ring.point(rock.p.x-rock.radius-2,h,rock.p.y),Ring.point(rock.p.x+rock.radius+2,h,rock.p.y),2)).is_empty():stopped+=1
	expect(stopped==tested,"rocks stop a chest-high shot %d of %d"%[stopped,tested])
	var cluster=show.clusters[0]
	var point: Vector2
	var car=Ring.coordinates(arena.vehicle_kit.car.global_position);var best=INF
	for c in show.clusters:
		for p in c.points:
			if p.distance_to(Vector2(car.x,car.z))<best and p.distance_to(Vector2(car.x,car.z))>30:best=p.distance_to(Vector2(car.x,car.z));point=p;cluster=c
	var index=cluster.points.find(point);var trunk=cluster.body.get_child(index)
	var before=arena.destruction.cuts.size()
	expect(not trunk.disabled,"tree stands before the blast")
	arena.request_crater(Ring.point(point.x,arena.source.surface_height(point),point.y),3.0)
	var began=Time.get_ticks_msec()
	while not trunk.disabled and Time.get_ticks_msec()-began<30000:await process_frame
	expect(arena.destruction.cuts.size()>before and trunk.disabled,"crater clears the tree on it")
	while arena.destruction.busy():await process_frame
	arena.destruction.undo();began=Time.get_ticks_msec()
	while trunk.disabled and Time.get_ticks_msec()-began<30000:await process_frame
	expect(arena.destruction.cuts.size()==before and not trunk.disabled,"undo brings the tree back")
	# Tree weights rebuild the forest. Corridor trees must survive it.
	var total=0
	expect(arena.showcases.forest_mix.apply_distribution(),"forest rebuilds")
	for c in show.clusters:
		for node in c.nodes:total+=node.multimesh.instance_count
	expect(total==show.plan.trees.size(),"all %d corridor trees still drawn"%total)

func settle():
	var waited=Time.get_ticks_msec()
	await create_timer(.5).timeout
	while arena.streamer.pending.size()>0 and Time.get_ticks_msec()-waited<60000:await process_frame

func start_height(at: Vector2) -> float:
	for site in arena.showcase_edits.sites:
		var h=site.source.surface_height(at)
		if is_finite(h):return h
	return arena.source.surface_height(at)

func place(start: Vector2,yaw: float) -> bool:
	var kit=arena.vehicle_kit;var car=kit.car
	kit.relocating=true;car.set_stream_ready(false)
	await physics_frame
	var p=Ring.point(start.x,start_height(start)+3,start.y)
	arena.floating_origin.rebase(p)
	p=Ring.point(start.x,start_height(start)+3,start.y)
	car.global_position=p;arena.camera.global_position=p+Ring.up_at(p)*2
	car.reset_physics_interpolation();arena.streamer.plan()
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<90000:
		await physics_frame
		var missing=0
		for offset in [Vector2(-80,0),Vector2(80,0),Vector2(0,-80),Vector2(0,80)]:missing+=int(not arena.streamer.ready_at(Ring.point(start.x+offset.x,0,start.y+offset.y)))
		if missing==0 and arena.streamer.ready_at(p):break
	print("CORRIDOR_PREP seconds ",(Time.get_ticks_msec()-began)/1000.0," tiles ",arena.tile_entries.size())
	var cast=PhysicsRayQueryParameters3D.create(Ring.point(start.x,2000,start.y),Ring.point(start.x,-200,start.y),1)
	var ground=arena.get_world_3d().direct_space_state.intersect_ray(cast)
	if not ground:print("CORRIDOR_FAIL no start ground");failures+=1;return false
	car.global_transform=Transform3D(Ring.tangent_basis(ground.position,yaw),ground.position+Ring.up_at(ground.position)*.3)
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO
	car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO
	for corner in car.corners:corner.omega=0.0
	car.reset_physics_interpolation();kit.relocating=false
	await create_timer(1.0).timeout
	return true

func drive(route: String,side: float,backwards: bool):
	var kit=arena.vehicle_kit;var car=kit.car
	# Start on one landscape and finish on the other.
	var path=[Vector2(12330,7710)]
	for i in range(0,41):path.append(Terrain.route(i/40.0,side))
	path.append(Vector2(13670,9725))
	if backwards:path.reverse()
	var heading=path[2]-path[0]
	if not await place(path[0],atan2(heading.x,heading.y)):return
	kit.test_brake=false
	var next=1;var frozen=0;var air=0;var longest_air=0;var ticks=0;var peak=0.0;var steepest=0.0;var off=0.0;var tight=INF;
	var frames=Engine.get_frames_drawn();var drive_began=Time.get_ticks_msec()
	while next<path.size() and ticks<60*150:
		await physics_frame
		ticks+=1
		var at=Ring.coordinates(car.global_position);var here=Vector2(at.x,at.z)
		var speed=car.linear_velocity.length();peak=maxf(peak,speed)
		while next<path.size() and (here.distance_to(path[next])<14.0+speed or (next>1 and (here-path[next]).dot(path[next]-path[next-1])>0)):next+=1
		if next>=path.size():break
		var target=car.to_local(Ring.point(path[next].x,at.y,path[next].y))
		kit.test_steer=clampf(-atan2(target.x,-target.z)*1.6,-1.0,1.0)
		kit.test_throttle=1.0 if speed<22.0 else 0.0
		kit.test_brake=speed>27.0
		if car.streaming_suspended:frozen+=1
		air=air+1 if car.grounded_count==0 else 0;longest_air=maxi(longest_air,air)
		steepest=maxf(steepest,rad_to_deg(car.global_basis.y.angle_to(Ring.up_at(car.global_position))))
		var ground_height=arena.source.surface_height(here) if here.x>12400 and here.x<13600 else at.y
		tight=minf(tight,at.y-ground_height)
		off=maxf(off,here.distance_to(Geometry2D.get_closest_point_to_segment(here,path[next-1],path[next])))
		if ticks%300==0:print("CORRIDOR_PROGRESS point ",next," at ",at," speed ",speed," wheels ",car.grounded_count," frozen ",frozen)
	var fps=(Engine.get_frames_drawn()-frames)*1000.0/maxf(1,Time.get_ticks_msec()-drive_began)
	kit.test_brake=true;kit.test_throttle=0
	var finish=Ring.coordinates(car.global_position)
	var ok=next>=path.size() and frozen==0 and tight>-.6 and steepest<50.0
	print("CORRIDOR_DRIVE ",route," passed ",ok," end ",finish," seconds ",ticks/60.0," peak m/s ",peak," frozen ticks ",frozen," longest air ticks ",longest_air," max tilt ",steepest," max off line m ",off," lowest above ground ",tight," fps ",fps," tiles ",arena.tile_entries.size()," max phase ms ",arena.streamer.max_phase_ms)
	if not ok:failures+=1
	await settle()
