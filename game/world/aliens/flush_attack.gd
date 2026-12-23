# see .decisions/combat.md#rocket-answers-camping
extends RefCounted
## Rocket, then rush. A target that stays in one place, seen or hidden, draws
## the squad's rocket. When it lands, two riflemen push in from either side
## while the rest cover. A squad without a rocket never leaves WAIT.
const Ring=preload("res://world/terrain_drive_ring.gd")
enum Phase { WAIT, AIM, SHOT, PUSH }
## Seconds in one place, and how far still counts as the same place.
const PATIENCE=5.0
const SAME_PLACE=4.5
const STAND_OFF=28.0
const PUSH_TIME=7.0
const REST=8.0
var phase := Phase.WAIT
var gunner: Node
var spot := Vector3.INF
var since := 0.0
var until := 0.0
var next := 0.0
## Goal of each rifleman in the rush. INF until a place is found.
var pushes := {}
## Rounds of orders spent beside cover without a line to the target.
var tries := 0
var rockets := 0
var rushes := 0

func origin_shifted(delta: Vector3) -> void:
	if spot!=Vector3.INF:spot-=delta
	for unit in pushes:
		if pushes[unit]!=Vector3.INF:pushes[unit]-=delta

func able(unit: Node) -> bool:
	return is_instance_valid(unit) and not unit.dead and not unit.routed and not unit.has_meta("trex_held")

func claims(unit: Node) -> bool:
	return unit==gunner or pushes.has(unit)

## Called with every look around: how long has the target been in one place?
func watch(squad: Node) -> void:
	if squad.mode==squad.Mode.PATROL:spot=Vector3.INF;return
	if spot==Vector3.INF or spot.distance_to(squad.last_known)>SAME_PLACE:spot=squad.last_known;since=squad.clock

func plan(squad: Node) -> void:
	gunner=null
	for unit in squad.members:
		if able(unit) and unit.get("rocketeer")==true:gunner=unit;break
	if squad.mode==squad.Mode.PATROL or not squad.captain_alive():
		phase=Phase.WAIT;pushes.clear()
		if squad.mode==squad.Mode.PATROL:gunner=null
		return
	for unit in pushes.keys():
		if not able(unit):pushes.erase(unit)
	match phase:
		Phase.WAIT:
			if gunner and squad.clock>=next and spot!=Vector3.INF and squad.clock-since>=PATIENCE:
				phase=Phase.AIM;until=squad.clock+12;tries=0
		Phase.AIM:
			if not gunner or squad.clock>=until:rest(squad,4.0)
		Phase.SHOT:
			# The gunner fell, or the rocket never came down.
			if squad.clock>=until or (not gunner and squad.manager.get_tree().get_nodes_in_group("enemy_rockets").is_empty()):rest(squad,REST)
		Phase.PUSH:
			if squad.clock>=until:rest(squad,REST)

func rest(squad: Node,time: float) -> void:
	phase=Phase.WAIT;pushes.clear();next=squad.clock+time

## The gunner asks before charging, and reports the charge and the impact.
func wants_rocket(unit: Node) -> bool:return phase==Phase.AIM and unit==gunner
func charging(squad: Node,time: float) -> void:
	phase=Phase.SHOT;until=squad.clock+time+6
func landed(squad: Node) -> void:
	rockets+=1
	if phase!=Phase.SHOT or not squad.captain_alive():return
	phase=Phase.PUSH;until=squad.clock+PUSH_TIME;pushes.clear()
	var near=[]
	for unit in squad.members:
		if able(unit) and not unit.elite and unit!=gunner and unit.global_position.distance_to(squad.last_known)>16:
			near.append([unit.global_position.distance_to(squad.last_known),squad.members.find(unit)])
	near.sort()
	for entry in near.slice(0,2):
		var unit=squad.members[entry[1]];pushes[unit]=Vector3.INF;squad.search_after.erase(unit)
	if not pushes.is_empty():rushes+=1
	squad.order_timer=0

func command(squad: Node,unit: Node) -> void:
	if unit==gunner:lead_gunner(squad);return
	unit.tactical_role="RUSH"
	if pushes[unit]==Vector3.INF:
		var up=Ring.up_at(squad.last_known);var back=(unit.global_position-squad.last_known).slide(up).normalized()
		# One from each side, so one rock cannot hide the target from both.
		var side=1.0 if pushes.keys().find(unit)==0 else -1.0
		var place=squad.last_known+back.rotated(up,side*.75)*13
		var point=unit.global_position+(place-unit.global_position).limit_length(16)
		var slot=squad.cover_ahead(unit,point)
		if slot==Vector3.INF:
			if squad.denied:unit.order(unit.global_position,0,"Idle");return
			pushes[unit]=point;squad.posts.erase(unit)
		else:pushes[unit]=slot;squad.posts[unit]=slot
	if unit.global_position.distance_to(pushes[unit])>2.0:unit.order(pushes[unit],4.2,"Run");return
	if squad.post_holds(unit):follow(unit,squad.post_order(unit))
	else:unit.order(unit.global_position,0,"Idle")

func follow(unit: Node,command_given: Dictionary) -> void:
	unit.order(command_given.point,command_given.speed,command_given.gait);unit.crouch_order=command_given.crouch
	if command_given.has("arrive"):unit.arrive=command_given.arrive

## Behind something, well back, until told to fire. Then a step out and a shot.
func lead_gunner(squad: Node) -> void:
	gunner.tactical_role="ROCKET"
	if gunner.charge>0 or phase==Phase.SHOT:gunner.order(gunner.global_position,0,"Idle");return
	if phase==Phase.AIM:
		gunner.tactical_role="ROCKET AIM"
		if gunner.clear_shot():gunner.order(gunner.global_position,0,"Idle");return
		if tries<4 and squad.post_holds(gunner) and gunner.global_position.distance_to(squad.posts[gunner])<8:
			var out=squad.lean_point(gunner,squad.posts[gunner])
			if out!=Vector3.INF:
				# A rifle fires from the rock's edge. A rocket needs room beside it,
				# and more each time the rock is still in the way.
				var side=(out-squad.posts[gunner]).normalized()
				gunner.order(out+side*(.7+.8*tries),2.6,"Walk");gunner.arrive=.35
				if gunner.global_position.distance_to(gunner.destination)<.5:tries+=1
				return
		# Nothing in the way of the walk but the target: close in until it is seen.
		var toward=(squad.last_known-gunner.global_position).slide(Ring.up_at(gunner.global_position))
		gunner.order(gunner.global_position+toward.normalized()*minf(7,maxf(0,toward.length()-16)),2.8,"Run");return
	var from=squad.home if squad.home.distance_to(squad.last_known)>8 else gunner.global_position
	var away=(from-squad.last_known).slide(Ring.up_at(from)).normalized()
	squad.fight_from_cover(gunner,squad.last_known+away*STAND_OFF,12,2.8)
	# No reason to lean out with nothing to fire.
	if squad.posts.has(gunner) and gunner.global_position.distance_to(squad.posts[gunner])<6:
		gunner.order(squad.posts[gunner],2.4,"Walk");gunner.arrive=.35;gunner.crouch_order=true
