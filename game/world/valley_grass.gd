extends Node3D
## Grass around the camera in the Tatra valley. Nothing is stored: each cell
## grows the same clumps from its own position whenever the camera comes near.
## Solid blades instead of cut-out cards, which cost more on weak graphics and
## read as weeds. Follows the wind settings. Keeps off the track,
## river, lakes, steep rock, snow and edited ground.
const Ring = preload("res://world/terrain_drive_ring.gd")
const CELL := 16.0
const REACH := 70.0
const CLUMPS := 260
## All clumps are drawn up to FULL metres away, thinning to FEWEST at REACH.
const FULL := 16.0
const FEWEST := 0.25
## Share left at twice REACH, seen only ahead of a moving vehicle.
const FARTHEST := 0.1
## Patches grown at the same time.
const WORKERS := 3
const BLADES := 20
## Height where grass starts to thin, and where it ends.
const THIN := 560.0
const TOP := 900.0
var arena: Node3D
var land: RefCounted
var ground: Image
var tuft: ArrayMesh
var cells := {}
var queue: Array[Vector2i] = []
var signature := ""
var clock := 0.0
var patches := FastNoiseLite.new()
var heading := preload("res://world/grass_ahead.gd").new()
var arrivals := preload("res://world/grass_arrivals.gd").new()

func setup(owner_arena: Node3D, terrain: RefCounted) -> void:
	arena=owner_arena;land=terrain
	ground=Image.load_from_file((land.folder if "folder" in land else land.FOLDER)+"ground.png")
	patches.seed=1223;patches.frequency=1.0/70.0;patches.fractal_octaves=2
	if arena: make_tuft()

func _process(delta: float) -> void:
	if not land or not arena.camera: return
	clock-=delta
	heading.update(arena,delta);tuft.surface_get_material(0).set_shader_parameter("ahead",heading.world)
	if clock<=0.0: clock=0.2;choose()
	arrivals.update(delta,heading.world)
	for cell in jobs.keys():
		if WorkerThreadPool.is_task_completed(jobs[cell].task): finish(cell)
	while jobs.size()<WORKERS and not queue.is_empty(): grow(queue.pop_front())

## One tuft: blades leaning outward from a loose patch, one triangle each.
func make_tuft() -> void:
	var rng := RandomNumberGenerator.new();rng.seed=77
	var points := PackedVector3Array();var normals := PackedVector3Array();var uvs := PackedVector2Array()
	for i in BLADES:
		var way := Vector2.from_angle(i*TAU/BLADES+rng.randf_range(-.3,.3))
		var root := way*rng.randf_range(.05,.75);var turn := Vector2.from_angle(rng.randf_range(0,TAU))*.021
		var tip := root+way*rng.randf_range(.08,.32);var height := rng.randf_range(.4,1.0);var shade := rng.randf()
		points.append_array([Vector3(root.x-turn.x,0,root.y-turn.y),Vector3(tip.x,height,tip.y),Vector3(root.x+turn.x,0,root.y+turn.y)])
		uvs.append_array([Vector2(shade,0),Vector2(shade,1),Vector2(shade,0)])
		for k in 3: normals.append(Vector3.UP)
	var arrays := [];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs
	tuft=ArrayMesh.new();tuft.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var look := ShaderMaterial.new();look.shader=preload("res://world/valley_grass.gdshader")
	for item in [["reach",REACH],["full",FULL],["fewest",FEWEST],["farthest",FARTHEST]]: look.set_shader_parameter(item[0],item[1])
	tuft.surface_set_material(0,look)
	arena.showcases.register_wind(look)
	for name in ["wind_strength","wind_gust"]: look.set_shader_parameter(name,arena.showcases.wind_materials[0].get_shader_parameter(name))
	arrivals.setup(arena,[look])

## The shader shrinks each clump away by its own distance. This only leaves out
## the ones it would hide everywhere in the cell, judged at the nearest corner.
func thin(cell: Vector2i, eye: Vector2) -> void:
	var gap := maxf(0.0,((Vector2(cell)+Vector2(.5,.5))*CELL).distance_to(eye)-CELL*.75)
	var share := minf(1.0,1.1*lerpf(lerpf(1.0,FEWEST,smoothstep(FULL,REACH,gap)),FARTHEST,clampf(gap/REACH-1.0,0.0,1.0)))
	for batch in cells[cell]:
		var count := ceili(batch.multimesh.instance_count*share)
		if absi(batch.multimesh.visible_instance_count-count)>3: batch.multimesh.visible_instance_count=count

func choose() -> void:
	var at := Ring.coordinates(arena.camera.global_position);var eye := Vector2(at.x,at.z)
	if arena.destruction.current_signature!=signature:
		signature=arena.destruction.current_signature
		for cell in cells.keys(): drop(cell)
	var wanted := {}
	if land.area.has_point(eye) and at.y-land.surface_height(eye)<REACH:
		var most := REACH*(1.0+heading.flat.length_squared())
		var low := Vector2i(((eye-Vector2.ONE*most)/CELL).floor());var high := Vector2i(((eye+Vector2.ONE*most)/CELL).floor())
		for x in range(low.x,high.x+1):
			for z in range(low.y,high.y+1):
				var middle := (Vector2(x,z)+Vector2(.5,.5))*CELL
				var far := middle.distance_to(eye)/heading.stretch(middle-eye)
				if far<REACH and land.area.grow(-200.0).has_point(middle): wanted[Vector2i(x,z)]=far
	for cell in cells.keys():
		# Kept a little longer than needed, so turning back regrows nothing.
		var offset := (Vector2(cell)+Vector2(.5,.5))*CELL-eye
		if not wanted.has(cell) and offset.length()>REACH*heading.stretch(offset)+CELL*1.5: drop(cell)
	for cell in cells: thin(cell,eye)
	queue.clear()
	for cell in wanted:
		if not cells.has(cell) and not jobs.has(cell): queue.append(cell)
	queue.sort_custom(func(a,b): return wanted[a]<wanted[b])

func drop(cell: Vector2i) -> void:
	for batch in cells[cell]: batch.queue_free()
	cells.erase(cell)

## Places for one cell, as [position, height, yaw, greenness, phase].
func clumps(cell: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new();rng.seed=hash(cell)
	var made := []
	for i in CLUMPS:
		var p := (Vector2(cell)+Vector2(rng.randf(),rng.randf()))*CELL
		var height := rng.randf_range(.4,.75);var yaw := rng.randf_range(-PI,PI);var luck := rng.randf();var phase := rng.randf()
		var texel: Vector2=((p-land.area.position)/land.STEP).round()
		var look := ground.get_pixel(clampi(int(texel.x),0,ground.get_width()-1),clampi(int(texel.y),0,ground.get_height()-1))
		if look.b>.12: continue
		var tilt: Vector2=Vector2(look.r,look.g)*2.0-Vector2.ONE
		if tilt.length()>.55: continue
		var level: float=land.surface_height(p)
		var meadow := smoothstep(-.45,.25,patches.get_noise_2dv(p))
		if luck>lerpf(.35,1.0,meadow)*(1.0-smoothstep(THIN,TOP,level))*(1.0-smoothstep(.3,.55,tilt.length())): continue
		made.append([Vector3(p.x,level,p.y),height*lerpf(.7,1.15,meadow),yaw,clampf(meadow+phase*.4-.2,0.0,1.0),phase])
	return made

## Runs on a worker. Reads only the bake and the ring formula, never the scene.
func compose(cell: Vector2i, cuts: Array, result: Dictionary) -> void:
	var made := clumps(cell);var buffer := PackedFloat32Array();var count := 0
	var middle := (Vector2(cell)+Vector2(.5,.5))*CELL
	var anchor := Ring.Frame.position(middle.x,land.surface_height(middle),middle.y)
	buffer.resize(made.size()*16)
	for item in made:
		if not cuts.is_empty() and arena.showcase_edits.affects_point(cuts,item[0]): continue
		var at := Ring.Frame.position(item[0].x,item[0].y-.03,item[0].z);var size: float=item[1]
		var up := Ring.Frame.up(item[0].x);var along := Vector3(up.y,-up.x,0.0)
		var turn := Basis(up,item[2])*Basis(along,up,Vector3.BACK)*Basis.from_scale(Vector3(1.1,size,1.1));var o := at-anchor
		var row := [turn.x.x,turn.y.x,turn.z.x,o.x,turn.x.y,turn.y.y,turn.z.y,o.y,turn.x.z,turn.y.z,turn.z.z,o.z,item[3],item[4],0.0,1.0]
		for k in 16: buffer[count*16+k]=row[k]
		count+=1
	buffer.resize(count*16)
	for i in count: buffer[i*16+14]=(i+.5)/count
	result.count=count;result.buffer=buffer;result.middle=Vector3(middle.x,land.surface_height(middle),middle.y)

var jobs := {}
func grow(cell: Vector2i) -> void:
	var cuts := []
	for cut in arena.destruction.cuts:
		if Rect2(Vector2(cell)*CELL,Vector2.ONE*CELL).grow(60.0).has_point(Vector2(cut.x,cut.z)): cuts.append(cut.duplicate())
	var result := {}
	jobs[cell]={"signature":signature,"result":result,"task":WorkerThreadPool.add_task(compose.bind(cell,cuts,result))}

func finish(cell: Vector2i) -> void:
	var done: Dictionary=jobs[cell];WorkerThreadPool.wait_for_task_completion(done.task);jobs.erase(cell)
	if done.signature!=signature or cells.has(cell): return
	cells[cell]=[]
	var made: Dictionary=done.result
	if made.get("count",0)==0: return
	var draw := MultiMesh.new();draw.transform_format=MultiMesh.TRANSFORM_3D;draw.use_custom_data=true
	draw.mesh=tuft;draw.instance_count=made.count;draw.buffer=made.buffer
	var batch := MultiMeshInstance3D.new();batch.multimesh=draw
	batch.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;batch.extra_cull_margin=1.0
	batch.set_meta("floating_origin_root",true)
	add_child(batch);batch.global_position=Ring.point(made.middle.x,made.middle.y,made.middle.z);cells[cell].append(batch)
	arrivals.add(batch,tuft.surface_get_material(0))
	var eye := Ring.coordinates(arena.camera.global_position)
	thin(cell,Vector2(eye.x,eye.z))

func _exit_tree() -> void:
	for cell in jobs: WorkerThreadPool.wait_for_task_completion(jobs[cell].task)
	jobs.clear()
