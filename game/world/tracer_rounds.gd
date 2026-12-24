extends Node3D
## Bullets that travel: the Warthog's gun and the friendly soldiers' rifles.
## Each is swept every tick, drawn as a glowing streak and lit by bolt_lights.gd.
const SPEED := 240.0
const LIMIT := 48
const FLASH := .05
const SPARK := .16
var arena: Node3D
var rounds: Array=[]
## Muzzle flashes and strikes: point, colour, age, life, size.
var sparks: Array=[]
var batch: MultiMeshInstance3D

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;process_priority=105
	batch=MultiMeshInstance3D.new();batch.multimesh=MultiMesh.new();batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D;batch.multimesh.use_colors=true
	batch.multimesh.mesh=QuadMesh.new();batch.multimesh.instance_count=LIMIT*2+32;batch.multimesh.visible_instance_count=0
	var look := StandardMaterial3D.new();look.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;look.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;look.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode=BaseMaterial3D.CULL_DISABLED;look.vertex_color_use_as_albedo=true;look.albedo_texture=preload("res://world/aliens/enemy_rocket.gd").soft_disc()
	batch.material_override=look;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;batch.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	batch.custom_aabb=AABB(Vector3.ONE*-4000,Vector3.ONE*8000);add_child(batch)
	set_process(false);set_physics_process(false)

## breech: where the sweep starts, so nothing between it and the muzzle is skipped.
func launch(breech: Vector3,muzzle: Vector3,direction: Vector3,damage: float,reach: float,color: Color,skip: Array[RID],from_player: bool) -> void:
	if rounds.size()>=LIMIT: rounds.pop_front()
	rounds.append({"at":muzzle,"was":muzzle,"start":muzzle,"origin":breech,"way":direction,"left":reach,"damage":damage,"color":color,"skip":skip,"mine":from_player,"new":true})
	spark(muzzle,color,FLASH,.5);set_process(true);set_physics_process(true)

func spark(point: Vector3,color: Color,life: float,size: float) -> void:
	sparks.append({"point":point,"color":color,"age":0.0,"life":life,"size":size})
	if sparks.size()>24: sparks.pop_front()

func _physics_process(delta: float) -> void:
	if arena.aliens.paused() and not arena.aliens.defeated: return
	var live := []
	for shot in rounds:
		var travel: float=minf(SPEED*delta,shot.left);var end: Vector3=shot.at+shot.way*travel
		var hit: Dictionary=arena.weapons.trace_segment(shot.origin if shot.new else shot.at,end,shot.skip)
		shot.new=false;shot.was=shot.at
		if not hit.is_empty():
			land(hit,shot);continue
		shot.at=end;shot.left-=travel
		if shot.left>0: live.append(shot)
	rounds=live
	if rounds.is_empty(): set_physics_process(false)

func land(hit: Dictionary,shot: Dictionary) -> void:
	spark(hit.position,shot.color,SPARK,.7)
	if shot.mine: arena.weapons.apply_hit(hit,shot.damage,shot.origin);return
	var target: Node=hit.collider
	while is_instance_valid(target) and target!=arena:
		if target.has_method("take_hit"): target.take_hit(shot.damage,shot.origin,hit.position);return
		if target.has_method("vehicle_hit"):
			if target.has_meta("enemy_crew"): target.vehicle_hit(shot.damage,shot.origin,hit.position)
			return
		target=target.get_parent()

func _process(delta: float) -> void:
	for flash in sparks: flash.age+=delta
	sparks=sparks.filter(func(f): return f.age<f.life)
	draw(arena.camera)

func draw(camera: Camera3D) -> void:
	var count := 0;var part := Engine.get_physics_interpolation_fraction();var eye := camera.global_position
	for shot in rounds:
		var head: Vector3=shot.was.lerp(shot.at,part)
		var length := minf(5.0,(head-shot.start).dot(shot.way))
		if length<.2: continue
		var middle: Vector3=head-shot.way*length*.5
		var across: Vector3=shot.way.cross(eye-middle)
		if across.length_squared()<.0001: continue
		across=across.normalized();var out: Vector3=across.cross(shot.way)
		# A streak must not thin out to nothing far away.
		var width := .10+middle.distance_to(eye)*.0022
		for layer in [[width*2.4,1.0,Color(shot.color,.55)],[width,.8,Color(1,.95,.8,1)]]:
			batch.multimesh.set_instance_transform(count,Transform3D(Basis(across*layer[0],shot.way*length*layer[1],out),middle));batch.multimesh.set_instance_color(count,layer[2]);count+=1
	for flash in sparks:
		if count>=batch.multimesh.instance_count: break
		var left: float=1.0-flash.age/flash.life
		batch.multimesh.set_instance_transform(count,Transform3D(camera.global_basis.orthonormalized().scaled(Vector3.ONE*flash.size*(1.4-left*.4)),flash.point));batch.multimesh.set_instance_color(count,Color(flash.color.lerp(Color.WHITE,.35),left));count+=1
	batch.multimesh.visible_instance_count=count
	if rounds.is_empty() and sparks.is_empty(): set_process(false)

## For bolt_lights.gd: point, colour, strength, whether it is a flash.
func lights() -> Array:
	var found := [];var part := Engine.get_physics_interpolation_fraction()
	for flash in sparks: found.append([flash.point,flash.color,(1.0-flash.age/flash.life)*.9,true])
	for shot in rounds: found.append([shot.was.lerp(shot.at,part),shot.color,.8,false])
	return found

func origin_shifted(delta: Vector3) -> void:
	for shot in rounds:
		for key in ["at","was","start","origin"]: shot[key]-=delta
	for flash in sparks: flash.point-=delta
	batch.global_transform=Transform3D.IDENTITY
	if is_processing(): draw(arena.camera)
