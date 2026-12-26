extends Node
## Real ground between two spires, detailed enough to fly over. Pages of 12.5 km
## are read as they come near and dropped behind; within them, blocks are drawn
## finer the closer they are. Made by tools/terrain-lab/bake_flyover.py.
## Home keeps its driving tiles on top. Past home this is also what you stand on.
const Ring = preload("res://world/terrain_drive_ring.gd")
const FOLDER := "res://assets/terrain/flyover/"
const PAGE := 12500.0
const CELLS := 400
const STEP := PAGE/CELLS
const SIDE := 25
const HALF_WIDTH := 25000.0
const TOP := 4
## A block of this level gives way to its four quarters nearer than this. Each is
## 1.45 times the block, so neighbours never differ by more than one level.
const SPLIT := [0.0,2300.0,4600.0,9200.0,18400.0]
const LOAD_AT := 42000.0
const DROP_AT := 48000.0
const KEEP := 360
const Pages := 240
var arena: Node3D
## Pages on disk, as spinward index and lateral index, and those in memory.
var known := {}
var pages := {}
var blocks := {}
var shown := {}
var wanted: Array = []
## Work under way: worker task to what it is making.
var jobs := {}
const WORKERS := 2
## Finished blocks waiting for the graphics card, a few a frame.
var made_blocks: Array = []
var clock := 0.0
var tick := 0
var ready_map: Image
var ready_texture: ImageTexture
var first_arc := INF
var last_arc := -INF
var home_end := 0.0
## Where a region or landscape draws its own ground.
var holes: Array[Rect2] = []
var enabled := true
var shape_indices := PackedInt32Array()
var stats := {"pages":0,"blocks":0,"dropped":0,"slowest_ms":0.0,"page_ms":0,"block_ms":0}

func setup(owner_arena: Node3D) -> bool:
	arena=owner_arena
	for file in DirAccess.get_files_at(FOLDER):
		if file.get_extension()!="page": continue
		var key := Vector2i(int(file.get_slice("_",0)),int(file.get_basename().get_slice("_",1)))
		known[key]=true;first_arc=minf(first_arc,key.x*PAGE);last_arc=maxf(last_arc,(key.x+1)*PAGE)
	if known.is_empty(): push_warning("Fly-over ground is missing");return false
	home_end=arena.backdrop.home_limits.y
	for region in arena.source.regions:
		if "area" in region: holes.append(region.area)
	for site in arena.source.landscapes: holes.append(Rect2(float(site.site.arc)-site.HALF,float(site.site.lateral)-site.HALF,site.HALF*2,site.HALF*2))
	holes=holes.filter(func(r): return r.end.x>first_arc and r.position.x<last_arc)
	assert(holes.size()<=8)
	ready_map=Image.create(Pages,4,false,Image.FORMAT_R8);ready_texture=ImageTexture.create_from_image(ready_map)
	hide_old_ground()
	make_indices()
	return true

## The old distant ground leaves every page that is up.
func hide_old_ground() -> void:
	var material: ShaderMaterial=arena.backdrop._mat
	var shader := Shader.new();var code: String=material.shader.code
	assert(code.count("void fragment() {")==1)
	code=code.replace("void fragment() {","uniform sampler2D flyover_pages : filter_nearest, repeat_disable;\nvoid fragment() {\n vec2 fly_uv=vec2(UV.x/%.1f,(UV.y+%.1f)/%.1f);\n if(UV.x>0.0&&UV.x<%.1f&&texture(flyover_pages,fly_uv).r>.5) discard;"%[PAGE*Pages,HALF_WIDTH,HALF_WIDTH*2,last_arc-600.0])
	shader.code=code;material.shader=shader
	material.set_shader_parameter("flyover_pages",ready_texture)

func covers(arc: float, lateral: float) -> bool:
	return enabled and known.has(Vector2i(floori(arc/PAGE),floori((lateral+HALF_WIDTH)/PAGE)))

## Ground the player stands on: past the last driving tile only.
func supports(arc: float, lateral: float) -> bool:
	return arc>=home_end and covers(arc,lateral)

# ---- worker side ----

func read_page(key: Vector2i) -> Dictionary:
	var began := Time.get_ticks_msec()
	var data := FileAccess.get_file_as_bytes(FOLDER+"%03d_%d.page"%[key.x,key.y])
	var length := data.decode_u32(0)
	var picture := Image.new();var photo := Image.new()
	if picture.load_png_from_buffer(data.slice(4,4+length))!=OK or photo.load_webp_from_buffer(data.slice(4+length))!=OK: return {}
	picture.convert(Image.FORMAT_LA8)
	var raw := picture.get_data();var side := CELLS+1
	var heights := PackedFloat32Array();heights.resize(side*side)
	var low := INF;var high := -INF
	for i in side*side:
		var h := raw.decode_u16(i*2)*.125-1024.0
		heights[i]=h
		if h<low: low=h
		elif h>high: high=h
	var lean := PackedFloat32Array();lean.resize(side*side*2)
	for z in side:
		var up := maxi(z-1,0)*side;var down := mini(z+1,CELLS)*side
		var tall := STEP*(2 if z>0 and z<CELLS else 1)
		for x in side:
			var i := z*side+x
			var l := maxi(x-1,0);var r := mini(x+1,CELLS)
			var a := (heights[z*side+l]-heights[z*side+r])/((r-l)*STEP)
			var b := (heights[up+x]-heights[down+x])/tall
			var n := 1.0/sqrt(1.0+a*a+b*b)
			lean[i*2]=a*n;lean[i*2+1]=b*n
	var tilts := Image.create_from_data(side,side,false,Image.FORMAT_RGF,lean.to_byte_array())
	tilts.generate_mipmaps();tilts.convert(Image.FORMAT_RGH)
	photo.convert(Image.FORMAT_RGB8);photo.generate_mipmaps();photo.compress(Image.COMPRESS_S3TC,Image.COMPRESS_SOURCE_SRGB)
	return {"heights":heights,"low":low,"high":high,"tilts":tilts,"photo":photo,"ms":Time.get_ticks_msec()-began}

func make_indices() -> void:
	var n := SIDE+1
	for z in SIDE:
		for x in SIDE:
			var a := z*n+x;var b := a+n
			shape_indices.append_array([a,a+1,b,a+1,b+1,b])
	# A short curtain under each edge hides the moment two neighbours disagree.
	var under := n*n
	for edge in 4:
		for i in SIDE:
			var a := rim(edge,i);var b := rim(edge,i+1)
			var c := under+edge*n+i;var d := c+1
			shape_indices.append_array([a,b,c,b,d,c,a,c,b,b,c,d])

func rim(edge: int, i: int) -> int:
	var n := SIDE+1
	return [i,SIDE*n+i,i*n,i*n+SIDE][edge]

## `key` is level, spinward and lateral index over the whole ring.
func build_block(key: Vector3i, heights: PackedFloat32Array) -> Dictionary:
	var began := Time.get_ticks_usec()
	var skip := 1<<key.x;var across := CELLS/(SIDE*skip)
	var page := Vector2i(key.y/across,key.z/across)
	var ox := (key.y%across)*SIDE*skip;var oz := (key.z%across)*SIDE*skip
	var side := CELLS+1;var n := SIDE+1
	var radius := Ring.Frame.CIRCUMFERENCE/TAU
	var arc0 := page.x*PAGE;var lat0 := page.y*PAGE-HALF_WIDTH
	var middle := Vector2(arc0+(ox+SIDE*skip*.5)*STEP,lat0+(oz+SIDE*skip*.5)*STEP)
	var centre := heights[(oz+SIDE*skip/2)*side+ox+SIDE*skip/2]
	var origin := Ring.Frame.position(middle.x,centre,middle.y).round()
	var sines := PackedFloat64Array();var cosines := PackedFloat64Array();var halves := PackedFloat64Array()
	for x in n:
		var theta := (arc0+(ox+x*skip)*STEP)/radius
		sines.append(sin(theta));cosines.append(cos(theta));halves.append(2.0*pow(sin(theta*.5),2.0))
	var vertices := PackedVector3Array();var normals := PackedVector3Array();var uvs := PackedVector2Array();var seconds := PackedVector2Array()
	vertices.resize(n*n);normals.resize(n*n);uvs.resize(n*n);seconds.resize(n*n)
	var change: float=SPLIT[key.x+1] if key.x<TOP else 1.0e9
	for z in n:
		var row := (oz+z*skip)*side+ox
		for x in n:
			var i := row+x*skip;var h := heights[i];var other := h
			if key.x<TOP:
				# Height of the coarser shape here, which splits its squares the same way.
				# Odd and even count along the page, not this block.
				var odd_x := (ox/skip+x)&1;var odd_z := (oz/skip+z)&1
				if odd_x and odd_z: other=(heights[i+skip-skip*side]+heights[i-skip+skip*side])*.5
				elif odd_x: other=(heights[i-skip]+heights[i+skip])*.5
				elif odd_z: other=(heights[i-skip*side]+heights[i+skip*side])*.5
			var radial := radius-h;var at := z*n+x
			vertices[at]=Vector3(radial*sines[x]-origin.x,h+radial*halves[x]-origin.y,lat0+(oz+z*skip)*STEP-origin.z)
			normals[at]=Vector3(-sines[x],cosines[x],0)
			uvs[at]=Vector2((ox+x*skip)*STEP,(oz+z*skip)*STEP)
			seconds[at]=Vector2(other-h,change)
	var drop := 12.0*skip
	# Pages end against ground of another shape, so their curtains hang lower.
	for edge in 4:
		var outer := (edge==0 and oz==0) or (edge==1 and oz+SIDE*skip==CELLS) or (edge==2 and ox==0) or (edge==3 and ox+SIDE*skip==CELLS)
		for i in n:
			var at := rim(edge,i)
			vertices.append(vertices[at]-normals[at]*(maxf(drop,90.0) if outer else drop));normals.append(normals[at]);uvs.append(uvs[at]);seconds.append(seconds[at])
	var arrays := [];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_TEX_UV2]=seconds;arrays[Mesh.ARRAY_INDEX]=shape_indices
	return {"arrays":arrays,"origin":origin,"page":page,"us":Time.get_ticks_usec()-began}

func work(job: Dictionary) -> void:
	if job.has("page"): job.result=read_page(job.page);return
	job.result=[]
	for i in job.blocks.size(): job.result.append(build_block(job.blocks[i],job.heights[i]))

# ---- main thread ----

func finish_jobs() -> void:
	for task in jobs.keys():
		if not WorkerThreadPool.is_task_completed(task): continue
		WorkerThreadPool.wait_for_task_completion(task)
		var job: Dictionary=jobs[task];jobs.erase(task)
		if job.has("page"): add_page(job.page,job.result)
		else:
			for i in job.blocks.size(): made_blocks.append([job.blocks[i],job.result[i]])
	for i in mini(4,made_blocks.size()):
		var made: Array=made_blocks.pop_front()
		if pages.has(made[1].page) and not blocks.has(made[0]): add_block(made[0],made[1])

func under_way(key: Variant) -> bool:
	for job in jobs.values():
		if key is Vector2i and job.get("page")==key or key is Vector3i and job.has("blocks") and key in job.blocks: return true
	for made in made_blocks: if key is Vector3i and made[0]==key: return true
	return false

func add_page(key: Vector2i, made: Dictionary) -> void:
	if made.is_empty(): push_error("Fly-over page unreadable "+str(key));known.erase(key);return
	if pages.has(key): return
	var material := ShaderMaterial.new();material.shader=preload("res://world/flyover_ground.gdshader")
	material.set_shader_parameter("photo",ImageTexture.create_from_image(made.photo))
	material.set_shader_parameter("tilts",ImageTexture.create_from_image(made.tilts))
	material.set_shader_parameter("page_start",Vector2(key.x*PAGE,key.y*PAGE-HALF_WIDTH));material.set_shader_parameter("page_size",PAGE)
	material.set_shader_parameter("home_end",home_end);material.set_shader_parameter("last_arc",last_arc)
	material.set_shader_parameter("ownership",arena.backdrop.ownership_texture)
	material.set_shader_parameter("ownership_origin",Vector2(arena.backdrop.ownership_origin))
	for name in ["grass","rock"]: material.set_shader_parameter(name,arena.material.get_shader_parameter(name))
	material.set_shader_parameter("breakup",arena.material.get_shader_parameter("biome_mask"))
	var list := PackedVector4Array()
	# They overlap a little, so no gap can open at the rim.
	for hole in holes: var inner := hole.grow(-110.0);list.append(Vector4(inner.position.x,inner.position.y,inner.end.x,inner.end.y))
	list.resize(8);material.set_shader_parameter("holes",list);material.set_shader_parameter("hole_count",holes.size())
	pages[key]={"heights":made.heights,"low":made.low,"high":made.high,"material":material,"up":false}
	if key.x==floori(home_end/PAGE): add_lip(key)
	stats.pages+=1;stats.page_ms=maxi(stats.page_ms,made.ms)

## The last driving tile has an 8 m edge and this ground a 31 m one, so a strip of
## sky showed wherever this ground stood higher. This hangs from its edge.
func add_lip(key: Vector2i) -> void:
	var st := SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arc := home_end+.05;var lat0 := key.y*PAGE-HALF_WIDTH;var half := STEP*.5
	var origin := Ring.Frame.position(arc,height(arc,lat0+PAGE*.5),lat0+PAGE*.5).round();var up := Ring.Frame.up(arc)
	for i in CELLS*2+1:
		var lat := lat0+i*half;var top := Ring.Frame.position(arc,height(arc,minf(lat,lat0+PAGE-.01)),lat)-origin
		for drop in [0.0,14.0]:
			st.set_normal(up);st.set_uv(Vector2(arc-key.x*PAGE,i*half));st.set_uv2(Vector2(0,1.0e9));st.add_vertex(top+up*(.04-drop))
		if i<CELLS*2:
			var a := i*2
			for corner in [a,a+1,a+2,a+2,a+1,a+3,a,a+2,a+1,a+2,a+3,a+1]: st.add_index(corner)
	var view := MeshInstance3D.new();view.name="FlyoverLip";view.mesh=st.commit();view.material_override=pages[key].material
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;view.set_meta("floating_origin_root",true)
	arena.add_child(view);view.position=origin-Ring.offset();pages[key].lip=view

func add_block(key: Vector3i, made: Dictionary) -> void:
	var mesh := ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,made.arrays)
	# Shapes shift between levels in the shader.
	mesh.custom_aabb=mesh.get_aabb().grow(40.0*(1<<key.x))
	var view := MeshInstance3D.new();view.name="FlyoverGround";view.mesh=mesh;view.material_override=pages[made.page].material
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;view.set_meta("floating_origin_root",true);view.hide()
	arena.add_child(view);view.position=made.origin-Ring.offset()
	blocks[key]={"view":view,"page":made.page,"used":tick};stats.blocks+=1;stats.block_ms=maxi(stats.block_ms,made.us/1000)

func drop_page(key: Vector2i) -> void:
	for block in blocks.keys():
		if blocks[block].page==key: blocks[block].view.queue_free();blocks.erase(block);shown.erase(block)
	if pages[key].up: mark(key,false)
	if pages[key].has("lip"): pages[key].lip.queue_free()
	pages.erase(key);stats.dropped+=1

func mark(key: Vector2i, up: bool) -> void:
	pages[key].up=up;ready_map.set_pixel(posmod(key.x,Pages),key.y,Color.WHITE if up else Color.BLACK);ready_texture.update(ready_map)

func gap(eye: Vector3, from: Vector2, size: float, page: Dictionary) -> float:
	return Vector3(maxf(maxf(from.x-eye.x,eye.x-from.x-size),0),maxf(eye.y-page.high,0),maxf(maxf(from.y-eye.z,eye.z-from.y-size),0)).length()

## Draw this block, or its quarters when they are near enough and all built.
func choose(level: int, x: int, z: int, eye: Vector3, page: Dictionary, now: Dictionary) -> void:
	var key := Vector3i(level,x,z);var size := STEP*SIDE*(1<<level)
	blocks[key].used=tick
	if level>0:
		var away := gap(eye,Vector2(x*size,z*size-HALF_WIDTH),size,page)
		if away<SPLIT[level]:
			var complete := true
			for i in 4:
				var child := Vector3i(level-1,x*2+(i&1),z*2+(i>>1))
				if blocks.has(child): blocks[child].used=tick
				else:
					complete=false
					wanted.append([gap(eye,Vector2(child.y,child.z)*size*.5-Vector2(0,HALF_WIDTH),size*.5,page)+level*100.0,child])
			if complete:
				for i in 4: choose(level-1,x*2+(i&1),z*2+(i>>1),eye,page,now)
				return
	now[key]=true

func update_view() -> void:
	tick+=1;wanted.clear()
	var eye := Ring.coordinates(arena.camera.global_position)
	var now := {}
	for key in pages.keys():
		if gap(eye,Vector2(key.x*PAGE,key.y*PAGE-HALF_WIDTH),PAGE,pages[key])>DROP_AT or not enabled: drop_page(key)
	for key in known:
		if not enabled: break
		var away := Vector2(maxf(maxf(key.x*PAGE-eye.x,eye.x-(key.x+1)*PAGE),0),maxf(maxf(key.y*PAGE-HALF_WIDTH-eye.z,eye.z-(key.y+1)*PAGE+HALF_WIDTH),0)).length()
		if away>LOAD_AT: continue
		var root := Vector3i(TOP,key.x,key.y)
		if not pages.has(key): wanted.append([away-60000.0,key])
		elif not blocks.has(root): wanted.append([away-30000.0,root])
		else:
			if not pages[key].up: mark(key,true)
			choose(TOP,key.x,key.y,eye,pages[key],now)
	for key in shown:
		if not now.has(key) and blocks.has(key): blocks[key].view.hide()
	for key in now:
		if not shown.has(key): blocks[key].view.show()
	shown=now
	wanted.sort_custom(func(a,b): return a[0]<b[0])
	if blocks.size()>KEEP:
		var old := blocks.keys().filter(func(k): return blocks[k].used<tick-20)
		old.sort_custom(func(a,b): return blocks[a].used<blocks[b].used)
		for key in old.slice(0,mini(4,blocks.size()-KEEP)): blocks[key].view.queue_free();blocks.erase(key)

func start_job() -> void:
	var job := {}
	while not wanted.is_empty():
		var next: Variant=wanted[0][1]
		if next is Vector2i:
			if job.has("blocks"): break
			wanted.pop_front()
			if pages.has(next) or under_way(next): continue
			job={"page":next};break
		wanted.pop_front()
		var across: int=CELLS/(SIDE*(1<<next.x));var page := Vector2i(next.y/across,next.z/across)
		if blocks.has(next) or not pages.has(page) or under_way(next): continue
		if not job.has("blocks"): job={"blocks":[],"heights":[]}
		job.blocks.append(next);job.heights.append(pages[page].heights)
		if job.blocks.size()==8: break
	if not job.is_empty(): jobs[WorkerThreadPool.add_task(work.bind(job),false,"Fly-over ground")]=job

func _process(delta: float) -> void:
	if known.is_empty() or not arena.ready_to_play: return
	var began := Time.get_ticks_usec()
	finish_jobs()
	clock-=delta
	if clock<=0: clock=.12;update_view();spare_the_tiles()
	while jobs.size()<WORKERS and not wanted.is_empty(): start_job()
	stats.slowest_ms=maxf(stats.slowest_ms,(Time.get_ticks_usec()-began)/1000.0)

func busy() -> bool: return not jobs.is_empty() or not wanted.is_empty() or not made_blocks.is_empty()

func _exit_tree() -> void:
	for task in jobs: WorkerThreadPool.wait_for_task_completion(task)
	jobs.clear()

# ---- heights, clicking and standing ----

func page_heights(arc: float, lateral: float) -> PackedFloat32Array:
	var key := Vector2i(floori(arc/PAGE),floori((lateral+HALF_WIDTH)/PAGE))
	if not pages.has(key): add_page(key,read_page(key))
	return pages[key].heights if pages.has(key) else PackedFloat32Array()

## Exactly the finest triangles.
func height(arc: float, lateral: float) -> float:
	lateral=clampf(lateral,-HALF_WIDTH,HALF_WIDTH-.01)
	if not covers(arc,lateral): return NAN
	var heights := page_heights(arc,lateral)
	if heights.is_empty(): return NAN
	var x := fposmod(arc,PAGE)/STEP;var z := fposmod(lateral+HALF_WIDTH,PAGE)/STEP
	var ix := mini(int(x),CELLS-1);var iz := mini(int(z),CELLS-1);var u := x-ix;var v := z-iz
	var i := iz*(CELLS+1)+ix;var a := heights[i+1];var b := heights[i+CELLS+1]
	if u+v<=1.0: return heights[i]+(a-heights[i])*u+(b-heights[i])*v
	var c := heights[i+CELLS+2]
	return c+(b-c)*(1.0-u)+(a-c)*(1.0-v)

## Where a line of sight meets this ground, which has no solid body of its own.
func trace(origin: Vector3, direction: Vector3, reach := 90000.0) -> Dictionary:
	var along := 0.0;var last := 0.0
	while along<reach:
		var at := Ring.coordinates(origin+direction*along)
		if not covers(at.x,at.z):
			if at.y>6000 and direction.dot(Ring.up_at(origin))>0: return {}
			last=along;along+=250.0;continue
		var clear := at.y-height(at.x,at.z)
		if clear<0.0:
			for i in 14:
				var half := (last+along)*.5;var p := Ring.coordinates(origin+direction*half)
				if covers(p.x,p.z) and p.y<height(p.x,p.z): along=half
				else: last=half
			at=Ring.coordinates(origin+direction*along)
			for hole in holes: if hole.has_point(Vector2(at.x,at.z)): return {}
			return {"position":Ring.point(at.x,height(at.x,at.z),at.z),"normal":normal(at.x,at.z),"distance":along}
		last=along;along+=clampf(clear*.45,6.0,900.0)
	return {}

func normal(arc: float, lateral: float) -> Vector3:
	var h := height(arc,lateral);var o := Ring.point(arc,h,lateral)
	var a := height(arc+4,lateral);var b := height(arc,lateral+4)
	if not is_finite(a) or not is_finite(b): return Ring.up_at(o)
	return (Ring.point(arc,b,lateral+4)-o).cross(Ring.point(arc+4,a,lateral)-o).normalized()

## Triangles round a point past home, relative to it, for a solid body.
func nearby_faces(absolute: Vector3, reach := 600.0) -> PackedVector3Array:
	var at := Ring.Frame.coordinates(absolute);var faces := PackedVector3Array()
	var x0 := floori(maxf(at.x-reach,first_arc)/STEP);var x1 := ceili(minf(at.x+reach,last_arc)/STEP)
	var z0 := floori((maxf(at.z-reach,-HALF_WIDTH)+HALF_WIDTH)/STEP);var z1 := ceili((minf(at.z+reach,HALF_WIDTH)+HALF_WIDTH)/STEP)
	var seam := ceili(home_end/STEP)
	for z in range(z0,z1):
		for x in range(maxi(x0,seam),x1):
			var p: Array=[]
			for c in [Vector2i(x,z),Vector2i(x+1,z),Vector2i(x,z+1),Vector2i(x+1,z+1)]:
				var arc: float=c.x*STEP;var lat: float=c.y*STEP-HALF_WIDTH
				p.append(Ring.Frame.position(arc,edge_height(arc,lat),lat)-absolute)
			faces.append_array([p[0],p[1],p[2],p[1],p[3],p[2]])
	# From the last driving tile's own edge to the first whole square.
	if x0<seam and at.x+reach>home_end:
		var far := seam*STEP
		for z in range(floori(maxf(at.z-reach,-HALF_WIDTH)/8.0),ceili(minf(at.z+reach,HALF_WIDTH)/8.0)):
			var a := Ring.Frame.position(home_end,arena.source.surface_height(Vector2(home_end,z*8.0)),z*8.0)-absolute
			var b := Ring.Frame.position(home_end,arena.source.surface_height(Vector2(home_end,z*8.0+8.0)),z*8.0+8.0)-absolute
			var c := Ring.Frame.position(far,edge_height(far,z*8.0),z*8.0)-absolute;var d := Ring.Frame.position(far,edge_height(far,z*8.0+8.0),z*8.0+8.0)-absolute
			faces.append_array([a,c,b,c,d,b])
	return faces

func edge_height(arc: float, lateral: float) -> float:
	return height(minf(arc,last_arc-.01),clampf(lateral,-HALF_WIDTH,HALF_WIDTH-.01))

# ---- the plane ----
var plane: RigidBody3D
var held_back := false

## Seat the player in a plane that is already flying.
func fly(over_new_land: bool) -> void:
	var tour: Node=arena.cloud_review.viewpoints;var kit: Node=arena.vehicle_kit
	if tour.active: tour.finish()
	if arena.editor.opened: arena.editor.toggle()
	if kit.gunning: kit.gunning=false
	var from: Vector3=kit.car.global_position if kit.driving else (arena.on_foot.global_position if arena.on_foot.active else arena.camera.global_position)
	var at := Ring.coordinates(from);var yaw := Ring.tangent_yaw(from,(-arena.camera.global_basis.z).slide(Ring.up_at(from)).normalized())
	if over_new_land: at=Vector3(44500,0,-3000);yaw=PI*.5
	if not is_instance_valid(plane) or plane.has_meta("destroyed"):
		plane=preload("res://world/wilderness_vehicle_factory.gd").create("plane",kit,Transform3D(Ring.tangent_basis(from,yaw),from+Ring.up_at(from)*60.0))
	arena.on_foot.deactivate();kit.relocating=true;plane.set_stream_ready(false);kit.select_vehicle(plane)
	await get_tree().physics_frame
	plane.start_in_air(at.x,at.z,yaw,650.0 if over_new_land else 180.0)
	arena.camera.global_position=plane.global_position
	kit.relocating=false;kit.driving=true;kit.driver_look=Vector2.ZERO;kit.update_camera(1.0)
	arena.cloud_review.dialog.hide()

## Driving tiles are wasted on ground that passes this fast or this far below.
func spare_the_tiles() -> void:
	var kit: Node=arena.vehicle_kit;var flying: bool=kit.driving and kit.car.has_method("fly_camera")
	var rest: bool=flying and (kit.car.clearance>450.0 or kit.car.linear_velocity.length()>170.0)
	if rest!=held_back: held_back=rest;arena.streamer.pause_generation=rest
