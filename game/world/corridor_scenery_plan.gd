extends RefCounted
## Decides where corridor trees and rocks stand. Pure and seeded: no nodes.
## Rocks give the gully hard cover beside the driving line. The crest stays
## bare, so the choice between speed in the open and shelter remains.
const Terrain = preload("res://world/corridor_terrain.gd")
const SEED := 20261223
const SPACING := 12.0
## Half width kept clear of anything solid along both routes and the north rim.
const LANE := 8.0
const DOOR_CLEAR := 32.0
const RIM_LINE := 7700.0
const BORDER := 8.0
var trees: Array = [] # {p, scale, yaw, shade}
var rocks: Array = [] # {p, radius, yaw, shape, sink}
var occupied := {}

func hash01(x: int, z: int, salt: int) -> float:
	return float(Terrain.Detail.hash_cell(x,z,salt+SEED)&0xffffff)/float(0x1000000)

## x: 0..1 progress, y: metres from crest line, z: metres from gully line.
static func route_frame(p: Vector2) -> Vector3:
	var line := Terrain.ROUTE_END-Terrain.ROUTE_START
	var length := line.length()
	var t := (p-Terrain.ROUTE_START).dot(line)/(length*length)
	var s := (p-Terrain.ROUTE_START).dot(Vector2(line.y,-line.x)/length)
	var bow := Terrain.ROUTE_BOW*sin(PI*clampf(t,0.0,1.0))
	return Vector3(t,absf(s-bow),absf(s+bow))

static func clear_of_lanes(p: Vector2, radius: float, frame: Vector3) -> bool:
	if p.distance_to(Terrain.ROUTE_START)<DOOR_CLEAR+radius or p.distance_to(Terrain.ROUTE_END)<DOOR_CLEAR+radius: return false
	if absf(p.y-RIM_LINE)<LANE+radius: return false
	return frame.x<-0.02 or frame.x>1.02 or minf(frame.y,frame.z)>LANE+radius

func inside(land: RefCounted, p: Vector2, radius: float) -> bool:
	return land.gap.grow(-BORDER-radius).has_point(p)

func add_rock(land: RefCounted, p: Vector2, radius: float, a: int, b: int) -> bool:
	if not inside(land,p,radius) or not clear_of_lanes(p,radius,route_frame(p)): return false
	for other in rocks_near(p):
		if p.distance_to(other.p)<(radius+other.radius)*0.8: return false
	var rock := {"p":p,"radius":radius,"yaw":hash01(a,b,31)*TAU,"shape":int(hash01(a,b,32)*4.0),"sink":lerpf(0.2,0.4,hash01(a,b,33))}
	rocks.append(rock)
	var cell := Vector2i((p/16.0).floor())
	if not occupied.has(cell): occupied[cell]=[]
	occupied[cell].append(rock)
	return true

func rocks_near(p: Vector2) -> Array:
	var found := []
	var cell := Vector2i((p/16.0).floor())
	for z in range(-1,2):
		for x in range(-1,2): found.append_array(occupied.get(cell+Vector2i(x,z),[]))
	return found

func outcrop(land: RefCounted, p: Vector2, radius: float, a: int, b: int) -> void:
	if not add_rock(land,p,radius,a,b): return
	for i in int(hash01(a,b,40)*3.0):
		var turn := hash01(a+i,b,41)*TAU
		var small := radius*lerpf(0.35,0.6,hash01(a,b+i,42))
		add_rock(land,p+Vector2(cos(turn),sin(turn))*(radius+small)*0.95,small,a+i*17+5,b+3)

func build(land: RefCounted) -> void:
	trees.clear();rocks.clear();occupied.clear()
	var length := Terrain.ROUTE_START.distance_to(Terrain.ROUTE_END)
	# Gully: cover on both sides, close enough to dash between. A squad needs two
	# or more usable rocks within rifle range, so few gaps are left.
	var step := 0
	var along := 60.0
	while along<length-60.0:
		for side in [-1.0,1.0]:
			var here := Terrain.route(along/length,-1.0)
			var forward := (Terrain.route((along+4.0)/length,-1.0)-here).normalized()
			var main: bool=(step%2==0)==(side>0.0)
			if main or hash01(step,int(side),50)<0.85:
				var radius := lerpf(1.7,2.9,hash01(step,int(side),51))
				var offset := LANE+radius+lerpf(0.5,6.0,hash01(step,int(side),52))
				outcrop(land,here+forward*lerpf(-6.0,6.0,hash01(step,int(side),53))+Vector2(forward.y,-forward.x)*side*offset,radius,step,int(side)+7)
		step+=1;along+=26.0
	# Crest: rare low stones, nowhere to stay. The pass has two gate outcrops.
	for i in range(1,18):
		var here := Terrain.route(i/18.0,1.0)
		var side := 1.0 if hash01(i,3,60)>0.5 else -1.0
		var forward := (Terrain.route(i/18.0+0.002,1.0)-here).normalized()
		add_rock(land,here+Vector2(forward.y,-forward.x)*side*lerpf(11.0,26.0,hash01(i,3,61)),lerpf(0.7,1.2,hash01(i,3,62)),i,3)
	var middle := (Terrain.ROUTE_START+Terrain.ROUTE_END)*0.5
	var way := (Terrain.ROUTE_END-Terrain.ROUTE_START).normalized()
	for side in [-1.0,1.0]: outcrop(land,middle+way*side*34.0,3.2,int(side)+90,4)
	# Everything else on a jittered grid, so spacing never needs a search.
	var grove := FastNoiseLite.new()
	grove.seed=SEED;grove.frequency=0.0045;grove.fractal_octaves=3
	var nx := int(land.gap.size.x/SPACING);var nz := int(land.gap.size.y/SPACING)
	for z in nz:
		for x in nx:
			var p: Vector2=land.gap.position+(Vector2(x,z)+Vector2(0.15+0.7*hash01(x,z,1),0.15+0.7*hash01(x,z,2)))*SPACING
			var frame := route_frame(p)
			var on_route := frame.x>0.06 and frame.x<0.94
			var east: float=(p.x-land.gap.position.x)/land.gap.size.x
			var chance := hash01(x,z,3)
			if chance>0.9985-east*0.0015:
				outcrop(land,p,lerpf(1.0,3.4,pow(hash01(x,z,4),2.0)),x,z);continue
			# Autumn is dense forest, alpine sparse: thin out on the way across.
			var density := smoothstep(0.0,0.35,grove.get_noise_2d(p.x,p.y))*lerpf(0.30,0.10,east)
			if on_route:
				if frame.y<120.0: density=0.006
				elif frame.z<110.0: density=maxf(density,0.10)
				if p.distance_to(middle)<70.0: density=0.0
			if chance>density: continue
			if not inside(land,p,1.0) or not clear_of_lanes(p,2.0,frame): continue
			var blocked := false
			for rock in rocks_near(p):
				if p.distance_to(rock.p)<rock.radius+1.5: blocked=true;break
			if blocked: continue
			var slope := Vector2(land.broad_height(p+Vector2(4,0))-land.broad_height(p-Vector2(4,0)),land.broad_height(p+Vector2(0,4))-land.broad_height(p-Vector2(0,4))).length()/8.0
			if slope>0.6: continue
			trees.append({"p":p,"scale":lerpf(1.1,2.2,hash01(x,z,5)),"yaw":hash01(x,z,6)*TAU,"shade":hash01(x,z,7)})
