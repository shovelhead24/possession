extends SceneTree
const Ring=preload("res://world/terrain_drive_ring.gd")
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/"
func _initialize():
	create_timer(480).timeout.connect(func():push_error("WILDERNESS_SDF_TIMEOUT");quit(1))
	run.call_deferred()
func capture(path: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+path)
func ground_height(arena: Node3D, point: Vector3) -> float:
	var up=Ring.up_at(point)
	var ray=PhysicsRayQueryParameters3D.create(point+up*40,point-up*40,1)
	var hit=arena.get_world_3d().direct_space_state.intersect_ray(ray)
	assert(not hit.is_empty(),"Expected landscape collision")
	return Ring.coordinates(hit.position).y
func idle(backend: Node):
	while backend.busy():await process_frame
	await physics_frame
func run():
	root.size=Vector2i(1366,768)
	var arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	assert("sky-test" in arena.destruction.save_path and "sky-test" in arena.forge.store.path and "sky-test" in arena.actors.store.path and "sky-test" in arena.painted_grass.store.path)
	assert("sky-test" in arena.showcase_edits.save_path)
	var saved_home=JSON.parse_string(FileAccess.get_file_as_string(arena.destruction.save_path))
	assert(arena.source.base_hash==saved_home.base,"Existing home terrain save identity changed")
	assert(arena.destruction.completed>0,"Existing home terrain edits were not restored")
	await capture("wilderness-sdf-brief.png")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	var backend: Node=arena.showcase_edits
	await idle(backend)
	assert(backend.sites.size()==4)
	var edited_review="--edited-tools-review" in OS.get_cmdline_user_args()
	assert(edited_review or backend.cuts.is_empty())
	var site: Dictionary=backend.sites[0]
	var x=10000.0;var z=9150.0
	if edited_review:x=9997.3;z=9292.1
	var height: float=site.source.surface_height(Vector2(x,z))
	var point=Ring.point(x,height,z)
	var before=ground_height(arena,point)
	arena.camera.global_position=point+Ring.up_at(point)*15
	arena.editor.toggle()
	assert(arena.editor.edit_backend==backend,"F1 must select the landscape backend")
	arena.editor.select_tool("hill")
	assert(arena.editor.sculpt(point,0.5),"F1 raise tool must submit an edit")
	await idle(backend)
	var after=ground_height(arena,point)
	assert(after>before+.5,"Raise must update the live landscape collision")
	assert(backend.save_edits())
	arena.editor.undo()
	while not arena.editor.queued_action.is_empty():await process_frame
	await idle(backend)
	var undone=ground_height(arena,point)
	assert(absf(undone-before)<.15,"Undo must restore terrain collision: before="+str(before)+" after="+str(undone))
	arena.editor.redo()
	while not arena.editor.queued_action.is_empty():await process_frame
	await idle(backend)
	assert(ground_height(arena,point)>before+.5,"Redo must restore raised terrain")
	if edited_review:await verify_edited_tools(arena,x,z,after)
	await capture("wilderness-sdf-editor.png")
	print("WILDERNESS_SDF_INTEGRATION_PASS before=",before," raised=",after," undo=",undone," site_count=",backend.sites.size())
	quit()
func verify_edited_tools(arena,x,z,height):
	var edit=arena.showcase_edits
	var painter=arena.painted_grass
	while painter.legacy_pending:await physics_frame
	var point=Ring.point(x,ground_height(arena,Ring.point(x,height,z)),z)
	arena.editor.select_tool("flatten");arena.editor.radius_control.value=5
	arena.editor.start_stroke(point);arena.editor.finish_stroke()
	while not arena.editor.input_strokes.is_empty() or edit.busy():arena.editor.flush_strokes();await process_frame
	assert(edit.preview_keys.is_empty(),"Released brush did not finish at full resolution")
	point=Ring.point(x,ground_height(arena,point),z)
	var count=painter.store.records.size()
	assert(painter.begin_paint(point,{"radius":2.0,"density":400.0,"height":1.0,"species":-1,"erase":false}),"Grass painting rejected edited surface")
	painter.release()
	while painter.busy():await physics_frame
	assert(painter.store.records.size()>count,"Grass paint on edited ground created no clumps")
	for i in 10:painter.clock=0;await process_frame
	var visible=0
	for cell in painter.batches:
		for batch in painter.batches[cell]:visible+=batch.multimesh.instance_count
	assert(visible>0,"Grass painted on edited ground stayed hidden")
	await capture("wilderness-edited-grass.png")
	var previous=edit.cuts.size();var old_height=ground_height(arena,point)
	var rocket=preload("res://world/explosive_rocket.gd").new();rocket.weapon=arena.weapons
	var up=Ring.up_at(point);rocket.origin=point+up*4;rocket.velocity=-up*rocket.SPEED
	var started=Time.get_ticks_usec();arena.add_child(rocket);rocket.global_position=rocket.origin
	while edit.cuts.size()==previous or edit.busy():await process_frame
	await physics_frame
	assert(old_height-ground_height(arena,point)>.1,"Rocket on edited ground did not deform collision")
	assert(arena.jitter_trace.frame_context().has("showcase_terrain"),"F8 omitted showcase job state")
	print("WILDERNESS_EDITED_TOOLS_PASS painted=",painter.store.records.size()-count," visible=",visible," rocket_ms=",(Time.get_ticks_usec()-started)/1000.0," full_resolution_finish=true")
