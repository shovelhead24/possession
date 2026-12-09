extends SceneTree
## Palette, closed placement shapes and unchanged schema-1 layout persistence.
## All writes go to a uniquely named test layout; no player files are opened.
const Parts=preload("res://world/forge_parts.gd")
const Store=preload("res://world/forge_store.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
func _initialize():
	create_timer(30).timeout.connect(func():push_error("DOOR_PARTS_TIMEOUT");quit(1))
	run.call_deferred()
func near_pose(a: Transform3D,b: Transform3D) -> bool:
	return a.origin.distance_to(b.origin)<.02 and a.basis.is_equal_approx(b.basis)
func body_for(kind: String, pose: Transform3D) -> StaticBody3D:
	var body=StaticBody3D.new();body.collision_layer=2;body.collision_mask=0
	body.set_meta("kind",kind)
	for piece in Parts.get_part(kind).pieces:
		var shape=CollisionShape3D.new();shape.shape=piece.shape;shape.transform=piece.pose;body.add_child(shape)
	root.add_child(body);body.global_transform=pose;return body
func run():
	Ring.reset_origin()
	assert(Parts.NAMES.has("door") and not Parts.is_door("door"))
	assert(Parts.get_part("door").pieces.size()==3,"Original empty doorway changed")
	for spec in [["door_sliding",5],["door_hinged",4]]:
		var part=Parts.get_part(spec[0]);assert(Parts.is_door(spec[0]))
		assert(part.pieces.size()==spec[1])
		assert(part.mesh.get_aabb().size.is_equal_approx(Vector3(4,3,.25)),"Door preview does not match modular frame")
		assert(part.size==Vector3(4,3,.25))
	var store=Store.new();store.base="door-parts-regression"
	store.path=ProjectSettings.globalize_path("res://../../sky-test/door-parts-"+str(Time.get_ticks_usec())+".json")
	var point=Ring.point(10000,50,10000);var pose=Transform3D(Ring.tangent_basis(point,.45),point)
	for i in 3:
		var kind=["door","door_sliding","door_hinged"][i]
		store.records.append(store.make(kind,Transform3D(pose.basis,pose.origin+pose.basis.x*i*6),i+1))
	store.commit([])
	var sliding=store.records[1];var hinged=store.records[2]
	store.join([sliding.id,hinged.id]);assert(store.expanded([sliding.id]).size()==2)
	var before=store.snapshot();var relative=Store.pose(sliding).affine_inverse()*Store.pose(hinged)
	var pivot=Store.pose(sliding).origin;var turn=Basis(Ring.up_at(pivot),.6)
	store.transform_selection([sliding.id,hinged.id],Transform3D(turn,pivot-turn*pivot+Ring.up_at(pivot)))
	assert(near_pose(Store.pose(store.find(sliding.id)).affine_inverse()*Store.pose(store.find(hinged.id)),relative))
	store.undo();assert(store.records==before);store.redo()
	before=store.snapshot();store.find(sliding.id).finish=11;store.find(hinged.id).finish=4;store.commit(before)
	var copy=store.make("door_hinged",Store.pose(store.find(hinged.id)),store.find(hinged.id).finish)
	before=store.snapshot();store.records.append(copy);store.commit(before)
	assert(copy.id!=hinged.id and copy.kind=="door_hinged")
	assert(store.save());var loaded=Store.new();loaded.base=store.base;loaded.path=store.path
	assert(loaded.load_saved(true) and loaded.records.size()==4)
	assert(loaded.find(sliding.id).finish==11 and loaded.find(copy.id).finish==4)
	assert(loaded.expanded([sliding.id]).size()==2)
	for record in store.records:
		assert(Store.valid_record(record) and near_pose(Store.pose(record),Store.pose(loaded.find(record.id))))
		assert(not record.has("open"),"Transient animation state must not alter layout schema")
	var invalid=loaded.records[0].duplicate(true);invalid.kind="unknown_door";assert(not Store.valid_record(invalid))
	before=loaded.snapshot();loaded.erase([copy.id]);loaded.undo();assert(loaded.records==before)
	var bodies=[]
	for i in 3:bodies.append(body_for(["door","door_sliding","door_hinged"][i],Transform3D(pose.basis,point+pose.basis.x*i*6)))
	await physics_frame;await physics_frame
	var space=bodies[0].get_world_3d().direct_space_state
	for i in 3:
		var t: Transform3D=bodies[i].global_transform
		# Closed leaves must stop rays through their faces and centre seam.
		var ray=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ONE,2)
		for x in [0.0,.3]:
			ray.from=t*Vector3(x,-.25,2);ray.to=t*Vector3(x,-.25,-2)
			assert(space.intersect_ray(ray).is_empty() if i==0 else not space.intersect_ray(ray).is_empty(),"Closed placement collision does not match door/empty doorway")
		for x in [-1.5,1.5]:
			ray.from=t*Vector3(x,0,2);ray.to=t*Vector3(x,0,-2);assert(not space.intersect_ray(ray).is_empty())
	for body in bodies:body.free()
	print("FORGE_DOOR_PARTS_PASS: empty doorway retained, closed door previews/collision, rotate/group/copy/color, schema-1 save/reload and undo")
	quit()
