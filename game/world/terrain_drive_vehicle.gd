extends Node
## Same source preparation, Wishbone controller, saved tuning and cameras as workshop.
const Ring = preload("res://world/terrain_drive_ring.gd")
const START_POINT := Vector2(100,220)
## Bumper to bumper. Seats, gun, wheels and collision follow; 4.8 m was too small for a 1.75 m soldier.
const LENGTH := 5.4
const SIZE := LENGTH/4.8
const SEAT := Vector3(-.48,.92,-.1)*SIZE
const WHEEL := Vector3(-.41,1.4,-.445)*SIZE
var arena: Node3D
var car: RigidBody3D
var vehicles: Array=[]
var actor_template: PackedScene
var original_car: RigidBody3D
var menu: CanvasLayer
var warthog_menu: CanvasLayer
var tank_menu: CanvasLayer
var profile_menus := {}
var driver_look := Vector2.ZERO
var camera_input_idle := 0.0
var camera_forward_time := 0.0
var camera_was_moved := false
var look_spring_offset := Vector3.ZERO
var look_spring_velocity := Vector3.ZERO
var camera_close_view := false
var camera_probe := PhysicsShapeQueryParameters3D.new()
var driving := true
## In the back of a Warthog, on its gun. Ends whenever nobody is in the vehicle.
var manning := false
var gunning: bool:
	get: return manning and driving and turret()!=null
	set(value): manning=value
var turrets := {}
var gunner_model: Node3D
var driver_model: Node3D
var driver_base_scale := Vector3.ONE
var test_controls := false
var test_steer := 0.0
var test_throttle := 1.0
var test_brake := false
var initialized := false
var relocating := false
var saved_values := {}
var freeze_ticks := 0
var brake_ticks := 0
var limited_ticks := 0
var seat_position := SEAT
## Metres right, up and forward of the usual eyes, from the menu.
var driver_eye := Vector3.ZERO
var gunner_eye := Vector3.ZERO
func own_eye() -> Vector3: return seat_position+Vector3(0,.68,-.03)+Vector3(driver_eye.x,driver_eye.y,-driver_eye.z)

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;process_physics_priority=-50
	var importer := preload("res://world/arena_live_content.gd").new()
	var model: Node3D=importer.import_source(ProjectSettings.globalize_path("res://../assets/halo_warthog.zip").simplify_path())
	if not model: push_error("Warthog source unavailable");get_tree().quit(1);return
	for player in model.find_children("*","AnimationPlayer",true,false): player.stop()
	var bounds: AABB=importer.model_bounds(model)
	if bounds.size.x>bounds.size.z: model.rotate_y(-PI/2)
	model.rotate_y(PI);bounds=importer.model_bounds(model)
	model.scale*=LENGTH/maxf(bounds.size.x,bounds.size.z);bounds=importer.model_bounds(model)
	model.position-=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	car=preload("res://world/wishbone_vehicle.gd").new();car.name="Warthog"
	car.collision_layer=2;car.collision_mask=3;arena.add_child(car)
	car.set_stream_ready(false);car.recovery_floor=-INF
	car.add_child(model);bounds=importer.model_bounds(model)
	var collision := CollisionShape3D.new();var box := BoxShape3D.new()
	box.size=Vector3(bounds.size.x*.82,.76*SIZE,LENGTH*.92);collision.shape=box;collision.position.y=.85*SIZE;car.add_child(collision)
	preload("res://world/warthog_finish.gd").finish(model,Callable(importer,"model_bounds"))
	car.track_extension=.18;car.wheel_mount_raise=.14;car.center_of_mass.y=.48*SIZE
	# Cache the finished source before setup reparents wheels into the suspension.
	for child in model.find_children("*","",true,false): child.owner=model
	actor_template=PackedScene.new();actor_template.pack(model)
	car.setup(model,Callable(importer,"model_bounds"));original_car=car;car.reference_mass=800.0
	car.add_child(preload("res://world/vehicle_audio.gd").new())
	car.add_child(preload("res://world/wheel_dirt.gd").new())
	preload("res://world/vehicle_headlights.gd").new().setup(arena,car,model)
	if arena.has_method("performance_features"):
		gunner_model=importer.import_source(ProjectSettings.globalize_path("res://../prototypes/first-operation/gunner.glb").simplify_path())
		if gunner_model: driver_model=figure();car.add_child(driver_model)
	else:
		driver_model=importer.import_source(ProjectSettings.globalize_path("res://../prototypes/first-operation/seated_driver.glb").simplify_path())
		if driver_model: car.add_child(driver_model);driver_model.rotation.y=PI
	if driver_model: driver_base_scale=driver_model.scale;driver_model.position=seat_position-Vector3(0,.98*driver_base_scale.y,0)
	# Only now is he in the seat, so only now can he reach for the wheel.
	if driver_model and driver_model.has_method("drive"): driver_model.drive(car.to_global(WHEEL),car.global_basis.x)
	if arena.has_method("performance_features"):
		preload("res://world/turret_audio.gd").preload_bank()
	importer.contact_debug.free();importer.free()
	vehicles.append(car)
	menu=preload("res://world/vehicle_menu.gd").new()
	menu.legacy_config_path=OS.get_user_data_dir().get_base_dir().path_join("Possession — FOB and sky study").path_join("vehicle_tuning.cfg")
	add_child(menu);warthog_menu=menu
	for label in menu.panel.find_children("*","Label",true,false): label.text=label.text.replace("F2 or Esc","F5 or Esc")
	var config := ConfigFile.new()
	var path: String=menu.config_path
	if config.load(path)!=OK: config.load(menu.legacy_config_path)
	if config.has_section("vehicle"):
		for key in config.get_section_keys("vehicle"):
			var expected: Variant=config.get_value("vehicle",key)
			var actual: Variant=menu.settings.get(key) if key.begins_with("camera_") else car.get(key)
			assert(actual!=null and is_equal_approx(float(actual),float(expected)),"Warthog tuning mismatch: "+key)
			saved_values[key]=actual
	await get_tree().physics_frame
	await place(START_POINT,0)
	fit_gun(car)
	initialized=true
	print("DRIVE_WARTHOG_CONFIG ",JSON.stringify(saved_values))

func place(point: Vector2, yaw: float) -> bool:
	var h: float=arena.source.surface_height(point)
	var estimated := Ring.point(point.x,h,point.y)
	var up := Ring.up_at(estimated)
	var ray := PhysicsRayQueryParameters3D.create(estimated+up*200,estimated-up*200,1)
	var hit := arena.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return false
	# Let the physics server freeze before changing pose; otherwise its next sync
	# can overwrite a teleport requested between physics ticks.
	relocating=true;car.set_stream_ready(false)
	await get_tree().physics_frame
	car.global_transform=Transform3D(Ring.tangent_basis(hit.position,yaw),hit.position+up*.3)
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO;car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO
	car.stream_control.reset();car.reverse_engaged=false;car.balanced_braking=false
	for corner in car.corners: corner.omega=0.0
	await get_tree().physics_frame
	car.reset_physics_interpolation()
	arena.camera.position=car.position+car.basis.z*menu.settings.camera_distance+Ring.up_at(car.position)*menu.settings.camera_height
	relocating=false
	return true

func figure() -> Node3D:
	var made: Node3D=preload("res://world/soldier_figure.gd").new();add_child(made);made.setup(gunner_model.duplicate());remove_child(made);return made

func friends() -> Node: return arena.get("friendlies")

func has_gun(vehicle: Node) -> bool:
	return gunner_model!=null and not vehicle.has_meta("vehicle_kind") and not vehicle.has_method("fire_cannon")

func turret() -> Node: return turrets.get(car.get_instance_id())

## The original Warthog's gun is made ready while loading, the rest when first used.
func fit_gun(vehicle: RigidBody3D) -> bool:
	if not has_gun(vehicle) or vehicle.has_meta("destroyed"): return false
	var id := vehicle.get_instance_id()
	if turrets.has(id): return true
	var gun: Node3D=preload("res://world/wilderness_turret.gd").new();vehicle.add_child(gun)
	if not gun.fit(self,vehicle,figure()): gun.queue_free();return false
	turrets[id]=gun;gun.tree_exiting.connect(func(): turrets.erase(id))
	return true

func take_gun() -> bool:
	if not fit_gun(car): return false
	if friends(): friends().make_room(car,"gun","drive" if driving and not gunning and friends().occupant(car,"drive")==null else "")
	manning=true;driver_look=Vector2.ZERO
	if driver_model: driver_model.hide()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;return true

func swap_seat() -> bool:
	if gunning:
		if friends(): friends().make_room(car,"drive","gun")
		manning=false;driver_look=Vector2.ZERO;return true
	return take_gun()

var look_speed := 1.0
var look_flip := 1.0
func handle_input(event: InputEvent) -> bool:
	if not initialized or not arena.ready_to_play: return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F5:
			menu.set_open(not menu.panel_open);return true
		if event.keycode==KEY_ESCAPE and menu.panel_open:
			menu.set_open(false);return true
		if not arena.loading.dismissed: return false
		if event.keycode==KEY_E:
			driving=not driving;driver_look=Vector2.ZERO
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			return true
		if event.keycode==KEY_G and driving: return swap_seat()
		if event.keycode==KEY_X and driving and friends(): friends().horn(car);return true
		if event.keycode==KEY_SPACE and gunning and friends() and friends().occupant(car,"drive"): friends().driver.hold=not friends().driver.hold;return true
		if event.keycode==KEY_H and driving and car.has_node("Headlights"): car.get_node("Headlights").toggle();return true
		if event.keycode==KEY_C and driving: menu.set_camera_mode(1-int(menu.settings.camera_mode));return true
		if car.has_method("fly_camera") and driving:
			if event.keycode==KEY_R:
				var here := Ring.coordinates(car.global_position)
				car.start_in_air(here.x,here.z,car.heading(-car.global_basis.z).x,200.0);return true
			if event.keycode==KEY_HOME: car.take_aim();return true
		if event.keycode==KEY_HOME: driver_look=Vector2.ZERO;return true
		if event.keycode==KEY_R:
			var ring_position := Ring.coordinates(car.position)
			place(Vector2(ring_position.x,ring_position.z),Ring.tangent_yaw(car.position,-car.global_basis.z));return true
	if menu.opened: return true
	if gunning and not arena.editor.opened:
		if event is InputEventMouseButton:
			if event.pressed: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			return true
		if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			turn_gun(event.relative*Vector2(.0025,.0025*look_flip)*look_speed);return true
		return false
	if driving and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		# The game menu hides the pointer for the whole drive; looking needs no button.
		if not arena.get("game_menu"): Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
		return true
	if driving and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if car.has_method("turn_aim"): car.turn_aim(event.relative*Vector2(.0022,.0022*look_flip)*look_speed);return true
		driver_look.x=wrapf(driver_look.x-event.relative.x*.003*look_speed,-PI,PI) if car.has_method("fire_cannon") else clampf(driver_look.x-event.relative.x*.003*look_speed,-1.6,1.6)
		driver_look.y=clampf(driver_look.y-event.relative.y*.003*look_speed*look_flip,-.7,.5)
		register_camera_input();return true
	return false

func turn_gun(amount: Vector2) -> void:
	driver_look.x=wrapf(driver_look.x-amount.x,-PI,PI);driver_look.y=clampf(driver_look.y-amount.y,-PI/6,PI/6)

func register_camera_input() -> void:
	camera_was_moved=true;camera_input_idle=0.0

func camera_clear_position(pivot: Vector3, wanted: Vector3) -> Vector3:
	if not camera_probe.shape:
		var sphere := SphereShape3D.new();sphere.radius=.28;camera_probe.shape=sphere
	camera_probe.collision_mask=7;camera_probe.exclude=[car.get_rid()]
	camera_probe.transform=Transform3D(Basis.IDENTITY,pivot)
	camera_probe.motion=wanted-pivot
	var safe := arena.get_world_3d().direct_space_state.cast_motion(camera_probe)
	return pivot+camera_probe.motion*maxf(0.0,safe[0]-.04/maxf(.04,camera_probe.motion.length()))

func recenter_camera(delta: float, forward_speed: float) -> void:
	if camera_input_idle<2.0 or camera_forward_time<2.0 or forward_speed<1.0 or menu.opened: return
	driver_look=driver_look.lerp(Vector2.ZERO,1.0-exp(-2.8*delta))
	if driver_look.length_squared()<.000001: driver_look=Vector2.ZERO

func update_look_spring(target_offset: Vector3, delta: float) -> void:
	# Critically damped spring keeps the look target smooth and frame-rate independent.
	var frequency := 3.5
	var displacement := look_spring_offset-target_offset
	var coupled_velocity := look_spring_velocity+displacement*frequency
	var decay := exp(-frequency*delta)
	look_spring_offset=target_offset+(displacement+coupled_velocity*delta)*decay
	look_spring_velocity=(look_spring_velocity-coupled_velocity*frequency*delta)*decay

func update_camera(delta: float) -> void:
	if not initialized: return
	if gunning: turret().aim_camera();return
	if car.has_method("fly_camera"):
		if driver_model: driver_model.hide()
		car.fly_camera(arena.camera,menu.settings,delta);return
	# Match the renderer's vehicle pose rather than the latest discrete physics pose.
	var pose := car.get_global_transform_interpolated()
	var cfg: Dictionary=menu.settings
	arena.camera.fov=cfg.camera_fov
	if int(cfg.camera_mode)==1:
		camera_close_view=false;camera_forward_time=0.0
		arena.camera.global_transform=pose*Transform3D(Basis.from_euler(Vector3(driver_look.y,driver_look.x,0)),own_eye())
		if driver_model:
			# In the Warthog the body stays, without its head, so the hands on the wheel show.
			var own: bool=has_gun(car) and driver_model.has_method("headless")
			driver_model.visible=own
			if own: driver_model.near_limit(arena.camera.near);driver_model.headless(true);driver_model.steer(car)
	else:
		var up := Ring.up_at(pose.origin)
		camera_input_idle+=delta
		var travel := car.linear_velocity.slide(up)
		camera_forward_time=camera_forward_time+delta if travel.dot(-pose.basis.z)>1.0 and not menu.opened else 0.0
		recenter_camera(delta,travel.dot(-pose.basis.z))
		var look_ahead_ready := camera_was_moved and camera_input_idle>=2.0 and travel.length()>2.5
		var spring_target := travel.normalized()*clampf(travel.length()*.45,0.0,4.5) if look_ahead_ready else Vector3.ZERO
		update_look_spring(spring_target,delta)
		var target := pose.origin+up*1.4
		target+=look_spring_offset
		var orbit: Vector3=pose.basis.z*cfg.camera_distance+up*cfg.camera_height
		orbit=Basis(up,driver_look.x)*Basis(pose.basis.x,driver_look.y)*orbit
		var wanted: Vector3=pose.origin+orbit
		# Sweep a small camera volume from the car, independently of look-ahead.
		# A ray from the shifted aim point could start on the far side of a wall.
		var pivot := pose.origin+up*1.4
		wanted=camera_clear_position(pivot,wanted)
		var clearance := wanted.distance_to(pivot)
		camera_close_view=clearance<2.0 if not camera_close_view else clearance<3.0
		if driver_model:
			driver_model.visible=not camera_close_view and not car.has_method("fire_cannon")
			if driver_model.has_method("headless"):
				driver_model.headless(false)
				if driver_model.visible and has_gun(car): driver_model.steer(car)
		if camera_close_view:
			# Temporary driver view avoids staring into the chassis when squeezed.
			# Hysteresis prevents rapid switching along a wall or tree trunk.
			var eye: Vector3=pose*own_eye()
			arena.camera.global_transform=pose*Transform3D(Basis.from_euler(Vector3(driver_look.y,driver_look.x,0)),Vector3.ZERO)
			arena.camera.global_position=camera_clear_position(pivot,eye)
			return
		var next: Vector3=arena.camera.position.lerp(wanted,1-exp(-cfg.camera_smoothing*delta))
		arena.camera.position=camera_clear_position(pivot,next)
		arena.camera.look_at(target,up)

func _physics_process(delta: float) -> void:
	if not initialized or not arena.ready_to_play or relocating: return
	if not driving: camera_forward_time=0.0
	for other in vehicles:
		if other!=car and not other.has_meta("actor_id") and not other.has_meta("trex_held") and not other.has_meta("enemy_crew") and not other.has_meta("destroyed"):
			other.gravity_up=Ring.up_at(other.position)
			other.set_stream_ready(arena.streamer.ready_at(other.position) and not arena.editor.opened and not menu.opened)
			other.controlled=false;other.set_controls(0,0,true)
	car.gravity_up=Ring.up_at(car.position)
	var supply: Node=arena.streamer
	# A plane keeps itself off ground that has not arrived, so it never waits.
	var flies: bool=car.has_method("fly_camera")
	car.set_stream_ready(not car.has_meta("destroyed") and (supply.ready_at(car.position) or (flies and driving)) and not arena.editor.opened and not menu.opened)
	car.stream_speed_limit=INF;car.stream_braking=false;car.stream_brake_amount=0.0;car.stream_drive_scale=1.0
	if driving and not flies:
		var direction := car.linear_velocity.normalized() if car.linear_velocity.length()>2 else -car.basis.z
		var available := 640.0
		for distance in range(16,641,16):
			if not supply.ready_at(car.position+direction*distance): available=distance-16.0;break
		car.stream_control.step(car.linear_velocity.length(),sqrt(7.0*maxf(0,available-24)),available,delta)
		car.stream_speed_limit=car.stream_control.limit;car.stream_brake_amount=car.stream_control.brake
		car.stream_drive_scale=car.stream_control.drive;car.stream_braking=car.stream_brake_amount>.001
	else: car.stream_control.reset()
	car.controlled=driving and not gunning and not menu.opened and arena.loading.dismissed and not car.streaming_suspended
	if car.controlled:
		if test_controls: car.set_controls(test_throttle,test_steer,test_brake)
		elif arena.get("controller") and arena.controller.using_controller: arena.controller.drive(car)
		else: car.driver_controls(Input.is_physical_key_pressed(KEY_W),Input.is_physical_key_pressed(KEY_S),Input.is_physical_key_pressed(KEY_SPACE),float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D)))
	elif gunning and friends() and friends().occupant(car,"drive") and not menu.opened and arena.loading.dismissed and not car.streaming_suspended and not arena.aliens.defeated:
		car.controlled=true;friends().driver.drive(car,delta)
	else: car.balanced_braking=false;car.set_controls(0,0,true)
	freeze_ticks+=int(car.streaming_suspended);brake_ticks+=int(car.stream_braking);limited_ticks+=int(car.stream_drive_scale<.999)

func create_authored_vehicle(pose: Transform3D) -> RigidBody3D:
	var vehicle=preload("res://world/wishbone_vehicle.gd").new()
	vehicle.collision_layer=2;vehicle.collision_mask=3;arena.add_child(vehicle)
	vehicle.set_stream_ready(false);vehicle.recovery_floor=-INF;vehicle.suspension_mask=7
	var model=actor_template.instantiate();vehicle.add_child(model)
	var importer=preload("res://world/arena_live_content.gd").new()
	var bounds=importer.model_bounds(model)
	var collision=CollisionShape3D.new();var box=BoxShape3D.new()
	box.size=Vector3(bounds.size.x*.82,.76*SIZE,LENGTH*.92);collision.shape=box;collision.position.y=.85*SIZE;vehicle.add_child(collision)
	vehicle.track_extension=.18;vehicle.wheel_mount_raise=.14;vehicle.center_of_mass.y=.48*SIZE
	vehicle.setup(model,Callable(importer,"model_bounds"));vehicle.reference_mass=800.0
	for key in saved_values:
		if not key.begins_with("camera_"): vehicle.set(key,saved_values[key])
	importer.contact_debug.free();importer.free()
	vehicle.add_child(preload("res://world/vehicle_audio.gd").new())
	vehicle.add_child(preload("res://world/wheel_dirt.gd").new())
	preload("res://world/vehicle_headlights.gd").new().setup(arena,vehicle,model)
	vehicle.global_transform=pose;vehicle.force_update_transform();vehicle.reset_physics_interpolation();vehicles.append(vehicle)
	return vehicle
func select_vehicle(vehicle: RigidBody3D) -> void:
	manning=false
	if car==vehicle: return
	car.controlled=false;car.set_controls(0,0,true)
	if car.has_method("set_strafe"):car.set_strafe(0)
	var kind: String=vehicle.get_meta("vehicle_kind","")
	if not kind.is_empty():ensure_profile_menu(vehicle,kind)
	elif vehicle.has_method("fire_cannon"): ensure_tank_menu(vehicle)
	menu.set_open(false)
	car=vehicle;menu=profile_menus[kind] if not kind.is_empty() else (tank_menu if vehicle.has_method("fire_cannon") else warthog_menu);menu.car=vehicle
	if vehicle.has_method("take_aim"): vehicle.take_aim()
	seat_position=vehicle.get_meta("driver_seat",Vector3(0,2.4,.8) if vehicle.has_method("fire_cannon") else SEAT)
	look_spring_offset=Vector3.ZERO;look_spring_velocity=Vector3.ZERO
	menu.loading=true
	for key in menu.controls:
		if not key.begins_with("camera_"): menu.controls[key].value=car.get(key)
	menu.loading=false
	if driver_model:
		driver_model.reparent(car,false);driver_model.position=seat_position-Vector3(0,.98*(driver_base_scale.y if has_gun(car) else 1.0),0)
		driver_model.scale=driver_base_scale*(.85 if kind in ["mongoose","ghost"] else 1.0)
		driver_model.visible=not car.has_method("fire_cannon")

## Every Warthog drives the same: a setup changed in one applies to all of them.
func share_tuning(from: CanvasLayer) -> void:
	if from!=warthog_menu: return
	for key in from.controls:
		if key.begins_with("camera_"): continue
		saved_values[key]=from.car.get(key)
		for vehicle in vehicles:
			if is_instance_valid(vehicle) and vehicle!=from.car and not vehicle.has_meta("vehicle_kind") and not vehicle.has_method("fire_cannon"): vehicle.set(key,saved_values[key])

func ensure_profile_menu(vehicle: RigidBody3D, kind: String) -> void:
	if profile_menus.has(kind):return
	var profile=preload("res://world/vehicle_menu.gd").new();profile.vehicle_index=vehicles.find(vehicle)
	profile.config_path=preload("res://world/wilderness_vehicle_factory.gd").profile_path(kind)
	profile.settings.camera_distance=vehicle.get_meta("camera_distance",8.0);profile.settings.camera_height=vehicle.get_meta("camera_height",4.0)
	add_child(profile);profile_menus[kind]=profile
	for label in profile.panel.find_children("*","Label",true,false):label.text=label.text.replace("F2 or Esc","F5 or Esc")
	if arena.get("devices"):arena.devices.add_menu(profile)

func ensure_tank_menu(tank: RigidBody3D) -> void:
	if tank_menu: return
	tank_menu=preload("res://world/vehicle_menu.gd").new();tank_menu.vehicle_index=vehicles.find(tank)
	tank_menu.settings.camera_distance=12.0;tank_menu.settings.camera_height=5.0;add_child(tank_menu)
	for label in tank_menu.panel.find_children("*","Label",true,false): label.text=label.text.replace("F2 or Esc","F5 or Esc")
	arena.devices.add_menu(tank_menu)

func restore_tank() -> void:
	if arena.has_method("performance_features"): preload("res://world/performance_tank_factory.gd").prepare()
	else: preload("res://world/rebuild_tank_factory.gd").prepare()
	for offset in [Vector3(12,0,0),Vector3(-12,0,0),Vector3(0,0,14),Vector3(18,0,12)]:
		var hit=arena.aliens.ground(original_car.global_position+original_car.global_basis*offset)
		if hit.is_empty(): continue
		var pose=Transform3D(Ring.tangent_basis(hit.position,0),hit.position+Ring.up_at(hit.position)*.3)
		var probe=PhysicsShapeQueryParameters3D.new();var box=BoxShape3D.new();box.size=Vector3(3.2,2.4,6.2);probe.shape=box
		probe.transform=pose*Transform3D(Basis.IDENTITY,Vector3(0,1.3,.5));probe.collision_mask=6
		if not arena.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(): continue
		var tank=preload("res://world/rebuild_tank_factory.gd").create(self,pose)
		ensure_tank_menu(tank);return
	push_warning("No clear tank pad near the start. Place an Altay through F1 > Actors.")

func _exit_tree() -> void:
	if is_instance_valid(gunner_model): gunner_model.free()
