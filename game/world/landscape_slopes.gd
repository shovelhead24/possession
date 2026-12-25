extends "res://world/corridor_terrain.gd"
## Ground between and around the landscapes east of the corridor: the pass and
## the lake. Continues the corridor's slope from the alpine landscape's far edge.
## Same tiles, cache rules and shapes; no travel routes. The corridor's own file
## stays untouched because its hash names the corridor's cached tiles.
## sites[0] is the alpine landscape, which the corridor already owns.
var start := 0.0
var gaps: Array[Rect2] = []

func configure_sites(home: RefCounted, next_sites: Array) -> bool:
	elevation=home.elevation;metadata=home.metadata;base_hash=home.base_hash
	centre_height=home.centre_height;curve_to_ring=home.curve_to_ring;features=[]
	sites=next_sites;hull=Rect2();gaps.clear();edges.clear()
	var signature: String=home.identity
	for i in sites.size():
		var square := footprint(sites[i])
		for value in [square.position.x,square.position.y]:
			if not is_zero_approx(fposmod(value,TILE)): return false
		signature+=sites[i].base_hash
		if i==0: hull=square;start=square.end.x;continue
		if square.position.y!=hull.position.y or square.position.x<=hull.end.x: return false
		gaps.append(Rect2(hull.end.x,hull.position.y,square.position.x-hull.end.x,EDGE*2))
		for side in [[sites[i-1],hull.end.x],[sites[i],square.position.x]]:
			var line := PackedFloat32Array()
			for z in 193: line.append(side[0].surface_height(Vector2(side[1],hull.position.y+z*25.0)))
			for h in line:
				if not is_finite(h): return false
			edges.append(line)
		hull=hull.merge(square)
	gap=gaps[0]
	detail_region=Detail.REGIONS.upland.duplicate();detail_region.octaves=3
	for script in ["landscape_slopes","corridor_terrain","corridor_tile","landform_detail","showcase_height_source","ring_frame"]:
		signature+=FileAccess.get_sha256("res://world/"+script+".gd")
	identity=signature.sha256_text()
	return true

func footprint(site: RefCounted) -> Rect2:
	return Rect2(float(site.site.arc)-EDGE,float(site.site.lateral)-EDGE,EDGE*2,EDGE*2)

func owns(key: Vector2i) -> bool:
	var tile := Rect2(Vector2(key)*TILE,Vector2.ONE*TILE)
	if tile.position.x<start or not hull.grow(APRON).encloses(tile): return false
	for site in sites:
		if footprint(site).grow(-TILE).encloses(tile): return false
	return true

func home_height(p: Vector2) -> float:
	return dem_height(p.x,p.y)-centre_height

## Height on the outline or in a gap. `p` lies inside the hull.
func rim_height(p: Vector2) -> float:
	for i in gaps.size():
		if p.x>=gaps[i].position.x and p.x<=gaps[i].end.x:
			return lerpf(edge_height(i*2,p.y),edge_height(i*2+1,p.y),(p.x-gaps[i].position.x)/gaps[i].size.x)
	for site in sites:
		if p.x<=footprint(site).end.x: return site.surface_height(p)
	return NAN

func in_gap(p: Vector2) -> bool:
	if p.y<hull.position.y or p.y>hull.end.y: return false
	for area in gaps:
		if p.x>=area.position.x and p.x<=area.end.x: return true
	return false

func broad_height(p: Vector2) -> float:
	if in_gap(p): return rim_height(p)
	var near := p.clamp(hull.position,hull.end)
	var out := p.distance_to(near)
	if out<=0.0:
		for site in sites:
			var square := footprint(site)
			if p.x>square.end.x: continue
			return site.surface_height(p)-maxf(EDGE-maxf(absf(p.x-float(site.site.arc)),absf(p.y-float(site.site.lateral))),0.0)*RIM_FALL
	if out>=APRON: return home_height(p)
	var top := rim_height(near)*2.0
	for offset in [0.25,0.5]:
		var w: float=out*offset
		for step in [Vector2(w,0),Vector2(-w,0),Vector2(0,w),Vector2(0,-w)]:
			var at: Vector2=(p+step).clamp(hull.position,hull.end)
			# The corridor's average stops at the shared line, so this one starts there.
			at.x=minf(at.x,start+maxf(p.x-start,0.0)*2.0)
			top+=rim_height(at)
	return lerpf(top/10.0,home_height(p),smoothstep(0.0,APRON,out))

func detail_weight(p: Vector2) -> float:
	var out := p.distance_to(p.clamp(hull.position,hull.end))
	if out>0.0: return smoothstep(0.0,150.0,out)*smoothstep(APRON,APRON-250.0,out)
	for area in gaps:
		if area.has_point(p): return GAP_DETAIL*smoothstep(0.0,150.0,minf(minf(p.x-area.position.x,area.end.x-p.x),minf(p.y-area.position.y,area.end.y-p.y)))
	return 0.0
