extends RefCounted
const Ring=preload("res://world/terrain_drive_ring.gd")
var pairs: Array=[]
func eligible(unit: Node) -> bool:
	return is_instance_valid(unit) and not unit.dead and not unit.elite and not unit.routed and not unit.has_meta("trex_held")
func orders(squad: Node) -> Dictionary:
	var result={}
	for unit in squad.members:
		unit.tactical_role="";unit.tactical_partner=null
	if not squad.captain_alive() or squad.mode not in [squad.Mode.COMBAT,squad.Mode.HUNT] or squad.quiet>60:
		pairs.clear();return result
	var used={}
	for pair in pairs.duplicate():
		if not eligible(pair.a) or not eligible(pair.b) or squad.flush.claims(pair.a) or squad.flush.claims(pair.b) or pair.a.global_position.distance_to(pair.b.global_position)>40:
			pairs.erase(pair);continue
		used[pair.a]=true;used[pair.b]=true
	# Contact (sight or incoming damage) triggers cooperation, not route markers.
	if squad.quiet<2:
		while true:
			var best_a: Node;var best_b: Node;var distance=18.0*18.0
			for a in squad.members:
				if not eligible(a) or used.has(a) or squad.flush.claims(a): continue
				for b in squad.members:
					if a==b or not eligible(b) or used.has(b) or squad.flush.claims(b): continue
					var d=a.global_position.distance_squared_to(b.global_position)
					if d<distance: distance=d;best_a=a;best_b=b
			if not best_a: break
			pairs.append({"a":best_a,"b":best_b,"mover":best_a,"goal":best_a.global_position,"until":squad.clock,"started":false})
			used[best_a]=true;used[best_b]=true
	for pair in pairs:
		var mover=pair.mover
		var arrived=mover.global_position.distance_to(pair.goal)<2
		if not pair.started or arrived or squad.clock>=pair.until:
			if pair.started: pair.mover=pair.b if mover==pair.a else pair.a
			mover=pair.mover
			var toward=(squad.last_known-mover.global_position).slide(Ring.up_at(mover.global_position))
			# Stop advancing at weapon range; don't leapfrog straight into the target.
			var step=toward.normalized()*minf(8,maxf(0,toward.length()-12))
			var ahead=squad.cover_ahead(mover,mover.global_position+step)
			# Its turn to search comes next round. Until then, stay put.
			var waiting: bool=ahead==Vector3.INF and squad.denied
			if waiting:pair.goal=mover.global_position
			elif ahead!=Vector3.INF:
				pair.goal=ahead;squad.posts[mover]=ahead
			elif squad.post_holds(mover):
				# No better rock ahead: stay on this one rather than leave cover.
				pair.goal=squad.posts[mover]
			else:
				squad.posts.erase(mover)
				pair.goal=squad.cover_near(mover.global_position+step,squad.last_known,mover,4)
			# Long enough to reach the next rock; a blocked runner still hands over.
			pair.until=squad.clock+clampf(mover.global_position.distance_to(pair.goal)/2.8+2,6,13);pair.started=not waiting
		var cover=pair.b if mover==pair.a else pair.a
		# Covering fire comes from behind something whenever there is something.
		if not squad.post_holds(cover):
			var slot=squad.cover_ahead(cover,cover.global_position)
			if slot==Vector3.INF:squad.posts.erase(cover)
			else:squad.posts[cover]=slot
		mover.tactical_role="PAIR ADVANCE";cover.tactical_role="PAIR COVER"
		mover.tactical_partner=cover;cover.tactical_partner=mover
		# With nowhere better to go, the mover fights from its rock as well.
		var staying: bool=squad.post_holds(mover) and mover.global_position.distance_to(squad.posts[mover])<6
		result[mover]=squad.post_order(mover) if staying else {"point":pair.goal,"speed":2.8,"gait":"Run"}
		# In the open the partner stands and fires. Behind a rock it leans out.
		result[cover]=squad.post_order(cover) if squad.post_holds(cover) else {"point":cover.global_position,"speed":0.0,"gait":"Idle"}
	return result
