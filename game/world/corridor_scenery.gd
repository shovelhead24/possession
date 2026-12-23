extends Node
## Stands the planned trees and rocks of the corridor or the valley up in
## Wilderness. `land.gap` is the area they stand in. Trees join the existing
## forest, so wind, changes of detail and tree weights apply to them as well.
const Ring = preload("res://world/terrain_drive_ring.gd")
const Plan = preload("res://world/corridor_scenery_plan.gd")
## Small blocks keep full-detail trees near the camera. About 1 fps over 300 m.
const CELL := 150.0
const VIEW := 6800.0
const ROCK_NEAR := 220.0
const ROCK_VIEW := 2500.0
var arena: Node3D
var land: RefCounted
var plan: RefCounted
var holder: Node3D
var clusters: Array = []
var rock_batches: Array = []
var shapes: Array = [] # per boulder: near mesh, far mesh, hull points
var clock := 0.0
var masked_signature := ""
var masked_nodes := 0

func setup(owner_arena: Node3D, terrain: RefCounted, next_plan: RefCounted = Plan.new()) -> void:
	arena=owner_arena;land=terrain;plan=next_plan
	plan.build(land)
	var centre: Vector2=land.gap.get_center()
	holder=Node3D.new();holder.name="CorridorScenery"
	holder.set_meta("floating_origin_root",true)
	arena.add_child(holder);holder.position=Ring.point(centre.x,0,centre.y).round()
	shapes=boulders()
	var cells := {}
	for kind in ["trees","rocks"]:
		for item in plan.get(kind):
			var cell := Vector2i(((item.p-land.gap.position)/CELL).floor())
			if not cells.has(cell): cells[cell]={"trees":[],"rocks":[]}
			cells[cell][kind].append(item)
	for cell in cells:
		if not cells[cell].trees.is_empty(): add_trees(cells[cell].trees)
		if not cells[cell].rocks.is_empty(): add_rocks(cells[cell].rocks)
	masked_signature=arena.destruction.signature([])
	print("SCENERY ",name," trees ",plan.trees.size()," rocks ",plan.rocks.size()," cells ",cells.size())

func local_frame(p: Vector2, sink: float, yaw: float) -> Transform3D:
	var at := Ring.point(p.x,land.surface_height(p)-sink,p.y)
	return Transform3D(Basis(Ring.up_at(at),yaw)*Ring.tangent_basis(at,0.0),at-holder.position)

func solid(points: Array) -> StaticBody3D:
	var body := StaticBody3D.new();body.collision_layer=2;body.collision_mask=2
	for entry in points:
		var shape := CollisionShape3D.new();shape.shape=entry[0];shape.transform=entry[1];body.add_child(shape)
	holder.add_child(body)
	return body

func add_trees(items: Array) -> void:
	var mix: Node=arena.showcases.forest_mix
	if not mix: return
	var cluster := {"parent":holder,"transform":Transform3D.IDENTITY,"transforms":[],"points":[],"colors":[],"custom":[],"site":-1,"nodes":[],"regular_only":true}
	var trunks := [];var low := Vector2(INF,INF);var high := -low;var box := AABB()
	for item in items:
		var pose := local_frame(item.p,0.15,item.yaw)
		var trunk := CylinderShape3D.new();trunk.radius=0.18*item.scale;trunk.height=5.0*item.scale
		trunks.append([trunk,pose.translated_local(Vector3(0,trunk.height*0.5,0))])
		pose.basis=pose.basis.scaled(Vector3.ONE*10.0*item.scale)
		box=AABB(pose.origin,Vector3.ZERO) if cluster.transforms.is_empty() else box.expand(pose.origin)
		cluster.transforms.append(pose);cluster.points.append(item.p);cluster.custom.append(Color(item.shade,0,0))
		low=low.min(item.p);high=high.max(item.p)
	cluster.center=(low+high)*0.5;cluster.bounds=Rect2(low,high-low).grow(2);cluster.lod_bounds=box
	cluster.body=solid(trunks);cluster.body.add_to_group("trex_passable_tree",true)
	mix.tree_clusters.append(cluster);mix.build_cluster(cluster);clusters.append(cluster)

func add_rocks(items: Array) -> void:
	for shape_index in shapes.size():
		var poses := [];var hulls := [];var members := []
		var box := AABB()
		for item in items:
			if item.shape!=shape_index: continue
			var pose := local_frame(item.p,item.radius*(item.sink-0.55),item.yaw)
			var hull := ConvexPolygonShape3D.new()
			var points := PackedVector3Array(shapes[shape_index].hull)
			for i in points.size(): points[i]*=item.radius
			hull.points=points;hulls.append([hull,pose])
			box=AABB(pose.origin,Vector3.ZERO) if poses.is_empty() else box.expand(pose.origin)
			members.append(item)
			poses.append(Transform3D(pose.basis.scaled(Vector3.ONE*item.radius),pose.origin))
		if poses.is_empty(): continue
		var draw := MultiMeshInstance3D.new();draw.name="CorridorRocks"
		draw.multimesh=MultiMesh.new();draw.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		draw.multimesh.mesh=shapes[shape_index].far;draw.multimesh.instance_count=poses.size()
		for i in poses.size(): draw.multimesh.set_instance_transform(i,poses[i])
		draw.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		draw.visibility_range_end=ROCK_VIEW
		holder.add_child(draw)
		rock_batches.append({"node":draw,"poses":poses,"bounds":box,"shape":shape_index,"near":false,"body":solid(hulls)})
		for i in members.size(): members[i].collision=rock_batches[-1].body.get_child(i)

func _process(delta: float) -> void:
	clock-=delta
	if clock>0.0 or not holder or not arena.camera: return
	clock=0.25
	var eye: Vector3=arena.camera.global_position
	holder.visible=eye.distance_to(holder.global_position)<VIEW
	if holder.visible:
		var local := holder.to_local(eye)
		for batch in rock_batches:
			var near: bool=local.distance_to(local.clamp(batch.bounds.position,batch.bounds.end))<ROCK_NEAR
			if near!=batch.near:
				batch.near=near;batch.node.multimesh.mesh=shapes[batch.shape]["near" if near else "far"]
	# Changing tree weights rebuilds the forest nodes, which need masking again.
	var nodes := 0
	for cluster in clusters:
		for node in cluster.nodes: nodes=hash([nodes,node.get_instance_id()])
	if arena.destruction.current_signature!=masked_signature or nodes!=masked_nodes:
		masked_signature=arena.destruction.current_signature;masked_nodes=nodes;clear_edited()

## Remove whatever stood where the ground has been cut or sculpted, as the
## landscapes do. Undoing the edit brings it back.
func clear_edited() -> void:
	var cuts := []
	for cut in arena.destruction.cuts:
		if land.gap.grow(100.0).has_point(Vector2(cut.x,cut.z)): cuts.append(cut)
	for cluster in clusters:
		for node in cluster.nodes: mask(node.multimesh,node.get_meta("forest_authored_transforms"),cuts)
		mask_body(cluster.body,cuts)
	for batch in rock_batches:
		mask(batch.node.multimesh,batch.poses,cuts);mask_body(batch.body,cuts)

func gone(cuts: Array, local: Vector3) -> bool:
	return not cuts.is_empty() and arena.showcase_edits.affects_point(cuts,Ring.coordinates(holder.to_global(local)))

func mask(batch: MultiMesh, poses: Array, cuts: Array) -> void:
	for i in poses.size():
		var pose: Transform3D=poses[i]
		if gone(cuts,pose.origin): pose.basis=Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
		if batch.get_instance_transform(i)!=pose: batch.set_instance_transform(i,pose)

func mask_body(body: StaticBody3D, cuts: Array) -> void:
	for shape in body.get_children():
		var off := gone(cuts,shape.position)
		if shape.disabled!=off: shape.disabled=off

static var made: Array = []
## The four boulder shapes, built once and shared with the landscapes.
static func boulders() -> Array:
	if made.is_empty():
		for i in 4: made.append(boulder(i))
	return made

## Boulders: a rounded block with a few planes knocked off, unit radius.
static func boulder(index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new();rng.seed=7100+index
	var noise := FastNoiseLite.new();noise.seed=410+index;noise.frequency=0.9;noise.fractal_octaves=3
	var stretch := Vector3(rng.randf_range(0.8,1.05),rng.randf_range(0.7,1.0),rng.randf_range(0.7,1.0))
	var planes := []
	for i in 9:
		var n := Vector3(rng.randfn(),rng.randfn()*0.8,rng.randfn()).normalized()
		planes.append(Plane(n,rng.randf_range(0.6,0.85)))
	var form := func(v: Vector3) -> Vector3:
		var p := v*(1.0+0.16*noise.get_noise_3dv(v))
		for plane in planes: p-=plane.normal*maxf(0.0,plane.distance_to(p))*0.9
		return p*stretch
	var near := sphere_mesh(2,form);var far := sphere_mesh(1,form)
	var hull := PackedVector3Array()
	for v in far.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if not hull.has(v): hull.append(v)
	return {"near":near,"far":far,"hull":hull}

static var stone: StandardMaterial3D
static func stone_material() -> StandardMaterial3D:
	if stone: return stone
	stone=StandardMaterial3D.new()
	var folder := "res://world/materials/nature/rock_boulder_dry_"
	for item in [["albedo_texture","diffuse.jpg"],["normal_texture","nor_gl.png"]]:
		var image := Image.load_from_file(folder+item[1])
		if image.get_width()>1024: image.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps(item[0]=="normal_texture");stone.set(item[0],ImageTexture.create_from_image(image))
	stone.normal_enabled=true;stone.normal_scale=1.2
	# Object space, not world space: the floating origin would slide the texture.
	stone.uv1_triplanar=true;stone.uv1_scale=Vector3.ONE*0.45
	stone.albedo_color=Color(0.36,0.37,0.36);stone.roughness=1.0
	return stone

static func sphere_mesh(divisions: int, form: Callable) -> ArrayMesh:
	var g := (1.0+sqrt(5.0))/2.0
	var points: Array[Vector3]=[]
	for v in [Vector3(-1,g,0),Vector3(1,g,0),Vector3(-1,-g,0),Vector3(1,-g,0),Vector3(0,-1,g),Vector3(0,1,g),Vector3(0,-1,-g),Vector3(0,1,-g),Vector3(g,0,-1),Vector3(g,0,1),Vector3(-g,0,-1),Vector3(-g,0,1)]: points.append(v.normalized())
	var faces := [0,11,5,0,5,1,0,1,7,0,7,10,0,10,11,1,5,9,5,11,4,11,10,2,10,7,6,7,1,8,3,9,4,3,4,2,3,2,6,3,6,8,3,8,9,4,9,5,2,4,11,6,2,10,8,6,7,9,8,1]
	for level in divisions:
		var next := [];var halves := {}
		for i in range(0,faces.size(),3):
			var m := []
			for k in 3:
				var a: int=faces[i+k];var b: int=faces[i+(k+1)%3];var key := Vector2i(mini(a,b),maxi(a,b))
				if not halves.has(key): halves[key]=points.size();points.append((points[a]+points[b]).normalized())
				m.append(halves[key])
			next.append_array([faces[i],m[0],m[2],faces[i+1],m[1],m[0],faces[i+2],m[2],m[1],m[0],m[1],m[2]])
		faces=next
	var tool := SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for v in points: tool.add_vertex(form.call(v))
	# Godot front faces wind clockwise.
	for i in range(0,faces.size(),3):
		for k in [0,2,1]: tool.add_index(faces[i+k])
	tool.generate_normals();tool.set_material(stone_material())
	return tool.commit()
