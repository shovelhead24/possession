extends SceneTree
## Four isolated layouts plus --vehicle-tuning-dir are required for the full scene.
const Actors=preload("res://world/actor_store.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const NEW_KINDS=["mongoose","ghost","scorpion"]
var arena: Node3D
var output: String
var ids: Array=[]

class RestoreGround extends Node:
	func ground(point: Vector3) -> Dictionary:
		var coordinate=Ring.coordinates(point)
		return {"position":Ring.point(coordinate.x,0,coordinate.z)}

class RestoreKit extends Node:
	var arena: Node3D
	var vehicles: Array=[]
	var car: RigidBody3D
	var original_car: RigidBody3D
	var driving=false
	func select_vehicle(value: RigidBody3D):car=value

class RestoreArena extends Node3D:
	var vehicle_kit: Node
	var aliens: Node

func _initialize():
	create_timer(480).timeout.connect(func():push_error("WILDERNESS_VEHICLES_TIMEOUT");quit(1))
	run.call_deferred()

func argument(prefix: String) -> String:
	for value in OS.get_cmdline_user_args():
		if value.begins_with(prefix):return value.trim_prefix(prefix)
	return ""

func key(code: Key):
	root.gui_release_focus()
	var event=InputEventKey.new();event.keycode=code;event.pressed=true
	Input.parse_input_event(event);await process_frame
	event=InputEventKey.new();event.keycode=code;event.pressed=false
	Input.parse_input_event(event);await process_frame

func capture(name: String):
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK)

func data_check():
	var store=Actors.new();store.path=output.path_join("vehicle-data-check.json");store.base="wilderness-vehicle-test"
	for kind in Actors.KINDS:
		var record=store.make(kind,Ring.point(100,5,200))
		assert(Actors.valid_record(record))
		if Actors.is_vehicle(kind):
			assert(Actors.modes(kind)==["Parked / drivable","Patrol / drivable"])
			record.mode=1;record.route=[[100,5,200],[120,5,200]]
			var invalid=record.duplicate(true);invalid.mode=2;assert(not Actors.valid_record(invalid))
		var before=store.snapshot();store.records.append(record);store.commit(before)
	for kind in NEW_KINDS:assert(Actors.is_vehicle(kind))
	assert(not Actors.is_vehicle("crate") and not Actors.is_vehicle("trex"))
	store.undo();assert(store.records.size()==Actors.KINDS.size()-1);store.redo()
	assert(store.save())
	var loaded=Actors.new();loaded.base=store.base;loaded.path=store.path
	assert(loaded.load_saved() and loaded.records.size()==Actors.KINDS.size())
	for record in store.records:
		var restored=loaded.find(record.id)
		for field in ["id","kind","mode","speed","enabled","loop"]:assert(restored[field]==record[field],record.kind+" / "+field)
		assert(restored.route.size()==record.route.size())
		for index in record.route.size():assert(Actors.point(restored.route[index]).distance_to(Actors.point(record.route[index]))<.001)
		assert(Actors.point(restored.p).distance_to(Actors.point(record.p))<.001)
	var saved=loaded.snapshot()
	var file=FileAccess.open(store.path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"base":store.base,"frame":"terrain-drive-ring-metres","actors":[saved[0],saved[0]]}));file.close()
	assert(not loaded.load_saved() and loaded.records==saved,"Malformed actor save must retain the current layout")
	print("WILDERNESS_VEHICLE_DATA_PASS kinds=",Actors.KINDS.size()," new=3 legacy=true modes=true save_reload=true invalid_atomic=true undo_redo=true")
	return true

func restore_check():
	Ring.reset_origin()
	var fixture=RestoreArena.new();root.add_child(fixture)
	fixture.vehicle_kit=RestoreKit.new();fixture.vehicle_kit.arena=fixture;fixture.add_child(fixture.vehicle_kit)
	fixture.aliens=RestoreGround.new();fixture.add_child(fixture.aliens)
	var world=load("res://world/actor_world.gd").new();world.set_physics_process(false);fixture.add_child(world);world.arena=fixture
	var store=Actors.new();var record=store.make("ghost",Ring.point(100,0,200));record.mode=1;record.route=[[100,0,200],[120,0,200]]
	var expected=Ring.point(100,7,200)
	world.snapshots[record.id]={"position":expected,"basis":Ring.tangent_basis(expected,0),"route":{"index":1}}
	for cycle in 4:
		assert(world.spawn_actor(record))
		var vehicle: RigidBody3D=world.live[record.id]
		assert(vehicle.global_position.distance_to(expected)<.0001,"Ghost gained height on streaming restore")
		assert(world.routes[record.id].index==1)
		world.retire(record.id)
		assert(vehicle not in fixture.vehicle_kit.vehicles)
	fixture.free()
	print("WILDERNESS_VEHICLE_RESTORE_PASS ghost_cycles=4 exact_position=true route_index=true discovery_cleanup=true")
	return true

func terrain(x: float,z: float) -> Dictionary:
	var source: Object=arena.showcase_edits.sites[0].source
	var estimate=Ring.point(x,source.surface_height(Vector2(x,z)),z);var up=Ring.up_at(estimate)
	return arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(estimate+up*60,estimate-up*80,1))

func placement_sites() -> Array:
	var candidates=[]
	for x in range(9940,10061,15):
		for z in range(9165,9271,15):
			var hit=terrain(x,z)
			if hit.is_empty() or not arena.aliens.resident(hit.position) or hit.normal.dot(Ring.up_at(hit.position))<.92:continue
			var heights=[];var complete=true
			for offset in [Vector2(-4,-5),Vector2(-4,5),Vector2(4,-5),Vector2(4,5),Vector2.ZERO]:
				var sample=terrain(x+offset.x,z+offset.y)
				if sample.is_empty():complete=false;break
				heights.append(Ring.coordinates(sample.position).y)
			if not complete:continue
			var query=PhysicsShapeQueryParameters3D.new();var box=BoxShape3D.new();box.size=Vector3(11,5,13)
			query.shape=box;query.collision_mask=2;query.exclude=[arena.on_foot.get_rid()]
			query.transform=Transform3D(Ring.tangent_basis(hit.position,0),hit.position+Ring.up_at(hit.position)*2.7)
			if not arena.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():continue
			candidates.append({"point":hit.position,"score":heights.max()-heights.min()})
	candidates.sort_custom(func(a,b):return a.score<b.score)
	var result=[]
	for candidate in candidates:
		var separated=true
		for point in result:
			if point.distance_to(candidate.point)<25:separated=false
		if separated:result.append(candidate.point)
		if result.size()==3:break
	assert(result.size()==3,"Three clear resident vehicle placement sites required")
	print("VEHICLE_PLACEMENT_SITES ",result)
	return result

func palette_button(kind: String) -> Button:
	for button in arena.editor.actor_panel.find_children("*","Button",true,false):
		if button.get_meta("actor_kind","")==kind:return button
	return null

func wait_live():
	var started=Time.get_ticks_msec()
	while not ids.all(func(id):return arena.actors.live.has(id) and is_instance_valid(arena.actors.live[id])):
		assert(Time.get_ticks_msec()-started<15000,"Authored vehicles did not activate")
		await physics_frame
	await create_timer(1.5).timeout

func try_enter(id: int):
	var car: RigidBody3D=arena.actors.live[id]
	for offset in [Vector3(-3.8,0,0),Vector3(3.8,0,0),Vector3(0,0,4.5),Vector3(0,0,-4.5)]:
		var landing=arena.on_foot.find_ground(car.global_position+Ring.tangent_basis(car.global_position,0)*offset,10,24,.2)
		if landing.is_empty():continue
		arena.on_foot.activate_at(landing.feet)
		await key(KEY_E)
		if arena.vehicle_kit.driving and arena.vehicle_kit.car==car:return
	assert(false,"E could not enter "+str(car.get_meta("vehicle_kind"))+": "+arena.on_foot.notice)

func drive_exit(id: int,kind: String):
	await try_enter(id)
	var kit=arena.vehicle_kit;var car: RigidBody3D=arena.actors.live[id]
	assert(not arena.on_foot.active and not arena.actors.editable(id),"Occupied actor vehicle was editable")
	assert("vehicles-review" in kit.menu.config_path,"Vehicle tuning escaped isolated directory")
	assert(kit.menu.car==car)
	var initial_mode: float=kit.menu.settings.camera_mode
	await key(KEY_C)
	assert(kit.menu.settings.camera_mode!=initial_mode,"C did not change vehicle camera")
	await key(KEY_C)
	kit.test_controls=true;kit.test_throttle=.65;kit.test_steer=.08;kit.test_brake=false
	var initial=car.global_position
	await create_timer(2.5).timeout
	var travelled=(car.global_position-initial).slide(Ring.up_at(initial)).length()
	assert(travelled>.5,"Vehicle did not drive: "+kind)
	assert(arena.camera.global_position.is_finite() and arena.camera.global_position.distance_to(car.global_position)<60,"Vehicle camera lost its subject")
	await capture("vehicles-"+kind+"-driving")
	kit.test_throttle=0;kit.test_steer=0;kit.test_brake=true
	await key(KEY_F5);assert(kit.menu.opened,"F5 did not open selected vehicle setup")
	await capture("vehicles-"+kind+"-setup")
	await key(KEY_F5);assert(not kit.menu.opened)
	var started=Time.get_ticks_msec()
	while car.linear_velocity.length()>2.5:
		assert(Time.get_ticks_msec()-started<8000,"Vehicle did not brake for exit: "+kind)
		await physics_frame
	await key(KEY_E)
	assert(arena.on_foot.active and not kit.driving,"E could not exit "+kind+": "+arena.on_foot.notice)
	assert(arena.actors.editable(id))
	kit.test_controls=false
	print("WILDERNESS_VEHICLE_DRIVE_PASS kind=",kind," planar_metres=",travelled," E_enter_exit=true C_camera=true F5_setup=true")

func run():
	output=argument("--actors-file=").get_base_dir()
	assert("sky-test" in output and "vehicles-review" in output,"Isolated vehicle test output required")
	if data_check()!=true:quit(1);return
	if "--vehicles-data-only" in OS.get_cmdline_user_args():quit();return
	if "--vehicles-restore-only" in OS.get_cmdline_user_args():
		quit(0 if restore_check()==true else 1);return
	assert("vehicles-review" in argument("--vehicle-tuning-dir="),"Isolated vehicle tuning directory required")
	root.size=Vector2i(1366,768)
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	for path in [arena.destruction.save_path,arena.painted_grass.store.path,arena.forge.store.path,arena.actors.store.path]:
		assert("sky-test" in path and "vehicles-review" in path,"Four isolated vehicle layout overrides required")
	assert("vehicles-review" in arena.vehicle_kit.menu.config_path)
	await capture("vehicles-briefing")
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	while arena.showcase_edits.busy():await process_frame
	arena.floating_origin.enabled=false
	await physics_frame;await physics_frame
	arena.ai_debug.enabled=false
	var original: Array=arena.actors.store.snapshot()
	var sites=placement_sites()
	arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false)
	arena.camera.global_position=sites[1]+Ring.tangent_basis(sites[1],0)*Vector3(20,15,28)
	arena.camera.look_at(sites[1],Ring.up_at(sites[1]))
	await key(KEY_F1);assert(arena.editor.opened)
	arena.editor.select_tool("actors")
	for i in NEW_KINDS.size():
		var kind: String=NEW_KINDS[i];var button=palette_button(kind)
		assert(button and button.is_visible_in_tree(),"Actor palette missing "+kind)
		button.pressed.emit();assert(arena.editor.operation=="place" and arena.editor.new_kind==kind)
		arena.editor.object_preview.configure(kind,arena);arena.editor.object_preview.place(sites[i],0)
		assert(arena.editor.object_preview.find_children("*","CollisionObject3D",true,false).is_empty(),"Vehicle preview created physics bodies")
		assert(not arena.editor.object_preview.find_children("*","MeshInstance3D",true,false).is_empty())
		await capture("vehicles-"+kind+"-preview")
		arena.editor.commit_at(sites[i]);ids.append(arena.editor.actor_id)
		assert(Actors.valid_record(arena.editor.selected()) and arena.editor.behavior.item_count==2)
	assert(arena.actors.store.save())
	var saved: Array=arena.actors.store.snapshot()
	assert(arena.actors.store.load_saved())
	for record in saved:
		var restored=arena.actors.store.find(record.id)
		assert(restored.kind==record.kind and restored.mode==record.mode and Actors.point(restored.p).distance_to(Actors.point(record.p))<.001)
	for record in original:assert(arena.actors.store.find(record.id).kind==record.kind,"Legacy actor disappeared")
	await capture("vehicles-editor")
	await key(KEY_F1);assert(not arena.editor.opened)
	arena.on_foot.set_process(true);arena.on_foot.set_physics_process(true)
	await wait_live()
	for i in NEW_KINDS.size():
		var car: RigidBody3D=arena.actors.live[ids[i]]
		assert(car.get_meta("vehicle_kind")==NEW_KINDS[i] and car in arena.vehicle_kit.vehicles)
		assert(car.collision_mask==7 and car.get_meta("actor_id")==ids[i])
		await drive_exit(ids[i],NEW_KINDS[i])
	# The generic route engine handles all three new physics bodies.
	await key(KEY_F1);arena.editor.select_tool("actors")
	for id in ids:
		arena.editor.select_actor(id);arena.editor.change("mode",1);arena.editor.change("speed",3.0)
		var record=arena.editor.selected();var at=Actors.point(record.p);var frame=Ring.tangent_basis(at,deg_to_rad(record.yaw))
		arena.editor.begin_operation("add_point");arena.editor.commit_at(at)
		arena.editor.begin_operation("add_point");arena.editor.commit_at(at-frame.z*18)
	assert(arena.actors.store.save())
	await key(KEY_F1)
	await wait_live()
	await create_timer(2).timeout
	for id in ids:
		assert(arena.actors.routes[id].points.size()==2)
		assert(arena.actors.live[id].get_meta("patrol_status") in ["DRIVING","WAYPOINT WAIT"],"Vehicle patrol did not receive generic route controls")
	# Streaming removes the rig from kit discovery and restores route state once.
	var ghost_id: int=ids[1];var ghost=arena.actors.live[ghost_id];var ghost_position: Vector3=ghost.global_position
	arena.actors.routes[ghost_id].index=1;arena.actors.retire(ghost_id);arena.actors.clock=1
	assert(ghost not in arena.vehicle_kit.vehicles)
	await physics_frame
	assert(arena.actors.spawn_actor(arena.actors.store.find(ghost_id)))
	assert(arena.actors.routes[ghost_id].index==1)
	assert(arena.actors.live[ghost_id].global_position.distance_to(ghost_position)<.0001,"Streaming changed saved Ghost position")
	arena.on_foot.set_process(false);arena.on_foot.set_physics_process(false)
	var center=Vector3.ZERO
	for id in ids:center+=arena.actors.live[id].global_position
	center/=ids.size()
	arena.camera.global_position=center+Ring.tangent_basis(center,0)*Vector3(42,35,60)
	arena.camera.look_at(center,Ring.up_at(center));arena.weapons.presentation_enabled=false;arena.hud.hide()
	await capture("vehicles-lineup")
	print("WILDERNESS_VEHICLES_INTEGRATION_PASS kinds=3 F1_palette_preview_place=true legacy_saved=true E_enter_drive_exit=true C_camera=true F5_isolated_setup=true patrol_routes=true stream_restore=true screenshots=",output)
	quit()
