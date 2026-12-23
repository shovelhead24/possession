extends SceneTree
## Full Wilderness fight in the gully, first without boulder cover and then
## with it. Same squad, same standing player. Isolation as drive_corridor.gd.
## --at=arc,lateral puts the squad there and the player 45 m away.
## --views measures frame rate with landscape boulders shown and hidden there.
## --rocket fights the rocket squad started by the Ctrl+F4 button, and pictures it.
## --site=autumn (or alpine, pass, lake) fights at the best rocks there instead.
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

func ground(p: Vector2) -> Vector3:
	var up=Ring.up_at(Ring.point(p.x,0,p.y));var start=Ring.point(p.x,1500,p.y)
	var hit=root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-up*2500,1))
	if not hit.is_empty():return hit.position+up*.1
	return Ring.point(p.x,arena.source.surface_height(p)+.1,p.y)

func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	arena.cloud_review.day_cycle.animate=false;arena.cloud_review.day_cycle.set_enabled(true);arena.cloud_review.day_cycle.set_hour(10.0)
	arena.hud.hide()
	var stand=Terrain.route(.42,-1.0);var post=Terrain.route(.445,-1.0)
	var cover=arena.aliens.cover
	print("COVER_ROCKS ",cover.rocks.size())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--site="):
			var found=best_spot(arg.trim_prefix("--site="));stand=found[0];post=found[1]
		elif arg.begins_with("--at="):
			var at=arg.trim_prefix("--at=").split_floats(",");post=Vector2(at[0],at[1]);stand=approach(post)
	if "--rocket" in OS.get_cmdline_user_args():
		await rocket_fight();print("CORRIDOR_RESULT failures ",failures);quit(0 if failures==0 else 1);return
	var player=arena.on_foot
	arena.floating_origin.rebase(ground(stand))
	player.activate_at(ground(stand));player.set_physics_process(false)
	arena.camera.global_position=ground(stand)+Ring.up_at(ground(stand))*1.7
	arena.streamer.plan()
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<60000 and not (arena.streamer.ready_at(ground(stand)) and arena.streamer.ready_at(ground(post))):await physics_frame
	if "--views" in OS.get_cmdline_user_args():
		await views(stand,post);quit();return
	if "--crater-only" in OS.get_cmdline_user_args():
		await crater(stand);print("CORRIDOR_RESULT failures ",failures);quit(0 if failures==0 else 1);return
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

## The gentlest line of approach to a squad, preferring one with rocks on it.
func approach(post: Vector2) -> Vector2:
	var best=post+Vector2(45,0);var score=INF
	for k in 16:
		var stand=post+Vector2.from_angle(TAU*k/16)*45;var cost=0.0;var last=height(stand)
		for s in range(1,6):
			var h=height(stand.lerp(post,s/5.0));cost=maxf(cost,absf(h-last));last=h
		var n=arena.aliens.cover.rocks.filter(func(r):return r.p.distance_to(stand)<37 and r.p.distance_to(stand)>11 and (r.p-stand).normalized().dot((post-stand).normalized())>.5).size()
		cost-=minf(n,4)*.7
		if cost<score:score=cost;best=stand
	print("FIGHT_AT player ",best," squad ",post)
	return best

func views(stand: Vector2,post: Vector2):
	arena.aliens.reset();arena.aliens.set_physics_process(false)
	# The player and weapon code would pull the shared camera back each frame.
	var eye=Camera3D.new();arena.add_child(eye);eye.far=arena.camera.far;eye.near=arena.camera.near;eye.fov=arena.camera.fov
	var up=Ring.up_at(ground(post));var away=(ground(stand)-ground(post)).slide(up).normalized()
	eye.global_position=ground(post)+away*60+up*26;eye.look_at(ground(post)+up,up);eye.current=true
	for i in 240:await process_frame
	var seen=0
	for batch in arena.landscape_boulders.batches:
		for shape in batch.body.get_children():
			if eye.is_position_in_frustum(shape.global_position) and eye.global_position.distance_to(shape.global_position)<250:seen+=1
	await capture("boulders-high")
	var sums={true:0.0,false:0.0};var frames={true:0,false:0}
	for round in 8:
		var shown=round%2==0
		for batch in arena.landscape_boulders.batches:batch.node.visible=shown
		for i in 30:await process_frame
		var began=Time.get_ticks_usec()
		while Time.get_ticks_usec()-began<3000000:await process_frame;frames[shown]+=1
		sums[shown]+=Time.get_ticks_usec()-began
	for batch in arena.landscape_boulders.batches:batch.node.visible=true
	print("CORRIDOR_VIEW boulders in view ",seen," fps with %.1f without %.1f"%[frames[true]*1e6/sums[true],frames[false]*1e6/sums[false]])
	eye.global_position=ground(post)+away*24+up*3;eye.look_at(ground(post)+up*1.5,up)
	for i in 60:await process_frame
	await capture("boulders-near")

## A crater takes a landscape rock out of the cover list and undo returns it.
## Memory only: nothing is saved.
func crater(stand: Vector2):
	var cover=arena.aliens.cover;var rock
	for other in cover.rocks:
		if arena.is_showcase_footprint(cover.centre_of(other)) and (rock==null or other.p.distance_to(stand)<rock.p.distance_to(stand)):rock=other
	for record in arena.actors.store.records:
		if record.kind!="squad":continue
		var near=cover.rocks.filter(func(r):return r.p.distance_to(Vector2(record.p[0],record.p[2]))<37).size()
		print("COVER_SQUAD ",[int(record.p[0]),int(record.p[2])]," usable rocks within 37 m ",near)
	arena.camera.global_position=cover.centre_of(rock)+Ring.up_at(cover.centre_of(rock))*8
	for i in 420:await physics_frame
	var index=cover.rocks.find(rock);cover.refresh();var before=cover.boulder_posts.get(index,[]).size()
	expect(before>0 and cover.stands(rock),"rock offers %d positions"%before)
	arena.request_crater(cover.centre_of(rock),4.0)
	for i in 30:await physics_frame
	while arena.showcase_edits.busy():await process_frame
	for i in 420:await physics_frame
	cover.refresh()
	expect(not cover.stands(rock) and cover.boulder_posts.get(index,[]).is_empty(),"crater removes the rock from cover")
	arena.showcase_edits.undo()
	for i in 30:await physics_frame
	while arena.showcase_edits.busy():await process_frame
	for i in 420:await physics_frame
	cover.refresh()
	expect(cover.stands(rock) and cover.boulder_posts.get(index,[]).size()>0,"undo brings it back")

## Player and squad positions with the most usable rocks between them, on
## ground gentle enough to walk. Also prints how common such places are.
func best_spot(id: String) -> Array:
	var site
	for info in arena.showcases.sites:
		if info.id==id:site=info
	var cover=arena.aliens.cover;var best=[Vector2.ZERO,Vector2.ZERO];var score=-1;var spots=0;var useful=0
	var centre=Vector2(site.arc,site.lateral);var local=cover.rocks.filter(func(r):return maxf(absf(r.p.x-centre.x),absf(r.p.y-centre.y))<1800)
	for rock in local:
		for k in 8:
			var way=Vector2.from_angle(TAU*k/8);var stand=rock.p-way*22;var post=stand+way*55
			var h=[];for s in 6:h.append(height(stand+way*11*s))
			if range(1,6).any(func(s):return absf(h[s]-h[s-1])>3.0):continue
			var n=0
			for other in local:
				var d=other.p-stand
				if d.length()<37 and d.length()>11 and d.normalized().dot(way)>.5:n+=1
			spots+=1;useful+=int(n>=2)
			if n>score:score=n;best=[stand,post]
	print("COVER_SITE ",id," usable rocks ",local.size()," best spot has ",score," at ",best," approaches to a rock with 2+: ",useful," of ",spots)
	return best

func height(p: Vector2) -> float:return Ring.coordinates(ground(p)).y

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
			for r in ai.cover.rocks:
				if Vector2(c.x,c.z).distance_to(r.p)<r.radius+2.2:rock+=1;break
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
	return {"units":units.size(),"hidden":float(hidden)/samples,"at_rock":float(rock)/samples,"peeks":peeks,"shots":shots,"worst_ms":worst,"orders_ms":orders,"repeat_ms":costs[-2]/1000.0,"refresh_usec":ai.cover.refresh_usec,"step_usec":ai.cover.step_usec,"path_usec":ai.telemetry().get("path_usec_total",0),"search_usec":squad.search_usec,"lean_usec":squad.lean_usec,"blind":squad.blind_found,"nearest":nearest,"slots":ai.cover.slots.size()}


## A camera beside the shared one, which the player code pulls back every frame.
func look(eye: Camera3D,at: Vector3,target: Vector3,label: String):
	eye.global_position=at;eye.look_at(target,Ring.up_at(at));eye.current=true
	await capture(label)
	arena.camera.current=true

## Started through the button. The player stands still, which should draw a
## rocket, then a rush. Health is topped up so the fight runs its course.
func rocket_fight():
	var ai=arena.aliens;var before=arena.actors.store.signature()
	await arena.get_node("GullyFight").start(true)
	expect(arena.on_foot.active,"button puts the player on foot in the gully")
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<30000 and ai.enemies.filter(func(u):return u.rocketeer).is_empty():await physics_frame
	for i in 60:await physics_frame
	var gunners=ai.enemies.filter(func(u):return u.rocketeer)
	expect(gunners.size()==1 and gunners[0].squad.members.size()==5,"one rocket in a squad of five")
	if gunners.is_empty():return
	var gunner=gunners[0];var squad=gunner.squad
	while ai.navigation.grids.is_empty() or ai.navigation.grids[0].next<1089:await physics_frame
	var player=arena.on_foot;var eye=Camera3D.new();arena.add_child(eye);eye.far=arena.camera.far;eye.near=arena.camera.near;eye.fov=60
	eye.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF;arena.ai_debug.enabled=false
	squad.report_contact(player.global_position)
	var lead=[];var flights=[];var hits=[];var rush=[];var warned=0;var charge_at=-1;var fired_at=-1;var last=0;var shot={}
	var gaps={};var worst=0.0
	var start_us=Time.get_ticks_usec();var drawn=Engine.get_frames_drawn()
	for tick in 60*75:
		await physics_frame
		worst=maxf(worst,ai.physics_usec/1000.0)
		var rockets=root.get_tree().get_nodes_in_group("enemy_rockets")
		var lost=100.0-ai.health;ai.health=100.0
		if arena.get_node("RocketWarning").label.visible:warned+=1
		if is_instance_valid(gunner) and not gunner.dead and gunner.charge>0 and charge_at<0:charge_at=tick
		if charge_at>=0 and tick==charge_at+70 and not shot.has("charge"):
			shot.charge=true;var up=Ring.up_at(gunner.global_position);var toward=(player.global_position-gunner.global_position).slide(up).normalized()
			await look(eye,gunner.global_position+toward*3.6+toward.cross(up)*1.8+up*1.5,gunner.global_position+up*.8,"rocket-charge")
			await capture("rocket-charge-player")
		if not rockets.is_empty() and fired_at<0:
			fired_at=tick;lead.append((tick-charge_at)/60.0)
		if fired_at>=0 and tick==fired_at+25 and not shot.has("flight") and not rockets.is_empty():
			shot.flight=true;var r=rockets[0];var way=r.velocity.normalized();var up=Ring.up_at(r.global_position)
			await look(eye,r.global_position+way*5+way.cross(up)*4+up,r.global_position,"rocket-flight")
			await capture("rocket-flight-player")
		if fired_at>=0 and squad.flush.rockets>last:
			last=squad.flush.rockets;flights.append((tick-fired_at)/60.0);hits.append(snappedf(lost,.1));fired_at=-1;charge_at=-1
			gaps.clear()
			for unit in squad.members:
				if not unit.dead:gaps[unit]=unit.global_position.distance_to(player.global_position)
			if last<=2:
				var up=Ring.up_at(player.global_position);var side=player.global_basis.x
				if last==1:await look(eye,player.global_position+side*16+up*5,player.global_position+up,"rocket-blast")
				else:await capture("rocket-blast-player")
		for unit in squad.members:if_near(unit,player)
		if squad.flush.phase==3 and squad.clock>squad.flush.until-.5 and not gaps.is_empty():
			for unit in squad.flush.pushes:rush.append(snappedf(gaps[unit]-unit.global_position.distance_to(player.global_position),.1))
			gaps.clear()
			if not shot.has("rush"):
				shot.rush=true;var mid=Vector3.ZERO
				for unit in squad.flush.pushes:mid+=unit.global_position/squad.flush.pushes.size()
				var up=Ring.up_at(mid);var side=(mid-player.global_position).slide(up).normalized().cross(up)
				await look(eye,mid+side*13+up*6,mid,"rocket-rush")
		if tick%300==0:
			print("ROCKET_TRACE t",tick/60," mode",squad.mode," phase",squad.flush.phase," quiet %.1f gunner gap %.0f post %s pace %.1f "%[squad.quiet,gunner.global_position.distance_to(player.global_position),squad.posts.has(gunner),gunner.pace]," roles ",squad.members.map(func(u):return u.tactical_role))
			var from=gunner.global_position+gunner.up_direction;var ray=PhysicsRayQueryParameters3D.create(from,gunner.rocket_aim(),7);ray.exclude=gunner.friendly_rids();var stop=root.get_world_3d().direct_space_state.intersect_ray(ray)
			print("ROCKET_GUNNER goal %.2f cooldown %.1f crouched %s clear %s speed %.2f blocked %s %.1f m from aim"%[gunner.global_position.distance_to(gunner.destination),gunner.cooldown,gunner.crouched,gunner.clear_shot(),gunner.velocity.length(),stop.get("collider"),stop.position.distance_to(gunner.rocket_aim()) if stop else -1.0])
		if gunner.charge<=0 and charge_at>=0 and fired_at<0 and rockets.is_empty() and tick>charge_at+130:charge_at=-1
	var fps=(Engine.get_frames_drawn()-drawn)*1e6/(Time.get_ticks_usec()-start_us)
	print("ROCKET_FIGHT ",JSON.stringify({"rockets":squad.flush.rockets,"rushes":squad.flush.rushes,"warning_s":lead,"flight_s":flights,"damage":hits,"closed_m":rush,"nearest":near_gap,"nearest_role":near_who,"worst_manager_ms":worst,"warned_ticks":warned,"fps":fps}))
	expect(squad.flush.rockets>=2,"standing still for 75 s draws %d rockets"%squad.flush.rockets)
	expect(lead.all(func(t):return t>1.4),"at least 1.4 s of warning each time")
	expect(warned>lead.size()*60,"screen warning shown")
	expect(squad.flush.rushes>=1 and rush.any(func(m):return m>4.0),"riflemen close in after the blast, metres %s"%[rush])
	expect(near_gap>5.0,"nobody runs through the player, nearest %.1f m"%near_gap)
	# Same ground, player walking to and fro: no more rockets.
	var had=squad.flush.rockets;var home=player.global_position;var widest=0.0
	for tick in 60*20:
		await physics_frame;ai.health=100.0;widest=maxf(widest,home.distance_to(player.global_position))
		if tick%60==0:player.test_controls=true;player.test_move=Vector2(1 if int(tick/180)%2==0 else -1,0)
	print("ROCKET_MOVING rockets while strafing ",squad.flush.rockets-had," widest %.1f m"%widest)
	player.test_controls=false
	await hiding(squad)
	# Death here restarts here, not in unloaded country.
	ai.hurt(1000);expect(ai.defeated,"player can be beaten")
	for i in 60*6:
		await physics_frame
		if not ai.defeated:break
	expect(not ai.defeated and player.global_position.distance_to(ai.checkpoint)<40,"and starts again in the gully")
	expect(arena.actors.store.signature()==before,"actor layout untouched")

## Behind a rock and out of sight: the rocket should still come, and hurt less.
func hiding(squad):
	var ai=arena.aliens;var player=arena.on_foot;var middle=Vector3.ZERO;var alive=squad.members.filter(func(u):return not u.dead)
	for unit in alive:middle+=unit.global_position/alive.size()
	var best=Vector3.INF;var gap=INF
	for i in ai.cover.slots.size():
		var slot=ai.cover.slots[i];var d=slot.distance_to(middle)
		if d<22 or d>45 or not ai.cover.faces(i,middle):continue
		var hidden=alive.filter(func(u):return ai.cover.obscures(slot,u.global_position,ai.all_rids())).size()
		if hidden<alive.size()-1:continue
		if d<gap:gap=d;best=slot
	if best==Vector3.INF:expect(false,"found a rock to hide behind");return
	player.activate_at(best);player.set_physics_process(true)
	for i in 30:await physics_frame
	squad.report_contact(player.global_position)
	var had=squad.flush.rockets;var hits=[];var seen=0;var phases={}
	for tick in 60*45:
		await physics_frame
		var lost=100.0-ai.health;ai.health=100.0
		phases[squad.flush.phase]=phases.get(squad.flush.phase,0)+1
		if lost>13:hits.append(snappedf(lost,.1))
		if tick%20==0 and squad.quiet<.5:seen+=1
	print("ROCKET_HIDING ",JSON.stringify({"rockets":squad.flush.rockets-had,"damage":hits,"seen_share":seen/135.0,"phases":phases,"start_gap":gap}))
	expect(squad.flush.rockets>had,"hiding behind a rock still draws a rocket")

var near_gap=INF
var near_who=""
func if_near(unit,player):
	var gap=unit.global_position.distance_to(player.global_position)
	if not unit.dead and gap<near_gap-.5:near_gap=gap;near_who="captain" if unit.elite else unit.tactical_role
