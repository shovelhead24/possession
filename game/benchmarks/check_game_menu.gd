extends SceneTree
## The Esc menu in the full scene. Run on copied saves with --devices-file set,
## since the menu keeps its own settings file beside that one.
var arena
var failures := 0
var out := ""
func check(ok: bool,text: String) -> void:
	if not ok: failures+=1
	print("MENU ","ok   " if ok else "FAIL ",text)
func _initialize() -> void:
	create_timer(420).timeout.connect(func(): print("MENU FAIL timed out");quit(1));run.call_deferred()
func frames(n: int) -> void:
	for i in n: await process_frame
func press(code: int,ctrl := false,target: Viewport=null) -> void:
	for down in [true,false]:
		var event := InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=down;event.ctrl_pressed=ctrl
		(target if target else root).push_input(event)
	await frames(2)
func shot(title: String) -> void:
	if out=="" or DisplayServer.get_name()=="headless": return
	await frames(3);await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("menu-"+title+".png"))
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-output="): out=arg.trim_prefix("--review-output=")
	arena=load("res://world/wilderness_demo.tscn").instantiate();root.add_child(arena)
	while not arena.ready_to_play or not arena.loading.ready_to_enter: await process_frame
	arena.loading.close();await frames(60)
	var menu=arena.game_menu;var box=menu.dialog;var tour=arena.cloud_review.viewpoints
	while not tour.player_start.startup_checked or tour.player_start.restoring: await process_frame
	check(menu.path.begins_with(arena.devices.settings_path.get_base_dir()),"settings go beside the devices file "+menu.path)
	check(menu.tabs.get_tab_count()==menu.PAGES.size(),"exactly the planned pages")
	for i in menu.PAGES.size(): check(menu.tabs.get_tab_title(i)==menu.PAGES[i],"page "+menu.PAGES[i])
	if not arena.on_foot.active: arena.vehicle_kit.set_driving(false) if arena.vehicle_kit.has_method("set_driving") else arena.on_foot.set_active(true)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await press(KEY_ESCAPE);check(box.visible,"Esc opens the menu")
	check(arena.aliens.paused(),"fights wait");check(not arena.weapons.available(),"weapons wait");check(arena.menu_open,"menu_open is true")
	check(box.size.y<=root.size.y-30 and box.size.x<=root.size.x,"fits the window: %s in %s" % [box.size,root.size])
	await press(KEY_ESCAPE);check(not box.visible and not arena.aliens.paused(),"Esc closes it and the game goes on")
	if DisplayServer.get_name()!="headless": check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"mouse goes back to looking")
	for name in menu.PAGES:
		menu.open(name);await shot(name.to_snake_case().replace(" ","").replace("+","-"))
		var content: Array=menu.pages[name].get_children()
		check(not content.is_empty() and content.all(func(c): return c.visible or c==arena.sky_comparison.dialog),"%s shows everything on it" % name)
		check(menu.pages[name].get_combined_minimum_size().x<=menu.tabs.size.x,"%s is not cut off at the side" % name)
	for i in menu.developer.get_tab_count():
		menu.developer.current_tab=i;await shot("developer-%d" % i)
		var inside: Control=menu.developer.get_tab_control(i).get_child(0).get_child(0)
		check(inside.get_child_count()>0 and inside.get_children().all(func(c): return c.visible),"Developer / %s shows everything on it" % menu.developer.get_tab_title(i))
	for size in [Vector2i(1024,600),Vector2i(1920,1080)]:
		root.size=size;await frames(4);check(box.size.y<=menu.arena.get_viewport().get_visible_rect().size.y,"fits %s" % size)
	root.size=Vector2i(1366,768);await frames(3)
	box.hide();await frames(2)
	await shot("play-view")
	# Every control must still be in the tree: nothing lost in the move.
	for text in ["Drive the Tatra valley","Quit","Restart all enemies  [F7]"]:
		check(menu.pages.Play.find_children("*","Button",true,false).any(func(b): return b.text==text),"Play has "+text)
	check(menu.pages.Play.get_node_or_null("GullyFights")!=null and menu.pages.Play.get_node("GullyFights").get_child_count()>0,"Play has the gully fights")
	for text in ["Nearest reptile","Nearest T. rex","Be yourself again"]:
		check(menu.pages.Play.find_children("*","Button",true,false).any(func(b): return b.text==text),"Play has "+text)
	var sky=arena.sky_comparison;var sky_page: Control=menu.pages["Sky + weather"]
	for key in ["amount","height","far"]: check(sky_page.is_ancestor_of(sky.haze_controls[key]),"haze "+key+" is on Sky + weather")
	check(sky_page.is_ancestor_of(sky.cloud_rows) and sky_page.is_ancestor_of(arena.daylight.sun_rows),"clouds and the fixed sun are too")
	# Every weather must answer to the haze controls, on the ring and near ground.
	var haze_was: float=sky.haze_controls.amount.value;var env: Environment=arena.daylight.environment
	for w in arena.cloud_review.weather.NAMES.size():
		arena.cloud_review.weather.set_preset(w);sky.haze_controls.amount.value=1;var near: float=env.fog_density;var ring: float=arena.backdrop._mat.get_shader_parameter("air_density")
		sky.haze_controls.amount.value=2
		check(near>0 and is_equal_approx(env.fog_density,near*2) and is_equal_approx(arena.backdrop._mat.get_shader_parameter("air_density"),ring*2),"haze amount works in "+arena.cloud_review.weather.NAMES[w])
	sky.haze_controls.amount.value=haze_was
	# Settings do something and are remembered.
	menu.kept.mouse_speed.value=2.0;menu.kept.mouse_flip.button_pressed=true;menu.kept.pad_speed.value=.5;menu.kept.volume.value=50
	check(arena.on_foot.look_speed==2.0 and arena.vehicle_kit.look_speed==2.0 and arena.on_foot.look_flip==-1.0,"mouse settings reach foot and vehicles")
	check(arena.controller.look_speed==.5 and arena.on_foot.pad_speed==.5,"controller speed reaches both")
	check(absf(AudioServer.get_bus_volume_db(0)-linear_to_db(.5))<.01,"volume changes")
	menu.kept.frame_cap.select(2);menu.kept.frame_cap.item_selected.emit(2);check(Engine.max_fps==30,"frame limit changes")
	menu.kept.smoothing.select(0);menu.kept.smoothing.item_selected.emit(0)
	menu.kept.shadow_distance.value=60
	var yaw: float=arena.on_foot.yaw;var turn := InputEventMouseMotion.new();turn.relative=Vector2(10,0)
	arena.on_foot.active=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		arena.on_foot.handle_input(turn);check(absf(yaw-arena.on_foot.yaw-.05)<.001,"mouse turns twice as far at 2x")
	menu.kept.mouse_speed.set_value_no_signal(1);arena.on_foot.look_speed=1.0;Engine.max_fps=120;arena.daylight.shadow_distance=121.0
	menu.restore()
	check(arena.on_foot.look_speed==2.0,"restart restores sensitivity")
	menu.kept.frame_cap.select(0);menu.restore();check(Engine.max_fps==30,"restart restores the frame limit")
	menu.kept.shadow_distance.value=121;menu.kept.mouse_flip.button_pressed=false;menu.kept.mouse_speed.value=1;menu.kept.frame_cap.select(0);menu.kept.frame_cap.item_selected.emit(0)
	# Old test keys wait until asked for.
	var trees_on: bool=arena.trees.visible;var eye: Vector3=arena.camera.global_position
	await press(KEY_F6);check(arena.trees.visible==trees_on,"F6 no longer hides forests by accident")
	await press(KEY_F11);check(Engine.max_fps==120,"F11 no longer lifts the frame limit")
	await press(KEY_F9);check(arena.camera.global_position.distance_to(eye)<20,"F9 no longer throws the camera away")
	menu.test_keys=true;await press(KEY_F11);check(Engine.max_fps==0,"the switch brings the keys back");await press(KEY_F11);menu.test_keys=false
	# Other panels.
	await press(KEY_F4,true);check(box.visible and menu.tabs.current_tab==menu.PAGES.find("Travel"),"Ctrl+F4 opens Travel");box.hide();await frames(2)
	await press(KEY_F3,true);check(box.visible and menu.developer.get_tab_title(menu.developer.current_tab)=="Sky layers","Ctrl+F3 opens the sky layers");box.hide();await frames(2)
	await press(KEY_F5);check(arena.vehicle_kit.menu.panel_open and not box.visible,"F5 still opens vehicle setup");await shot("vehicle")
	await press(KEY_ESCAPE);check(not arena.vehicle_kit.menu.panel_open and not box.visible,"Esc closes vehicle setup first")
	await press(KEY_F1);check(arena.editor.opened,"F1 still opens the editor")
	await press(KEY_ESCAPE);check(not box.visible,"Esc in the editor belongs to the editor")
	if arena.editor.opened: arena.editor.toggle()
	await frames(2)
	# Controller.
	var pad=arena.controller;pad.device=1;pad.set_physics_process(false)
	var state={"buttons":{},"move":Vector2.ZERO,"look":Vector2.ZERO,"rt":0.0,"lt":0.0}
	pad.step(state,.016,true);state.buttons={JOY_BUTTON_START:true};pad.step(state,.016,true);await frames(2)
	check(box.visible,"Start opens the menu")
	var tab: int=menu.tabs.current_tab
	var shoulder := InputEventJoypadButton.new();shoulder.button_index=JOY_BUTTON_RIGHT_SHOULDER;shoulder.pressed=true
	root.push_input(shoulder);await frames(2);check(menu.tabs.current_tab==tab+1,"R1 turns the page")
	shoulder=InputEventJoypadButton.new();shoulder.button_index=JOY_BUTTON_B;shoulder.pressed=true
	root.push_input(shoulder);await frames(1);check(not box.visible,"B closes the menu")
	arena.on_foot.jump_queued=false
	menu.open();await frames(2);box.hide();state.buttons={JOY_BUTTON_START:true,JOY_BUTTON_A:true};pad.step(state,.016,true);await frames(1)
	check(not box.visible and not arena.on_foot.jump_queued,"the closing press does nothing else")
	# L1 is the combat grenade its control list always claimed; digging is on the D-pad.
	state.buttons={};pad.step(state,.016,true)
	arena.on_foot.active=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var frags := get_nodes_in_group("rebuild_frags").size();var digs := get_nodes_in_group("dive_grenades").size()-frags
	state.buttons={JOY_BUTTON_LEFT_SHOULDER:true};pad.step(state,.016,true);await frames(1)
	check(get_nodes_in_group("rebuild_frags").size()==frags+1,"L1 throws the frag grenade")
	state.buttons={};pad.step(state,.016,true);state.buttons={JOY_BUTTON_DPAD_DOWN:true};pad.step(state,.016,true);await frames(1)
	check(get_nodes_in_group("dive_grenades").size()-get_nodes_in_group("rebuild_frags").size()==digs+1,"D-pad down throws the digging grenade")
	check(not "landscapes" in " ".join(menu.unsaved()),"nothing is called unsaved before anything changed")
	print("MENU ","PASS" if failures==0 else "%d FAILURES" % failures)
	quit(1 if failures else 0)
