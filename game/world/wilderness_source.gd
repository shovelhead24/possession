extends "res://world/terrain_baseline_source.gd"
## Home ground plus the corridor and the mountain regions. Saves and existing tile caches
## keep the home identity; each region builds and caches only its own tiles.
const Home = preload("res://world/terrain_baseline_source.gd")
var regions: Array[RefCounted] = []
## Builds unchanged tiles. Without it a tile bordering a region would sample
## region height on the shared line and store it under the home identity.
var home: RefCounted
## Ground covered by each region, and the landscapes' own heights.
var areas: Array[Rect2] = []
var landscapes: Array[RefCounted] = []
const DISTANT_GRID := 64
const DISTANT_SINK := 4.0
## Gullies in the baked mountains are narrower than the grid above. Their own
## far view always covers this ground, so well inside them it may lie deeper.
const MOUNTAIN_SINK := 18.0
const MOUNTAIN_RIM := 400.0
var distant_grid := {}

func attach(next: RefCounted) -> void:
	if not home:
		home=Home.new()
		for name in ["elevation","metadata","base_hash","centre_height","curve_to_ring","identity","features"]: home.set(name,get(name))
	regions.append(next)
	areas.append(next.area if "area" in next else next.hull.grow(next.APRON))
	distant_grid.clear()

func region_at(key: Vector2i) -> RefCounted:
	for region in regions:
		if region.owns(key): return region
	return null

func surface_height(point: Vector2, spacing := 0.0) -> float:
	var region := region_at(Vector2i((point/TILE).floor()))
	return region.surface_height(point,spacing) if region else super.surface_height(point,spacing)

## Height for a coarse mesh whose cells are `reach` wide. Regions and landscapes
## have finer views of their own, so there it takes the lowest ground nearby and
## stays beneath them. Everywhere else it is the ground itself.
func distant_height(p: Vector2, reach: float) -> float:
	var around := Rect2(p-Vector2.ONE*reach,Vector2.ONE*reach*2)
	var shaped := false
	for area in areas: shaped=shaped or area.intersects(around)
	if not shaped: return surface_height(p)
	var low := visible_height(p)
	for z in range(ceili(around.position.y/DISTANT_GRID),floori(around.end.y/DISTANT_GRID)+1):
		for x in range(ceili(around.position.x/DISTANT_GRID),floori(around.end.x/DISTANT_GRID)+1):
			var key := Vector2i(x,z)
			if not distant_grid.has(key): distant_grid[key]=visible_height(Vector2(key)*DISTANT_GRID)
			low=minf(low,distant_grid[key])
	for site in landscapes: low=minf(low,lowest_in(site,around))
	for i in regions.size():
		if "folder" in regions[i] and areas[i].grow(-MOUNTAIN_RIM).has_point(p): return low-MOUNTAIN_SINK
	return low-DISTANT_SINK

## The landscapes hold every corner of their 25 m mesh, so this misses no notch.
static func lowest_in(site: RefCounted, area: Rect2) -> float:
	var corner := Vector2(float(site.site.arc)-site.HALF,float(site.site.lateral)-site.HALF)
	var from: Vector2 = ((area.position-corner)/site.STEP).floor().clamp(Vector2.ZERO,Vector2.ONE*site.N)
	var to: Vector2 = ((area.end-corner)/site.STEP).ceil().clamp(Vector2.ZERO,Vector2.ONE*site.N)
	var low := INF
	if from.x==to.x or from.y==to.y: return low
	for z in range(int(from.y),int(to.y)+1):
		for x in range(int(from.x),int(to.x)+1): low=minf(low,site.heights[z*(site.N+1)+x])
	return low+float(site.site.base)

func visible_height(p: Vector2) -> float:
	for site in landscapes:
		var h: float=site.surface_height(p)
		if is_finite(h): return h
	var region := region_at(Vector2i((p/TILE).floor()))
	# Gullies are far narrower than any distant cell and slow to compute.
	return region.broad_height(p) if region else super.surface_height(p)

func build_tile(key: Vector2i) -> Dictionary:
	if not home: return super.build_tile(key)
	var region := region_at(key)
	return region.build_tile(key) if region else home.build_tile(key)

## Identity for anything persistently derived from one tile.
func tile_identity(key: Vector2i) -> String:
	var region := region_at(key)
	return region.identity if region else identity
