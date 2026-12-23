extends Node
const Ring=preload("res://world/terrain_drive_ring.gd")
enum Mode { PATROL, COMBAT, HOLD, HUNT }
var mode := Mode.PATROL
var manager: Node
var members: Array=[]
var captain: Node
var home := Vector3.ZERO
var last_known := Vector3.ZERO
var quiet := 300.0
var clock := 0.0
var sense_timer := 0.0
var sense_elapsed := 0.0
var order_timer := 0.0
var patrol_step := 0
var covering_team := 0
var claimed := {}
## Cover each member currently fights from: slot by unit.
var posts := {}
var leans := {}
var leaned := false
## Cover with no shot from either side, for a target near blind_from.
var blind: Array[Vector3]=[]
var blind_from := Vector3.INF
var blind_found := 0
var denied := false
var search_after := {}
var orders_usec := 0
var search_usec := 0
var lean_usec := 0
var assault_pairs=preload("res://world/aliens/assault_pairs.gd").new()
var flush=preload("res://world/aliens/flush_attack.gd").new()
func rocket_landed() -> void:flush.landed(self)
var authored := false
var authored_mode := 0
var patrol_speed := 1.25
var route: RefCounted
var route_target := Vector3.ZERO
func origin_shifted(delta: Vector3):
	home-=delta;last_known-=delta;route_target-=delta
	for unit in posts:posts[unit]-=delta
	leans.clear();blind.clear();flush.origin_shifted(delta)
	for pair in assault_pairs.pairs:pair.goal-=delta
	if route:route.origin_shifted(delta)
func configure_authored(record: Dictionary) -> void:
	authored=true;authored_mode=record.mode;patrol_speed=record.speed;home=preload("res://world/actor_store.gd").point(record.p)
	route=preload("res://world/actor_route.gd").new();route.configure(record)
	route_target=route.points[0]
func report_contact(point: Vector3) -> void:
	if authored_mode==2: return
	last_known=point;quiet=0;mode=Mode.COMBAT
func captain_alive() -> bool:
	return is_instance_valid(captain) and not captain.dead
func advance_memory(delta: float,contact: bool) -> void:
	quiet=0.0 if contact else quiet+delta
	if quiet>=300: mode=Mode.PATROL
	elif quiet>=30: mode=Mode.HUNT
	elif not contact and quiet>2: mode=Mode.HOLD
	else: mode=Mode.COMBAT
func _physics_process(delta: float) -> void:
	if manager.paused(): return
	if authored and mode==Mode.PATROL:
		for unit in members:
			if not unit.dead:
				route_target=route.step(unit.global_position,delta,3.5);break
	clock+=delta;sense_timer-=delta;order_timer-=delta;sense_elapsed+=delta
	if sense_timer<=0:
		sense_timer=.3;var contact=false
		for unit in members:
			if not unit.dead and unit.sees_player(): contact=true;last_known=unit.combat_target.global_position;break
		if authored_mode==2: contact=false;mode=Mode.PATROL;quiet=300
		else: advance_memory(sense_elapsed,contact)
		sense_elapsed=0;flush.watch(self)
		if contact: manager.active=true
	if order_timer<=0:
		order_timer=1.2;var began=Time.get_ticks_usec();issue_orders();orders_usec=Time.get_ticks_usec()-began
		if denied:order_timer=.1
func issue_orders() -> void:
	claimed.clear();leaned=false;denied=false;posts=live_posts();covering_team=int(clock/4.5)%2
	flush.plan(self)
	var paired=assault_pairs.orders(self)
	for i in range(members.size()):
		var unit=members[i]
		if unit.dead: continue
		unit.crouch_order=false;unit.routed=not captain_alive() and mode!=Mode.PATROL and members.size()>1
		if unit.routed:
			var up=Ring.up_at(unit.global_position)
			var away=(unit.global_position-last_known).slide(up)
			if away.length()<.1: away=Vector3.RIGHT
			away=away.normalized().rotated(up,(i-2)*.36)
			unit.order(unit.global_position+away*22,4.8,"Flee");continue
		if flush.claims(unit):flush.command(self,unit);continue
		if paired.has(unit):
			var command=paired[unit];unit.order(command.point,command.speed,command.gait);unit.crouch_order=command.get("crouch",false)
			if command.has("arrive"):unit.arrive=command.arrive
			continue
		match mode:
			Mode.PATROL:
				if authored:
					var anchor=home if authored_mode==1 else route_target
					var formation=Vector3.ZERO if members.size()==1 else Vector3((i%2)*3,0,int(i/2)*3)
					unit.order(anchor+Ring.tangent_basis(anchor,0)*formation,0.0 if authored_mode==1 or route.holding() else patrol_speed,"Walk")
					continue
				var angle=float(int(clock/18)%4)*PI/2;var offset=Vector3(cos(angle),0,sin(angle))*9
				var formation=Vector3((i%2)*3-1.5,0,int(i/2)*3)
				unit.order(home+Ring.tangent_basis(home,0)*(offset+formation),1.25,"Walk")
			Mode.HUNT:
				# Alternating pairs advance; the other pair keeps its current position.
				if i%2==covering_team:
					unit.order(unit.global_position,0,"Crouch");unit.crouch_order=true
				else:
					var advance=(last_known-unit.global_position).limit_length(12)
					var destination=unit.global_position+advance
					if destination.distance_to(last_known)<5: destination=last_known+Ring.tangent_basis(last_known,0)*Vector3(sin(clock*.12+i),0,cos(clock*.12+i))*7
					unit.order(cover_near(destination,last_known,unit,13),1.65,"Walk");unit.crouch_order=true
			_:
				if unit.elite:
					if last_known.distance_to(home)<17 and unit.global_position.distance_to(last_known)<24 and quiet<2:
						unit.order(last_known,5.2,"Run")
					else:
						fight_from_cover(unit,home,18,2.3)
				else:
					var toward=(last_known-home).slide(Ring.up_at(home)).normalized()
					var flank=toward.cross(Ring.up_at(home))*(i-2.5)*3
					var destination=last_known-toward*(14+i*1.7)+flank
					fight_from_cover(unit,destination,10,2.8)
func live_posts() -> Dictionary:
	var result={}
	if mode==Mode.PATROL:return result
	for unit in members:
		if posts.has(unit) and not unit.dead and not unit.routed:result[unit]=posts[unit]
	return result
func rids() -> Array[RID]:
	var ids: Array[RID]=[]
	for member in members: ids.append(member.get_rid())
	return ids
## Hold cover near a point. Without any, behave as before: go there and crouch.
func fight_from_cover(unit: Node,point: Vector3,radius: float,speed: float) -> void:
	# Keep a post that still works. Swapping rocks every order means never firing.
	if not post_holds(unit) or (unit.elite and posts[unit].distance_to(point)>radius*1.5):
		posts.erase(unit)
		var slot=cover_near(point,last_known,unit,radius)
		if slot!=point:posts[unit]=slot
		elif not unit.elite:
			# Nothing where the squad wants to be: stop at cover on the way.
			slot=cover_ahead(unit,unit.global_position+(point-unit.global_position).limit_length(8))
			if slot!=Vector3.INF:posts[unit]=slot
	if posts.has(unit):
		var command=post_order(unit)
		unit.order(command.point,maxf(command.speed,speed) if command.moving else command.speed,command.gait);unit.crouch_order=command.crouch
		if command.has("arrive"):unit.arrive=command.arrive
	else:unit.order(point,speed,"Run");unit.crouch_order=true
## Hiding where nobody can shoot back is not a position. Try elsewhere until the
## target has moved enough for the answer to change.
func is_blind(slot: Vector3) -> bool:
	if blind_from.distance_squared_to(last_known)>9.0:blind_from=last_known;blind.clear()
	return blind.any(func(other):return other.distance_squared_to(slot)<.25)
func post_holds(unit: Node) -> bool:
	if not posts.has(unit):return false
	if is_blind(posts[unit]):return false
	var left: float=posts[unit].distance_to(last_known)
	if left<7 or (not unit.elite and left>FIRING_RANGE):return false
	return manager.cover.obscures(posts[unit],last_known,rids())
## Remembered until the soldier or the target moves.
func lean_point(unit: Node,slot: Vector3) -> Vector3:
	var known=leans.get(unit,{})
	if known.is_empty() or known.slot.distance_to(slot)>.5 or known.threat.distance_to(last_known)>1.5:
		# One search per round of orders. The others keep their heads down.
		if leaned:return Vector3.INF
		leaned=true;var began=Time.get_ticks_usec()
		known={"slot":slot,"threat":last_known,"out":manager.cover.peek(slot,last_known,rids(),1.7 if unit.elite else 1.05)}
		leans[unit]=known
		if known.out==Vector3.INF:blind.append(slot);blind_found+=1
		lean_usec=maxi(lean_usec,Time.get_ticks_usec()-began)
	return known.out
## Hidden, then out to one side to fire, then back. Members take turns.
func post_order(unit: Node) -> Dictionary:
	var slot: Vector3=posts[unit]
	if unit.global_position.distance_to(slot)>6:
		return {"point":slot,"speed":2.8,"gait":"Run","crouch":false,"moving":true}
	if (int(clock/2.4)+members.find(unit))%2==0:
		var out=lean_point(unit,slot)
		if out!=Vector3.INF:return {"point":out,"speed":2.4,"gait":"Walk","crouch":false,"moving":false,"arrive":.35}
	return {"point":slot,"speed":2.4,"gait":"Walk","crouch":true,"moving":false,"arrive":.35}
## Next cover for a bounding advance: in reach, not on top of the target. From
## open ground a rock just behind counts too; from cover only a closer one does.
## Returns INF when there is nothing.
const REACH=32.0
## Grunts see 42 m. Cover beyond this only hides them, so they keep coming.
const FIRING_RANGE=37.0
func cover_ahead(unit: Node,point: Vector3) -> Vector3:
	if search_after.get(unit,0.0)>clock:return Vector3.INF
	# One search per round of orders; the next round follows shortly.
	if leaned:denied=true;return Vector3.INF
	leaned=true
	var began=Time.get_ticks_usec();var found=find_ahead(unit,point)
	if found==Vector3.INF:search_after[unit]=clock+2.5
	search_usec=maxi(search_usec,Time.get_ticks_usec()-began);return found
func find_ahead(unit: Node,point: Vector3) -> Vector3:
	var ids=rids()
	var from=unit.global_position;var gap=from.distance_to(last_known)
	var limit=minf(FIRING_RANGE,gap-3 if post_holds(unit) else gap+8);var found=[]
	for i in manager.cover.hiding_from(last_known,FIRING_RANGE):
		var slot: Vector3=manager.cover.slots[i]
		if claimed.has(i) or slot.distance_to(from)>REACH:continue
		if is_blind(slot):continue
		var left=slot.distance_to(last_known)
		if left>limit:continue
		# Never run past the target to reach a rock. Routes follow a 4 m grid
		# and bend several metres off this line, hence the wide margin.
		if gap<18 and slot.distance_to(from)>8:continue
		if Geometry3D.get_closest_point_to_segment(last_known,from,slot).distance_to(last_known)<minf(15,gap-1):continue
		var taken=false
		for other in posts:
			if other!=unit and posts[other].distance_to(slot)<1.5:taken=true;break
		if not taken:found.append([slot.distance_squared_to(point),i])
	# Nearest first, so usually one or two sight tests settle it.
	found.sort()
	for entry in found.slice(0,6):
		var slot: Vector3=manager.cover.slots[entry[1]]
		if manager.cover.obscures(slot,last_known,ids):claimed[entry[1]]=unit;return slot
	return Vector3.INF
func cover_near(point: Vector3,threat: Vector3,unit: Node,radius: float) -> Vector3:
	var best=point;var score=radius*radius;var best_index=-1;var ids: Array[RID]=[]
	for member in members: ids.append(member.get_rid())
	for i in range(manager.cover.slots.size()):
		var slot=manager.cover.slots[i];var distance=slot.distance_squared_to(point)
		if distance>=score or claimed.has(i) or is_blind(slot): continue
		if manager.cover.obscures(slot,threat,ids): best=slot;score=distance;best_index=i
	if best_index>=0: claimed[best_index]=unit
	return best
