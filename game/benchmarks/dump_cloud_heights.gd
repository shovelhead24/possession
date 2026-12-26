extends SceneTree
## Writes the height of all ground under the low clouds, in rows along the wind,
## for tools/terrain-lab/cloud_flow.py. Run with a separate profile:
## --script res://benchmarks/dump_cloud_heights.gd -- <output file>
const Show=preload("res://world/showcase_height_source.gd")
const Valley=preload("res://world/valley_terrain.gd")
const STEP=80.0
const START=Vector2(2000,-21600)
const SIZE=Vector2i(580,476)
func _initialize():
	var out: String=OS.get_cmdline_user_args()[0]
	var source=preload("res://world/wilderness_source.gd").new();source.curve_to_ring=true
	if not source.initialize():quit(1);return
	var found={}
	for info in JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json")):
		var node=load("res://assets/showcases/"+info.id+".scn").instantiate();var show=Show.new()
		if not show.load_site(info,node):quit(1);return
		node.free();found[info.id]=show
	source.landscapes.assign(found.values())
	var corridor=preload("res://world/wilderness_corridor.gd")
	var slopes=corridor.Slopes.new();var between=corridor.Terrain.new()
	var tatra=Valley.new();var dolomites=preload("res://world/region_terrain.gd").new();dolomites.folder="res://assets/terrain/dolomites/"
	if not slopes.configure_sites(source,[found.alpine,found.pass,found.lake]) or not between.configure(source,found.autumn,found.alpine) or not tatra.configure(source) or not dolomites.configure(source):quit(1);return
	for land in [slopes,between,tatra,dolomites]:source.attach(land)
	var wind=Vector2(1,.3).normalized();var across=Vector2(-wind.y,wind.x)
	var heights=PackedFloat32Array();heights.resize(SIZE.x*SIZE.y);var top=-INF
	for j in SIZE.y:
		for i in SIZE.x:
			var at=START+Vector2(i,j)*STEP
			var h: float=source.visible_height(wind*at.x+across*at.y)
			heights[j*SIZE.x+i]=h;top=maxf(top,h)
	FileAccess.open(out,FileAccess.WRITE).store_buffer(heights.to_byte_array())
	print("CLOUD_HEIGHTS ",SIZE," highest ",top);quit()
