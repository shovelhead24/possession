extends SceneTree
## Final centred catalogue geometry, schema-1 roundtrip and actual physics versus
## distant-shot clipping. All persistence uses a unique sky-test layout.
const Parts=preload("res://world/forge_parts.gd")
const Store=preload("res://world/forge_store.gd")
const Catalog=preload("res://world/forge_structure_catalog.gd")
const Forge=preload("res://world/forge_world.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const Obstruction=preload("res://world/weapon_obstruction.gd")
class Arena extends Node3D:
	var forge: Node3D
var failures: Array[String]=[]
var arena: Arena
var samples=0
var solid_hits=0
var opening_rays=0
func _initialize() -> void:
	create_timer(60).timeout.connect(func():push_error("FORGE_STRUCTURE_GEOMETRY_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool,message: String) -> bool:
	if not condition:
		failures.append(message)
		if failures.size()<=35:push_error(message)
	return condition
func mesh_signature(mesh: ArrayMesh) -> Array:
	var result=[]
	for surface in mesh.get_surface_count():result.append(mesh.surface_get_arrays(surface))
	return result
func triangle_count(mesh: Mesh,surface: int=0) -> int:
	var arrays=mesh.surface_get_arrays(surface)
	var indices: Variant=arrays[Mesh.ARRAY_INDEX]
	return floori(float(indices.size() if indices!=null and not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size())/3)
func physics_ray(a: Vector3,b: Vector3) -> Dictionary:
	return arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,2))
func compare(record: Dictionary,a: Vector3,b: Vector3,label: String) -> Dictionary:
	var pose=Store.pose(record);var start=pose*a;var end=pose*b
	var actual=physics_ray(start,end);var distant=Obstruction.cast(arena,start,end)
	samples+=1
	if actual.is_empty():opening_rays+=1
	else:solid_hits+=1
	if check(actual.is_empty()==distant.is_empty(),"Physics/weapon hit mismatch "+record.kind+" "+label) and not actual.is_empty():
		if not check(actual.position.distance_to(distant.position)<.045,"Physics/weapon surface mismatch "+record.kind+" "+label):
			if failures.size()<=35:print("RAY_DIAGNOSTIC ",record.kind," ",label," actual=",pose.affine_inverse()*actual.position," distant=",pose.affine_inverse()*distant.position," distance=",actual.position.distance_to(distant.position))
		check(int(actual.collider.get_meta("forge_id",0))==int(distant.forge_id),"Physics/weapon part identity mismatch "+record.kind)
	return actual
func run() -> void:
	Ring.reset_origin()
	# Exercise tilted ring gravity while keeping local precision for thin panes.
	var anchor=Ring.point(100000,100,0)
	Ring.origin_x=anchor.x;Ring.origin_y=anchor.y;Ring.origin_z=anchor.z
	check(Catalog.ENTRIES.size()==112,"Final catalogue must contain 112 structure entries")
	var store=Store.new();store.base="structure-geometry-test"
	store.path=ProjectSettings.globalize_path("res://../../sky-test/structure-geometry-"+str(Time.get_ticks_usec())+".json")
	var names={};var shape_count=0;var glass_entries=0;var visual_only=0
	for i in Catalog.ENTRIES.size():
		var entry=Catalog.ENTRIES[i];var part=Parts.get_part(entry.id)
		check(not names.has(entry.id) and Parts.NAMES.has(entry.id),"Duplicate or unregistered catalogue ID: "+entry.id);names[entry.id]=true
		check(part.mesh.get_surface_count()>=1 and not part.pieces.is_empty(),"Empty final part: "+entry.id)
		var bounds: AABB=part.mesh.get_aabb()
		check(bounds.get_center().length()<.001,"Final mesh is not centred: "+entry.id)
		check(bounds.size.is_equal_approx(part.size),"Final part size differs from rendered bounds: "+entry.id+" mesh="+str(bounds.size)+" size="+str(part.size))
		var slots: Array=part.get("slots",[])
		check(slots.size()==part.mesh.get_surface_count(),"Render slot count must match surfaces: "+entry.id)
		var has_glass=false;var has_opaque=false;var expected_triangles={"solid":0,"glass":0}
		for piece in part.pieces:
			shape_count+=1;has_glass=has_glass or piece.get("glass",false);has_opaque=has_opaque or not piece.get("glass",false)
			var slot="glass" if piece.get("glass",false) else "solid"
			expected_triangles[slot]+=triangle_count(piece.mesh)
			if not piece.get("solid",true):visual_only+=1
			check(piece.has("planes") and not piece.planes.is_empty(),"Missing exact weapon clipping planes: "+entry.id)
			if piece.shape is ConvexPolygonShape3D:
				for plane in piece.planes:
					for vertex in piece.shape.points:
						if not check(plane.distance_to(vertex)<.003,"Convex render/collision planes differ: "+entry.id):break
		check(("glass" in slots)==has_glass and ("solid" in slots)==has_opaque,"Glass/opaque surfaces disagree with pieces: "+entry.id)
		for surface in slots.size():check(triangle_count(part.mesh,surface)==expected_triangles[slots[surface]],"Combined surface lost recipe triangles (mixed indexed meshes): "+entry.id)
		if entry.params.get("glass",false):check(has_glass,"Catalogue glass flag must produce a glass surface: "+entry.id);glass_entries+=1
		var rebuilt=Parts.structure_part(entry)
		check(mesh_signature(part.mesh)==mesh_signature(rebuilt.mesh),"Reconstructing the recipe changes its mesh: "+entry.id)
		var point=Ring.point(100000+(i%14)*220,100,floori(i/14)*220)
		var basis=Ring.tangent_basis(point,.37)*Basis.from_euler(Vector3(.13,.0,-.09))
		store.records.append(store.make(entry.id,Transform3D(basis,point),i%Parts.COLORS.size()))
	store.commit([])
	check(store.save(),"Isolated schema-1 catalogue save failed")
	var loaded=Store.new();loaded.base=store.base;loaded.path=store.path
	check(loaded.load_saved(true) and loaded.records.size()==112,"All catalogue IDs must reload under schema 1")
	for i in store.records.size():
		var before: Dictionary=store.records[i];var after: Dictionary=loaded.records[i]
		check(Store.valid_record(after) and before.kind==after.kind and before.finish==after.finish,"Catalogue roundtrip changed identity/finish")
		check(Store.pose(before).origin.distance_to(Store.pose(after).origin)<.025 and Store.pose(before).basis.is_equal_approx(Store.pose(after).basis),"Catalogue roundtrip changed authored pose")
	arena=Arena.new();root.add_child(arena);arena.forge=Forge.new();arena.add_child(arena.forge);arena.forge.set_physics_process(false)
	arena.forge.store=loaded;arena.forge.reindex()
	for record in loaded.records:arena.forge.create_body(record)
	check(arena.forge.bodies.size()==112,"All catalogue parts need selectable physical geometry")
	await physics_frame;await physics_frame
	for record in loaded.records:
		var part=Parts.get_part(record.kind);var half: Vector3=part.size*.5
		for axis in 3:
			var next=(axis+1)%3;var other=(axis+2)%3
			for u in [-.761,-.283,.137,.547,.811]:
				for v in [-.703,-.213,.163,.583,.857]:
					var a=Vector3.ZERO;var b=Vector3.ZERO
					a[axis]=half[axis]+4;b[axis]=-half[axis]-4
					a[next]=half[next]*u;b[next]=a[next];a[other]=half[other]*v;b[other]=a[other]
					compare(record,a,b,"axis%d/%.2f/%.2f"%[axis,u,v])
		# A ray through every convex piece's interior also covers narrow beams
		# which the silhouette grid may miss; visual-only stair treads are skipped.
		for piece in part.pieces:
			if not piece.get("solid",true):continue
			var center=Vector3.ZERO
			if piece.shape is ConvexPolygonShape3D:
				for vertex in piece.shape.points:center+=vertex
				center/=piece.shape.points.size()
			var point=piece.pose*center
			var reach=maxf(half.length()+4,4.0)
			# An oblique ray avoids riding exactly along a neighbouring box face
			# at deck/rail, wall/roof and post/beam joins.
			var direction=(piece.pose.basis*Vector3(.173,1,.317)).normalized()
			compare(record,point+direction*reach,point-direction*reach,"piece-interior")
		var solid_count=part.pieces.filter(func(piece):return piece.get("solid",true)).size()
		check(arena.forge.bodies[record.id].get_child_count()==solid_count,"Visual-only pieces must not add collision: "+record.kind)
	# Explicit openings and panes make the expected play-space semantics clear.
	for id in ["reach_door","reach_door_double","reach_tunnel_short","reach_tunnel_long","reach_brace_tunnel","reach_teleporter_frame"]:
		var record=loaded.records.filter(func(item):return item.kind==id)[0]
		var half=Parts.get_part(id).size*.5
		check(compare(record,Vector3(0,0,half.z+3),Vector3(0,0,-half.z-3),"open passage").is_empty(),"Authored passage must remain open: "+id)
	for id in ["reach_window","reach_window_double","reach_window_coliseum"]:
		var record=loaded.records.filter(func(item):return item.kind==id)[0]
		var part=Parts.get_part(id);var pane: Dictionary=part.pieces.filter(func(piece):return piece.get("glass",false))[0]
		var center=pane.pose.origin
		var hit=compare(record,center+Vector3(0,0,4),center-Vector3(0,0,4),"window pane")
		check(not hit.is_empty(),"Glass pane must retain physical/weapon collision: "+id)
	check(samples>=8400 and solid_hits>0 and opening_rays>0,"Both solids and genuine empty silhouette rays must be sampled")
	arena.free();Ring.reset_origin()
	if failures.is_empty():print("FORGE_STRUCTURE_GEOMETRY_PASS: 112 centred deterministic meshes; ",shape_count," convex pieces; ",glass_entries," glass entries; ",visual_only," visual-only pieces; schema-1 roundtrip; ",samples," rotated physics/weapon rays (",solid_hits," hits, ",opening_rays," openings)")
	else:print("FORGE_STRUCTURE_GEOMETRY_FAIL: ",failures.size()," failures over ",samples," rays")
	quit(0 if failures.is_empty() else 1)
