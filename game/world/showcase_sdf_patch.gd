extends RefCounted
## Rebuild baked showcase cells against the accepted, piecewise-planar height
## field. Only complete original 25 m cells are replaced, preserving boundaries.
const Recipe=preload("res://world/sdf_recipe.gd")
const Prepared=preload("res://world/sdf_prepared_recipe.gd")
const Cuts=preload("res://world/terrain_drive_cuts.gd")
const Mesher=preload("res://world/tetra_mesher.gd")
const Field=preload("res://world/sdf_field_cache.gd")
const Frame=preload("res://world/ring_frame.gd")
const STEP=25.0
const HALF=2400.0
const DEFAULT_SPACING=1.25
var spacing=DEFAULT_SPACING
var cached_spacing=DEFAULT_SPACING
var source: RefCounted
var features: Array=[]
var prepared_features: Array=[]
var profile: Dictionary={}
# Reuse untouched cell surfaces when another impact rebuilds this chunk. Keep
# only derived mesh data, bound it by both cell count and actual packed bytes.
const CACHE_CELLS=32
const CACHE_BYTES=8*1024*1024
var cell_parts: Dictionary={}
var cell_recipes: Dictionary={}
var cell_normal_recipes: Dictionary={}
var cell_extents: Dictionary={}
var cell_sizes: Dictionary={}
var cell_values: Dictionary={}
var cell_checkpoints: Dictionary={}
var cell_order: Array=[]
var cached_bytes=0
var cached_source: RefCounted
var layout_base: Array=[]
var layout_cells: Array=[]
var layout_rects: Array=[]
var triangle_cells: Array=[]
var vertex_by_grid: Dictionary={}
var layout_bounds: Rect2
var normal_values=PackedFloat32Array()
var normal_origin=Vector3.ZERO
var normal_dims=Vector3i.ZERO
var normal_features: Array=[]
func prepare_layout(base: Array, info: Dictionary) -> void:
	if is_same(layout_base,base):return
	# Cache keys refer to this accepted mesh layout; an alternate base cannot
	# reuse patches merely because its grid coordinates happen to match.
	cell_parts.clear();cell_recipes.clear();cell_normal_recipes.clear();cell_extents.clear();cell_sizes.clear();cell_values.clear();cell_checkpoints.clear();cell_order.clear();cached_bytes=0
	layout_base=base;layout_cells.clear();layout_rects.clear();triangle_cells.clear();vertex_by_grid.clear()
	var uv: PackedVector2Array=base[Mesh.ARRAY_TEX_UV]
	var original: PackedInt32Array=base[Mesh.ARRAY_INDEX]
	var first=Vector2(INF,INF);var last=Vector2(-INF,-INF)
	for i in uv.size():
		vertex_by_grid[Vector2i(roundi((uv[i].x+HALF)/STEP),roundi((uv[i].y+HALF)/STEP))]=i
		first=first.min(uv[i]);last=last.max(uv[i])
	layout_bounds=Rect2(Vector2(float(info.arc),float(info.lateral))+first,last-first)
	var seen={}
	for i in range(0,original.size(),3):
		var centre=(uv[original[i]]+uv[original[i+1]]+uv[original[i+2]])/3.0
		var key=Vector2i(floori((centre.x+HALF)/STEP),floori((centre.y+HALF)/STEP))
		triangle_cells.append(key)
		if seen.has(key):continue
		seen[key]=true;layout_cells.append(key)
		var corner=Vector2(float(info.arc)-HALF+key.x*STEP,float(info.lateral)-HALF+key.y*STEP)
		layout_rects.append(Rect2(corner,Vector2.ONE*STEP))
func sample(p: Vector3) -> float:
	return Prepared.compose(p,source.sample_density(p),features,prepared_features)
func sampled_normal(p: Vector3) -> Vector3:
	return Field.normal(p,normal_values,normal_origin,normal_dims,spacing)
func prepare_normals(origin: Vector3, cells: Vector3i, core: PackedFloat32Array) -> void:
	if spacing>DEFAULT_SPACING:
		# A live preview uses its existing coarse field directly. The padded,
		# shared-edge shading is generated once at final resolution on release.
		normal_origin=origin;normal_dims=cells+Vector3i.ONE;normal_values=core
		return
	# Reuse the field already sampled for geometry. One globally aligned ghost
	# layer lets neighboring cells use identical gradients at their shared edge.
	normal_origin=origin-Vector3.ONE*spacing;normal_dims=cells+Vector3i.ONE*3
	normal_values.resize(normal_dims.x*normal_dims.y*normal_dims.z)
	var prepared=Prepared.prepare(normal_features)
	var nx=cells.x+1;var ny=cells.y+1
	for z in normal_dims.z:
		for x in normal_dims.x:
			var p=normal_origin+Vector3(x,0,z)*spacing
			var height: float=source.surface_height(Vector2(p.x,p.z))
			var column=Prepared.prepare_column(normal_features,prepared,Vector2(p.x,p.z))
			if x>0 and x<normal_dims.x-1 and z>0 and z<normal_dims.z-1:
				for y in ny:normal_values[(z*normal_dims.y+y+1)*normal_dims.x+x]=core[((z-1)*ny+y)*nx+x-1]
				normal_values[(z*normal_dims.y)*normal_dims.x+x]=Prepared.compose(p,p.y-height,normal_features,column)
				p.y=normal_origin.y+(normal_dims.y-1)*spacing
				normal_values[(z*normal_dims.y+normal_dims.y-1)*normal_dims.x+x]=Prepared.compose(p,p.y-height,normal_features,column)
			else:
				var densities=Prepared.compose_column(p,normal_dims.y,spacing,height,normal_features,column)
				for y in normal_dims.y:normal_values[(z*normal_dims.y+y)*normal_dims.x+x]=densities[y]
func has_prefix(prefix: Array, complete: Array) -> bool:
	if prefix.size()>complete.size():return false
	for i in prefix.size():
		if prefix[i]!=complete[i]:return false
	return true
func part_bytes(part: Dictionary) -> int:return part.vertices.size()*24+part.indices.size()*4
func build_cell(key: Vector2i, corner: Vector2, lo: float, hi: float) -> Dictionary:
	var extent=Vector2(lo,hi)
	if cell_parts.has(key) and cell_recipes[key]==features and cell_normal_recipes.get(key,[])==normal_features and cell_extents[key]==extent:
		cell_order.erase(key);cell_order.append(key);profile.reused_cells+=1
		return cell_parts[key]
	var started=Time.get_ticks_usec()
	prepared_features=Prepared.prepare(features)
	var prefix=0;var previous=PackedFloat64Array();var old_extent=Vector2.ZERO
	var candidate={}
	var make_checkpoint=false
	if cell_parts.has(key):
		var old_features: Array=cell_recipes[key]
		if has_prefix(old_features,features):
			candidate={"features":old_features,"values":cell_values[key],"extent":cell_extents[key]}
		elif cell_checkpoints.has(key) and has_prefix(cell_checkpoints[key].features,features):
			candidate=cell_checkpoints[key];profile.checkpoint_cells+=1
		else:
			cell_checkpoints.erase(key)
			while prefix<mini(old_features.size(),features.size()) and old_features[prefix]==features[prefix]:prefix+=1
			make_checkpoint=true
	elif not features.is_empty() and features.back().kind in ["hill","lower"] and features.back().has("amount"):
		prefix=features.size()-1;make_checkpoint=true
	if not candidate.is_empty():
		prefix=candidate.features.size();previous=candidate.values;old_extent=candidate.extent
		var additive_suffix=true
		for i in range(prefix,features.size()):
			if not features[i].kind in ["hill","lower"] or not features[i].has("amount"):additive_suffix=false
		# A held brush compacts its latest dose into an existing additive stroke.
		# Preserve the exact field before that additive suffix, rather than undoing
		# its last float64 additions (which would change arithmetic rounding).
		if additive_suffix and prefix<features.size():
			if not cell_checkpoints.has(key):cell_checkpoints[key]=candidate
		else:cell_checkpoints.erase(key)
	var origin=Vector3(corner.x,lo,corner.y)
	var cells=Vector3i(roundi(STEP/spacing),roundi((hi-lo)/spacing),roundi(STEP/spacing))
	var nx=cells.x+1;var ny=cells.y+1
	var values=PackedFloat32Array();values.resize(nx*ny*(cells.z+1))
	var exact=PackedFloat64Array();exact.resize(values.size())
	var checkpoint_values=PackedFloat64Array()
	if make_checkpoint:checkpoint_values.resize(values.size())
	var appended=features.slice(prefix)
	var old_ny=roundi((old_extent.y-old_extent.x)/spacing)+1
	for z in cells.z+1:
		for x in nx:
			var p=origin+Vector3(x,0,z)*spacing
			var height: float=source.surface_height(Vector2(p.x,p.z))
			var column=Prepared.prepare_column(features,prepared_features,Vector2(p.x,p.z))
			var densities=PackedFloat64Array()
			if not previous.is_empty():
				if lo>=old_extent.x and hi<=old_extent.y:densities.resize(ny)
				else:densities=Prepared.compose_column(p,ny,spacing,height,features.slice(0,prefix),column.slice(0,prefix))
				for y in ny:
					var old_y=roundi((lo-old_extent.x)/spacing)+y
					if old_y>=0 and old_y<old_ny:densities[y]=previous[(z*old_ny+old_y)*nx+x]
				profile.reused_columns+=1
				densities=Prepared.compose_column(p,ny,spacing,height,appended,column.slice(prefix),densities)
			elif make_checkpoint:
				densities=Prepared.compose_column(p,ny,spacing,height,features.slice(0,prefix),column.slice(0,prefix))
				for y in ny:checkpoint_values[(z*ny+y)*nx+x]=densities[y]
				densities=Prepared.compose_column(p,ny,spacing,height,appended,column.slice(prefix),densities)
			else:densities=Prepared.compose_column(p,ny,spacing,height,features,column)
			for y in ny:
				var index=(z*ny+y)*nx+x
				exact[index]=densities[y];values[index]=densities[y]
	profile.column_sample_ms+=(Time.get_ticks_usec()-started)/1000.0
	prepare_normals(origin,cells,values)
	var patch=Mesher.build(sample,origin,cells,spacing,values,sampled_normal)
	normal_values=PackedFloat32Array()
	profile.rebuilt_cells+=1
	profile.triangulate_ms+=patch.profile.triangulate_ms
	profile.normal_ms+=patch.profile.normal_ms
	if make_checkpoint:cell_checkpoints[key]={"features":features.slice(0,prefix).duplicate(true),"values":checkpoint_values,"extent":extent}
	if cell_parts.has(key):
		cached_bytes-=cell_sizes[key];cell_order.erase(key)
	var size=part_bytes(patch)+exact.size()*8
	if cell_checkpoints.has(key):
		var checkpoint: Dictionary=cell_checkpoints[key]
		size+=checkpoint.values.size()*8
	cell_parts[key]=patch;cell_recipes[key]=features.duplicate(true);cell_normal_recipes[key]=normal_features.duplicate(true);cell_extents[key]=extent
	cell_values[key]=exact
	cell_sizes[key]=size;cached_bytes+=size;cell_order.append(key)
	while cell_order.size()>CACHE_CELLS or cached_bytes>CACHE_BYTES:
		var oldest: Vector2i=cell_order.pop_front()
		cached_bytes-=cell_sizes[oldest]
		cell_parts.erase(oldest);cell_recipes.erase(oldest);cell_normal_recipes.erase(oldest);cell_extents.erase(oldest);cell_sizes.erase(oldest);cell_values.erase(oldest);cell_checkpoints.erase(oldest)
	return patch
func build(base: Array, info: Dictionary, all_features: Array) -> Array:
	profile={"rebuilt_cells":0,"reused_cells":0,"reused_columns":0,"reused_normals":0,"checkpoint_cells":0,"column_sample_ms":0.0,"triangulate_ms":0.0,"normal_ms":0.0}
	if cached_source!=source or cached_spacing!=spacing:
		cell_parts.clear();cell_recipes.clear();cell_extents.clear();cell_sizes.clear();cell_values.clear();cell_checkpoints.clear();cell_order.clear();cached_bytes=0;cached_source=source
		layout_base=[];cached_spacing=spacing;cell_normal_recipes.clear()
	prepare_layout(base,info)
	var relevant=[]
	var uv: PackedVector2Array=base[Mesh.ARRAY_TEX_UV]
	var original: PackedInt32Array=base[Mesh.ARRAY_INDEX]
	var cells={}
	for f in all_features:
		var bounds=Cuts.edit_bounds(f)
		if bounds.intersects(layout_bounds):
			# Keep first-triangle visitation order, so cache use and faster
			# selection preserve the exact original emitted mesh arrays.
			for i in layout_cells.size():
				if bounds.intersects(layout_rects[i]):cells[layout_cells[i]]=true
		if not cells.is_empty() and bounds.intersects(layout_bounds.grow(.01)):relevant.append(f)
	if cells.is_empty():return base
	var result=[];result.resize(Mesh.ARRAY_MAX)
	var vertices: PackedVector3Array=base[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array=base[Mesh.ARRAY_NORMAL].duplicate()
	var colors: PackedColorArray=base[Mesh.ARRAY_COLOR].duplicate()
	var uv2: PackedVector2Array=base[Mesh.ARRAY_TEX_UV2].duplicate()
	var out_uv: PackedVector2Array=uv.duplicate()
	var indices=PackedInt32Array()
	for i in range(0,original.size(),3):
		var key: Vector2i=triangle_cells[i/3]
		if not cells.has(key):indices.append_array(PackedInt32Array([original[i],original[i+1],original[i+2]]))
	var anchor=Frame.position(info.arc,info.base,info.lateral)
	for key in cells:
		var corner=Vector2(float(info.arc)-HALF+key.x*STEP,float(info.lateral)-HALF+key.y*STEP)
		features=[]
		for f in relevant:
			if Cuts.edit_bounds(f).intersects(Rect2(corner,Vector2.ONE*STEP).grow(.01)):features.append(f)
		if features.is_empty():continue
		normal_features=[]
		for f in all_features:
			if Recipe.bounds(f).intersects(Rect2(corner,Vector2.ONE*STEP).grow(spacing+.1)):normal_features.append(f)
		var a: int=vertex_by_grid[key];var b: int=vertex_by_grid[key+Vector2i(1,0)]
		var c: int=vertex_by_grid[key+Vector2i(0,1)];var d: int=vertex_by_grid[key+Vector2i(1,1)]
		var lo=minf(minf(uv2[a].x,uv2[b].x),minf(uv2[c].x,uv2[d].x))+float(info.base)
		var hi=maxf(maxf(uv2[a].x,uv2[b].x),maxf(uv2[c].x,uv2[d].x))+float(info.base)
		for f in features:
			if f.kind in ["hill","lower"]:lo-=float(f.get("amount",f.height));hi+=float(f.get("amount",f.height))
			elif f.kind=="mountain":hi+=float(f.height)
			else:
				lo=minf(lo,minf(float(f.y),float(f.get("end_y",f.y)))-float(f.radius))
				hi=maxf(hi,maxf(float(f.y),float(f.get("end_y",f.y)))+float(f.radius))
		lo=floorf((lo-5.0)/spacing)*spacing;hi=ceilf((hi+5.0)/spacing)*spacing
		var patch=build_cell(key,corner,lo,hi)
		var offset=vertices.size()
		for i in patch.vertices.size():
			var p: Vector3=patch.vertices[i]
			vertices.append(Frame.position(p.x,p.y,p.z)-anchor)
			var n: Vector3=patch.normals[i];var angle=p.x/(Frame.CIRCUMFERENCE/TAU)
			normals.append((Vector3(cos(angle),sin(angle),0)*n.x+Vector3(-sin(angle),cos(angle),0)*n.y+Vector3.BACK*n.z).normalized())
			out_uv.append(Vector2(p.x-info.arc,p.z-info.lateral));uv2.append(Vector2(p.y-info.base,0))
			var q=(Vector2(p.x,p.z)-corner)/STEP
			colors.append(colors[a]+(colors[b]-colors[a])*q.x+(colors[c]-colors[a])*q.y if q.x+q.y<=1 else colors[d]+(colors[c]-colors[d])*(1-q.x)+(colors[b]-colors[d])*(1-q.y))
		for index in patch.indices:indices.append(offset+index)
	result[Mesh.ARRAY_VERTEX]=vertices;result[Mesh.ARRAY_NORMAL]=normals;result[Mesh.ARRAY_COLOR]=colors
	result[Mesh.ARRAY_TEX_UV]=out_uv;result[Mesh.ARRAY_TEX_UV2]=uv2;result[Mesh.ARRAY_INDEX]=indices
	return result
