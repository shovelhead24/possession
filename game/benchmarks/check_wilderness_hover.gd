extends SceneTree
const Hover=preload("res://world/wilderness_hover_vehicle.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
var failed=false
func _initialize():
	create_timer(65).timeout.connect(func():push_error("HOVER_TIMEOUT");quit(1))
	run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message);quit(1)
func advance(frames: int, action: Callable=Callable()):
	for i in frames:
		if action.is_valid():action.call()
		await physics_frame
func scenario(rotated: bool):
	Ring.reset_origin()
	var arena=Node3D.new();root.add_child(arena)
	var point=Ring.point(100000,300,8000) if rotated else Vector3.ZERO
	var pose=Transform3D(Ring.tangent_basis(point,.6),point) if rotated else Transform3D.IDENTITY
	var floor=StaticBody3D.new();floor.collision_layer=1;arena.add_child(floor);floor.global_transform=pose*Transform3D(Basis.IDENTITY,Vector3(0,-.5,0))
	var floor_collision=CollisionShape3D.new();var floor_shape=BoxShape3D.new();floor_shape.size=Vector3(500,1,500);floor_collision.shape=floor_shape;floor.add_child(floor_collision)
	var car=Hover.new();car.collision_layer=2;car.collision_mask=3;arena.add_child(car);car.recovery_floor=-INF;car.mass=650
	var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=Vector3(2.65,.8,3.8);collision.shape=shape;collision.position=Vector3(0,.4,-.15);car.add_child(collision)
	var model=Node3D.new();car.add_child(model);car.setup_hover(model,null)
	car.global_transform=pose*Transform3D(Basis.IDENTITY,Vector3(0,.8,0));car.set_controls(0,0,true);car.controlled=true
	await advance(90)
	var up=Ring.up_at(car.global_position)
	var clearance=(car.global_position-point).dot(pose.basis.y)
	check(car.corners.size()==4 and car.grounded_count==4,"Hover craft lost its four probes")
	check(clearance>.55 and clearance<1.1 and absf(car.linear_velocity.dot(up))<.25,"Hover failed to settle: "+str(clearance))
	var initial=car.global_position;var forward=-car.global_basis.z
	await advance(120,func():car.driver_controls(true,false,false,0))
	check(car.linear_velocity.dot(forward)>8 and car.global_position.distance_to(initial)>8,"Hover drive failed to accelerate")
	car.set_controls(0,0,true);await advance(100)
	check(car.linear_velocity.slide(up).length()<.7,"Hover brake failed to stop")
	await advance(120,func():car.driver_controls(false,true,false,0))
	check(car.reverse_engaged and car.linear_velocity.dot(forward)<-5,"Hover reverse did not engage from rest")
	var heading=-car.global_basis.z
	car.set_controls(.5,1,false);await advance(90)
	check(heading.dot(-car.global_basis.z)<.9,"Hover steering did not turn")
	check(car.global_basis.y.dot(Ring.up_at(car.global_position))>.92,"Hover became unstable while turning")
	car.stream_speed_limit=2;car.stream_drive_scale=0;car.stream_braking=true;car.stream_brake_amount=1
	car.set_controls(1,0,false);await advance(100)
	check(car.linear_velocity.slide(up).length()<.8,"Streaming brake did not slow hover craft")
	car.set_strafe(1);car.controlled=false;car.set_controls(0,0,true);await advance(60)
	check(car.linear_velocity.slide(up).length()<.2,"An uncontrolled Ghost retained strafe thrust")
	car.set_strafe(0);car.controlled=true
	car.stream_braking=false;car.stream_brake_amount=0;car.stream_speed_limit=INF;car.stream_drive_scale=1
	car.linear_velocity=-car.global_basis.z*4;car.angular_velocity=up*.1
	car.set_stream_ready(false);await physics_frame
	var frozen=car.global_transform;var forces=car.forces_applied;var stored=car.stream_velocity
	car.set_controls(1,1,false);await advance(20)
	check(car.freeze and car.streaming_suspended and car.global_transform.is_equal_approx(frozen) and car.forces_applied==forces,"Frozen craft accumulated motion or hover force")
	check(stored.length()>3.8,"Streaming freeze lost the incoming velocity")
	car.set_stream_ready(true);car.set_controls(0,0,true);await advance(40)
	check(not car.freeze and not car.streaming_suspended and car.forces_applied>forces,"Hover did not resume after streaming")
	check(car.global_basis.y.dot(Ring.up_at(car.global_position))>.9,"Hover lost its radial up direction")
	if rotated:
		car.set_stream_ready(false);await physics_frame
		var shift=car.position.round();Ring.origin_x+=shift.x;Ring.origin_y+=shift.y;Ring.origin_z+=shift.z
		car.position-=shift;floor.position-=shift;car.origin_shifted(shift)
		car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO;car.set_stream_ready(true);car.controlled=false;await advance(60)
		check(car.grounded_count==4 and car.global_basis.y.dot(Ring.up_at(car.global_position))>.94,"Rebased hover craft lost radial support")
	print("HOVER_CASE_PASS rotated=",rotated," clearance=",snappedf(clearance,.001)," final_support=",car.grounded_count)
	arena.free();await physics_frame
func slope_scenario():
	Ring.reset_origin()
	var arena=Node3D.new();root.add_child(arena)
	var slope=Basis(Vector3.RIGHT,deg_to_rad(20))
	var floor=StaticBody3D.new();floor.collision_layer=1;arena.add_child(floor);floor.transform=Transform3D(slope,slope*Vector3(0,-.5,0))
	var floor_collision=CollisionShape3D.new();var floor_shape=BoxShape3D.new();floor_shape.size=Vector3(200,1,200);floor_collision.shape=floor_shape;floor.add_child(floor_collision)
	var car=Hover.new();arena.add_child(car);car.mass=650;car.recovery_floor=-INF
	var collision=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3(2.65,.8,3.8);collision.shape=box;collision.position=Vector3(0,.4,-.15);car.add_child(collision)
	var model=Node3D.new();car.add_child(model);car.setup_hover(model,null);car.transform=Transform3D(slope,Vector3(0,.8,0));car.controlled=true;car.set_controls(0,0,true)
	await advance(90);car.set_controls(1,0,false);await advance(120)
	var clearance=car.position.dot(slope.y)/slope.y.dot(Vector3.UP)
	check(car.grounded_count==4 and car.global_basis.y.dot(slope.y)>.93,"Hover failed to follow a 20 degree slope")
	check(clearance>.5 and clearance<1.15 and car.position.y>1.5,"Hover lost terrain clearance while climbing: "+str(clearance))
	if not failed:print("HOVER_SLOPE_PASS clearance=",snappedf(clearance,.001)," climb_y=",snappedf(car.position.y,.001))
	arena.free();await physics_frame
func run():
	if OS.get_cmdline_user_args().has("--hover-slope-only"):
		await slope_scenario();quit(1 if failed else 0);return
	for rotated in [false,true]:
		await scenario(rotated)
		if failed:quit(1);return
	await slope_scenario()
	if failed:quit(1);return
	Ring.reset_origin()
	print("WILDERNESS_HOVER_PASS four-probe suspension, drive, brake, reverse, steering, radial up, stream limits/freeze/resume, origin shift")
	quit()
