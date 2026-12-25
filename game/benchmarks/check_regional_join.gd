extends SceneTree
## Real DEM and rendered triangles, no player layouts or desktop launcher.
const Source = preload("res://world/terrain_baseline_source.gd")
const Back = preload("res://world/terrain_drive_backdrop.gd")
const Stream = preload("res://world/terrain_drive_stream.gd")
const Landing = preload("res://world/performance_ring_landing.gd")
const Origin = preload("res://world/performance_floating_origin.gd")
const Ring = preload("res://world/terrain_drive_ring.gd")
const Cuts = preload("res://world/terrain_drive_cuts.gd")
const Recipe = preload("res://world/sdf_recipe.gd")

class Arena extends Node3D:
	var source = Source.new()
	var tile_entries = {}
	var destruction
	var camera = Camera3D.new()
	var vehicle_kit = {"driving":true, "car":Node3D.new()}
	var ring_landing = Landing.new()
	var streamer = Stream.new()
	var backdrop = Back.new()
	var ready_to_play = false
	var showcases
	var cloud_review = {"viewpoints":{"active":false}}
	var on_foot = Node3D.new()

var failures := 0
var arena := Arena.new()
var origin := Origin.new()

func _initialize():
	create_timer(120).timeout.connect(func():push_error("Regional join timeout");quit(1))
	run.call_deferred()

func expect(ok: bool, label: String):
	if not ok:
		if failures < 8: push_error(label)
		failures += 1

func ray(x: float, z: float, height: float, mask: int) -> float:
	var query := PhysicsRayQueryParameters3D.create(Ring.point(x,height+80,z),Ring.point(x,height-80,z),mask)
	var hit := arena.get_world_3d().direct_space_state.intersect_ray(query)
	return Ring.coordinates(hit.position).y if hit else INF

func add_body(mesh: Mesh, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	shape.shape.backface_collision = true
	body.collision_layer = layer
	body.position = -Ring.offset()
	body.add_child(shape)
	arena.add_child(body)
	return body

func mesh_of(data: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.vertices
	arrays[Mesh.ARRAY_INDEX] = data.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func check_side(x: float):
	var dir := signf(x)
	var z := 220.0
	var h := arena.source.surface_height(Vector2(x,z))
	var stream: Stream = arena.streamer
	var key := stream.key_at(Ring.point(x-dir*10,h,z))
	expect(stream.valid_key(key) and not stream.valid_key(key+Vector2i(int(dir),0)), "Unexpected last key")
	var data := stream.build(key)
	var tile := add_body(mesh_of(data),1)
	var cross_point := Ring.point(x,h,z)
	arena.vehicle_kit.car.position = Ring.point(x-dir*120,h,z)
	arena.ring_landing._process(0.0)
	await physics_frame
	await physics_frame
	expect(not stream.ready_at(cross_point), "Regional body incorrectly owns the absent home tile")
	arena.tile_entries[key] = {"body":tile}
	for pass_id in 2:
		if pass_id == 1:
			origin.rebase(Ring.point(x,h,z))
			await physics_frame
			await physics_frame
		for distance in [-30.0,-12.0,-1.0,-0.05,0.05,1.0,12.0,30.0]:
			var arc: float = x + dir * distance
			var ground := ray(arc,z,h,1)
			expect(is_finite(ground) and stream.ready_at(Ring.point(arc,h,z)), "No crossing support at %s" % arc)
			if distance > 0.0:
				expect(absf(ground-ray(arc,z,h,4)) < .03, "Visual and collision heights differ")
		var jump := absf(ray(x-dir*.05,z,h,1)-ray(x+dir*.05,z,h,1))
		expect(jump < .10, "Ground step at %s = %s" % [x,jump])
		print("REGIONAL_CROSSING arc=",x," rebase=",pass_id," step_m=",jump)
	# Exercise the real edit builder near the edge without writing any save.
	var cuts := Cuts.new()
	cuts.source = arena.source
	var blast_x := x-dir*24
	var ground := ray(blast_x,z,h,1)
	var crater := Recipe.feature("carve", Vector3(blast_x,ground+0.9,z))
	crater.radius = 3.0
	cuts.cuts = [crater]
	var edited := add_body(mesh_of(cuts.rebuild(data,key)),8)
	await physics_frame
	await physics_frame
	expect(ray(blast_x,z,h,8) < ground-0.1, "Crater did not deform the final tile")
	expect(absf(ray(x-dir*.05,z,h,8)-ray(x+dir*.05,z,h,1)) < .10, "Edit broke boundary")
	cuts.cuts = []
	var restored := cuts.rebuild(arena.source.build_tile(key),key)
	expect(restored.vertices == data.vertices and restored.indices == data.indices, "Base changed after reload")
	edited.free()
	tile.free()
	arena.tile_entries.erase(key)
	# Follow the rolling collision window into unmodified regional terrain.
	for i in range(1,26):
		var arc := x + dir * (i*180.0)
		var query := PhysicsRayQueryParameters3D.create(Ring.point(arc,2500,z), Ring.point(arc,-500,z), 4)
		var hit := arena.get_world_3d().direct_space_state.intersect_ray(query)
		expect(not hit.is_empty(), "Missing background at %s" % arc)
		if hit.is_empty(): continue
		arena.vehicle_kit.car.position = hit.position
		arena.ring_landing._process(0.0)
		await physics_frame
		await physics_frame
		var height := Ring.coordinates(hit.position).y
		expect(stream.ready_at(hit.position), "Missing support at %s" % arc)
		expect(absf(ray(arc,z,height,1)-height)<.03, "Support mismatch at %s" % arc)
		expect(arena.ring_landing.regions.size() <= 4, "Unbounded support count")

func run():
	Ring.reset_origin()
	root.add_child(arena)
	arena.source.curve_to_ring = true
	if not arena.source.initialize():
		push_error("Missing DEM")
		quit(1)
		return
	arena.source.identity = (arena.source.identity+"regional-join-test").sha256_text()
	for child in [arena.camera,arena.vehicle_kit.car,arena.on_foot,arena.backdrop,arena.streamer,arena.ring_landing,origin]:
		arena.add_child(child)
		child.set_process(false)
		child.set_physics_process(false)
	origin.setup(arena)
	var bg: Back = arena.backdrop
	bg.arena = arena
	bg.arena_extent = 0.0
	bg._load_dem()
	bg._load_patches()
	bg._mat = ShaderMaterial.new()
	bg._build_arena_band()
	arena.streamer.setup(arena)
	arena.ring_landing.setup(arena)
	var join = bg.regional_join
	expect(join.limits == Vector2(-41200,48600), "Recheck the installed Millstreet coverage")
	var count := 0
	for i in join.vertices.size():
		var at := Ring.Frame.coordinates(join.vertices[i])
		if absf(join.outside(at.x)) > .5: continue
		var arc: float = join.limits.x if at.x < 0.0 else join.limits.y
		var point := Vector2(arc,at.z)
		var expected := Ring.Frame.position(arc,arena.source.surface_height(point),point.y)
		expect(expected.distance_to(join.vertices[i]) < .01, "Unmatched vertex %s" % point)
		count += 1
	expect(count == 12502, "Missing a full-resolution edge row")
	for section in bg.bands: add_body(section.mesh,4)
	for edge in [join.limits.x,join.limits.y]:
		await check_side(edge)
	print("REGIONAL_JOIN vertices=",count," failures=",failures)
	arena.free()
	Ring.reset_origin()
	quit(int(failures > 0))
