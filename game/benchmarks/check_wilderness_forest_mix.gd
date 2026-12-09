extends SceneTree
## Full-scene regression. Requires four copied layouts in forest-mix-review.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Definitions=preload("res://world/wilderness_tree_variants.gd")
const Policy=preload("res://world/wilderness_tree_distribution.gd")
var arena: Node3D
var mix: Node
var output: String
var metrics={}
var failed=false

func guard(condition: bool,message := "Forest regression failed") -> bool:
	if not condition and not failed:
		failed=true;push_error(message);quit(1)
	return condition

func _initialize():
	create_timer(600).timeout.connect(func():push_error("WILDERNESS_FOREST_MIX_TIMEOUT");quit(1))
	run.call_deferred()

func capture(name: String):
	await RenderingServer.frame_post_draw
	guard(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK)

func settle_edits():
	while arena.showcase_edits.busy():await process_frame
	await physics_frame;await physics_frame

func mesh_key(mesh: Mesh) -> String:
	var context=HashingContext.new();context.start(HashingContext.HASH_SHA256)
	for surface in mesh.get_surface_count():
		var arrays=mesh.surface_get_arrays(surface)
		context.update(var_to_bytes(arrays[Mesh.ARRAY_VERTEX]));context.update(var_to_bytes(arrays[Mesh.ARRAY_TEX_UV]))
	return context.finish().hex_encode()

func apply_weights(values: Array):
	for i in values.size():mix.weight_controls[i].value=values[i]
	guard(mix.apply_controls(),"Could not apply forest weights")
	arena.showcases.refresh=0;arena.showcases._process(1.0)
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw

func one_weight(index: int) -> Array:
	var result=[];result.resize(10);result.fill(0.0);result[index]=100.0;return result

func check_clusters(only_variant := -1) -> Dictionary:
	var hidden={}
	for entry in arena.showcase_edits.hidden_instances:hidden[str(entry.node.get_instance_id())+"/"+str(entry.index)]=entry.transform
	var total=0;var batches=0;var variants={};var yaw_bins={}
	for cluster in mix.tree_clusters:
		guard(cluster.nodes.size()>=1 and cluster.nodes.size()<=2,"Forest exceeded two batches per original patch")
		guard(is_instance_valid(cluster.body) and cluster.body.get_child_count()==cluster.transforms.size(),"Original trunk body changed")
		var expected={}
		for pose in cluster.transforms:expected[str(pose.origin)]=pose
		var seen={}
		for node in cluster.nodes:
			batches+=1;var species: int=node.get_meta("tree_variant");variants[species]=true
			if only_variant>=0:guard(species==only_variant,"A zero-weight tree variant was selected")
			guard(node.get_meta("forest_shared_body")==cluster.body)
			guard(node.get_meta("forest_bounds")==cluster.bounds)
			for index in node.multimesh.instance_count:
				var pose: Transform3D=hidden.get(str(node.get_instance_id())+"/"+str(index),node.multimesh.get_instance_transform(index))
				var key=str(pose.origin)
				guard(expected.has(key) and not seen.has(key) and pose==expected[key],"Reweighting changed a tree root, yaw, scale or count")
				seen[key]=true;total+=1
				var world=node.global_transform*pose
				var yaw=Ring.tangent_yaw(world.origin,-world.basis.z.normalized())
				yaw_bins[floori(fposmod(yaw,TAU)/TAU*8)]=true
		guard(seen.size()==cluster.transforms.size())
	guard(batches<=mix.tree_clusters.size()*2 and yaw_bins.size()==8)
	var source_total=0
	for site in arena.showcases.sites:source_total+=int(site.tree_count)
	guard(total==source_total,"Accepted showcase tree population changed")
	return {"trees":total,"clusters":mix.tree_clusters.size(),"batches":batches,"variants":variants.size(),"yaw_bins":yaw_bins.size()}

func check_masks():
	var edit=arena.showcase_edits
	for cluster in mix.tree_clusters:
		for node in cluster.nodes:
			for index in node.multimesh.instance_count:
				var pose=node.multimesh.get_instance_transform(index)
				var coordinate=Ring.coordinates(node.to_global(pose.origin))
				guard((absf(pose.basis.determinant())<.000001)==edit.affects_point(edit.cuts,coordinate),"Crater tree mask changed during rebucketing")

func terrain(point: Vector3) -> Dictionary:
	var up=Ring.up_at(point)
	return arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+up*100,point-up*150,1))

func target_tree() -> Dictionary:
	var nearest=INF;var result={}
	for cluster in mix.tree_clusters:
		if cluster.site!=0:continue
		for index in cluster.transforms.size():
			var pose: Transform3D=cluster.transforms[index]
			var point: Vector3=cluster.parent.to_global(cluster.transform*pose.origin)
			var distance=point.distance_squared_to(arena.on_foot.global_position)
			if distance>=nearest or arena.showcase_edits.affects_point(arena.showcase_edits.cuts,Ring.coordinates(point)):continue
			if not arena.streamer.ready_at(point) or terrain(point).is_empty():continue
			nearest=distance;result={"cluster":cluster,"index":index,"point":point,"shape":cluster.body.get_child(index)}
	guard(not result.is_empty(),"No clear resident baked tree for crater regression")
	return result

func measure(label: String):
	for frame in 24:await process_frame
	var times=[];var draws=0.0;var primitives=0.0;var previous=Time.get_ticks_usec()
	for frame in 80:
		await process_frame
		var now=Time.get_ticks_usec();times.append((now-previous)/1000.0);previous=now
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	times.sort();var lod_counts=[0,0,0,0,0]
	for entry in arena.showcases.tree_batches:lod_counts[entry.lod]+=1
	metrics[label]={"frames":80,"median_ms":times[40],"p95_ms":times[76],"mean_draw_calls":draws/80,"mean_primitives":primitives/80,"lod_batch_counts":lod_counts,"population":check_clusters()}
	print("FOREST_FIXED_VIEW ",label," ",JSON.stringify(metrics[label]))

func check_paint():
	var painter=arena.painted_trees;var original=painter.store.signature();var count=painter.store.records.size()
	var point=arena.on_foot.global_position+Ring.tangent_basis(arena.on_foot.global_position,0).x*12
	var hit=terrain(point);guard(not hit.is_empty())
	guard(painter.begin_paint(hit.position,{"radius":8.0,"density":12.0,"height":9.0,"species":-1,"erase":false}))
	painter.release()
	while painter.busy():await physics_frame
	guard(painter.store.records.size()>count,"Mixed painting produced no trees on loaded showcase ground")
	var added={}
	for record in painter.store.records:
		if record.id>=painter.store.next_id-(painter.store.records.size()-count):
			guard(record.species==Definitions.DEFINITIONS[9].id,"Mixed paint ignored the current single-variant weight")
			added[record.id]=true
	guard(painter.store.save())
	var loaded=painter.Store.new();loaded.path=painter.store.path;loaded.base=painter.store.base
	guard(loaded.load_saved(painter.names,true) and loaded.signature()==painter.store.signature(),"New tree IDs did not round trip")
	guard(painter.begin_paint(hit.position,{"radius":8.0,"density":12.0,"height":9.0,"species":-1,"erase":true}))
	painter.release()
	while painter.busy():await physics_frame
	for record in painter.store.records:guard(not added.has(record.id),"Erase left newly painted trees behind")
	painter.undo_paint();painter.undo_paint()
	guard(painter.store.signature()==original,"Paint/erase undo changed legacy tree records")
	guard(painter.store.save())
	print("FOREST_PAINT_PASS added=",added.size()," weighted_new_id=true erase=true undo_legacy=true save_reload=true")

func run():
	root.size=Vector2i(1366,768);Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	for path in [arena.destruction.save_path,arena.painted_trees.store.path,arena.forge.store.path,arena.actors.store.path]:
		guard("sky-test" in path and "forest-mix-review" in path,"Four isolated forest-mix-review layouts required")
	output=arena.painted_trees.store.path.get_base_dir()
	guard("Ten" in arena.loading.brief.changes or "ten" in arena.loading.brief.changes or "10" in arena.loading.brief.changes)
	await capture("forest-briefing")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	await settle_edits()
	arena.floating_origin.enabled=false;arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false)
	await physics_frame;await physics_frame
	arena.ai_debug.enabled=false;arena.weapons.presentation_enabled=false;arena.hud.hide()
	mix=arena.showcases.forest_mix
	guard(mix and mix.distribution.path==arena.painted_trees.store.path+".tree-variants.json")
	guard(arena.trees.names.size()==10 and arena.painted_trees.variant_distribution==mix.distribution)
	var fingerprints={};var legacy=preload("res://world/tree_patch_assets.gd").new().load_meshes()
	for i in 10:
		var id: String=Definitions.DEFINITIONS[i].id
		guard(arena.trees.names[i]==id and arena.trees.variants[id].size()==4 and arena.showcases.wind_variants[i].size()==5)
		var fingerprint=mesh_key(arena.trees.variants[id][0]);guard(not fingerprints.has(fingerprint),"Tree variations share the same geometry")
		fingerprints[fingerprint]=true
		if i<3:
			for level in 4:guard(mesh_key(legacy[id][level])==mesh_key(arena.trees.variants[id][level]),"Legacy fir geometry changed")
	var input=JSON.parse_string(FileAccess.get_file_as_string(arena.painted_trees.store.path))
	guard(input.trees.size()==arena.painted_trees.store.records.size(),"Legacy painted population did not load")
	for record in input.trees:
		guard(record.species in arena.painted_trees.names)
	guard(arena.showcase_edits.sites.size()==4)
	for site in arena.showcase_edits.sites:guard(site.source.base_hash==FileAccess.get_sha256("res://assets/showcases/"+site.info.id+".scn"))
	var original_weights=mix.distribution.weights
	var viewpoint=arena.showcases.viewpoint(0)
	arena.camera.global_position=viewpoint.eye;arena.camera.look_at(viewpoint.target,Ring.up_at(viewpoint.eye))
	arena.showcases.set_wind_time(0);arena.showcases.set_wind_preset(0)
	mix.secondary_control.button_pressed=false
	await apply_weights(one_weight(0));check_clusters(0);await measure("single_legacy_fir")
	await apply_weights(original_weights);await measure("weighted_primary_default");await capture("forest-weighted-view")
	mix.secondary_control.button_pressed=true
	await apply_weights(original_weights);await measure("weighted_optional_secondary")
	mix.secondary_control.button_pressed=false
	await apply_weights(original_weights)
	for index in arena.cloud_review.tabs.get_tab_count():
		if arena.cloud_review.tabs.get_tab_title(index)=="Trees":arena.cloud_review.tabs.current_tab=index
	arena.cloud_review.dialog.popup_centered();await process_frame;await capture("forest-settings");arena.cloud_review.dialog.hide()
	await apply_weights(one_weight(9));check_clusters(9)
	await check_paint()
	var target=target_tree();var before=terrain(target.point);guard(not target.shape.disabled)
	guard(arena.showcase_edits.request_crater(target.point,4.0))
	await settle_edits();check_masks();guard(target.shape.disabled,"Crater left shared trunk collision enabled")
	var after=terrain(target.point);guard((before.position-after.position).dot(Ring.up_at(target.point))>.1)
	await apply_weights(original_weights);check_clusters();check_masks();guard(target.shape.disabled,"Reweighting resurrected crater trunk collision")
	arena.camera.global_position=target.point+Ring.tangent_basis(target.point,0)*Vector3(12,10,18);arena.camera.look_at(target.point+Ring.up_at(target.point)*4,Ring.up_at(target.point))
	await capture("forest-crater-reweighted")
	arena.showcase_edits.undo();await settle_edits();check_masks();guard(not target.shape.disabled,"Undo did not restore cleared trunk")
	guard((terrain(target.point).position-before.position).length()<.15)
	guard(mix.distribution.save())
	var fresh=Policy.new();guard(fresh.configure(Definitions.DEFINITIONS));fresh.configure_path(arena.painted_trees.store.path,arena.source.identity)
	guard(fresh.load_saved() and fresh.weights==original_weights)
	guard(not fresh.secondary_mix)
	var file=FileAccess.open(output.path_join("forest-metrics.json"),FileAccess.WRITE);file.store_string(JSON.stringify(metrics,"\t"));file.close()
	if failed:quit(1);return
	print("WILDERNESS_FOREST_MIX_PASS variants=10 distinct_geometry=true old_firs_exact=true roots_yaw_scale_counts=true batches_per_cluster_max=2 weighted_exclusion=true mixed_paint=true SDF_reweight_masks=true crater_collision_undo=true isolated_sidecar=true")
	quit()
