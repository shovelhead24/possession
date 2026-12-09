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
	await capture("wilderness-sdf-brief.png")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	var backend: Node=arena.showcase_edits
	await idle(backend)
	assert(backend.sites.size()==4 and backend.cuts.is_empty())
	var site: Dictionary=backend.sites[0]
	var x=10000.0;var z=9150.0
	var height: float=site.source.surface_height(Vector2(x,z))
	var point=Ring.point(x,height,z)
	var before=ground_height(arena,point)
	arena.camera.global_position=point+Ring.up_at(point)*15
	arena.editor.toggle()
	assert(arena.editor.edit_backend==backend,"F1 must select the landscape backend")
	arena.editor.select_tool("hill")
	await capture("sdf-track-before.png")
	point=Ring.point(x,height,z)
	assert(arena.editor.sculpt(point,0.5),"F1 raise tool must submit an edit")
	await idle(backend)
	var after=ground_height(arena,point)
	await capture("sdf-track-after.png")
	var hidden_instances=backend.hidden_instances.size();var hidden_shapes=backend.hidden_shapes.size()
	print("SCATTER_HIDDEN ",hidden_instances," instances, ",hidden_shapes," shapes")
	arena.daylight.shadows=false;arena.daylight.apply()
	await capture("sdf-track-after-shadows-off.png")
	var material: ShaderMaterial=site.chunks[0].material
	var old_tracks=material.get_shader_parameter("tracks_enabled")
	print("TRACK_MASK_ENABLED ",old_tracks)
	material.set_shader_parameter("tracks_enabled",false)
	await capture("sdf-track-after-tracks-off.png")
	material.set_shader_parameter("tracks_enabled",old_tracks)
	assert(after>before+.5,"Raise must update the live landscape collision")
	assert(backend.save_edits())
	arena.editor.undo()
	while not arena.editor.queued_action.is_empty():await process_frame
	await idle(backend)
	var undone=ground_height(arena,point)
	await capture("sdf-track-undo-shadows-off.png")
	assert(backend.hidden_instances.is_empty() and backend.hidden_shapes.is_empty(),"Undo should restore hidden scatter")
	assert(absf(undone-before)<.15,"Undo must restore terrain collision: before="+str(before)+" after="+str(undone))
	arena.editor.redo()
	while not arena.editor.queued_action.is_empty():await process_frame
	await idle(backend)
	assert(ground_height(arena,point)>before+.5,"Redo must restore raised terrain")
	await capture("sdf-track-redo.png")
	print("WILDERNESS_SDF_INTEGRATION_PASS before=",before," raised=",after," undo=",undone," site_count=",backend.sites.size())
	quit()
