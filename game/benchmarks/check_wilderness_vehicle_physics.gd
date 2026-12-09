extends SceneTree
const Factory=preload("res://world/wilderness_vehicle_factory.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
class Weapons extends RefCounted:
	var effects=[]
	var hits=0
	func update_effects():pass
	func apply_hit(_hit,_damage,_origin):hits+=1
class Arena extends Node3D:
	var camera: Camera3D
	var on_foot: CharacterBody3D
	var controller: Node
	var editor={"opened":false}
	var loading={"dismissed":true}
	var weapons=Weapons.new()
	var craters=0
	func request_crater(_point,_radius):craters+=1;return true
class Kit extends Node:
	var arena: Node3D
	var vehicles=[]
	var car: RigidBody3D
	var driving=false
	var driver_look=Vector2.ZERO
	var menu={"opened":false}
var failures=[]
func check(condition: bool,message: String):
	if not condition:failures.append(message);push_error(message)
func _initialize():
	create_timer(100).timeout.connect(func():push_error("VEHICLE_PHYSICS_TIMEOUT");quit(1))
	run.call_deferred()
func frames(count: int,body: RigidBody3D):
	for i in count:
		body.gravity_up=Ring.up_at(body.global_position)
		await physics_frame
func scenario(kind: String,rotated: bool):
	var arena=Arena.new();root.add_child(arena)
	arena.camera=Camera3D.new();arena.add_child(arena.camera)
	arena.on_foot=CharacterBody3D.new();arena.on_foot.collision_layer=0;arena.add_child(arena.on_foot)
	var kit=Kit.new();kit.arena=arena;arena.add_child(kit)
	var point=Ring.point(100000 if rotated else 0,200,1000)
	var pose=Transform3D(Ring.tangent_basis(point,.35 if rotated else 0),point)
	var floor_body=StaticBody3D.new();floor_body.collision_layer=1;floor_body.collision_mask=0;arena.add_child(floor_body)
	var floor_shape=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3(240,1,240);floor_shape.shape=box;floor_body.add_child(floor_shape)
	floor_body.global_transform=pose*Transform3D(Basis.IDENTITY,Vector3(0,-.5,0))
	var spawn=pose;spawn.origin+=pose.basis.y*.3
	var body=Factory.create(kind,kit,spawn);kit.car=body
	arena.camera.global_position=spawn.origin+pose.basis*Vector3(0,6,10)
	check(kit.vehicles.size()==1 and body.streaming_suspended,"Factory must register a safely frozen vehicle: "+kind)
	body.set_stream_ready(true);await frames(100,body)
	check(body.grounded_count>=2,"Vehicle did not settle onto its contacts: "+kind)
	check(body.global_basis.y.dot(Ring.up_at(body.position))>.85,"Vehicle did not remain upright: "+kind)
	var start=body.global_position
	body.controlled=true;body.set_controls(1,0,false);await frames(120,body)
	var forward_travel=(body.position-start).dot(-pose.basis.z);var speed=body.linear_velocity.length()
	check(forward_travel>1.5 and speed>1,"Vehicle failed to accelerate forward: "+kind+" travel="+str(forward_travel))
	body.set_controls(0,0,true);await frames(100,body)
	check(body.linear_velocity.length()<1,"Vehicle failed to brake: "+kind+" speed="+str(body.linear_velocity.length()))
	var reverse_start=body.position
	body.set_controls(-1,0,false);await frames(85,body)
	check((body.position-reverse_start).dot(pose.basis.z)>.3,"Vehicle failed to reverse: "+kind)
	body.set_controls(0,0,true);await frames(80,body)
	var before_heading=-body.global_basis.z
	body.set_controls(1,.7,false);await frames(100,body)
	check(absf(before_heading.signed_angle_to(-body.global_basis.z,body.gravity_up))>.015,"Vehicle failed to steer: "+kind)
	body.set_stream_ready(false);var frozen=body.global_transform;await frames(10,body)
	check(body.global_position.distance_to(frozen.origin)<.01,"Unloaded terrain freeze moved the vehicle: "+kind)
	body.set_stream_ready(true);await frames(2,body)
	if kind=="scorpion":
		body.set_stream_ready(false);body.linear_velocity=Vector3.ZERO;body.stream_velocity=Vector3.ZERO
		kit.driving=true;body.cooldown=0
		check(body.fire_cannon(),"Scorpion cannon did not fire")
		check(not body.fire_cannon() and arena.weapons.effects.size()==1,"Scorpion reload gate failed")
		check(body.rollers.size()>0,"Scorpion has no animated track rollers")
	print("WILDERNESS_VEHICLE_PHYSICS_CASE ",kind," rotated=",rotated," forward_m=",forward_travel," speed=",speed)
	arena.free();await physics_frame
func run():
	Ring.reset_origin()
	for kind in ["mongoose","scorpion"]:
		for rotated in [false,true]:await scenario(kind,rotated)
	if failures.is_empty():print("WILDERNESS_VEHICLE_PHYSICS_PASS factory, contacts, acceleration, brake, reverse, steer, streaming freeze, cannon/reload")
	quit(0 if failures.is_empty() else 1)
