extends Node3D
const Ring=preload("res://world/terrain_drive_ring.gd")
const Store=preload("res://world/grass_paint_store.gd")
const Cuts=preload("res://world/terrain_drive_cuts.gd")
const CELL=32.0
const LIMIT=50000
## Shown to REACH, and to twice that ahead of a moving vehicle.
const REACH=200.0
var heading=preload("res://world/grass_ahead.gd").new()
var arrivals=preload("res://world/grass_arrivals.gd").new()
var redone={}
var store=Store.new()
var arena: Node3D
var names=["clump-a","clump-b","wheat"]
var meshes=[]
var cells={}
var batches={}
var occupied={}
var dirty={}
var queue=[]
var visited={}
var settings={}
var last_point=Vector2(INF,INF)
var released=false
var save_requested=false
var clock=0.0
var support_features={}
var legacy_pending=true
var legacy_queue: Array=[]
var legacy_started=false
func setup(owner_arena):
	arena=owner_arena
	store.path=arena.painted_trees.store.path+".grass.json";store.base=arena.source.base_hash
	for i in 3:
		var mesh=load("res://assets/showcases/grass-card-"+str(i)+".res").duplicate()
		var mat=mesh.surface_get_material(0).duplicate();mesh.surface_set_material(0,mat)
		mat.set_shader_parameter("reach",REACH)
		arena.showcases.register_wind(mat);meshes.append(mesh)
	arena.showcases.set_wind_preset(arena.showcases.wind_preset);arena.showcases.set_wind_direction(30)
	arrivals.setup(arena,meshes.map(func(mesh):return mesh.surface_get_material(0)))
	store.load_saved(names,true);reindex()
static func height_spread(density: float) -> float:
	return lerpf(.10,.55,clampf((density-10.0)/390.0,0.0,1.0))
func busy():return store.active
func cell_at(record):return Vector2i(floori(record.x/CELL),floori(record.z/CELL))
func occupancy(point: Vector2):return Vector2i((point/.35).floor())
func reindex():
	cells.clear();occupied.clear();support_features.clear()
	for record in store.records:
		var cell=cell_at(record)
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(record)
		if supported(record):occupied[occupancy(Vector2(record.x,record.z))]=true
	for cell in batches:dirty[cell]=true
	for cell in cells:dirty[cell]=true
	clock=0
func begin_paint(world_point: Vector3, options: Dictionary) -> bool:
	if busy() or terrain_busy() or legacy_pending:store.notice="Wait for the current stroke / terrain update.";return false
	store.begin();settings=options.duplicate();visited.clear();queue.clear();released=false;last_point=Vector2(INF,INF)
	store.notice="Drag to paint grass. Release to finish one undoable stroke.";enqueue(world_point);return true
func enqueue(world_point: Vector3):
	if not store.active or released:return
	var c=Ring.coordinates(world_point);var point=Vector2(c.x,c.z)
	var step=maxf(.5,settings.radius*.4)
	if last_point.is_finite():
		var distance=last_point.distance_to(point)
		if distance<step:return
		for i in range(1,ceili(distance/step)+1):enqueue_dab(last_point.lerp(point,minf(1,float(i)*step/distance)),c.y)
	else:enqueue_dab(point,c.y)
	last_point=point
func enqueue_dab(point: Vector2, height: float):
	var spacing=sqrt(100.0/settings.density)
	var low=Vector2i(((point-Vector2.ONE*settings.radius)/spacing).floor())
	var high=Vector2i(((point+Vector2.ONE*settings.radius)/spacing).ceil())
	queue.append({"point":point,"height":height,"spacing":spacing,"low":low,"high":high,"x":low.x,"z":low.y})
func release():released=true
func erase_dab(point: Vector2):
	var keep=[]
	for record in store.records:
		if Vector2(record.x,record.z).distance_to(point)>settings.radius:keep.append(record)
	store.records=keep;reindex()
func _physics_process(_delta):
	if terrain_busy():return
	if legacy_pending:recover_legacy_support();return
	if not store.active:return
	for attempt in 64:
		if queue.is_empty():break
		var dab=queue[0]
		if settings.erase:erase_dab(dab.point);queue.pop_front();break
		var grid=Vector2i(dab.x,dab.z);dab.x+=1
		if dab.x>dab.high.x:dab.x=dab.low.x;dab.z+=1
		if dab.z>dab.high.y:queue.pop_front()
		if visited.has(grid):continue
		visited[grid]=true
		var rng=RandomNumberGenerator.new();rng.seed=hash(grid)
		var point=(Vector2(grid)+Vector2(rng.randf_range(.15,.85),rng.randf_range(.15,.85)))*dab.spacing
		if point.distance_to(dab.point)>settings.radius or occupied.has(occupancy(point)):continue
		if store.records.size()>=LIMIT:queue.clear();released=true;store.notice="Grass limit reached (50,000 clumps).";break
		var estimate=Ring.point(point.x,dab.height,point.y);var up=Ring.up_at(estimate)
		var hit=arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(estimate+up*40,estimate-up*80,1))
		if hit.is_empty() or hit.normal.dot(up)<.55:continue
		var c=Ring.coordinates(hit.position)
		var variation=height_spread(settings.density)
		var height=clampf(settings.height*rng.randf_range(1.0-variation,1.0+variation),.05,5.0)
		var species=rng.randi_range(0,2) if settings.species<0 else settings.species
		var record={"id":store.next_id,"x":c.x,"y":c.y,"z":c.z,"height":height,"yaw":rng.randf_range(-PI,PI),"species":names[species]}
		var support=terrain_support(c,cell_at(record))
		if not support.is_empty():record.terrain_support=support
		store.next_id+=1;store.records.append(record);occupied[occupancy(point)]=true
		var cell=cell_at(record)
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(record);dirty[cell]=true
	if released and queue.is_empty():
		store.finish();store.notice="%d grass clumps. Stroke complete." % store.records.size()
		if save_requested:save_requested=false;store.save()
func _process(delta):
	if not arena:return
	heading.update(arena,delta)
	for mesh in meshes:mesh.surface_get_material(0).set_shader_parameter("ahead",heading.world)
	for mat in arena.showcases.grass_cards:mat.set_shader_parameter("ahead",heading.world)
	arrivals.update(delta,heading.world)
	clock-=delta
	if clock>0:return
	clock=.2
	var c=Ring.coordinates(arena.camera.global_position);var centre=Vector2(c.x,c.z)
	var wanted={}
	var most=REACH*(1.0+heading.flat.length_squared())+20.0
	var low=Vector2i(((centre-Vector2.ONE*most)/CELL).floor());var high=Vector2i(((centre+Vector2.ONE*most)/CELL).floor())
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			var cell=Vector2i(x,y)
			if cells.has(cell):wanted[cell]=true
	for cell in batches.keys():
		if not wanted.has(cell) or dirty.has(cell):
			for batch in batches[cell]:batch.queue_free()
			batches.erase(cell)
			# Repainted or re-cut grass is already in view: it must not dissolve in again.
			if wanted.has(cell):redone[cell]=true
	var built=0
	for cell in wanted:
		if batches.has(cell):continue
		build_cell(cell);dirty.erase(cell);built+=1
		if redone.has(cell):redone.erase(cell);continue
		for batch in batches[cell]:arrivals.add(batch,batch.multimesh.mesh.surface_get_material(0))
		if built>=4:break
func showcase_terrain_changed(features: Array):
	# Retain authored records for terrain undo. Only grass anchored to the current
	# local recipe can render or reserve a placement slot; cleared ground can then
	# be painted again, including at positions occupied before the terrain changed.
	var touched_slots={};var neighbors={}
	for cell in cells:
		var area=Rect2(Vector2(cell)*CELL,Vector2.ONE*CELL)
		for f in features:
			if Cuts.edit_bounds(f).intersects(area):
				support_features.erase(cell)
				for r in cells[cell]:
					var slot=occupancy(Vector2(r.x,r.z));occupied.erase(slot);touched_slots[slot]=true
				for x in range(cell.x-1,cell.x+2):
					for z in range(cell.y-1,cell.y+2):neighbors[Vector2i(x,z)]=true
				for r in cells[cell]:
					if supported(r):occupied[occupancy(Vector2(r.x,r.z))]=true
				dirty[cell]=true;break
	# A 0.35 m occupancy square can straddle two 32 m streaming cells. Preserve
	# supported neighbors' reservations when rebuilding only an edited cell.
	for cell in neighbors:
		if not cells.has(cell):continue
		for r in cells[cell]:
			var slot=occupancy(Vector2(r.x,r.z))
			if touched_slots.has(slot) and supported(r):occupied[slot]=true
	clock=0
func terrain_busy() -> bool:
	var edits: Node=arena.get("showcase_edits")
	return arena.destruction.busy() or (edits!=null and edits.busy())
func features_for_cell(cell: Vector2i) -> Array:
	if support_features.has(cell):return support_features[cell]
	var local=[]
	var edits: Node=arena.get("showcase_edits")
	if edits:
		var area=Rect2(Vector2(cell)*CELL,Vector2.ONE*CELL)
		for f in edits.cuts:
			if not Cuts.edit_bounds(f).intersects(area):continue
			# Save/load can change a double by one ULP. Quantise well below the
			# terrain lattice so an equivalent loaded recipe has the same identity.
			var canonical={}
			for key in f:
				if key=="_stroke_id":continue
				var value: Variant=f[key]
				canonical[key]=roundi(float(value)*1000000) if value is float or value is int else value
			local.append({"feature":f,"stamp":JSON.stringify(canonical,"",true).sha256_text()})
	support_features[cell]=local
	return local
func terrain_support(point: Vector3, cell: Vector2i) -> String:
	var edits: Node=arena.get("showcase_edits")
	var stamps=""
	for entry in features_for_cell(cell):
		if edits.affects_point([entry.feature],point):stamps+=entry.stamp
	return stamps.sha256_text() if not stamps.is_empty() else ""
func supported(record: Dictionary) -> bool:
	return record.get("terrain_support","")==terrain_support(Vector3(record.x,record.y,record.z),cell_at(record))
func recover_legacy_support():
	# Earlier saves include attempts painted on an edited surface without any
	# support metadata. Recover only clumps actually resting on today's published
	# collision; old floating/buried clumps remain available for terrain undo.
	if not legacy_started:legacy_queue=store.records.duplicate();legacy_started=true
	var rays=0
	for attempt in 512:
		if legacy_queue.is_empty():break
		var r: Dictionary=legacy_queue.pop_back()
		if r.has("terrain_support"):continue
		var c=Vector3(r.x,r.y,r.z)
		var support=terrain_support(c,cell_at(r))
		if support.is_empty():continue
		var point=Ring.point(c.x,c.y,c.z);var up=Ring.up_at(point)
		var ray=PhysicsRayQueryParameters3D.create(point+up*.2,point-up*.2,1)
		var hit=arena.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.dot(up)>=.55 and absf(Ring.coordinates(hit.position).y-r.y)<=.15:
			r.terrain_support=support
		rays+=1
		if rays>=32:break
	if legacy_queue.is_empty():
		legacy_pending=false;reindex();store.current=store.signature()
func build_cell(cell):
	var anchor=Ring.point((cell.x+.5)*CELL,cells[cell][0].y,(cell.y+.5)*CELL);batches[cell]=[]
	var supported_records=cells[cell].filter(supported)
	for species in 3:
		var records=supported_records.filter(func(r):return r.species==names[species])
		if records.is_empty():continue
		var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=meshes[species];mm.instance_count=records.size()
		for i in records.size():
			var r=records[i];var point=Ring.point(r.x,r.y,r.z)
			var basis=Ring.tangent_basis(point,r.yaw).scaled(Vector3.ONE*r.height/1.2)
			mm.set_instance_transform(i,Transform3D(basis,point-anchor))
			mm.set_instance_custom_data(i,Color(fposmod(r.id*.6180339,1),0,0,1))
		var batch=MultiMeshInstance3D.new();batch.multimesh=mm;add_child(batch);batch.global_position=anchor
		batch.visibility_range_end=REACH*2.0+CELL;batch.extra_cull_margin=2;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batches[cell].append(batch)
func request_save():
	if busy():save_requested=true;release()
	else:store.save()
func undo_paint():store.undo();reindex()
func redo_paint():store.redo();reindex()
func load_paint():
	if store.load_saved(names):legacy_pending=true;legacy_started=false;legacy_queue.clear()
	reindex()
