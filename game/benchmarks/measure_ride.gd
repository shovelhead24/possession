extends SceneTree
## Drives Warthogs with different setups over the same natural valley ground and
## reports how much each one bounces. Headless, no scene, no saves. Run with
## --fixed-fps 60 so it does not depend on computer speed.
## `--set="name|key=value,key=value"` adds a setup, repeatable.
const Source=preload("res://world/wilderness_source.gd")
const Terrain=preload("res://world/valley_terrain.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const COMMON={"grip":2.0,"steer_max":40.0,"steer_fast":23.0,"steer_rate":3.5,"engine_force":4000.0,"top_speed":45.0,"brake_strength":2000.0,"front_power_percent":30.0,"front_brake_percent":50.0}
var setups=[]
var speeds=[14.0,22.0]
## Sideways distance from the track: natural ground, not the levelled bed.
var lines=[-75.0,60.0]
var land

func _initialize():
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--speed="):speeds=[float(arg.get_slice("=",1))]
		if arg.begins_with("--line="):lines=[float(arg.get_slice("=",1))]
		if arg.begins_with("--set="):
			var parts=arg.trim_prefix("--set=").split("|");var values={}
			for pair in parts[1].split(","):values[pair.get_slice("=",0)]=float(pair.get_slice("=",1))
			setups.append([parts[0],values])
	run.call_deferred()

func run():
	Ring.reset_origin()
	var source=Source.new();source.curve_to_ring=true
	if not source.initialize():quit(1);return
	land=Terrain.new()
	if not land.configure(source):quit(1);return
	source.attach(land)
	var paths=[]
	for side in lines:
		var path=[]
		for i in range(150,195):
			var p=land.track[i];var way=(land.track[i+2]-land.track[i-2]).normalized()
			path.append(p+way.orthogonal()*side)
		paths.append(path)
	# A floating origin near the course keeps the physics precise, as in the game.
	var middle=paths[0][22]
	var shift=Ring.point(middle.x,0,middle.y).round()
	Ring.origin_x=int(shift.x);Ring.origin_y=int(shift.y);Ring.origin_z=int(shift.z)
	var keys={}
	for path in paths:
		for p in path:
			for d in [Vector2(-25,-25),Vector2(25,-25),Vector2(-25,25),Vector2(25,25)]:keys[Vector2i(((p+d)/200).floor())]=true
	for key in keys:
		var tile=source.build_tile(key);var faces=PackedVector3Array()
		for i in tile.indices:faces.append(tile.vertices[i])
		var body=StaticBody3D.new();var shape=CollisionShape3D.new();shape.shape=ConcavePolygonShape3D.new()
		shape.shape.set_faces(faces);body.add_child(shape);root.add_child(body);body.position=-Ring.offset()
	for path in paths:
		var steepest=0.0;var bend=0.0
		for i in range(1,path.size()-1):
			var h=[];for q in [path[i-1],path[i],path[i+1]]:h.append(land.surface_height(q))
			steepest=maxf(steepest,absf(h[1]-h[0])/path[i].distance_to(path[i-1]));bend=maxf(bend,absf(h[2]-2*h[1]+h[0]))
		print("RIDE line steepest %.0f degrees, sharpest dip or crest %.1f m over 48 m"%[rad_to_deg(atan(steepest)),bend])
	print("RIDE course tiles ",keys.size()," setups ",setups.size())
	print("%-26s %7s %7s %8s %8s %8s %7s %7s"%["setup","m/s","air %","2 wh %","shake g","rock d/s","belly","med pk g"])
	var totals={}
	for speed in speeds:
		for index in paths.size():
			var cars=[]
			for setup in setups:
				for offset in [-9.0,-6.0,-3.0,0.0,3.0,6.0,9.0]:
					var path=[]
					for i in paths[index].size()-1:path.append(paths[index][i]+(paths[index][i+1]-paths[index][i]).normalized().orthogonal()*offset)
					cars.append(make(setup,path))
			for i in 3:await physics_frame
			var active=cars.size()
			for tick in 60*75:
				active=0
				for car in cars:active+=int(step(car,speed,tick))
				if active==0:break
				await physics_frame
			for car in cars:
				var n=maxf(1.0,car.ticks)
				var row=[car.sum_speed/n,100.0*car.air/n,100.0*car.half/n,sqrt(car.shake/n)/9.8,rad_to_deg(sqrt(car.rock/n)),float(car.belly),car.peak/9.8]
				if not totals.has(car.name):totals[car.name]=[]
				totals[car.name].append(row+[car.next>=car.path.size()])
				car.body.queue_free()
			await physics_frame
	for name in totals:
		var mean=[0.0,0.0,0.0,0.0,0.0,0.0,0.0];var finished=0
		for row in totals[name]:
			for i in 7:mean[i]+=row[i]/totals[name].size()
			finished+=int(row[7])
		var peaks=[]
		for row in totals[name]:peaks.append(row[6])
		peaks.sort();mean[6]=peaks[peaks.size()/2]
		print("%-26s %7.1f %7.1f %8.1f %8.2f %8.1f %7.0f %7.1f  finished %d of %d"%([name]+mean+[finished,totals[name].size()]))
	print("RIDE_RESULT done");quit()

func make(setup: Array,path: Array) -> Dictionary:
	var body=preload("res://world/wishbone_vehicle.gd").new()
	body.collision_layer=2;body.collision_mask=1;body.recovery_floor=-INF;root.add_child(body)
	body.center_of_mass.y=.48
	var box=CollisionShape3D.new();box.shape=BoxShape3D.new();box.shape.size=Vector3(2.0,.76,4.4);box.position.y=.85;body.add_child(box)
	for i in 4:
		# Wheel places measured from the finished Warthog.
		var side=-1.0 if i%2==0 else 1.0;var front=i<2
		var hub=Node3D.new();body.add_child(hub);var spin=Node3D.new();hub.add_child(spin)
		body.corners.append({"anchor":Vector3(side*(.98-body.rest_hub.x+.18),.47-body.rest_hub.y+.14,-1.55 if front else 1.45),"side":side,"radius":.47,"hub":hub,"spin":spin,"links":[],"front":front,"travel":0.0,"compression":0.0})
	for key in COMMON:body.set(key,COMMON[key])
	body.reference_mass=800.0
	for key in setup[1]:body.set(key,setup[1][key])
	var way: Vector2=path[1]-path[0];var at=Ring.point(path[0].x,land.surface_height(path[0])+.5,path[0].y)
	body.global_transform=Transform3D(Ring.tangent_basis(at,atan2(way.x,way.y)),at)
	body.gravity_up=Ring.up_at(at);body.controlled=true
	return {"name":setup[0],"body":body,"path":path,"next":1,"ticks":0,"air":0,"half":0,"shake":0.0,"rock":0.0,"belly":0,"peak":0.0,"sum_speed":0.0,"flipped":0,"last":Vector3.ZERO,"done":false}

func step(car: Dictionary,speed: float,tick: int) -> bool:
	if car.done:return false
	var body=car.body;body.gravity_up=Ring.up_at(body.global_position)
	var at=Ring.coordinates(body.global_position);var here=Vector2(at.x,at.z);var v=body.linear_velocity
	while car.next<car.path.size() and (here.distance_to(car.path[car.next])<8.0+v.length()*.5 or (car.next>1 and (here-car.path[car.next]).dot(car.path[car.next]-car.path[car.next-1])>0)):car.next+=1
	if car.next>=car.path.size() or tick>60*70 or car.flipped>60:
		car.done=true;body.freeze=true;return false
	var target=body.to_local(Ring.point(car.path[car.next].x,at.y,car.path[car.next].y))
	body.set_controls(clampf((speed-v.length())*.5,0.0,1.0),clampf(-atan2(target.x,-target.z)*1.4,-1.0,1.0),v.length()>speed+4.0)
	if tick>120:
		var lift=(v-car.last).dot(body.gravity_up)*60.0
		car.ticks+=1;car.sum_speed+=v.length();car.air+=int(body.grounded_count==0);car.half+=int(body.grounded_count<=2)
		car.shake+=lift*lift;car.peak=maxf(car.peak,absf(lift))
		car.rock+=(body.angular_velocity-body.gravity_up*body.angular_velocity.dot(body.gravity_up)).length_squared()
		car.belly+=int(body.get_contact_count()>0)
	car.flipped=car.flipped+1 if body.global_basis.y.dot(body.gravity_up)<.2 else 0
	car.last=v
	return true
