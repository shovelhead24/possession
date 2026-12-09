extends SceneTree
const Hover=preload("res://world/wilderness_hover_vehicle.gd")
const Forge=preload("res://world/forge_world.gd")
const Weapons=preload("res://world/rebuild_weapons.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
class TestHover extends Hover:
	# Headless mechanics fixture substitutes OS mouse/window focus only.
	func primary_available() -> bool:return primary_muzzles.size()==2 and controlled
class Arena extends Node3D:
	var forge: Node3D
	var painted_trees: Node
	var on_foot: CharacterBody3D
	var weapons: Node
	var aliens: Node
class Kit extends Node:
	var arena: Node3D
class Target extends StaticBody3D:
	var health=100.0
	func take_hit(damage: float, _origin: Vector3, _point: Vector3):health-=damage;return "Hit"
var failed=false
func _initialize():run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message);quit(1)
func box(body: CollisionObject3D, size: Vector3, center: Vector3):
	var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=size;collision.shape=shape;collision.position=center;body.add_child(collision)
func settle():await physics_frame;await physics_frame
func run():
	Ring.reset_origin()
	var arena=Arena.new();root.add_child(arena)
	arena.forge=Forge.new();arena.add_child(arena.forge);arena.forge.set_physics_process(false)
	arena.on_foot=CharacterBody3D.new();arena.on_foot.collision_layer=2;arena.add_child(arena.on_foot)
	box(arena.on_foot,Vector3(.5,2,.5),Vector3(-.7,1,-3))
	arena.weapons=Weapons.new();arena.weapons.arena=arena;arena.add_child(arena.weapons);arena.weapons.set_process(false);arena.weapons.set_physics_process(false)
	var kit=Kit.new();kit.arena=arena;arena.add_child(kit)
	var car=TestHover.new();car.collision_layer=2;arena.add_child(car);car.freeze=true
	box(car,Vector3(2.65,.8,3.8),Vector3(0,.4,-.15));car.position.y=.8
	var model=Node3D.new();car.add_child(model)
	for side in [-1.0,1.0]:
		var muzzle=Node3D.new();muzzle.name="MuzzleLeft" if side<0 else "MuzzleRight";muzzle.position=Vector3(side*.7,.2,-2.32);model.add_child(muzzle)
	car.setup_hover(model,kit);car.controlled=true;await settle()
	check(car.trace_primary(Vector3(-.7,1,-1.42),Vector3(-.7,1,-30)).is_empty(),"Ghost hit its own hull or driver capsule")
	var target=Target.new();target.collision_layer=2;arena.add_child(target);target.position=Vector3(0,0,-8);box(target,Vector3(4,3,.4),Vector3(0,1.5,0));await settle()
	check(car.fire_primary() and target.health==80 and car.primary_shots==1 and arena.weapons.effects.size()==2,"Twin plasma did not apply both shots")
	check(not car.fire_primary() and target.health==80,"Ghost primary ignored its cooldown")
	var wall=StaticBody3D.new();wall.collision_layer=2;arena.add_child(wall);wall.position.z=-2.1;box(wall,Vector3(4,3,.15),Vector3(0,1.5,0));await settle()
	car.primary_cooldown=0;check(car.fire_primary() and target.health==80 and car.primary_last_hit.collider==wall,"A wall between breech and muzzle was bypassed")
	wall.free();await settle()
	var record=arena.forge.store.make("wall",Transform3D(Basis.IDENTITY,Vector3(0,1.5,-5)))
	arena.forge.store.records=[record];arena.forge.store.revision+=1;arena.forge.reindex()
	car.primary_cooldown=0;check(car.fire_primary() and car.primary_last_hit.get("forge_id",0)==record.id and target.health==80,"Ghost bypassed authored construction obstruction")
	check(not car.has_method("fire_cannon"),"Ghost unexpectedly uses the tank menu contract")
	arena.free()
	if failed:quit(1);return
	print("WILDERNESS_HOVER_WEAPON_PASS twin plasma damage/cooldown, hull/driver exclusions, breech wall, authored geometry, standard vehicle interface")
	quit()
