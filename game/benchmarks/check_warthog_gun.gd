extends SceneTree
## The Warthog's gunner seat in the full scene. Run on copied saves.
var arena
var kit
var failures := 0
var out := ""
func check(ok: bool,text: String) -> void:
	if not ok: failures+=1
	print("GUN ","ok   " if ok else "FAIL ",text)
func _initialize() -> void:
	create_timer(400).timeout.connect(func(): print("GUN FAIL timed out");quit(1));run.call_deferred()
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
	root.get_texture().get_image().save_png(out.path_join("gun-"+title+".png"))
func stand(offset: Vector3) -> void:
	var land=arena.on_foot.find_ground(kit.car.to_global(offset),8.0,14.0,.41)
	check(not land.is_empty(),"room to stand at %s" % offset)
	if not land.is_empty(): arena.on_foot.activate_at(land.feet)
	await ticks(3)
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-output="): out=arg.trim_prefix("--review-output=")
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter: await process_frame
	arena.loading.close();kit=arena.vehicle_kit
	var tour=arena.cloud_review.viewpoints
	while not tour.player_start.startup_checked or tour.player_start.restoring: await process_frame
	arena.ai_debug.enabled=false
	var gully=arena.find_children("*","Node",true,false).filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("gully_fight.gd"))[0]
	# The gun and the seats alone; check_friendly_soldiers.gd covers the crew.
	arena.friendlies.set_wanted(0)
	var began=Time.get_ticks_usec()
	gully.start(true,true)
	while gully.preparing: await process_frame
	await frames(3)
	check(kit.gunning and kit.car==kit.original_car and not arena.on_foot.active,"the button puts you on the gun")
	var gun=kit.turret()
	check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"mouse is captured")
	check(not "Not saved" in arena.game_menu.short_hud(),"no false unsaved notice while loading")
	check(arena.aliens.target()==kit.car,"enemies aim at the Warthog")
	await ticks(90)
	check(kit.car.global_basis.y.dot(preload("res://world/terrain_drive_ring.gd").up_at(kit.car.global_position))>.8,"the Warthog stands upright")
	var where: Vector3=kit.car.global_position
	await shot("chase")
	kit.menu.set_camera_mode(1);await shot("eye")
	# Look: right turns the gun right, and pitch stops at 30 degrees.
	var ahead: Vector3=-arena.camera.global_basis.z
	var turn := InputEventMouseMotion.new();turn.relative=Vector2(200,0);kit.handle_input(turn);await ticks(3);await frames(2)
	check((-arena.camera.global_basis.z).cross(ahead).dot(kit.car.global_basis.y)>.3,"mouse right looks right")
	check((-gun.muzzle.global_basis.z).dot(-arena.camera.global_basis.z)>.99,"the barrel follows the view")
	turn.relative=Vector2(0,2000);kit.handle_input(turn);check(is_equal_approx(kit.driver_look.y,-PI/6),"the gun cannot dip into the bed")
	await ticks(3);await shot("down")
	turn.relative=Vector2(0,-4000);kit.handle_input(turn);await ticks(3);await shot("up")
	kit.driver_look=Vector2(PI,0);await ticks(3);await shot("behind")
	# Fire at a real enemy.
	arena.aliens.health=100000.0
	while arena.aliens.enemies.is_empty(): await physics_frame
	var foe=null
	for i in 600:
		for unit in arena.aliens.enemies:
			if is_instance_valid(unit) and not unit.dead and (foe==null or not is_instance_valid(foe) or foe.dead): foe=unit
		if foe: break
		await physics_frame
	check(foe!=null,"there is an enemy to shoot")
	var held_from := Engine.get_physics_frames();await mouse(MOUSE_BUTTON_LEFT,true)
	var fired_at := -1;var slowest := 0.0;var kills := 0
	for i in 600:
		foe=null;var best := INF
		for unit in arena.aliens.enemies:
			if is_instance_valid(unit) and not unit.dead:
				var seen=arena.weapons.trace_segment(gun.pitch.global_position,unit.global_position+unit.global_basis.y*1.0,[kit.car.get_rid()] as Array[RID])
				var clear=not seen.is_empty() and seen.collider==unit
				var d=unit.global_position.distance_to(kit.car.global_position)-(1000.0 if clear else 0.0)
				if d<best: best=d;foe=unit
		if foe:
			var way=kit.car.global_basis.orthonormalized().inverse()*(foe.global_position+foe.global_basis.y*.9-arena.camera.global_position).normalized()
			kit.driver_look=Vector2(atan2(-way.x,-way.z),clampf(asin(way.y),-PI/6,PI/6))
		if fired_at<0 and gun.shots>0: fired_at=Engine.get_physics_frames()-held_from
		if i==100: await shot("firing")
		var t=Time.get_ticks_usec();await physics_frame;slowest=maxf(slowest,(Time.get_ticks_usec()-t)/1000.0)
		kills=arena.aliens.enemies.filter(func(u): return is_instance_valid(u) and u.dead).size()
		if kills>=2: break
	check(gun.shots>=8,"it fires: %d rounds, first after %d ticks" % [gun.shots,fired_at]);check(fired_at>=58 and fired_at<=75,"it spins up for about a second first")
	check(kills>0 or arena.aliens.enemies.any(func(u): return is_instance_valid(u) and u.health<50),"it hurts enemies, %d down" % kills)
	check(kit.car.global_position.distance_to(where)<1.5,"the parked Warthog stays put")
	print("GUN slowest wait while firing ",snappedf(slowest,.1)," ms")
	# Menu and seats.
	var shots: int=gun.shots
	await press(KEY_ESCAPE);check(arena.game_menu.dialog.visible,"Esc opens the menu");shots=gun.shots;await ticks(30);check(gun.shots==shots,"no firing behind the menu")
	arena.game_menu.dialog.hide();await frames(3);check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"closing it gives the gun back")
	await mouse(MOUSE_BUTTON_LEFT,false);await ticks(5);shots=gun.shots;await ticks(30);check(gun.shots==shots,"letting go stops it")
	gully.clear();await ticks(3)
	await press(KEY_G);check(kit.driving and not kit.gunning and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"G moves to the driver's seat")
	kit.test_controls=true;kit.test_throttle=1.0;await ticks(60);check(kit.car.linear_velocity.length()>1,"and it drives");kit.test_controls=false
	await press(KEY_G);check(kit.gunning,"G goes back to the gun")
	for i in 300:
		await physics_frame
		if kit.car.linear_velocity.length()<.5: break
	await press(KEY_E);check(arena.on_foot.active and not kit.driving and not kit.gunning,"E gets out")
	await ticks(30);check(not gun.gunner.visible and gun.spin==0,"the gun rests when left")
	await stand(Vector3(0,0,3.4));await press(KEY_E);check(kit.gunning,"E behind the Warthog takes the gun");await press(KEY_E)
	await stand(Vector3(-3,0,0));await press(KEY_E);check(kit.driving and not kit.gunning,"E beside it takes the wheel")
	# Controller.
	var pad=arena.controller;pad.device=1;pad.set_physics_process(false)
	var state={"buttons":{},"move":Vector2.ZERO,"look":Vector2.ZERO,"rt":0.0,"lt":0.0}
	pad.step(state,.016,true);state.buttons={JOY_BUTTON_DPAD_LEFT:true};pad.step(state,.016,true);check(kit.gunning,"D-pad left swaps seats")
	state.buttons={};var look_before: float=kit.driver_look.x;state.look=Vector2(1,0);pad.step(state,.016,true);check(kit.driver_look.x<look_before,"right stick turns the gun")
	state.look=Vector2.ZERO;shots=gun.shots;pad.step(state,.016,true);await ticks(2)
	state.rt=1.0
	for i in 90: pad.step(state,.016,true);await physics_frame
	if DisplayServer.window_is_focused(): check(gun.shots>shots,"R2 fires")
	else: print("GUN note window not focused, R2 not tried")
	state.rt=0.0;pad.step(state,.016,true)
	# Another Warthog, and a vehicle without a gun.
	var extra=kit.create_authored_vehicle(kit.car.global_transform.translated_local(Vector3(6,1,0)))
	var t0=Time.get_ticks_usec();kit.select_vehicle(extra);kit.driving=true
	check(kit.take_gun() and kit.turret()!=gun and kit.gunning,"a second Warthog has its own gun, fitted in %.1f ms" % ((Time.get_ticks_usec()-t0)/1000.0))
	kit.select_vehicle(kit.original_car);extra.queue_free();kit.vehicles.erase(extra);await ticks(3);check(kit.turrets.size()==1,"its gun goes with it")
	kit.original_car.set_meta("vehicle_kind","ghost");check(not kit.take_gun(),"other vehicles have no gun");kit.original_car.remove_meta("vehicle_kind")
	print("GUN ","PASS" if failures==0 else "%d FAILURES" % failures)
	quit(1 if failures else 0)
