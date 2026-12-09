extends Node3D
## Shared tree assets, terrain grounding and spatial batches for painted placements.
const Ring = preload("res://world/terrain_drive_ring.gd")
const Assets = preload("res://world/tree_patch_assets.gd")
var arena: Node3D
var variants := {}
var names := []
var candidates: Array[Dictionary]=[]
var batches := {}
var uploaded := {}
var uploaded_fades := {}
var impostor_transitions := {}
var count_limit := 0
var enabled := true
var cursor := 0
var refresh_clock := 0.0
var counts := [0,0,0,0]
var forced_lod := -1
var update_ms := 0.0
var pending_ground := 0
var dirty := true
var last_camera := Vector3(INF,INF,INF)
var checks_per_tick := 8
var retire_empty_batches := false
var shadow_revision := 0
var foliage_budget: RefCounted
var last_forward := Vector3.ZERO

func origin_shifted(delta: Vector3):
	for item in candidates:item.transform.origin-=delta
	last_camera-=delta;dirty=true;uploaded.clear();uploaded_fades.clear()
	# Shifted batch nodes already render correctly. Re-upload on the usual budget.

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena
	# Static instance slots change ownership when LOD buckets change. Interpolating
	# those slots would blend unrelated trees and produces streaks during swaps.
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	if arena.has_method("wilderness_tree_variation") and not "--original-trees" in OS.get_cmdline_user_args():
		variants=preload("res://world/wilderness_tree_assets.gd").new().load_meshes()
	elif arena.has_method("performance_features") and "--pine-trees" in OS.get_cmdline_user_args() and not "--original-trees" in OS.get_cmdline_user_args():
		variants=preload("res://world/performance_tree_assets.gd").new().load_meshes()
	else:
		variants=Assets.new().load_meshes()
	names=variants.keys()
	assert(not names.is_empty(),"Tree assets unavailable")
	print("TREE_ASSET_AUDIT ",JSON.stringify(Assets.audit(variants)))
	# Automatic demonstration placement was removed; authored trees load separately.
	count_limit=0;pending_ground=0

func _physics_process(delta: float) -> void:
	if not arena or not arena.ready_to_play or not enabled: return
	# Refresh only eight candidates/tick. Terrain body identity detects eviction,
	# reload and published edits; no world-wide re-ground on each brush sample.
	for step in mini(checks_per_tick,count_limit):
		var item: Dictionary=candidates[cursor%count_limit];cursor+=1
		var key := Vector2i((item.point/200.0).floor())
		var resident: Dictionary=arena.tile_entries.get(key,{})
		var body_id: int=resident.body.get_instance_id() if not resident.is_empty() else 0
		if body_id!=item.body_id or item.revision<0:
			dirty=true
			item.body_id=body_id;item.revision=0;item.valid=false
			if body_id!=0: ground(item)
		update_collision(item)
	refresh_clock-=delta
	if refresh_clock<=0:
		refresh_clock=.2
		if dirty or arena.camera.position.distance_squared_to(last_camera)>1.0 or (foliage_budget and foliage_budget.enabled and last_forward.dot(-arena.camera.global_basis.z)<.985): update_batches()

func ground(item: Dictionary) -> void:
	var point: Vector2=item.point
	var h: float=arena.source.surface_height(point)
	var estimated := Ring.point(point.x,h,point.y);var up := Ring.up_at(estimated)
	var query := PhysicsRayQueryParameters3D.create(estimated+up*250,estimated-up*250,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		# A newly published physics body may not be queryable until next tick.
		item.revision=-1;return
	if hit.normal.dot(up)<cos(deg_to_rad(38)): return
	item.transform=Transform3D(Ring.tangent_basis(hit.position,item.yaw).scaled(Vector3.ONE*item.height),hit.position-up*.08)
	item.valid=true

func update_collision(item: Dictionary) -> void:
	var near: bool=item.transform.origin.distance_squared_to(arena.vehicle_kit.car.global_position)<80.0*80.0
	var foot: Node=arena.get("on_foot")
	if foot and foot.active: near=near or item.transform.origin.distance_squared_to(foot.global_position)<80.0*80.0
	near=enabled and item.valid and near
	if not near:
		if is_instance_valid(item.body): item.body.queue_free();item.body=null
		return
	if not is_instance_valid(item.body):
		var body := StaticBody3D.new();body.collision_layer=2;body.collision_mask=2
		body.add_to_group("trex_passable_tree") # Original Tyrant rule; other actors still collide.
		var shape := CollisionShape3D.new();var cylinder := CylinderShape3D.new()
		cylinder.radius=maxf(.12,item.height*.022);cylinder.height=item.height*.45
		shape.shape=cylinder;shape.position.y=cylinder.height*.5;body.add_child(shape);add_child(body);item.body=body
	var transform := Transform3D(item.transform.basis.orthonormalized(),item.transform.origin)
	if item.body.transform!=transform: item.body.transform=transform

static func choose_lod(distance: float, previous: int) -> int:
	var boundaries := [22.0,55.0,110.0]
	var desired := 0 if distance<22 else (1 if distance<55 else (2 if distance<110 else 3))
	if previous>=0 and absi(previous-desired)==1:
		var boundary: float=boundaries[mini(previous,desired)]
		if absf(distance-boundary)<4: return previous
	return desired

func update_batches() -> void:
	shadow_revision+=1
	var started := Time.get_ticks_usec();var buckets := {};var fades := {};counts=[0,0,0,0];pending_ground=0
	if dirty and foliage_budget: foliage_budget.invalidate()
	dirty=false;last_camera=arena.camera.position;last_forward=-arena.camera.global_basis.z
	var budget_lods=foliage_budget.select(candidates,count_limit,arena.camera) if foliage_budget and foliage_budget.enabled and forced_lod<0 else PackedInt32Array()
	var edited_lods=arena.get("edited_render_lods")
	for index in count_limit:
		var item: Dictionary=candidates[index]
		if item.revision<0: pending_ground+=1
		if not item.valid or not enabled: continue
		if edited_lods and edited_lods.is_edit_hidden(Vector2i((item.point/200.0).floor())): continue
		var distance_squared: float=foliage_budget.distances[index] if not budget_lods.is_empty() else item.transform.origin.distance_squared_to(last_camera)
		if distance_squared>650.0*650.0: continue
		# Approximate projected size: saplings switch earlier than tall firs.
		item.lod=forced_lod if forced_lod>=0 else (budget_lods[index] if not budget_lods.is_empty() else choose_lod(sqrt(distance_squared)*10.0/item.height,item.lod))
		var render_lod: int=item.lod
		var blend=-1.0
		if forced_lod<0 and item.lod>=2 and variants[names[item.variant]][3].has_meta("wilderness_impostor"):
			var effective=sqrt(distance_squared)*10.0/item.height
			var boundary=110.0
			if not budget_lods.is_empty():
				boundary=95.0
				if sqrt(distance_squared)>=10.0:effective*=foliage_budget.density[index]
			if effective>boundary-8.0 and effective<boundary+8.0:
				render_lod=4;blend=smoothstep(boundary-8.0,boundary+8.0,effective)
		var cell := Vector2i((item.point/(192.0 if item.lod==3 else 96.0)).floor())
		var key := Vector4i(cell.x,cell.y,item.variant,render_lod)
		if not buckets.has(key): buckets[key]=[];fades[key]=[]
		buckets[key].append(item.transform);counts[item.lod]+=1
		if render_lod==4:fades[key].append(Color(0.0,0.0,0.0,blend))
	for key in buckets:
		if not batches.has(key):
			var batch := MultiMeshInstance3D.new();batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			batch.multimesh=MultiMesh.new();batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			if key.w==4:
				batch.multimesh.use_custom_data=true
				if not impostor_transitions.has(key.z):
					var levels: Array=variants[names[key.z]]
					impostor_transitions[key.z]=preload("res://world/wilderness_tree_impostor.gd").prepare_transition(levels[2],levels[3],false,0.0,1.0,true,true)
				batch.multimesh.mesh=impostor_transitions[key.z]
			else:batch.multimesh.mesh=variants[names[key.z]][key.w]
			add_child(batch);batches[key]=batch
	for key in batches.keys():
		var transforms: Array=buckets.get(key,[])
		if retire_empty_batches and transforms.is_empty():
			batches[key].queue_free();batches.erase(key);uploaded.erase(key);uploaded_fades.erase(key);continue
		var previous: Array=uploaded.get(key,[])
		var blend_values: Array=fades.get(key,[])
		var previous_fades: Array=uploaded_fades.get(key,[])
		if previous==transforms and previous_fades==blend_values: continue
		batches[key].position=Vector3.ZERO
		var mm: MultiMesh=batches[key].multimesh
		var resized=mm.instance_count!=transforms.size()
		if resized: mm.instance_count=transforms.size()
		for i in transforms.size():
			if resized or i>=previous.size() or previous[i]!=transforms[i]: mm.set_instance_transform(i,transforms[i])
			if key.w==4 and (resized or i>=previous_fades.size() or previous_fades[i]!=blend_values[i]):mm.set_instance_custom_data(i,blend_values[i])
		uploaded[key]=transforms
		uploaded_fades[key]=blend_values
	update_ms=(Time.get_ticks_usec()-started)/1000.0

func set_enabled(value: bool) -> void:
	enabled=value;visible=value
	for item in candidates:
		if is_instance_valid(item.body): item.body.queue_free();item.body=null
	update_batches()

func set_density(value: int) -> void:
	count_limit=clampi(value,0,candidates.size());cursor=0
	for i in range(count_limit,candidates.size()):
		if is_instance_valid(candidates[i].body): candidates[i].body.queue_free();candidates[i].body=null
	update_batches()

func status() -> String:
	var budget_note=" | slice detail %d density / %d cap" % [foliage_budget.dense_adjusted,foliage_budget.budget_adjusted] if foliage_budget and foliage_budget.enabled and forced_lod<0 else ""
	return "F6 trees %s | %d active | LOD %s | update %.2f ms\nF9 tree view | F10 auto/LOD0/1/2/billboard | F11 120 FPS/uncapped | 8.33 ms target" % ["ON" if enabled else "OFF",count_limit,str(counts),update_ms]+budget_note
