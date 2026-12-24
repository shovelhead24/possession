extends RefCounted
## A soldier at the wheel while the player is on the gun. Near enemies he keeps
## moving round them at a range the gun likes; otherwise he waits. The movement
## keys overrule him: he goes the way the player is looking.
const Ring := preload("res://world/terrain_drive_ring.gd")
const NEAR := 22.0
const FAR := 42.0
const SEES := 150.0
const LOOK := [5.0,11.0,18.0,26.0]
const TURNS := [0.0,.22,-.22,.45,-.45,.75,-.75,1.1,-1.1,1.55,-1.55,2.1,-2.1]
var squad: Node
var side := 1.0
var hold := false
var think := 0.0
var way := Vector3.ZERO
var pace := 0.0
var stuck := 0.0
var back := 0.0
var flipped := 0.0
var doing := "waiting"
## Seconds left to stop and let the player off the gun; a new order cancels it.
var let_out := 0.0
## For checks: a direction as from the movement keys.
var test_order := Vector2.ZERO

func order(arena: Node3D) -> Vector2:
	if test_order!=Vector2.ZERO: return test_order
	if arena.controller and arena.controller.using_controller: return arena.controller.move
	return Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))

func drive(car: RigidBody3D,delta: float) -> void:
	var arena: Node3D=squad.arena;var up := Ring.up_at(car.global_position)
	flipped=flipped+delta if car.global_basis.y.dot(up)<.35 else 0.0
	if flipped>2.5:
		flipped=0;var at := Ring.coordinates(car.position)
		squad.kit.place(Vector2(at.x,at.z),Ring.tangent_yaw(car.position,-car.global_basis.z));return
	if let_out>0:
		let_out-=delta;doing="stopping to let you out"
		if order(arena).length()>.3: let_out=0
		elif car.linear_velocity.length()<2.5: let_out=0;arena.on_foot.exit_vehicle();return
		else: way=Vector3.ZERO;think=0;car.driver_controls(false,false,true,0);return
	think-=delta
	if think<=0: think=.2;decide(arena,car,up)
	if way==Vector3.ZERO: car.driver_controls(false,false,true,0);stuck=0;return
	var ahead := (-car.global_basis.z).slide(up).normalized();var angle := ahead.signed_angle_to(way,up);var speed := car.linear_velocity.dot(ahead)
	if back>0:
		back-=delta;car.driver_controls(false,true,false,-signf(angle) if absf(angle)>.1 else side);return
	var limit := pace*lerpf(1.0,.45,clampf(absf(angle)/1.2,0,1))
	stuck=stuck+delta if absf(speed)<.9 else 0.0
	if stuck>1.6: stuck=0;back=1.5;side=-side
	if speed>limit+2.5: car.driver_controls(false,true,false,clampf(angle*1.7,-1,1))
	else: car.driver_controls(speed<limit,false,false,clampf(angle*1.7,-1,1))

func decide(arena: Node3D,car: RigidBody3D,up: Vector3) -> void:
	var told := order(arena);var wish := Vector3.ZERO
	if told.length()>.3:
		hold=false;var view: Basis=arena.camera.global_basis
		wish=(view.x*told.x+view.z*told.y).slide(up).normalized();pace=13.0;doing="going where you point"
	elif hold: doing="holding"
	else:
		var foe := nearest(arena,car)
		if foe:
			var to: Vector3=(foe.global_position-car.global_position).slide(up);var gap := to.length();to=to.normalized()
			wish=(to.cross(up)*side+to*clampf((gap-(NEAR+FAR)*.5)/14.0,-1.2,2.2)).normalized();pace=12.0 if gap>FAR else 9.0;doing="circling the enemy"
		else: doing="waiting"
	if wish==Vector3.ZERO: way=wish;return
	# The most open heading close to the one wanted.
	var ahead := (-car.global_basis.z).slide(up).normalized();var best := -INF;var chosen := 0.0
	for turn in TURNS:
		var path := wish.rotated(up,turn);var room := reach(arena,car,path,up)
		var score: float=room-absf(turn)*7.0-ahead.angle_to(path)*1.5
		if score>best: best=score;way=path;chosen=turn
	if absf(chosen)>1.4 and told.length()<=.3: side=-side
	if reach(arena,car,way,up)<9: pace=minf(pace,4.5)

func nearest(arena: Node3D,car: Node3D) -> Node3D:
	var found: Node3D;var gap := SEES
	for unit in arena.aliens.enemies:
		if is_instance_valid(unit) and not unit.dead and unit.global_position.distance_to(car.global_position)<gap: gap=unit.global_position.distance_to(car.global_position);found=unit
	return found

## Metres of drivable ground along a heading.
func reach(arena: Node3D,car: RigidBody3D,path: Vector3,up: Vector3) -> float:
	var last := car.global_position;var gone := 0.0;var space := arena.get_world_3d().direct_space_state;var side_step := path.cross(up)*1.15
	for distance in LOOK:
		var ground: Dictionary=arena.aliens.ground(car.global_position+path*distance)
		if ground.is_empty(): return gone
		var rise: float=(ground.position-last).dot(up);var run: float=distance-gone
		if gone>0 and (rise/run>.55 or rise/run<-.75): return gone
		for across in [-1.0,1.0]:
			var ray := PhysicsRayQueryParameters3D.create(last+up*.9+side_step*across,ground.position+up*.9+side_step*across,3);ray.exclude=[car.get_rid()]
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and (hit.normal.dot(up)<.7 or hit.collider.collision_layer&2): return gone+maxf(0,last.distance_to(hit.position)-3.0)
		last=ground.position;gone=distance
	return gone
