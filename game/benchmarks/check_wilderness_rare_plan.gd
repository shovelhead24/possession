extends SceneTree
const Plan=preload("res://world/wilderness_rare_tree_plan.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
var output=""
var failed=false
func _initialize():
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--rare-output="):output=argument.trim_prefix("--rare-output=")
	create_timer(180).timeout.connect(func():push_error("RARE_PLAN_TIMEOUT");quit(1));run.call_deferred()
func check(ok: bool,message: String):
	if not ok:failed=true;push_error(message)
func run():
	var planner=Plan.new();var points: Array[Vector2]=[];var regions={};var records=[];var site_counts=[]
	var sites=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"));Ring.reset_origin()
	for site_index in sites.size():
		var site: Dictionary=sites[site_index];var node=load("res://assets/showcases/"+site.id+".scn").instantiate()
		await process_frame;RenderingServer.force_draw(false)
		var start=points.size();var origin=Ring.point(site.arc,site.base,site.lateral)
		for child in node.get_children():
			if not child is MultiMeshInstance3D or child.multimesh.mesh.get_aabb().size.y<=5:continue
			for i in child.multimesh.instance_count:
				var pose: Transform3D=child.transform*child.multimesh.get_instance_transform(i)
				var ring_point=Ring.coordinates(origin+pose.origin);var point=Vector2(ring_point.x,ring_point.z)
				points.append(point);regions[planner.key_for(point)]=site_index;records.append({"x":point.x,"z":point.y,"site":site_index,"height":pose.basis.y.length()*10})
		site_counts.append(points.size()-start);node.free()
	check(points.size()==11978,"Source tree population did not load")
	var painted: Variant = {}
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--tree-paint-file="):
			var paint_file := String(argument).trim_prefix("--tree-paint-file=")
			painted = JSON.parse_string(FileAccess.get_file_as_string(paint_file))
			check(painted is Dictionary and painted.has("trees"), "Could not read the supplied tree fixture")
	var painted_count=painted.trees.size() if painted is Dictionary and painted.has("trees") else 0
	var quota=roundi((points.size()+painted_count)*.045)
	var started=Time.get_ticks_msec();var first=planner.build(points,0x4f444454,float(quota)/points.size(),regions)
	var elapsed=Time.get_ticks_msec()-started
	check(planner.report.complete,"Spacing search could not satisfy the requested overall quota")
	var initial_report=planner.report.duplicate(true);var reversed: Array[Vector2]=points.duplicate();reversed.reverse()
	var second=planner.build(reversed,0x4f444454,float(quota)/points.size(),regions)
	check(first==second,"Reordering source trees changed rare assignments")
	var keys=first.keys();var minima={"any":INF,"family":INF,"shape":INF}
	for i in keys.size():
		for j in range(i+1,keys.size()):
			var distance=sqrt(planner.distance_squared(keys[i],keys[j]));minima.any=minf(minima.any,distance)
			if (int(first[keys[i]])-10)/3==(int(first[keys[j]])-10)/3:minima.family=minf(minima.family,distance)
			if first[keys[i]]==first[keys[j]]:minima.shape=minf(minima.shape,distance)
	check(minima.any>=Plan.ANY_DISTANCE and minima.family>=Plan.FAMILY_DISTANCE and minima.shape>=Plan.VARIANT_DISTANCE,"A rare spacing rule was violated")
	check(initial_report.region_counts==initial_report.region_targets,"Rare proportions were not preserved per site")
	check(planner.distance_squared(planner.key_for(Vector2(-1499999,0)),planner.key_for(Vector2(1499999,0)))==4,"Ring seam distance is wrong")
	var report={"pass":not failed,"natural_count":points.size(),"painted_count":painted_count,"overall_count":points.size()+painted_count,"quota":quota,"overall_rate":float(first.size())/(points.size()+painted_count),"site_counts":site_counts,"planner":initial_report,"minimum_distances":minima,"planner_ms":elapsed}
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output);FileAccess.open(output.path_join("rare-plan.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "));FileAccess.open(output.path_join("source-points.json"),FileAccess.WRITE).store_string(JSON.stringify(records))
	print("WILDERNESS_RARE_PLAN ",JSON.stringify(report));quit(1 if failed else 0)
