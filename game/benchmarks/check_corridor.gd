extends SceneTree
## Headless corridor geometry check. Needs only the home DEM and landscapes.
## Writes tile caches, so run it with a separate profile (see validation.md).
const Source=preload("res://world/wilderness_source.gd")
const Home=preload("res://world/terrain_baseline_source.gd")
const Show=preload("res://world/showcase_height_source.gd")
const Terrain=preload("res://world/corridor_terrain.gd")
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

func _initialize():
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	var home=Home.new();home.curve_to_ring=true
	var source=Source.new();source.curve_to_ring=true
	if not home.initialize() or not source.initialize():quit(1);return
	var landscapes=[]
	for info in JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json")).slice(0,2):
		var node=load("res://assets/showcases/"+info.id+".scn").instantiate();var show=Show.new()
		if not show.load_site(info,node):quit(1);return
		node.free();landscapes.append(show)
	var land=Terrain.new()
	expect(land.configure(source,landscapes[0],landscapes[1]),"configures on the 200 m tile grid")
	source.attach(land)
	expect(source.identity==home.identity and source.base_hash==home.base_hash,"save and home cache identities unchanged")
	# Borders with both landscapes and with home ground.
	var worst=0.0
	for show in landscapes:
		var lo=Vector2(show.site.arc-2400,show.site.lateral-2400)
		for i in 601:
			for p in [lo+Vector2(i*8,0),lo+Vector2(i*8,4800),lo+Vector2(0,i*8),lo+Vector2(4800,i*8)]:
				worst=maxf(worst,absf(land.surface_height(p)-show.surface_height(p)))
	expect(worst<.01,"landscape borders meet, worst %.4f m"%worst)
	worst=0.0
	var outer=land.hull.grow(land.APRON)
	for i in range(0,int(outer.size.x)+1,8):
		for z in [outer.position.y,outer.end.y]:worst=maxf(worst,absf(land.surface_height(Vector2(outer.position.x+i,z))-home.surface_height(Vector2(outer.position.x+i,z))))
	for i in range(0,int(outer.size.y)+1,8):
		for x in [outer.position.x,outer.end.x]:worst=maxf(worst,absf(land.surface_height(Vector2(x,outer.position.y+i))-home.surface_height(Vector2(x,outer.position.y+i))))
	expect(worst<.01,"home borders meet, worst %.4f m"%worst)
	# Steepness on the 8 m ground lattice, and short-range smoothness.
	for area in [["gap",land.gap,8],["apron",outer,40]]:
		var counts=[0,0,0];var total=0;var steepest=0.0;var where=Vector2.ZERO
		for z in range(int(area[1].position.y),int(area[1].end.y),area[2]):
			for x in range(int(area[1].position.x),int(area[1].end.x),area[2]):
				var p=Vector2(x,z)
				# The autumn landscape is baked with a 155 m step in this corner.
				if x<8400 and z<8400:continue
				if area[0]=="apron" and land.hull.has_point(p):continue
				var h=land.surface_height(p)
				var angle=rad_to_deg(atan(Vector2(land.surface_height(p+Vector2(8,0))-h,land.surface_height(p+Vector2(0,8))-h).length()/8))
				total+=1
				if angle>steepest:steepest=angle;where=p
				if angle>15:counts[0]+=1
				if angle>25:counts[1]+=1
				if angle>35:counts[2]+=1
		print("SLOPE ",area[0]," over15 %.1f%% over25 %.2f%% over35 %.2f%% steepest %.1f at %s"%[100.0*counts[0]/total,100.0*counts[1]/total,100.0*counts[2]/total,steepest,where])
		expect(steepest<35.0,area[0]+" has no ground over 35 degrees")
	worst=0.0
	var rng=RandomNumberGenerator.new();rng.seed=5
	for i in 20000:
		var p=Vector2(rng.randf_range(outer.position.x,outer.end.x),rng.randf_range(outer.position.y,outer.end.y))
		if land.hull.has_point(p) and not land.gap.has_point(p) or p.x<8400 and p.y<8400:continue
		worst=maxf(worst,absf(land.surface_height(p+Vector2(.01,.01))-land.surface_height(p)))
	expect(worst<.02,"no steps, worst %.4f m across 14 mm"%worst)
	# Travel lines: climb along the route, and what each one offers.
	for side in [1.0,-1.0]:
		var line="";var climb=0.0;var tilt=0.0;var before=Terrain.route(0,side);var worst_at=0.0
		for i in range(1,117):
			var p=Terrain.route(i/116.0,side)
			var rise=(land.surface_height(p)-land.surface_height(before))/p.distance_to(before)
			climb=maxf(climb,rad_to_deg(atan(absf(rise))))
			var n=(p-before).orthogonal().normalized()*4
			var lean=rad_to_deg(atan(absf(land.surface_height(p+n)-land.surface_height(p-n))/8))
			if lean>tilt:tilt=lean;worst_at=i/116.0
			if i%8==0:line+=" %.0f"%land.surface_height(p)
			before=p
		print("ROUTE ","ridge" if side>0 else "gully"," max climb %.1f max side tilt %.1f at %.2f heights%s"%[climb,tilt,worst_at,line])
		expect(climb<20 and tilt<22,"route is driveable")
	worst=0.0
	for key in [Vector2i(64,42),Vector2i(64,36)]:
		var tile=preload("res://world/corridor_tile.gd").new();tile.prepare(land,key)
		for i in 26:
			var p=Vector2(key*200)+Vector2(i,25-i)*8;worst=maxf(worst,absf(tile.surface_height(p)-land.surface_height(p)))
	expect(worst<.001,"tile lattice equals the height source, worst %.5f m"%worst)
	# Real tiles: shared borders, cost, cache separation and reuse.
	var tiles={}
	for key in [Vector2i(63,42),Vector2i(64,42),Vector2i(61,42),Vector2i(62,42),Vector2i(60,42),Vector2i(64,36),Vector2i(65,45)]:
		var start=Time.get_ticks_usec();tiles[key]=source.build_tile(key)
		print("TILE ",key," ms %.0f triangles %d cached %s"%[(Time.get_ticks_usec()-start)/1000.0,tiles[key].indices.size()/3,tiles[key].cached])
	for pair in [[Vector2i(63,42),Vector2i(64,42)],[Vector2i(61,42),Vector2i(62,42)]]:
		var a=border(tiles[pair[0]],pair[1].x*200.0);var b=border(tiles[pair[1]],pair[1].x*200.0);var bad=0.0
		for z in a:bad=maxf(bad,absf(a[z]-b[z]) if b.has(z) else 99.0)
		expect(a.size()>20 and bad<.05,"tile border %s matches, %d points worst %.3f m"%[pair,a.size(),bad])
	expect(tiles[Vector2i(60,42)].identity==home.identity and tiles[Vector2i(62,42)].identity==land.identity,"cache identities separate")
	expect(tiles[Vector2i(60,42)].vertices==home.build_tile(Vector2i(60,42)).vertices,"tile outside the corridor is unchanged")
	expect(source.build_tile(Vector2i(62,42)).cached,"corridor tile reloads from disk")
	# A crater goes through the ordinary edit path.
	var hit=Terrain.route(.4,-1.0);var key=Vector2i((hit/200).floor())
	var cut=preload("res://world/sdf_recipe.gd").feature("carve",Vector3(hit.x,source.surface_height(hit),hit.y));cut.radius=4.0
	var edited=preload("res://world/terrain_drive_edit_cache.gd").new().build(source,key,[cut])
	var low=INF
	for i in edited.indices:
		var c=Frame.coordinates(edited.vertices[i])
		if Vector2(c.x,c.z).distance_to(hit)<1.5:low=minf(low,c.y)
	expect(absf(low-(cut.y-4))<1.0,"crater depth %.2f m"%(cut.y-low))
	print("CORRIDOR_RESULT failures ",failures);quit(0 if failures==0 else 1)
