extends RefCounted
## Decides where cover boulders stand in the baked landscapes. Pure and seeded.
## Areas are fixed places, not a reading of the actor file: moving a squad must
## not move the scenery.
const Detail = preload("res://world/landform_detail.gd")
const SEED := 20261224
const SPACING := 28.0
const KEEP := 0.72
const MAX_SLOPE := 0.45
## Baked water lies 47 m above each landscape base.
const DRY := 48.5
## {site, p: arc and lateral, radius}
const AREAS := [
	{"site":"autumn","p":Vector2(10100,9250),"radius":95.0},
	{"site":"autumn","p":Vector2(10569,9502),"radius":70.0},
	{"site":"autumn","p":Vector2(11330,9420),"radius":140.0},
	{"site":"alpine","p":Vector2(16471,10112),"radius":70.0},
	{"site":"alpine","p":Vector2(16519,10309),"radius":70.0},
	{"site":"alpine","p":Vector2(16460,9903),"radius":70.0}]
## Kept open: landings, the tyre track, parked vehicles and crates.
const CLEAR := [[Vector2(10000,9150),32.0],[Vector2(10006,9118),20.0],[Vector2(10006,9165),40.0],
	[Vector2(10092,9292),9.0],[Vector2(10082,9293),7.0],[Vector2(10093,9304),7.0],[Vector2(10117,9246),7.0],
	[Vector2(10053,9214),7.0],[Vector2(10056,9209),7.0]]

static func hash01(x: int, z: int, salt: int) -> float:
	return float(Detail.hash_cell(x,z,salt+SEED)&0xffffff)/float(0x1000000)

## `solids` holds [position, radius] for trunks and rocks already there.
static func build(area: Dictionary, source: RefCounted, solids: Array) -> Array:
	var rocks := []
	var reach := int(area.radius/SPACING)+1
	var home := Vector2i((area.p/SPACING).round())
	for z in range(-reach,reach+1):
		for x in range(-reach,reach+1):
			var a := home.x+x;var b := home.y+z
			var p := (Vector2(a,b)+Vector2(hash01(a,b,1),hash01(a,b,2))*0.7-Vector2(0.35,0.35))*SPACING
			if p.distance_to(area.p)>area.radius or hash01(a,b,3)>KEEP: continue
			var radius := lerpf(1.7,2.8,hash01(a,b,4))
			# A trunk in the way moves the group a little instead of losing it.
			for attempt in 6:
				var turn := hash01(a+attempt,b,5)*TAU
				var at: Vector2=p+Vector2(cos(turn),sin(turn))*attempt*1.6
				if not add_rock(rocks,source,solids,at,radius,a,b): continue
				for i in int(hash01(a,b,6)*3.0):
					var side := hash01(a+i,b,7)*TAU
					var small := radius*lerpf(0.35,0.6,hash01(a,b+i,8))
					add_rock(rocks,source,solids,at+Vector2(cos(side),sin(side))*(radius+small)*0.95,small,a+i*17+5,b+3)
				break
	return rocks

static func add_rock(rocks: Array, source: RefCounted, solids: Array, p: Vector2, radius: float, a: int, b: int) -> bool:
	for open in CLEAR:
		if p.distance_to(open[0])<open[1]+radius: return false
	for other in solids:
		if p.distance_to(other[0])<radius+other[1]+0.6: return false
	for other in rocks:
		if p.distance_to(other.p)<(radius+other.radius)*0.8: return false
	if source.surface_height(p)-float(source.site.base)<DRY or slope(source,p)>MAX_SLOPE: return false
	rocks.append({"p":p,"radius":radius,"yaw":hash01(a,b,31)*TAU,"shape":int(hash01(a,b,32)*4.0),"sink":lerpf(0.2,0.4,hash01(a,b,33))})
	return true

static func slope(source: RefCounted, p: Vector2) -> float:
	return Vector2(source.surface_height(p+Vector2(4,0))-source.surface_height(p-Vector2(4,0)),source.surface_height(p+Vector2(0,4))-source.surface_height(p-Vector2(0,4))).length()/8.0

## Trunks and rocks baked into a landscape near an area, as [position, radius].
static func solids_near(node: Node3D, site: Dictionary, area: Dictionary, ring: Script) -> Array:
	var found := []
	var origin: Vector3=ring.point(site.arc,site.base,site.lateral)
	for body in node.get_children():
		if not body is StaticBody3D or body.collision_layer!=2: continue
		for shape in body.get_children():
			if not shape is CollisionShape3D: continue
			var c: Vector3=ring.coordinates(origin+body.transform*shape.position)
			var p := Vector2(c.x,c.z)
			if p.distance_to(area.p)>area.radius+12.0: continue
			var size: Vector3=shape.transform.basis.get_scale()
			found.append([p,maxf(size.x,size.z)*(0.5 if shape.shape is SphereShape3D else 0.18)])
	return found
