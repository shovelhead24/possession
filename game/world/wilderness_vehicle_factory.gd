extends RefCounted
const Models=preload("res://world/wilderness_vehicle_models.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const TUNING_KEYS=["spring_rate","damping","travel_limit","grip","steer_max","steer_fast","steer_rate","engine_force","top_speed","brake_strength","front_power_percent","front_brake_percent","handbrake_feel","impact_min_speed","impact_damage","impact_forward","impact_lift","turret_rate","reload_time","cannon_damage","hover_height","boost_speed","agility"]

static func profile_path(kind: String) -> String:
	var path="user://wilderness_"+kind+"_tuning.cfg"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--vehicle-tuning-dir="):path=arg.trim_prefix("--vehicle-tuning-dir=").path_join(path.get_file())
	return path

static func create(kind: String, kit: Node, pose: Transform3D) -> RigidBody3D:
	assert(kind in ["mongoose","ghost","scorpion","plane"])
	var specs=Models.specs(kind);var body: RigidBody3D
	if kind=="ghost":body=preload("res://world/wilderness_hover_vehicle.gd").new()
	elif kind=="plane":body=preload("res://world/plane_vehicle.gd").new()
	elif kind=="scorpion":body=preload("res://world/wilderness_scorpion.gd").new()
	else:body=preload("res://world/wishbone_vehicle.gd").new()
	body.name=specs.name;body.set_meta("vehicle_kind",kind);body.set_meta("display_name",specs.name)
	body.set_meta("driver_seat",specs.seat-Vector3.UP*.5 if kind=="ghost" else specs.seat);body.set_meta("camera_distance",specs.camera_distance);body.set_meta("camera_height",specs.camera_height)
	body.set_meta("floating_origin_root",true);body.collision_layer=2;body.collision_mask=7
	kit.arena.add_child(body);body.set_stream_ready(false);body.recovery_floor=-INF;body.suspension_mask=7
	var model=Models.build(kind);body.add_child(model)
	if kind=="ghost":model.position.y=-.5
	var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=specs.hull_size
	collision.shape=shape;collision.position=specs.hull_center-Vector3.UP*.5 if kind=="ghost" else specs.hull_center;body.add_child(collision)
	if kind=="plane":
		var span=CollisionShape3D.new();var panel=BoxShape3D.new();panel.size=Vector3(11,.25,2);span.shape=panel;span.position=Vector3(0,.02,1.2);body.add_child(span)
	if kind=="scorpion":
		for side in [-1.0,1.0]:
			for z in [-1.35,1.35]:
				var pod=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3(1.2,.85,2.15)
				pod.shape=box;pod.position=Vector3(side*1.8,.48,z);body.add_child(pod)
	if kind=="mongoose":
		var importer=preload("res://world/arena_live_content.gd").new()
		body.setup(model,Callable(importer,"model_bounds"));importer.contact_debug.free();importer.free()
		body.mass=450;body.center_of_mass=Vector3(0,.36,0);body.spring_rate=22000;body.damping=1850
		body.engine_force=1200;body.top_speed=27;body.grip=1.2;body.steer_max=34;body.steer_fast=12
		body.add_child(preload("res://world/vehicle_audio.gd").new());body.add_child(preload("res://world/wheel_dirt.gd").new())
	elif kind=="ghost":body.setup_hover(model,kit)
	elif kind=="plane":body.setup_plane(model,kit)
	else:body.setup_tank(model,kit)
	body.mass=specs.mass
	if kit.arena.get("on_foot"):
		var walker=kit.arena.on_foot.get_rid()
		if walker not in body.suspension_exclusions:body.suspension_exclusions.append(walker)
	var config=ConfigFile.new()
	if config.load(profile_path(kind))==OK:
		for key in TUNING_KEYS:
			if body.get(key)==null or not config.has_section_key("vehicle",key):continue
			var value=config.get_value("vehicle",key)
			if (value is float or value is int) and is_finite(float(value)):body.set(key,value)
	body.global_transform=pose;body.gravity_up=Ring.up_at(pose.origin);body.reset_physics_interpolation()
	body.actor_impact.connect(func(target,point,relative,normal):
		if is_instance_valid(target) and target.has_method("vehicle_impact"):target.vehicle_impact(body,point,relative,normal))
	kit.vehicles.append(body);return body
