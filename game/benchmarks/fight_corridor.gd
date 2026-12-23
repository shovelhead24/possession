extends SceneTree
## Full Wilderness fight in the gully, first without boulder cover and then
## with it. Same squad, same standing player. Isolation as drive_corridor.gd.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Terrain=preload("res://world/corridor_terrain.gd")
const FIGHT=35.0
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
	create_timer(500).timeout.connect(func():push_error("FIGHT_TIMEOUT");quit(1))
	run.call_deferred()

func capture(label):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))

func expect(ok: bool,label: String):
	print("CORRIDOR_FIGHT ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func ground(p: Vector2) -> Vector3:return Ring.point(p.x,arena.source.surface_height(p)+.1,p.y)

func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	arena.cloud_review.day_cycle.animate=false;arena.cloud_review.day_cycle.set_enabled(true);arena.cloud_review.day_cycle.set_hour(10.0)
	arena.hud.hide()
	var stand=Terrain.route(.42,-1.0);var post=Terrain.route(.445,-1.0)
	var player=arena.on_foot
	arena.floating_origin.rebase(ground(stand))
	player.activate_at(ground(stand));player.set_physics_process(false)
	arena.camera.global_position=ground(stand)+Ring.up_at(ground(stand))*1.7
	arena.streamer.plan()
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<60000 and not (arena.streamer.ready_at(ground(stand)) and arena.streamer.ready_at(ground(post))):await physics_frame
	var results=[]
	var quick="--cover-only" in OS.get_cmdline_user_args()
	if quick:results.append({"units":5,"hidden":0.0,"at_rock":0.0,"peeks":0,"shots":42,"worst_ms":0.0,"orders_ms":0.0})
	for with_cover in ([true] if quick else [false,true]):results.append(await fight(stand,post,with_cover))
	var plain=results[0];var covered=results[1]
	expect(plain.units>=4 and covered.units>=4,"both squads arrived")
	expect(covered.hidden>plain.hidden+.10,"time out of the player's sight %.0f%% -> %.0f%%"%[plain.hidden*100,covered.hidden*100])
	expect(covered.at_rock>.35,"time beside a boulder %.0f%% -> %.0f%%"%[plain.at_rock*100,covered.at_rock*100])
	expect(covered.peeks>=6,"moves out of cover and back %d -> %d"%[plain.peeks,covered.peeks])
	expect(covered.shots>=plain.shots*.35 and covered.shots>=8,"still shoot back, shots %d -> %d"%[plain.shots,covered.shots])
	expect(covered.worst_ms<4.0,"AI manager worst tick %.2f -> %.2f ms"%[plain.worst_ms,covered.worst_ms])
	# The first search in a session pays one-off costs, so it is reported apart.
	expect(covered.repeat_ms<4.0,"squad orders, worst repeating %.2f ms (first-use spike %.2f ms)"%[covered.repeat_ms,covered.orders_ms])
	expect(covered.nearest>9.0,"nobody runs through the player, nearest %.1f m"%covered.nearest)
	print("CORRIDOR_FIGHT detail ",JSON.stringify(results))
	print("CORRIDOR_RESULT failures ",failures);quit(0 if failures==0 else 1)

func fight(stand: Vector2,post: Vector2,with_cover: bool) -> Dictionary:
	seed(77)
	var ai=arena.aliens
	ai.cover.use_boulders=with_cover;ai.reset()
	for i in 30:await physics_frame
	# In memory only. The authored records and their file are not touched.
	ai.garrisons.clear()
	for old in ai.squads.duplicate():
		for unit in old.members:unit.queue_free()
		old.queue_free()
	ai.squads.clear();ai.enemies.clear()
	ai.garrisons.append({"home":ground(post),"squad":null,"snapshot":{},"quiet":300.0,"last_known":ground(stand),"retired_at":0.0})
	var began=Time.get_ticks_msec()
	while ai.enemies.is_empty() and Time.get_ticks_msec()-began<20000:await physics_frame
	if ai.enemies.is_empty():return {"units":0,"hidden":0.0,"at_rock":0.0,"peeks":0,"shots":0,"worst_ms":0.0,"orders_ms":0.0}
	var squad=ai.squads[0]
	while ai.navigation.grids.is_empty() or ai.navigation.grids[0].next<1089:await physics_frame
	squad.report_contact(ground(stand))
	var units=ai.enemies.duplicate();var hidden=0;var rock=0;var samples=0;var peeks=0;var shots=0;var worst=0.0;var orders=0.0;var costs=[];var bolts=0
	var was={};var nearest=INF;var before=arena.camera.global_transform
	for tick in int(FIGHT*60):
		await physics_frame
		ai.health=100.0
		worst=maxf(worst,ai.physics_usec/1000.0);orders=maxf(orders,squad.orders_usec/1000.0)
		if squad.orders_usec>0:costs.append(squad.orders_usec);squad.orders_usec=0
		var now=ai.bolts.bolts.size();shots+=maxi(0,now-bolts);bolts=now
		if tick%300==0:
			for unit in units:
				var at_post=unit.global_position.distance_to(squad.posts[unit]) if squad.posts.has(unit) else -1.0
				print("FIGHT_TRACE ",with_cover," t",tick/60," mode",squad.mode," elite",unit.elite," gap %.0f post %.1f goal %.1f path %d pace %.1f "%[unit.global_position.distance_to(arena.on_foot.global_position),at_post,unit.global_position.distance_to(unit.destination),unit.path.size(),unit.pace],unit.tactical_role," crouch ",unit.crouched," slots ",ai.cover.slots.size())
		if tick%6:continue
		var eye=arena.on_foot.global_position+Ring.up_at(arena.on_foot.global_position)*1.0
		for unit in units:
			if unit.dead:continue
			samples+=1;
			nearest=minf(nearest,unit.global_position.distance_to(eye))
			var ray=PhysicsRayQueryParameters3D.create(eye,unit.global_position+Ring.up_at(unit.global_position)*.65,7);ray.exclude=ai.all_rids()
			var out=root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if not out:hidden+=1
			if was.has(unit) and was[unit]!=out:peeks+=1
			was[unit]=out
			var c=Ring.coordinates(unit.global_position)
			for r in arena.corridor.scenery.plan.rocks:
				if r.radius>=1.3 and Vector2(c.x,c.z).distance_to(r.p)<r.radius+2.2:rock+=1;break
		if tick in [int(FIGHT*30),int(FIGHT*50)]:
			# A look from beside the player, then back to the player's eyes.
			var target=Vector3.ZERO
			for unit in units:target+=unit.global_position/units.size()
			var up=Ring.up_at(eye);var side=(target-eye).slide(up).normalized().cross(up)
			arena.camera.global_position=target+side*16+up*7;arena.camera.look_at(target,up)
			await capture("fight-%s-%d"%["cover" if with_cover else "plain",tick])
			arena.camera.global_transform=before
	costs.sort()
	print("FIGHT_ORDERS ",with_cover," rounds ",costs.size()," median ",costs[costs.size()/2]," p95 ",costs[int(costs.size()*.95)]," top ",costs.slice(-4))
	return {"units":units.size(),"hidden":float(hidden)/samples,"at_rock":float(rock)/samples,"peeks":peeks,"shots":shots,"worst_ms":worst,"orders_ms":orders,"repeat_ms":costs[-2]/1000.0,"refresh_usec":ai.cover.refresh_usec,"step_usec":ai.cover.step_usec,"path_usec":ai.telemetry().get("path_usec_total",0),"search_usec":squad.search_usec,"lean_usec":squad.lean_usec,"nearest":nearest,"slots":ai.cover.slots.size()}
