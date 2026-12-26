extends "res://world/wilderness_hover_vehicle.gd"
## A plane that flies where you look. The mouse or right stick moves a point in
## the sky; the plane banks and pulls towards it. W and S set the throttle.
## Lift grows with speed, so it takes off, slows in climbs and sinks when slow.
const LIFT_SPEED := 34.0
const GEAR := [Vector3(0,-1.35,-3.1),Vector3(-1.7,-1.35,1.5),Vector3(1.7,-1.35,1.5)]
## Lowest the belly may come to ground that has no solid body yet.
const BELLY := .9
const CEILING := 16000.0
var boost_speed := 300.0
var agility := 1.0
var lever := 0.0
var aim_yaw := 0.0
var aim_pitch := 0.0
var braking_air := false
var boosting := false
var bank_input := 0.0
## Metres between the wheels and the ground below, and whether that ground is solid.
var clearance := 0.0
var airborne := false
var glow: Array = []
var wheels: Node3D
var hum: AudioStreamPlayer3D
var eye := Vector3(0,1.22,-2.5)

func setup_plane(model: Node3D, owner_kit: Node) -> void:
	setup_hover(model,owner_kit)
	mass=2600;top_speed=125;primary_range=1100;primary_damage=26;can_sleep=false
	linear_damp=0;angular_damp=0
	wheels=model.get_node("Gear");glow=model.get_node("Glow").get_children()
	hum=AudioStreamPlayer3D.new();hum.stream=engine_sound();hum.unit_size=14;hum.max_distance=900;hum.volume_db=-60;add_child(hum)

## The aim starts along the nose whenever someone climbs in.
func take_aim() -> void:
	var out := heading(-global_basis.z);aim_yaw=out.x;aim_pitch=out.y

func heading(way: Vector3) -> Vector2:
	var up := Ring.up_at(global_position)
	return Vector2(Ring.tangent_yaw(global_position,way.slide(up).normalized()),asin(clampf(way.dot(up),-1,1)))

func aim_basis() -> Basis: return Ring.tangent_basis(global_position,aim_yaw)*Basis(Vector3.RIGHT,aim_pitch)
func aim_way() -> Vector3: return -aim_basis().z

func turn_aim(amount: Vector2) -> void:
	aim_yaw=wrapf(aim_yaw-amount.x,-PI,PI);aim_pitch=clampf(aim_pitch-amount.y,-1.35,1.35)
	# The point stays within reach of the nose, or the plane would turn the long way.
	var nose := heading(-global_basis.z)
	aim_yaw=nose.x+clampf(wrapf(aim_yaw-nose.x,-PI,PI),-1.5,1.5)

func driver_controls(gas: bool, stop: bool, air_brake: bool, steer: float) -> void:
	var step := get_physics_process_delta_time()
	lever=clampf(lever+(float(gas)*.55-float(stop)*.7)*step,0,1);braking_air=air_brake
	boosting=Input.is_physical_key_pressed(KEY_SHIFT);bank_input=steer
	set_controls(lever,steer,air_brake)

func ground_below(at: Vector3) -> float:
	var arena: Node3D=kit.arena;var p := Vector2(at.x,at.z)
	var limits: Vector2=arena.backdrop.home_limits
	var h := NAN
	if at.x>limits.x and at.x<limits.y: h=arena.source.visible_height(p)
	elif arena.flyover and arena.flyover.covers(at.x,at.z): h=arena.flyover.height(at.x,at.z)
	return h if is_finite(h) else arena.backdrop._far_terrain_h(at.x,at.z)

func _physics_process(delta: float) -> void:
	if freeze or streaming_suspended or corners.is_empty(): return
	var at := Ring.coordinates(global_position);gravity_up=Ring.up_at(global_position)
	var up := gravity_up;var nose := -global_basis.z;var velocity := linear_velocity
	if not controlled: lever=move_toward(lever,0,delta*.5);braking_air=true;boosting=false;bank_input=0
	var speed := velocity.dot(nose);var lift := clampf(speed*absf(speed)/(LIFT_SPEED*LIFT_SPEED),0,1)
	# Engine and drag, balanced so full throttle settles at the chosen speed.
	var fastest := boost_speed if boosting and lever>.05 else top_speed*lever
	var pull := (fastest-speed)*(.55 if boosting else .32)
	var push := clampf(pull,-7.0-(16.0 if braking_air else 0.0),34.0 if boosting else 17.0)
	if grounded_count==0 and lever<.05 and not braking_air: push=maxf(push,-2.5)
	var force := nose*push-up*9.8*(1.0-lift)
	# Wings hold the flight path to the nose.
	var bite := lerpf(.05,3.2,lift);force-=(velocity-nose*speed)*bite
	# They turn the speed rather than losing it.
	force+=nose*(velocity.length()-speed)*bite*lift
	if at.y>CEILING: force-=up*minf(12,(at.y-CEILING)*.02)
	if absf(at.z)>23600: force-=Vector3.BACK*signf(at.z)*minf(60,(absf(at.z)-23600)*.12)
	support(at,force,delta)
	turn_towards_aim(speed,lift,delta)

func support(at: Vector3, force: Vector3, delta: float) -> void:
	var up := gravity_up;var space := get_world_3d().direct_space_state
	var ground := ground_below(at);clearance=at.y+GEAR[1].y-ground
	grounded_count=0;airborne=true
	if clearance<30.0+maxf(0,-linear_velocity.dot(up))*.5:
		hover_query.exclude=[get_rid()]+suspension_exclusions;hover_query.collision_mask=suspension_mask
		var solid: bool=kit.arena.streamer.ready_at(global_position)
		for foot in GEAR:
			var tip := to_global(foot);var lever_arm := tip-global_position
			hover_query.from=tip+up*1.4;hover_query.to=tip-up*.45
			var hit := space.intersect_ray(hover_query);var gap := INF;var normal := up
			if not hit.is_empty() and hit.normal.dot(up)>.3: gap=(tip-hit.position).dot(up);normal=hit.normal
			elif not solid:
				# Tiles have not arrived: the height map is just as firm.
				var p := Ring.coordinates(tip);gap=p.y-ground_below(p)
			if gap>.35: continue
			var rate := (linear_velocity+angular_velocity.cross(lever_arm)).dot(normal)
			var load := clampf((.35-gap)*mass*60-rate*mass*4.5,0,mass*60)
			apply_force(normal*load/3.0,lever_arm);grounded_count+=1;airborne=false
			var side := global_basis.x.slide(normal).normalized();var slip := (linear_velocity+angular_velocity.cross(lever_arm)).dot(side)
			apply_force(-side*slip*mass*2.0,lever_arm)
		if grounded_count>0:
			var roll := linear_velocity.slide(up)
			var hold := 9.0 if (lever<.03 or not controlled) else (12.0 if braking_air else .25)
			force-=roll.limit_length(1.0)*minf(hold,roll.length()/delta)
		if not solid and clearance<-BELLY:
			global_position+=up*(-BELLY-clearance);linear_velocity-=up*minf(0,linear_velocity.dot(up))
	apply_central_force(force*mass)

func turn_towards_aim(speed: float, lift: float, delta: float) -> void:
	var up := gravity_up;var local := global_basis.inverse()*(aim_way() if controlled else -global_basis.z)
	var spin := global_basis.inverse()*angular_velocity;var want := Vector3.ZERO
	if grounded_count>0 and speed<LIFT_SPEED*1.15:
		# Rolling: the nose wheel steers and the wings stay level.
		var level := global_basis.inverse()*up
		var yaw := clampf(atan2(-local.x,-local.z)*1.6+bank_input,-1,1)
		want=Vector3(clampf(asin(clampf(local.y,-1,1))*1.4,0,.5)*smoothstep(LIFT_SPEED*.7,LIFT_SPEED,speed),yaw*clampf(absf(speed)/9.0,0,1)*.7,0)
		want.z=-level.x*3.0
		if want.x<.02: want.x=spin.x
	else:
		var flat := aim_way().slide(up);var course := (-global_basis.z).slide(up)
		var off := course.signed_angle_to(flat,up) if controlled and flat.length()>.05 and course.length()>.05 else 0.0
		var bank := clampf(off*2.1+bank_input*1.15,-1.25,1.25)
		var level := up.slide(global_basis.z).normalized() if absf(global_basis.z.dot(up))<.97 else global_basis.y
		var wing_up := level.rotated(global_basis.z.normalized(),bank)
		var roll := global_basis.y.signed_angle_to(wing_up,global_basis.z)
		var grip := clampf(speed/(LIFT_SPEED*1.4),.12,1)*agility
		var tilt := asin(clampf(local.y,-1,1))
		want=Vector3(clampf(tilt*3.0+absf(sin(bank))*absf(off)*.6,-.7,.85),clampf(atan2(-local.x,-local.z)*1.5+bank_input*.35,-.55,.55),clampf(roll*3.2,-2.6,2.6))*grip
		if bank_input!=0.0: aim_yaw=wrapf(aim_yaw+bank_input*.55*delta,-PI,PI)
		# Too slow to fly: the nose falls.
		if lift<.8 and airborne: want.x-=(.8-lift)*.9*maxf(0,(-global_basis.z).dot(up)+.35)
	angular_velocity=global_basis*spin.lerp(want,1.0-exp(-5.5*delta))

func _process(delta: float) -> void:
	super._process(delta)
	if wheels: wheels.visible=clearance<45.0
	for flame in glow: flame.scale=Vector3.ONE*(.45+lever*.55+(.35 if boosting and lever>.05 else 0.0));flame.scale.z=.3+lever*1.2+(1.6 if boosting and lever>.05 else 0.0)
	if not hum: return
	var on: bool=kit.driving and kit.car==self
	if on and not hum.playing: hum.play()
	hum.volume_db=lerpf(hum.volume_db,-20.0+lever*9.0+(4.0 if boosting else 0.0) if on else -60.0,1.0-exp(-delta*4));hum.pitch_scale=lerpf(hum.pitch_scale,.6+lever*.5+linear_velocity.length()/520.0,1.0-exp(-delta*3))
	if not on and hum.volume_db<-55: hum.stop()

func fly_camera(camera: Camera3D, settings: Dictionary, delta: float) -> void:
	var pose := get_global_transform_interpolated();var up := Ring.up_at(pose.origin)
	var look := aim_basis();var fast := clampf(linear_velocity.length()/300.0,0,1)
	camera.fov=settings.camera_fov+fast*14.0
	if int(settings.camera_mode)==1:
		# The view leads the nose a little, as a head does, and leans with the wings.
		var ahead := pose.basis.orthonormalized().slerp(look,.55)
		camera.global_transform=Transform3D(ahead,pose*eye);return
	var from := pose.origin+up*2.0
	var wanted: Vector3=from+look.z*(settings.camera_distance+fast*5.0)+look.y*settings.camera_height*.45
	var p := Ring.coordinates(wanted);var floor := ground_below(p)+1.5
	if p.y<floor: wanted+=up*(floor-p.y)
	camera.global_position=wanted
	camera.global_basis=Basis.looking_at((from+look.y*1.2-look.z*60.0-wanted).normalized(),up)

func readout() -> String:
	var state := "on the ground" if not airborne else "%.0f m up"%maxf(0,clearance)
	return "Throttle %.0f%%%s  |  %s"%[lever*100," boost" if boosting and lever>.05 else "",state]

## Level flight above the ground here. Also what R does when things go wrong.
func start_in_air(arc: float, lateral: float, yaw: float, above: float) -> void:
	var probe := Vector3(arc,0,lateral);var high := -INF
	for d in [0,300,700,1200]:
		var way: Vector2=Vector2(sin(yaw),cos(yaw))*d;high=maxf(high,ground_below(Vector3(arc+way.x,0,clampf(lateral+way.y,-24000,24000))))
	probe.y=high+above
	var point := Ring.point(probe.x,probe.y,probe.z)
	global_transform=Transform3D(Ring.tangent_basis(point,yaw),point)
	linear_velocity=-global_basis.z*95.0;angular_velocity=Vector3.ZERO;stream_velocity=linear_velocity;stream_angular=Vector3.ZERO
	lever=.8;clearance=above;airborne=true;take_aim();force_update_transform();reset_physics_interpolation()

static func engine_sound() -> AudioStreamWAV:
	var rate := 22050;var count := rate*2;var bytes := PackedByteArray();bytes.resize(count*2)
	var rng := RandomNumberGenerator.new();rng.seed=41;var hiss := PackedFloat32Array();hiss.resize(count);var low := 0.0
	for i in count: low=lerpf(low,rng.randf_range(-1,1),.2);hiss[i]=low
	for i in count:
		var t := float(i)/rate
		# Fade the noise into its own start, so the loop has no click.
		var mix := clampf((i-count+4000)/4000.0,0,1)
		var noise := hiss[i]*(1.0-mix)+hiss[maxi(0,i-count+4000)]*mix if mix>0 else hiss[i]
		bytes.encode_s16(i*2,int(clampf(noise*.9+sin(TAU*110*t)*.12+sin(TAU*223*t)*.07+sin(TAU*447*t)*.04,-1,1)*20000))
	var wav := AudioStreamWAV.new();wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=rate;wav.data=bytes
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD;wav.loop_begin=4000;wav.loop_end=count;return wav
