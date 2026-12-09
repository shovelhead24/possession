extends SceneTree
const Ring=preload("res://world/terrain_drive_ring.gd")
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/tree-exit-brief.png"
func _initialize():
	create_timer(360).timeout.connect(func():push_error("TREE_EXIT_TIMEOUT");quit(1))
	run.call_deferred()
func run():
	root.size=Vector2i(1366,768)
	var arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	assert("sky-test" in arena.destruction.save_path and "sky-test" in arena.forge.store.path and "sky-test" in arena.actors.store.path and "sky-test" in arena.painted_grass.store.path)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT)
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring:await process_frame
	arena.floating_origin.enabled=false
	var car: RigidBody3D=arena.vehicle_kit.car
	car.freeze=true;car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO
	car.global_transform=Transform3D(Basis.from_euler(Vector3(-0.6457214,1.8889307,1.1069155)),Ring.point(9916.15625,506.47531,9195.94434))
	await physics_frame;await physics_frame
	var up=Ring.up_at(car.global_position)
	print("TREE_EXIT_READY ",arena.streamer.ready_at(car.global_position)," centre=",car.global_position," up=",up)
	for radius in [3.2,4.5,5.7,10.0,20.0]:
		var reasons={"no_hit":0,"steep":0,"overlap":0,"lifted_clear":0,"clear":0,"path_blocked":0}
		for i in 16:
			var point=car.global_position+Ring.tangent_basis(car.global_position,0)*Vector3(cos(i*TAU/16)*radius,0,sin(i*TAU/16)*radius)
			var ray=PhysicsRayQueryParameters3D.create(point+up*30,point-up*40,1);ray.exclude=[arena.on_foot.get_rid()]
			var hit=arena.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():reasons.no_hit+=1;continue
			if hit.normal.dot(up)<cos(arena.on_foot.floor_max_angle):reasons.steep+=1;continue
			var feet: Vector3=hit.position+up*.06
			var query=PhysicsShapeQueryParameters3D.new();query.shape=arena.on_foot.shape.shape;query.transform=Transform3D(Ring.tangent_basis(feet,0),feet+up*.9);query.collision_mask=3;query.exclude=[arena.on_foot.get_rid()]
			var overlap=arena.get_world_3d().direct_space_state.intersect_shape(query)
			if not overlap.is_empty():
				reasons.overlap+=1
				if radius==3.2 and i==0:print("TREE_EXIT_OVERLAP ",overlap[0].collider.get_path()," layer=",overlap[0].collider.collision_layer," floor=",hit.collider.get_path()," slope=",hit.normal.dot(up)," height=",(feet-car.global_position).dot(up))
				query.transform.origin+=up*.35
				if arena.get_world_3d().direct_space_state.intersect_shape(query).is_empty():reasons.lifted_clear+=1
				continue
			var path=PhysicsRayQueryParameters3D.create(car.global_position+up,feet+up*.9,2);path.exclude=[arena.on_foot.get_rid(),car.get_rid()]
			if not arena.get_world_3d().direct_space_state.intersect_ray(path).is_empty():reasons.path_blocked+=1;continue
			reasons.clear+=1
		print("TREE_EXIT_SAMPLES radius=",radius," ",reasons)
	var original_clear=0
	for offset in [Vector3(-3.2,0,0),Vector3(3.2,0,0),Vector3(-4.5,0,0),Vector3(4.5,0,0),Vector3(0,0,4.5),Vector3(0,0,-4.5)]:
		if not arena.on_foot.find_ground(car.global_transform*offset).is_empty():original_clear+=1
	var success=arena.on_foot.exit_vehicle()
	print("TREE_EXIT_RECORDED_POSE original_clear=",original_clear," success=",success," notice=",arena.on_foot.notice)
	if success: print("TREE_EXIT_LANDING distance=",car.global_position.distance_to(arena.on_foot.global_position))
	quit(0 if success else 1)
