extends SceneTree
## Headless. Reports seams, preserved shape, slopes and cost for one case.
## godot --headless --path tools/terrain-lab --script res://check.gd -- --dem=<folder> --case=corridor
const Cases = preload("res://cases.gd")
const Dem = preload("res://dem_window.gd")
var failures := 0
func expect(ok: bool, text: String) -> void:
	print("PASS " if ok else "FAIL ",text)
	if not ok: failures += 1
func _initialize() -> void:
	var id := Cases.option("case","corridor")
	var info: Dictionary = Cases.CASES[id]
	var Detail := Cases.detail()
	var region: Dictionary = Detail.REGIONS[info.region]
	expect(Detail.valid(region),"cells divide the ring circumference")
	var dem := Dem.new()
	if not dem.open(Cases.option("dem"),info.dem,info.at,Cases.HALF):
		print("FAIL elevation source");quit(1);return
	# Ring wrap: the same place reached from either side of arc zero.
	var worst := 0.0
	var step_worst := 0.0
	var g := Vector2(.3,.4)
	for i in 400:
		var lat := i*7.3-1400.0
		worst = maxf(worst,absf(Detail.sample(3000000.0+i*.5,lat,g,region).x-Detail.sample(i*.5,lat,g,region).x))
		step_worst = maxf(step_worst,absf(Detail.sample(-.005,lat,g,region).x-Detail.sample(.005,lat,g,region).x))
	expect(worst==0.0 and step_worst<.05,"ring wrap identical=%s, 1 cm step=%.4f m" % [worst==0.0,step_worst])
	# Continuity everywhere: 1 cm apart must never jump, including cell edges.
	step_worst = 0.0
	for i in 3000:
		var p := Vector2(-1000.0+fmod(i*61.803,2000.0),-1000.0+fmod(i*38.196,2000.0))
		if i%3==0: p.x = roundf(p.x/25.0)*25.0-info.at.x+floorf(info.at.x/25.0)*25.0-.005
		var a := total(Detail,dem,info,region,p)
		var b := total(Detail,dem,info,region,p+Vector2(.01,0))
		step_worst = maxf(step_worst,absf(a-b))
	expect(step_worst<.08,"largest 1 cm step %.4f m" % step_worst)
	# Cost of one 200 m tile, as the current streamer would request it.
	for spacing in [8.0,4.0]:
		var count := int(200/spacing)+1
		var clock := Time.get_ticks_usec()
		for z in count:
			for x in count: total(Detail,dem,info,region,Vector2(x,z)*spacing)
		print("COST ",spacing," m tile, ",count*count," samples, ",snappedf((Time.get_ticks_usec()-clock)/1000.0,.1)," ms on one thread")
	# Shape and slopes on a 4 m grid.
	var n := 401
	var before := PackedFloat32Array();before.resize(n*n)
	var after := before.duplicate()
	for z in n:
		for x in n:
			var p := Vector2(x-200,z-200)*4.0
			before[z*n+x] = dem.bilinear(p)
			after[z*n+x] = total(Detail,dem,info,region,p)
	# Average over 200 m squares: the coarse shape should survive.
	var drift := 0.0;var drift_max := 0.0;var squares := 0
	for bz in 8:
		for bx in 8:
			var difference := 0.0
			for z in 50:
				for x in 50:
					var k := (bz*50+z)*n+bx*50+x
					difference += after[k]-before[k]
			difference = absf(difference/2500.0);drift += difference;drift_max = maxf(drift_max,difference);squares += 1
	var low := INF;var high := -INF
	for h in before: low = minf(low,h);high = maxf(high,h)
	print("SHAPE relief %.0f m, mean change over 200 m squares %.2f m, worst %.2f m" % [high-low,drift/squares,drift_max])
	expect(drift_max<maxf(2.0,(high-low)*.03),"200 m averages preserved within 3% of relief (2 m floor)")
	for pair in [["before",before],["after",after]]:
		var h: PackedFloat32Array = pair[1]
		var bins := [0,0,0,0];var rough := 0.0
		for z in range(1,n-1):
			for x in range(1,n-1):
				var k := z*n+x
				var degrees := rad_to_deg(atan(Vector2(h[k+1]-h[k-1],h[k+n]-h[k-n]).length()/8.0))
				bins[0 if degrees<10 else (1 if degrees<25 else (2 if degrees<35 else 3))] += 1
				rough += absf(h[k+1]+h[k-1]+h[k+n]+h[k-n]-4.0*h[k])
		var all := float((n-2)*(n-2))
		print("SLOPES %-6s <10deg %.1f%%  10-25 %.1f%%  25-35 %.1f%%  >35 %.1f%%  4 m curvature %.3f" % [pair[0],bins[0]*100/all,bins[1]*100/all,bins[2]*100/all,bins[3]*100/all,rough/all])
	print("CHECK_DONE ",id," failures=",failures)
	quit(1 if failures else 0)
func total(Detail: GDScript, dem: RefCounted, info: Dictionary, region: Dictionary, p: Vector2) -> float:
	var s: Vector3 = dem.smooth(p)
	return s.x+Detail.sample(info.at.x+p.x,info.at.y+p.y,Vector2(s.y,s.z),region).x
