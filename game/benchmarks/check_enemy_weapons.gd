extends SceneTree
## Enemy weapons and the rocket tactic without the world. Headless, seconds,
## writes nothing. The full scene fight is fight_corridor.gd --rocket.
const Weapons=preload("res://world/aliens/enemy_weapons.gd")
const Bolts=preload("res://world/aliens/bolts.gd")
const Rocket=preload("res://world/aliens/enemy_rocket.gd")
const Squad=preload("res://world/aliens/reptile_squad.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
class Rex extends StaticBody3D:
	var health=100.0
	func _init():
		collision_layer=2;add_to_group("tyrants")
		var shape=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3.ONE*2;shape.shape=box;add_child(shape)
	func take_hit(amount,_source,_point):health-=amount
class Arena extends Node3D:
	var forge=null
	var painted_trees=null
class Manager extends Node3D:
	var arena
	var trex
	var player: Node3D
	var hurts=0.0
	var stopped=false
	var squads=[]
	class Cover extends RefCounted:
		var slots=[]
		func hiding_from(_threat,_reach):return []
		func obscures(_p,_t,_i):return false
	var cover=Cover.new()
	func paused():return stopped
	func target():return player
	func is_target(body):return is_instance_valid(body) and body==player
	func hurt(amount):hurts+=amount
	func ground(p):return {"position":p}
class Unit extends CharacterBody3D:
	var dead=false
	var elite=false
	var rocketeer=false
	var routed=false
	var charge=0.0
	var clear=true
	var tactical_role=""
	var tactical_partner: Node
	var crouch_order=false
	var arrive=1.4
	var destination=Vector3.ZERO
	var pace=0.0
	func order(point,speed,_gait):destination=point;pace=speed
	func clear_shot():return clear
	func friendly_rids():return []
var failures=0
func _initialize():
	create_timer(60).timeout.connect(func():push_error("timeout");quit(1))
	run.call_deferred()
func expect(ok: bool,label: String):
	print("ENEMY_WEAPONS ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func run():
	var arena=Arena.new();root.add_child(arena)
	var manager=Manager.new();manager.arena=arena;arena.add_child(manager)
	await rifles(manager);await predators(manager);await blast(manager);tactic(manager);chosen()
	print("ENEMY_WEAPONS failures ",failures);quit(0 if failures==0 else 1)

func rifles(manager):
	var grunt=Weapons.issue(false,false);var captain=Weapons.issue(true,true)
	expect([grunt.damage,grunt.speed,grunt.windup,grunt.interval,grunt.range]==[8,28,.65,1.9,110.0] and grunt.color==Color(.12,1,.65),"grunt rifle keeps its old values")
	expect([captain.damage,captain.speed,captain.windup,captain.interval,captain.range]==[12,40,.2,.4,110.0] and captain.color==Color(1,.07,.035),"captain keeps the old rifle")
	manager.player=null

func predators(manager):
	var unit=Unit.new();root.add_child(unit)
	var bolts=Bolts.new();bolts.manager=manager;manager.add_child(bolts);bolts.set_physics_process(false)
	for order in [[-10,10],[10,-10]]:
		var made=[]
		for x in order:
			var rex=Rex.new();rex.position=Vector3(x,0,-20);manager.add_child(rex);made.append(rex);manager.trex=rex
		await physics_frame;await physics_frame
		for x in [-10,10]:bolts.launch(unit,Vector3(x,0,0),Vector3.FORWARD,Weapons.RIFLE)
		for i in 60:bolts._physics_process(1.0/60)
		expect(made[0].health==92 and made[1].health==92,"each predator takes its own bolt, spawned %s"%[order])
		for rex in made:rex.free()
	bolts.free();unit.free()

func blast(manager):
	var player=StaticBody3D.new();player.collision_layer=2;var shape=CollisionShape3D.new();shape.shape=CapsuleShape3D.new();shape.position.y=1;player.add_child(shape);manager.add_child(player);manager.player=player
	var up=Ring.up_at(Vector3.ZERO)
	await physics_frame;await physics_frame
	var hit=Rocket.blast_damage(Weapons.ROCKET,Vector3(0,1,-1),player,player,manager)
	var near=Rocket.blast_damage(Weapons.ROCKET,Vector3(0,.3,-3),player,null,manager)
	var wall=StaticBody3D.new();wall.collision_layer=2;var slab=CollisionShape3D.new();slab.shape=BoxShape3D.new();slab.shape.size=Vector3(4,4,.4);wall.add_child(slab);wall.position=Vector3(0,1,-1.5);manager.add_child(wall)
	await physics_frame;await physics_frame
	var behind=Rocket.blast_damage(Weapons.ROCKET,Vector3(0,.3,-3),player,null,manager)
	expect(hit==70.0 and near>30 and near<60 and is_equal_approx(behind,near*.5),"direct %.0f, 3 m away %.0f, same behind rock %.0f"%[hit,near,behind])
	expect(Rocket.blast_damage(Weapons.ROCKET,Vector3(0,.3,-8.2),player,null,manager)==0.0,"8 m away is safe")
	expect(hit<100 and 100/hit<2,"one direct hit never kills from full health, two do")
	wall.free()
	# A full flight: visible for over a second at 30 m, and it stops in menus.
	var state={"landed":false}
	var rocket=Rocket.new();rocket.manager=manager;rocket.kind=Weapons.ROCKET;rocket.velocity=Vector3.FORWARD*Weapons.ROCKET.speed;rocket.origin=Vector3(0,1,30);rocket.remaining=90.0;rocket.landed=func():state.landed=true
	manager.add_child(rocket);rocket.global_position=rocket.origin;rocket.set_physics_process(false)
	manager.stopped=true;rocket._physics_process(.5);expect(rocket.global_position==Vector3(0,1,30),"rocket waits while a menu is open");manager.stopped=false
	manager.hurts=0;var time=0.0
	while not rocket.detonated and time<4:rocket._physics_process(1.0/60);time+=1.0/60
	expect(time>1.2 and time<1.6 and state.landed and manager.hurts==70.0,"30 m takes %.2f s, damage %.0f"%[time,manager.hurts])
	expect(not rocket.is_in_group("explosive_rockets"),"does not use up the player's rocket limit")
	player.free();manager.player=null

func build(manager,rocket: bool) -> Node:
	var squad=Squad.new();squad.manager=manager;root.add_child(squad);squad.set_physics_process(false)
	for i in 5:
		var unit=Unit.new();root.add_child(unit);unit.position=Ring.point((i-2)*3,0,40);squad.members.append(unit)
	squad.captain=squad.members[0];squad.captain.elite=true;squad.members[4].rocketeer=rocket
	squad.home=Ring.point(0,0,40);squad.report_contact(Ring.point(0,0,0));return squad

## Half a second at a time, as the squad's own loop would.
func pass_time(squad,seconds: float,target: Callable=Callable()):
	for i in int(seconds*2):
		squad.clock+=.5
		if target.is_valid():squad.last_known=target.call(squad.clock)
		squad.flush.watch(squad);squad.issue_orders()

func tactic(manager):
	var plain=build(manager,false);pass_time(plain,30)
	expect(plain.flush.phase==0 and plain.flush.rockets==0 and plain.assault_pairs.pairs.size()==2,"rifle squad keeps its two pairs and never flushes")
	var moving=build(manager,true);pass_time(moving,20,func(t):return Ring.point(t*2.0,0,0))
	expect(moving.flush.phase==0,"a moving target draws no rocket")
	var squad=build(manager,true);var gunner=squad.members[4]
	pass_time(squad,4);expect(squad.flush.phase==0,"4 s in one place: not yet")
	pass_time(squad,2);expect(squad.flush.wants_rocket(gunner),"6 s in one place: rocket called")
	expect(not squad.assault_pairs.pairs.any(func(pair):return pair.a==gunner or pair.b==gunner),"rocket soldier is in no pair")
	squad.flush.charging(squad,1.7);pass_time(squad,1);expect(gunner.pace==0.0,"stands still while charging")
	squad.rocket_landed()
	# One cover search per round of orders, a tenth of a second apart.
	for i in 3:squad.clock+=.1;squad.issue_orders()
	var rush=squad.flush.pushes.keys()
	expect(rush.size()==2 and rush.all(func(unit):return unit.pace>4.0),"two riflemen rush after the blast")
	if rush.size()==2:
		var a=Ring.coordinates(squad.flush.pushes[rush[0]]);var b=Ring.coordinates(squad.flush.pushes[rush[1]])
		expect(absf(a.x-b.x)>8.0,"from two sides, %.0f m apart"%absf(a.x-b.x))
		expect(minf(a.z,b.z)>8.0,"and not on top of the target")
	pass_time(squad,8);expect(squad.flush.phase==0 and squad.flush.pushes.is_empty(),"rush ends")
	var waited=0
	while not squad.flush.wants_rocket(gunner) and waited<20:pass_time(squad,1);waited+=1
	expect(waited<20,"and the next rocket follows, %d s later"%waited)
	gunner.dead=true;pass_time(squad,2);expect(squad.flush.phase==0 and squad.flush.gunner==null,"no gunner, no rocket")
	gunner.dead=false;pass_time(squad,20);squad.captain.dead=true;pass_time(squad,1)
	expect(squad.flush.phase==0 and gunner.routed,"captain's death ends it")

func chosen():
	var store=load("res://world/actor_store.gd")
	var record={"id":1,"kind":"squad","p":[0.0,0.0,0.0],"yaw":0.0,"mode":0,"speed":1.25,"wait":0.0,"loop":true,"route":[],"enabled":true}
	expect(store.valid_record(record),"older actor layouts still load")
	record.rocket=true;expect(store.valid_record(record),"and accept the rocket choice")
	record.rocket="yes";expect(not store.valid_record(record),"but nothing else")
