extends RefCounted
## Bridge the last complete home tile to the neighbouring regional mesh.
## No new height files. Keep the saved terrain recipe and tile cache unchanged.
const Frame = preload("res://world/ring_frame.gd")
const Base = preload("res://world/terrain_baseline_source.gd")
const WIDTH := 4000.0
const BIN := 1000.0
## Length of ring drawn or skipped as one mesh, away from home and at home.
const SECTION := 50000.0
const HOME_SECTION := 8192.0
var home_lateral: Array[float] = []
var limits := Vector2.ZERO
var spans := {}
var vertices: PackedVector3Array
var indices: PackedInt32Array

static func tile_bounds(meta: Dictionary) -> Rect2:
	var spacing: float = meta.m_per_px
	var start := Vector2(-float(meta.camera_px[0])*spacing, (float(meta.camera_px[1]) - (float(meta.h)-2))*spacing)
	return Rect2(start, Vector2(float(meta.w)-2, float(meta.h)-2) * spacing)

func configure(meta: Dictionary) -> void:
	var bounds := tile_bounds(meta)
	# Same one metre safety margin as the streamer's valid_key.
	limits = Vector2(ceilf((bounds.position.x + 1.0)/Base.TILE), floorf((bounds.end.x - 1.0)/Base.TILE)) * Base.TILE

func outside(arc: float) -> float:
	return maxf(limits.x - arc, arc - limits.y)

## Rows for the whole ring: the given ones outside home, an even grid within it
## that meets the near square's corners, and the graded rows at both edges.
func add_rows(outer: Array[float], circumference: float, step: int, near: float) -> Array[float]:
	var arcs: Array[float] = []
	for arc in outer:
		if outside(wrapf(arc,-circumference*.5,circumference*.5)) > 0.0: arcs.append(arc)
	for i in range(ceili((limits.x+2000.0)/step), floori((limits.y-2000.0)/step)+1): arcs.append(fposmod(i*step,circumference))
	arcs.append(near);arcs.append(circumference-near)
	home_lateral = [-25000.0,-near,near,25000.0]
	for i in range(-(24999/step), 24999/step+1): home_lateral.append(float(i*step))
	home_lateral.sort()
	for end in [limits.x, limits.y]:
		for offset in range(-2000,0,200):
			arcs.append(fposmod(end + signf(end)*offset, circumference))
		for offset in [-96, -32, 0, 32, 96, 240, 600, 1200, 2000, 3000, 4000]:
			arcs.append(fposmod(end + signf(end)*offset, circumference))
	return arcs

func row(arc: float, coarse: Array[float]) -> Array[float]:
	if outside(arc) < -2000.0:
		return home_lateral
	var d := absf(outside(arc))
	if d >= WIDTH:
		return coarse
	# Progressively remove samples away from the contact line. Every row
	# reaches both walls. The first and last vertices always share a lateral.
	var step := Base.STEP
	if d > 0: step = 16
	if d > 32: step = 32
	if d > 96: step = 64
	if d > 240: step = 128
	if d > 600: step = 256
	if d > 1600: step = 512
	if d > 2600: step = 1000
	if outside(arc) < 0 and d <= 2000: step = mini(step,50)
	var result: Array[float] = []
	for z in range(int(coarse[0]), int(coarse[-1]), step):
		result.append(float(z))
	result.append(coarse[-1])
	return result

func height(bg: Node, arc: float, lat: float) -> float:
	var d := outside(arc)
	if d >= WIDTH:
		return bg._far_terrain_h(arc,lat)
	# Behind the edge this is the ground the tiles stand on.
	if d <= 0.0:
		return bg.mesh_height(arc,lat,bg.HOME_STEP)
	var sample_arc := clampf(arc,limits.x,limits.y)
	var local: float = bg.arena.source.surface_height(Vector2(sample_arc,lat))
	if not is_finite(local):
		return bg._far_terrain_h(arc,lat)
	return lerpf(local, bg._far_terrain_h(arc,lat), smoothstep(0.0, WIDTH, d))

func section(arc: float) -> Vector2i:
	return Vector2i(0,floori(arc/HOME_SECTION)) if outside(arc) < 0.0 else Vector2i(1,floori(arc/SECTION))

func build(bg: Node, arcs: Array[float], lateral: Array[float]) -> Array:
	# First index of every section, in order round the ring.
	var cuts := PackedInt32Array()
	var last := Vector2i(-1,0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[float] = []
	var first := 0
	var count := 0
	for i in arcs.size():
		var arc: float = bg.canonical_arc(arcs[i])
		var current := row(arc,lateral)
		for lat in current:
			st.set_uv(Vector2(arcs[i],lat))
			# Preserve sub-metre precision near the negative edge where UV.x
			# is almost 3,000,000 m. The near mesh has no UV2 marker.
			st.set_uv2(Vector2(outside(arc),1.0))
			st.add_vertex(Frame.position(arc,height(bg,arc,lat),lat))
		if i > 0:
			var mid: float = bg.canonical_arc((arcs[i-1]+arcs[i])*0.5)
			var start := count
			if section(mid) != last:
				last = section(mid);cuts.append(count)
			var a := 0
			var b := 0
			# Walk both rows monotonically. Equal steps retain the original
			# diagonal. No T-junction where the sampling intervals change.
			while a+1 < previous.size() or b+1 < current.size():
				var left := first-previous.size()+a
				var right := first+b
				var advance_left := b+1 == current.size() or (a+1 < previous.size() and previous[a+1] <= current[b+1])
				var third := left+1 if advance_left else right+1
				var next := previous[a+1] if advance_left else current[b+1]
				var lat := (previous[a]+current[b]+next)/3.0
				if absf(mid) >= bg.NEAR_EXTENT or absf(lat) >= bg.NEAR_EXTENT:
					st.add_index(left)
					st.add_index(right)
					st.add_index(third)
					count += 3
				if advance_left: a += 1
				else: b += 1
			# No triangle crosses the limit. Exterior collision can be selected
			# by longitudinal strip without testing every face around the ring.
			if outside(mid) > 0.0:
				var key := floori(mid / BIN)
				if not spans.has(key): spans[key] = []
				spans[key].append(Vector2i(start,count))
		previous = current
		first += current.size()
	st.generate_normals()
	var mesh := st.commit()
	var arrays := mesh.surface_get_arrays(0)
	vertices = arrays[Mesh.ARRAY_VERTEX]
	indices = arrays[Mesh.ARRAY_INDEX]
	return slices(arrays,cuts)

## Cut one finished mesh, normals included, so neighbours still share their edge.
## Computing normals renumbers vertices by first use, so each part finds its own range.
func slices(arrays: Array, cuts: PackedInt32Array) -> Array:
	var result := []
	for i in cuts.size():
		var to: int = cuts[i+1] if i+1 < cuts.size() else indices.size()
		if to == cuts[i]: continue
		var used := indices.slice(cuts[i],to)
		var sorted := used.duplicate()
		sorted.sort()
		var from := sorted[0]
		var end := sorted[-1]
		for k in used.size(): used[k] -= from
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		for kind in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]: part[kind] = arrays[kind].slice(from,end+1)
		part[Mesh.ARRAY_INDEX] = used
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part)
		result.append(mesh)
	return result

func nearby_faces(absolute: Vector3) -> PackedVector3Array:
	var arc := Frame.coordinates(absolute).x
	var area := AABB(absolute - Vector3.ONE*600.0, Vector3.ONE*1200.0)
	var result := PackedVector3Array()
	var centre := floori(arc/BIN)
	var half_bins := int(Frame.CIRCUMFERENCE/(2.0*BIN))
	for offset in range(-1,2):
		for span in spans.get(wrapi(centre+offset,-half_bins,half_bins),[]):
			for i in range(span.x,span.y,3):
				var a := vertices[indices[i]]
				var b := vertices[indices[i+1]]
				var c := vertices[indices[i+2]]
				if not area.intersects(AABB(a,Vector3.ZERO).expand(b).expand(c).grow(.1)):
					continue
				result.append(a-absolute)
				result.append(b-absolute)
				result.append(c-absolute)
	return result
