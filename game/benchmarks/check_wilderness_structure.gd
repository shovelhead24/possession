extends SceneTree
## Rendered integration with real category/search controls and isolated layouts.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Parts=preload("res://world/forge_parts.gd")
const Store=preload("res://world/forge_store.gd")
const Catalog=preload("res://world/forge_structure_catalog.gd")
const COUNTS=[26,21,11,16,12,15,10,1]
var arena: Node3D
var output: String
var category_control: OptionButton
var ids: Array=[]
var origin_x=10000.0
var origin_z=9188.0

func _initialize():
	create_timer(480).timeout.connect(func():push_error("WILDERNESS_STRUCTURE_TIMEOUT");quit(1))
	run.call_deferred()

func key(code: Key,control := false):
	var event=InputEventKey.new();event.keycode=code;event.ctrl_pressed=control;event.pressed=true
	Input.parse_input_event(event);await process_frame
	event=InputEventKey.new();event.keycode=code;event.ctrl_pressed=control;event.pressed=false
	Input.parse_input_event(event);await process_frame

func type_search(value: String):
	arena.editor.palette_search.grab_focus()
	await key(KEY_A,true)
	await key(KEY_BACKSPACE)
	for character in value:
		var event=InputEventKey.new();event.unicode=character.unicode_at(0);event.pressed=true
		Input.parse_input_event(event);await process_frame
	assert(arena.editor.palette_search.text==value,"Native LineEdit typing did not update search")
	assert(arena.editor.palette_query==value,"Search signal did not update palette state")
	root.gui_release_focus()

func capture(name: String):
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK)

func choose_category(title: String):
	for index in category_control.item_count:
		if category_control.get_item_text(index)==title:
			category_control.select(index);category_control.item_selected.emit(index)
			assert(arena.editor.palette_category==title)
			return
	assert(false,"Missing palette category: "+title)

func shown() -> Array:
	var result=[]
	for button in arena.editor.palette_buttons:
		if button.visible:result.append(button.get_meta("part_kind"))
	return result

func surface(x: float,z: float,construction := true) -> Dictionary:
	var source: Object=arena.showcase_edits.sites[0].source
	var estimate=Ring.point(x,source.surface_height(Vector2(x,z)),z)
	var up=Ring.up_at(estimate)
	var query=PhysicsRayQueryParameters3D.create(estimate+up*70,estimate-up*70,3 if construction else 1)
	query.exclude=[arena.on_foot.get_rid()]
	var hit=arena.get_world_3d().direct_space_state.intersect_ray(query)
	assert(not hit.is_empty(),"Expected real showcase terrain or construction support")
	hit["id"]=int(hit.collider.get_meta("forge_id",0))
	return hit

func sync_forge():
	arena.forge.reindex();arena.forge.update_visuals(arena.camera.global_position);arena.forge.update_collision(arena.camera.global_position)
	for frame in 4:await physics_frame

func place(kind: String,x: float,z: float,yaw := 0.0,finish := 0) -> int:
	choose_category(Parts.category(kind))
	var selected: Button
	for button in arena.editor.palette_buttons:
		if button.get_meta("part_kind")==kind:selected=button;break
	assert(selected and selected.visible,"Missing selectable part: "+kind)
	selected.pressed.emit()
	assert(arena.editor.draft[0].kind==kind,"Palette item bound to wrong recipe")
	arena.editor.set_finish(finish);arena.editor.rotation_delta.y=yaw
	arena.editor.update_preview(surface(x,z))
	assert(arena.editor.valid_preview,"Showcase placement rejected: "+kind)
	var id: int=arena.editor.preview_records[0].id
	assert(arena.editor.commit_preview(),"Palette preview did not commit: "+kind)
	await sync_forge()
	assert(arena.forge.by_id.has(id) and arena.forge.bodies.has(id),"Placed construction missing visual index/collision: "+kind)
	assert(arena.is_showcase_footprint(Store.pose(arena.forge.store.find(id)).origin))
	return id

func assembly_view():
	var anchor: Transform3D=Store.pose(arena.forge.store.find(ids[0]))
	arena.camera.fov=65
	arena.camera.global_position=anchor.origin+anchor.basis*Vector3(24,19,38)
	arena.camera.look_at(anchor.origin+anchor.basis*Vector3(-5,3,1),anchor.basis.y)
	arena.weapons.presentation_enabled=false
	arena.hud.hide()

func check_reloaded(expected: Array):
	assert(arena.forge.store.notice.begins_with("Loaded "),"Construction reload rejected the saved layout: "+arena.forge.store.notice)
	assert(arena.forge.store.records.size()==expected.size(),"Reload lost construction records")
	for old in expected:
		var current: Dictionary=arena.forge.store.find(old.id)
		assert(not current.is_empty() and Store.valid_record(current),"Reload lost a valid saved ID")
		for field in ["id","kind","finish","group"]:
			assert(current[field]==old[field],"Reload changed saved metadata: "+field)
		for axis in 3:assert(absf(current.p[axis]-old.p[axis])<.001,"Reload changed saved position")
		for axis in 9:assert(absf(current.b[axis]-old.b[axis])<.000001,"Reload changed saved orientation")

func run():
	root.size=Vector2i(1366,768)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	for path in [arena.destruction.save_path,arena.painted_grass.store.path,arena.forge.store.path,arena.actors.store.path]:
		assert("sky-test" in path and "structure-review" in path,"Four isolated structure-review layout overrides required")
	output=arena.forge.store.path.get_base_dir()
	assert("112" in arena.loading.brief.changes or "112" in arena.loading.brief.goal,"Current catalogue briefing was not loaded")
	await capture("structure-briefing")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	while arena.showcase_edits.busy():await process_frame
	arena.floating_origin.enabled=false;arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false)
	await physics_frame;await physics_frame
	var hit=surface(origin_x,origin_z,false)
	arena.camera.global_position=hit.position+Ring.tangent_basis(hit.position,0)*Vector3(18,12,25)
	arena.camera.look_at(hit.position,Ring.up_at(hit.position))
	await key(KEY_F1);assert(arena.editor.opened)
	arena.editor.select_tool("forge")
	for node in arena.editor.build_panel.find_children("*","OptionButton",true,false):
		for index in node.item_count:
			if node.get_item_text(index)=="All parts":category_control=node;break
	assert(category_control,"Construction category control missing")
	for i in Catalog.CATEGORIES.size():
		choose_category(Catalog.CATEGORIES[i])
		assert(shown().size()==COUNTS[i],"Palette category count differs from source: "+Catalog.CATEGORIES[i])
		assert(arena.editor.palette_count.text.begins_with(str(COUNTS[i])+" shown"))
	choose_category("All parts");assert(shown().size()==124)
	choose_category("Core & working doors");assert(shown().size()==12)
	# Type through the actual LineEdit input path. Search spans categories.
	choose_category("Buildings")
	await type_search("Spire 3")
	assert(shown()==["reach_rock_spire_3"],"Global search lost the Tempest-only variant")
	await capture("structure-search")
	await type_search("")
	# A small authored assembly exercises all eight source categories plus a legacy part.
	arena.editor.face_snap=false;arena.editor.edge_snap=false;arena.editor.grid=.5;arena.editor.phased=true
	var original_records: Array=arena.forge.store.snapshot()
	var legacy: int=await place("floor_large",origin_x-32,origin_z+20)
	ids.append(await place("reach_block_4x4_flat",origin_x,origin_z,0,0))
	ids.append(await place("reach_bunker_small_covered",origin_x,origin_z-2,0,1))
	ids.append(await place("reach_bridge_small",origin_x,origin_z+7.5,0,1))
	ids.append(await place("reach_antenna_satellite",origin_x-6,origin_z-5,0,0))
	ids.append(await place("reach_window_double",origin_x+6,origin_z-2,PI*.5,3))
	ids.append(await place("reach_ramp_1x2_shallow",origin_x,origin_z+15.5,0,0))
	ids.append(await place("reach_rock_arch",origin_x-19,origin_z-4,0,2))
	ids.append(await place("reach_grid",origin_x+110,origin_z+60,0,8))
	var visited={}
	for id in ids:visited[Parts.category(arena.forge.store.find(id).kind)]=true
	assert(visited.size()==8,"One source category was not deployed")
	var window_part=Parts.get_part("reach_window_double")
	assert("glass" in window_part.slots,"Glass catalogue item lost its transparent surface slot")
	# Mixed-category grouping, transforms, copying and persistence use the same editor.
	arena.editor.selection=[ids[0],ids[1],ids[4]];arena.editor.join_selection()
	var primary: Transform3D=Store.pose(arena.forge.store.find(ids[0]))
	var moved=primary;moved.origin+=primary.basis.x
	arena.editor.apply_pose(moved);arena.editor.apply_pose(primary)
	arena.editor.start_move(true);arena.editor.update_preview(surface(origin_x+50,origin_z+35))
	assert(arena.editor.commit_preview())
	var copies: Array=arena.editor.selection.duplicate()
	assert(copies.size()==3 and arena.forge.store.find(copies[0]).group!=arena.forge.store.find(ids[0]).group)
	assert(arena.forge.store.save())
	var saved: Array=arena.forge.store.snapshot()
	arena.editor.delete_selection();arena.editor.load_saved()
	check_reloaded(saved)
	assert(arena.forge.store.find(legacy).kind=="floor_large","Legacy construction kind failed reload")
	for record in original_records:assert(arena.forge.store.find(record.id)==record,"Pre-existing construction changed")
	arena.editor.selection=copies;arena.editor.delete_selection();assert(arena.forge.store.save())
	await sync_forge()
	assembly_view();choose_category("Natural")
	await capture("structure-editor")
	await key(KEY_F1);assert(not arena.editor.opened)
	assembly_view()
	await capture("structure-assembly")
	print("WILDERNESS_STRUCTURE_INTEGRATION_PASS catalogue=112 palette=124 category_counts=",COUNTS," native_search=true showcase_categories_placed=8 glass_slots=true group_copy_save_reload=true legacy_retained=true screenshots=",output)
	quit()
