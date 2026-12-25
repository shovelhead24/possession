extends CharacterBody3D
## One friendly soldier: follows the player, fights with a rifle, and sits in or
## gets out of vehicle seats when friendly_squad.gd says so.
const Ring := preload("res://world/terrain_drive_ring.gd")
const Figure := preload("res://world/soldier_figure.gd")
## Only enemies look for this layer: the player's shots and vehicles pass by.
const LAYER := 64
const SIGHT := 60.0
const TRACER := Color(.35,1,.45)
enum { FOOT, BOARDING, SEATED, DOWN }
var state := FOOT
var squad: Node
var arena: Node3D
var figure: Node3D
var shape: CollisionShape3D
var sound: AudioStreamPlayer3D
var label: Label3D
var number := 0
var health := 100.0
## {car,role} while boarding or seated.
var seat := {}
var boarding_time := 0.0
var foe: Node3D
var look_wait := 0.0
var burst := 0
var shot_wait := 1.0
var hurt_time := 0.0
var down_time := 0.0
var swerve := 0.0
var swerve_time := 0.0
var still := 0.0
var climb := 1.0
var climb_from := Transform3D.IDENTITY

func setup(owner_squad: Node,index: int,model: Node3D,rifle: Node3D) -> void:
	squad=owner_squad;arena=squad.arena;number=index;name="Friendly%d" % (index+1)
	collision_layer=LAYER;collision_mask=3;floor_snap_length=.5;floor_max_angle=deg_to_rad(50)
	platform_floor_layers=0;platform_wall_layers=0
	shape=CollisionShape3D.new();var capsule := CapsuleShape3D.new();capsule.radius=.3;capsule.height=1.7;shape.shape=capsule;shape.position.y=.85;add_child(shape)
	figure=Figure.new();add_child(figure);figure.setup(model);figure.arm(rifle)
	label=Label3D.new();label.text="FRIENDLY";label.modulate=Color(.45,.9,1);label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.font_size=20;label.pixel_size=.003;label.position.y=2.0;label.visibility_range_end=40;add_child(label)
	sound=AudioStreamPlayer3D.new();sound.stream=load("res://plasma_rifle.mp3");sound.volume_db=-14;sound.unit_size=8;sound.max_distance=90;sound.max_polyphony=2;add_child(sound)

func stand_at(feet: Vector3,way: Vector3) -> void:
	if get_parent()!=squad: reparent(squad,false)
	label.show();seat={};state=FOOT;velocity=Vector3.ZERO;still=0;climb=1
	collision_layer=LAYER;shape.disabled=false;up_direction=Ring.up_at(feet)
	var flat := way.slide(up_direction);if flat.length_squared()<.01: flat=Vector3.FORWARD.slide(up_direction)
	global_transform=Transform3D(Basis.looking_at(flat.normalized(),up_direction),feet)
	figure.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*Figure.SIZE),Vector3.ZERO);figure.held();figure.play("idle");reset_physics_interpolation()

func board(car: Node3D,role: String) -> void:
	state=BOARDING;seat={"car":car,"role":role};boarding_time=0;still=0

## Take a seat now. The hop from outside is only for show.
func sit(car: Node3D,role: String) -> void:
	label.hide();var from := global_transform;var hop: bool=state==BOARDING
	state=SEATED;seat={"car":car,"role":role};velocity=Vector3.ZERO;collision_layer=0;shape.disabled=true;foe=null
	figure.animation.stop(true);figure.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*Figure.SIZE),Vector3.ZERO)
	var mount: Node3D=squad.mount_of(car,role)
	reparent(mount,false);transform=squad.seat_pose(car,role);reset_physics_interpolation()
	climb=1
	if hop: climb=0;climb_from=mount.global_transform.affine_inverse()*from
	pose()

func struck(damage: float) -> void:
	if state==DOWN: return
	health-=damage;hurt_time=4
	if health<=0:
		if state==SEATED: squad.unseat(self)
		state=DOWN;down_time=0;seat={};collision_layer=0;label.hide()
		figure.held();figure.play("hit")

func muzzle_point() -> Vector3: return figure.muzzle()

func _physics_process(delta: float) -> void:
	if arena.aliens.paused(): return
	if state==DOWN: step_down(delta);return
	hurt_time=maxf(0,hurt_time-delta)
	if hurt_time<=0: health=minf(100,health+delta*8)
	look_wait-=delta
	if look_wait<=0:
		look_wait=.35+number*.04
		var before := foe;foe=squad.pick_foe(eye(),SIGHT if state!=SEATED or seat.role!="gun" else 130.0,skipped())
		if foe!=before: shot_wait=maxf(shot_wait,.35)
	if state==SEATED:
		if seat.role=="ride": fire(delta)
		return
	if not arena.streamer.ready_at(global_position): velocity=Vector3.ZERO;return
	up_direction=Ring.up_at(global_position)
	var wish := Vector3.ZERO;var pace := 0.0
	if state==BOARDING:
		if not is_instance_valid(seat.car): state=FOOT;seat={};return
		boarding_time+=delta
		var door: Vector3=squad.door(seat.car,seat.role);wish=(door-global_position).slide(up_direction);pace=8.5
		var gap := wish.length()
		if seat.car.linear_velocity.length()<3 and (gap<1.3 or (gap<4.5 and still>1.2)):
			sit(seat.car,seat.role);return
		if boarding_time>25 or gap>90: state=FOOT;seat={}
	else:
		var post: Vector3=squad.post(self);wish=(post-global_position).slide(up_direction)
		var gap := wish.length()
		if gap>12: pace=14.5 if gap>18 and arena.on_foot.sprinting else 9.6
		elif gap>(4.5 if foe else 1.8): pace=5.5 if gap>5 else 2.6
		if foe and gap<22: pace=0.0
	if pace>0:
		var way := steer(wish.normalized(),delta)
		face(way,delta*9);velocity=way*pace+up_direction*velocity.dot(up_direction)
		figure.play("run" if pace>3 else "walk",pace/5.6 if pace>3 else pace/1.7)
	else:
		velocity=up_direction*velocity.dot(up_direction)
		if foe: face(foe.global_position-global_position,delta*8)
		if figure.animation.current_animation!="fire" or not figure.animation.is_playing(): figure.play("idle")
	velocity-=up_direction*20*delta
	var from := global_position;move_and_slide()
	still=still+delta if pace>0 and (global_position-from).slide(up_direction).length()<pace*delta*.25 else 0.0
	if still>.8 and is_on_floor(): velocity+=up_direction*6
	if pace==0: fire(delta)

## Lean round whatever is in the way, and keep to the side that worked.
func steer(way: Vector3,delta: float) -> Vector3:
	swerve_time-=delta
	if swerve_time<=0:
		swerve_time=.18
		var best := swerve
		for turn in [0.0,.45,-.45,.95,-.95,1.5,-1.5,2.1,-2.1]:
			var bend: float=turn*(-1.0 if swerve<0 else 1.0)
			if clear(way.rotated(up_direction,bend)): best=bend;break
		swerve=best
	return way.rotated(up_direction,swerve)

func clear(way: Vector3) -> bool:
	var space := get_world_3d().direct_space_state;var side := way.cross(up_direction)*.32
	for across in [-1.0,1.0]:
		var from: Vector3=global_position+up_direction*.75+side*across
		var ray := PhysicsRayQueryParameters3D.create(from,from+way*2.6,3);ray.exclude=[get_rid(),arena.on_foot.get_rid()]
		var hit := space.intersect_ray(ray)
		# Ground rising ahead is not a wall.
		if not hit.is_empty() and hit.normal.dot(up_direction)<.6: return false
	return true

func face(way: Vector3,weight: float) -> void:
	var flat := way.slide(up_direction)
	if flat.length_squared()<.001: return
	global_basis=global_basis.orthonormalized().slerp(Basis.looking_at(flat.normalized(),up_direction),minf(1,weight)).orthonormalized()

func eye() -> Vector3:
	if state==SEATED: return figure.global_transform*Vector3(0,1.7,-.1)
	return global_position+up_direction*1.55

func skipped() -> Array[RID]:
	var list: Array[RID]=[get_rid()]
	if state==SEATED: list.append(seat.car.get_rid())
	return list

func seated_way() -> Vector3:
	if is_instance_valid(foe):
		var way: Vector3=(figure.global_basis.orthonormalized().inverse()*(squad.chest(foe)-eye())).normalized()
		if way.z<-.25: return Vector3(way.x,clampf(way.y,-.35,.45),way.z).normalized()
	return Vector3(.45,.12,-1).normalized()

func fire(delta: float) -> void:
	shot_wait-=delta
	if shot_wait>0 or not is_instance_valid(foe): return
	var from := muzzle_point();var way: Vector3=(squad.chest(foe)-from).normalized()
	if state==SEATED and (figure.global_basis.orthonormalized().inverse()*way).z>-.25: return
	if state==FOOT and (-global_basis.z).dot(way.slide(up_direction).normalized())<.94: return
	var wobble := .022;way=(way+Vector3(randf_range(-wobble,wobble),randf_range(-wobble,wobble),randf_range(-wobble,wobble))).normalized()
	squad.rounds.launch(eye(),from,way,9.0,150.0,TRACER,skipped(),false)
	sound.pitch_scale=randf_range(1.05,1.2);sound.play();squad.noise(eye())
	if state==FOOT: figure.animation.stop(true);figure.play("fire")
	burst+=1;shot_wait=.17 if burst%4!=0 else randf_range(.8,1.5)

func step_down(delta: float) -> void:
	down_time+=delta
	if get_parent()==squad:
		velocity=up_direction*(velocity.dot(up_direction)-20*delta);move_and_slide()
		var fall := minf(1,down_time/.55);figure.rotation.x=PI*.5*fall*fall;figure.position.y=.12*fall
	if down_time>25: squad.replace(self)

func _process(delta: float) -> void:
	if state!=SEATED: return
	if climb<1:
		climb=minf(1,climb+delta*2.6);var there: Transform3D=squad.seat_pose(seat.car,seat.role);var t := smoothstep(0,1,climb)
		transform=climb_from.interpolate_with(there,t);position+=Vector3.UP*sin(PI*t)*.7
	pose()

func pose() -> void:
	if not is_visible_in_tree(): return
	squad.pose(figure,seat.car,seat.role,seated_way() if seat.role=="ride" else Vector3.FORWARD)
