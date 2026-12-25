extends SceneTree
## Golden test for the ground: coordinates, heights, seams and levels of detail
## of every streamed region. Compares with golden/terrain_meshes.json.
## `-- --write-golden` accepts the present numbers instead. Headless, about a
## minute. Writes tile caches, so it refuses the player's profile.
const Source=preload("res://world/wilderness_source.gd")
const Corridor=preload("res://world/corridor_terrain.gd")
const Valley=preload("res://world/valley_terrain.gd")
const Showcase=preload("res://world/showcase_height_source.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const Frame=preload("res://world/ring_frame.gd")
const Back=preload("res://world/terrain_drive_backdrop.gd")
const Slopes=preload("res://world/landscape_slopes.gd")
const GOLDEN="res://benchmarks/golden/terrain_meshes.json"
const N=26 # lattice points along a 200 m tile, 8 m apart
## Tiles in every kind of ground. Each is checked with its spinward neighbour.
const TILES={"home":Vector2i(0,0),"corridor to pass slope":Vector2i(91,36),"pass gap":Vector2i(124,50),"lake slope":Vector2i(140,64),"tower":Vector2i(125,0),"dolomites wall":Vector2i(127,-18),"corridor":Vector2i(65,48),"valley floor":Vector2i(184,48),"valley cliff":Vector2i(195,40)}
var failures=0
var found={}

func expect(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

## Heights of a triangle list on the tile's own 8 m lattice, the highest where
## triangles overlap.
func lattice(vertices: PackedVector3Array,indices: PackedInt32Array,key: Vector2i) -> PackedFloat32Array:
	var out=PackedFloat32Array();out.resize(N*N);out.fill(NAN)
	var flat=PackedVector3Array();flat.resize(vertices.size())
	for i in vertices.size():
		var c=Frame.coordinates(vertices[i]);flat[i]=Vector3((c.x-key.x*200.0)/8.0,c.y,(c.z-key.y*200.0)/8.0)
	for i in range(0,indices.size(),3):
		var a=flat[indices[i]];var b=flat[indices[i+1]];var c=flat[indices[i+2]]
		var area=(b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z)
		if absf(area)<1e-6:continue
		for z in range(maxi(ceili(minf(a.z,minf(b.z,c.z))-.002),0),mini(floori(maxf(a.z,maxf(b.z,c.z))+.002),N-1)+1):
			for x in range(maxi(ceili(minf(a.x,minf(b.x,c.x))-.002),0),mini(floori(maxf(a.x,maxf(b.x,c.x))+.002),N-1)+1):
				var v=((x-a.x)*(c.z-a.z)-(c.x-a.x)*(z-a.z))/area;var w=((b.x-a.x)*(z-a.z)-(x-a.x)*(b.z-a.z))/area
				if v<-.003 or w<-.003 or v+w>1.003:continue
				var h=a.y+(b.y-a.y)*v+(c.y-a.y)*w;var at=z*N+x
				if is_nan(out[at]) or h>out[at]:out[at]=h
	return out

## Lines along the tile's four sides, by vertex pair, with their length.
func border(vertices: PackedVector3Array,indices: PackedInt32Array,key: Vector2i) -> Dictionary:
	var out={};var near={}
	for i in vertices.size():
		var c=Frame.coordinates(vertices[i])-Vector3(key.x,0,key.y)*200.0
		near[i]=int(absf(c.x)<.05)|int(absf(c.x-200)<.05)<<1|int(absf(c.z)<.05)<<2|int(absf(c.z-200)<.05)<<3
	for i in range(0,indices.size(),3):
		for e in 3:
			var a=indices[i+e];var b=indices[i+(e+1)%3]
			if near[a]&near[b]:out[Vector2i(mini(a,b),maxi(a,b))]=vertices[a].distance_to(vertices[b])
	return out

## The same line between two other vertices that lie in the same spots.
func twin(vertices: PackedVector3Array,line: Vector2i,kept: Dictionary) -> bool:
	for other in kept:
		for ends in [other,Vector2i(other.y,other.x)]:
			if vertices[line.x].distance_to(vertices[ends.x])<.05 and vertices[line.y].distance_to(vertices[ends.y])<.05:return true
	return false

func worst(a: PackedFloat32Array,b: PackedFloat32Array) -> float:
	var result=0.0
	for i in a.size():result=maxf(result,INF if is_nan(a[i]) or is_nan(b[i]) else absf(a[i]-b[i]))
	return result

class Arena extends Node3D:
	var source;var tile_entries={};var ring_landing=true;var camera=Camera3D.new()

## The top surface: a landscape hides the tiles tucked under its rim.
func seen(source: RefCounted,p: Vector2) -> float:
	for site in source.landscapes:
		var h: float=site.surface_height(p)
		if is_finite(h):return h
	return source.surface_height(p)

## The distant ground drawn beyond the loaded tiles, against the ground you reach.
func distant(source: RefCounted):
	var arena=Arena.new();arena.source=source;var back=Back.new();back.arena=arena;back.arena_extent=0.0
	back._noise.noise_type=FastNoiseLite.TYPE_SIMPLEX;back._noise.fractal_octaves=4;back._noise.frequency=1.0/9000.0
	var began=Time.get_ticks_msec()
	back._load_dem();back._load_patches();back._mat=ShaderMaterial.new();var loaded=Time.get_ticks_msec();back._build_arena_band()
	print("DISTANT built in ",Time.get_ticks_msec()-loaded," ms, maps loaded in ",loaded-began)
	var places={"near home":Rect2(2000,2000,4000,4000),"at the nearest tower":Rect2(22500,-2500,5000,5000),"west of home":Rect2(-36000,-9000,9000,9000),
		"under the landscapes":Rect2(7800,7800,22400,4400),"under the valley":Rect2(34000,4200,8000,10600),"under the dolomites":Rect2(21000,-5200,8000,10400)}
	var off={};var peak={};var triangles=0
	for name in places:off[name]=[]
	for node in back.bands+[back.near_band]:
		var arrays=node.mesh.surface_get_arrays(0);var v=arrays[Mesh.ARRAY_VERTEX];var ix=arrays[Mesh.ARRAY_INDEX];var uv=arrays[Mesh.ARRAY_TEX_UV]
		triangles+=ix.size()/3
		for t in range(0,ix.size(),3):
			var a=uv[ix[t]];var b=uv[ix[t+1]];var c=uv[ix[t+2]];var middle=(a+b+c)/3;middle.x=back.canonical_arc(middle.x)
			if absf(middle.x)>45000 or absf(middle.y)>16000:continue
			for name in places:
				if not places[name].has_point(middle):continue
				var size=a.distance_to(b)
				var h=[0,1,2].map(func(k):return Frame.coordinates(v[ix[t+k]]).y)
				for w in [[.33,.33],[.1,.1],[.8,.1],[.1,.8],[.45,.45]]:
					var p=a+(b-a)*w[0]+(c-a)*w[1];p.x=back.canonical_arc(p.x)
					var gap: float=h[0]+(h[1]-h[0])*w[0]+(h[2]-h[0])*w[1]-seen(source,p)
					off[name].append(gap)
					if gap>peak.get(name,[-INF])[0]:peak[name]=[gap,p.round(),snappedf(size,1)]
	for name in places:
		var d=off[name];d.sort();found["distant ground "+name]={"triangles":d.size()/5,"typical_m":snappedf(d[d.size()/2],.1),"p5_m":snappedf(d[d.size()/20],.1),"p95_m":snappedf(d[int(d.size()*.95)],.1)}
		if name.begins_with("under"):expect(d[-1]<1.0,"distant ground stays %s, highest %.1f m at %s"%[name,d[-1],peak[name][1]])
	found["ring"]={"sections":back.bands.size(),"triangles":triangles}
	found["nearest tower foot above the ground, m"]=snappedf(back._far_terrain_h(25000,0)-30.0-source.surface_height(Vector2(25000,0)),.1)
	# Small maps: every place on the ring against its own full-size map.
	var worst_map="";var bad=0.0
	for i in back._patch_names.size():
		var r=back._patch_rects[i];var full=FileAccess.open("res://mocks/dem/"+back._patch_names[i]+".r16",FileAccess.READ);var meta=JSON.parse_string(FileAccess.get_file_as_string("res://mocks/dem/"+back._patch_names[i]+".json"))
		var error=[]
		for k in 300:
			var u=fposmod(k*.61803,1.0)*.9+.05;var w=fposmod(k*.41421,1.0)*.5+.25;var x=int(u*meta.w);var y=int(w*meta.h)
			full.seek((y*int(meta.w)+x)*2)
			error.append(absf(back._patch_height(i,r.x+((x+.5)/meta.w-.5)*2*r.z,r.y+(.5-(y+.5)/meta.h)*2*r.w)-back._patch_offset[i]-full.get_16()/float(meta.get("h_scale",16))))
		error.sort()
		if error[150]>bad:bad=error[150];worst_map=back._patch_names[i]
	found["small maps, worst typical error, m"]=[worst_map,snappedf(bad,.1)]
	expect(bad<15.0,"every small map lies on its full map, worst %s typically %.1f m off"%[worst_map,bad])
	back.free();arena.camera.free();arena.free()

func coordinates():
	# Meshes are stored in 32-bit metres from the home origin. How much is lost?
	Ring.reset_origin()
	for km in [0.0,25.0,48.0,150.0,750.0]:
		var bad=0.0
		for i in 200:
			var arc=km*1000.0+i*8.0;var height=100.0+i*.37;var lateral=i*4.0
			bad=maxf(bad,absf(Frame.coordinates(Frame.position(arc,height,lateral)).y-height))
		found["height lost %d km from home, mm"%km]=snappedf(bad*1000.0,.1)

func _initialize():
	create_timer(170).timeout.connect(func():printerr("timeout");quit(2))
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	coordinates()
	var source=Source.new();source.curve_to_ring=true
	if not source.initialize():quit(1);return
	var sites=[]
	for info in JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json")).slice(0,4):
		var node=load("res://assets/showcases/"+info.id+".scn").instantiate();var site=Showcase.new()
		if not site.load_site(info,node):printerr("no landscape ",info.id);quit(1);return
		sites.append(site);node.free()
	var corridor=Corridor.new();var valley=Valley.new()
	var dolomites=preload("res://world/region_terrain.gd").new();dolomites.folder="res://assets/terrain/dolomites/"
	if not corridor.configure(source,sites[0],sites[1]) or not valley.configure(source) or not dolomites.configure(source):quit(1);return
	var slopes=Slopes.new()
	if not slopes.configure_sites(source,sites.slice(1)):printerr("no slopes");quit(1);return
	source.landscapes.assign(sites);source.attach(slopes);source.attach(corridor);source.attach(valley);source.attach(dolomites)
	for name in TILES:
		var key: Vector2i=TILES[name];var data=source.build_tile(key);var next=source.build_tile(key+Vector2i(1,0))
		var full=lattice(data.vertices,data.indices,key);var beside=lattice(next.vertices,next.indices,key+Vector2i(1,0))
		var owner=source.region_at(key);var truth=PackedFloat32Array();truth.resize(N*N)
		for z in N:
			for x in N:truth[z*N+x]=(owner if owner else source.home).surface_height(Vector2(key.x*200+x*8,key.y*200+z*8))
		# The home tile holds the demo's own bridge and hill, which are not ground.
		if name!="home":expect(worst(full,truth)<.02,"%s: mesh stands on its height source, worst %.3f m"%[name,worst(full,truth)])
		var step=0.0
		for z in N:step=maxf(step,absf(full[z*N+N-1]-beside[z*N]))
		expect(step<.02,"%s: no step to the next tile, worst %.3f m"%[name,step])
		var levels=[];var held=true;var rim=border(data.vertices,data.indices,key)
		var sizes=data.render_lods.keys();sizes.sort()
		for size in sizes:
			var coarse=lattice(data.vertices,data.render_lods[size],key)
			# Folded slopes may overlap at the edge, but its line must stay whole.
			var kept=border(data.vertices,data.render_lods[size],key)
			for line in rim:
				if rim[line]>.5 and not kept.has(line) and not twin(data.vertices,line,kept):held=false
			levels.append({"triangles":data.render_lods[size].size()/3,"declared_m":snappedf(size,.01),"off_m":snappedf(worst(full,coarse),.01)})
		expect(held,"%s: all %d simpler levels keep the tile's edge"%[name,levels.size()])
		found[name]={"triangles":data.indices.size()/3,"levels":levels}
	# The valley's own distant mesh against the ground it stands in for.
	var off=[];var above=0.0;var cells=5
	for z in range(0,valley.rows-cells,7):
		for x in range(0,valley.columns-cells,7):
			var bx=x-x%cells;var bz=z-z%cells;var u=float(x%cells)/cells;var v=float(z%cells)/cells
			var a=valley.stored(bx,bz);var b=valley.stored(bx+cells,bz);var c=valley.stored(bx,bz+cells);var d=valley.stored(bx+cells,bz+cells)
			# Same diagonal as make_far_view.
			var h=(a+(b-a)*u+(c-a)*v if u+v<=1.0 else d+(c-d)*(1.0-u)+(b-d)*(1.0-v))-1.0
			off.append(absf(h-valley.stored(x,z)));above=maxf(above,h-valley.stored(x,z))
	off.sort()
	found["valley distant mesh"]={"typical_m":snappedf(off[off.size()/2],.1),"p95_m":snappedf(off[int(off.size()*.95)],.1),"worst_above_m":snappedf(above,.1)}
	# Ground that has been dug or raised loses its simpler levels.
	var spot=valley.track[valley.track.size()/2];var key=Vector2i((spot/200).floor())
	var cut=preload("res://world/sdf_recipe.gd").feature("carve",Vector3(spot.x,source.surface_height(spot),spot.y));cut.radius=4.0
	var edited=preload("res://world/terrain_drive_edit_cache.gd").new().build(source,key,[cut])
	found["valley crater"]={"triangles":edited.indices.size()/3,"levels":edited.render_lods.size()}
	distant(source)
	compare()
	print("TERRAIN_MESHES failures=",failures);quit(int(failures>0))

func compare():
	var text=JSON.stringify(found,"  ",true)
	if "--write-golden" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://benchmarks/golden"))
		var file=FileAccess.open(GOLDEN,FileAccess.WRITE);file.store_string(text+"\n");file.close();print("golden written\n",text);return
	var golden=JSON.parse_string(FileAccess.get_file_as_string(GOLDEN));var now=JSON.parse_string(text)
	if not golden is Dictionary:expect(false,"golden numbers are missing");return
	for name in golden:expect(now.get(name)==golden[name],"%s matches the golden numbers%s"%[name,"" if now.get(name)==golden[name] else "\n  was %s\n  now %s"%[golden[name],now.get(name)]])
