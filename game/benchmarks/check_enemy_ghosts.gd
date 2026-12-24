extends SceneTree
## Enemy Ghosts, vehicle health and getting out, in the full scene. Run on copied saves.
var arena
var kit
var foot
var damage
var ai
var squad
var failures := 0
var out := ""
func check(ok: bool,text: String) -> void:
	if not ok: failures+=1
	print("GHOSTS ","ok   " if ok else "FAIL ",text)
func _initialize() -> void:
	create_timer(175).timeout.connect(func(): print("GHOSTS FAIL timed out");quit(1));run.call_deferred()
func ticks(n: int) -> void:
	for i in n: await physics_frame
func until(test: Callable,most: int) -> bool:
	for i in most:
		if test.call(): return true
		await physics_frame
	return test.call()
func shot(title: String) -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("ghosts-"+title+".png"))
## A picture from beside something, then back to the player's view.
func look(at: Vector3,from: Vector3,title: String) -> void:
	var cam:=Camera3D.new();cam.fov=50;arena.add_child(cam);cam.global_position=at+from;cam.look_at(at,at.normalized() if false else preload("res://world/terrain_drive_ring.gd").up_at(at));cam.make_current();await shot(title);arena.camera.make_current();cam.queue_free()
func leave_still(title: String) -> void:
	var car=kit.car;var from: Vector3=car.global_position;var top:=0.0
	check(foot.exit_vehicle(),title+": got out")
	for i in 60: await physics_frame;top=maxf(top,car.linear_velocity.length())
	check(top<1.0 and car.global_position.distance_to(from)<.6,"%s: the Warthog stays put, %.2f m/s, %.2f m" % [title,top,car.global_position.distance_to(from)])
func gully(mounted: bool,ghosts: int) -> void:
	var fight=arena.get_node("GullyFight");fight.start(false,mounted,ghosts)
	while fight.preparing: await process_frame
	await ticks(5)
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-output="): out=arg.trim_prefix("--review-output=")
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter: await process_frame
	arena.loading.close();kit=arena.vehicle_kit;foot=arena.on_foot;ai=arena.aliens;squad=arena.friendlies;damage=arena.vehicle_damage
	var tour=arena.cloud_review.viewpoints
	while not tour.player_start.startup_checked or tour.player_start.restoring: await process_frame
	arena.ai_debug.enabled=false
	# Two Ghosts against the Warthog, a soldier driving. Nobody helps.
	await gully(true,2)
	check(ai.raiders.size()==2,"two enemy Ghosts");check(damage.share(kit.original_car)==1.0,"the Warthog starts whole")
	var riders: Array=ai.raiders.duplicate();var top:=[0.0,0.0];var near:=INF;var far:=0.0;var slowest:=0.0;var least:=1.0;var fired:=0;var tilt:=1.0;var still:=0;var last:=Time.get_ticks_usec();var times:=[]
	# The soldiers hold fire, so the Ghosts live long enough to be judged.
	for i in 900:
		await physics_frame
		ai.health=100
		for man in squad.members: man.health=100
		for k in 2:
			var rider=riders[k]
			if not is_instance_valid(rider) or rider.dead: continue
			rider.health=90;var body=rider.ghost;var speed: float=body.linear_velocity.length();top[k]=maxf(top[k],speed);still+=1 if speed<1.0 else 0
			tilt=minf(tilt,body.global_basis.y.dot(body.gravity_up));var gap: float=body.global_position.distance_to(kit.car.global_position);near=minf(near,gap);far=maxf(far,gap)
		least=minf(least,damage.share(kit.original_car));if damage.share(kit.original_car)<.3: damage.restore(kit.original_car)
		var now:=Time.get_ticks_usec();times.append((now-last)/1000.0);last=now
		if i==200 or i==420 or i==640: await shot("fight-%d" % i);last=Time.get_ticks_usec()
		if i==300 and is_instance_valid(riders[0]) and not riders[0].dead: await look(riders[0].ghost.global_position,riders[0].ghost.global_basis*Vector3(-3.2,1.6,-3.6),"rider");last=Time.get_ticks_usec()
	for rider in riders: if is_instance_valid(rider): fired+=rider.shots
	times.sort();print("GHOSTS info top ",top," near ",near," far ",far," fired ",fired," upright ",tilt," still ticks ",still," Warthog least ",least," slowest ms ",times[-8])
	check(minf(top[0],top[1])>12,"both ride fast");check(tilt>.4,"neither tips over");check(still<300,"neither gets stuck");check(far<140,"both stay in the fight")
	check(fired>20,"they shoot");check(least<.97,"their shots hurt the Warthog")
	# Off the gun: no launch.
	squad.set_wanted(0);damage.restore(kit.original_car);await ticks(5);kit.car.linear_velocity=Vector3.ZERO;kit.car.angular_velocity=Vector3.ZERO;ai.defeated=true;await ticks(90)
	ai.defeated=false;kit.car.linear_velocity=Vector3.ZERO;await ticks(2);await leave_still("off the gun")
	# Shoot one rider off, with a real round.
	var rider=riders[0];var bike=rider.ghost;var chest: Vector3=rider.global_position+bike.gravity_up*.8
	for i in 12:
		if rider.dead: break
		chest=rider.global_position+bike.gravity_up*.8;var from: Vector3=chest+bike.gravity_up*5+bike.global_basis.x*4
		squad.rounds.launch(from,from,(chest-from).normalized(),14.0,60.0,Color(1,.6,.2),[] as Array[RID],true);await ticks(3)
	check(rider.dead and is_instance_valid(bike),"shot off, and the Ghost is still there");check(not bike.has_meta("enemy_crew") and rider not in ai.raiders,"the Ghost is nobody's now")
	await look(bike.global_position,bike.global_basis*Vector3(-4,2.4,-4),"fallen");await until(func(): return bike.linear_velocity.length()<1.5,360)
	check(bike.linear_velocity.length()<1.5,"it comes to rest, %.2f m/s" % bike.linear_velocity.length())
	var bones=rider.lizard.skeleton;var fell: Vector3=(bones.global_transform*bones.get_bone_global_pose(bones.find_bone("Pelvis"))).origin
	var seat: Vector3=bike.to_local(fell)-Vector3(0,.65,.62);check(seat.length()>.7,"its rider fell off, %.2f m from the seat" % seat.length());await look(fell,bike.global_basis*Vector3(-3,2.5,-3),"off")
	var land: Dictionary=foot.find_ground(bike.global_position+bike.global_basis.x*3.0,8.0,14.0,.41)
	if not land.is_empty(): foot.activate_at(land.feet)
	await ticks(5);foot.enter_vehicle();await ticks(5);check(kit.driving and kit.car==bike,"the player can take it")
	if kit.car==bike:
		kit.test_controls=true;kit.test_throttle=1.0;var started: Vector3=bike.global_position;await ticks(90);check(bike.global_position.distance_to(started)>3,"and ride it, %.1f m" % bike.global_position.distance_to(started));kit.test_throttle=0.0;kit.test_controls=false
	# Blow up the other.
	var other=riders[1]
	if is_instance_valid(other) and not other.dead:
		var place: Vector3=other.ghost.global_position;for i in 8:
			if is_instance_valid(other) and is_instance_valid(other.ghost): place=other.ghost.global_position;other.ghost.vehicle_hit(40,place,place)
		await ticks(4);await look(place,Vector3(5,5,5),"boom");check(ai.raiders.is_empty() and damage.explosions==1 and damage.wrecks.size()==1,"enough damage blows up Ghost and rider")
	# Our Warthog burns: the soldiers leave, the player has time.
	squad.set_wanted(3);await gully(true,0);await ticks(60);var car=kit.car
	check(squad.crew(car).size()>=1,"soldiers aboard");car.vehicle_hit(250,car.global_position,car.global_position);await ticks(50);await shot("smoke");check(damage.state(car).smoke!=null and not damage.burning(car),"a hurt Warthog smokes")
	car.vehicle_hit(400,car.global_position,car.global_position);check(damage.burning(car) and not damage.warning().is_empty(),"then burns, with a warning");await ticks(25);await shot("fire")
	await until(func(): return squad.crew(car).is_empty(),120);check(squad.crew(car).is_empty(),"the soldiers bail out");check(foot.exit_vehicle(),"so can the player")
	ai.health=100;var away: Dictionary=foot.find_ground(car.global_position+car.global_basis.z*16,10.0,20.0,.41)
	if not away.is_empty(): foot.activate_at(away.feet)
	last=Time.get_ticks_usec();times.clear();var after:=0
	while after<40:
		await physics_frame;var tick:=Time.get_ticks_usec();times.append((tick-last)/1000.0);last=tick
		if damage.gone(car): after+=1
		if times.size()>600: break
	times.sort();print("GHOSTS info fire and explosion, slowest ms ",times[-1]," then ",times[-4]," typical ",times[times.size()/2])
	await look(car.global_position,car.global_basis*Vector3(-7,4,-7),"wreck")
	check(damage.gone(car) and not car.visible,"it explodes");check(ai.health>0 and not ai.defeated,"the player lives")
	check(squad.members.any(func(m): return m.state<2),"soldiers got clear");foot.enter_vehicle();check(not kit.driving,"nobody drives a wreck")
	damage.back_in=0.0;var back:=await until(func(): return not damage.gone(car),300);check(back and car.visible and damage.share(car)==1.0,"a new Warthog arrives");await ticks(90)
	check(back and car.global_position.distance_to(foot.global_position)<40,"near the player");await shot("back")
	# Staying in is fatal, and the game carries on.
	await gully(true,0);car=kit.car;car.vehicle_hit(1000,car.global_position,car.global_position);await until(func(): return ai.defeated,420)
	check(ai.defeated,"staying aboard is fatal");check(await until(func(): return not ai.defeated and ai.health>0,900),"and the player comes back")
	# On foot against one.
	squad.set_wanted(0);await gully(false,1);check(ai.raiders.size()==1,"one Ghost, on foot");var health: float=100.0
	for i in 900:
		await physics_frame;health=minf(health,ai.health)
		if ai.health<50: ai.health=100
		if i==240: await shot("foot")
	check(health<100,"it hits a player on foot")
	var lone=ai.raiders[0] if not ai.raiders.is_empty() else null
	if lone: check(arena.weapons.aim_assist.enemy(lone,arena)==lone,"aim assist sees the rider")
	print("GHOSTS DONE failures ",failures);quit(1 if failures else 0)
