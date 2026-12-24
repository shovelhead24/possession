extends SceneTree
## Plasma light. Plain run (headless) checks how lamps are shared out. --full
## runs Wilderness: pictures by day and night, and frame cost in a firefight,
## with isolation as in fight_corridor.gd.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Lights=preload("res://world/bolt_lights.gd")
class Bolts extends Node3D:
	signal struck(point: Vector3,color: Color)
	var bolts: Array=[]
class Plasma extends RefCounted:
	var bolts: Array=[]
	var bursts: Array=[]
class Holder extends RefCounted:
	var plasma=Plasma.new()
	var bolts=Bolts.new()
class Arena extends Node3D:
	var weapons=Holder.new()
	var aliens=Holder.new()
var failures=0
var output=""
var arena
func _initialize():
	if "--full" not in OS.get_cmdline_user_args():
		sharing.call_deferred();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-output="):output=arg.trim_prefix("--review-output=")
	if "/sky-test/" not in output or OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("missing isolation");quit(1);return
	create_timer(400).timeout.connect(func():push_error("TIMEOUT");quit(1))
	full.call_deferred()
func expect(ok: bool,label: String):
	print("CORRIDOR_BOLTS ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func finish():
	print("CORRIDOR_RESULT failures ",failures);quit(0 if failures==0 else 1)

func sharing():
	arena=Arena.new();root.add_child(arena)
	var eye=Camera3D.new();arena.add_child(eye);eye.make_current()
	var lights=Lights.new();arena.add_child(lights);lights.setup(arena);lights.set_process(false)
	var on=func():return lights.lamps.filter(func(l):return l.visible)
	lights._process(.01);expect(on.call().is_empty(),"dark with no bolts")
	var mine=arena.weapons.plasma;var theirs=arena.aliens.bolts
	mine.bolts=[{"previous":Vector3(0,0,-5),"point":Vector3(0,0,-5)}]
	theirs.bolts=[{"point":Vector3(0,0,-12),"color":Color.GREEN},{"point":Vector3(0,0,-200),"color":Color.RED}]
	lights._process(.01);var lit=on.call()
	expect(lit.size()==2 and lit[0].light_color.is_equal_approx(Lights.PLAYER) and lit[1].light_color.is_equal_approx(Color.GREEN),"both sides' bolts lit in their own colours, distant one not")
	expect(lit[0].global_position.is_equal_approx(Vector3(0,0,-5)) and lit[1].global_position.is_equal_approx(Vector3(0,0,-12)),"lamps sit on the bolts")
	theirs.bolts=range(40).map(func(i):return {"point":Vector3(0,0,-10-i),"color":Color.GREEN})
	lights._process(.01);lit=on.call()
	expect(lit.size()==Lights.LAMPS and lights.get_child_count()==Lights.LAMPS,"never more than %d lamps"%Lights.LAMPS)
	expect(lit[-1].light_energy<lit[0].light_energy,"last lamp dimmed before it changes hands")
	mine.bolts=[];theirs.bolts=[];theirs.struck.emit(Vector3(3,0,0),Color.GREEN);lights._process(.01);lit=on.call()
	expect(lit.size()==1 and lit[0].omni_range==Lights.FLASH_RANGE,"a strike flashes")
	lights.origin_shifted(Vector3(64,0,0));lights._process(.01)
	expect(on.call()[0].global_position.is_equal_approx(Vector3(-61,0,0)),"flash follows a world shift")
	lights._process(1.0);lights._process(.01);expect(on.call().is_empty() and lights.flashes.is_empty(),"and goes out")
	finish()

func pause(ms: int):
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<ms:await process_frame
func capture(label: String):
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))

func full():
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	var day=arena.cloud_review.day_cycle;day.animate=false;day.set_enabled(true);day.set_hour(11.0)
	await arena.get_node("GullyFight").start(false);await pause(3000)
	var ai=arena.aliens;var player=arena.on_foot;var plasma=arena.weapons.plasma;var lights=arena.get_node("BoltLights");var bolts=ai.bolts
	# Real enemies would move the light about, so the bolts here are placed by hand.
	ai.set_physics_process(false);arena.ai_debug.enabled=false;arena.hud.hide()
	var up=Ring.up_at(player.global_position);var ahead=-arena.camera.global_basis.z.slide(up).normalized();var side=ahead.cross(up)
	var place=func(gap: float,across: float) -> Vector3:
		var at=player.global_position+ahead*gap+side*across
		var hit=root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+up*30,at-up*40,1))
		return (hit.position if hit else at)+up*1.0
	var look=arena.camera.global_position+ahead*10-up*2
	var fill=func():
		plasma.bolts=[];bolts.bolts=[];plasma.set_physics_process(false);bolts.set_physics_process(false)
		for spot in [[6.0,-1.5],[14.0,-1.0]]:
			var at=place.call(spot[0],spot[1]);plasma.bolts.append({"point":at,"previous":at,"start":at-ahead*3,"origin":at,"direction":ahead,"remaining":99.0,"spawn":false,"damage":0.0})
		for spot in [[8.0,2.5,Color(.12,1,.65)],[16.0,3.0,Color(.12,1,.65)],[11.0,5.5,Color(1,.07,.035)]]:
			bolts.bolts.append({"point":place.call(spot[0],spot[1]),"color":spot[2]})
		plasma.set_process(true);bolts.batch.multimesh.visible_instance_count=bolts.bolts.size()
		for i in bolts.bolts.size():
			bolts.batch.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,bolts.bolts[i].point));bolts.batch.multimesh.set_instance_color(i,bolts.bolts[i].color)
	var worst=0.0
	for hour in [[11.0,"day"],[18.5,"dusk"],[0.0,"night"]]:
		day.set_hour(hour[0]);await pause(1500);fill.call()
		lights.enabled=false;await pause(400);await capture("bolts-%s-off"%hour[1])
		lights.enabled=true;var last=Time.get_ticks_usec()
		for i in 20:
			await process_frame;var now=Time.get_ticks_usec();worst=maxf(worst,(now-last)/1000.0);last=now
		expect(lights.lamps.filter(func(l):return l.visible).size()==5,"five lamps on, "+hour[1])
		await capture("bolts-%s-on"%hour[1])
		var frames={true:0,false:0};var spent={true:0,false:0}
		for turn in 8:
			var lit=turn%2==0;lights.enabled=lit;await pause(300);var began=Time.get_ticks_usec()
			while Time.get_ticks_usec()-began<2000000:await process_frame;frames[lit]+=1
			spent[lit]+=Time.get_ticks_usec()-began
		var cost=spent[true]/1000.0/frames[true]-spent[false]/1000.0/frames[false]
		print("CORRIDOR_COST ",hour[1]," frame ms lit %.2f unlit %.2f, difference %.2f"%[spent[true]/1000.0/frames[true],spent[false]/1000.0/frames[false],cost])
	print("CORRIDOR_SWITCH worst frame on first light %.0f ms"%worst)
	# The real thing: enemies shooting at night, and the player firing back.
	plasma.bolts=[];bolts.bolts=[];lights.enabled=true;ai.set_physics_process(true)
	if not ai.squads.is_empty():ai.squads[0].report_contact(player.global_position)
	var seen={};var most=0;var shot=0;var origin=arena.camera.global_position
	for tick in 60*25:
		await physics_frame;ai.health=100.0
		if tick%9==0 and tick>600:
			origin=arena.camera.global_position;var way=-arena.camera.global_basis.z
			plasma.launch(origin+way*.6-up*.15,way,200,0,origin)
		var lit=lights.lamps.filter(func(l):return l.visible);most=maxi(most,lit.size())
		for lamp in lit:seen[lamp.light_color.to_html(false)]=true
		if lit.size()>=2 and shot<4 and tick%120==0:
			await capture("bolts-fight-%d"%shot);shot+=1
	print("CORRIDOR_FIGHT colours lit ",seen.keys()," most lamps ",most)
	expect(seen.size()>=2,"player and enemy bolts both light a live fight")
	finish()
