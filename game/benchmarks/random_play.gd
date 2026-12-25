extends SceneTree
## Random play, to find crashes and lost controls. Fights, vehicles, seats, weapons,
## creatures, menu and restarts for ten minutes. Run on copied saves. --mode=<seed>
var arena
var mode := "1"
var held := {}
func _initialize(): create_timer(570).timeout.connect(func(): print("MONKEY time up, clean");quit(0));run.call_deferred()
func key(code: int,down: bool):
	var e := InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func mouse(b: int,down: bool):
	var e := InputEventMouseButton.new();e.button_index=b;e.pressed=down;e.position=root.size/2;Input.parse_input_event(e)
func say(t): print("MONKEY %d %s" % [Time.get_ticks_msec(),t])
func run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode=a.trim_prefix("--mode=")
	seed(int(mode));arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter: await process_frame
	arena.loading.close();var start=arena.cloud_review.viewpoints.player_start
	while not start.startup_checked or start.restoring: await process_frame
	var fight=arena.get_node("GullyFight");var foot=arena.on_foot;var kit=arena.vehicle_kit;var n=0
	while true:
		if n%60==0:
			var k=[[true,false,0],[false,false,0],[true,true,0],[false,true,2],[false,false,1]][(n/60)%5];say("fight %s" % [k]);fight.start(k[0],k[1],k[2])
			while fight.preparing: await process_frame
		n+=1;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		var tap=[KEY_E,KEY_E,KEY_E,KEY_G,KEY_G,KEY_C,KEY_C,KEY_X,KEY_B,KEY_F,KEY_Q,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_R,KEY_G][randi()%19]
		say("tap %s drv %s gun %s foot %s hp %d" % [OS.get_keycode_string(tap),kit.driving,kit.gunning,foot.active,arena.aliens.health]);key(tap,true);await process_frame;key(tap,false)
		for h in [KEY_W,KEY_A,KEY_D,KEY_S,KEY_SHIFT,KEY_SPACE]:
			var want=randf()<{KEY_W:.7,KEY_SHIFT:.4,KEY_SPACE:.15}.get(h,.2)
			if want!=held.get(h,false): held[h]=want;key(h,want)
		mouse(MOUSE_BUTTON_LEFT,randf()<.6)
		if foot.active and not arena.aliens.enemies.is_empty() and randf()<.6:
			var u=arena.aliens.enemies.pick_random()
			if is_instance_valid(u) and not u.dead: var to=(u.global_position-foot.global_position).normalized();foot.yaw=preload("res://world/terrain_drive_ring.gd").tangent_yaw(foot.global_position,to);foot.pitch=0.0
		if foot.active and randf()<.15 and is_instance_valid(kit.car): say("hop to car");foot.activate_at(kit.car.global_position+foot.up_direction*1.5+kit.car.global_basis.x*2.6)
		if n%25==0: say("menu");arena.game_menu.open();await create_timer(.3).timeout;arena.game_menu.dialog.hide()
		if n%37==0: say("creature %s" % arena.creatures.begin("reptile" if n%2 else "trex"))
		if n%97==0: say("reset");arena.aliens.reset()
		await create_timer(randf_range(.1,.9)).timeout
