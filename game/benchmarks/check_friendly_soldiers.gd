extends SceneTree
## Friendly soldiers, their seats, the horn, the soldier driver and the pointer, in the full scene. Run on copied saves.
var arena
var kit
var squad
var failures := 0
var out := ""
func check(ok: bool,text: String) -> void:
	if not ok: failures+=1
	print("MEN ","ok   " if ok else "FAIL ",text)
func _initialize() -> void:
	create_timer(210).timeout.connect(func(): print("MEN FAIL timed out");quit(1));run.call_deferred()
func frames(n: int) -> void:
	for i in n: await process_frame
func ticks(n: int) -> void:
	for i in n: await physics_frame
func press(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=down;root.push_input(event)
	await frames(2)
func mouse(button: int,down: bool) -> void:
	var event := InputEventMouseButton.new();event.button_index=button;event.pressed=down;event.button_mask=1 if down else 0
	event.position=root.size/2;Input.parse_input_event(event);await frames(2)
func shot(title: String) -> void:
	await frames(3);await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("men-"+title+".png"))
func stand(offset: Vector3) -> void:
	var land=arena.on_foot.find_ground(kit.car.to_global(offset),8.0,14.0,.41)
	check(not land.is_empty(),"room to stand at %s" % offset)
	if not land.is_empty(): arena.on_foot.activate_at(land.feet)
	await ticks(3)
func seated(role: String): return squad.occupant(kit.car,role)
func until(test: Callable,most: int) -> bool:
	for i in most:
		if test.call(): return true
		await physics_frame
	return test.call()
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-output="): out=arg.trim_prefix("--review-output=")
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter: await process_frame
	arena.loading.close();kit=arena.vehicle_kit
	var tour=arena.cloud_review.viewpoints
	while not tour.player_start.startup_checked or tour.player_start.restoring: await process_frame
	arena.ai_debug.enabled=false;squad=arena.friendlies
	var gully=arena.get_node("GullyFight")
	# On foot: they arrive, and the pointer is hidden.
	gully.start(true,false)
	while gully.preparing: await process_frame
	arena.aliens.garrisons.clear();await ticks(80)
	check(squad.members.filter(func(m): return m.visible and m.state==0).size()==3,"three soldiers stand with the player")
	await shot("squad")
	for i in arena.weapons.models.size(): arena.weapons.reload_time=0;arena.weapons.select_weapon(i);await ticks(10);await shot("view-%d" % i)
	if DisplayServer.window_is_focused(): Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;await frames(3);check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"no pointer on foot")
	# A vehicle built at the scene's origin must not shove a player standing there.
	var foot=arena.on_foot;arena.floating_origin.rebase(foot.global_position);await ticks(20)
	var actors=arena.actors
	for kind in ["warthog","tank","ghost","mongoose"]:
		var stood: Vector3=foot.global_position;var record=actors.store.records.filter(func(r): return r.kind=="warthog")[0].duplicate(true);record.kind=kind;record.id=900001;record.mode=0
		record.p=actors.Store.coordinate(foot.global_position+foot.global_basis.x*14)
		actors.applied[record.id]=record
		var made=actors.spawn_actor(record);await ticks(6)
		check(made and foot.global_position.distance_to(stood)<.05 and foot.rescues==0,"a new %s does not shove the player, %.3f m" % [kind,foot.global_position.distance_to(stood)])
		actors.retire(record.id,false);actors.applied.erase(record.id);actors.snapshots.erase(record.id);await ticks(3)
	var top_of: Vector3=foot.global_position;foot.global_position-=foot.up_direction*1.24;await ticks(20)
	check(foot.rescues==1 and foot.global_position.distance_to(top_of)<.2 and foot.is_on_floor(),"pushed under the ground: back on top")
	# Drive up and beep.
	var here: Vector3=arena.on_foot.global_position
	gully.mount(here,arena.on_foot.yaw);kit.swap_seat();await ticks(60)
	check(kit.driving and not kit.gunning,"at the wheel")
	if DisplayServer.window_is_focused(): check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"no pointer while driving")
	await shot("driving");kit.menu.set_camera_mode(1);await shot("cab");kit.driver_look=Vector2(-1.55,.45);await shot("arc");check(arena.camera.near<.3,"the cab is not sliced by the view");kit.menu.set_camera_mode(0)
	await press(KEY_X);check(squad.beeps==1 and squad.beep.playing,"X sounds the horn")
	var began:=Time.get_ticks_msec();var ok=await until(func(): return seated("gun")!=null and seated("ride")!=null,900)
	check(ok,"soldiers fill the gun and the passenger seat, %.1f s" % ((Time.get_ticks_msec()-began)/1000.0));check(seated("drive")==null,"the player's own seat is left alone")
	await ticks(40);await shot("crew")
	var cam=Camera3D.new();arena.add_child(cam);cam.fov=45
	for view in [["side",Vector3(-5.5,1.9,-1.5)],["back",Vector3(3.2,2.8,4.8)]]:
		cam.global_position=kit.car.to_global(view[1]);cam.look_at(kit.car.to_global(Vector3(0,1.2,.2)),kit.car.global_basis.y);cam.make_current();await shot(view[0])
	arena.camera.make_current();cam.queue_free()
	# Seats swap round the player.
	await press(KEY_G);check(kit.gunning and seated("drive")!=null and seated("gun")==null,"G to the gun: its soldier takes the wheel")
	await press(KEY_G);check(not kit.gunning and seated("gun")!=null,"G back: he returns to the gun")
	# Soldiers shoot from the vehicle.
	arena.aliens.health=100000.0;arena.aliens.garrisons.append({"gully":true,"rocket":false,"home":gully.ground_height(arena,preload("res://world/corridor_terrain.gd").route(.445,-1.0)),"squad":null,"snapshot":{},"quiet":300.0,"last_known":here,"retired_at":0.0})
	var gun=kit.turret()
	ok=await until(func(): return gun.shots>5,1200);check(ok,"the soldier on the gun fires, %d rounds" % gun.shots);await shot("soldier-gun")
	var hit=func(): return arena.aliens.enemies.any(func(u): return is_instance_valid(u) and (u.dead or u.health<50 or (u.elite and u.health<175)))
	check(await until(hit,900),"and hits an enemy")
	# The soldier drives while the player shoots.
	await press(KEY_G);var from: Vector3=kit.car.global_position;var far:=0.0;var slow:=0.0;var top:=0.0;var strayed:=0.0;var tilt:=1.0
	for i in 720:
		var t=Time.get_ticks_usec();await physics_frame
		if i>5: slow=maxf(slow,(Time.get_ticks_usec()-t)/1000.0)
		far=maxf(far,kit.car.global_position.distance_to(from));top=maxf(top,kit.car.linear_velocity.length());tilt=minf(tilt,kit.car.global_basis.y.dot(preload("res://world/terrain_drive_ring.gd").up_at(kit.car.global_position)))
		if i==200: await mouse(MOUSE_BUTTON_LEFT,true)
		if i>30: strayed=maxf(strayed,kit.car.get_global_transform_interpolated().origin.distance_to(arena.camera.global_position))
		if i in [300,420]: await shot("fight-%d" % i)
	await mouse(MOUSE_BUTTON_LEFT,false)
	check(far>12 and top>4,"the soldier drives: %.0f m away, top %.0f km/h, %s" % [far,top*3.6,squad.driver.doing]);check(tilt>.35,"without rolling over, least upright %.2f" % tilt)
	check(strayed<9,"the gun camera stays with the Warthog, %.1f m at most" % strayed)
	print("MEN slowest wait while driving and firing %.1f ms" % slow)
	gully.clear();await ticks(20)
	check(await until(func(): return kit.car.linear_velocity.length()<1,400),"no enemies: he waits")
	from=kit.car.global_position;var look: Vector3=-arena.camera.global_basis.z;squad.driver.test_order=Vector2(0,-1);await ticks(240)
	check((kit.car.global_position-from).dot(look)>5,"W sends him where you look, %.0f m" % (kit.car.global_position-from).dot(look));squad.driver.test_order=Vector2.ZERO
	await press(KEY_SPACE);check(squad.driver.hold,"Space holds him still");await until(func(): return kit.car.linear_velocity.length()<1,400);await press(KEY_SPACE)
	# Get out, and tell each of them to get out.
	squad.driver.hold=false;squad.driver.test_order=Vector2(0,-1);await until(func(): return kit.car.linear_velocity.length()>5,400);squad.driver.test_order=Vector2.ZERO
	var pace: float=kit.car.linear_velocity.length();await press(KEY_E)
	check(pace>5 and await until(func(): return arena.on_foot.active,300),"E at %.0f km/h: the driver stops and lets you out" % (pace*3.6))
	for role in ["drive","ride","gun"]:
		var man=seated(role)
		if not man:
			check(role=="gun","somebody in "+role)
			man=squad.members.filter(func(m): return m.state==0)[0];man.sit(kit.car,role);await ticks(2);check(seated(role)==man,"a soldier takes the "+role)
		arena.on_foot.activate_at(squad.landing(kit.car,role));await ticks(4)
		check("get out" in squad.prompt(),"prompt: "+squad.prompt());await press(KEY_E)
		check(seated(role)==null and man.state==0 and arena.on_foot.active,"E beside the %s seat: he gets out" % role)
	# An enemy shot hurts a soldier; three kill him and another comes.
	var man=squad.members[0];squad.struck(man,40);check(man.health<61,"enemy shots hurt soldiers");squad.struck(man,80);check(man.state==3,"and can put one down");await ticks(60);await shot("down")
	# A streamed vehicle far behind is deleted. Its crew and the horn must not go with it.
	for reason in ["left behind","blown up"]:
		var lost=actors.store.records.filter(func(r): return r.kind=="warthog")[0].duplicate(true);lost.kind="mongoose";lost.id=900002;lost.mode=0
		lost.p=preload("res://world/actor_store.gd").coordinate(foot.global_position);actors.applied[900002]=lost
		check(actors.spawn_actor(lost),"a Mongoose to be "+reason);var car=actors.live[900002];await ticks(4)
		var rider=squad.members[1];rider.stand_at(foot.global_position+foot.up_direction,-foot.global_basis.z);rider.show();rider.sit(car,"ride");squad.beep.reparent(car,false)
		check(rider.get_parent()==car,"a soldier aboard")
		if reason=="left behind": actors.retire(900002)
		else: arena.vehicle_damage.explode(car)
		await ticks(6);check(not is_instance_valid(car),reason+": the vehicle is gone")
		check(squad.members.all(func(m): return is_instance_valid(m)) and is_instance_valid(squad.beep),reason+": the soldier and the horn are not")
		arena.aliens.health=100;arena.aliens.defeated=false
		if reason=="left behind": await ticks(90);check(rider.visible and rider.state==0 and rider.global_position.distance_to(foot.global_position)<40,"he comes back to the player")
		actors.live.erase(900002);actors.applied.erase(900002);actors.snapshots.erase(900002)
	arena.game_menu.open();await frames(4);check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"the menu still has a pointer");arena.game_menu.dialog.hide();await frames(4)
	squad.set_wanted(0);await ticks(40);check(squad.members.all(func(m): return not m.visible),"none wanted, none there")
	print("MEN ","PASS" if failures==0 else "%d FAILURES" % failures)
	quit(1 if failures else 0)
