extends Area3D
# see .decisions/combat.md#enemy-ghosts
## A reptile on a Ghost, and the target you hit to knock it off. It circles
## while firing in bursts, then charges past and comes round again. Shot off, it
## leaves the Ghost for whoever wants it.
const Ring := preload("res://world/terrain_drive_ring.gd")
const Weapons := preload("res://world/aliens/enemy_weapons.gd")
const SEES := 170.0
const HOLD := 25.0
const SEAT := Vector3(0,0,.62)
## The handlebars, from the Ghost's middle.
const GRIP := Vector3(.36,.82,.17)
var manager: Node
var arena: Node3D
var ghost: RigidBody3D
var lizard: Node3D
var elite := false
var dead := false
var health := 90.0
var foe: Node3D
var side := 1.0
var phase := "circle"
var clock := 4.0
var think := 0.0
var goal := Vector3.ZERO
var facing := Vector3.FORWARD
var wanted := Vector3.ZERO
var pace := 0.0
var slide := 0.0
var stuck := 0.0
var charge := 0.0
var volley := 0
var wait := 1.5
var shots := 0
var pilot := preload("res://world/warthog_driver.gd").new()
var glows: Array[MeshInstance3D]=[]
var gun: AudioStreamPlayer3D
var label: Label3D

static func spawn(owner_manager: Node,point: Vector3,yaw: float) -> Area3D:
	var kit: Node=owner_manager.arena.vehicle_kit;var up := Ring.up_at(point)
	var body: RigidBody3D=preload("res://world/wilderness_vehicle_factory.gd").create("ghost",kit,Transform3D(Ring.tangent_basis(point,yaw),point+up*.9))
	body.force_update_transform();body.set_meta("enemy_crew",true);body.set_meta("raider",true)
	var rider := new();rider.manager=owner_manager;rider.arena=owner_manager.arena;rider.ghost=body;body.add_child(rider);owner_manager.raiders.append(rider);return rider

func _ready() -> void:
	collision_layer=16;collision_mask=0;monitoring=false;position=SEAT
	var shape := CollisionShape3D.new();var capsule := CapsuleShape3D.new();capsule.radius=.38;capsule.height=1.3;shape.shape=capsule;shape.position=Vector3(0,1.05,-.1);add_child(shape)
	lizard=preload("res://world/aliens/lizard_actor.gd").new();lizard.elite=true;lizard.scale=Vector3.ONE*1.5;lizard.position.y=-.2;add_child(lizard);ride()
	gun=AudioStreamPlayer3D.new();gun.stream=manager.gun_sound;gun.volume_db=-13;gun.unit_size=10;gun.max_distance=150;gun.max_polyphony=3;add_child(gun)
	var hum := AudioStreamPlayer3D.new();hum.name="Hum";hum.stream=preload("res://world/aliens/enemy_rocket.gd").flight_sound();hum.pitch_scale=.55;hum.volume_db=-13;hum.unit_size=9;hum.max_distance=90;add_child(hum);hum.play()
	for muzzle in ghost.primary_muzzles:
		var light := preload("res://world/aliens/enemy_rocket.gd").glow(Weapons.GHOST_GUNS.color);muzzle.add_child(light);light.hide();glows.append(light)
	label=Label3D.new();label.text="GHOST";label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.font_size=22;label.pixel_size=.003;label.position.y=2.0;label.visibility_range_end=60;add_child(label)
	side=1.0 if randf()<.5 else -1.0;clock=randf_range(3.0,5.0)

## Astride, leaning forward, a hand on each grip.
func ride() -> void:
	if not lizard.skeleton: return
	lizard.player.stop();lizard.skeleton.reset_bone_poses()
	for part in lizard.weapons: part.hide()
	point_bone("Pelvis","Spine",Vector3(0,1,-.12));point_bone("Spine","Neck",Vector3(0,1,-.42));point_bone("Neck","Head",Vector3(0,1,-.25))
	point_bone("Tail1","Tail2",Vector3(0,.5,1));point_bone("Tail2","Tail3",Vector3(0,-.25,1))
	for way in ["R","L"]:
		var out := signf(joint("UpperArm."+way).x)
		point_bone("Thigh."+way,"Shin."+way,Vector3(out*.55,-.25,-1));point_bone("Shin."+way,"Foot."+way,Vector3(out*.1,-1,.45))
		# Two joints: the elbow goes out and down, the hand lands on the grip.
		var shoulder := joint("UpperArm."+way);var upper := shoulder.distance_to(joint("Forearm."+way));var lower := joint("Forearm."+way).distance_to(joint("Hand."+way))
		var hand := GRIP*Vector3(out,1,1)-SEAT;var line := hand-shoulder;var gap := minf(line.length(),(upper+lower)*.99);line=line.normalized()
		var along := (upper*upper-lower*lower+gap*gap)/(2*gap);var bend := Vector3(out,-.6,0).slide(line).normalized()
		var elbow := shoulder+line*along+bend*sqrt(maxf(0,upper*upper-along*along))
		point_bone("UpperArm."+way,"Forearm."+way,elbow-shoulder);point_bone("Forearm."+way,"Hand."+way,hand-joint("Forearm."+way))

func joint(title: String) -> Vector3:
	var bones: Skeleton3D=lizard.skeleton;return to_local(bones.global_transform*bones.get_bone_global_pose(bones.find_bone(title)).origin)
func point_bone(title: String,next: String,way: Vector3) -> void:
	var bones: Skeleton3D=lizard.skeleton;var bone := bones.find_bone(title);var pose := bones.get_bone_global_pose(bone)
	var now := (bones.get_bone_global_pose(bones.find_bone(next)).origin-pose.origin).normalized()
	var wish := ((bones.global_basis.inverse()*(global_basis*way))).normalized()
	bones.set_bone_global_pose(bone,Transform3D(Basis(Quaternion(now,wish))*pose.basis,pose.origin))

func friendly_rids() -> Array[RID]:
	var ids: Array[RID]=[]
	for unit in manager.enemies: if is_instance_valid(unit): ids.append(unit.get_rid())
	for other in manager.raiders: if is_instance_valid(other) and is_instance_valid(other.ghost): ids.append(other.ghost.get_rid())
	return ids

func take_hit(damage: float,source: Vector3,_point: Vector3) -> String:
	if dead: return "DOWN"
	manager.active=true;health-=damage
	if health>0: return "GHOST RIDER / %d HP" % int(health)
	dead=true;var away := (global_position-source).normalized()*3;var speed := Vector3.ZERO
	set_deferred("collision_layer",0);label.hide();gun.stop();get_node("Hum").stop()
	for light in glows: light.queue_free()
	glows.clear()
	if is_instance_valid(ghost):
		speed=ghost.linear_velocity;ghost.remove_meta("enemy_crew");ghost.set_strafe(0);ghost.controlled=false;ghost.set_controls(0,0,true)
	manager.raiders.erase(self)
	# Off the Ghost, which may be driven away or blown up.
	reparent(manager);lizard.die(speed*.7,away);manager.register_corpse(self)
	return "GHOST RIDER DOWN"

func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(ghost): return
	var ready: bool=not manager.paused() and manager.resident(ghost.global_position)
	ghost.gravity_up=Ring.up_at(ghost.global_position);ghost.set_stream_ready(ready)
	if not ready: return
	var up: Vector3=ghost.gravity_up
	think-=delta;clock-=delta
	if think<=0: think=.2;decide(up)
	steer(up,delta);shoot(up,delta)

func decide(up: Vector3) -> void:
	foe=manager.enemy_target(self)
	if not is_instance_valid(foe) or foe.global_position.distance_to(global_position)>SEES: foe=null;pace=0;slide=0;return
	var to := (foe.global_position-ghost.global_position).slide(up);var gap := to.length();to=to.normalized()
	if phase=="circle" and clock<=0 and gap<60:
		# A pass: past one side of the target and well beyond it.
		phase="pass";clock=6.0;goal=foe.global_position+to*34.0+to.cross(up)*side*8.0
	elif phase=="pass" and (clock<=0 or (goal-ghost.global_position).slide(up).length()<9): phase="circle";clock=randf_range(6.0,9.0);side=-side
	if phase=="pass": facing=open_way((goal-ghost.global_position).slide(up).normalized(),up);pace=24.0;slide=0;return
	if gap>45:
		facing=open_way(to,up);pace=22.0;slide=0;return
	facing=to;wanted=to;pace=clampf((gap-HOLD)*.9,-7.0,12.0);slide=side
	if pilot.reach(arena,ghost,to.cross(up)*side,up)<9: side=-side

## The clearest heading near the one wanted.
func open_way(wish: Vector3,up: Vector3) -> Vector3:
	var best := -INF;var chosen := wish
	for turn in [0.0,.3,-.3,.6,-.6,1.0,-1.0,1.6,-1.6]:
		var path := wish.rotated(up,turn);var score: float=pilot.reach(arena,ghost,path,up)-absf(turn)*8.0
		if score>best: best=score;chosen=path
		if turn==0.0 and score>=25: break
	return chosen

func steer(up: Vector3,delta: float) -> void:
	var ahead := (-ghost.global_basis.z).slide(up).normalized();var angle := ahead.signed_angle_to(facing,up) if foe else 0.0
	var speed := ghost.linear_velocity.dot(ahead);
	# Between decisions the target keeps moving: hold the nose on it, not on where it was.
	if foe and phase=="circle" and facing==wanted:
		var line := (aim_point(ghost.global_position)-ghost.global_position).slide(up);angle=ahead.signed_angle_to(line,up)
	var turn := clampf(angle*4.5-ghost.angular_velocity.dot(up)*.35,-1,1)
	ghost.controlled=true;ghost.set_strafe(slide if foe else 0.0)
	var push := clampf((pace-speed)*.4,-1,1)*clampf(1.4-absf(angle),.15,1.0)
	stuck=stuck+delta if pace>8 and absf(speed)<1.5 else 0.0
	if stuck>1.4: stuck=-1.2;side=-side;phase="circle";clock=3.0
	if stuck<0: stuck=minf(0,stuck+delta*2);push=-1.0
	ghost.set_controls(push,turn,not foe)

func aim_point(from: Vector3) -> Vector3:
	var up := Ring.up_at(foe.global_position);var speed: Vector3=foe.get("linear_velocity") if foe is RigidBody3D else foe.get("velocity")
	var at := foe.global_position+up*(1.0 if foe is RigidBody3D else 1.1)
	return at+speed*minf(.9,from.distance_to(at)/Weapons.GHOST_GUNS.speed)*.75

func shoot(_up: Vector3,delta: float) -> void:
	wait-=delta
	for light in glows: light.visible=charge>0;light.scale=Vector3.ONE*(.25+charge*1.1)
	if not foe: charge=0;volley=0;return
	var from: Vector3=ghost.primary_muzzles[shots%2].global_position;var way := (aim_point(from)-from).normalized()
	var sighted := (-ghost.global_basis.z).dot(way)>.92 and from.distance_to(foe.global_position)<80
	if volley>0:
		if wait>0: return
		volley-=1;wait=.13 if volley>0 else randf_range(1.5,2.2)
		if not sighted: return
		way=way.rotated(ghost.global_basis.y.normalized(),randfn(0,.022)).rotated(ghost.global_basis.x.normalized(),randfn(0,.014))
		if manager.fire(self,from,way,Weapons.GHOST_GUNS): shots+=1;gun.pitch_scale=randf_range(.72,.8);gun.play()
		return
	if wait>0 or not sighted: charge=maxf(0,charge-delta*2);return
	if charge<=0 and not clear_shot(from): wait=.4;return
	# The guns light up before they fire.
	charge+=delta
	if charge>=Weapons.GHOST_GUNS.windup: charge=0;volley=7

func clear_shot(from: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from,aim_point(from),7|64);ray.exclude=friendly_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider==foe or hit.collider.has_method("struck")

func origin_shifted(delta: Vector3) -> void: goal-=delta
