extends "res://benchmarks/profile_wilderness_compare.gd"
## Uses the autumn saved start and the authored squads in the December layout.

func park(x,z,yaw):
	arena.on_foot.deactivate()
	kit.select_vehicle(kit.original_car)
	kit.test_controls=true;kit.test_brake=true;kit.test_throttle=0
	kit.driving=true;kit.relocating=true;kit.driver_look=Vector2.ZERO
	var car=kit.car
	car.set_stream_ready(false)
	await physics_frame
	var ground=aliens.ground(Ring.point(x,520,z))
	if ground.is_empty():
		check(false,"no ground");return
	var p=ground.position
	car.global_transform=Transform3D(Ring.tangent_basis(p,yaw),p+Ring.up_at(p)*.24)
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO
	car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO
	car.stream_control.reset();car.reverse_engaged=false
	for corner in car.corners:corner.omega=0.0
	await physics_frame
	car.reset_physics_interpolation()
	arena.camera.position=car.position+car.basis.z*kit.menu.settings.camera_distance+Ring.up_at(p)*kit.menu.settings.camera_height
	kit.relocating=false
	if kit.driver_model:kit.driver_model.show()
	await create_timer(2).timeout

func drive(label,x,z,yaw):
	await park(x,z,yaw)
	await capture(label)
	await create_timer(1).timeout
	var frozen=kit.freeze_ticks
	kit.test_throttle=1;kit.test_brake=false
	var result=await measure(label,6)
	kit.test_throttle=0;kit.test_brake=true
	await capture(label+"_end")
	check(result.metres>25 and frozen==kit.freeze_ticks,label+" drive distance/stream suspension")

func contact(point):
	for squad in aliens.squads:
		if squad.home.distance_to(point)>75:continue
		for unit in squad.members:
			unit.face(point-unit.position,1);unit.sight_timer=0;unit.cooldown=0
		squad.report_contact(point)
		squad.issue_orders()

func scenarios():
	aliens.health=100000
	await stationary(false)
	arena.on_foot.test_controls=true
	await drive("outbound",9970,9130,0.0)
	await drive("return",9970,9200,PI)
	await park(10062,9183,0.0)
	contact(kit.car.global_position)
	await create_timer(1).timeout
	var vehicle=await measure("vehicle",6)
	await capture("vehicle")
	check(vehicle.bolts>0 or vehicle.damage>0,"no incoming fire at car")
	var feet=aliens.safe_spawn(Ring.point(10061,520,9189))
	if feet==Vector3.INF:
		check(false,"spawn");return
	arena.on_foot.activate_at(feet)
	arena.on_foot.yaw=0;arena.on_foot.pitch=0
	contact(feet)
	await create_timer(1).timeout
	arena.weapons.trigger_held=true
	var fight=await measure("foot",6)
	arena.weapons.trigger_held=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	await capture("foot")
	check(fight.shots>0 and (fight.bolts>0 or fight.damage>0),"no exchange on foot")
	await stationary(false,"static_repeat")
	# 17 authored roots within 35 m of this 145 m forest corridor.
	await drive("dense",10308,9180,0.0)
	await drive("dense_back",10308,9295,PI)
	sweep()
	check_pools()

# Run after normal trials. Isolate CPU work from draw time by invoking the
# existing refresh on a fixed camera path with no rendered frames in between.
func sweep():
	var show=arena.showcases
	var poses=[]
	var samples=[]
	var saved=arena.camera.global_transform
	for i in 64:
		var point=Ring.point(9970,530,9070+i*5)
		arena.camera.global_position=point
		show.refresh=0
		var clock=Time.get_ticks_usec()
		show._process(.3)
		samples.append(Time.get_ticks_usec()-clock)
		var levels=PackedByteArray()
		for batch in show.tree_batches:levels.append(batch.lod)
		for tree in show.forest_mix.rare_pools.records:levels.append(tree.lod)
		poses.append(hash(levels))
	arena.camera.global_transform=saved
	show.refresh=0;show._process(.3)
	samples.sort()
	print("PROFILE_SWEEP ",JSON.stringify({"median_us":samples[32],"p95_us":samples[60],"max_us":samples[-1],"mean_us":float(samples.reduce(func(a,b):return a+b))/64,"lod_hash":hash(poses)}))

# Compare the incremental result with full regeneration using actual instance
# buffers, including per-tree colour and wind channels, outside timed frames.
func visible_pools(pools):
	var state={}
	for key in pools:
		var draw=pools[key]
		if draw.visible:state[key]=[draw.multimesh.mesh,draw.multimesh.buffer]
	return state

func check_pools():
	var rare=arena.showcases.forest_mix.rare_pools
	var saved=arena.camera.global_transform
	for i in 12:
		arena.camera.global_position=Ring.point(10308,510,9150+i*14)
		rare.update_lods()
		var current=visible_pools(rare.pools)
		rare.update_lods(true)
		check(current==visible_pools(rare.pools),"rare tree buffer mismatch at sample "+str(i))
	arena.camera.global_transform=saved
	rare.update_lods(true)
