extends SceneTree
## Real projectile regression against a copied instance of the accepted showcase.
## No player terrain, tree, actor, or construction files are opened or written.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Grenade=preload("res://world/terrain_grenade.gd")
const Rocket=preload("res://world/explosive_rocket.gd")

class ShowcaseFixture extends Node:
	var sites: Array=[]
	var instances: Array=[]

class DestructionFixture extends RefCounted:
	var save_path=""
	func valid_features(features: Array) -> bool:
		var recipe=preload("res://world/sdf_recipe.gd")
		return recipe.validate(recipe.document(features))

class ArenaFixture extends Node3D:
	var showcases: Node
	var showcase_edits: Node
	var destruction: RefCounted
	var aliens: Node
	var ready_to_play=true
	func request_crater(point: Vector3, radius: float) -> bool:
		return showcase_edits.request_crater(point,radius)

class WeaponFixture extends Node:
	var arena: Node3D
	var last_hit={}
	var notice=""
	var notice_time=0.0
	func trace_segment(start: Vector3, end: Vector3) -> Dictionary:
		return arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,7))

func _initialize():
	create_timer(120).timeout.connect(func():push_error("SHOWCASE_EXPLOSIVES_TIMEOUT");quit(1))
	run.call_deferred()

func probe(arena: Node3D, point: Vector3) -> Dictionary:
	var up=Ring.up_at(point)
	return arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+up*20,point-up*20,1))

func wait_for_cut(edits: Node, count: int):
	var deadline=Time.get_ticks_msec()+30000
	while (edits.completed<count or edits.busy()) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(edits.completed>=count and not edits.busy(),"Showcase crater did not finish")
	await physics_frame
	await physics_frame

func wait_for_idle(edits: Node):
	var deadline=Time.get_ticks_msec()+30000
	while edits.busy() and Time.get_ticks_msec()<deadline:await process_frame
	assert(not edits.busy(),"Showcase terrain did not finish updating")
	await physics_frame;await physics_frame

func run():
	Ring.reset_origin()
	var site: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
	var arena=ArenaFixture.new();root.add_child(arena)
	arena.destruction=DestructionFixture.new()
	arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/showcase-explosives-"+str(Time.get_ticks_usec())+".json")
	arena.showcases=ShowcaseFixture.new();arena.add_child(arena.showcases)
	arena.showcases.sites=[site]
	var showcase=(load("res://assets/showcases/"+site.id+".scn") as PackedScene).instantiate()
	arena.add_child(showcase);showcase.position=Ring.point(site.arc,site.base,site.lateral)
	arena.showcases.instances=[showcase]
	var backend=load("res://world/showcase_sdf_edits.gd")
	assert(backend!=null,"Showcase editing backend is missing")
	arena.showcase_edits=backend.new();arena.add_child(arena.showcase_edits);arena.showcase_edits.setup(arena)
	var weapon=WeaponFixture.new();weapon.arena=arena;arena.add_child(weapon)
	await physics_frame;await physics_frame
	var estimate=Ring.point(site.arc+site.landing[0]+5,site.base+site.landing[1],site.lateral+site.landing[2]+5)
	var before=probe(arena,estimate);assert(not before.is_empty(),"Showcase ground collision missing")
	var initial_grenade_position: Vector3=before.position
	var changed_chunk: Dictionary={}
	var coord=Ring.coordinates(estimate)
	for chunk in arena.showcase_edits.sites[0].chunks:
		if chunk.bounds.has_point(Vector2(coord.x,coord.z)):changed_chunk=chunk;break
	assert(not changed_chunk.is_empty())
	var initial_mesh: Mesh=changed_chunk.visual.mesh
	var up=Ring.up_at(before.position)
	var grenade=Grenade.new();grenade.arena=arena;grenade.radial_gravity=true;arena.add_child(grenade)
	grenade.global_position=before.position+up*.13;grenade.remaining=.01;grenade.resting=true
	await wait_for_cut(arena.showcase_edits,1)
	var after=probe(arena,estimate);assert(not after.is_empty(),"Grenade removed collision floor")
	var grenade_depth=(before.position-after.position).dot(up)
	assert(grenade_depth>.1,"Grenade crater did not visibly lower collision")
	assert(changed_chunk.visual.mesh!=initial_mesh,"Grenade crater did not update the visible terrain")
	assert(changed_chunk.shape.shape.get_faces()==changed_chunk.visual.mesh.get_faces(),"Visual and collision crater geometry differ")
	var rocket_point=estimate+Vector3.RIGHT*30
	before=probe(arena,rocket_point);assert(not before.is_empty())
	var initial_rocket_position: Vector3=before.position
	up=Ring.up_at(before.position)
	var rocket=Rocket.new();rocket.weapon=weapon;rocket.velocity=-up*Rocket.SPEED;rocket.origin=before.position+up*4
	arena.add_child(rocket);rocket.global_position=rocket.origin
	await wait_for_cut(arena.showcase_edits,2)
	after=probe(arena,rocket_point);assert(not after.is_empty(),"Rocket removed collision floor")
	var rocket_depth=(before.position-after.position).dot(up)
	assert(rocket_depth>.1,"Rocket crater did not visibly lower collision")
	arena.showcase_edits.undo();await wait_for_idle(arena.showcase_edits)
	var undone=probe(arena,rocket_point);assert(not undone.is_empty())
	assert(undone.position.distance_to(initial_rocket_position)<.05,"Undo did not restore the rocket crater")
	arena.showcase_edits.redo();await wait_for_cut(arena.showcase_edits,2)
	var redone=probe(arena,rocket_point);assert(not redone.is_empty())
	assert(absf((initial_rocket_position-redone.position).dot(up)-rocket_depth)<.05,"Redo did not restore the rocket crater")
	assert(arena.showcase_edits.save_edits(),"Could not save isolated showcase edits")
	assert(arena.showcase_edits.replace_features([]))
	await wait_for_idle(arena.showcase_edits)
	var restored=probe(arena,estimate);assert(not restored.is_empty())
	assert(restored.position.distance_to(initial_grenade_position)<.05,"Clearing edits did not restore the accepted terrain")
	assert(arena.showcase_edits.load_edits())
	await wait_for_cut(arena.showcase_edits,2)
	var reloaded=probe(arena,estimate);assert(not reloaded.is_empty())
	assert(absf((initial_grenade_position-reloaded.position).dot(Ring.up_at(initial_grenade_position))-grenade_depth)<.05,"Saved grenade crater did not reload")
	# Simulate a floating-origin shift and blast directly across a 600 m chunk edge.
	var shift=Vector3(10000,0,9000)
	Ring.origin_x+=shift.x;Ring.origin_y+=shift.y;Ring.origin_z+=shift.z
	showcase.position-=shift;estimate-=shift;initial_grenade_position-=shift
	await physics_frame;await physics_frame
	var shifted=probe(arena,estimate);assert(not shifted.is_empty())
	assert(absf((initial_grenade_position-shifted.position).dot(Ring.up_at(initial_grenade_position))-grenade_depth)<.05,"Rebase moved the existing crater collision")
	var seam_arc=float(site.arc)+600.0;var seam_lateral=float(site.lateral)+float(site.landing[2])
	var seam_height: float=arena.showcase_edits.sites[0].source.surface_height(Vector2(seam_arc,seam_lateral))
	var seam=Ring.point(seam_arc,seam_height,seam_lateral)
	var seam_before=probe(arena,seam);assert(not seam_before.is_empty(),"Original chunk-edge collision missing")
	up=Ring.up_at(seam_before.position)
	grenade=Grenade.new();grenade.arena=arena;grenade.radial_gravity=true;arena.add_child(grenade)
	grenade.global_position=seam_before.position+up*.13;grenade.remaining=.01;grenade.resting=true
	await wait_for_cut(arena.showcase_edits,3)
	var seam_after=probe(arena,seam);assert(not seam_after.is_empty(),"Chunk-edge crater lost collision")
	assert((seam_before.position-seam_after.position).dot(up)>.1,"Rebased grenade did not create a crater at the chunk seam")
	for side in [-.1,.1]:assert(not probe(arena,seam+Ring.spinward_at(seam)*side).is_empty(),"Chunk seam opened after rebased crater")
	print("SHOWCASE_EXPLOSIVES_PASS grenade_depth=",grenade_depth," rocket_depth=",rocket_depth," geometry, undo/redo, save/reload and rebased chunk seam")
	quit()
