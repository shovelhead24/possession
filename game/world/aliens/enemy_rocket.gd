# see .decisions/combat.md#rocket-answers-camping
extends "res://world/explosive_rocket.gd"
## A reptile rocket: slow, bright and loud enough to run from. It leaves the
## ground and other reptiles alone. Rock takes part of the blast, not all.
var manager: Node
var kind: Dictionary
var excluded: Array[RID]=[]
var landed: Callable
static var hum: AudioStreamWAV

func _ready() -> void:
	super._ready()
	# The player's own rockets are counted and limited through that group.
	remove_from_group("explosive_rockets");add_to_group("enemy_rockets")
	# Size and distance behind the nose: a bright head and a fading tail.
	for part in [[2.0,.2],[1.5,.7],[1.2,1.3],[.9,1.9],[.65,2.5],[.45,3.1]]:
		var light=glow(kind.color);light.scale=Vector3.ONE*part[0];light.position.z=part[1];add_child(light)
	var noise=AudioStreamPlayer3D.new();noise.stream=flight_sound();noise.volume_db=-4;noise.unit_size=12;noise.max_distance=120;add_child(noise);noise.play()

func _physics_process(delta: float) -> void:
	if detonated or manager.paused():return
	var travel=velocity*delta;var next=global_position+travel
	var ray=PhysicsRayQueryParameters3D.create(global_position,next,7|64);ray.exclude=excluded;ray.hit_from_inside=true
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	var built=preload("res://world/weapon_obstruction.gd").cast(manager.arena,global_position,hit.position if not hit.is_empty() else next)
	if not built.is_empty():hit=built
	if not hit.is_empty():
		global_position=hit.position;detonate(hit);return
	global_position=next;remaining-=travel.length()
	if remaining<=0:detonate({})

func detonate(hit: Dictionary) -> void:
	if detonated:return
	detonated=true
	var normal: Vector3=hit.get("normal",Vector3.ZERO)
	if normal==Vector3.ZERO:normal=Ring.up_at(global_position)
	var blast=global_position+normal*.25
	preload("res://world/prop_blast.gd").apply(self,blast,kind.radius,1800.0)
	var targets: Array=get_tree().get_nodes_in_group("tyrants")
	if manager.target():targets.append(manager.target())
	var friends=manager.arena.get("friendlies")
	if friends:
		for body in friends.bodies():
			if body not in targets:targets.append(body)
	for body in targets:
		if not is_instance_valid(body):continue
		var amount=blast_damage(kind,blast,body,hit.get("collider"),manager)
		if amount<=0:continue
		# A rocket is made for vehicles.
		if body.has_method("vehicle_hit"):body.vehicle_hit(amount,origin,blast)
		if manager.strike(body,amount,origin,blast):pass
		else:body.take_hit(amount,origin,blast)
	burst(manager.arena,blast)
	if landed.is_valid():landed.call()

static var disc: GradientTexture2D
static func soft_disc() -> GradientTexture2D:
	if disc:return disc
	var fade=Gradient.new();fade.offsets=PackedFloat32Array([0,.18,.5,1]);fade.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.75),Color(1,1,1,.2),Color(1,1,1,0)])
	disc=GradientTexture2D.new();disc.width=64;disc.height=64;disc.gradient=fade;disc.fill=GradientTexture2D.FILL_RADIAL;disc.fill_from=Vector2(.5,.5);disc.fill_to=Vector2(.5,0);return disc

## A second light over the usual flash: the flash is hollow from inside.
func burst(arena: Node3D, blast_point: Vector3) -> void:
	var light=glow(Color(kind.color,.45));arena.add_child(light);light.global_position=blast_point;light.scale=Vector3.ONE*3
	var fade=light.create_tween();fade.tween_property(light,"scale",Vector3.ONE*kind.radius*2.4,.1);fade.tween_property(light.material_override,"albedo_color:a",0.0,.45);fade.tween_callback(light.queue_free)
	super.burst(arena,blast_point)

## Soft additive light that always faces the camera, as the plasma bolts do.
static func glow_material(color: Color) -> StandardMaterial3D:
	var look=StandardMaterial3D.new();look.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;look.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;look.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;look.billboard_keep_scale=true;look.albedo_color=color;look.albedo_texture=soft_disc()
	return look

static func glow(color: Color) -> MeshInstance3D:
	var node=MeshInstance3D.new();node.mesh=QuadMesh.new();node.material_override=glow_material(color)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;return node

static func blast_damage(weapon: Dictionary,blast: Vector3,body: Node3D,struck: Variant,owner_manager: Node) -> float:
	if struck==body:return weapon.damage
	var point=body.global_position+Ring.up_at(body.global_position)*.9
	var distance=point.distance_to(blast)
	if distance>=weapon.radius:return 0.0
	var amount: float=weapon.damage*(1-distance/weapon.radius)
	var ray=PhysicsRayQueryParameters3D.create(blast,point,7)
	var wall=owner_manager.get_world_3d().direct_space_state.intersect_ray(ray)
	var sheltered: bool=not wall.is_empty() and wall.collider!=body
	return amount*weapon.cover_share if sheltered else amount

## Noise with a low growl, looped for as long as the rocket flies.
static func flight_sound() -> AudioStreamWAV:
	if hum:return hum
	hum=tone(.5,func(time,_part):return .5*sin(TAU*88*time)+.3*sin(TAU*176*time),.45)
	hum.loop_mode=AudioStreamWAV.LOOP_FORWARD;hum.loop_end=hum.data.size()/2
	return hum

static func tone(duration: float,wave: Callable,hiss: float) -> AudioStreamWAV:
	var stream=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=16000
	var count=int(duration*stream.mix_rate);var data=PackedByteArray();data.resize(count*2)
	var rng=RandomNumberGenerator.new();rng.seed=91;var smooth=0.0
	for i in count:
		smooth=lerpf(smooth,rng.randf_range(-1,1),.35)
		data.encode_s16(i*2,int(clampf(wave.call(float(i)/stream.mix_rate,float(i)/count)+smooth*hiss,-1,1)*24000))
	stream.data=data;return stream
