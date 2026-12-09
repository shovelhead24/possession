extends "res://world/wishbone_vehicle.gd"
## Four-probe ground-effect craft; shares vehicle controls, streaming and impacts.
const Ring=preload("res://world/terrain_drive_ring.gd")
var hover_height=.8
var hover_reach=2.0
var strafe=0.0
var kit: Node
var last_supported_pose=Transform3D.IDENTITY
var has_supported_pose=false
var hover_query=PhysicsRayQueryParameters3D.new()
var primary_muzzles: Array[Node3D]=[]
var primary_cooldown=0.0
var primary_shots=0
var primary_damage=10.0
var primary_range=220.0
var primary_last_hit: Dictionary={}

func _ready() -> void:
	super._ready()
	set_meta("floating_origin_root",true)
	mass=600;center_of_mass=Vector3.ZERO
	linear_damp=.04;angular_damp=.12
	spring_rate=20000;damping=2800;engine_force=4200;brake_strength=5400
	top_speed=26;steer_max=48;steer_fast=24;steer_rate=2.5
	suspension_mask=7;travel_limit=.55

func setup_hover(model: Node3D, owner_kit: Node) -> void:
	shell=model;kit=owner_kit
	if is_instance_valid(kit) and is_instance_valid(kit.arena.get("on_foot")):
		suspension_exclusions.append(kit.arena.on_foot.get_rid())
	if is_instance_valid(model):
		for muzzle_name in ["MuzzleLeft","MuzzleRight"]:
			var muzzle=model.get_node_or_null(muzzle_name)
			if muzzle is Node3D:primary_muzzles.append(muzzle)
	for x in [-1.0,1.0]:
		for z in [-1.2,1.2]:
			var hub=Node3D.new();hub.position=Vector3(x,0,z);add_child(hub)
			var spin=Node3D.new();hub.add_child(spin)
			var marker=MeshInstance3D.new();var sphere=SphereMesh.new();sphere.radius=.07;sphere.height=.14;marker.mesh=sphere;spin.add_child(marker);hub.hide()
			corners.append({"anchor":Vector3(x,0,z),"side":signf(x),"front":z<0,"radius":.3,"hub":hub,"spin":spin,"links":[],"omega":0.0,"travel":0.0,"compression":0.0,"grounded":false,"slip":0.0,"contact":Vector3.ZERO,"drive_allocation":0.0,"brake_allocation":0.0})

func driver_controls(gas: bool, stop_reverse: bool, biased_stop: bool, steer: float) -> void:
	var forward=-global_basis.z.slide(gravity_up).normalized()
	if gas:reverse_engaged=false
	elif stop_reverse and not reverse_engaged and absf(linear_velocity.dot(forward))<.55:reverse_engaged=true
	balanced_braking=stop_reverse and not reverse_engaged and not gas
	set_controls(1.0 if gas else (-1.0 if stop_reverse and reverse_engaged else 0.0),steer,biased_stop or balanced_braking)
	handbrake_active=biased_stop

func set_strafe(value: float) -> void:strafe=clampf(value,-1,1)

func set_stream_ready(value: bool) -> void:
	super.set_stream_ready(value)
	if not value:
		grounded_count=0
		for corner in corners:corner.grounded=false

func origin_shifted(delta: Vector3) -> void:
	super.origin_shifted(delta)
	if has_supported_pose:last_supported_pose.origin-=delta

func toggle_inspection() -> void:
	inspection=not inspection
	if shell:shell.visible=not inspection
	for corner in corners:corner.hub.visible=inspection

func primary_available() -> bool:
	if not is_instance_valid(kit) or primary_muzzles.size()!=2 or not controlled or freeze or streaming_suspended:return false
	var arena=kit.arena
	if not kit.driving or kit.car!=self or not arena.ready_to_play or not arena.loading.dismissed or arena.editor.opened or kit.menu.opened:return false
	if not is_instance_valid(arena.get("weapons")) or not DisplayServer.window_is_focused():return false
	var pad=arena.get("controller")
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED and not (pad and pad.using_controller):return false
	for modal in get_tree().get_nodes_in_group("controller_modal_ui"):
		if modal is Window and modal.visible:return false
	var focused=arena.get_viewport().gui_get_focus_owner()
	return not (is_instance_valid(focused) and focused.is_visible_in_tree())

func _process(delta: float) -> void:
	primary_cooldown=maxf(0,primary_cooldown-delta)
	if not primary_available():return
	var pad=kit.arena.get("controller")
	if (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or (pad and pad.using_controller and pad.buttons.get(JOY_BUTTON_RIGHT_SHOULDER,false)):
		fire_primary()

func trace_primary(start: Vector3, end: Vector3) -> Dictionary:
	var arena=kit.arena
	var ray=PhysicsRayQueryParameters3D.create(start,end,7|16);var excluded: Array[RID]=[get_rid()]
	if is_instance_valid(arena.get("on_foot")):excluded.append(arena.on_foot.get_rid())
	ray.exclude=excluded
	ray.hit_from_inside=true;ray.collide_with_areas=true
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	var stop: Vector3=hit.position if not hit.is_empty() else end
	var authored=preload("res://world/weapon_obstruction.gd").cast(arena,start,stop)
	return authored if not authored.is_empty() else hit

func fire_primary() -> bool:
	if primary_cooldown>0 or not primary_available():return false
	primary_cooldown=.16;primary_shots+=1;primary_last_hit={}
	var weapons=kit.arena.weapons
	var forward=-global_basis.z.normalized()
	for muzzle in primary_muzzles:
		var bore=muzzle.global_position;var breech=bore-forward*.9
		var hit=trace_primary(breech,bore+forward*primary_range)
		var end: Vector3=hit.position if not hit.is_empty() else bore+forward*primary_range
		var start=bore if (end-breech).dot(forward)>=.9 else breech
		weapons.effects.append({"from":start,"to":end,"color":Color(.1,.85,1),"ttl":.11,"hit":not hit.is_empty()})
		if not hit.is_empty():primary_last_hit=hit;weapons.apply_hit(hit,primary_damage,breech)
	while weapons.effects.size()>16:weapons.effects.pop_front()
	weapons.update_effects()
	if kit.arena.get("aliens"):kit.arena.aliens.alert_shot(global_position)
	return true

func _physics_process(delta: float) -> void:
	# A frozen streaming body must not accumulate motor or hover impulses.
	if freeze or streaming_suspended or corners.is_empty():return
	gravity_up=Ring.up_at(global_position)
	apply_central_force(-gravity_up*mass*9.8)
	var space=get_world_3d().direct_space_state
	hover_query.exclude=[get_rid()]+suspension_exclusions;hover_query.collision_mask=suspension_mask
	grounded_count=0;max_compression=0
	var ground_normal=Vector3.ZERO
	for corner in corners:
		var mount=to_global(corner.anchor);var lever=mount-global_position
		hover_query.from=mount+gravity_up*.6
		hover_query.to=mount-gravity_up*(hover_height+hover_reach)
		var hit=space.intersect_ray(hover_query)
		corner.grounded=false;corner.slip=0.0;corner.compression=0.0;corner.omega=0.0
		corner.trace_normal=hit.get("normal",Vector3.ZERO);corner.trace_collider=hit.get("collider_id",0)
		if hit.is_empty() or hit.normal.dot(gravity_up)<.4:continue
		var clearance=(mount-hit.position).dot(gravity_up)
		var error=hover_height-clearance
		var point_velocity=linear_velocity+angular_velocity.cross(lever-global_basis*center_of_mass)
		var support_velocity=Vector3.ZERO
		if hit.collider is RigidBody3D:
			support_velocity=hit.collider.linear_velocity+hit.collider.angular_velocity.cross(hit.position-hit.collider.global_position)
		# Damp changes in clearance, not vertical travel while following a hill.
		var clearance_speed=(point_velocity-support_velocity).dot(hit.normal)/maxf(.4,hit.normal.dot(gravity_up))
		var spring=error*spring_rate*.25;var damper=-clearance_speed*damping*.5
		var load=clampf(mass*9.8*.25+spring+damper,0,mass*9.8*1.5)
		apply_force(gravity_up*load,lever);forces_applied+=1
		grounded_count+=1;ground_normal+=hit.normal;corner.grounded=true;corner.contact=hit.position
		corner.compression=maxf(0,error);corner.travel=clampf(error,-travel_limit,travel_limit)
		corner.omega=linear_velocity.dot(-global_basis.z)/corner.radius
		max_compression=maxf(max_compression,corner.compression)
		if trace_suspension:corner.trace_forces={"spring_force":spring,"damper_force":damper,"load":load,"target_y":clearance,"contact_up_speed":clearance_speed,"ray_from":[hover_query.from.x,hover_query.from.y,hover_query.from.z],"ray_to":[hover_query.to.x,hover_query.to.y,hover_query.to.z]}
	var supported=grounded_count>0
	var surface_up=ground_normal.normalized() if supported else gravity_up
	var forward=(-global_basis.z).slide(surface_up).normalized()
	if forward.length_squared()<.1:forward=(-global_basis.z).slide(gravity_up).normalized()
	var right=forward.cross(surface_up).normalized()
	var speed=linear_velocity.dot(forward);var lateral=linear_velocity.dot(right)
	var planar=linear_velocity.slide(gravity_up)
	var grip_scale=float(grounded_count)/4.0
	var drive=clampf(throttle,-1,1)*engine_force*stream_drive_scale if controlled and supported else 0.0
	var maximum=top_speed if throttle>=0 else top_speed*.45
	drive*=clampf((1-maxf(0,speed*signf(throttle))/maxf(1,maximum))*4,0,1)
	if planar.length()>stream_speed_limit:drive=0
	var brake_amount=1.0 if (not controlled or braking or balanced_braking or handbrake_active) else 0.0
	if stream_braking:brake_amount=maxf(brake_amount,stream_brake_amount)
	var forward_brake=clampf(-speed*mass*4,-brake_strength,brake_strength)*brake_amount
	var drag=-speed*mass*(.08 if supported else .015)
	var requested_strafe=strafe if controlled else 0.0
	var side_force=clampf((requested_strafe*6-lateral)*mass*2.8*maxf(.05,grip),-mass*15,mass*15)*grip_scale
	apply_central_force(forward*(drive+forward_brake+drag)*grip_scale+right*side_force)
	for corner in corners:
		corner.drive_allocation=drive*.25;corner.brake_allocation=brake_strength*brake_amount*.25
	# Spring probes handle terrain changes; this damped torque keeps the craft
	# upright through crests and jumps without directly rotating or teleporting it.
	var upright=Quaternion(global_basis.y.normalized(),surface_up)
	var angle=upright.get_angle();var axis=upright.get_axis() if angle>.0001 else Vector3.ZERO
	var tilt_velocity=angular_velocity.slide(gravity_up)
	apply_torque(axis*angle*mass*28-tilt_velocity*mass*5)
	var steer_limit=deg_to_rad(lerpf(steer_max,steer_fast,clampf(absf(speed)/maxf(1,top_speed),0,1)))
	steering=move_toward(steering,clampf(turn,-1,1)*steer_limit,delta*steer_rate)
	var yaw_target=steering*1.35 if controlled else 0.0
	apply_torque(gravity_up*(yaw_target-angular_velocity.dot(gravity_up))*mass*5)
	if grounded_count>=3 and global_basis.y.dot(gravity_up)>.7:
		last_supported_pose=global_transform;has_supported_pose=true
	if has_supported_pose and Ring.coordinates(global_position).y<recovery_floor:
		global_transform=last_supported_pose;linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
		stream_velocity=Vector3.ZERO;stream_angular=Vector3.ZERO;reverse_engaged=false
