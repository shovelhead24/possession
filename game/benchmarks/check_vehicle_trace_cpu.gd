extends SceneTree
## Paired recorder test: identical contact probes and fields, fewer allocations.
class ProbeBody extends "res://world/wishbone_vehicle.gd":
	func _ready(): pass
	func _physics_process(_delta): pass
	func _integrate_forces(_state): pass
class LegacyRecorder extends "res://benchmarks/performance_reference/vehicle_trace_cpu.gd":
	var test_vehicles: Array=[]
	func traced_vehicles() -> Array: return test_vehicles
	func terrain_context() -> Dictionary: return {"fixture":true}
class CurrentRecorder extends "res://world/vehicle_trace.gd":
	var test_vehicles: Array=[]
	func traced_vehicles() -> Array: return test_vehicles
	func terrain_context() -> Dictionary: return {"fixture":true}
func _initialize():
	create_timer(45).timeout.connect(func():push_error("TRACE_CPU_TIMEOUT");quit(1))
	run.call_deferred()
func normalized(sample: Dictionary) -> Dictionary:
	var result=sample.duplicate(true)
	result.erase("sample_usec");result.erase("sampling_ms")
	return result
func measure(recorder: Node, label: String) -> float:
	var elapsed=0
	for i in 1000:
		recorder.pending.clear()
		var start=Time.get_ticks_usec()
		recorder._physics_process(1.0/60.0)
		elapsed+=Time.get_ticks_usec()-start
	var usec=elapsed/1000.0
	print("TRACE_CPU_CASE ",JSON.stringify({"case":label,"mean_usec":usec,"vehicles":recorder.test_vehicles.size(),"probes_per_sample":16}))
	return usec
func run():
	var ground=StaticBody3D.new();ground.collision_layer=1;ground.collision_mask=0
	var shape=CollisionShape3D.new();shape.shape=BoxShape3D.new();shape.shape.size=Vector3(40,1,40);shape.position.y=-.5
	ground.add_child(shape);root.add_child(ground)
	var blocker=StaticBody3D.new();blocker.collision_layer=4;blocker.collision_mask=0
	var other_shape=CollisionShape3D.new();other_shape.shape=BoxShape3D.new();other_shape.shape.size=Vector3(3,1,3)
	blocker.add_child(other_shape);blocker.position=Vector3(0,.1,0);root.add_child(blocker)
	var vehicles=[]
	for b in 3:
		var body=ProbeBody.new();body.name="ProbeVehicle%d" % b;body.gravity_scale=0;body.freeze=true
		body.collision_layer=2;body.collision_mask=0;root.add_child(body);body.set_physics_process(false)
		body.global_position=Vector3(b*5,.8,0)
		body.suspension_mask=1 if b==1 else 1|4
		if b==2:body.suspension_exclusions.append(blocker.get_rid())
		for c in (8 if b==1 else 4):
			var point=Vector3(b*5+(c%2)*.5,0,(c/2)*.5)
			body.corners.append({"grounded":true,"contact":point,"travel":.1+c*.01,"compression":.2,"trace_normal":Vector3.UP,"trace_collider":ground.get_instance_id(),"omega":4.5,"slip":.02,"trace_forces":{"load":2500,"ray_from":[point.x,3,point.z],"ray_to":[point.x,-3,point.z]}})
		vehicles.append(body)
	var legacy=LegacyRecorder.new();legacy.test_vehicles=vehicles;root.add_child(legacy)
	var current=CurrentRecorder.new();current.test_vehicles=vehicles;root.add_child(current)
	for recorder in [legacy,current]:
		recorder.set_process(false);recorder.set_physics_process(false);recorder.active_id=1
	await physics_frame
	await physics_frame
	for body in vehicles:body.freeze=false
	var tested=0;var hits=0;var misses=0;var layer_four_hits=0
	for tick in 80:
		if tick==15:vehicles[0].suspension_exclusions.append(blocker.get_rid())
		if tick==25:vehicles[0].suspension_exclusions.clear()
		if tick==30:vehicles[0].suspension_mask=1
		if tick==35:vehicles[0].suspension_mask=1|4
		if tick==40:vehicles[0].freeze=true
		if tick==60:
			vehicles[0].freeze=false
			for body in vehicles:
				for corner in body.corners:corner.contact+=Vector3(60,0,0)
		for body in vehicles:
			for i in body.corners.size():
				body.corners[i].grounded=(tick+i)%7!=0
				body.corners[i].travel+=.002
				if tick==20:body.corners[i].erase("trace_forces")
		for recorder in [legacy,current]:recorder._physics_process(1.0/60.0)
		assert(normalized(legacy.pending[-1])==normalized(current.pending[-1]),"Changed a trace field at tick %d" % tick)
		for vehicle in current.pending[-1].vehicles:
			for corner in vehicle.wheels:
				if corner.same_point_probe.tested:
					tested+=1
					if corner.same_point_probe.hit:
						hits+=1
						if corner.same_point_probe.collider_layer==4:layer_four_hits+=1
					else:misses+=1
		legacy.pending.clear();current.pending.clear()
	print("TRACE_PROBES ",JSON.stringify({"tested":tested,"hits":hits,"misses":misses}))
	assert(tested>0 and hits>0 and misses>0 and layer_four_hits>0,"Fixture must exercise ground, prop-layer and missing probes")
	for body in vehicles:
		for corner in body.corners:
			corner.grounded=true;corner.contact-=Vector3(60,0,0)
			corner.trace_forces={"load":2500,"ray_from":[corner.contact.x,3,corner.contact.z],"ray_to":[corner.contact.x,-3,corner.contact.z]}
	for recorder in [legacy,current]:recorder._physics_process(1.0/60.0);recorder.pending.clear()
	var old_a=measure(legacy,"legacy-a")
	var new_a=measure(current,"current-a")
	var new_b=measure(current,"current-b")
	var old_b=measure(legacy,"legacy-b")
	print("TRACE_CPU_PASS ",JSON.stringify({"equivalent_ticks":80,"probes":tested,"hits":hits,"misses":misses,"legacy_mean_usec":(old_a+old_b)*.5,"current_mean_usec":(new_a+new_b)*.5}))
	quit()
