extends SceneTree
## Isolated placement/runtime integration. No setup(), disk paths or player saves.
const Parts=preload("res://world/forge_parts.gd")
const Store=preload("res://world/forge_store.gd")
const World=preload("res://world/forge_world.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const FloatingOrigin=preload("res://world/performance_floating_origin.gd")
class Editor extends RefCounted:
	var opened=true
class Kit extends RefCounted:
	var car: Node3D
	var menu={"opened":false}
class Foot extends CharacterBody3D:
	var active=true
class Streamer extends Node:
	var calls=0
	func ready_at(_point: Vector3) -> bool:
		calls+=1;return true
class Arena extends Node3D:
	var editor=Editor.new()
	var vehicle_kit=Kit.new()
	var on_foot: Node3D
	var ready_to_play=false
	var camera: Camera3D
	var streamer: Node
	var tile_entries={}
	var loading={"dismissed":true}
var failures: Array[String]=[]
var arena: Arena
var world: Node3D
func _initialize() -> void:
	create_timer(30).timeout.connect(func():push_error("FORGE_DOOR_WORLD_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool, message: String) -> bool:
	if not condition:failures.append(message);push_error(message)
	return condition
func near_pose(a: Transform3D,b: Transform3D) -> bool:
	return a.origin.distance_to(b.origin)<.025 and a.basis.is_equal_approx(b.basis)
func sync_residents(camera: Vector3) -> void:
	arena.camera.global_position=camera;world.reindex();world.update_visuals(camera);world.update_collision(camera)
	for id in world.collision_queue:world.create_body(world.by_id[id])
	world.collision_queue.clear()
	for node in world.doors.values():node.set_physics_process(false)
func ray(pose: Transform3D, local_point: Vector3, excluded: Array[RID]=[]) -> Dictionary:
	var query=PhysicsRayQueryParameters3D.create(pose*(local_point+Vector3(0,0,3)),pose*(local_point-Vector3(0,0,3)),2)
	query.exclude=excluded
	return world.get_world_3d().direct_space_state.intersect_ray(query)
func aim_at(pose: Transform3D, local_point: Vector3) -> void:
	var target=pose*local_point
	arena.camera.global_position=target+pose.basis.z*6
	arena.camera.look_at(target,pose.basis.y)
	# Match whichever pixel is current in a headless or windowed viewport.
	var mouse=arena.get_viewport().get_mouse_position()
	var before=arena.camera.project_ray_normal(mouse)
	var desired=(target-arena.camera.global_position).normalized()
	arena.camera.global_basis=Basis(Quaternion(before,desired))*arena.camera.global_basis
func run() -> void:
	Ring.reset_origin()
	arena=Arena.new();root.add_child(arena)
	arena.camera=Camera3D.new();arena.add_child(arena.camera);arena.camera.current=true
	arena.vehicle_kit.car=Node3D.new();arena.add_child(arena.vehicle_kit.car)
	arena.streamer=Streamer.new();arena.add_child(arena.streamer)
	world=World.new();arena.add_child(world);world.arena=arena
	for color in Parts.COLORS:
		var material=StandardMaterial3D.new();material.albedo_color=color;world.materials.append(material)
	var point=Ring.point(6000,20,300)
	var pose=Transform3D(Ring.tangent_basis(point,.32),point)
	var records=[]
	for i in 2:
		var at=Transform3D(pose.basis,point+pose.basis.x*i*8)
		var record=world.store.make(["door_sliding","door_hinged"][i],at)
		world.store.records.append(record);records.append(record)
	var wall=world.store.make("wall",Transform3D(pose.basis,point+pose.basis.x*20))
	world.store.records.append(wall)
	arena.vehicle_kit.car.global_position=point
	sync_residents(point+pose.basis.z*5)
	if not check(world.doors.size()==2,"Both dynamic doors must become resident on streamer-ready landscape without tile entries"):
		arena.free();quit(1);return
	check(arena.streamer.calls>0 and arena.tile_entries.is_empty(),"Door residency must use active landscape streamer readiness")
	check(world.bodies.size()==1 and world.bodies.has(wall.id),"Door colliders must not also enter static bodies")
	check(world.batches.size()==1 and world.active_count==3,"Door visuals must not also enter static MultiMesh batches")
	for batch in world.batches.values():check(batch.multimesh.mesh==Parts.get_part("wall").mesh,"Only the non-door wall belongs in static batches")
	await physics_frame;await physics_frame
	for record in records:
		var node: Node3D=world.doors[record.id]
		var at=Store.pose(record)
		for x in [.3,-1.5,1.5]:check(not ray(at,Vector3(x,-.25,0)).is_empty(),"Closed leaf and both frame posts must collide: "+record.kind)
		check(world.excluded_rids([record.id]).size()==node.leaves.size()+1,"Exclusion list must contain every door RID")
		var all_rids=world.excluded_rids([record.id])
		for rid in node.collision_rids():check(rid in all_rids,"Frame/leaf RID absent from editor exclusion list")
		for x in [.3,-1.5,1.5]:
			check(ray(at,Vector3(x,-.25,0),all_rids).is_empty(),"Excluding a selected door must ignore leaf and frame rays")
		for x in [.3,-1.5,1.5]:
			var probe=world.store.make("pillar",Transform3D(at.basis,at*Vector3(x,-.25,0)))
			check(not world.clear_placement([probe],[]),"Placement must see the live frame and leaf colliders")
			check(world.clear_placement([probe],[record.id]),"Placement excluding selected door must ignore all its colliders")
		for x in [.3,-1.5,1.5]:
			aim_at(at,Vector3(x,-.25,0))
			check(world.ray_pick().get("id",0)==record.id,"Editor pick must identify frame/leaf as its door")
			check(world.ray_pick([record.id]).is_empty(),"Editor ray exclusions must include frame and every leaf")
		# Fully opened leaves must no longer leave a closed-door ghost collider.
		node.restore_state(1.0,true);node.set_physics_process(false)
	await physics_frame;await physics_frame
	for record in records:
		var at=Store.pose(record)
		check(ray(at,Vector3(.3,-.25,0)).is_empty(),"Open aperture retains a ghost collider: "+record.kind)
		check(not ray(at,Vector3(1.5,-.25,0)).is_empty(),"Opening must retain the stationary frame")
		# Lay the pillar length through the aperture, below the fixed lintel.
		var probe_basis=Basis(at.basis.x,at.basis.z,-at.basis.y)
		var probe=world.store.make("pillar",Transform3D(probe_basis,at*Vector3(.3,-.25,0)))
		check(world.clear_placement([probe],[]),"Open doorway must accept placement without a closed ghost shape")
	# Recolour and move existing authored records while doors are partly open.
	var ids={}
	for record in records:
		var node: Node3D=world.doors[record.id];ids[record.id]=node.get_instance_id()
		node.restore_state(.43,true);node.set_physics_process(false)
		record.finish=4
		var at=Store.pose(record);at.origin+=at.basis.y*3
		Store.set_pose(record,at)
	sync_residents(point+pose.basis.z*5)
	for record in records:
		var node: Node3D=world.doors[record.id]
		check(node.get_instance_id()==ids[record.id],"Recolour/move unnecessarily recreates a moving door")
		check(is_equal_approx(node.open_amount,.43) and node.target_open,"Recolour/move loses open state")
		check(node.base_material==world.materials[4] and near_pose(node.transform,Store.pose(record)),"Recolour/move must update the existing node material and pose")
	# Hiding selected originals must disable all physics and remember their state.
	world.hidden_ids=records.map(func(record):return record.id)
	world.update_visuals(arena.camera.global_position);world.update_collision(arena.camera.global_position)
	await physics_frame;await physics_frame
	for record in records:
		var at=Store.pose(record)
		for x in [-1.5,-.5,.5,1.5]:check(ray(at,Vector3(x,-.25,0)).is_empty(),"Hidden editor original still has a frame/leaf collider")
	world.hidden_ids=[];sync_residents(point+pose.basis.z*5)
	for record in records:
		var node: Node3D=world.doors[record.id]
		check(is_equal_approx(node.open_amount,.43) and node.target_open,"Restoring hidden originals must retain amount and target")
	# The real floating-origin traversal shifts hierarchy roots exactly once.
	var before={}
	for record in records:before[record.id]=world.doors[record.id].global_transform
	var shift=Vector3(4096,64,256)
	# An authored identity pose must still move as one hierarchy root.
	var identity_record=world.store.make("door_hinged",Transform3D.IDENTITY)
	world.store.records.append(identity_record)
	var identity_door=world.ensure_door(identity_record);identity_door.transform=Transform3D.IDENTITY
	identity_door.restore_state(.5,true);identity_door.set_physics_process(false)
	world.set_meta("weapon_geometry",{"revision":world.store.revision,"parts":{}})
	var rebasing=FloatingOrigin.new();rebasing.arena=arena;rebasing.rebase(shift);rebasing.free()
	check(not world.has_meta("weapon_geometry"),"Rebase must invalidate cached local weapon geometry")
	check(identity_door.global_position.is_equal_approx(-shift),"Identity-pose door must rebase as one hierarchy root")
	check(near_pose(identity_door.transform,Store.pose(identity_record)),"Identity-pose door must retain its authored pose after rebasing")
	world.store.erase([identity_record.id]);world.retire_door(identity_record.id,false)
	for record in records:
		var expected: Transform3D=before[record.id];expected.origin-=shift
		check(near_pose(world.doors[record.id].global_transform,expected),"Origin traversal shifts a door hierarchy more than once")
		check(near_pose(world.doors[record.id].transform,Store.pose(record)),"Rebased door diverges from its authored ring pose")
	var local_camera=arena.camera.global_position
	sync_residents(local_camera)
	for record in records:
		var expected: Transform3D=before[record.id];expected.origin-=shift
		var node: Node3D=world.doors[record.id]
		check(near_pose(node.global_transform,expected) and is_equal_approx(node.open_amount,.43),"Door jumps or loses state when resynchronizing after rebase")
	# Leave render/collision radius, then return. Runtime state survives residency.
	var resident_point=Store.pose(records[0]).origin
	var distant=resident_point+Vector3(0,0,1500)
	arena.vehicle_kit.car.global_position=distant;sync_residents(distant)
	check(world.doors.is_empty(),"Distant doors must release runtime nodes and colliders")
	for record in records:check(world.door_states.has(record.id),"Retirement must remember runtime state")
	await physics_frame;await physics_frame
	for record in records:check(ray(Store.pose(record),Vector3(1.5,-.25,0)).is_empty(),"Retired door leaves physical ghosts")
	arena.vehicle_kit.car.global_position=resident_point;sync_residents(resident_point)
	for record in records:
		var node: Node3D=world.doors[record.id]
		check(node.get_instance_id()!=ids[record.id] and is_equal_approx(node.open_amount,.43) and node.target_open,"Recreated resident door loses transient runtime state")
	# A thin wall phased into the virtual aperture still blocks interaction.
	world.set_physics_process(false);arena.ready_to_play=true;arena.editor.opened=false
	arena.on_foot=Foot.new();arena.add_child(arena.on_foot);arena.on_foot.collision_layer=0
	var target_pose=Store.pose(records[0])
	arena.camera.global_transform=Transform3D(target_pose.basis,target_pose*Vector3(0,0,2.7))
	check(world.aimed_door()==world.doors[records[0].id],"An unobstructed open aperture must remain usable")
	var blocker=StaticBody3D.new();blocker.collision_layer=2;blocker.collision_mask=0;arena.add_child(blocker)
	var blocking_shape=CollisionShape3D.new();var thin_box=BoxShape3D.new();thin_box.size=Vector3(1,2,.03)
	blocking_shape.shape=thin_box;blocker.add_child(blocking_shape)
	blocker.global_transform=Transform3D(target_pose.basis,target_pose*Vector3(0,0,.12))
	await physics_frame;await physics_frame
	check(world.aimed_door()==null,"Interaction must not pass through a thin wall overlapping the aperture")
	blocker.global_transform=Transform3D(target_pose.basis,target_pose*Vector3(0,0,1.0))
	await physics_frame;await physics_frame
	check(world.aimed_door()==null,"Interaction must not pass through a wall in front of the door")
	blocker.free();await physics_frame;await physics_frame
	check(world.aimed_door()==world.doors[records[0].id],"Removing the obstruction must restore interaction")
	var removed_ids=records.map(func(record):return record.id)
	world.store.erase(removed_ids);sync_residents(resident_point)
	check(world.doors.is_empty() and world.door_states.is_empty(),"Deleting authored doors must remove nodes and remembered state")
	await physics_frame;await physics_frame
	for record in records:check(ray(Store.pose(record),Vector3(1.5,-.25,0)).is_empty(),"Deleted door leaves a physical ghost")
	arena.free();Ring.reset_origin()
	if failures.is_empty():print("FORGE_DOOR_WORLD_PASS: streamer residency, dynamic-only meshes/collision, open apertures, editor exclusions, material/pose state, hidden/cull/delete cleanup, floating origin")
	else:print("FORGE_DOOR_WORLD_FAIL: ",failures)
	quit(0 if failures.is_empty() else 1)
