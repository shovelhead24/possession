extends SceneTree
## Pure helper fixture: no source assets, save paths or full landscape scene.
const Mix=preload("res://world/wilderness_forest_mix.gd")
const Definitions=preload("res://world/wilderness_tree_variants.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
class Arena extends Node3D:
	var showcase_edits: Node
	var ready_to_play=false
class Manager extends Node:
	var arena: Node3D
	var wind_variants: Array=[]
	var tree_batches: Array=[]
var failed=false
var source_transforms=[]
var source_colors=[]
var source_custom=[]
func _initialize():run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message)
func source_index(draw: MultiMeshInstance3D, index: int) -> int:
	return roundi(draw.multimesh.get_instance_custom_data(index).r*99)
func verify_cluster(cluster: Dictionary, manager: Node, masked: Array=[]) -> Dictionary:
	var assignments={};var count=0
	check(cluster.nodes.size()>0 and cluster.nodes.size()<=2,"One source forest patch exceeded two model batches")
	check(manager.tree_batches.size()==cluster.nodes.size(),"Manager tree batches no longer match the mixed nodes")
	for draw in cluster.nodes:
		var variant=int(draw.get_meta("tree_variant"));var mm: MultiMesh=draw.multimesh
		check(draw.transform==cluster.transform and mm.use_colors and mm.use_custom_data,"Mixed forest lost node pose or instance channels")
		check(mm.mesh==manager.wind_variants[variant][3],"Mixed batch does not use its declared model")
		check(draw.get_meta("forest_shared_body")==cluster.body and draw.get_meta("forest_bounds")==cluster.bounds,"Mixed batch lost shared collider/bounds metadata")
		for i in mm.instance_count:
			var id=source_index(draw,i);count+=1
			check(not assignments.has(id) and id>=0 and id<100,"Tree was lost/duplicated during rebucketing")
			assignments[id]=variant
			var expected: Transform3D=source_transforms[id];var actual=mm.get_instance_transform(i)
			check(actual.origin==expected.origin,"Tree root moved during rebucketing")
			if id in masked:check(actual.basis.x.length_squared()==0 and actual.basis.y.length_squared()==0 and actual.basis.z.length_squared()==0,"Edited tree visual was not cleared")
			else:check(actual==expected,"Tree rotation or nonuniform scale changed during rebucketing")
			check(mm.get_instance_color(i).is_equal_approx(source_colors[id]) and mm.get_instance_custom_data(i).is_equal_approx(source_custom[id]),"Tree color/custom data changed")
	check(count==100 and assignments.size()==100,"Mixed forest instance count changed")
	return assignments
func disabled_shapes(body: StaticBody3D) -> int:
	var count=0
	for shape in body.get_children():
		if shape is CollisionShape3D and shape.disabled:count+=1
	return count
func run():
	Ring.reset_origin()
	var arena=Arena.new();root.add_child(arena)
	var manager=Manager.new();manager.arena=arena;arena.add_child(manager)
	for variant in 10:
		var mesh=BoxMesh.new();mesh.size=Vector3(.8,1.5+variant*.1,1)
		manager.wind_variants.append([mesh,mesh,mesh,mesh,mesh])
	var mix=Mix.new();manager.add_child(mix);mix.manager=manager;check(mix.distribution.configure(Definitions.DEFINITIONS),"Distribution configuration failed")
	mix.distribution.set_secondary_mix(true)
	var site=Node3D.new();arena.add_child(site)
	var p=Ring.point(100000,300,8000);site.transform=Transform3D(Ring.tangent_basis(p,.4),p)
	# Unrelated grass still uses the ordinary adjacent-body convention.
	var grass=MultiMeshInstance3D.new();var grass_mm=MultiMesh.new();grass_mm.transform_format=MultiMesh.TRANSFORM_3D;grass_mm.mesh=BoxMesh.new();grass_mm.instance_count=1;grass.multimesh=grass_mm;site.add_child(grass)
	var grass_body=StaticBody3D.new();grass_body.collision_layer=2;site.add_child(grass_body)
	var source=MultiMeshInstance3D.new();site.add_child(source)
	source.transform=Transform3D(Basis(Vector3.UP,.31).scaled(Vector3(1.1,.9,1.3)),Vector3(17,2,-9))
	var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true;mm.mesh=BoxMesh.new();mm.instance_count=100;source.multimesh=mm
	var body=StaticBody3D.new();body.collision_layer=2;site.add_child(body)
	var shape_ids=[]
	for i in 100:
		var basis=Basis(Vector3.UP,i*.73).scaled(Vector3(.7+(i%7)*.1,2+(i%11)*.2,.8+(i%5)*.1))
		var pose=Transform3D(basis,Vector3((i%10)*8,(i%3)*.15,floori(i/10.0)*8))
		mm.set_instance_transform(i,pose);mm.set_instance_color(i,Color(.2+i*.003,.4,.6,1));mm.set_instance_custom_data(i,Color(i/99.0,.25,.5,1))
		source_transforms.append(pose);source_colors.append(mm.get_instance_color(i));source_custom.append(mm.get_instance_custom_data(i))
		var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=Vector3(.25,2,.25);collision.shape=shape
		collision.position=source.transform*(pose.origin+Vector3(0,1,0));body.add_child(collision);shape_ids.append(collision.get_instance_id())
	check(mm.get_instance_transform(99).origin==source_transforms[99].origin and mm.get_instance_custom_data(99).r>.99,"Fixture requires an active renderer: headless dummy storage does not retain MultiMesh buffers")
	if failed:arena.queue_free();await process_frame;quit(1);return
	await RenderingServer.frame_post_draw
	mix.register_source(source,0)
	await process_frame
	check(not is_instance_valid(source),"Original forest draw was not replaced")
	check(mix.tree_clusters.size()==1 and body.has_meta("forest_owned_body") and body.get_child_count()==100,"Shared tree colliders were replaced or duplicated")
	var cluster: Dictionary=mix.tree_clusters[0];var points=cluster.points.duplicate();var initial=verify_cluster(cluster,manager)
	check(cluster.nodes.size()==2,"Chosen default fixture did not exercise both fixed variants")
	for point in cluster.points:check(cluster.bounds.has_point(point),"Shared bounds omit a tree root")
	var backend=Edits.new();arena.showcase_edits=backend;arena.add_child(backend);backend.arena=arena;backend.set_process(false)
	backend.sites=[{"info":{"arc":cluster.center.x,"lateral":cluster.center.y},"node":site,"scatter":backend.collect_scatter(site)}]
	var scatter: Array=backend.sites[0].scatter
	# Trunk collision has its own entry so even a fully rare cluster keeps its body.
	var expected=cluster.nodes.duplicate()
	expected.append(grass)
	var body_only=0
	for record in scatter:
		if record.visual==null:body_only+=1
		else:
			check(expected.has(record.visual),"SDF collector returned a duplicate or unexpected draw")
			expected.erase(record.visual)
		if record.visual==grass:check(record.body==grass_body,"SDF scatter lost the unrelated adjacent grass body")
		else:check(record.body==body and record.bounds==cluster.bounds,"SDF collector failed to resolve the explicit shared body")
	check(expected.is_empty() and body_only==1,"Expected every visual and one independent trunk body")
	var targets=[]
	for draw in cluster.nodes:targets.append(source_index(draw,0))
	for id in targets:backend.cuts.append({"kind":"hill","x":points[id].x,"y":300.0,"z":points[id].y,"radius":.3,"strength":1.0})
	backend.update_vegetation()
	await process_frame
	verify_cluster(cluster,manager,targets)
	check(backend.hidden_instances.size()==2 and backend.hidden_shapes.size()==2 and disabled_shapes(body)==2,"SDF edits did not clear both model visuals and shared trunk shapes")
	mix.distribution.set_weights([0,0,0,0,100,0,0,0,0,0]);check(mix.apply_distribution(),"One-model rebucket failed")
	await process_frame
	check(cluster.nodes.size()==1 and int(cluster.nodes[0].get_meta("tree_variant"))==4,"Zero weights did not reduce the patch to one model batch")
	verify_cluster(cluster,manager,targets)
	check(disabled_shapes(body)==2 and backend.hidden_instances.size()==2 and backend.hidden_shapes.size()==2,"Rebucket lost or duplicated vegetation masks")
	for i in 100:check(body.get_child(i).get_instance_id()==shape_ids[i],"Rebucket recreated existing tree collider shapes")
	# Cached authored coordinates/IDs survive a Cartesian origin rebase.
	var shift=site.position.round();Ring.origin_x+=shift.x;Ring.origin_y+=shift.y;Ring.origin_z+=shift.z;site.position-=shift
	mix.distribution.reset_defaults();mix.distribution.set_secondary_mix(true);check(mix.apply_distribution(),"Rebased opt-in secondary rebucket failed")
	await process_frame
	check(cluster.points==points and verify_cluster(cluster,manager,targets)==initial,"Rebase changed tree IDs or weighted assignments")
	for draw in cluster.nodes:
		for i in draw.multimesh.instance_count:
			var id=source_index(draw,i);var coord=Ring.coordinates(draw.to_global(draw.multimesh.get_instance_transform(i).origin))
			check(Vector2(coord.x,coord.z).distance_to(points[id])<.05,"Rebased world tree root no longer matches its authored point")
	check(disabled_shapes(body)==2,"Rebased SDF mask lost shared collision shapes")
	backend.cuts.clear();backend.update_vegetation();verify_cluster(cluster,manager)
	check(disabled_shapes(body)==0 and backend.hidden_instances.is_empty() and backend.hidden_shapes.is_empty(),"Clearing edits did not restore all visuals and collider shapes")
	mix.distribution.set_secondary_mix(false);check(mix.apply_distribution(),"Primary-only weighted rebucket failed")
	await process_frame
	verify_cluster(cluster,manager)
	check(cluster.nodes.size()==1 and int(cluster.nodes[0].get_meta("tree_variant"))==mix.distribution.pair_for_cluster(cluster.center,9102026).x,"Default-off weighted groves did not retain exactly one primary model batch")
	await RenderingServer.frame_post_draw
	arena.queue_free();await process_frame;await RenderingServer.frame_post_draw;await process_frame;Ring.reset_origin()
	if failed:quit(1);return
	print("WILDERNESS_FOREST_BATCHING_PASS 100 exact roots/rotations/scales/channels; <=2 batches; shared SDF bodies/bounds; one-model weights; rebase; vegetation clear/rebucket/restore")
	quit()
