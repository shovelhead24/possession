extends Node3D
# see .decisions/combat.md#vehicles-can-be-destroyed
## Health of every vehicle. Hurt ones smoke. An enemy's blows up at once; anyone
## else's burns first, so there is time to get out.
const Ring := preload("res://world/terrain_drive_ring.gd")
const Rocket := preload("res://world/aliens/enemy_rocket.gd")
const MOST := {"":400.0,"mongoose":240.0,"ghost":220.0,"plane":420.0,"scorpion":1200.0,"tank":1000.0}
const NAMES := {"":"WARTHOG","tank":"TANK"}
const SMOKES := .4
const BURNS := 5.0
const RADIUS := 8.0
const BLAST := 110.0
const RETURNS := 20.0
var arena: Node3D
var kit: Node
## Per vehicle: health, seconds since a hit, seconds left to burn, its smoke.
var states := {}
var wrecks: Array=[]
var back_in := 0.0
var explosions := 0
var alarm: AudioStreamPlayer
static var puff: StandardMaterial3D
static var flame: StandardMaterial3D
static var char_look: StandardMaterial3D

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;kit=arena.vehicle_kit
	alarm=AudioStreamPlayer.new();alarm.stream=Rocket.tone(.16,func(time,_part): return signf(sin(TAU*880*time))*.35,0.0);alarm.volume_db=-12;add_child(alarm)
	# Something to draw while loading, so the first fire costs no stall.
	looks()
	for look in [puff,flame,char_look]:
		var sample := MeshInstance3D.new();sample.mesh=QuadMesh.new();sample.material_override=look;sample.name="Sample";add_child(sample);sample.hide()

static func looks() -> void:
	if puff: return
	puff=StandardMaterial3D.new();puff.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;puff.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;puff.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	puff.vertex_color_use_as_albedo=true;puff.albedo_texture=Rocket.soft_disc()
	flame=puff.duplicate();flame.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	char_look=StandardMaterial3D.new();char_look.albedo_color=Color(.035,.032,.03);char_look.roughness=.95

func kind(car: Node) -> String:
	var named: String=car.get_meta("vehicle_kind","")
	return named if not named.is_empty() else ("tank" if car.has_method("fire_cannon") else "")
func title(car: Node) -> String: return NAMES.get(kind(car),kind(car).to_upper())

func state(car: Node) -> Dictionary:
	var id := car.get_instance_id()
	if not states.has(id):
		states[id]={"car":car,"health":MOST[kind(car)],"quiet":99.0,"burn":0.0,"smoke":null,"out":0.0};car.guard=self
		car.tree_exiting.connect(func(): states.erase(id))
	return states[id]
func share(car: Node) -> float: return state(car).health/MOST[kind(car)]
func burning(car: Node) -> bool: return is_instance_valid(car) and states.has(car.get_instance_id()) and states[car.get_instance_id()].burn>0
static func gone(car: Node) -> bool: return car.has_meta("destroyed")

func hit(car: Node3D,damage: float,_source: Vector3,_point: Vector3) -> String:
	if gone(car): return ""
	var now := state(car);now.quiet=0.0;now.health=maxf(0,now.health-damage)
	if now.health<=0 and now.burn<=0:
		if car.has_meta("enemy_crew"): explode.call_deferred(car);return title(car)+" DESTROYED"
		now.burn=BURNS;now.out=.7
	smoke(now);return "%s %d%%" % [title(car),ceili(share(car)*100)]

## Vehicles near an explosion. `struck` has had its share already.
func blast(point: Vector3,radius: float,damage: float,source: Vector3,struck: Object=null) -> void:
	for car in kit.vehicles.duplicate():
		if not is_instance_valid(car) or car==struck or gone(car): continue
		var gap := maxf(0,car.global_position.distance_to(point)-1.6)
		if gap<radius: hit(car,damage*(1.0-gap/radius),source,point)

func smoke(now: Dictionary) -> void:
	var part: float=now.health/MOST[kind(now.car)];var fire: bool=now.burn>0
	if part>=SMOKES:
		if now.smoke: now.smoke.queue_free();now.smoke=null
		return
	if not now.smoke:
		now.smoke=plume(puff,Color(.09,.085,.08,.7),2.4,1.9);now.car.add_child(now.smoke);now.smoke.position=Vector3(0,1.0,-1.1)
	if fire and now.smoke.get_child_count()==0: now.smoke.add_child(plume(flame,Color(1,.42,.08,.9),.65,1.0))

static func plume(look: Material,color: Color,life: float,size: float) -> CPUParticles3D:
	var made := CPUParticles3D.new();var card := QuadMesh.new();card.size=Vector2.ONE*size;card.material=look;made.mesh=card
	made.amount=28;made.lifetime=life;made.local_coords=false;made.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE;made.emission_sphere_radius=.45
	made.gravity=Vector3.ZERO;made.direction=Vector3.UP;made.spread=16;made.initial_velocity_min=1.6;made.initial_velocity_max=2.8;made.scale_amount_min=.7;made.scale_amount_max=1.3
	var grow := Curve.new();grow.max_value=2;grow.add_point(Vector2(0,.4));grow.add_point(Vector2(1,1.7));made.scale_amount_curve=grow
	var fade := Gradient.new();fade.offsets=PackedFloat32Array([0,.15,1]);fade.colors=PackedColorArray([Color(color,0),color,Color(color,0)]);made.color_ramp=fade
	made.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;made.add_to_group("smoke");return made

func _physics_process(delta: float) -> void:
	if not arena.ready_to_play or (arena.aliens.paused() and not arena.aliens.defeated): return
	for car in kit.vehicles:
		if is_instance_valid(car) and not car.guard: state(car)
	for id in states.keys():
		if not states.has(id): continue
		var now: Dictionary=states[id];var car: Node3D=now.car
		if not is_instance_valid(car) or gone(car): continue
		now.quiet+=delta
		if now.burn>0: burn(now,car,delta)
		elif now.quiet>10 and now.health<MOST[kind(car)]:
			now.health=minf(MOST[kind(car)],now.health+MOST[kind(car)]*.05*delta);smoke(now)
	for wreck in wrecks.duplicate():
		if not is_instance_valid(wreck): wrecks.erase(wreck)
	# A menu trip that puts the player at the wheel brings it back at once.
	if kit.driving and gone(kit.car): restore(kit.car)
	if gone(kit.original_car):
		back_in-=delta
		if back_in<=0: bring_back()

func burn(now: Dictionary,car: Node3D,delta: float) -> void:
	var before: float=now.burn;now.burn-=delta;now.out-=delta
	if kit.driving and kit.car==car and int(before*3)!=int(now.burn*3): alarm.play()
	# Soldiers do not wait to be told.
	if now.out<=0 and arena.friendlies:
		for man in arena.friendlies.crew(car): arena.friendlies.unseat(man)
	if now.burn<=0: explode(car)

func explode(car: Node3D) -> void:
	if not is_instance_valid(car) or gone(car): return
	# At once, so a volley cannot blow it up twice.
	car.set_meta("destroyed",true);explosions+=1
	var up := Ring.up_at(car.global_position);var point := car.global_position+up*.8;var manager: Node=arena.aliens
	var inside: bool=kit.driving and kit.car==car
	if arena.friendlies:
		for man in arena.friendlies.crew(car): man.struck(1000)
	if inside and not arena.on_foot.exit_vehicle():
		var ground: Dictionary=manager.ground(point);arena.on_foot.activate_at(ground.position if not ground.is_empty() else point)
	for rider in manager.raiders.duplicate():
		if is_instance_valid(rider) and rider.ghost==car: rider.take_hit(1000,point,rider.global_position)
	wreck_of(car);remove(car)
	var boom := Rocket.new();boom.kind={"color":Color(1,.42,.06),"radius":RADIUS};boom.burst(arena,point)
	if inside: manager.hurt(1000)
	for unit in manager.enemies:
		if is_instance_valid(unit) and not unit.dead: hurt_near(unit,point,func(amount): unit.take_hit(amount,point,unit.global_position))
	if arena.friendlies:
		for man in arena.friendlies.members:
			if man.visible and man.state<2: hurt_near(man,point,func(amount): man.struck(amount))
	if arena.on_foot.active and not inside: hurt_near(arena.on_foot,point,func(amount): manager.hurt(amount))
	blast(point,RADIUS,BLAST,point,car)
	preload("res://world/prop_blast.gd").apply(self,point,RADIUS,2400.0);manager.alert_shot(point)

func hurt_near(body: Node3D,point: Vector3,apply: Callable) -> void:
	var gap := body.global_position.distance_to(point)
	if gap<RADIUS: apply.call(BLAST*(1.0-gap/RADIUS))

## What is left: the same shapes, burnt, thrown up and left to lie.
func wreck_of(car: RigidBody3D) -> void:
	var wreck := preload("res://world/vehicle_wreck.gd").new();var into := car.global_transform.affine_inverse()
	for mesh: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or not mesh.is_visible_in_tree() or mesh.skeleton!=NodePath() and mesh.skin: continue
		var part := MeshInstance3D.new();part.mesh=mesh.mesh;part.transform=into*mesh.global_transform;part.material_override=char_look;wreck.add_child(part)
	for shape in car.get_children():
		if shape is CollisionShape3D: var copy := CollisionShape3D.new();copy.shape=shape.shape;copy.transform=shape.transform;wreck.add_child(copy)
	wreck.mass=maxf(500,car.mass);wreck.transform=car.global_transform;arena.add_child(wreck)
	var up := Ring.up_at(car.global_position)
	wreck.linear_velocity=car.linear_velocity*.6+up*5.0;wreck.angular_velocity=car.global_basis.z*1.6+car.global_basis.x*.8
	var fumes := plume(puff,Color(.07,.065,.06,.7),2.6,2.0);wreck.add_child(fumes);fumes.position.y=.6;fumes.add_child(plume(flame,Color(1,.42,.08,.9),.7,1.3))
	wrecks.append(wreck)
	while wrecks.size()>4:
		var oldest=wrecks.pop_front()
		if is_instance_valid(oldest): oldest.queue_free()

func remove(car: Node3D) -> void:
	var now := state(car)
	if now.smoke: now.smoke.queue_free();now.smoke=null
	now.burn=0.0
	if car==kit.original_car:
		# Much of the game keeps hold of this one, so it is put away, not deleted.
		car.hide();car.collision_layer=0;car.collision_mask=0;car.set_stream_ready(false);back_in=RETURNS
		return
	if kit.car==car: kit.select_vehicle(kit.original_car)
	var id: Variant=car.get_meta("actor_id") if car.has_meta("actor_id") else null
	if id!=null and arena.actors and arena.actors.live.get(id)==car: arena.actors.retire(id,false);arena.actors.snapshots[id]={"dead":true}
	else:
		if arena.friendlies: arena.friendlies.leave(car)
		kit.vehicles.erase(car);car.queue_free()

## Whole again, where it stands. Used by the gully fights and the replacement.
func restore(car: Node3D) -> void:
	var now := state(car);now.health=MOST[kind(car)];now.burn=0.0;now.quiet=99.0;smoke(now)
	if not gone(car): return
	car.remove_meta("destroyed");car.collision_layer=2;car.collision_mask=3;car.show()

## A new Warthog turns up out of sight behind a player on foot.
func bring_back() -> void:
	back_in=2.0
	if not arena.on_foot.active or arena.aliens.defeated or not arena.friendlies: return
	var way: Vector3=arena.friendlies.behind_view();var at: Vector3=arena.friendlies.spot_near(arena.on_foot.global_position,way,14.0,0.0)
	if at==Vector3.INF: return
	var car: RigidBody3D=kit.original_car;var up := Ring.up_at(at)
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO;car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO
	car.global_transform=Transform3D(Ring.tangent_basis(at,Ring.tangent_yaw(at,-way)),at+up*.7);car.force_update_transform();car.reset_physics_interpolation();restore(car)

func readout() -> String:
	if not kit.driving or not is_instance_valid(kit.car): return ""
	return "%s %d%%" % [title(kit.car).capitalize(),ceili(share(kit.car)*100)]
func warning() -> String:
	return "ON FIRE: get out!  E  (%d)" % ceili(state(kit.car).burn) if kit.driving and burning(kit.car) else ""

func origin_shifted(_delta: Vector3) -> void:
	# Smoke hangs in the world, which has just moved.
	for item in get_tree().get_nodes_in_group("smoke"): item.restart()
