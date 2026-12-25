extends Node3D
# see .decisions/combat.md#friendly-soldiers
## The player's soldiers and the seats they use. Seats belong to vehicles; this
## keeps who sits where, answers the horn, and makes room for the player.
const Ring := preload("res://world/terrain_drive_ring.gd")
const Soldier := preload("res://world/friendly_soldier.gd")
const Figure := preload("res://world/soldier_figure.gd")
const MOST := 3
var arena: Node3D
var kit: Node
var rounds: Node3D
var driver := preload("res://world/warthog_driver.gd").new()
var members: Array=[]
var wanted := MOST
var rifle: Node3D
var beep: AudioStreamPlayer3D
var noise_wait := 0.0
var tidy := 0.0
var arrived := false
var beeps := 0

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;kit=arena.vehicle_kit;driver.squad=self
	rounds=preload("res://world/tracer_rounds.gd").new();rounds.name="TracerRounds";arena.add_child(rounds);rounds.setup(arena)
	arena.loading.log_event("Preparing friendly soldiers")
	rifle=make_rifle()
	beep=AudioStreamPlayer3D.new();beep.stream=horn_sound();beep.unit_size=18;beep.max_distance=160;beep.volume_db=-4;add_child(beep)
	for i in MOST:
		var man := Soldier.new();man.process_physics_priority=5;add_child(man);man.setup(self,i,kit.gunner_model.duplicate(),rifle.duplicate())
		members.append(man);away(man)
		await get_tree().process_frame

func make_rifle() -> Node3D:
	var importer := preload("res://world/content_gallery.gd").new()
	var model: Node3D=importer.import_source(ProjectSettings.globalize_path("res://../assets/halo_-_carbine.zip").simplify_path())
	importer.contact_debug.free();importer.free()
	var holder := Node3D.new()
	if model:
		for player in model.find_children("*","AnimationPlayer",true,false): player.free()
		holder.add_child(model);model.rotation.y=PI;model.scale=Vector3.ONE*.095;model.position=Vector3(0,-.01,-.2)
	return holder

static func horn_sound() -> AudioStreamWAV:
	var rate := 22050;var count := int(rate*.52);var data := PackedByteArray();data.resize(count*2)
	for i in count:
		var t := float(i)/rate;var on := (smoothstep(0,.012,t)*(1.0-smoothstep(.17,.2,t))) if t<.25 else (smoothstep(.27,.282,t)*(1.0-smoothstep(.48,.51,t)))
		var value := 0.0
		for tone in [[392.0,.3],[494.0,.3],[784.0,.12],[988.0,.1]]: value+=signf(sin(TAU*tone[0]*t))*tone[1]*.55+sin(TAU*tone[0]*t)*tone[1]*.45
		data.encode_s16(i*2,int(clampf(value*on,-1,1)*21000))
	var stream := AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=rate;stream.data=data;return stream

# Seats -----------------------------------------------------------------------

func roles(car: Node) -> Array:
	if not is_instance_valid(car) or car.has_meta("trex_held") or car.has_meta("destroyed") or arena.vehicle_damage.burning(car): return []
	if kit.has_gun(car): return ["drive","gun","ride"]
	return ["ride"] if car.get_meta("vehicle_kind","")=="mongoose" else []

func door(car: Node3D,role: String) -> Vector3:
	return car.to_global({"drive":Vector3(-1.95,0,-.1),"gun":Vector3(0,0,3.1),"ride":Vector3(1.95,0,-.1)}[role]*kit.SIZE if kit.has_gun(car) else Vector3(1.3,0,.5))

func mount_of(car: Node3D,role: String) -> Node3D:
	if role!="gun": return car
	kit.fit_gun(car);return kit.turrets[car.get_instance_id()].yaw

func seat_pose(car: Node3D,role: String) -> Transform3D:
	if role=="gun": return Transform3D(Basis.IDENTITY,kit.turrets[car.get_instance_id()].stand())
	var hips: Vector3=kit.SEAT*Vector3(1 if role=="drive" else -1,1,1) if kit.has_gun(car) else Vector3(0,1.18,.78)
	return Transform3D(Basis.IDENTITY,hips-Vector3(0,.98*Figure.SIZE,0))

func pose(figure: Node3D,car: Node3D,role: String,way: Vector3) -> void:
	if role=="gun": kit.turrets[car.get_instance_id()].hold(figure)
	elif role=="drive": figure.drive(car.to_global(kit.WHEEL),car.global_basis.x)
	else: figure.ride(way)

func occupant(car: Node,role: String,also_coming := false) -> Node3D:
	for man in members:
		if man.seat.get("car")==car and man.seat.get("role")==role and (man.state==Soldier.SEATED or (also_coming and man.state==Soldier.BOARDING)): return man
	return null

func crew(car: Node) -> Array: return members.filter(func(man): return man.state==Soldier.SEATED and man.seat.car==car)

func player_role(car: Node) -> String:
	if not kit.driving or kit.car!=car: return ""
	return "gun" if kit.gunning else "drive"

func free_roles(car: Node) -> Array:
	return roles(car).filter(func(role): return role!=player_role(car) and occupant(car,role,true)==null)

## The horn: whoever is on foot runs for the free seats, nearest first.
func horn(car: Node3D) -> void:
	beep.reparent(car,false);beep.position=Vector3(0,1,-1.5);beep.play();beeps+=1
	if not arrived: gather()
	var free := free_roles(car);var men := members.filter(func(man): return man.state==Soldier.FOOT and man.visible)
	men.sort_custom(func(a,b): return a.global_position.distance_squared_to(car.global_position)<b.global_position.distance_squared_to(car.global_position))
	for role in free:
		if men.is_empty(): break
		var man: Node3D=men.pop_front()
		if man.global_position.distance_to(car.global_position)>60 and not bring(man): continue
		man.board(car,role)

## Seat everyone at once, for a fight that starts in the vehicle.
func fill(car: Node3D) -> void:
	for role in free_roles(car):
		var man=members.filter(func(m): return m.visible and m.state in [Soldier.FOOT,Soldier.BOARDING] and m.seat.get("car")!=car).pop_front()
		if man: man.state=Soldier.FOOT;man.sit(car,role)

func unseat(man: Node3D) -> void:
	if man.state!=Soldier.SEATED: return
	var car: Node3D=man.seat.car;var way: Vector3=-car.global_basis.z
	man.stand_at(landing(car,man.seat.role),way)

## A vehicle is about to be deleted. Whoever is aboard must not go with it.
func leave(car: Node3D) -> void:
	for man in crew(car): away(man);arrived=false
	if beep.get_parent()==car: beep.stop();beep.reparent(self,false)

func landing(car: Node3D,role: String) -> Vector3:
	var out := door(car,role);var up := Ring.up_at(car.global_position)
	var probe := PhysicsShapeQueryParameters3D.new();var capsule := CapsuleShape3D.new();capsule.radius=.32;capsule.height=1.7;probe.shape=capsule;probe.collision_mask=3
	for i in 17:
		var spot := out if i==0 else car.global_position+(out-car.global_position).slide(up).normalized().rotated(up,i*2.4)*(2.6+i*.18)
		var ground: Dictionary=arena.aliens.ground(spot)
		if ground.is_empty() or absf((ground.position-car.global_position).dot(up))>5: continue
		probe.transform=Transform3D(Ring.tangent_basis(ground.position,0),ground.position+up*1.0)
		if get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(): return ground.position
	return car.global_position+up*2.5

## The player wants this seat. Its soldier takes the one given up, or another, or gets out.
func make_room(car: Node3D,role: String,given := "") -> void:
	var man := occupant(car,role,true)
	if not man: return
	if man.state==Soldier.BOARDING: man.state=Soldier.FOOT;man.seat={};return
	var free := free_roles(car).filter(func(r): return r!=role)
	if given!="": free.push_front(given)
	if free.is_empty(): unseat(man)
	else: man.state=Soldier.FOOT;man.sit(car,free[0])

## The seat the player on foot is standing beside: {car,role,man}, or empty.
func beside() -> Dictionary:
	var foot: Node3D=arena.on_foot
	if not foot.active: return {}
	var best := {};var near := 3.2
	for car in kit.vehicles:
		if not is_instance_valid(car) or car.global_position.distance_to(foot.global_position)>7: continue
		for role in roles(car):
			var gap: float=(door(car,role)-foot.global_position).slide(foot.up_direction).length()
			if gap<near: near=gap;best={"car":car,"role":role,"man":occupant(car,role)}
	return best

## E beside an occupied seat: that soldier gets out. True when somebody did.
func eject() -> bool:
	var spot := beside()
	if spot.is_empty() or not spot.man: return false
	unseat(spot.man);arena.on_foot.notice="";return true

func prompt() -> String:
	var spot := beside()
	if spot.is_empty(): return ""
	if spot.man: return "E: tell the %s to get out" % {"drive":"driver","gun":"gunner","ride":"passenger"}[spot.role]
	return "E: take the gun" if spot.role=="gun" else "E: drive"

# Where they are ----------------------------------------------------------------

func focus() -> Node3D: return kit.car if kit.driving else (arena.on_foot if arena.on_foot.active else null)

## Where a soldier on foot should be: near the player, or where he is while the player drives.
func post(man: Node3D) -> Vector3:
	if not arena.on_foot.active: return man.global_position
	var foot: Node3D=arena.on_foot
	var angle: float=foot.yaw+[1.0,-1.0,PI][man.number]
	return foot.global_position+Ring.tangent_basis(foot.global_position,angle)*Vector3(0,0,-1)*(4.5+man.number*.8)

func spot_near(centre: Vector3,way: Vector3,distance: float,turn: float) -> Vector3:
	var up := Ring.up_at(centre)
	for i in 14:
		var at := centre+way.rotated(up,turn+i*.45)*(distance+i*.4);var ground: Dictionary=arena.aliens.ground(at)
		if not ground.is_empty() and arena.aliens.clear_body(ground.position,1.7) and not members.any(func(m): return m.visible and m.global_position.distance_to(ground.position)<1.2): return ground.position
	return Vector3.INF

func behind_view() -> Vector3:
	var at: Vector3=focus().global_position;return arena.camera.global_basis.z.slide(Ring.up_at(at)).normalized()

## Put a soldier who is far away back within reach, out of the player's view.
func bring(man: Node3D,distance := 22.0) -> bool:
	if not focus(): return false
	var at := spot_near(focus().global_position,behind_view(),distance,(man.number-1)*.5)
	if at==Vector3.INF: return false
	man.stand_at(at,-behind_view());man.show();return true

## Everyone who is not in a vehicle comes to the player.
func gather(distance := 6.0) -> void:
	if not focus(): return
	arrived=true
	for man in members:
		if man.number>=wanted: continue
		if not man.visible or man.state==Soldier.FOOT or man.state==Soldier.BOARDING:
			if not bring(man,distance): arrived=false

func away(man: Node3D) -> void:
	if man.state==Soldier.SEATED: man.reparent(self,false)
	man.state=Soldier.FOOT;man.seat={};man.foe=null;man.health=100;man.hide();man.process_mode=Node.PROCESS_MODE_DISABLED;man.collision_layer=0
	man.visibility_changed.connect(func(): man.process_mode=Node.PROCESS_MODE_INHERIT if man.visible else Node.PROCESS_MODE_DISABLED,CONNECT_ONE_SHOT)

func set_wanted(count: int) -> void:
	wanted=clampi(count,0,MOST)
	for man in members:
		if man.number>=wanted and man.visible: unseat(man);away(man)
	arrived=false

## A soldier who went down: another one arrives, out of sight, when he is far or the fight has moved on.
func replace(man: Node3D) -> void:
	away(man);man.figure.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*Figure.SIZE),Vector3.ZERO);man.label.show()
	arrived=false

func _physics_process(delta: float) -> void:
	noise_wait=maxf(0,noise_wait-delta)
	if arena.aliens.paused() or not focus(): return
	tidy-=delta
	if tidy>0: return
	tidy=.5
	var here: Vector3=focus().global_position
	if not arena.streamer.ready_at(here): return
	if not arrived:
		arrived=true
		for man in members:
			if man.number<wanted and not man.visible and not bring(man,7.0): arrived=false
	for man in members:
		if not man.visible: continue
		var gap: float=man.global_position.distance_to(here)
		if man.state==Soldier.SEATED:
			if not is_instance_valid(man.seat.car) or man.seat.car.has_meta("trex_held"): unseat(man) if is_instance_valid(man.seat.car) else away(man)
			# Left behind by a player who has moved on.
			elif man.seat.car!=kit.car and gap>120 or (not kit.driving and gap>60): unseat(man)
		elif man.state==Soldier.FOOT and arena.on_foot.active and gap>70: bring(man,16.0)
	# Nobody at the wheel while the player is on the gun: the passenger slides over.
	if kit.gunning and not occupant(kit.car,"drive",true):
		var man := occupant(kit.car,"ride")
		if man: man.state=Soldier.FOOT;man.sit(kit.car,"drive")

# Fighting ------------------------------------------------------------------------

func chest(target: Node3D) -> Vector3:
	return target.global_position+Ring.up_at(target.global_position)*(1.3 if target.get("elite") else .85)

func pick_foe(from: Vector3,reach: float,skip: Array[RID]) -> Node3D:
	var found := []
	for unit in arena.aliens.foes():
		if not is_instance_valid(unit) or unit.dead or not unit.is_visible_in_tree(): continue
		var gap: float=unit.global_position.distance_to(from)
		if gap<reach: found.append([gap,unit])
	found.sort_custom(func(a,b): return a[0]<b[0])
	for item in found.slice(0,4):
		var seen: Dictionary=arena.weapons.trace_segment(from,chest(item[1]),skip)
		if not seen.is_empty() and (seen.collider==item[1] or seen.collider==item[1].get("ghost")): return item[1]
	return null

func noise(point: Vector3) -> void:
	if noise_wait<=0: noise_wait=.5;arena.aliens.alert_shot(point)

## What an enemy may attack besides the player: soldiers on foot, and vehicles they hold.
func nearest_target(unit: Node3D,best: Node3D) -> Node3D:
	var gap := unit.global_position.distance_squared_to(best.global_position) if is_instance_valid(best) else INF
	for man in members:
		if not man.visible or man.state==Soldier.DOWN: continue
		var body: Node3D=man.seat.car if man.state==Soldier.SEATED else man
		if not is_instance_valid(body): continue
		var away_from := unit.global_position.distance_squared_to(body.global_position)
		if away_from<gap: gap=away_from;best=body
	return best

## An enemy shot landed on something of ours. True when it did.
func struck(body: Object,damage: float) -> bool:
	if body in members: body.struck(damage);return true
	if body is RigidBody3D:
		var aboard := crew(body)
		if not aboard.is_empty(): aboard[randi()%aboard.size()].struck(damage*.6);return true
	return false

func bodies() -> Array:
	var list := []
	for man in members:
		if man.visible and man.state in [Soldier.FOOT,Soldier.BOARDING]: list.append(man)
		elif man.state==Soldier.SEATED and man.seat.car not in list: list.append(man.seat.car)
	return list

func _exit_tree() -> void:
	if is_instance_valid(rifle): rifle.free()
