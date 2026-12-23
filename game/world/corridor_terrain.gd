extends "res://world/terrain_baseline_source.gd"
## Ground between the autumn and alpine landscapes, and the slope around both.
## The landscapes are stored flush with the distant backdrop, 100-190 m above
## the streamed home tiles, so without this every border is a cliff.
## Saves, manifest, base_hash and every tile outside `owns` stay unchanged.
## Tiles made here have their own cache identity. Read-only after `configure`.
const Detail = preload("res://world/landform_detail.gd")
const EDGE := 2400.0
## Width of the slope down to the existing home ground.
const APRON := 1000.0
## Home ground under the landscape rim falls away so it can never show through.
const RIM_FALL := 0.5
## Both routes leave the autumn rim exit and reach the direct alpine door.
const ROUTE_START := Vector2(12400,7750)
const ROUTE_END := Vector2(13600,9725)
const ROUTE_BOW := 200.0
const RIDGE_HEIGHT := 65.0
const RIDGE_WIDTH := 300.0
const GULLY_DEPTH := 18.0
const GULLY_WIDTH := 150.0
const PASS_CUT := 0.45
const PASS_WIDTH := 230.0
## Full gullies make the travel lines too rough for the wheeled vehicles.
const GAP_DETAIL := 0.5
## x, z, radius, height. Low rises that break sightlines in the open south.
const RISES := [[12950.0,10700.0,430.0,24.0],[13050.0,11650.0,450.0,30.0]]
var sites: Array = []
var hull := Rect2()
var gap := Rect2()
var detail_region := {}
var edges: Array[PackedFloat32Array] = []

func configure(home: RefCounted, west: RefCounted, east: RefCounted) -> bool:
	elevation=home.elevation;metadata=home.metadata;base_hash=home.base_hash
	centre_height=home.centre_height;curve_to_ring=home.curve_to_ring;features=[]
	sites=[west,east]
	var a := Rect2(float(west.site.arc)-EDGE,float(west.site.lateral)-EDGE,EDGE*2,EDGE*2)
	var b := Rect2(float(east.site.arc)-EDGE,float(east.site.lateral)-EDGE,EDGE*2,EDGE*2)
	if a.position.y!=b.position.y or b.position.x<=a.end.x: return false
	for value in [a.position.x,a.end.x,b.position.x,b.end.x,a.position.y,a.end.y]:
		if not is_zero_approx(fposmod(value,TILE)): return false
	hull=a.merge(b)
	gap=Rect2(a.end.x,a.position.y,b.position.x-a.end.x,EDGE*2)
	edges.clear()
	for x in [gap.position.x,gap.end.x]:
		var line := PackedFloat32Array()
		var from: RefCounted=west if x==gap.position.x else east
		for i in 193: line.append(from.surface_height(Vector2(x,gap.position.y+i*25.0)))
		for h in line:
			if not is_finite(h): return false
		edges.append(line)
	# The finest upland gullies are narrower than the 8 m ground lattice can hold.
	detail_region=Detail.REGIONS.upland.duplicate();detail_region.octaves=3
	var signature: String=home.identity+west.base_hash+east.base_hash
	for script in ["corridor_terrain","corridor_tile","landform_detail","showcase_height_source","ring_frame"]:
		signature+=FileAccess.get_sha256("res://world/"+script+".gd")
	identity=signature.sha256_text()
	return true

func owns(key: Vector2i) -> bool:
	var tile := Rect2(Vector2(key)*TILE,Vector2.ONE*TILE)
	if not hull.grow(APRON).encloses(tile): return false
	for from in sites:
		# One tile under each rim closes hairline gaps between 25 m and 8 m edges.
		var under := Rect2(float(from.site.arc)-EDGE,float(from.site.lateral)-EDGE,EDGE*2,EDGE*2).grow(-TILE)
		if under.encloses(tile): return false
	return true

static func bell(distance: float, width: float) -> float:
	var u := distance/width
	if absf(u)>=1.0: return 0.0
	u=1.0-u*u
	return u*u

func edge_height(side: int, lateral: float) -> float:
	var at := clampf((lateral-gap.position.y)/25.0,0.0,192.0)
	var i := mini(int(at),191)
	return lerpf(edges[side][i],edges[side][i+1],at-i)

## Position on the exposed crest (side 1) or in the sheltered gully (side -1).
static func route(t: float, side: float) -> Vector2:
	var line := ROUTE_END-ROUTE_START
	var across := Vector2(line.y,-line.x).normalized()
	return ROUTE_START+line*t+across*side*ROUTE_BOW*sin(PI*t)

func gap_height(p: Vector2) -> float:
	var h := lerpf(edge_height(0,p.y),edge_height(1,p.y),(p.x-gap.position.x)/gap.size.x)
	var border := minf(p.x-gap.position.x,gap.end.x-p.x)
	var inside := smoothstep(0.0,200.0,border)
	if inside<=0.0: return h
	var shape := 0.0
	var line := ROUTE_END-ROUTE_START
	var length := line.length()
	var t := (p-ROUTE_START).dot(line)/(length*length)
	if t>0.0 and t<1.0:
		var across := Vector2(line.y,-line.x)/length
		var s := (p-ROUTE_START).dot(across)
		var bow := ROUTE_BOW*sin(PI*t)
		var ends := smoothstep(0.08,0.34,t)*smoothstep(0.92,0.66,t)
		var saddle := (t-0.5)*length/PASS_WIDTH
		shape+=RIDGE_HEIGHT*ends*(1.0-PASS_CUT*exp(-saddle*saddle))*bell(s-bow,RIDGE_WIDTH)
		shape-=GULLY_DEPTH*ends*bell(s+bow,GULLY_WIDTH)
	for rise in RISES: shape+=rise[3]*bell(p.distance_to(Vector2(rise[0],rise[1])),rise[2])
	return h+shape*inside

func rim_height(near: Vector2) -> float:
	if near.x>gap.position.x and near.x<gap.end.x: return gap_height(near)
	return sites[0 if near.x<=gap.position.x else 1].surface_height(near)

## Ground before gully detail. Continuous across every border.
func broad_height(p: Vector2) -> float:
	if p.x>=gap.position.x and p.x<=gap.end.x and p.y>=gap.position.y and p.y<=gap.end.y: return gap_height(p)
	var near := p.clamp(hull.position,hull.end)
	var out := p.distance_to(near)
	if out<=0.0:
		var from: RefCounted=sites[0 if p.x<=gap.position.x else 1]
		var depth := EDGE-maxf(absf(p.x-float(from.site.arc)),absf(p.y-float(from.site.lateral)))
		return from.surface_height(p)-maxf(depth,0.0)*RIM_FALL
	if out>=APRON: return super.surface_height(p)
	# Widen the rim average with distance. The autumn landscape has a 155 m step
	# baked into its far corner (arc 8000); do not carry it down the whole slope.
	var top := rim_height(near)*2.0
	for offset in [0.25,0.5]:
		var w: float=out*offset
		for step in [Vector2(w,0),Vector2(-w,0),Vector2(0,w),Vector2(0,-w)]: top+=rim_height((p+step).clamp(hull.position,hull.end))
	return lerpf(top/10.0,super.surface_height(p),smoothstep(0.0,APRON,out))

func detail_weight(p: Vector2) -> float:
	var out := p.distance_to(p.clamp(hull.position,hull.end))
	if out>0.0: return smoothstep(0.0,150.0,out)*smoothstep(APRON,APRON-250.0,out)
	if not gap.has_point(p): return 0.0
	return GAP_DETAIL*smoothstep(0.0,150.0,minf(minf(p.x-gap.position.x,gap.end.x-p.x),minf(p.y-gap.position.y,gap.end.y-p.y)))

func detailed(p: Vector2, broad: float, gradient: Vector2) -> float:
	var weight := detail_weight(p)
	return broad+weight*Detail.sample(p.x,p.y,gradient,detail_region).x if weight>0.0 else broad

func surface_height(p: Vector2, _spacing := 0.0) -> float:
	var h := broad_height(p)
	if detail_weight(p)<=0.0: return h
	const D := 8.0
	return detailed(p,h,Vector2(broad_height(p+Vector2(D,0))-broad_height(p-Vector2(D,0)),broad_height(p+Vector2(0,D))-broad_height(p-Vector2(0,D)))/(2.0*D))

func build_tile(key: Vector2i) -> Dictionary:
	# One short-lived builder per call: streaming and LOD workers can overlap.
	var builder := preload("res://world/corridor_tile.gd").new()
	builder.prepare(self,key)
	return builder.build_tile(key)
