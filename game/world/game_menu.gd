# see .decisions/ui.md#one-menu-on-escape
extends Node
## The one menu, on Esc or Start. Other scripts still build their own controls;
## this gathers them into pages by what they are for, adds the ordinary settings
## that were missing, and remembers the player's choices between sessions.
const PAGES := ["Play","Controls","Sound","Graphics","Sky + weather","Travel","Developer"]
const KEYS := [
	["ON FOOT",""],["WASD, Space","Move, jump"],["Shift","Sprint"],["Left click","Fire"],["R","Reload"],["Q, 1 to 6","Change weapon"],["G","Frag grenade"],["B","Digging grenade (cuts the terrain)"],["F","Use a door"],["E","Get into a vehicle (from behind a Warthog: its gun)"],["E beside a soldier's seat","Tell him to get out"],
	["DRIVING",""],["WASD, Space","Drive, brake"],["Mouse","Look around"],["Left click","Fire the tank cannon or the Warthog gun"],["X","Horn: soldiers fill the free seats"],["C, Home","Change view, centre view"],["H","Warthog headlights"],["G","Swap between driving and the Warthog gun"],["On the gun: WASD","Send your driver where you are looking"],["On the gun: Space","Driver holds still, or moves again"],["R","Put the vehicle back on its wheels"],["B","Digging grenade"],["E","Get out"],
	["BEING A CREATURE",""],["WASD, Shift, Space","Move, run, jump"],["Left click","Fire or bite"],["Q","Next creature"],["E","Be yourself again"],
	["ANY TIME",""],["Esc","This menu"],["Tab","Hide or show the HUD"],["F1","Edit the world"],["F2","Briefing"],["F5","Vehicle setup"],["F7","Restart enemies"],["Ctrl+F4","Travel page"],["F4, F8","AI labels, record diagnostics"]]
const PAD := [
	["ON FOOT",""],["Left stick, right stick","Move, look"],["R2","Fire"],["X / Square","Use door, enter vehicle or reload"],["Y / Triangle","Change weapon"],["A / Cross","Jump"],["L3","Sprint"],["L1","Frag grenade"],["D-pad down","Digging grenade"],
	["DRIVING",""],["R2, L2","Accelerate, brake"],["R1","Fire the tank cannon"],["B / Circle","Reverse"],["X / Square","Get out"],["Y / Triangle","Change view"],["D-pad up","Headlights"],["L3","Horn: soldiers fill the free seats"],["D-pad left","Swap between driving and the Warthog gun"],["On the gun: left stick, A","Send your driver, or hold him still"],["R2, right stick","Fire and aim the Warthog gun"],["D-pad down","Put the vehicle back on its wheels"],["L1","Digging grenade"],
	["BEING A CREATURE",""],["Left stick, L3, A","Move, run, jump"],["R2","Fire or bite"],["Y / Triangle","Next creature"],["X / Square","Be yourself again"],
	["ANY TIME",""],["Start / Options","This menu"],["Back / Create","Hide or show the HUD"],["In menus","D-pad moves, A selects, B closes, L1 and R1 change page"]]
var arena: Node3D
var dialog: AcceptDialog
var tabs: TabContainer
var pages := {}
var developer: TabContainer
var path := ""
var kept := {}
var restoring := false
var resume_mouse := false
## Old one-press test keys, such as F9 moving the camera across the map.
var test_keys := false
var full_hud := false
var landscapes_loaded := false
var unsaved_note: Label
var quit_button: Button
## Sliders are picked first, then adjusted with the menu out of the way.
var adjust: CanvasLayer

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena
	var review: Node=arena.cloud_review
	path=arena.devices.settings_path.get_base_dir().path_join("menu-settings.cfg")
	dialog=review.dialog;tabs=review.tabs;dialog.title="Menu";dialog.ok_button_text="Resume"
	var old := {}
	for child in tabs.get_children():
		var title: String=tabs.get_tab_title(child.get_index())
		old[title]=child;child.name="Old"+title
	for name in PAGES: pages[name]=add_page(tabs,name)
	build_play(old);build_controls();build_sound();build_graphics(old);build_sky(old)
	adopt(old["Viewpoints"],pages["Travel"])
	build_developer(old)
	for column in old.values():
		if column.get_parent()==tabs: tabs.remove_child(column);column.queue_free()
	for name in PAGES: tabs.move_child(pages[name].get_parent().get_parent(),PAGES.find(name))
	fit();arena.get_viewport().size_changed.connect(fit)
	dialog.visibility_changed.connect(changed)
	dialog.window_input.connect(pad_pages)
	keep_still(dialog)
	adjust=preload("res://world/slider_focus.gd").new();add_child(adjust)
	for slider: Slider in dialog.find_children("*","Slider",true,false): slider.gui_input.connect(func(event): adjust.offer(event,slider,dialog))
	restore()

## The wheel scrolls the page. It must not change whatever passes under the pointer.
static func keep_still(root: Node) -> void:
	for slider: Slider in root.find_children("*","Slider",true,false): slider.scrollable=false
	for box: SpinBox in root.find_children("*","SpinBox",true,false):
		box.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: box.get_line_edit().release_focus())

func add_page(parent: TabContainer,title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new();scroll.name=title;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.follow_focus=true
	parent.add_child(scroll)
	var margin := MarginContainer.new();margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL;margin.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.add_child(margin)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,10)
	var column := VBoxContainer.new();column.add_theme_constant_override("separation",7);margin.add_child(column)
	return column

func fit() -> void:
	var screen: Vector2=arena.get_viewport().get_visible_rect().size
	tabs.custom_minimum_size=Vector2(minf(720,screen.x-60),clampf(screen.y-170,260,640))
	dialog.reset_size()

func adopt(node: Control,page: Control) -> void:
	if node.get_parent(): node.get_parent().remove_child(node)
	page.add_child(node)
	# A TabContainer hides every page but the open one, and they stay hidden.
	node.show()

func heading(page: Control,text: String) -> void:
	var label := Label.new();label.text=text.to_upper();label.add_theme_color_override("font_color",Color(.45,.8,1));page.add_child(label)

func note(page: Control,text: String) -> Label:
	var label := Label.new();label.text=text;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.add_theme_font_size_override("font_size",13);page.add_child(label);return label

func action(parent: Control,text: String,pressed: Callable,tip := "") -> Button:
	var button := Button.new();button.text=text;button.tooltip_text=tip;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.pressed.connect(pressed);parent.add_child(button);return button

func number(page: Control,title: String,low: float,high: float,step: float,value: float,suffix: String,apply: Callable) -> HSlider:
	var row := HBoxContainer.new();page.add_child(row)
	var label := Label.new();label.text=title;label.custom_minimum_size.x=250;row.add_child(label)
	var slider := HSlider.new();slider.min_value=low;slider.max_value=high;slider.step=step;slider.value=value
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER;row.add_child(slider)
	var shown := Label.new();shown.custom_minimum_size.x=70;shown.text=(str(roundi(value)) if step>=1 else String.num(snappedf(value,step)))+suffix;row.add_child(shown)
	slider.value_changed.connect(func(v): shown.text=(str(roundi(v)) if step>=1 else String.num(snappedf(v,step)))+suffix;apply.call(v))
	return slider

func tick(page: Control,title: String,value: bool,apply: Callable) -> CheckBox:
	var box := CheckBox.new();box.text=title;box.button_pressed=value;box.toggled.connect(apply);page.add_child(box);return box

func choice(page: Control,title: String,options: Array,selected: int,apply: Callable) -> OptionButton:
	var row := HBoxContainer.new();page.add_child(row)
	var label := Label.new();label.text=title;label.custom_minimum_size.x=250;row.add_child(label)
	var picker := OptionButton.new();picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for option in options: picker.add_item(option)
	picker.select(selected);picker.item_selected.connect(apply);row.add_child(picker);return picker

func leave(then: Callable) -> void:
	dialog.hide();then.call()

func build_play(old: Dictionary) -> void:
	var page: Control=pages["Play"]
	heading(page,"Fights")
	var travel: Node=old["Viewpoints"]
	var fights: Node=travel.get_node_or_null("GullyFights")
	if fights: adopt(fights,page)
	action(page,"Restart all enemies  [F7]",func(): leave(arena.aliens.reset),"Every squad and predator goes back to where it was placed.")
	if arena.friendlies:
		heading(page,"Friendly soldiers")
		keep("soldiers",choice(page,"How many come with you",["None","One","Two","Three"],3,func(i): arena.friendlies.set_wanted(i)))
		action(page,"Bring them to me",func(): leave(arena.friendlies.gather))
	if arena.creatures:
		heading(page,"Be the enemy")
		var bodies := HBoxContainer.new();page.add_child(bodies)
		action(bodies,"Nearest reptile",func(): leave(arena.creatures.begin.bind("reptile")),"Steer it yourself. E brings you back to your own body.")
		action(bodies,"Nearest T. rex",func(): leave(arena.creatures.begin.bind("trex")),"Steer it yourself. E brings you back to your own body.")
		action(bodies,"Be yourself again",func(): leave(arena.creatures.back))
		heading(page,"Patrols")
		tick(page,"Show patrol routes on the ground",false,arena.patrol_view.set_on)
		tick(page,"Pause all patrols",false,func(on): preload("res://world/actor_route.gd").paused=on)
	heading(page,"Drives")
	var drives := HBoxContainer.new();page.add_child(drives)
	for name in ["DriveValley","DriveDolomites","DrivePad"]:
		var button: Node=travel.get_node_or_null(name)
		if button: adopt(button,drives);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if arena.flyover:
		heading(page,"Fly")
		var flights := HBoxContainer.new();page.add_child(flights)
		action(flights,"Fly over the new land",func(): leave(arena.flyover.fly.bind(true)),"Puts you in a plane above the end of Cork, heading for the Black Forest and the next tower.")
		action(flights,"Take off from here",func(): leave(arena.flyover.fly.bind(false)),"Puts you in a plane in the air above where you are.")
	heading(page,"Change things")
	var tools := HBoxContainer.new();page.add_child(tools)
	action(tools,"Edit the world  [F1]",func(): leave(edit_world),"Terrain, plants, construction, enemies and patrols.")
	action(tools,"Vehicle setup  [F5]",func(): leave(func(): arena.vehicle_kit.menu.set_open(true)),"Ride, handling and camera of your current vehicle.")
	action(tools,"Briefing  [F2]",func(): leave(arena.loading.reopen))
	heading(page,"Leave")
	unsaved_note=note(page,"")
	quit_button=action(page,"Quit",quit_game)

func edit_world() -> void:
	if arena.creatures: arena.creatures.back()
	if arena.cloud_review.viewpoints.active: arena.cloud_review.viewpoints.finish()
	if not arena.editor.opened: arena.editor.toggle()

func unsaved() -> PackedStringArray:
	var found := PackedStringArray()
	for item in [["terrain",arena.destruction],["terrain in the landscapes",arena.showcase_edits],["trees",arena.painted_trees.store],["grass",arena.painted_grass.store],["construction",arena.forge.store],["enemies and routes",arena.actors.store]]:
		if not item[1]: continue
		var pending: bool=item[1].unsaved()
		if item[1]==arena.showcase_edits:
			# The landscapes call themselves unsaved until their own edits have loaded.
			if not item[1].busy(): landscapes_loaded=true
			pending=landscapes_loaded and item[1].current_signature!=item[1].saved_signature
		if pending: found.append(item[0])
	return found

func quit_game() -> void:
	if not unsaved().is_empty() and not quit_button.has_meta("sure"):
		quit_button.set_meta("sure",true);quit_button.text="Quit and lose those changes";return
	get_tree().quit()

func build_controls() -> void:
	var page: Control=pages["Controls"]
	heading(page,"Looking")
	keep("mouse_speed",number(page,"Mouse sensitivity",.2,3,.05,1,"x",func(v): arena.on_foot.look_speed=v;arena.vehicle_kit.look_speed=v))
	keep("mouse_flip",tick(page,"Invert mouse up and down",false,func(on): arena.on_foot.look_flip=-1.0 if on else 1.0;arena.vehicle_kit.look_flip=-1.0 if on else 1.0))
	keep("pad_speed",number(page,"Controller sensitivity",.2,3,.05,1,"x",func(v): arena.on_foot.pad_speed=v;arena.controller.look_speed=v))
	keep("pad_flip",tick(page,"Invert controller up and down",false,func(on): arena.on_foot.pad_flip=-1.0 if on else 1.0;arena.controller.look_flip=-1.0 if on else 1.0))
	build_eyes(page)
	heading(page,"Aim assistance")
	var aim: RefCounted=arena.weapons.aim_assist
	# These already have their own file, shared with the bracket keys.
	for item in [["Auto-aim","strength",0,100,5,"%",100.0],["Auto-aim width","angle_degrees",1,10,.5," deg",1.0],["Controller slows on a target","friction",0,100,5,"%",100.0],["Controller follows a target","adhesion",0,100,5,"%",100.0]]:
		var slider := number(page,item[0],item[2],item[3],item[4],aim.get(item[1])*item[6],item[5],func(v): aim.set(item[1],v/item[6]);aim.save_settings())
		dialog.about_to_popup.connect(func():
			slider.set_value_no_signal(aim.get(item[1])*item[6])
			slider.get_parent().get_child(2).text=String.num(snappedf(slider.value,item[4]))+item[5])
	heading(page,"Controller")
	arena.devices.controller_choice(page)
	for list in [["Keyboard and mouse",KEYS],["Controller",PAD]]:
		heading(page,list[0])
		var grid := GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",24);page.add_child(grid)
		for item in list[1]:
			for text in item:
				var label := Label.new();label.text=text;grid.add_child(label)
				if item[1]=="": label.modulate=Color(1,1,1,.55)

## Where your eyes are, separately on foot, driving and on the gun.
func build_eyes(page: Control) -> void:
	heading(page,"First-person camera")
	note(page,"Centimetres from the usual place. The menu makes way while you move a slider.")
	var sliders: Array[HSlider]=[]
	for view in [["On foot","foot",arena.on_foot,"eye_shift"],["Driving","driver",arena.vehicle_kit,"driver_eye"],["On the gun","gunner",arena.vehicle_kit,"gunner_eye"]]:
		for way in [["left / right","x"],["down / up","y"],["back / forward","z"]]:
			var slider := number(page,view[0]+": "+way[0],-60,60,1,0," cm",func(v):
				var shift: Vector3=view[2].get(view[3]);shift[way[1]]=v*.01;view[2].set(view[3],shift)
				if view[1]=="foot" and arena.on_foot.active: arena.on_foot.update_camera())
			keep("eye_%s_%s"%[view[1],way[1]],slider);sliders.append(slider)
	action(page,"Put the camera back",func(): for slider in sliders: slider.value=0)

func build_sound() -> void:
	var page: Control=pages["Sound"]
	keep("volume",number(page,"Volume",0,100,5,100,"%",func(v): AudioServer.set_bus_volume_db(0,linear_to_db(maxf(v,.01)/100.0));AudioServer.set_bus_mute(0,v<=0)))
	arena.devices.audio_choice(page)

func build_graphics(old: Dictionary) -> void:
	var page: Control=pages["Graphics"]
	heading(page,"Display")
	keep("fullscreen",tick(page,"Full screen",false,func(on): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)))
	var caps := [120,60,30,0]
	keep("full_hud",tick(page,"Full test readout on screen",false,func(on): full_hud=on))
	keep("frame_cap",choice(page,"Frame limit",["120","60","30","No limit"],0,func(i): Engine.max_fps=caps[i];arena.frame_times.clear()))
	adopt(old["Graphics"],page)
	var light: Node=arena.daylight
	heading(page,"Shadows");adopt(light.shadow_rows,page)
	keep("smoothing",arena.get_node("WildernessGraphics").picker)
	keep("shadows",light.shadow_toggle);keep("shadow_quality",light.quality_control)
	keep("shadow_distance",light.distance_slider);keep("shadow_split",light.split_slider)
	keep("shadow_blend",light.blend_toggle);keep("shadow_filter",light.filter_control)

func build_sky(old: Dictionary) -> void:
	var page: Control=pages["Sky + weather"]
	var sky: Node=arena.sky_comparison
	heading(page,"Haze");adopt(sky.haze_rows,page)
	for key in sky.haze_controls: keep("haze_"+key,sky.haze_controls[key])
	heading(page,"Time of day");adopt(old["Daylight"],page)
	heading(page,"Weather");adopt(old["Weather"],page)
	heading(page,"Wind in trees and grass")
	var wind: Node=old["Wind"].get_node_or_null("WindStrength")
	if wind: adopt(wind,page)
	adopt(old["Wind"],page)
	heading(page,"Clouds");adopt(sky.cloud_rows,page);adopt(old["Clouds"],page)
	heading(page,"Fixed sun")
	var sun_note := note(page,"")
	adopt(arena.daylight.sun_rows,page);adopt(arena.daylight.compare_toggle,page)
	# The day cycle resets the sun ten times a second, so these did nothing.
	dialog.about_to_popup.connect(func():
		var cycling: bool=arena.cloud_review.day_cycle.enabled
		sun_note.text="Turn off the day and night cycle above to use these." if cycling else "The day and night cycle is off, so these set the sun."
		arena.daylight.compare_toggle.disabled=cycling
		for box in arena.daylight.sun_rows.find_children("*","SpinBox",true,false): box.editable=not cycling)
	note(page,"Haze is remembered. Time, weather, wind and clouds start fresh each session.")

func build_developer(old: Dictionary) -> void:
	var page: Control=pages["Developer"]
	note(page,"Tests and art comparisons. Nothing here is needed to play, and most of it resets on restart.")
	developer=TabContainer.new();developer.custom_minimum_size.y=430;developer.size_flags_vertical=Control.SIZE_EXPAND_FILL;page.add_child(developer)
	var checks := add_page(developer,"Checks")
	keep("ai_labels",tick(checks,"AI labels over enemies  [F4]",arena.ai_debug.enabled,func(on): arena.ai_debug.enabled=on))
	arena.collision_debug.add_toggle(checks)
	tick(checks,"Show forests",true,func(on): arena.trees.set_enabled(on);arena.painted_trees.set_enabled(on);arena.frame_times.clear())
	tick(checks,"Turn on the one-press test keys",false,func(on): test_keys=on)
	note(checks,"F6 forests, F9 forest camera, F10 tree detail, F11 frame limit. Ctrl+F9, Ctrl+F10 and Ctrl+F12 change clouds.")
	action(checks,"Start or stop recording diagnostics  [F8]",func(): arena.jitter_trace.toggle())
	action(checks,"Reload development changes  [Ctrl+F6]",func(): leave(arena.dev_reload.request))
	var sky: Control=arena.sky_comparison.dialog.get_child(0)
	var back: Node=sky.get_node_or_null("ReviewButton")
	if back: back.hide()
	var ground := add_page(developer,"Terrain")
	adopt(arena.edited_render_lods.dialog.get_child(0),ground)
	for name in ["GroundTitle","GroundRow","GroundNote"]:
		var item: Node=old["Viewpoints"].get_node_or_null(name)
		if item: adopt(item,ground)
	var trees := add_page(developer,"Tree mix");adopt(old["Trees"].get_child(0),trees)
	adopt(sky,add_page(developer,"Sky layers"))
	adopt(old["Water"],add_page(developer,"Trial pool"))

## Remember a control's value, and use the remembered one next session.
func keep(key: String,control: Control) -> void:
	kept[key]=control
	if control is OptionButton: control.item_selected.connect(func(_i): store())
	elif control is BaseButton: control.toggled.connect(func(_on): store())
	else: control.value_changed.connect(func(_v): store())

func store() -> void:
	if restoring: return
	var config := ConfigFile.new()
	for key in kept:
		var control: Control=kept[key]
		config.set_value("menu",key,control.selected if control is OptionButton else (control.button_pressed if control is BaseButton else control.value))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	if config.save(path)!=OK: push_warning("Could not save menu settings")

func restore() -> void:
	var config := ConfigFile.new()
	if config.load(path)!=OK: return
	restoring=true
	for key in kept:
		var control: Control=kept[key];var value: Variant=config.get_value("menu",key) if config.has_section_key("menu",key) else null
		if control is OptionButton:
			if value is int and value>=0 and value<control.item_count and value!=control.selected: control.select(value);control.item_selected.emit(value)
		elif control is BaseButton:
			if value is bool: control.button_pressed=value
		elif value is float or value is int: control.value=clampf(value,control.min_value,control.max_value)
	restoring=false

## Tab titles changed when the windows were merged; old names still work.
func open(title := "Play") -> void:
	if adjust.active: adjust.finish()
	if arena.vehicle_kit.menu.panel_open: arena.vehicle_kit.menu.set_open(false)
	var page: Control=pages.get(title)
	if page: tabs.current_tab=page.get_parent().get_parent().get_index()
	else:
		tabs.current_tab=PAGES.find("Developer")
		for i in developer.get_tab_count():
			if developer.get_tab_title(i)==title: developer.current_tab=i
	if dialog.visible: return
	resume_mouse=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or arena.vehicle_kit.driving
	arena.weapons.trigger_held=false
	kept.ai_labels.set_pressed_no_signal(arena.ai_debug.enabled)
	var list := unsaved()
	unsaved_note.text="" if list.is_empty() else "Not saved: "+", ".join(list)+". Save from Edit the world."
	quit_button.remove_meta("sure");quit_button.text="Quit"
	dialog.popup_centered()
	tabs.get_tab_bar().grab_focus()

func changed() -> void:
	if dialog.visible or adjust.active: return
	# The button that closed the menu is still down; it must not also jump or reopen it.
	for button in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_START]: arena.controller.previous[button]=true
	if not resume_mouse: return
	resume_mouse=false
	settle.call_deferred()

## Back to looking around, unless the button pressed led somewhere with a cursor.
func settle() -> void:
	if arena.menu_open or arena.editor.opened or arena.vehicle_kit.menu.opened or not arena.loading.dismissed or arena.cloud_review.viewpoints.active: return
	if arena.on_foot.active or arena.vehicle_kit.driving or (arena.creatures and arena.creatures.active): Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

## Nothing on screen to point at: no pointer. Covers every way back into play.
func playing() -> bool:
	return arena.ready_to_play and arena.loading.dismissed and not arena.menu_open and not arena.editor.opened and not arena.vehicle_kit.menu.opened and not arena.cloud_review.viewpoints.active and arena.cloud_review.viewpoints.player_start.operation.is_empty() and (arena.on_foot.active or arena.vehicle_kit.driving or (arena.creatures and arena.creatures.active)) and not arena.controller._ui_has_focus()

func _process(_delta: float) -> void:
	if Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and DisplayServer.window_is_focused() and playing(): Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func pad_pages(event: InputEvent) -> void:
	if not event is InputEventJoypadButton or not event.pressed: return
	var step: int={JOY_BUTTON_LEFT_SHOULDER:-1,JOY_BUTTON_RIGHT_SHOULDER:1}.get(event.button_index,0)
	if step!=0: tabs.current_tab=posmod(tabs.current_tab+step,tabs.get_tab_count());tabs.get_tab_bar().grab_focus()
	if event.button_index in [JOY_BUTTON_START,JOY_BUTTON_B]: dialog.hide()

## What a player needs to see. The full readout is a tick box under Graphics.
func short_hud() -> String:
	if arena.creatures and arena.creatures.active and is_instance_valid(arena.creatures.body): return "%d FPS  |  %s" % [Engine.get_frames_per_second(),arena.creatures.readout()]
	var parts := PackedStringArray(["%d FPS" % Engine.get_frames_per_second(),"Health %d%s" % [arena.aliens.health,", respawning" if arena.aliens.defeated else ""]])
	if arena.vehicle_kit.driving: parts.append("%.0f km/h" % (arena.vehicle_kit.car.linear_velocity.length()*3.6))
	if arena.vehicle_kit.driving and arena.vehicle_kit.car.has_method("fly_camera"): parts.append(arena.vehicle_kit.car.readout()+"  |  W S throttle  |  LMB guns  |  Shift boost  |  Space air brake  |  R recover")
	if arena.vehicle_damage and arena.vehicle_kit.driving: parts.append(arena.vehicle_damage.readout())
	if arena.vehicle_kit.gunning: parts.append(arena.vehicle_kit.turret().readout()+("  |  Driver "+arena.friendlies.driver.doing if arena.friendlies and arena.friendlies.occupant(arena.vehicle_kit.car,"drive") else "")+"  |  G driver seat  |  X horn  |  E get out")
	elif arena.vehicle_kit.driving and arena.vehicle_kit.has_gun(arena.vehicle_kit.car): parts.append("G gun  |  X horn")
	parts.append("Esc menu")
	var text := "  |  ".join(parts)
	if arena.vehicle_damage and arena.vehicle_damage.warning(): text+="\n"+arena.vehicle_damage.warning()
	var changed_things := unsaved()
	if not changed_things.is_empty(): text+="\nNot saved: "+", ".join(changed_things)
	if arena.jitter_trace.status.begins_with("RECORDING") or arena.jitter_trace.status.begins_with("Capture"): text+="\n"+arena.jitter_trace.status
	if not arena.on_foot.notice.is_empty(): text+="\n"+arena.on_foot.notice
	elif arena.friendlies and not arena.friendlies.prompt().is_empty(): text+="\n"+arena.friendlies.prompt()
	return text

func handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or not arena.ready_to_play or not arena.loading.dismissed: return false
	var tour: Node=arena.cloud_review.viewpoints
	if adjust.active:
		if event.keycode==KEY_ESCAPE: adjust.finish()
		return true
	if event.keycode==KEY_ESCAPE:
		if dialog.visible: dialog.hide();return true
		if arena.editor.opened or arena.vehicle_kit.menu.panel_open or tour.active or not tour.player_start.operation.is_empty(): return false
		open();return true
	if event.ctrl_pressed and event.keycode==KEY_F3: open("Sky layers");return true
	if test_keys or arena.editor.opened: return false
	if event.ctrl_pressed: return event.keycode in [KEY_F9,KEY_F10,KEY_F12]
	if event.keycode in [KEY_F6,KEY_F9,KEY_F10,KEY_F11]: return true
	# In free flight these moved the camera to four old test views.
	return event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4] and not arena.on_foot.active and not arena.vehicle_kit.driving
