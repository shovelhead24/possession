extends "res://world/rebuild_tank.gd"
## Four track pods on the shared eight-contact vehicle suspension.
var rollers: Array[Node3D]=[]
func _ready() -> void:
	super._ready()
	mass=2600;center_of_mass=Vector3(0,.65,.15)
	spring_rate=45000;damping=4300;engine_force=2600;top_speed=14;brake_strength=1600
	steer_max=28;steer_fast=12;grip=1.25;reload_time=2.5;cannon_damage=125

func setup_tank(model: Node3D, owner_kit: Node) -> void:
	kit=owner_kit;shell=model
	turret=model.get_node("Turret");barrel=turret.get_node("Barrel");muzzle=barrel.get_node("Muzzle")
	for node in model.find_children("*","Node3D",true,false):
		if node.has_meta("track_wheel_radius"):rollers.append(node)
	cannon_audio=AudioStreamPlayer3D.new();cannon_audio.stream=preload("res://world/mechanical_audio.gd").make_sound(true)
	cannon_audio.volume_db=-12;cannon_audio.unit_size=12;add_child(cannon_audio)
	build_contacts()

func build_contacts() -> void:
	if kit.arena.get("on_foot"):suspension_exclusions.append(kit.arena.on_foot.get_rid())
	for side in [-1.0,1.0]:
		for z in [-2.0,-.9,.9,2.0]:
			var center=Vector3(side*1.8,.52,z)
			var hub=Node3D.new();add_child(hub);hub.position=center
			var spin=Node3D.new();hub.add_child(spin)
			corners.append({"anchor":center-Vector3(side*rest_hub.x,rest_hub.y,0),"side":side,"radius":.52,"hub":hub,"spin":spin,"links":[],"front":z<0,"travel":0.0,"compression":0.0})

func _physics_process(delta: float) -> void:
	if freeze or streaming_suspended:return
	gravity_up=Ring.up_at(global_position);suspension_step(delta)
	animation_clock+=delta
	var distance=kit.arena.camera.global_position.distance_squared_to(global_position)
	if animation_clock<(1.0/30.0 if distance<3600 else .1):return
	track_speeds=Vector2.ZERO
	for corner in corners:track_speeds[0 if corner.side<0 else 1]+=corner.get("omega",0.0)*corner.radius/4.0
	if distance<40000:
		for roller in rollers:
			var side=0 if float(roller.get_meta("track_side",1))<0 else 1
			roller.rotate_x(-track_speeds[side]*animation_clock/float(roller.get_meta("track_wheel_radius")))
	animation_clock=0

func fire_cannon() -> bool:
	if cooldown>0 or not kit.driving or kit.car!=self or kit.menu.opened or kit.arena.editor.opened or not kit.arena.loading.dismissed:return false
	cooldown=reload_time;cannon_audio.play()
	# Trace from the breech, including procedural construction outside physics range.
	var start=barrel.global_position;var end=muzzle.global_position-muzzle.global_basis.z*450
	var ray=PhysicsRayQueryParameters3D.create(start,end,7);ray.exclude=[get_rid(),kit.arena.on_foot.get_rid()]
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	var stop: Vector3=hit.position if not hit.is_empty() else end
	var authored=preload("res://world/weapon_obstruction.gd").cast(kit.arena,start,stop)
	if not authored.is_empty():hit=authored
	var point: Vector3=hit.position if not hit.is_empty() else end
	var weapons=kit.arena.weapons
	weapons.effects.append({"from":muzzle.global_position,"to":point,"color":Color(1,.7,.2),"ttl":.16,"hit":not hit.is_empty()});weapons.update_effects()
	if kit.arena.get("aliens"):kit.arena.aliens.alert_shot(global_position)
	if not hit.is_empty():
		weapons.apply_hit(hit,cannon_damage,start)
		for prop in get_tree().get_nodes_in_group("blast_props"):
			if prop.has_method("blast_impulse"):prop.blast_impulse(point,6.0,4500.0)
		if hit.get("normal",Vector3.ZERO).dot(Ring.up_at(point))>.1 and kit.arena.has_method("request_crater"):
			kit.arena.request_crater(point+hit.normal*.4,3.0)
	return true
