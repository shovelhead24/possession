extends SceneTree
## Actual Wilderness loading, pine handoff and crater/undo using four test layouts.
const Ring=preload("res://world/terrain_drive_ring.gd")
var arena: Node3D
var output=""
var failed=false
func _initialize():
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--impostor-scene-output="):output=argument.trim_prefix("--impostor-scene-output=")
	create_timer(360).timeout.connect(func():push_error("IMPOSTOR_SCENE_TIMEOUT");quit(1))
	process_frame.connect(func():RenderingServer.force_draw(false))
	run.call_deferred()
func check(ok: bool,message: String)->bool:
	if not ok:failed=true;push_error(message)
	return ok
func capture(name: String):
	arena.camera.force_update_transform()
	await process_frame;await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"Could not save "+name)
func settle():
	while arena.showcase_edits.busy():await process_frame
	await physics_frame;await physics_frame;await process_frame;await RenderingServer.frame_post_draw
func run():
	if not check("sky-test" in output and "impostor-review" in output,"Isolated impostor-review output is required"):quit(1);return
	DirAccess.make_dir_recursive_absolute(output);root.size=Vector2i(1366,768)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	for path in [arena.destruction.save_path,arena.painted_trees.store.path,arena.forge.store.path,arena.actors.store.path]:
		if not check("sky-test" in path and "impostor-review" in path,"Four isolated layouts required"):quit(1);return
	await settle();await capture("impostor-briefing")
	check("Matching distant pine trees" in arena.loading.brief.iteration,"Current pine briefing did not load")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	arena.floating_origin.enabled=false;arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false)
	arena.ai_debug.enabled=false;arena.weapons.presentation_enabled=false;arena.hud.hide()
	var generated=0
	for i in arena.trees.names.size():
		var mesh: Mesh=arena.trees.variants[arena.trees.names[i]][3]
		if i<3:check(not mesh.has_meta("wilderness_impostor"),"A legacy fir was replaced")
		else:
			check(mesh.has_meta("wilderness_impostor"),"A pine is missing its generated impostor")
			check(arena.showcases.wind_variants[i][3].has_meta("wilderness_transition"),"A pine is missing its wind transition")
			generated+=1
	check(generated==7 and arena.trees.names.size()==10,"Expected seven pine accents and three legacy firs")
	var count=0
	for cluster in arena.showcases.forest_mix.tree_clusters:count+=cluster.transforms.size()
	check(count==11978,"The accepted tree population changed")
	var viewpoint=arena.showcases.viewpoint(0);arena.camera.global_position=viewpoint.eye;arena.camera.look_at(viewpoint.target,Ring.up_at(viewpoint.eye))
	arena.showcases.refresh=0;arena.showcases._process(1.0)
	await capture("wilderness-matched-pines")
	var hidden={}
	for entry in arena.showcase_edits.hidden_instances:hidden[str(entry.node.get_instance_id())+"/"+str(entry.index)]=true
	var selected={};var nearest=INF
	for cluster in arena.showcases.forest_mix.tree_clusters:
		for node in cluster.nodes:
			if int(node.get_meta("tree_variant"))<3:continue
			var authored: Array=node.get_meta("forest_authored_transforms")
			for index in authored.size():
				if hidden.has(str(node.get_instance_id())+"/"+str(index)):continue
				var point: Vector3=node.to_global(authored[index].origin)
				var distance=point.distance_squared_to(viewpoint.eye)
				if distance>=nearest:continue
				var shape: CollisionShape3D
				for candidate in cluster.body.get_children():
					if candidate is CollisionShape3D and not candidate.disabled and (candidate.global_position-point).slide(Ring.up_at(point)).length()<.25:shape=candidate;break
				if not shape:continue
				nearest=distance;selected={"node":node,"index":index,"point":point,"pose":node.global_transform*authored[index],"shape":shape}
	if not check(not selected.is_empty(),"No unedited pine was available for crater check"):quit(1);return
	var up=Ring.up_at(selected.point);var direction=(viewpoint.eye-selected.point).slide(up).normalized()
	if direction.length()<.1:direction=selected.pose.basis.z.normalized()
	var height: float=selected.pose.basis.y.length()
	for distance in [80.0,240.0,380.0]:
		arena.camera.global_position=selected.point+direction*distance+up*(height+distance*.12)
		arena.camera.look_at(selected.point+up*height*.5,up);arena.showcases.refresh=0;arena.showcases._process(1.0)
		await capture("pine-distance-"+str(int(distance)))
	check(arena.showcase_edits.request_crater(selected.point,4.0),"Pine crater request was rejected")
	await settle()
	var masked=false
	for entry in arena.showcase_edits.hidden_instances:
		if entry.node==selected.node and entry.index==selected.index:masked=true;break
	check(masked and selected.shape.disabled,"Crater did not clear the generated pine and trunk collision")
	check(absf(selected.node.multimesh.get_instance_transform(selected.index).basis.determinant())<.000001,"Crater left the pine visible")
	arena.showcase_edits.undo();await settle()
	check(not selected.shape.disabled,"Undo did not restore the pine trunk")
	check(absf(selected.node.multimesh.get_instance_transform(selected.index).basis.determinant())>.001,"Undo did not restore the pine visual")
	var report={"pass":not failed,"generated_pines":generated,"trees":count,"forest_batches":arena.showcases.tree_batches.size(),"crater_visual_collision_undo":true,"four_isolated_layouts":true}
	FileAccess.open(output.path_join("impostor-scene-check.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if not failed:print("WILDERNESS_IMPOSTOR_SCENE_PASS ",JSON.stringify(report))
	arena.queue_free();await process_frame;await process_frame;await process_frame
	quit(1 if failed else 0)
