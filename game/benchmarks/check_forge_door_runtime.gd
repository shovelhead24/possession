extends SceneTree
const Door=preload("res://world/forge_door.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
func _initialize():
	create_timer(60).timeout.connect(func():push_error("FORGE_DOOR_TIMEOUT");quit(1))
	run.call_deferred()
func box(parent: Node3D, size: Vector3, point: Vector3, layer: int) -> StaticBody3D:
	var body=StaticBody3D.new();body.collision_layer=layer;body.collision_mask=3;parent.add_child(body);body.position=point
	var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=size;collision.shape=shape;body.add_child(collision)
	return body
func settle(frames=60):
	for i in frames:await physics_frame
func hit(arena: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(arena.to_global(from),arena.to_global(to),2))
func passage(arena: Node3D) -> bool:
	var capsule=CapsuleShape3D.new();capsule.radius=.35;capsule.height=1.8
	var query=PhysicsShapeQueryParameters3D.new();query.shape=capsule;query.collision_mask=2
	query.transform=arena.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,-.5,-2.5));query.motion=arena.global_basis*Vector3(0,0,5)
	var result=arena.get_world_3d().direct_space_state.cast_motion(query)
	return result[0]>.999
func scenario(kind: String, rotated: bool):
	var arena=Node3D.new();root.add_child(arena)
	if rotated:
		var p=Ring.point(100000,300,8000);arena.global_transform=Transform3D(Ring.tangent_basis(p,.6),p)
	box(arena,Vector3(40,1,40),Vector3(0,-2,0),1)
	var material=StandardMaterial3D.new();material.albedo_color=Color(.2,.4,.5)
	var door=Door.new();arena.add_child(door);door.setup(kind,material,17);door.set_collision_enabled(true)
	door.set_shadows_enabled(false)
	for body in [door.frame]+door.leaves:
		for visual in body.get_children():
			if visual is GeometryInstance3D:check(visual.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	door.set_shadows_enabled(true)
	await settle(3)
	check(door.collision_rids().size()==(3 if kind=="door_sliding" else 2))
	check(not hit(arena,Vector3(0,-.4,-3),Vector3(0,-.4,3)).is_empty(),"Closed leaf is not solid")
	check(not passage(arena),"Closed door let a capsule through")
	door.set_open(true);await settle()
	check(door.is_open(),"Door failed to open")
	check(hit(arena,Vector3(0,-.4,-3),Vector3(0,-.4,3)).is_empty(),"Open door still blocks its center")
	check(passage(arena),"A player-sized capsule cannot pass the open door")
	check(not hit(arena,Vector3(1.5,0,-3),Vector3(1.5,0,3)).is_empty(),"Frame lost its collision")
	door.set_open(false);await settle()
	check(door.open_amount<.001 and not passage(arena),"Door failed to close")
	# Closing around a player/vehicle-sized body must reopen rather than crush it.
	door.set_open(true);await settle()
	var blocker=box(arena,Vector3(.8,2,.8),Vector3(0,-.35,0),2)
	await settle(2);var before=blocker.global_transform
	door.set_open(false);await settle(100)
	check(door.blocked and door.target_open and door.is_open(),"Closing obstruction did not reopen")
	check(blocker.global_transform.is_equal_approx(before),"Door displaced the obstruction")
	blocker.queue_free();await settle(2)
	if kind=="door_sliding" and not rotated:
		# The same guard must protect a movable prop, not merely a static wall.
		var prop=RigidBody3D.new();prop.gravity_scale=0;prop.collision_layer=2;prop.collision_mask=3
		arena.add_child(prop);prop.position=Vector3(0,-.35,0)
		var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=Vector3(.8,2,.8);collision.shape=shape;prop.add_child(collision)
		await settle(3);before=prop.global_transform;door.set_open(false);await settle(100)
		check(door.blocked and door.is_open(),"Movable prop did not prevent closing")
		check(prop.global_transform.is_equal_approx(before),"Closing door pushed a movable prop")
		prop.queue_free();await settle(2)
	door.set_open(false);await settle()
	if kind=="door_hinged":
		blocker=box(arena,Vector3(.5,2,.5),Vector3(.45,-.35,1.05),2)
		await settle(2);door.set_open(true);await settle()
		check(door.blocked and door.open_amount<.95 and not door.is_moving(),"Opening hinge swept through an obstacle")
		blocker.queue_free();await settle(2);door.set_open(false);await settle()
	# Culling collision and recolouring must preserve the live door pose.
	door.set_collision_enabled(false);await settle(2)
	check(hit(arena,Vector3(0,-.4,-3),Vector3(0,-.4,3)).is_empty())
	door.restore_state(.4,true);var amount=door.open_amount
	var recolour=StandardMaterial3D.new();recolour.albedo_color=Color(.7,.15,.1);door.set_material(recolour)
	check(door.open_amount==amount and door.target_open)
	door.set_open(true);await settle();door.set_collision_enabled(true);await settle(2)
	check(door.is_open() and passage(arena))
	if rotated:
		# Shift the entire local scene without disturbing any leaf's relative pose.
		arena.position-=arena.position.round();await settle(2)
		door.set_open(false);await settle();check(not passage(arena))
		door.set_open(true);await settle();check(passage(arena))
	print("FORGE_DOOR_CASE_PASS ",kind," rotated=",rotated)
	arena.free();await physics_frame
func run():
	Ring.reset_origin()
	for kind in ["door_sliding","door_hinged"]:
		for rotated in [false,true]:await scenario(kind,rotated)
	print("FORGE_DOOR_RUNTIME_PASS solid/open capsule passage, synchronized leaves, closing/opening blockers, recolour, collision culling and ring rebase")
	quit()

func check(value: bool, message: String="Door regression failed") -> void:
	if not value:push_error(message);quit(1)
