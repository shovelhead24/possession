extends SceneTree
## Fly-over ground and plane, without the full scene:
## pages meet, detail levels change without a step, and the plane takes off,
## turns, lands and stops on ground that has no solid body.
const Ground = preload("res://world/flyover_ground.gd")
const Ring = preload("res://world/terrain_drive_ring.gd")
class Backdrop extends Node:
	var home_limits := Vector2(-48600,48600)
	func _far_terrain_h(_a: float, _b: float) -> float: return 100.0
class Source extends RefCounted:
	func visible_height(_p: Vector2) -> float: return 100.0
class Streamer extends Node:
	func ready_at(_p: Vector3) -> bool: return false
class Arena extends Node3D:
	var backdrop := Backdrop.new()
	var source := Source.new()
	var streamer := Streamer.new()
	var flyover: Node = null
	var ready_to_play := false
class Kit extends Node:
	var arena: Node3D
	var vehicles: Array = []
	var driving := true
	var car: RigidBody3D
var failed := 0
func expect(good: bool, what: String) -> void:
	print("FLYOVER ","ok   " if good else "FAIL ",what)
	if not good: failed+=1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	ground();await flight()
	print("FLYOVER failures ",failed);quit(1 if failed else 0)

func ground() -> void:
	var g := Ground.new();g.make_indices()
	var keys := {}
	for file in DirAccess.get_files_at(Ground.FOLDER):
		if file.get_extension()=="page": keys[Vector2i(int(file.get_slice("_",0)),int(file.get_basename().get_slice("_",1)))]=true
	expect(keys.size()==16,"16 pages on disk")
	var data := {}
	for key in keys: data[key]=g.read_page(key).get("heights",PackedFloat32Array())
	expect(data.values().all(func(h): return h.size()==401*401),"every page reads")
	var worst := 0.0;var side: int=Ground.CELLS+1
	for key in data:
		var right := Vector2i(key.x+1,key.y);var below := Vector2i(key.x,key.y+1)
		for i in side:
			if data.has(right): worst=maxf(worst,absf(data[key][i*side+side-1]-data[right][i*side]))
			if data.has(below): worst=maxf(worst,absf(data[key][(side-1)*side+i]-data[below][i]))
	expect(worst<.001,"pages meet, worst step %.3f m"%worst)
	# Fully shifted, a fine block must lie exactly on the coarser one.
	worst=0.0;var n: int=Ground.SIDE+1
	var page := Vector2i(5,1);var h: PackedFloat32Array=data[page]
	for level in Ground.TOP:
		var across: int=Ground.CELLS/(Ground.SIDE*(1<<level));var skip := 1<<level
		for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(across-1,across-1)]:
			var made: Dictionary=g.build_block(Vector3i(level,page.x*across+corner.x,page.y*across+corner.y),h)
			var seconds: PackedVector2Array=made.arrays[Mesh.ARRAY_TEX_UV2]
			for z in n:
				for x in n:
					var px: int=corner.x*Ground.SIDE*skip+x*skip;var pz: int=corner.y*Ground.SIDE*skip+z*skip;var big := skip*2
					var cx := mini(px/big,Ground.CELLS/big-1)*big;var cz := mini(pz/big,Ground.CELLS/big-1)*big
					var u := float(px-cx)/big;var v := float(pz-cz)/big
					var a := h[cz*side+cx+big];var b := h[(cz+big)*side+cx];var o := h[cz*side+cx];var c := h[(cz+big)*side+cx+big]
					var want := o+(a-o)*u+(b-o)*v if u+v<=1 else c+(b-c)*(1-u)+(a-c)*(1-v)
					worst=maxf(worst,absf(h[pz*side+px]+seconds[z*n+x].x-want))
	expect(worst<.01,"detail levels change without a step, worst %.3f m"%worst)
	g.free()

func flight() -> void:
	var arena := Arena.new();root.add_child(arena);arena.add_child(arena.backdrop);arena.add_child(arena.streamer)
	var kit := Kit.new();kit.arena=arena;arena.add_child(kit)
	var plane: RigidBody3D=preload("res://world/wilderness_vehicle_factory.gd").create("plane",kit,Transform3D(Ring.tangent_basis(Ring.point(100,101.4,0),0),Ring.point(100,101.4,0)))
	if not plane.get_parent(): arena.add_child(plane)
	kit.car=plane;plane.controlled=true;plane.set_stream_ready(true);plane.freeze=false
	for i in 90: await physics_frame
	expect(plane.grounded_count==3 and plane.linear_velocity.length()<.1,"stands on its wheels, %.2f m/s"%plane.linear_velocity.length())
	plane.take_aim();var ticks := 0
	while plane.clearance<30 and ticks<1500: plane.lever=1.0;plane.aim_pitch=.16;await physics_frame;ticks+=1
	expect(plane.clearance>=30,"takes off within %.1f s"%(ticks/float(Engine.physics_ticks_per_second)))
	for i in 240: plane.lever=1.0;plane.aim_pitch=.15;await physics_frame
	var before: float=plane.linear_velocity.length();var course: Vector3=-plane.global_basis.z;var high: float=plane.clearance
	var turned := 0.0
	for i in 300:
		plane.lever=1.0;plane.aim_pitch=.05;plane.aim_yaw=plane.heading(-plane.global_basis.z).x+.9;await physics_frame
		turned+=rad_to_deg(course.signed_angle_to(-plane.global_basis.z,Ring.up_at(plane.global_position)));course=-plane.global_basis.z
	expect(turned>90 and turned<330,"turns %.0f degrees in %.1f s"%[turned,300.0/Engine.physics_ticks_per_second])
	expect(plane.linear_velocity.length()>before*.6 and plane.clearance>high*.5,"keeps speed and height in the turn: %.0f to %.0f m/s, %.0f to %.0f m"%[before,plane.linear_velocity.length(),high,plane.clearance])
	# Straight down into bodiless ground: it must not fall through.
	plane.start_in_air(100,0,0,120);var least := INF
	for i in 500: plane.aim_pitch=-1.2;plane.lever=1.0;await physics_frame;least=minf(least,Ring.coordinates(plane.global_position).y-100.0)
	expect(least>-3.0,"never falls through, lowest %.1f m"%least)
	plane.start_in_air(100,0,0,25);ticks=0
	while ticks<3000 and (plane.airborne or plane.linear_velocity.length()>.5):
		var fall: float=plane.linear_velocity.dot(Ring.up_at(plane.global_position))
		plane.lever=.33 if plane.clearance>4 else 0.0;plane.aim_yaw=0.0
		plane.aim_pitch=clampf(-.10 if plane.clearance>18 else (-1.2-fall)*.06,-.12,.16);await physics_frame;ticks+=1
	expect(ticks<3000 and plane.grounded_count==3,"lands and stops")
