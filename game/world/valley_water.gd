extends Node
## River and lakes of the Tatra valley, from the places and levels in the bake.
## Visual only, like the landscapes' lake: nothing floats, vehicles drive through
## along the bed. Edited ground does not move the water.
const Ring = preload("res://world/terrain_drive_ring.gd")
const VIEW := 5000.0
## Points across the river, metres from its middle. The bank hides the outer ones.
const ACROSS := [-15.0,-11.0,-7.0,-3.0,3.0,7.0,11.0,15.0]
const PIECE := 48
const RINGS := [0.0,.35,.6,.78,.9,.98,1.06]
var arena: Node3D
var land: RefCounted
var material: ShaderMaterial
var pieces: Array[MeshInstance3D] = []

func setup(owner_arena: Node3D, terrain: RefCounted) -> void:
	arena=owner_arena;land=terrain
	material=ShaderMaterial.new();material.shader=preload("res://world/valley_water.gdshader")
	material.set_shader_parameter("ripples",arena.showcases.wind_field)
	var river: Array=land.info.river
	for first in range(0,river.size()-1,PIECE): add_reach(river,first,mini(first+PIECE,river.size()-1))
	for lake in land.info.lakes: add_lake(lake)
	print("VALLEY_WATER pieces ",pieces.size()," river m ",river.size()*8)

func add_reach(river: Array, first: int, last: int) -> void:
	var points := PackedVector3Array();var colours := PackedColorArray();var uvs := PackedVector2Array();var indices := PackedInt32Array()
	for i in range(first,last+1):
		var before: Array=river[maxi(i-1,0)];var after: Array=river[mini(i+1,river.size()-1)]
		var way := Vector2(after[0]-before[0],after[1]-before[1])
		var side := way.normalized().orthogonal();var middle := Vector2(river[i][0],river[i][1])
		var fall: float=(before[2]-after[2])/maxf(way.length(),1.0)
		var ends := smoothstep(0.0,2.0,float(mini(i,river.size()-1-i)))
		for x in ACROSS:
			var p: Vector2=middle+side*x
			points.append(Ring.point(p.x,river[i][2]-0.03,p.y))
			uvs.append(Vector2(i*8.0,x))
			var depth: float=river[i][2]-land.surface_height(p)
			colours.append(Color(clampf(depth/4.0,0.0,1.0),clampf((1.0+fall*14.0)/4.0,0.0,1.0),smoothstep(.05,.22,fall),ends))
	var n := ACROSS.size()
	for i in last-first:
		for k in n-1:
			var a := i*n+k;var b := a+n
			indices.append_array([a,a+1,b,a+1,b+1,b])
	add_piece(points,colours,uvs,indices)

func add_lake(lake: Dictionary) -> void:
	var points := PackedVector3Array();var colours := PackedColorArray();var uvs := PackedVector2Array();var indices := PackedInt32Array()
	var centre := Vector2(lake.centre[0],lake.centre[1]);var n: int=lake.edge.size()
	for scale in RINGS:
		for i in n:
			var p: Vector2=centre+Vector2.from_angle(i*TAU/n)*float(lake.edge[i])*scale
			points.append(Ring.point(p.x,lake.level,p.y));uvs.append(p-centre)
			colours.append(Color(clampf((lake.level-land.surface_height(p))/4.0,0.0,1.0),0.02,0.0,1.0))
	for r in RINGS.size()-1:
		for i in n:
			var a := r*n+i;var b := r*n+(i+1)%n
			indices.append_array([a,b,a+n,b,b+n,a+n])
	add_piece(points,colours,uvs,indices)

func add_piece(points: PackedVector3Array, colours: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	# Ring.point is already relative to the moving origin.
	var origin := points[points.size()/2].round();var normals := PackedVector3Array()
	for i in points.size(): normals.append(Ring.up_at(points[i]));points[i]-=origin
	var arrays := [];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var piece := MeshInstance3D.new();piece.name="ValleyWater";piece.mesh=mesh;piece.material_override=material
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;piece.visibility_range_end=VIEW
	piece.set_meta("floating_origin_root",true)
	arena.add_child(piece);piece.position=origin;pieces.append(piece)

## Daylight comes from the landscapes' lake, which the day cycle already drives.
func _process(_delta: float) -> void:
	if not material: return
	var lake: ShaderMaterial=arena.cloud_review.landscape_water
	if not lake: return
	for name in ["light_tint","sun_color","sun_direction"]:
		var value: Variant=lake.get_shader_parameter(name)
		if value!=null: material.set_shader_parameter(name,value)
