extends Node
## Stands the planned boulders up inside the baked landscapes at load. They are
## children of the landscape, so its crater clearing and undo apply to them, and
## the saved scenes and landscape edits stay as they are.
const Ring = preload("res://world/terrain_drive_ring.gd")
const Plan = preload("res://world/landscape_boulder_plan.gd")
const Corridor = preload("res://world/corridor_scenery.gd")
const NEAR := 220.0
const VIEW := 2500.0
var arena: Node3D
var batches: Array = []
var count := 0
var clock := 0.0

## Call right after the landscape editor starts, before it applies saved edits.
func setup(owner_arena: Node3D) -> void:
	arena=owner_arena
	var began := Time.get_ticks_msec()
	for area in Plan.AREAS:
		for site in arena.showcase_edits.sites:
			if site.info.id!=area.site: continue
			stand(site.node,site.source,Plan.build(area,site.source,Plan.solids_near(site.node,site.info,area,Ring)))
	arena.showcase_edits.refresh_scatter()
	print("LANDSCAPE_BOULDERS ",count," ms ",Time.get_ticks_msec()-began)

func stand(landscape: Node3D, source: RefCounted, rocks: Array) -> void:
	var shapes: Array=Corridor.boulders()
	for kind in shapes.size():
		var members := rocks.filter(func(rock): return rock.shape==kind)
		if members.is_empty(): continue
		var draw := MultiMeshInstance3D.new();var body := StaticBody3D.new()
		body.collision_layer=2;body.collision_mask=2
		draw.multimesh=MultiMesh.new();draw.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		draw.multimesh.mesh=shapes[kind].far;draw.multimesh.instance_count=members.size()
		var box := AABB()
		for i in members.size():
			var rock: Dictionary=members[i]
			var at := Ring.point(rock.p.x,source.surface_height(rock.p)-rock.radius*(rock.sink-0.55),rock.p.y)
			var pose := landscape.global_transform.affine_inverse()*Transform3D(Basis(Ring.up_at(at),rock.yaw)*Ring.tangent_basis(at,0.0),at)
			var hull := ConvexPolygonShape3D.new();var points := PackedVector3Array(shapes[kind].hull)
			for k in points.size(): points[k]*=rock.radius
			hull.points=points
			var shape := CollisionShape3D.new();shape.shape=hull;shape.transform=pose
			shape.set_meta("cover_radius",rock.radius);body.add_child(shape)
			draw.multimesh.set_instance_transform(i,Transform3D(pose.basis.scaled(Vector3.ONE*rock.radius),pose.origin))
			box=AABB(pose.origin,Vector3.ZERO) if i==0 else box.expand(pose.origin)
		draw.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		draw.visibility_range_end=VIEW
		# The landscape editor pairs each drawn batch with the body after it.
		landscape.add_child(draw);landscape.add_child(body)
		batches.append({"node":draw,"body":body,"bounds":box,"shape":kind,"near":false});count+=members.size()

func _process(delta: float) -> void:
	clock-=delta
	if clock>0.0 or not arena or not arena.camera: return
	clock=0.25
	for batch in batches:
		var local: Vector3=batch.node.to_local(arena.camera.global_position)
		var near: bool=local.distance_to(local.clamp(batch.bounds.position,batch.bounds.end))<NEAR
		if near!=batch.near:
			batch.near=near;batch.node.multimesh.mesh=Corridor.boulders()[batch.shape]["near" if near else "far"]
