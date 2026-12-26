extends SceneTree
## The Warthog holds itself once nearly stopped, on a slope steeper than any
## track, and lets go for the throttle. Headless; reads and writes no saves.
const UP=Vector3.UP
var failures=0
func expect(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func wait(seconds: float):
	for i in int(seconds*Engine.physics_ticks_per_second):await physics_frame
func slope(degrees: float) -> StaticBody3D:
	var body=StaticBody3D.new();body.collision_layer=1;var shape=CollisionShape3D.new();shape.shape=BoxShape3D.new();shape.shape.size=Vector3(300,1,300);body.add_child(shape)
	root.add_child(body);body.basis=Basis(Vector3.RIGHT,deg_to_rad(degrees));body.position=body.basis*Vector3(0,-.5,0);return body
func warthog(on: Basis) -> RigidBody3D:
	var car=preload("res://world/wishbone_vehicle.gd").new();root.add_child(car)
	for x in [-1.0,1.0]:
		for z in [-1.4,1.4]:
			var hub=Node3D.new();car.add_child(hub);var spin=Node3D.new();hub.add_child(spin)
			car.corners.append({"anchor":Vector3(x-x*car.rest_hub.x,.45-car.rest_hub.y,z),"side":x,"radius":.45,"hub":hub,"spin":spin,"links":[],"front":z<0,"travel":0.0,"compression":0.0})
	var hull=CollisionShape3D.new();hull.shape=BoxShape3D.new();hull.shape.size=Vector3(1.8,.8,4);hull.position=Vector3(0,1.1,0);car.add_child(hull)
	car.global_transform=Transform3D(on,on*Vector3(0,.1,0));car.freeze=false;car.can_sleep=false;return car
func _initialize():
	create_timer(60).timeout.connect(func():push_error("timeout");quit(1));run.call_deferred()
func run():
	for turned in [0.0,90.0]:
		var hill=slope(20);var on=hill.basis*Basis(UP,deg_to_rad(turned));var car=warthog(on);var name="across" if turned else "facing up"
		await wait(3)
		print("     wheels down ",car.grounded_count,", speed %.3f"%car.linear_velocity.length())
		var place=car.global_position;await wait(4)
		expect(car.auto_hold and car.global_position.distance_to(place)<.03,"parked %s a 20 degree slope it stays put, moved %.3f m in 4 s"%[name,car.global_position.distance_to(place)])
		car.controlled=true;place=car.global_position;await wait(2)
		expect(car.global_position.distance_to(place)<.03,"a driver touching nothing stays put too")
		car.set_controls(1,0,false);await wait(1.5)
		expect(not car.auto_hold and car.global_position.distance_to(place)>1,"the throttle lets go at once, %.1f m"%car.global_position.distance_to(place))
		# At speed across a hill an unbraked car rolls away, as it should: brake first.
		car.set_controls(0,0,true)
		for i in 60:
			await wait(.1)
			if car.auto_hold:break
		car.set_controls(0,0,false)
		await wait(1);place=car.global_position;await wait(3)
		expect(car.auto_hold and car.global_position.distance_to(place)<.03,"braked nearly to a stop, then released, it holds, moved %.3f m"%car.global_position.distance_to(place))
		car.apply_central_impulse(on.x*car.mass*6);await wait(.1)
		expect(not car.auto_hold,"a hard knock still shoves it");await wait(2)
		car.free();hill.free();await physics_frame
	var flat=slope(0);var car=warthog(Basis.IDENTITY);await wait(2);car.controlled=true;car.set_controls(1,0,false);await wait(4)
	car.set_controls(0,0,false);var fast=car.linear_velocity.length();await wait(1)
	expect(not car.auto_hold and car.linear_velocity.length()>fast*.6,"coasting on the flat is not braked, %.1f then %.1f m/s"%[fast,car.linear_velocity.length()])
	print("HANDBRAKE_RESULT failures ",failures);quit(1 if failures else 0)
