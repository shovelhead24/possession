extends SceneTree
## Full rendered scene check. Pass all four isolated layout overrides.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Store=preload("res://world/forge_store.gd")
const Parts=preload("res://world/forge_parts.gd")
var arena: Node3D
var output: String

func _initialize():
	create_timer(480).timeout.connect(func():push_error("WILDERNESS_DOORS_TIMEOUT");quit(1))
	run.call_deferred()

func capture(name: String):
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK)

func key(code: Key):
	var event=InputEventKey.new();event.keycode=code;event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=InputEventKey.new();event.keycode=code;event.pressed=false
	Input.parse_input_event(event)
	await process_frame

func sync_forge():
	arena.forge.reindex()
	arena.forge.update_visuals(arena.camera.global_position)
	arena.forge.update_collision(arena.camera.global_position)
	await physics_frame
	await physics_frame

func ground(x: float,z: float) -> Dictionary:
	var source: Object=arena.showcase_edits.sites[0].source
	var estimate=Ring.point(x,source.surface_height(Vector2(x,z)),z)
	var up=Ring.up_at(estimate)
	var hit=arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(estimate+up*40,estimate-up*60,1))
	if not hit.is_empty():hit["id"]=0
	return hit

func find_patch() -> Vector2:
	# Use resident real showcase collision, finding a quiet, reasonably level patch.
	var best=INF;var result=Vector2.INF
	for x in [9976.0,9988.0,10000.0,10012.0,10024.0]:
		for z in [9174.0,9186.0,9198.0,9210.0]:
			var heights=[];var clear=true
			for side in [-3.0,3.0]:
				for dx in [-2.0,0.0,2.0]:
					for dz in [-2.0,0.0,2.0]:
						var hit=ground(x+side+dx,z+dz)
						if hit.is_empty():clear=false;break
						heights.append(Ring.coordinates(hit.position).y)
				var center=ground(x+side,z)
				if center.is_empty():clear=false;continue
				var query=PhysicsShapeQueryParameters3D.new();var shape=BoxShape3D.new();shape.size=Vector3(4.4,3.2,3.2)
				query.shape=shape;query.transform=Transform3D(Ring.tangent_basis(center.position,0),center.position+Ring.up_at(center.position)*1.7);query.collision_mask=2
				if not arena.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():clear=false
			if not clear or heights.is_empty():continue
			var relief: float=heights.max()-heights.min()
			if relief<best:best=relief;result=Vector2(x,z)
	assert(result.is_finite(),"No clear resident showcase patch for doors")
	print("DOORS_PATCH ",result," relief=",best)
	return result

func palette_button(kind: String) -> Button:
	var title: String=Parts.NAMES[kind].split(" · ")[0]
	for node in arena.editor.build_panel.find_children("*","Button",true,false):
		if node.text==title:return node
	return null

func place(kind: String,hit: Dictionary) -> int:
	var button=palette_button(kind)
	assert(button and button.is_visible_in_tree(),"Missing visible Construction palette: "+kind)
	button.pressed.emit()
	assert(arena.editor.draft[0].kind==kind,"Palette button did not select door")
	arena.editor.update_preview(hit)
	assert(arena.editor.valid_preview,"Showcase ground rejected by Construction preview")
	var id: int=arena.editor.preview_records[0].id
	assert(arena.editor.commit_preview())
	return id

func aim(id: int):
	var door: Node3D=arena.forge.doors[id]
	var pose=door.global_transform
	# Keep the physical player outside the hinge sweep while aiming at the aperture.
	arena.on_foot.global_transform=Transform3D(pose.basis,pose*Vector3(0,-1.3,2.7))
	arena.camera.global_transform=Transform3D(pose.basis,pose*Vector3(0,.15,2.7))
	arena.on_foot.velocity=Vector3.ZERO
	root.gui_release_focus()
	assert(arena.forge.aimed_door()==door,"Aimed door unavailable to on-foot interaction")

func center_hit(id: int) -> bool:
	var door: Node3D=arena.forge.doors[id]
	var pose=door.global_transform
	var query=PhysicsRayQueryParameters3D.create(pose*Vector3(0,-.2,1.4),pose*Vector3(0,-.2,-1.4),2)
	query.exclude=[arena.on_foot.get_rid()]
	var hit=arena.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and int(hit.collider.get_meta("forge_id",0))==id

func passage_blocked(id: int) -> bool:
	var pose: Transform3D=arena.forge.doors[id].global_transform
	var old_mask: int=arena.on_foot.collision_mask;arena.on_foot.collision_mask=2
	var blocked: bool=arena.on_foot.test_move(Transform3D(pose.basis,pose*Vector3(0,-1.3,1.4)),pose.basis*Vector3(0,0,-2.8))
	arena.on_foot.collision_mask=old_mask
	return blocked

func use(id: int,opened: bool):
	aim(id)
	var door: Node3D=arena.forge.doors[id]
	await key(KEY_F)
	assert(door.target_open==opened,"F input did not toggle the target door")
	var started=Time.get_ticks_msec()
	while absf(door.open_amount-float(opened))>.001:
		assert(Time.get_ticks_msec()-started<7000,"Door motion stopped: "+door.blocked_notice)
		await physics_frame
	await physics_frame
	assert(center_hit(id)!=opened,"Moving leaf ray collision disagrees with open state")
	assert(passage_blocked(id)!=opened,"Walking capsule passage disagrees with open state")
	print("DOOR_F_PASS kind=",door.kind," open=",opened," capsule_blocked=",not opened)

func view_pair(ids: Array):
	var a: Transform3D=Store.pose(arena.forge.store.find(ids[0]))
	var b: Transform3D=Store.pose(arena.forge.store.find(ids[1]))
	var center=(a.origin+b.origin)*.5
	arena.camera.global_position=center+a.basis*Vector3(0,1.8,11)
	arena.camera.look_at(center-a.basis.y*.2,a.basis.y)
	arena.hud.hide()
	arena.weapons.presentation_enabled=false

func run():
	root.size=Vector2i(1366,768)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	for path in [arena.destruction.save_path,arena.painted_grass.store.path,arena.forge.store.path,arena.actors.store.path]:
		assert("sky-test" in path and "doors-review" in path,"Door test requires four isolated layout overrides")
	output=arena.forge.store.path.get_base_dir()
	assert(arena.loading.visible,"Loading briefing must be visible before entry")
	await capture("doors-briefing")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	while arena.showcase_edits.busy():await process_frame
	arena.floating_origin.enabled=false
	arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false)
	# A startup rebase may already be deferred when restoration returns.
	await physics_frame
	await physics_frame
	assert(arena.on_foot.active,"Saved showcase player start must restore on foot")
	var patch=find_patch()
	var hit_a=ground(patch.x-3,patch.y);var hit_b=ground(patch.x+3,patch.y)
	arena.camera.global_position=hit_a.position+Ring.tangent_basis(hit_a.position,0)*Vector3(0,5,5)
	arena.camera.look_at(hit_a.position,Ring.up_at(hit_a.position))
	await key(KEY_F1)
	assert(arena.editor.opened,"F1 did not open editor")
	arena.editor.select_tool("forge")
	arena.editor.face_snap=false;arena.editor.edge_snap=false;arena.editor.grid=.5;arena.editor.phased=false
	var ids=[place("door_sliding",hit_a),place("door_hinged",hit_b)]
	await sync_forge()
	for id in ids:
		var point: Vector3=Store.pose(arena.forge.store.find(id)).origin
		var coord=Ring.coordinates(point)
		assert(arena.is_showcase_footprint(point),"Door placement left the showcase after an origin shift")
		print("DOOR_SHOWCASE_READY ",coord," original_tile_entry=",arena.tile_entries.has(Vector2i(floori(coord.x/200),floori(coord.z/200))))
		assert(arena.forge.terrain_ready(point) and arena.forge.doors[id].collision_enabled,"Showcase door collider was not resident")
	view_pair(ids)
	arena.editor.update_panels()
	await capture("doors-construction")
	# Joined doors move/copy as an assembly, retaining colour and persisted identity.
	arena.editor.selection=ids.duplicate();arena.editor.join_selection()
	var group: int=arena.forge.store.find(ids[0]).group
	assert(group>0 and arena.forge.store.find(ids[1]).group==group)
	arena.editor.select_id(ids[0]);assert(arena.editor.selection.size()==2)
	var offset_before: Vector3=Store.pose(arena.forge.store.find(ids[1])).origin-Store.pose(arena.forge.store.find(ids[0])).origin
	arena.editor.start_move(false)
	await sync_forge()
	for id in ids:assert(not arena.forge.doors.has(id),"Moving original door retained collider")
	arena.editor.update_preview(hit_a)
	assert(arena.editor.commit_preview())
	await sync_forge()
	var offset_after: Vector3=Store.pose(arena.forge.store.find(ids[1])).origin-Store.pose(arena.forge.store.find(ids[0])).origin
	assert(offset_after.distance_to(offset_before)<.01,"Grouped move distorted relative door placement")
	arena.editor.set_finish(8)
	await sync_forge()
	for id in ids:assert(arena.forge.store.find(id).finish==8)
	# Copy is deliberately phased: it tests assembly persistence independently of
	# whatever vegetation happens to occupy the second landing point.
	arena.editor.phased=true
	arena.editor.start_move(true)
	arena.editor.update_preview(ground(patch.x-3,patch.y+18))
	assert(arena.editor.commit_preview())
	var copies: Array=arena.editor.selection.duplicate()
	assert(copies.size()==2 and arena.forge.store.find(copies[0]).group!=group)
	assert(arena.forge.store.save())
	var saved: Array=arena.forge.store.snapshot()
	arena.editor.delete_selection();arena.editor.load_saved()
	assert(arena.forge.store.records==saved,"Door type, pose, colour or groups did not reload")
	arena.editor.selection=copies;arena.editor.delete_selection();arena.editor.undo()
	assert(arena.forge.store.records==saved,"Door deletion undo failed")
	arena.editor.redo();assert(arena.forge.store.records.size()==saved.size()-2)
	assert(arena.forge.store.save())
	await sync_forge()
	await key(KEY_F1);assert(not arena.editor.opened)
	root.gui_release_focus()
	aim(ids[0]);arena.hud.show();arena.forge.clock=0
	await physics_frame
	await capture("doors-interaction")
	arena.hud.hide()
	for id in ids:
		assert(center_hit(id) and passage_blocked(id),"Closed showcase door must block walking")
		await use(id,true)
		await use(id,false)
	view_pair(ids)
	await capture("doors-closed")
	for id in ids:await use(id,true)
	# Recolouring an open door must not replace its physics/animation instance.
	var original=arena.forge.doors[ids[0]]
	await key(KEY_F1);arena.editor.select_tool("forge");arena.editor.select_id(ids[0]);arena.editor.set_finish(2)
	await sync_forge()
	assert(arena.forge.doors[ids[0]]==original and original.is_open(),"Recolour reset the open door")
	await key(KEY_F1)
	view_pair(ids)
	await capture("doors-open")
	print("WILDERNESS_DOORS_INTEGRATION_PASS palette=2 showcase_ready=true grouped_move_copy_colour_save_reload_undo=true F_open_close=2 capsule_passage=true screenshots=",output)
	quit()
