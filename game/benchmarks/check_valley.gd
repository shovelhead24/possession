extends SceneTree
## Headless Tatra valley check: borders, seams, track, scenery and tile cost.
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
	for z in one:bad=maxf(bad,absf(one[z]-two[z]) if two.has(z) else 99.0)
	expect(one.size()>20 and bad<.05,"%s, %d points worst %.3f m"%[label,one.size(),bad])

func _initialize():
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	var home=Home.new();home.curve_to_ring=true
	var source=Source.new();source.curve_to_ring=true
	if not home.initialize() or not source.initialize():quit(1);return
	var land=Terrain.new()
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
			if absf(item.p.y-land.track[i].y)<60:near=minf(near,item.p.distance_to(Geometry2D.get_closest_point_to_segment(item.p,land.track[i-1],land.track[i]))-item.get("radius",.4))
	expect(near>6.0 and outside==0,"%d trees and %d boulders, nearest %.1f m from the track"%[plan.trees.size(),plan.rocks.size(),near])
	# Real tiles: cost, shared borders, cache separation and reuse.
	var middle=Vector2i((land.track[land.track.size()/2]/200).floor())
	var steep=Vector2i(195,40);var west=Vector2i(int(land.area.position.x/200),60)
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
