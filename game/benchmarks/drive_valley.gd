extends "res://benchmarks/drive_corridor.gd"
## Full Wilderness drive of the Tatra valley track, both ways, then pictures.
## Same isolation and arguments as drive_corridor.gd. `--drive=up`, `--drive=down`
## (about 7 minutes each) or `--views-only` runs one part. `--views-only` also
## measures what the distant mountains cost from the autumn landing.
func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate()
	root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	print("CORRIDOR_LOADED seconds ",Time.get_ticks_msec()/1000.0," valley ",arena.valley.terrain!=null)
	if arena.valley.terrain==null:quit(1);return
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	arena.cloud_review.day_cycle.animate=false;arena.cloud_review.day_cycle.set_enabled(true);arena.cloud_review.day_cycle.set_hour(10.0)
	var land=arena.valley.terrain;var last=land.track.size()-1
	var args=OS.get_cmdline_user_args()
	var kit=arena.vehicle_kit
	kit.test_controls=true;kit.test_throttle=0;kit.test_brake=true
	# The menu button must put the Warthog on solid valley ground by itself.
	arena.valley.drive()
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<30000 and (kit.relocating or kit.car.streaming_suspended or kit.car.grounded_count<4):await physics_frame
	var at=Ring.coordinates(kit.car.global_position)
	expect(kit.car.grounded_count==4 and absf(at.y-land.surface_height(Vector2(at.x,at.z)))<2.0,"menu button lands the Warthog on the track after %.1f s"%((Time.get_ticks_msec()-began)/1000.0))
	arena.hud.hide()
	var line=[]
	for i in range(40,last-2,2):line.append(land.track[i])
	if "--drive=up" in args:await follow("up",line)
	if "--drive=down" in args:
		line.reverse();await follow("down",line)
	if "--quick" in args:
		await false_ground(land);await nature_cost(land)
		await follow("part of the way",line.slice(78,120))
	if "--water-views" in args:await water_views(land)
	if "--views-only" in args:await views(land,last)
	print("CORRIDOR_RESULT failures ",failures)
	quit(0 if failures==0 else 1)

## The distant mountains must not show where the real ground is loaded. Finds the
## gully they bridge highest beside a tile edge, and compares the picture there
## with and without them, using the old overlap rule and the current one.
func false_ground(land):
	var best=-INF;var spot=Vector2.ZERO
	for i in range(170,300,2):
		for x in range(-440,441,40):
			for z in [-160,-80,0,80,160]:
				var p: Vector2=(land.track[i]+Vector2(x,z)).snapped(Vector2.ONE*200)
				if absi(z)%160==0:p.y=land.track[i].y+z
				else:p.x=land.track[i].x+x
				p=p.snapped(Vector2.ONE*8);var cell=((p-land.area.position)/40.0).floor();var t=(p-land.area.position)/40.0-cell;var h=[]
				for c in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:h.append(land.surface_height(land.area.position+(cell+c)*40.0))
				var above=lerpf(lerpf(h[0],h[1],t.x),lerpf(h[2],h[3],t.x),t.y)-1.0-land.surface_height(p)
				if above>best:best=above;spot=p
	await place(land.track[235] if spot==Vector2.ZERO else spot,0.0);await settle()
	arena.vehicle_kit.car.hide()
	var view=arena.cloud_review.viewpoints;view.begin()
	var eye=Ring.point(spot.x+30,land.surface_height(spot)+best+26,spot.y+34)
	view.camera.global_position=eye;view.camera.look_at(Ring.point(spot.x,land.surface_height(spot),spot.y),Ring.up_at(eye))
	arena.valley.grass.hide();arena.cloud_review.day_cycle.animate=false
	var code: String=arena.valley.far_material.shader.code;var first=code.find(" vec2 nearest=");var last=code.find("{discard;}",first)
	var old=code.substr(0,first)+" vec2 inset=abs(fract(tile)-.5);vec2 owner=(floor(tile)-ownership_origin+.5)/512.0;if(max(inset.x,inset.y)<.44&&texture(ownership,owner).r>.5)"+code.substr(last)
	var share={}
	for name in ["old","new"]:
		var shader=Shader.new();shader.code=old if name=="old" else code;arena.valley.far_material.shader=shader
		var shots=[]
		for shown in [true,false,true]:
			for node in arena.valley.far_views:node.visible=shown
			for i in 25:await process_frame
			await RenderingServer.frame_post_draw
			var shot=root.get_texture().get_image();shot.convert(Image.FORMAT_RGB8);shots.append(shot)
			if shown:shot.save_png(output.path_join("false-ground-%s.png"%name))
		var differ=0;var noise=0;var total=0
		for y in range(int(shots[0].get_height()*.45),shots[0].get_height(),4):
			for x in range(0,shots[0].get_width(),4):
				total+=1
				var middle=(shots[0].get_pixel(x,y)+shots[2].get_pixel(x,y))*.5;var c=middle-shots[1].get_pixel(x,y);var d=shots[0].get_pixel(x,y)-shots[2].get_pixel(x,y)
				differ+=int(maxf(absf(c.r),maxf(absf(c.g),absf(c.b)))>.06);noise+=int(maxf(absf(d.r),maxf(absf(d.g),absf(d.b)))>.06)
		share[name]=100.0*differ/total
		print("CORRIDOR_FALSE_GROUND %s rule covers %.2f%% of the near picture, noise %.2f%%"%[name,share[name],100.0*noise/total])
	for node in arena.valley.far_views:node.visible=true
	arena.valley.grass.show();arena.vehicle_kit.car.show();view.finish()
	expect(share.old>.5 and share.new<share.old*.1,"no false ground where it stood %.1f m above the real one"%best)

func nature_cost(land):
	var a: Vector2=land.track[230];var b: Vector2=land.track[250]
	await place(a,0.0);await settle()
	var view=arena.cloud_review.viewpoints;view.begin()
	var eye=Ring.point(a.x,land.surface_height(a)+3,a.y)
	view.camera.global_position=eye;view.camera.look_at(Ring.point(b.x,land.surface_height(b)+8,b.y),Ring.up_at(eye))
	for i in 60:await process_frame
	await cost("valley, grass",[arena.valley.grass])
	await cost("valley, water",arena.valley.water.pieces)
	view.finish()

## Enough for ground, water and grass near the camera; distant tiles still load.
func nearby():
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<9000:await process_frame

func water_views(land):
	var river: Array=land.info.river
	for i in [[1090,1060,2.0],[700,680,2.2]]:
		var a=Vector2(river[i[0]][0],river[i[0]][1]);var b=Vector2(river[i[1]][0],river[i[1]][1])
		var side=(b-a).normalized().orthogonal()*17.0
		await place(a+side*3.2,0.0);await nearby()
		await look("water-river-%d"%i[0],Vector3(a.x+side.x,i[2],a.y+side.y),Vector3(b.x,1,b.y))
	for i in 2:
		var lake=land.info.lakes[i];var c=Vector2(lake.centre[0],lake.centre[1]);var toward=(land.track[-1 if i==0 else 0]-c).normalized()
		var eye=c+toward*(float(lake.edge[0])*1.35+20)
		await place(eye+toward*12,0.0);await nearby()
		await look("water-lake-%d"%i,Vector3(eye.x,28.0 if i==0 else 7.0,eye.y),Vector3(c.x-toward.x*60,2,c.y-toward.y*60))
	var p: Vector2=land.track[200];var q: Vector2=land.track[215]
	await place(p,0.0);await nearby()
	await look("water-track",Vector3(p.x,2.2,p.y),Vector3(q.x,3,q.y))

func views(land,last):
	var spots=[[60,75,2.2,6.0],[130,148,2.2,8.0],[230,250,2.2,10.0],[330,345,2.2,14.0]]
	for i in spots.size():
		var a: Vector2=land.track[spots[i][0]];var b: Vector2=land.track[spots[i][1]]
		await place(a,0.0);await settle()
		await look("valley-%d"%i,Vector3(a.x,spots[i][2],a.y),Vector3(b.x,spots[i][3],b.y))
	var p: Vector2=land.track[330]
	await look("valley-side",Vector3(p.x+20,3,p.y),Vector3(p.x+900,40,p.y-300))
	await look("valley-above",Vector3(p.x,260,p.y),Vector3(land.track[last].x,60,land.track[last].y))
	await place(land.track[4],0.0);await settle()
	await look("valley-outside",Vector3(land.track[4].x,35,land.track[4].y),Vector3(37000,250,11500))
	# Cost and look of the mountains from where the player usually starts.
	await place(Vector2(10000,9150),PI*.5);await settle()
	var view=arena.cloud_review.viewpoints
	view.begin()
	var eye=Ring.point(10000,start_height(Vector2(10000,9150))+30,9150)
	view.camera.global_position=eye;view.camera.look_at(Ring.point(20000,500,9800),Ring.up_at(eye))
	for i in 60:await process_frame
	await capture("valley-from-autumn")
	await cost("autumn landing, mountains",arena.valley.far_views)
	view.finish()
	# What each part costs beside the track, looking up the valley.
	var a: Vector2=land.track[230];var b: Vector2=land.track[250]
	await place(a,0.0);await settle()
	view.begin()
	eye=Ring.point(a.x,land.surface_height(a)+3,a.y)
	view.camera.global_position=eye;view.camera.look_at(Ring.point(b.x,land.surface_height(b)+8,b.y),Ring.up_at(eye))
	for i in 60:await process_frame
	var trees=[];var rocks=[]
	for cluster in arena.valley.scenery.clusters:trees.append_array(cluster.nodes)
	for batch in arena.valley.scenery.rock_batches:rocks.append(batch.node)
	await cost("valley, mountains",arena.valley.far_views)
	await cost("valley, trees",trees)
	await cost("valley, boulders",rocks)
	await cost("valley, near ground",arena.tiles)
	await cost("valley, grass",[arena.valley.grass])
	await cost("valley, water",arena.valley.water.pieces)
	view.finish()

func cost(label: String,nodes: Array):
	var sums={true:0,false:0};var frames={true:0,false:0}
	for round in 6:
		var shown=round%2==0
		for node in nodes:node.visible=shown
		for i in 20:await process_frame
		var began=Time.get_ticks_usec()
		while Time.get_ticks_usec()-began<2000000:await process_frame;frames[shown]+=1
		sums[shown]+=Time.get_ticks_usec()-began
	for node in nodes:node.visible=true
	var on=sums[true]/1000.0/frames[true];var off=sums[false]/1000.0/frames[false]
	print("CORRIDOR_COST %s: %.1f fps, %.1f without, %.1f ms"%[label,1000/on,1000/off,on-off])

func follow(label: String,path: Array):
	var kit=arena.vehicle_kit;var car=kit.car
	var heading=path[2]-path[0]
	if not await place(path[0],atan2(heading.x,heading.y)):return
	kit.driving=true;kit.test_brake=false
	var next=1;var frozen=0;var ticks=0;var steepest=0.0;var off=0.0;var tight=INF;var slowest=INF
	var frames=Engine.get_frames_drawn();var began=Time.get_ticks_msec();var mark=began;var mark_frames=frames
	while next<path.size() and ticks<60*600:
		await physics_frame
		ticks+=1
		var at=Ring.coordinates(car.global_position);var here=Vector2(at.x,at.z)
		var speed=car.linear_velocity.length()
		while next<path.size() and (here.distance_to(path[next])<10.0+speed*.7 or (next>1 and (here-path[next]).dot(path[next]-path[next-1])>0)):next+=1
		if next>=path.size():break
		var target=car.to_local(Ring.point(path[next].x,at.y,path[next].y))
		kit.test_steer=clampf(-atan2(target.x,-target.z)*1.6,-1.0,1.0)
		kit.test_throttle=1.0 if speed<24.0 else 0.0
		kit.test_brake=speed>28.0
		if car.streaming_suspended:frozen+=1
		steepest=maxf(steepest,rad_to_deg(car.global_basis.y.angle_to(Ring.up_at(car.global_position))))
		tight=minf(tight,at.y-arena.source.surface_height(here))
		off=maxf(off,here.distance_to(Geometry2D.get_closest_point_to_segment(here,path[next-1],path[next])))
		if Time.get_ticks_msec()-mark>5000:
			slowest=minf(slowest,(Engine.get_frames_drawn()-mark_frames)*1000.0/(Time.get_ticks_msec()-mark));mark=Time.get_ticks_msec();mark_frames=Engine.get_frames_drawn()
	var fps=(Engine.get_frames_drawn()-frames)*1000.0/maxf(1,Time.get_ticks_msec()-began)
	kit.test_brake=true;kit.test_throttle=0
	expect(next>=path.size() and frozen==0 and tight>-.6 and steepest<35.0,"drive %s: %.0f s, frozen ticks %d, max tilt %.1f, off line %.1f m, lowest %.2f m, fps %.1f, slowest 5 s %.1f"%[label,ticks/60.0,frozen,steepest,off,tight,fps,slowest])
