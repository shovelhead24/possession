extends SceneTree
## Headless check of the boulder groups in the landscapes. Writes nothing.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Show=preload("res://world/showcase_height_source.gd")
const Plan=preload("res://world/landscape_boulder_plan.gd")
## Squad homes in the player's layout on 23 December 2026.
const HOMES=[Vector2(10106,9301),Vector2(10135,9241),Vector2(10062,9205),Vector2(10569,9502),Vector2(11243,9434),Vector2(11302,9327),Vector2(11404,9438),Vector2(11410,9429),Vector2(11336,9427),Vector2(11310,9460),Vector2(16471,10112),Vector2(16519,10309),Vector2(16460,9903)]
var failures=0
func expect(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize():
	Ring.reset_origin();var all=[];var closest=INF;var steep=0.0;var low=INF;var same=true;var gap=INF
	for info in JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json")).slice(0,2):
		var node=load("res://assets/showcases/"+info.id+".scn").instantiate();var show=Show.new()
		if not show.load_site(info,node):quit(1);return
		for area in Plan.AREAS:
			if area.site!=info.id:continue
			var solids=Plan.solids_near(node,info,area,Ring);var rocks=Plan.build(area,show,solids)
			same=same and rocks==Plan.build(area,show,solids)
			for rock in rocks:
				for other in solids:closest=minf(closest,rock.p.distance_to(other[0])-other[1]-rock.radius)
				steep=maxf(steep,Plan.slope(show,rock.p));low=minf(low,show.surface_height(rock.p)-info.base)
				for other in all:gap=minf(gap,rock.p.distance_to(other.p)-(rock.radius+other.radius)*.8)
			all.append_array(rocks)
			print("AREA ",area.p," solids there ",solids.size()," rocks ",rocks.size())
		node.free()
	expect(same,"same plan every time")
	expect(all.size()>100 and all.size()<450,"%d rocks, within budget"%all.size())
	expect(closest>.5,"clear of trees and baked rocks by %.1f m"%closest)
	expect(gap>-.01,"areas do not overlap")
	expect(steep<=Plan.MAX_SLOPE and low>=Plan.DRY,"gentle dry ground, steepest %.2f"%steep)
	var supply=[]
	for home in HOMES:supply.append(all.filter(func(r):return r.radius>=1.3 and r.p.distance_to(home)<37).size())
	expect(supply.min()>=2,"usable rocks within 37 m of each squad %s"%[supply])
	print("BOULDER_RESULT failures ",failures);quit(0 if failures==0 else 1)
