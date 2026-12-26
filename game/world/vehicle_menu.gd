extends CanvasLayer
var kit: Node
var panel: PanelContainer
var settings := {"camera_mode":0.0,"camera_distance":8.0,"camera_height":4.0,"camera_fov":75.0,"camera_smoothing":8.0}
var controls: Dictionary={}
var readout: Label
var panel_open := false
## Anything that waits for this panel waits for the Esc menu as well.
var opened: bool:
	get: return panel_open or (is_instance_valid(kit) and kit.get("arena")!=null and kit.arena.get("menu_open")==true)
	set(value): panel_open=value
var loading := false
var camera_buttons: Array[Button]=[]
var car
var vehicle_index := 0
var config_path="user://vehicle_tuning.cfg"
var legacy_config_path := ""
var title_label: Label
## Complete Warthog rides. Everything not listed stays as the player set it.
const RIDES := {
	"Heavy":{"mass":2400.0,"spring_rate":46000.0,"damping":13000.0,"bump_damping_percent":45.0,"travel_limit":.28,"stop_damping":9000.0,"air_steady":4.0},
	"Original":{"mass":800.0,"spring_rate":28000.0,"damping":2300.0,"bump_damping_percent":100.0,"travel_limit":.28,"stop_damping":0.0,"air_steady":0.0},
}

func _ready() -> void:
	kit=get_parent();car=kit.vehicles[vehicle_index];layer=20
	if car.has_method("fire_cannon") and config_path=="user://vehicle_tuning.cfg": config_path="user://tank_wheel_tuning.cfg"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--vehicle-tuning-dir="):
			config_path=arg.trim_prefix("--vehicle-tuning-dir=").path_join(config_path.get_file());legacy_config_path=""
	panel=PanelContainer.new();panel.position=Vector2(24,24);panel.size=Vector2(540,620);add_child(panel)
	var background=StyleBoxFlat.new();background.bg_color=Color(.055,.065,.075,1)
	background.content_margin_left=16;background.content_margin_right=16;background.content_margin_top=12;background.content_margin_bottom=12
	panel.add_theme_stylebox_override("panel",background)
	var column=VBoxContainer.new();column.add_theme_constant_override("separation",10);panel.add_child(column)
	title_label=Label.new();title_label.text=str(car.get_meta("display_name","ALTAY" if car.has_method("fire_cannon") else "WARTHOG")).to_upper()+" / VEHICLE SETUP";title_label.add_theme_font_size_override("font_size",24);column.add_child(title_label)
	var hint=Label.new();hint.text="F5 or Esc closes · Changes apply immediately\nVehicle brakes while this menu is open.";column.add_child(hint)
	var tabs=TabContainer.new();tabs.custom_minimum_size=Vector2(510,430);column.add_child(tabs)
	if car.get_meta("vehicle_kind","")=="ghost":
		var mobility=page(tabs,"Hovercraft")
		slider(mobility,"top_speed","Speed limit · m/s",8,40,1,car.top_speed)
		slider(mobility,"hover_height","Hover clearance · m",.4,1.4,.05,car.hover_height)
		slider(mobility,"engine_force","Thrust",500,8000,100,car.engine_force)
		slider(mobility,"steer_rate","Turning response",.3,4,.1,car.steer_rate)
	elif car.has_method("fly_camera"):
		var flight=page(tabs,"Flight")
		slider(flight,"top_speed","Full throttle speed · m/s",60,220,5,car.top_speed)
		slider(flight,"boost_speed","Boost speed · m/s",120,500,10,car.boost_speed)
		slider(flight,"agility","Turning",.4,2,.05,car.agility)
	elif car.has_method("fire_cannon"):
		var mobility=page(tabs,"Mobility")
		slider(mobility,"top_speed","Speed limit · m/s",5,18,1,car.top_speed)
		slider(mobility,"engine_force","Drive force per wheel · N",500,4000,100,car.engine_force)
		slider(mobility,"steer_max","Steering · degrees",10,40,1,car.steer_max)
		var suspension=page(tabs,"Suspension")
		slider(suspension,"spring_rate","Wheel spring · N/m",10000,60000,1000,car.spring_rate)
		slider(suspension,"damping","Wheel damping · Ns/m",500,6000,100,car.damping)
		slider(suspension,"travel_limit","Travel each way · m",.12,.28,.01,car.travel_limit)
		var turret=page(tabs,"Turret")
		slider(turret,"turret_rate","Traverse · degrees/s",10,90,5,car.turret_rate)
		slider(turret,"reload_time","Cannon reload · seconds",1,6,.25,car.reload_time)
		slider(turret,"cannon_damage","Direct hit damage",25,200,5,car.cannon_damage)
	else:
		var suspension=page(tabs,"Suspension")
		if not car.has_meta("vehicle_kind"):
			car.reference_mass=RIDES["Original"].mass
			var ride=page(tabs,"Ride");tabs.move_child(ride,0);tabs.current_tab=0
			var rides=HBoxContainer.new();ride.add_child(rides)
			for name in RIDES:
				var choose=Button.new();choose.text=name+" ride";choose.custom_minimum_size=Vector2(150,42);rides.add_child(choose)
				choose.pressed.connect(func(): apply_values(RIDES[name]))
			slider(ride,"mass","Weight · kg (engine and brakes scale with it)",600,4000,50,car.mass)
			slider(ride,"air_steady","Steadiness in the air",0,8,.5,car.air_steady)
			slider(ride,"stop_damping","Hard landing cushion · Ns/m",0,20000,500,car.stop_damping)
			for index in [1,2,3]:
				var row=HBoxContainer.new();ride.add_child(row)
				var keep=Button.new();keep.text="Save as my setup %d"%index;keep.custom_minimum_size=Vector2(190,34);row.add_child(keep)
				var use=Button.new();use.text="Use my setup %d"%index;use.custom_minimum_size=Vector2(190,34);row.add_child(use)
				use.disabled=not FileAccess.file_exists(slot_path(index))
				keep.pressed.connect(func(): save_slot(index);use.disabled=not FileAccess.file_exists(slot_path(index)))
				use.pressed.connect(func(): load_slot(index))
		slider(suspension,"spring_rate","Spring stiffness · N/m",10000,80000,1000,car.spring_rate)
		slider(suspension,"damping","Damping · Ns/m",500,20000,100,car.damping)
		slider(suspension,"bump_damping_percent","Damping over bumps · % (lower absorbs more)",10,100,5,car.bump_damping_percent)
		slider(suspension,"travel_limit","Travel each way · m",.12,.28,.01,car.travel_limit)
		slider(suspension,"grip","Tyre grip",.4,2,.05,car.grip)
		if not car.has_meta("vehicle_kind"):
			var balance=page(tabs,"Balance")
			slider(balance,"balance_side","Centre of mass sideways · cm (right is +)",-60,60,1,car.balance_side)
			slider(balance,"balance_height","Centre of mass height · cm (up is +)",-60,100,1,car.balance_height)
			slider(balance,"balance_forward","Centre of mass forward · cm (front is +)",-120,120,1,car.balance_forward)
			var balance_hint=Label.new();balance_hint.text="0 is the standard place. Lower is harder to roll. Further forward pushes wide in bends; further back slides its tail. Applies to every Warthog.";balance_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;balance.add_child(balance_hint)
			var centre=Button.new();centre.text="Back to standard";balance.add_child(centre)
			centre.pressed.connect(func(): apply_values({"balance_side":0.0,"balance_height":0.0,"balance_forward":0.0}))
		var steering=page(tabs,"Steering")
		slider(steering,"steer_max","Low-speed steering · degrees",10,50,1,car.steer_max)
		slider(steering,"steer_fast","High-speed steering · degrees",5,25,1,car.steer_fast)
		slider(steering,"steer_rate","Steering response · rad/s",.3,4,.1,car.steer_rate)
		var engine=page(tabs,"Engine")
		slider(engine,"engine_force","Drive force per wheel · N",500,4000,100,car.engine_force)
		slider(engine,"top_speed","Speed limit · m/s",8,45,1,car.top_speed)
		slider(engine,"brake_strength","Brake torque per wheel · Nm",300,2000,50,car.brake_strength)
		var axles=page(tabs,"Axles")
		slider(axles,"front_power_percent","Power to front % (remainder to rear)",0,100,5,car.front_power_percent)
		slider(axles,"front_brake_percent","Braking to front % (remainder to rear)",0,100,5,car.front_brake_percent)
		var handbrake=page(tabs,"Handbrake")
		slider(handbrake,"handbrake_feel","Strength / rear slide · %",0,100,5,car.handbrake_feel)
		var handbrake_hint=Label.new();handbrake_hint.text="Higher settings apply stronger braking to the rear tyres, making the Warthog easier to slide.";handbrake_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;handbrake.add_child(handbrake_hint)
	var impacts=page(tabs,"Impacts")
	slider(impacts,"impact_min_speed","Minimum impact speed · m/s",0.25,8,.25,car.impact_min_speed)
	slider(impacts,"impact_damage","Damage per m/s above minimum",0,100,1,car.impact_damage)
	slider(impacts,"impact_forward","Forward launch multiplier",0,4,.1,car.impact_forward)
	slider(impacts,"impact_lift","Upward launch multiplier",0,4,.1,car.impact_lift)
	var impact_hint=Label.new();impact_hint.text="Lower minimum = easier punts. Higher damage = easier kills. Launch also applies to fatal ragdolls. Speed is the closing speed into the alien, not the speedometer.";impact_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;impacts.add_child(impact_hint)
	var camera=page(tabs,"Camera")
	# Keep the value control for settings serialization; expose two clear view buttons.
	var mode=OptionButton.new();mode.add_item("Chase camera");mode.add_item("Driver seat");camera.add_child(mode);controls.camera_mode=mode;mode.hide()
	var views=HBoxContainer.new();camera.add_child(views)
	for i in range(2):
		var button=Button.new();button.text="Chase" if i==0 else "Driver seat";button.toggle_mode=true;button.custom_minimum_size=Vector2(220,42);views.add_child(button);camera_buttons.append(button)
		button.pressed.connect(func(): set_camera_mode(i))
	slider(camera,"camera_distance","Chase distance · m",3,30,.25,settings.camera_distance if car.has_method("fly_camera") else 8.0)
	slider(camera,"camera_height","Chase height · m",1,7,.1,settings.camera_height if car.has_method("fly_camera") else 4.0)
	slider(camera,"camera_fov","Field of view · degrees",55,100,1,75)
	slider(camera,"camera_smoothing","Chase response",1,20,.5,8)
	var note=Label.new();note.text="C switches view while driving · Home centres look.\nChase camera pulls forward when scenery blocks it.";camera.add_child(note)
	readout=Label.new();column.add_child(readout)
	var buttons=HBoxContainer.new();column.add_child(buttons)
	var reset=Button.new();reset.text="Reset defaults";buttons.add_child(reset);reset.pressed.connect(reset_defaults)
	var close=Button.new();close.text="Return to game";buttons.add_child(close);close.pressed.connect(func(): set_open(false))
	load_settings();panel.hide()

func page(tabs: TabContainer,label: String) -> VBoxContainer:
	var box=VBoxContainer.new();box.name=label;box.add_theme_constant_override("separation",12);tabs.add_child(box);return box

func slider(box: VBoxContainer,key: String,label: String,low: float,high: float,step: float,value: float) -> void:
	var text=Label.new();box.add_child(text)
	var slide=HSlider.new();slide.scrollable=false;slide.min_value=low;slide.max_value=high;slide.step=step;slide.value=value;slide.custom_minimum_size=Vector2(480,24);box.add_child(slide)
	slide.gui_input.connect(func(event):
		var game: Node=kit.arena.get("game_menu") if kit.get("arena") else null
		if game: game.adjust.offer(event,slide,panel))
	controls[key]=slide;slide.set_meta("default",value)
	text.text=label+"  "+str(snappedf(value,.01))
	slide.value_changed.connect(func(v):
		text.text=label+"  "+str(snappedf(v,.01))
		if key.begins_with("camera_"): settings[key]=v
		else: car.set(key,v)
		save_settings())

## Setups the player keeps. Nothing writes these
## except the save button, so later tuning cannot lose them.
func slot_path(index: int) -> String:
	return config_path.get_basename()+"-setup-%d.cfg"%index

func save_slot(index: int) -> void:
	var config=ConfigFile.new()
	for key in controls:
		if not key.begins_with("camera_"): config.set_value("vehicle",key,car.get(key))
	if config.save(slot_path(index))!=OK: push_warning("Could not save this Warthog setup")

func load_slot(index: int) -> void:
	var config=ConfigFile.new()
	if config.load(slot_path(index))!=OK: return
	var values={}
	for key in config.get_section_keys("vehicle"): values[key]=config.get_value("vehicle",key)
	apply_values(values)

func apply_values(values: Dictionary) -> void:
	for key in values:
		if controls.has(key) and (values[key] is float or values[key] is int): controls[key].value=values[key]
	save_settings()

func set_open(value: bool) -> void:
	opened=value;panel.visible=value
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func set_camera_mode(index: int) -> void:
	settings.camera_mode=float(index);controls.camera_mode.select(index);kit.driver_look=Vector2.ZERO;save_settings()

func save_settings() -> void:
	if loading: return
	var config=ConfigFile.new()
	for key in controls:
		config.set_value("vehicle",key,settings[key] if key.begins_with("camera_") else car.get(key))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(config_path).get_base_dir())
	config.save(config_path)
	if kit.has_method("share_tuning"): kit.share_tuning(self)

func load_settings() -> void:
	var config=ConfigFile.new()
	if config.load(config_path)!=OK:
		if legacy_config_path.is_empty() or config.load(legacy_config_path)!=OK: return
	loading=true
	for key in controls:
		if not config.has_section_key("vehicle",key): continue
		var v=config.get_value("vehicle",key,null)
		if v==null or not (v is float or v is int): continue
		if key=="camera_mode":
			settings[key]=clampf(float(v),0,1);controls[key].select(int(settings[key]))
		else:
			controls[key].value=clampf(float(v),controls[key].min_value,controls[key].max_value)
			if key.begins_with("camera_"): settings[key]=controls[key].value
			else: car.set(key,controls[key].value)
	loading=false

func reset_defaults() -> void:
	for key in controls:
		if key=="camera_mode": settings[key]=0.0;controls[key].select(0)
		else: controls[key].value=controls[key].get_meta("default")
	save_settings()

func _process(_delta: float) -> void:
	for i in range(camera_buttons.size()): camera_buttons[i].set_pressed_no_signal(int(settings.camera_mode)==i)
	if opened and car.has_method("fire_cannon"): readout.text="%.0f km/h · cannon ready in %.1f s" % [car.linear_velocity.length()*3.6,car.cooldown]
	elif opened and car.has_method("fly_camera"): readout.text="%.0f km/h · %s" % [car.linear_velocity.length()*3.6,car.readout()]
	elif opened and car.get_meta("vehicle_kind","")=="ghost":readout.text="%.0f km/h · %d lift probes grounded" % [car.linear_velocity.length()*3.6,car.grounded_count]
	elif opened: readout.text="%.0f km/h · %d wheels grounded · %.2f m compression" % [car.linear_velocity.length()*3.6,car.grounded_count,car.max_compression]
