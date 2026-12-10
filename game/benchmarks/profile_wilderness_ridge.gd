extends "res://benchmarks/profile_wilderness_play.gd"
## Follow the isolated Wilderness play protocol in docs/engineering/validation.md.
## Wall times include driver waits. The signals do not measure GPU execution.
## Use the regular CSV's now_us and ms to exclude parking and screenshots.
## An interval from process_frame to the next includes the NEXT physics ticks.
var events: Array=[]
var recording=false
var previous_refresh=0.0

class LateObserver extends Node:
	var target
	func _process(_delta):
		target.mark("process_end")
	func _physics_process(_delta):
		target.mark("physics_end")

func mark(kind: String):
	if not recording:return
	var now=Time.get_ticks_usec()
	var at=Ring.coordinates(kit.car.global_position)
	var refresh=arena.showcases.refresh
	var changed=0
	if kind=="process_end":
		if refresh>previous_refresh:changed=1
		previous_refresh=refresh
	events.append([now,kind,Engine.get_process_frames(),Engine.get_physics_frames(),at.x,at.z,kit.car.linear_velocity.length(),kit.car.grounded_count,kit.car.streaming_suspended,changed,arena.tile_entries.size(),arena.streamer.pending.size(),arena.streamer.last_phase,arena.streamer.last_phase_at,arena.streamer.last_phase_ms,arena.floating_origin.shifts,aliens.physics_usec])

func scenarios():
	aliens.health=100000
	await stationary(false)
	arena.on_foot.test_controls=true
	var observer=LateObserver.new()
	observer.target=self
	observer.process_priority=10000
	observer.process_physics_priority=10000
	root.add_child(observer)
	process_frame.connect(mark.bind("process"))
	physics_frame.connect(mark.bind("physics"))
	RenderingServer.frame_pre_draw.connect(mark.bind("pre_draw"))
	RenderingServer.frame_post_draw.connect(mark.bind("post_draw"))
	for i in 3:
		var label="ridge_"+str(i)
		events.clear()
		previous_refresh=arena.showcases.refresh
		var clock=Time.get_ticks_usec()
		var wall=Time.get_unix_time_from_system()
		recording=true
		await drive(label,9970,9130,0.0)
		recording=false
		var file=FileAccess.open(output.path_join(label+"_events.csv"),FileAccess.WRITE)
		if not file:
			check(false,"ridge output");return
		file.store_line("us,event,frame,tick,arc,lateral,speed,wheels,suspended,refresh,resident,pending,phase,phase_us,phase_ms,origin_shifts,alien_us")
		for row in events:file.store_csv_line(PackedStringArray(row))
		file.close()
		print("RIDGE_CLOCK ",JSON.stringify({"case":label,"ticks_us":clock,"unix_us":roundi(wall*1e6),"end_us":Time.get_ticks_usec(),"end_unix_us":roundi(Time.get_unix_time_from_system()*1e6)}))
	observer.queue_free()
