# see .decisions/combat.md#squads-hold-working-cover
extends RefCounted
const Ring=preload("res://world/terrain_drive_ring.gd")
const FORGE_LIMIT=64
## Boulders below this do not hide a crouching soldier.
const BOULDER_RADIUS=1.3
const BOULDER_RANGE=110.0
const POSTS=8
var manager: Node
var slots: Array[Vector3]=[]
## Centre of the boulder behind which each slot stands, by slot index.
var shields={}
var use_boulders=true
## Checked standing points by boulder index, in ring coordinates so that origin
## shifts leave them valid. Emptied when the ground is edited.
var boulder_posts={}
var waiting: Array=[]
var building={}
## Large boulders only: [index, position]. Filled once.
var large: Array=[]
## Boulder centre in ring coordinates. Asking the terrain for a height is slow.
var centres={}
## Slots that hide someone from one threat, shared by the whole squad.
var shortlist: Array[int]=[]
var short_threat=Vector3.INF
var short_size=-1
var refresh_usec=0
var step_usec=0
var ground_revision=-1

func refresh() -> void:
	var began=Time.get_ticks_usec()
	slots.clear();shields.clear();short_size=-1
	add_forge_slots()
	if use_boulders:add_boulder_slots()
	refresh_usec=maxi(refresh_usec,Time.get_ticks_usec()-began)

## Slots between 9 m and `reach` of the threat with a boulder in between.
func hiding_from(threat: Vector3,reach: float) -> Array[int]:
	if short_size==slots.size() and short_threat.distance_squared_to(threat)<1.0:return shortlist
	shortlist.clear();short_threat=threat;short_size=slots.size()
	for i in slots.size():
		var left=slots[i].distance_squared_to(threat)
		if left>81.0 and left<reach*reach and faces(i,threat):shortlist.append(i)
	return shortlist

func add_forge_slots() -> void:
	var forge=manager.arena.forge
	if forge.revision!=forge.store.revision: forge.reindex()
	for id in forge.nearby(manager.arena.camera.global_position,140):
		var record=forge.by_id[id];var pose=preload("res://world/forge_store.gd").pose(record)
		var size=preload("res://world/forge_parts.gd").get_part(record.kind).size
		for offset in [Vector3(size.x*.5+1,0,0),Vector3(-size.x*.5-1,0,0),Vector3(0,0,size.z*.5+1),Vector3(0,0,-size.z*.5-1)]:
			var ground=manager.ground(pose.origin+pose.basis*offset)
			if not ground.is_empty() and manager.clear_body(ground.position,1.3): slots.append(ground.position)
			if slots.size()>=FORGE_LIMIT: return

func scenery() -> Node:
	var corridor=manager.arena.get("corridor")
	return corridor.scenery if is_instance_valid(corridor) else null

func add_boulder_slots() -> void:
	waiting.clear();building={}
	var source=scenery()
	if not is_instance_valid(source):return
	if ground_revision!=manager.arena.destruction.applied_revision:
		ground_revision=manager.arena.destruction.applied_revision;boulder_posts.clear();building={}
	var c=Ring.coordinates(manager.arena.camera.global_position);var eye=Vector2(c.x,c.z)
	if large.is_empty():
		for i in source.plan.rocks.size():
			if source.plan.rocks[i].radius>=BOULDER_RADIUS:large.append([i,source.plan.rocks[i].p])
	for entry in large:
		if eye.distance_squared_to(entry[1])>BOULDER_RANGE*BOULDER_RANGE:continue
		var i: int=entry[0]
		if not boulder_posts.has(i):waiting.append(i);continue
		var centre=centre_of(source,i)
		for at in boulder_posts[i]:shields[slots.size()]=centre;slots.append(Ring.point(at.x,at.y,at.z))
	waiting.sort_custom(func(a,b):return eye.distance_squared_to(source.plan.rocks[a].p)<eye.distance_squared_to(source.plan.rocks[b].p))

func step() -> void:
	if waiting.is_empty() or not use_boulders:return
	var began=Time.get_ticks_usec();survey();step_usec=maxi(step_usec,Time.get_ticks_usec()-began)

## One side of one boulder per physics tick, so new ground never stalls a frame.
func centre_of(source: Node,index: int) -> Vector3:
	if not centres.has(index):
		var p: Vector2=source.plan.rocks[index].p;centres[index]=Vector3(p.x,source.land.surface_height(p),p.y)
	var at: Vector3=centres[index];return Ring.point(at.x,at.y,at.z)

func survey() -> void:
	var source=scenery()
	if not is_instance_valid(source):waiting.clear();return
	var i: int=waiting[0];var rock=source.plan.rocks[i]
	var centre=centre_of(source,i)
	if building.get("rock",-1)!=i:building={"rock":i,"next":0,"posts":[]}
	if not manager.arena.streamer.ready_at(centre):waiting.pop_front();return
	if source.rock_stands(i):
		var angle=TAU*building.next/POSTS
		for gap in [.6,1.0]:
			var out=Vector2(cos(angle),sin(angle))*(rock.radius+gap)
			var ground=manager.ground(centre+Ring.tangent_basis(centre,0)*Vector3(out.x,0,out.y))
			if ground.is_empty() or not manager.clear_body(ground.position,1.95):continue
			building.posts.append(Ring.coordinates(ground.position));shields[slots.size()]=centre;slots.append(ground.position);break
		building.next+=1
		if building.next<POSTS:return
	boulder_posts[i]=building.posts;building={};waiting.pop_front()

## Cheap test before a ray: is the boulder between this slot and the threat?
func faces(index: int, threat: Vector3) -> bool:
	if not shields.has(index):return true
	return (shields[index]-slots[index]).normalized().dot((threat-slots[index]).normalized())>.8

func obscures(point: Vector3, threat: Vector3, ids: Array[RID]) -> bool:
	return blocked(point,threat,ids,.65)

func blocked(point: Vector3, threat: Vector3, ids: Array[RID], height: float) -> bool:
	var origin=point+Ring.up_at(point)*height
	var ray=PhysicsRayQueryParameters3D.create(origin,threat+Ring.up_at(threat)*1.0,7);ray.exclude=ids
	var hit=manager.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.position.distance_to(threat)>2.0

## Nearest standing point beside `slot` with a clear shot, or INF.
func peek(slot: Vector3, threat: Vector3, ids: Array[RID], eye: float) -> Vector3:
	var up=Ring.up_at(slot);var toward=(threat-slot).slide(up)
	if toward.length()<.1:return Vector3.INF
	var across=toward.normalized().cross(up)
	for distance in [1.2,2.0,2.8,3.6,4.4]:
		for side in [1.0,-1.0]:
			# Sight first: it is far cheaper than finding the ground.
			var spot=slot+across*side*distance
			if blocked(spot,threat,ids,eye):continue
			var ground=manager.ground(spot)
			if ground.is_empty() or blocked(ground.position,threat,ids,eye):continue
			if manager.clear_body(ground.position,1.95):return ground.position
	return Vector3.INF
