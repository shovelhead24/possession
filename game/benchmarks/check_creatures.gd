extends SceneTree
## Seats and hands, being the enemy, patrols and sprint, in the full scene. Run on copied saves.
const Route := preload("res://world/actor_route.gd")
var arena
var failures := 0
var out := ""
func check(ok: bool,text: String) -> void:
	if not ok: failures+=1
	print("CREATURE ","ok   " if ok else "FAIL ",text)
func _initialize() -> void:
	create_timer(170).timeout.connect(func(): print("CREATURE FAIL timed out");quit(1));run.call_deferred()
func ticks(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String) -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("creature-"+title+".png"))
func key(code: int) -> void:
	var event := InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true;root.push_input(event);await ticks(2)
func gully(rocket: bool,mounted: bool) -> void:
	var fight=arena.get_node("GullyFight");fight.start(rocket,mounted)
	while fight.preparing: await process_frame
	await ticks(5)
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-output="): out=arg.trim_prefix("--review-output=")
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter: await process_frame
	arena.loading.close();var foot=arena.on_foot;var kit=arena.vehicle_kit;var squad=arena.friendlies;var be=arena.creatures;var ai=arena.aliens
	var start=arena.cloud_review.viewpoints.player_start
	while not start.startup_checked or start.restoring: await process_frame
	arena.ai_debug.enabled=false;arena.game_menu.kept.haze_on.button_pressed=true
	# Hands on the gun and on the wheel, through his own eyes and from behind.
	await gully(true,true);ai.garrisons.clear();var car=kit.car;await ticks(60)
	var gun=kit.turret();kit.menu.set_camera_mode(1)
	for look in [0.0,-.45,.4]:
		kit.driver_look=Vector2(.5,look);await ticks(6);await shot("gun%+.1f" % look)
		check(gun.gunner.visible and gun.gunner.headless_now,"the gunner's own arms show at %.1f" % look)
	kit.menu.set_camera_mode(0);await ticks(10);await shot("gun-behind");check(not gun.gunner.headless_now,"he has his head back from behind")
	# The driver gives up his seat, whichever way the player takes it.
	var man=squad.occupant(car,"drive");check(man!=null,"a soldier drives")
	check(kit.swap_seat(),"G takes the wheel");await ticks(3)
	check(squad.occupant(car,"drive")==null and squad.occupant(car,"gun")==man,"and the driver moves to the gun")
	kit.menu.set_camera_mode(1);await ticks(10);await shot("wheel");kit.driver_look=Vector2(.6,-.5);await ticks(5);await shot("wheel-down");kit.driver_look=Vector2.ZERO;kit.menu.set_camera_mode(0);await ticks(10);await shot("wheel-behind")
	# The soldier may have been at speed when he handed over the wheel.
	kit.test_controls=true;kit.test_throttle=0;kit.test_brake=true
	for i in 300:
		if car.linear_velocity.length()<1: break
		await physics_frame
	kit.test_controls=false
	check(foot.exit_vehicle(),"out: %s, %.1f m/s, driving %s" % [foot.notice,car.linear_velocity.length(),kit.driving]);await ticks(3);man=squad.occupant(car,"gun");man.state=0;man.sit(car,"drive")
	var front: Dictionary=foot.find_ground(car.to_global(Vector3(.6,0,-4.2)),8,14,.1);foot.activate_at(front.get("feet",car.to_global(Vector3(.6,1,-4.2))));await ticks(3)
	for i in 2:
		if not kit.driving: foot.enter_vehicle();await ticks(3)
	check(kit.driving and squad.occupant(car,"drive")==null,"getting in from the front: the driver makes room")
	check(foot.exit_vehicle(),"out again");await ticks(5)
	# Sprint.
	await gully(false,false);ai.garrisons.clear();for unit in ai.enemies: unit.queue_free()
	for s in ai.squads: s.queue_free()
	ai.enemies.clear();ai.squads.clear();await ticks(5)
	var pace := {};foot.test_controls=true;foot.test_move=Vector2(0,-1)
	for run in [false,true]:
		foot.test_sprint=run;await ticks(10);var from: Vector3=foot.global_position;await ticks(30);pace[run]=from.distance_to(foot.global_position)/.5
	foot.test_controls=false;check(pace[true]>pace[false]*1.35,"sprint is faster: %.1f against %.1f m/s" % [pace[true],pace[false]])
	# Being a reptile.
	await gully(false,false);var waited := 0
	while ai.enemies.size()<5 and waited<600: await ticks(5);waited+=5
	check(ai.enemies.size()>0,"reptiles to be: %d" % ai.enemies.size())
	var home: Vector3=foot.global_position;check(be.begin("reptile"),"become one");await ticks(5)
	var me=be.body;check(be.active and not foot.active and me.driver==be,"it is steered");check(ai.target()==null,"nobody hunts the body left behind")
	be.test={"move":Vector2(0,-1),"run":true};var at: Vector3=me.global_position;await ticks(60);var gone: float=at.distance_to(me.global_position)
	check(gone>4,"it runs where it is told: %.1f m" % gone);await shot("reptile")
	be.test={"fire":true};var bolts := 0
	for i in 60: await physics_frame;bolts=maxi(bolts,ai.bolts.bolts.size())
	check(bolts>0,"it fires");await shot("reptile-fire");be.test={}
	check(arena.camera.global_position.distance_to(me.global_position)<8,"the view follows it");check("You are" in arena.game_menu.short_hud(),arena.game_menu.short_hud())
	await key(KEY_Q);check(be.active and be.body!=me and me.driver==null,"Q moves to the next one")
	be.body.take_hit(9999,Vector3.ZERO,Vector3.ZERO);await ticks(4);check(not be.active and foot.active,"killed: back to yourself")
	check(foot.global_position.distance_to(home)<3,"where you were left")
	check(be.begin("reptile"),"again");await key(KEY_E);check(foot.active and not be.active,"E comes back")
	check(be.begin("reptile"),"once more");await ticks(90);ai.reset();await ticks(5);check(foot.active and not be.active,"restarting every enemy gives you your body back")
	# Being the T. rex.
	be.back();await ticks(3)
	var rex=preload("res://world/aliens/trex.gd").new();rex.arena=arena;rex.manager=ai;var ground: Dictionary=ai.ground(foot.global_position-foot.global_basis.z*45);rex.patrol=[ground.position];ai.add_child(rex);rex.global_position=ground.position;rex.set_meta("floating_origin_root",true);await ticks(30)
	check(be.begin("trex"),"become the T. rex");be.test={"move":Vector2(0,-1),"run":true};at=rex.global_position;await ticks(90);gone=at.distance_to(rex.global_position)
	check(gone>5,"it walks: %.1f m, blocked by '%s'" % [gone,rex.movement_blocked]);await shot("trex")
	be.test={};var bait=kit.original_car;var spot: Dictionary=ai.ground(rex.mouth_point()-rex.global_basis.z*2)
	if not spot.is_empty():
		bait.global_transform=Transform3D(rex.global_basis.orthonormalized(),spot.position+rex.up_direction*.5);bait.force_update_transform();await ticks(20)
		be.test={"fire":true};var bitten := false
		for i in 90:
			await physics_frame;bitten=bitten or rex.bite_target==bait
			if i==50: await shot("trex-bite")
		check(bitten,"it bites a Warthog: %.1f m from its jaws, seen %s, prey %s, %s" % [bait.global_position.distance_to(rex.mouth_point()),rex.can_see(bait),rex.cached_prey,be.readout()]);be.test={}
	await ticks(120);be.back();check(rex.behavior_mode==0 and foot.active,"it thinks for itself again")
	rex.queue_free();await ticks(3);check(be.begin("trex") and be.body==be.visitor,"none near: one comes");await ticks(20);check(be.active,"and can be steered");await shot("visitor")
	be.back();await ticks(3);check(foot.active and get_nodes_in_group("tyrants").is_empty(),"and leaves with you")
	# Patrols.
	var mark=arena.actors.store.records.filter(func(r): return r.kind=="squad")[0];var here: Vector3=preload("res://world/terrain_drive_ring.gd").coordinates(foot.global_position)
	mark.p=[here.x+6,here.y,here.z];mark.route=[[here.x+6,here.y,here.z-8],[here.x+25,here.y,here.z-14],[here.x+30,here.y,here.z+12]];arena.actors.store.revision+=1
	var view=arena.patrol_view;view.set_on(true);await ticks(40);check(view.visible and view.mesh!=null and view.mesh.surface_get_array_len(0)>50,"routes are drawn")
	var route=Route.new();route.points=[Vector3.ZERO,Vector3(100,0,0)];Route.paused=true;route.step(Vector3.ZERO,1,5);check(route.holding() and route.index==0,"paused patrols hold");Route.paused=false;route.step(Vector3.ZERO,1,5);check(route.index==1,"and go on")
	var record=arena.actors.store.records.filter(func(r): return r.route.size()>1)
	if not record.is_empty():
		var p: Vector3=view.on_ground(record[0].route[0]);var up: Vector3=preload("res://world/terrain_drive_ring.gd").up_at(p)
		foot.yaw=preload("res://world/terrain_drive_ring.gd").tangent_yaw(foot.global_position,(view.on_ground(record[0].route[1])-foot.global_position).normalized());foot.pitch=-.15;await ticks(5);await shot("routes")
	# Held keys must not fly the view away while a fight loads, and closing while a
	# squad arrives must not crash: the exit code of this run is part of the check.
	var hold := InputEventKey.new();hold.keycode=KEY_W;hold.physical_keycode=KEY_W;hold.pressed=true;Input.parse_input_event(hold)
	arena.get_node("GullyFight").start(false);await ticks(3);var eye: Vector3=arena.camera.global_position;var origin=preload("res://world/terrain_drive_ring.gd").origin_x
	await ticks(10);if arena.get_node("GullyFight").preparing: check(arena.camera.global_position.distance_to(eye)<1 or origin!=preload("res://world/terrain_drive_ring.gd").origin_x,"holding W does not fly the view away while loading")
	while arena.get_node("GullyFight").preparing: await process_frame
	hold.pressed=false;Input.parse_input_event(hold);check(foot.active,"and the player arrives on foot")
	for i in 300:
		if ai.squads.any(func(s): return int(s.get_meta("arriving",0))>0): break
		await physics_frame
	check(not ai.arrivals.is_empty(),"closing while a squad arrives")
	print("CREATURE ","PASS" if failures==0 else "%d FAILURES" % failures);quit(1 if failures else 0)
