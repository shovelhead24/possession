extends SceneTree
const Architecture=preload("res://world/forge_structure_architecture.gd")
const Catalog=preload("res://world/forge_structure_catalog.gd")
const Obstruction=preload("res://world/weapon_obstruction.gd")
var failed=false
func _initialize():
	create_timer(35).timeout.connect(func():push_error("ARCHITECTURE_TIMEOUT");quit(1))
	run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message);quit(1)
func solid_at(pieces: Array, point: Vector3) -> bool:
	for piece in pieces:
		if not piece.get("solid",true):continue
		var local: Vector3=piece.pose.affine_inverse()*point;var inside=true
		for plane in piece.planes:
			if plane.distance_to(local)>.0001:inside=false;break
		if inside:return true
	return false
func clear_ray(pieces: Array, start: Vector3, end: Vector3, ignore_glass: bool=false) -> bool:
	for piece in pieces:
		if not piece.get("solid",true) or (ignore_glass and piece.get("glass",false)):continue
		var inverse: Transform3D=piece.pose.affine_inverse()
		if not Obstruction.convex_segment(inverse*start,inverse*end,piece.planes).is_empty():return false
	return true
func validate_catalog():
	var count=0;var components=0
	for entry in Catalog.ENTRIES:
		var pieces=Architecture.build(entry)
		if not entry.recipe.begins_with("arch_"):
			check(pieces.is_empty(),"Architecture consumed another family's recipe");continue
		count+=1;components+=pieces.size();check(not pieces.is_empty(),"Missing "+entry.id)
		for piece in pieces:
			check(piece.shape!=null and piece.mesh!=null and piece.planes.size()>=4,"Incomplete convex component in "+entry.id)
			var bounds: AABB=piece.pose*piece.mesh.get_aabb()
			check(bounds.position.is_finite() and bounds.size.is_finite() and bounds.size.x>0 and bounds.size.y>0 and bounds.size.z>0,"Invalid bounds in "+entry.id)
		var size: Vector3=entry.params.size
		if entry.recipe in ["arch_bunker","arch_room"]:
			check(not solid_at(pieces,Vector3(0,1.2,0)),"Hollow interior filled in "+entry.id)
			var x=0.0
			if entry.recipe=="arch_room":x=-size.x*.5+size.x/float(entry.params.rooms)*.5
			check(clear_ray(pieces,Vector3(x,1.2,size.z+6),Vector3(x,1.2,0)),"Blocked entrance in "+entry.id)
		if entry.recipe in ["arch_door","arch_tunnel"]:
			check(clear_ray(pieces,Vector3(0,1.2,size.z+3),Vector3(0,1.2,-size.z-3)),"Blocked passage in "+entry.id)
		if entry.recipe=="arch_door":
			check(clear_ray(pieces,Vector3(entry.params.opening*.5-.1,1,-3),Vector3(entry.params.opening*.5-.1,1,3)),"Door clear width differs from catalogue")
		if entry.recipe=="arch_window":
			var panes=pieces.filter(func(piece):return piece.get("glass",false))
			check(not panes.is_empty(),"Window lost its glass tag")
			var center: Vector3=panes[0].pose.origin
			check(clear_ray(pieces,center+Vector3(0,0,3),center-Vector3(0,0,3),true),"Window convex hull fills its aperture")
	check(count==39,"Architecture inventory count changed")
	print("ARCHITECTURE_GEOMETRY_PASS ",count," entries / ",components," convex/render components; hollow interiors, doors, windows, tunnels")
func walk_to(body: CharacterBody3D, target: Vector3):
	for frame in 400:
		var offset=target-body.position;offset.y=0
		if offset.length()<.12:
			check(absf(body.position.y-target.y)<.2,"Tower route reached wrong level at "+str(body.position));return not failed
		var vertical=body.velocity.y-20.0/60.0
		body.velocity=offset.normalized()*3+Vector3.UP*vertical
		body.move_and_slide();await physics_frame
	check(false,"Tower route stalled at "+str(body.position)+" heading to "+str(target))
	return false
func traversal():
	var arena=Node3D.new();root.add_child(arena)
	var pieces=Architecture.build(Catalog.find("reach_tower_2_story"))
	var static_body=StaticBody3D.new();static_body.collision_layer=2;arena.add_child(static_body)
	for piece in pieces:
		if not piece.get("solid",true):continue
		var shape=CollisionShape3D.new();shape.shape=piece.shape;shape.transform=piece.pose;static_body.add_child(shape)
	var body=CharacterBody3D.new();body.collision_layer=1;body.collision_mask=2;body.floor_snap_length=.3;body.floor_max_angle=deg_to_rad(48)
	var shape=CollisionShape3D.new();var capsule=CapsuleShape3D.new();capsule.radius=.3;capsule.height=1.8;shape.shape=capsule;shape.position.y=.9;body.add_child(shape)
	arena.add_child(body);body.position=Vector3(3,.02,3.5)
	await physics_frame;await physics_frame
	for target in [Vector3(3,3,-3),Vector3(-3,3,-3),Vector3(-3,6,3),Vector3(0,6,3),Vector3(0,6,0)]:
		if not await walk_to(body,target):arena.free();return
	check(body.position.y>5.8,"Player capsule failed to reach tower roof deck")
	print("ARCHITECTURE_TOWER_WALK_PASS CharacterBody3D climbed both flights and crossed both landings to roof deck")
	arena.free()
func run():
	validate_catalog()
	if failed:quit(1);return
	await traversal()
	if failed:quit(1);return
	print("FORGE_STRUCTURE_ARCHITECTURE_PASS");quit()
