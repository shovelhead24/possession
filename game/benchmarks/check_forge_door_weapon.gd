extends SceneTree
const Obstruction=preload("res://world/weapon_obstruction.gd")
const Forge=preload("res://world/forge_world.gd")
const Weapons=preload("res://world/rebuild_weapons.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const Store=preload("res://world/forge_store.gd")
class Arena extends Node3D:
	var forge: Node3D
	var painted_trees: Node
	var on_foot: CharacterBody3D
func _initialize():
	create_timer(30).timeout.connect(func():push_error("DOOR_WEAPON_TIMEOUT");quit(1))
	run.call_deferred()
func check(value: bool, message: String):
	if not value:push_error(message);quit(1)
func segment(arena: Node3D, pose: Transform3D, x: float=0.0) -> Dictionary:
	return Obstruction.cast(arena,pose*Vector3(x,-.4,-4),pose*Vector3(x,-.4,4))
func hinged_edge(arena: Node3D, pose: Transform3D) -> Dictionary:
	# This endpoint is outside the closed frame's sphere but inside its swing arc.
	return Obstruction.cast(arena,pose*Vector3(-.97,-1.35,4),pose*Vector3(-.97,-1.35,1.90))
func settle():
	await physics_frame;await physics_frame
func scenario(kind: String, rotated: bool):
	Ring.reset_origin()
	var arena=Arena.new();root.add_child(arena)
	arena.on_foot=CharacterBody3D.new();arena.add_child(arena.on_foot);arena.on_foot.position=Vector3(20,20,20)
	arena.forge=Forge.new();arena.add_child(arena.forge);arena.forge.set_physics_process(false)
	var forge=arena.forge
	var material=StandardMaterial3D.new();forge.materials.append(material)
	var point=Ring.point(100000,300,8000) if rotated else Vector3.ZERO
	var pose=Transform3D(Ring.tangent_basis(point,.6),point) if rotated else Transform3D.IDENTITY
	var record=forge.store.make(kind,pose);forge.store.records=[record];forge.store.revision+=1;forge.reindex()
	var door=forge.ensure_door(record);door.set_collision_enabled(true)
	var weapon=Weapons.new();weapon.arena=arena;arena.add_child(weapon);weapon.set_process(false);weapon.set_physics_process(false)
	await settle()
	check(not segment(arena,pose).is_empty(),"Closed door failed analytic shot test")
	check(not weapon.trace_segment(pose*Vector3(0,-.4,-4),pose*Vector3(0,-.4,4)).is_empty(),"Closed door failed weapon/projectile trace")
	# Reuse the already populated cache without editing the layout revision.
	var revision=forge.store.revision;door.restore_state(1,true);await settle()
	check(forge.store.revision==revision,"Opening changed the authored layout")
	check(segment(arena,pose).is_empty(),"Open door retained cached closed leaves")
	check(weapon.trace_segment(pose*Vector3(0,-.4,-4),pose*Vector3(0,-.4,4)).is_empty(),"Weapon/projectile cannot cross the open aperture")
	check(not segment(arena,pose,1.5).is_empty(),"Open door lost its frame obstruction")
	if kind=="door_hinged":check(not hinged_edge(arena,pose).is_empty(),"Open hinge leaf lost its swing-arc obstruction")
	door.restore_state(.5,true);await settle()
	var x=.75 if kind=="door_sliding" else 0.0
	var resident=segment(arena,pose,x);check(not resident.is_empty(),"Partially open live leaf missed")
	forge.retire_door(record.id);await settle()
	var remembered=segment(arena,pose,x)
	check(not remembered.is_empty() and remembered.position.distance_to(resident.position)<.04,"Unloaded door does not retain its partial leaf pose")
	forge.door_states[record.id]=[1.0,true]
	check(segment(arena,pose).is_empty(),"Unloaded open door blocks its aperture")
	if kind=="door_hinged":check(not hinged_edge(arena,pose).is_empty(),"Unloaded open hinge leaf missed")
	forge.hidden_ids=[record.id]
	check(segment(arena,pose,1.5).is_empty(),"Hidden editor original still blocks shots")
	forge.hidden_ids=[];forge.door_states.clear()
	check(not segment(arena,pose).is_empty(),"Unseen door must default closed")
	if rotated:
		var shift=pose.origin.round();Ring.origin_x+=shift.x;Ring.origin_y+=shift.y;Ring.origin_z+=shift.z
		forge.origin_shifted(shift);pose=Store.pose(record)
		check(not segment(arena,pose).is_empty(),"Rebased cached door was left in the old frame")
	print("DOOR_WEAPON_CASE_PASS ",kind," rotated=",rotated)
	arena.free();await physics_frame
func run():
	for kind in ["door_sliding","door_hinged"]:
		for rotated in [false,true]:await scenario(kind,rotated)
	Ring.reset_origin()
	print("FORGE_DOOR_WEAPON_PASS live/remembered/default leaves, frame, hinge arc, projectile trace, hidden originals, ring origin shift")
	quit()
