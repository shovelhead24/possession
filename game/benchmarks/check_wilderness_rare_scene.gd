extends SceneTree
# Real scene, isolated copies of all four layouts, actual rare-pool and SDF paths.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Plan=preload("res://world/wilderness_rare_tree_plan.gd")
var arena: Node3D
var output=""
var failed=false
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rare-output="):output=arg.trim_prefix("--rare-output=")
	create_timer(480).timeout.connect(func():push_error("RARE_SCENE_TIMEOUT");quit(1))
	process_frame.connect(func():RenderingServer.force_draw(false))
	run.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:failed=true;push_error(message)
	return ok
func capture(name: String):
	await process_frame
	arena.camera.force_update_transform();RenderingServer.force_draw(false);RenderingServer.force_sync()
	check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"Could not capture "+name)
func settle():
	while arena.showcase_edits.busy():await process_frame
	await physics_frame;await physics_frame;await process_frame
func run():
	if not check("sky-test" in output and "rare-tree-review" in output,"Isolated rare-tree output required"):quit(1);return
	root.size=Vector2i(1366,768);arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	for path in [arena.destruction.save_path,arena.painted_trees.store.path,arena.forge.store.path,arena.actors.store.path]:
		if not check("rare-tree-review/player-copies" in path.replace("\\","/"),"Four isolated layouts required"):quit(1);return
	await settle();await capture("rare-briefing")
	check("Twelve rare tree silhouettes" in arena.loading.brief.iteration,"Rare briefing missing")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	arena.floating_origin.enabled=false;arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false);arena.weapons.presentation_enabled=false;arena.hud.hide()
	var mix=arena.showcases.forest_mix;var count=0
	for cluster in mix.tree_clusters:count+=cluster.transforms.size()
	check(count==11978 and arena.trees.names.size()==22,"Tree population/catalogue changed unexpectedly")
	for i in range(3,22):check(arena.trees.variants[arena.trees.names[i]][3].has_meta("wilderness_impostor"),"A rare/pine tree lacks its matching distant view")
	check(mix.rare_plan.report.complete,"Could not satisfy rare quota")
	check(mix.rare_pools.records.size()==714,"Expected 714 natural rare trees with copied painted population")
	var poses={};var selected={};var nearest=INF
	var viewpoint=arena.showcases.viewpoint(0)
	for record in mix.rare_pools.records:
		poses[Plan.key_for(record.point)]=record.pose
		if record.hidden:continue
		var point: Vector3=record.site.to_global(record.pose.origin);var distance=point.distance_squared_to(viewpoint.eye)
		if distance>=nearest:continue
		for cluster in mix.tree_clusters:
			if cluster.parent!=record.site or not cluster.bounds.has_point(record.point) or not cluster.body:continue
			for shape in cluster.body.get_children():
				if shape is CollisionShape3D and not shape.disabled and (shape.global_position-point).slide(Ring.up_at(point)).length()<.25:
					selected={"record":record,"point":point,"shape":shape};nearest=distance;break
	check(not selected.is_empty(),"No unedited rare tree with trunk collision found")
	if selected.is_empty():quit(1);return
	for site in 4:
		var view=arena.showcases.viewpoint(site);arena.camera.global_position=view.eye;arena.camera.look_at(view.target,Ring.up_at(view.eye));arena.showcases.refresh=0;arena.showcases._process(1)
		await capture("rare-landscape-"+str(site))
	var point: Vector3=selected.point;var up=Ring.up_at(point);var direction=(viewpoint.eye-point).slide(up).normalized()
	if direction.length()<.1:direction=selected.record.pose.basis.z.normalized()
	for distance in [55.,240.,400.,2100.]:
		arena.camera.global_position=point+direction*distance+up*(12+distance*.1);arena.camera.look_at(point+up*6,up);arena.showcases.refresh=0;arena.showcases._process(1)
		await capture("rare-distance-"+str(int(distance)))
	for aa in [Viewport.MSAA_DISABLED,Viewport.MSAA_4X]:
		root.msaa_3d=aa;arena.showcases.refresh=0;arena.showcases._process(1)
		for material in arena.showcases.wind_materials:
			if material.shader.has_meta("rare_sparse_coverage"):check(material.get_shader_parameter("coverage_msaa")==bool(aa!=Viewport.MSAA_DISABLED),"Rare coverage did not follow AA switch")
		await capture("rare-msaa-"+str(aa))
	check(arena.showcase_edits.request_crater(point,4),"Rare crater rejected");await settle()
	check(selected.record.hidden and selected.shape.disabled,"Rare tree visual or trunk survived crater")
	mix.rare_pools.update_lods(true);check(selected.record.hidden,"LOD update resurrected rare tree")
	check(mix.apply_distribution(),"Reweight/rebatch failed")
	var masked_after_rebatch=false
	for record in mix.rare_pools.records:
		if Plan.key_for(record.point)==Plan.key_for(selected.record.point):masked_after_rebatch=record.hidden
	check(masked_after_rebatch and selected.shape.disabled,"Rebatch resurrected rare tree or collision")
	arena.showcase_edits.undo();await settle()
	check(not selected.shape.disabled,"Undo failed to restore rare trunk collision")
	for record in mix.rare_pools.records:
		check(record.pose==poses[Plan.key_for(record.point)],"Rebatch changed authored rare pose")
		if Plan.key_for(record.point)==Plan.key_for(selected.record.point):check(not record.hidden,"Undo failed to restore rare visual")
	# Move a full ring-local origin while preserving absolute placement and assignment.
	var before=Ring.coordinates(point);var delta=Vector3(2048,0,0)
	Ring.origin_x+=delta.x
	for site in arena.showcases.instances:site.position-=delta
	arena.camera.position-=delta;mix.rare_pools.update_lods(true)
	check((Ring.coordinates(point-delta)-before).length()<.01,"Rare rebase changed ring coordinates")
	for record in mix.rare_pools.records:check(record.pose==poses[Plan.key_for(record.point)],"Rebase changed rare source pose")
	Ring.origin_x-=delta.x
	for site in arena.showcases.instances:site.position+=delta
	arena.camera.position+=delta
	arena.cloud_review.dialog.popup_centered();arena.cloud_review.tabs.current_tab=mix.rare_control.get_parent().get_parent().get_parent().get_index();await capture("rare-tree-controls")
	var report={"pass":not failed,"natural":count,"painted":arena.painted_trees.store.records.size(),"plan":mix.rare_plan.report,"rare_pools":mix.rare_pools.statistics(),"regular_batches":arena.showcases.tree_batches.size(),"crater_collision_lod_rebatch_undo_rebase":true,"isolated_layouts":true}
	FileAccess.open(output.path_join("rare-scene-check.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "));print("WILDERNESS_RARE_SCENE ",JSON.stringify(report))
	arena.queue_free();await process_frame;await process_frame;await process_frame
	preload("res://world/wilderness_tree_impostor.gd").sparse_coverage_shader=null
	RenderingServer.force_draw(false);RenderingServer.force_sync();quit(1 if failed else 0)
