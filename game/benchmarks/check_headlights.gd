extends "res://benchmarks/drive_valley.gd"
## Warthog headlights in the full scene, on the valley track: off by day, on by
## themselves at night, H overrides, no first-use stall, and what they cost.
## Same isolation and arguments as drive_corridor.gd. Saves headlights-*.png.
func press_h():
	var key=InputEventKey.new();key.keycode=KEY_H;key.pressed=true
	arena.vehicle_kit.handle_input(key)
func pause(ms: int):
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<ms:await process_frame
func run():
	arena=load("res://world/wilderness_demo.tscn").instantiate()
	root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter:await process_frame
	arena.loading.close()
	while not arena.cloud_review.viewpoints.player_start.startup_checked or arena.cloud_review.viewpoints.player_start.restoring or arena.showcase_edits.busy():await process_frame
	var day=arena.cloud_review.day_cycle;day.animate=false;day.set_enabled(true);day.set_hour(11.0)
	var land=arena.valley.terrain;var kit=arena.vehicle_kit;if arena.on_foot.active:arena.on_foot.deactivate()
	kit.driving=true
	kit.test_controls=true;kit.test_throttle=0;kit.test_brake=true
	var a: Vector2=land.track[196];var b: Vector2=land.track[199]
	await place(a,atan2(b.x-a.x,b.y-a.y));await nearby()
	var lights=kit.car.get_node("Headlights")
	print("CORRIDOR_LAMPS ",lights.lamps.size()," beams at ",lights.beams.map(func(l):return l.position))
	expect(lights.beams.size()==2 and lights.lamps.size()>0,"two beams and the model's own lamps")
	expect(not lights.lit,"off by day")
	press_h();expect(lights.lit,"H switches them on by day");press_h()
	arena.hud.hide();day.set_hour(0.0)
	var worst=0.0;var last=Time.get_ticks_usec()
	for i in 90:
		await process_frame
		var now=Time.get_ticks_usec();worst=maxf(worst,(now-last)/1000.0);last=now
	expect(lights.lit,"on by themselves at night")
	print("CORRIDOR_SWITCH worst frame around switching on %.0f ms"%worst)
	await pause(1500);await capture("headlights-on")
	await cost("night, headlights",lights.beams)
	press_h();expect(not lights.lit,"H switches them off at night");await pause(1200)
	expect(not lights.lit,"and they stay off");await capture("headlights-off");press_h()
	var view=arena.cloud_review.viewpoints;var car=kit.car
	for shot in [["front",Vector3(2.6,1.5,-7.0),Vector3(0,.8,0)],["rear",Vector3(-3.0,1.8,6.5),Vector3(0,.8,-1)]]:
		view.begin();view.camera.global_position=car.to_global(shot[1]);view.camera.look_at(car.to_global(shot[2]),Ring.up_at(car.global_position))
		await pause(700);await capture("headlights-"+shot[0]);view.finish()
	day.set_hour(11.0);await pause(1200);expect(not lights.lit,"off again after dawn")
	print("CORRIDOR_RESULT failures ",failures)
	quit(0 if failures==0 else 1)
