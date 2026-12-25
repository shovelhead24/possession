extends SceneTree
## Headless check of a mountain region: borders, seams, track, scenery, tile cost.
## The Tatra valley, or the Dolomites after `-- --dolomites`.
## Writes tile caches, so run it with a separate profile (see validation.md).
const Source=preload("res://world/wilderness_source.gd")
const Home=preload("res://world/terrain_baseline_source.gd")
const Terrain=preload("res://world/valley_terrain.gd")
const Frame=preload("res://world/ring_frame.gd")
var failures=0
func expect(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func border(data: Dictionary,x: float) -> Dictionary:
	var result={}
	for i in data.indices:
		var c=Frame.coordinates(data.vertices[i])
		if absf(c.x-x)<.05:result[roundi(c.z*100)]=c.y
	return result

func compare(a: Dictionary,b: Dictionary,x: float,label: String):
	var one=border(a,x);var two=border(b,x);var bad=0.0
	# A corner can be cut twice, 1 cm apart, on one side only. That leaves no gap.
	for z in one:
		var gap=99.0
		for near in range(z-3,z+4):
			if two.has(near):gap=minf(gap,absf(one[z]-two[near]))
		bad=maxf(bad,gap)
	expect(one.size()>20 and bad<.05,"%s, %d points worst %.3f m"%[label,one.size(),bad])

func _initialize():
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	var home=Home.new();home.curve_to_ring=true
	var source=Source.new();source.curve_to_ring=true
	if not home.initialize() or not source.initialize():quit(1);return
	var dolomites="--dolomites" in OS.get_cmdline_user_args()
	var land=Terrain.new()
	if dolomites:
		land=preload("res://world/region_terrain.gd").new();land.folder="res://assets/terrain/dolomites/"
	expect(land.configure(source),"height grid loads and fits the 200 m tiles")
	source.attach(land)
	expect(source.identity==home.identity and source.base_hash==home.base_hash,"save and home cache identities unchanged")
	var worst=0.0;var inner=0.0
	for i in range(0,int(land.area.size.x)+1,8):
		for z in [land.area.position.y,land.area.end.y]:
			var p=Vector2(land.area.position.x+i,z)
			worst=maxf(worst,absf(land.surface_height(p)-home.surface_height(p)))
			inner=maxf(inner,absf(land.stored(i/8,0 if z==land.area.position.y else land.rows-1)-home.surface_height(p)))
	for i in range(0,int(land.area.size.y)+1,8):
		for x in [land.area.position.x,land.area.end.x]:
			var p=Vector2(x,land.area.position.y+i)
			worst=maxf(worst,absf(land.surface_height(p)-home.surface_height(p)))
			inner=maxf(inner,absf(land.stored(0 if x==land.area.position.x else land.columns-1,i/8)-home.surface_height(p)))
	expect(worst<.001,"border meets home ground, worst %.4f m"%worst)
	expect(inner<.05,"stored grid already ends on home ground, worst %.3f m"%inner)
	# The track is what a wheeled vehicle is meant to use.
	var climb=0.0;var tilt=0.0;var length=0.0
	for i in range(1,land.track.size()):
		var a=land.track[i-1];var b=land.track[i];var run=a.distance_to(b);length+=run
		climb=maxf(climb,rad_to_deg(atan(absf(land.surface_height(b)-land.surface_height(a))/run)))
		var side=(b-a).orthogonal().normalized()*3
		tilt=maxf(tilt,rad_to_deg(atan(absf(land.surface_height(b+side)-land.surface_height(b-side))/6)))
	expect(climb<13 and tilt<12,"track %.0f m long, climb %.1f and side tilt %.1f degrees at most"%[length,climb,tilt])
	var plan=preload("res://world/valley_scenery_plan.gd").new();plan.build(land)
	var near=INF;var outside=0
	for item in plan.trees+plan.rocks:
		if not land.gap.has_point(item.p):outside+=1
		for i in range(1,land.track.size()):
			if absf(item.p.y-land.track[i].y)<60 and absf(item.p.x-land.track[i].x)<200:near=minf(near,item.p.distance_to(Geometry2D.get_closest_point_to_segment(item.p,land.track[i-1],land.track[i]))-item.get("radius",.4))
	expect(near>6.0 and outside==0,"%d trees and %d boulders, nearest %.1f m from the track"%[plan.trees.size(),plan.rocks.size(),near])
	# Water: always downhill, wet along its whole length, held by its banks.
	var river: Array=land.info.river;var rises=0;var shallowest=INF;var open=0;var gap=INF
	for i in range(3,river.size()-3):
		var p=Vector2(river[i][0],river[i][1]);var level: float=river[i][2]
		if river[i+1][2]>level+.001:rises+=1
		shallowest=minf(shallowest,level-land.surface_height(p))
		var side=(Vector2(river[i+1][0],river[i+1][1])-p).normalized().orthogonal()
		for x in [-15.0,15.0]:
			if land.surface_height(p+side*x)<level:open+=1
		for t in land.track:gap=minf(gap,p.distance_to(t))
	expect(rises==0 and shallowest>.3,"river falls all the way over %d m, shallowest %.2f m"%[river.size()*8,shallowest])
	expect(open<river.size()*.02,"banks hold the river: %d of %d edge points below the water"%[open,river.size()*2])
	expect(gap>40,"river stays %.0f m or more from the track"%gap)
	var joins=absf(river[0][2]-land.info.lakes[0].level)+absf(river[-1][2]-land.info.lakes[1].level)
	expect(joins<.1,"river meets both lakes level, off by %.2f m"%joins)
	for lake in land.info.lakes:
		var centre=Vector2(lake.centre[0],lake.centre[1]);var low=0;var n=lake.edge.size()
		for i in n:
			if land.surface_height(centre+Vector2.from_angle(i*TAU/n)*(float(lake.edge[i])*1.06+4.0))<lake.level:low+=1
		expect(low<=3,"lake at %.0f m held by its shore, %d of %d points open"%[lake.level,low,n])
	var drowned=0
	for item in plan.trees+plan.rocks:
		for i in range(0,river.size(),2):
			if item.p.distance_to(Vector2(river[i][0],river[i][1]))<9.0:drowned+=1;break
	expect(drowned==0,"no trees or boulders stand in the river, %d"%drowned)
	# Grass: grown from position alone, off the track and out of the water.
	var grass=preload("res://world/valley_grass.gd").new();grass.setup(null,land);var clumps=0;var bad=0;var slowest=0.0
	for i in range(100,200,5):
		var cell=Vector2i((land.track[i]/grass.CELL).floor());var start=Time.get_ticks_usec();var made=grass.clumps(cell)
		slowest=maxf(slowest,(Time.get_ticks_usec()-start)/1000.0);clumps+=made.size()
		for item in made:
			var q=Vector2(item[0].x,item[0].z)
			for t in range(i-4,i+4):
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q,land.track[t],land.track[t+1]))<3.0:bad+=1
			for w in range(0,river.size(),1):
				if q.distance_to(Vector2(river[w][0],river[w][1]))<5.0:bad+=1
		if i==100:expect(str(made)==str(grass.clumps(cell)),"grass grows the same every time")
	expect(clumps>300 and bad==0,"%d clumps in 20 cells along the track, %d misplaced, slowest cell %.1f ms"%[clumps,bad,slowest])
	grass.free()
	# Real tiles: cost, shared borders, cache separation and reuse.
	var middle=Vector2i((land.track[land.track.size()/2]/200).floor())
	var steep=Vector2i(195,40);var west=Vector2i(int(land.area.position.x/200),60)
	if dolomites:
		steep=Vector2i(127,-18);west.y=8
		# The tower's foot stands on level ground, clear of trees, water and road.
		var pad: Dictionary=land.info.pad;var uneven=0.0;var blocked=INF
		for x in range(-700,701,50):
			for z in range(-540,541,45):
				var p=Vector2(pad.arc,pad.lateral)+Vector2(x,z).rotated(-.3);uneven=maxf(uneven,absf(land.surface_height(p)-pad.level))
		for p in land.track:blocked=minf(blocked,p.distance_to(Vector2(pad.arc,pad.lateral)))
		expect(uneven<.1,"ground under the tower level within %.2f m"%uneven);expect(blocked>620,"road passes %.0f m from the tower's middle"%blocked)
	var tiles={}
	for key in [middle,middle+Vector2i(1,0),steep,steep+Vector2i(1,0),west,west-Vector2i(1,0)]:
		var start=Time.get_ticks_usec();tiles[key]=source.build_tile(key);var cached=tiles[key].cached
		print("TILE ",key," ms %.0f triangles %d cached %s"%[(Time.get_ticks_usec()-start)/1000.0,tiles[key].indices.size()/3,cached])
	for item in [[middle,"valley floor seam"],[steep,"cliff seam"],[west-Vector2i(1,0),"seam with home ground"]]:
		var key: Vector2i=item[0]
		compare(tiles[key],tiles[key+Vector2i(1,0)],(key.x+1)*200.0,item[1])
	expect(tiles[west].identity==land.identity and tiles[west-Vector2i(1,0)].identity==home.identity,"cache identities separate")
	var began=Time.get_ticks_usec();var again=source.build_tile(steep)
	expect(again.cached,"tile reloads from disk in %.0f ms"%((Time.get_ticks_usec()-began)/1000.0))
	# A crater goes through the ordinary edit path.
	var hit=land.track[land.track.size()/2];var key=Vector2i((hit/200).floor())
	var cut=preload("res://world/sdf_recipe.gd").feature("carve",Vector3(hit.x,source.surface_height(hit),hit.y));cut.radius=4.0
	var edited=preload("res://world/terrain_drive_edit_cache.gd").new().build(source,key,[cut]);var low=INF
	for i in edited.indices:
		var c=Frame.coordinates(edited.vertices[i])
		if Vector2(c.x,c.z).distance_to(hit)<1.5:low=minf(low,c.y)
	expect(absf(low-(cut.y-4))<1.0,"crater depth %.2f m"%(cut.y-low))
	print("VALLEY_RESULT failures ",failures);quit(0 if failures==0 else 1)
