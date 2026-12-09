extends SceneTree
## Catalogue recipes, deterministic convexity and real passage/ramp collision.
## No arena setup or file I/O: this test cannot read or replace player layouts.
const Civil=preload("res://world/forge_structure_civil.gd")
const Catalog=preload("res://world/forge_structure_catalog.gd")
var failures: Array[String]=[]
var owned={}
var bodies=[]
func _initialize() -> void:
	create_timer(40).timeout.connect(func():push_error("FORGE_CIVIL_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool,message: String) -> bool:
	if not condition:failures.append(message);push_error(message)
	return condition
func make_body(id: String,point: Vector3) -> StaticBody3D:
	var body=StaticBody3D.new();body.collision_layer=2;body.collision_mask=0
	for piece in owned[id]:
		var shape=CollisionShape3D.new();shape.shape=piece.shape;shape.transform=piece.pose;body.add_child(shape)
	root.add_child(body);body.position=point;bodies.append(body);return body
func ray(a: Vector3,b: Vector3) -> Dictionary:
	return root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,2))
func height(point: Vector3) -> float:
	var hit=ray(point+Vector3.UP*30,point-Vector3.UP*30)
	return hit.position.y if not hit.is_empty() else INF
func signature(pieces: Array) -> Array:
	var result=[]
	for piece in pieces:
		result.append([piece.pose,piece.mesh.get_aabb(),piece.shape.points if piece.shape is ConvexPolygonShape3D else piece.shape.size])
	return result
func run() -> void:
	var families={}
	for entry in Catalog.ENTRIES:
		var pieces=Civil.build(entry)
		if pieces.is_empty():continue
		owned[entry.id]=pieces;families[entry.recipe]=families.get(entry.recipe,0)+1
		check(signature(pieces)==signature(Civil.build(entry)),"Recipe must reconstruct identical geometry: "+entry.id)
		for piece in pieces:
			check(piece.has("shape") and piece.has("mesh") and piece.has("pose") and piece.has("planes"),"Incomplete collision/render piece: "+entry.id)
			check(piece.mesh.get_surface_count()>0 and piece.mesh.get_aabb().size.length_squared()>0,"Empty mesh: "+entry.id)
			if piece.shape is ConvexPolygonShape3D:
				for plane in piece.planes:
					for point in piece.shape.points:
						if not check(plane.distance_to(point)<.002,"Convex collision/render planes diverge: "+entry.id):break
	check(owned.size()==73,"Civil catalogue must contain all 73 owned entries")
	check(families=={"block":26,"bridge":6,"platform":15,"incline":15,"rock":10,"grid":1},"Civil recipe family counts changed")
	check(Civil.build({"recipe":"arch_room","params":{}}).is_empty(),"Civil must not claim architectural recipes")
	for entry in Catalog.ENTRIES:
		if entry.recipe=="block":check(owned[entry.id][0].shape.size==entry.params.size,"Block ratios must match catalogue: "+entry.id)
	var arch=make_body("reach_rock_arch",Vector3.ZERO)
	var dish=make_body("reach_dish_open",Vector3(50,0,0))
	var circular=make_body("reach_ramp_circular_small",Vector3(100,0,0))
	var ramped=make_body("reach_platform_ramped",Vector3(150,0,0))
	var yplatform=make_body("reach_platform_y",Vector3(200,0,0))
	var grid=make_body("reach_grid",Vector3(300,0,0))
	await physics_frame;await physics_frame
	check(ray(Vector3(0,-2,10),Vector3(0,-2,-10)).is_empty(),"Rock arch must retain a real walk-through hole")
	check(not ray(Vector3(0,5,10),Vector3(0,5,-10)).is_empty(),"Rock arch crown must collide")
	check(not ray(Vector3(8,-5,10),Vector3(8,-5,-10)).is_empty(),"Rock arch piers must collide")
	check(ray(dish.position+Vector3(6,10,0),dish.position+Vector3(6,-10,0)).is_empty(),"Open dish must have a radial notch, not just cosmetic seams")
	check(not ray(dish.position+Vector3(-6,10,0),dish.position+Vector3(-6,-10,0)).is_empty(),"Dish surface opposite the notch must collide")
	# The annular opening is empty, and every sampled step up the track is
	# continuous; paired samples straddle all segment seams.
	check(ray(circular.position+Vector3(0,20,0),circular.position-Vector3(0,20,0)).is_empty(),"Circular ramp must retain its central opening")
	var count=16
	for i in range(1,count):
		var t=float(i)/count
		var hs=[]
		for offset in [-.0001,.0001]:
			var angle=-PI*.5+PI*(t+offset)
			var p=circular.position+Vector3(sin(angle)*3,0,cos(angle)*3)
			hs.append(height(p))
		check(is_finite(hs[0]) and is_finite(hs[1]),"Circular track has a collision gap")
		check(absf(hs[1]-hs[0])<.025,"Circular ramp has a stair riser at a segment join")
		check(absf((hs[0]+hs[1])*.5-(-1.5+3*t))<.04,"Circular track height must follow a smooth continuous rise")
	for side in [-1.0,1.0]:
		var a=height(ramped.position+Vector3(0,0,side*1.999))
		var b=height(ramped.position+Vector3(0,0,side*2.001))
		check(absf(a-b)<.025,"Ramped platform must meet its deck without a ledge")
	check(not ray(yplatform.position+Vector3(0,5,4),yplatform.position+Vector3(0,-5,4)).is_empty(),"Y platform arm must support a player")
	check(ray(yplatform.position+Vector3(4,5,4),yplatform.position+Vector3(4,-5,4)).is_empty(),"Y platform must retain open space between its arms")
	check(ray(grid.position+Vector3(2,5,2),grid.position+Vector3(2,-5,2)).is_empty(),"Grid must not become a giant collision sheet")
	check(not ray(grid.position+Vector3(0,5,2),grid.position+Vector3(0,-5,2)).is_empty(),"Grid bars must remain selectable by collision")
	for body in bodies:body.free()
	if failures.is_empty():print("FORGE_CIVIL_PASS: all 73 catalogue recipes, deterministic convex pieces, real arch/dish/Y/grid openings, continuous circular ramps and ramped platform joins")
	else:print("FORGE_CIVIL_FAIL: ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
