extends SceneTree
## Headless check of planned corridor cover. Loads landscapes, writes nothing.
const Source=preload("res://world/wilderness_source.gd")
const Show=preload("res://world/showcase_height_source.gd")
const Terrain=preload("res://world/corridor_terrain.gd")
const Plan=preload("res://world/corridor_scenery_plan.gd")
const Scenery=preload("res://world/corridor_scenery.gd")
var failures=0
func expect(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize():
	var source=Source.new();source.curve_to_ring=true
	if not source.initialize():quit(1);return
	var landscapes=[]
	for info in JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json")).slice(0,2):
		var node=load("res://assets/showcases/"+info.id+".scn").instantiate();var show=Show.new()
		if not show.load_site(info,node):quit(1);return
		node.free();landscapes.append(show)
	var land=Terrain.new();land.configure(source,landscapes[0],landscapes[1])
	var began=Time.get_ticks_msec();var plan=Plan.new();plan.build(land)
	print("PLAN trees ",plan.trees.size()," rocks ",plan.rocks.size()," ms ",Time.get_ticks_msec()-began)
	var again=Plan.new();again.build(land)
	expect(again.trees==plan.trees and again.rocks==plan.rocks,"same plan every time")
	expect(plan.trees.size()>600 and plan.trees.size()<3000 and plan.rocks.size()>150 and plan.rocks.size()<600,"counts within budget")
	# Nothing solid may reach a driving line. Measured to the lines themselves.
	var closest=INF;var outside=0
	for side in [1.0,-1.0]:
		for i in 1157:
			var p=Terrain.route(i/1156.0,side)
			for r in plan.rocks:closest=minf(closest,p.distance_to(r.p)-r.radius)
			if i%4==0:
				for t in plan.trees:closest=minf(closest,p.distance_to(t.p)-t.scale*.18)
	expect(closest>6.0,"driving lines clear, closest %.1f m"%closest)
	for item in plan.trees+plan.rocks:
		if not land.gap.has_point(item.p):outside+=1
	expect(outside==0,"nothing stands on the saved landscapes")
	# Cover: how far from each route to a rock a soldier can hide behind.
	var results=[]
	for side in [-1.0,1.0]:
		var worst=0.0;var total=0.0;var count=0
		for i in range(8,93):
			var p=Terrain.route(i/100.0,side);var near=INF
			for r in plan.rocks:
				if r.radius>=1.3:near=minf(near,p.distance_to(r.p)-r.radius)
			worst=maxf(worst,near);total+=near;count+=1
		results.append([total/count,worst]);print("COVER ","gully" if side<0 else "ridge"," average %.0f m worst %.0f m"%[total/count,worst])
	expect(results[0][1]<30 and results[1][0]>3*results[0][0],"gully has cover throughout and the ridge does not")
	var overlap=0
	for i in plan.rocks.size():
		for t in plan.trees:
			if t.p.distance_to(plan.rocks[i].p)<plan.rocks[i].radius+.5:overlap+=1
	expect(overlap==0,"no tree grows through a rock")
	for i in 4:
		var shape=Scenery.boulder(i);var box: AABB=shape.near.get_aabb()
		var a=shape.near.surface_get_arrays(0);var out=0
		for v in a[Mesh.ARRAY_VERTEX].size():
			if a[Mesh.ARRAY_NORMAL][v].dot(a[Mesh.ARRAY_VERTEX][v])>0:out+=1
		expect(out==a[Mesh.ARRAY_VERTEX].size() and shape.hull.size()>=30,"boulder %d faces outward, %d triangles, size %s"%[i,a[Mesh.ARRAY_INDEX].size()/3,box.size])
	print("SCENERY_RESULT failures ",failures);quit(0 if failures==0 else 1)
