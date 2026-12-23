extends "res://benchmarks/drive_valley.gd"
## Rendered drive up the Tatra valley past a squad, naming what each long frame
## was doing. Same isolation as drive_corridor.gd. `--from=` and `--to=` are
## track points; the default stretch meets a squad and re-centres the world.
const LONG := 60.0
var frames: Array=[]
var before_draw=0
var last=0
var physics_took=0
var process_took=0
class Marker extends Node:
	var bench
	var first=false
	static var began=0
	static var began_physics=0
	func _process(_d):
		if first:began=Time.get_ticks_usec();bench.run_scripts(_d)
		else:bench.process_took+=Time.get_ticks_usec()-began
	func _physics_process(_d):
		if first:began_physics=Time.get_ticks_usec();bench.run_physics_scripts(_d)
		else:bench.physics_took+=Time.get_ticks_usec()-began_physics
var seen={}
var watching=false

func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	arena.on_foot.deactivate()
	var kit=arena.vehicle_kit;kit.select_vehicle(kit.original_car);kit.test_controls=true;kit.test_throttle=0;kit.test_brake=true;kit.driving=true
	var first=118;var end=172
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):first=int(arg.get_slice("=",1))
		if arg.begins_with("--to="):end=int(arg.get_slice("=",1))
	RenderingServer.frame_pre_draw.connect(func():before_draw=Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(note)
	var line=[]
	for i in range(first,end,2):line.append(arena.valley.terrain.track[i])
	for first_one in [true,false]:
		var marker=Marker.new();marker.bench=self;marker.first=first_one;marker.process_priority=-100000 if first_one else 100000;marker.process_physics_priority=marker.process_priority;root.add_child(marker)
	if "--profile" in OS.get_cmdline_user_args():take_over()
	watching=true
	await follow("past a squad",line)
	if "--recentre" in OS.get_cmdline_user_args():await recentre()
	if "--ram" in OS.get_cmdline_user_args():await ram()
	watching=false
	report();print("CORRIDOR_RESULT failures ",failures);quit(0 if failures==0 else 1)

## Re-centres the world while driving with everything loaded, and counts what
## had to move.
func recentre():
	await settle()
	var counts={};var stack=arena.get_children()
	while not stack.is_empty():
		var node=stack.pop_back()
		if node is Node3D and (node.has_meta("floating_origin_root") or node.transform!=Transform3D.IDENTITY or node is VisualInstance3D or node is PhysicsBody3D or node is Camera3D or node is AudioStreamPlayer3D):
			var kind=node.get_class();counts[kind]=counts.get(kind,0)+1
			for body in node.find_children("*","CollisionObject3D",true,false):counts["bodies"]=counts.get("bodies",0)+1;counts["shapes"]=counts.get("shapes",0)+body.get_child_count()
			for body in node.find_children("*","VisualInstance3D",true,false):counts["drawn"]=counts.get("drawn",0)+1
			continue
		stack.append_array(node.get_children())
	print("CORRIDOR_MOVED ",counts)
	# The same move by scene part, there and back.
	var costs={};var shift=arena.floating_origin;var step=Vector3(64,0,0)
	for way in [1,-1]:
		Ring.origin_x+=int(step.x)*way
		for child in arena.get_children():
			var t=Time.get_ticks_usec();shift.shift_nodes(child,step*way);var took=Time.get_ticks_usec()-t
			var label=String(child.name).lstrip("@").get_slice("@",0);if child.get_script():label=child.get_script().resource_path.get_file()
			costs[label]=costs.get(label,0)+took
	print("CORRIDOR_MOVE_COST ms: ",top(costs,10,.0005))
	var idle=Time.get_ticks_msec()
	while Time.get_ticks_msec()-idle<1500:await process_frame
	for i in 4:
		# Odd moves put the origin 2 km away, even ones bring it back, as in play.
		await physics_frame
		var units_before=unit_costs()
		var from=frames.size();arena.floating_origin.rebase(arena.vehicle_kit.car.global_position+Vector3(0,0,2000)*(1 if i%2==0 else 0))
		# Which kind of physics question is slow on the first tick after a move?
		var probe=[];var space=arena.get_world_3d().direct_space_state;var car=arena.vehicle_kit.car
		var up=Ring.up_at(car.global_position)
		var t=Time.get_ticks_usec();var ray=PhysicsRayQueryParameters3D.create(car.global_position+up*9,car.global_position-up*9,1);space.intersect_ray(ray);probe.append(Time.get_ticks_usec()-t)
		if "--probe" in OS.get_cmdline_user_args():
			for unit in arena.aliens.enemies:
				t=Time.get_ticks_usec();unit.test_move(unit.global_transform,Vector3(0,.01,0));probe.append(Time.get_ticks_usec()-t)
		await physics_frame;await physics_frame
		var units_after=unit_costs();var units_took={}
		for key in units_after:units_took[key]=units_after[key]-units_before[key]
		print("CORRIDOR_UNITS usec ",units_took," probe usec ",probe)
		var began=Time.get_ticks_msec()
		while Time.get_ticks_msec()-began<3500:await process_frame
		var after=frames.slice(from,from+12).map(func(v):return roundi(v))
		print("CORRIDOR_RECENTRE own %.0f ms, next frames %s"%[arena.floating_origin.last_shift_ms,after])

func unit_costs() -> Dictionary:
	var out={"motion":0,"path":0,"sense":0,"all":0,"animation":0}
	for unit in arena.aliens.enemies:
		out.motion+=unit.motion_usec;out.path+=unit.path_usec;out.sense+=unit.sense_usec;out.all+=unit.physics_usec
		out.animation+=int(unit.lizard.get("animation_usec")) if unit.lizard.get("animation_usec")!=null else 0
	return out

## Drives into the nearest squad, turns round and stays among them for a while.
func ram():
	var kit=arena.vehicle_kit;var car=kit.car;kit.test_brake=false
	print("HITCH_PART contact at frame ",frames.size())
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<32000:
		await physics_frame
		var best=null;var near=INF
		for unit in arena.aliens.enemies:
			if is_instance_valid(unit) and not unit.dead and unit.global_position.distance_to(car.global_position)<near:near=unit.global_position.distance_to(car.global_position);best=unit
		if best==null:kit.test_throttle=0;kit.test_brake=true;continue
		var way=car.to_local(best.global_position)
		kit.test_steer=clampf(-atan2(way.x,-way.z)*1.6,-1.0,1.0);var speed=car.linear_velocity.length()
		kit.test_throttle=1.0 if speed<11 else 0.0;kit.test_brake=speed>14
	kit.test_brake=true;kit.test_throttle=0

## With --profile the bench calls scene scripts itself, so each can be timed.
var scripts: Array=[];var physics_scripts: Array=[];var spent={};var totals={};var worst={}
func take_over():
	var stack=[arena]
	while not stack.is_empty():
		var node=stack.pop_back()
		if node.get_script():
			if node.is_processing() and node.has_method("_process"):scripts.append(node);node.set_process(false)
			if node.is_physics_processing() and node.has_method("_physics_process"):physics_scripts.append(node);node.set_physics_process(false)
		var below=node.get_children();below.reverse();stack.append_array(below)
	scripts.sort_custom(func(a,b):return a.process_priority<b.process_priority)
	physics_scripts.sort_custom(func(a,b):return a.process_physics_priority<b.process_physics_priority)
	print("CORRIDOR_PROFILED ",scripts.size()," ",physics_scripts.size())
func timed(node: Node,kind: String,delta: float):
	var began_at=Time.get_ticks_usec()
	if kind=="frame":node._process(delta)
	else:node._physics_process(delta)
	var name: String=node.get_script().resource_path.get_file().get_basename()+"/"+kind
	spent[name]=spent.get(name,0)+Time.get_ticks_usec()-began_at
func run_scripts(delta: float):
	for node in scripts:
		if is_instance_valid(node) and node.can_process():timed(node,"frame",delta)
func run_physics_scripts(delta: float):
	for node in physics_scripts:
		if is_instance_valid(node) and node.can_process():timed(node,"tick",delta)
func top(from: Dictionary,count: int,scale: float) -> String:
	var names=from.keys();names.sort_custom(func(a,b):return from[a]>from[b])
	return ", ".join(names.slice(0,count).map(func(n):return "%s %.1f"%[n,from[n]*scale]))

func state() -> Dictionary:
	var stream=arena.streamer
	return {"units":arena.aliens.enemies.size(),"shifts":arena.floating_origin.shifts if arena.get("floating_origin") else 0,"tiles":arena.tile_entries.size(),"grass":arena.valley.grass.cells.size(),"cars":arena.vehicle_kit.vehicles.size(),"dead":arena.aliens.enemies.filter(func(u):return u.dead).size(),"mode":arena.aliens.squads.map(func(s):return s.mode),"stage":stream.last_phase if Time.get_ticks_usec()-stream.last_phase_at<200000 else "","bolts":arena.aliens.bolts.bolts.size()}

func orders() -> float:
	var most=0.0
	for squad in arena.aliens.squads:most=maxf(most,squad.orders_usec)
	return most

func note():
	var now=Time.get_ticks_usec()
	if watching and last>0:
		var total=(now-last)/1000.0;var next=state();var changed=[]
		for key in next:
			if seen.has(key) and str(seen[key])!=str(next[key]):changed.append("%s %s>%s"%[key,seen[key],next[key]])
		var at=Ring.coordinates(arena.vehicle_kit.car.global_position)
		frames.append(total)
		if total>LONG:print("HITCH %.0f ms, drawing %.0f, physics %.0f, process %.0f, enemy step %.0f, orders %.0f, rays %.0f, stream step %.0f at %.0f,%.0f: %s | %s"%[total,(now-before_draw)/1000.0,physics_took/1000.0,process_took/1000.0,arena.aliens.physics_usec/1000.0,orders()/1000.0,(arena.aliens.cover.step_usec+arena.aliens.cover.refresh_usec)/1000.0,arena.streamer.last_phase_ms,at.x,at.z,", ".join(changed),top(spent,4,.001)])
		if seen.has("dead") and seen.dead!=next.dead:print("HITCH_EVENT dead ",next.dead," frame ",total)
		if seen.has("bolts") and seen.bolts==0 and next.bolts>0:print("HITCH_EVENT shots begin, frame ",total)
		seen=next
	if watching:
		for name in spent:totals[name]=totals.get(name,0)+spent[name];worst[name]=maxf(worst.get(name,0),spent[name])
	spent={}
	last=now;physics_took=0;process_took=0

func report():
	if not totals.is_empty():print("CORRIDOR_SCRIPTS mean ms: ",top(totals,14,.001/frames.size()));print("CORRIDOR_SCRIPTS worst ms: ",top(worst,14,.001))
	frames.sort()
	var over={}
	for limit in [50,75,100,200]:over[limit]=frames.filter(func(v):return v>limit).size()
	print("CORRIDOR_HITCHES frames %d, median %.0f, 99th %.0f, longest %.0f, over 50/75/100/200 ms: %d %d %d %d"%[frames.size(),frames[frames.size()/2],frames[int(frames.size()*.99)],frames[-1],over[50],over[75],over[100],over[200]])
