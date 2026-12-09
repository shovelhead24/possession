extends Node
## Independent edit journal for the four accepted showcase bases.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Compact=preload("res://world/terrain_drive_recipe.gd")
const Cuts=preload("res://world/terrain_drive_cuts.gd")
const Source=preload("res://world/showcase_height_source.gd")
const Patch=preload("res://world/showcase_sdf_patch.gd")
var arena: Node3D
var sites: Array=[]
var cuts: Array=[]
var pending: Array=[]
var worker: Thread
var prepared: Array=[]
var staged: Array=[]
var activate=false
var replacement: Array=[]
var replacing=false
var completed=0
var revision=0
var applied_revision=0
var stroke_serial=0
var last_group=-1
var undo_stack: Array=[]
var redo_stack: Array=[]
var notice="Ready"
var save_path="user://terrain-drive-edits.json.showcases.json"
var saved_signature="[]"
var current_signature="[]"
var working_features: Array=[]
var changed_features: Array=[]
var active_brushes={}
var preview_keys={}
var last_profiles: Array=[]
var before_cuts: Array=[]
var before_undo: Array=[]
var before_redo: Array=[]
var hidden_instances=[]
var hidden_shapes=[]
const BUILDER_LIMIT=8
const STAGE_BUDGET_USEC=2000
# Owned only by the one terrain worker. Keeping a bounded set of builders
# lets their unchanged cell patches survive consecutive brush/explosion jobs.
var builders={}
var builder_order: Array=[]

func setup(owner: Node3D) -> void:
 arena=owner
 save_path=arena.destruction.save_path+".showcases.json"
 for i in arena.showcases.instances.size():
  var info: Dictionary=arena.showcases.sites[i]
  var node: Node3D=arena.showcases.instances[i]
  var source=Source.new()
  if not source.load_site(info,node):
   push_error("Showcase SDF disabled: could not read accepted base "+str(info.id));sites.clear();return
  var chunks=[];var scatter=collect_scatter(node);var last_visual: MeshInstance3D=null
  for child in node.get_children():
   if child is MeshInstance3D and not child.material_override and child.mesh:
    last_visual=child
   elif child is StaticBody3D and child.collision_layer==1 and last_visual and child.get_child_count()>0:
    var shape=child.get_child(0)
    if not shape is CollisionShape3D:continue
    var arrays=last_visual.mesh.surface_get_arrays(0)
    var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
    var min_uv=Vector2(INF,INF);var max_uv=Vector2(-INF,-INF)
    for p in uv:min_uv=min_uv.min(p);max_uv=max_uv.max(p)
    chunks.append({"visual":last_visual,"shape":shape,"arrays":arrays,"material":last_visual.mesh.surface_get_material(0),"bounds":Rect2(Vector2(info.arc,info.lateral)+min_uv,max_uv-min_uv)})
    last_visual=null
  if chunks.size()!=64:
   push_error("Showcase SDF disabled: terrain chunks are incomplete for "+str(info.id));sites.clear();return
  sites.append({"info":info,"node":node,"source":source,"chunks":chunks,"scatter":scatter})
 if FileAccess.file_exists(save_path):load_edits(true)

func collect_scatter(node: Node3D) -> Array:
 var result=[];var last_scatter={}
 for child in node.get_children():
  if child is MultiMeshInstance3D:
   if child.has_meta("forest_rare_pool"):continue
   var linked=child.get_meta("forest_shared_body") if child.has_meta("forest_shared_body") else null
   var bounds: Rect2=child.get_meta("forest_bounds") if child.has_meta("forest_bounds") else scatter_bounds(child)
   var entry={"visual":child,"body":linked,"bounds":bounds};result.append(entry)
   last_scatter={} if child.has_meta("forest_bounds") else entry
  elif child is StaticBody3D and child.collision_layer==2:
   if child.has_meta("forest_owned_body"):
    result.append({"visual":null,"body":child,"bounds":child.get_meta("forest_bounds")});last_scatter={}
   elif not last_scatter.is_empty():last_scatter.body=child;last_scatter={}
 return result

func refresh_scatter() -> void:
 for site in sites:site.scatter=collect_scatter(site.node)

func restore_vegetation_masks() -> void:
 for record in hidden_instances:
  if is_instance_valid(record.node):record.node.multimesh.set_instance_transform(record.index,record.transform)
 for shape in hidden_shapes:
  if is_instance_valid(shape):shape.disabled=false
 hidden_instances.clear();hidden_shapes.clear()

func scatter_bounds(node: MultiMeshInstance3D) -> Rect2:
 # The engine computes the MultiMesh AABB from the original instance transforms.
 # Cache it before hiding anything so later edits can cheaply skip distant batches.
 var box=node.get_aabb()
 var area=Rect2()
 var first=true
 for x in [box.position.x,box.end.x]:
  for y in [box.position.y,box.end.y]:
   for z in [box.position.z,box.end.z]:
    var coord=Ring.coordinates(node.to_global(Vector3(x,y,z)))
    var point=Vector2(coord.x,coord.z)
    if first:area=Rect2(point,Vector2.ZERO);first=false
    else:area=area.expand(point)
 return area.grow(2.0)
func owner_for(point: Vector2) -> int:
 for i in sites.size():
  var info: Dictionary=sites[i].info
  if absf(point.x-float(info.arc))<2400 and absf(point.y-float(info.lateral))<2400:return i
 return -1
func begin_stroke() -> int:
 stroke_serial+=1;return stroke_serial
func busy() -> bool:return worker!=null or not pending.is_empty() or replacing or not prepared.is_empty() or not staged.is_empty() or activate or (not preview_keys.is_empty() and active_brushes.is_empty())
func set_brush_active(id: int, active: bool) -> void:
 if active:active_brushes[id]=true
 else:active_brushes.erase(id)
func editing() -> bool:return busy()
func unsaved() -> bool:return busy() or current_signature!=saved_signature
func signature(value: Array) -> String:return JSON.stringify(JSON.parse_string(JSON.stringify(value,"",true,true)),"",true,true)
func valid_feature(f: Dictionary) -> bool:
 if not arena.destruction.valid_features([f]):notice="Unsupported terrain tool settings.";return false
 if f.radius>32:notice="Showcase brush radius is limited to 32 m.";return false
 if f.kind=="mountain" and f.height>32:notice="Showcase mountain height is limited to 32 m.";return false
 if f.kind=="tunnel" and f.has("end_x") and Vector3(f.x,f.y,f.z).distance_to(Vector3(f.end_x,f.end_y,f.end_z))>104:
  # The editor extends each picked endpoint by 2 m to open the entrances.
  notice="Showcase tunnels are limited to 100 m between selected points.";return false
 var i=owner_for(Vector2(f.x,f.z))
 if i<0:notice="No editable showcase at this point.";return false
 var info: Dictionary=sites[i].info
 var bounds=Cuts.edit_bounds(f)
 var safe=Rect2(Vector2(info.arc-2375,info.lateral-2375),Vector2.ONE*4750)
 if not safe.encloses(bounds):notice="Stay inside this landscape while editing.";return false
 return true
func request_crater(point: Vector3, radius: float) -> bool:
 if not point.is_finite() or radius<1 or radius>4:return false
 var f=Recipe.feature("carve",Ring.coordinates(point));f.radius=radius
 return request_feature(f)
func request_feature(feature: Dictionary, group:=0) -> bool:
 if replacing or pending.size()>=32:notice="Terrain update busy; try again.";return false
 if not valid_feature(feature):return false
 var incoming=feature.duplicate(true);incoming._stroke_id=group
 if feature.kind in ["hill","lower"] and feature.has("amount"):
  for i in range(pending.size()-1,-1,-1):
   if int(pending[i].get("_stroke_id",0))!=group:break
   var merged=Compact.compact([pending[i],incoming])
   if merged.size()==1:merged[0]._stroke_id=group;pending[i]=merged[0];return true
 if cuts.size()+pending.size()>=2048:notice="Terrain edit limit reached.";return false
 pending.append(incoming);notice="Updating landscape; nearby vegetation is cleared.";return true
func replace_features(next: Array, remember:=true) -> bool:
 if busy():notice="Wait for terrain to finish.";return false
 for f in next:
  if not valid_feature(f):notice="Invalid terrain recipe; current landscape retained.";return false
 if next.size()>2048:return false
 if remember:undo_stack.append(cuts.duplicate(true));redo_stack.clear()
 replacement=next.duplicate(true);replacing=true;last_group=-1;return true
func undo() -> void:
 if busy():notice="Wait for terrain to finish.";return
 if undo_stack.is_empty():notice="Nothing to undo.";return
 redo_stack.append(cuts.duplicate(true));replace_features(undo_stack.pop_back(),false)
func redo() -> void:
 if busy():notice="Wait for terrain to finish.";return
 if redo_stack.is_empty():notice="Nothing to redo.";return
 undo_stack.append(cuts.duplicate(true));replace_features(redo_stack.pop_back(),false)
func hashes() -> Dictionary:
 var result={}
 for site in sites:result[site.info.id]=site.source.base_hash
 return result
func save_edits() -> bool:
 if busy():notice="Wait for terrain to finish.";return false
 var file=FileAccess.open(save_path+".pending",FileAccess.WRITE)
 if not file:notice="Could not save landscape edits.";return false
 file.store_string(JSON.stringify({"schema":1,"frame":"terrain-drive-ring-metres","bases":hashes(),"features":cuts},"\t",true,true));file.flush()
 var error=file.get_error();file.close()
 if error!=OK:notice="Save failed; previous save retained.";return false
 if FileAccess.file_exists(save_path) and DirAccess.copy_absolute(save_path,save_path+".bak")!=OK:notice="Save backup failed.";return false
 if DirAccess.rename_absolute(save_path+".pending",save_path)!=OK:notice="Could not install save.";return false
 saved_signature=current_signature;notice="Saved landscape edits.";return true
func load_edits(initial:=false) -> bool:
 if busy():notice="Wait for terrain to finish.";return false
 if not FileAccess.file_exists(save_path):notice="No saved landscape edits.";return false
 var doc=JSON.parse_string(FileAccess.get_file_as_string(save_path))
 if not doc is Dictionary or doc.get("schema")!=1 or doc.get("frame")!="terrain-drive-ring-metres" or doc.get("bases")!=hashes() or not doc.get("features") is Array:
  notice="Landscape save is invalid or its base changed; retained current terrain.";return false
 for f in doc.features:
  if not valid_feature(f):notice="Invalid landscape edit; retained current terrain.";return false
 if doc.features.size()>2048:return false
 if not replace_features(Compact.compact(doc.features),not initial):return false
 saved_signature=signature(Compact.compact(doc.features));return true
func build_jobs(jobs: Array, snapshot: Array) -> Array:
 var out=[]
 for job in jobs:
  var key=Vector3i(job.site,job.chunk,1 if job.get("preview",false) else 0)
  if not builders.has(key):
   var created=Patch.new();created.source=job.source;builders[key]=created
  builder_order.erase(key);builder_order.append(key)
  while builder_order.size()>BUILDER_LIMIT:builders.erase(builder_order.pop_front())
  var builder: RefCounted=builders[key]
  builder.spacing=5.0 if job.get("preview",false) else 1.25
  var result=builder.build(job.arrays,job.info,snapshot)
  # Build the collision acceleration structure privately on the worker,
  # rather than blocking a rendered frame with Mesh.create_trimesh_shape().
  var vertices: PackedVector3Array=result[Mesh.ARRAY_VERTEX]
  var indices: PackedInt32Array=result[Mesh.ARRAY_INDEX]
  var faces=PackedVector3Array();faces.resize(indices.size())
  # Match Mesh.create_trimesh_shape's TriangleMesh vertex welding exactly
  # (Godot 4.5.1 core/math/triangle_mesh.cpp snaps at 0.0001 m).
  for i in indices.size():faces[i]=vertices[indices[i]].snappedf(.0001)
  var collision=ConcavePolygonShape3D.new();collision.set_faces(faces)
  # Register the private body's shape on this worker too. Assigning a large
  # shape to a live body at the swap would still block the physics tick.
  var body=StaticBody3D.new();body.collision_layer=0;body.collision_mask=0
  var shape=CollisionShape3D.new();shape.shape=collision;body.add_child(shape)
  out.append({"site":job.site,"chunk":job.chunk,"arrays":result,"collision":collision,"body":body,"shape":shape,"preview":job.get("preview",false),"profile":builder.profile.duplicate()})
 return out
func _process(_delta: float) -> void:
 if not arena or not arena.ready_to_play:return
 if worker:
  if worker.is_alive():return
  var generated: Variant=worker.wait_to_finish();worker=null
  if not generated is Array:fail_update();return
  prepared=generated
  last_profiles=[]
  for item in generated:last_profiles.append(item.profile)
  if prepared.is_empty():finish_update();return
 if not prepared.is_empty():
  # Small brush jobs need not spend a frame joining, another per chunk, then
  # another waiting to activate. Stage ready chunks immediately within a budget.
  var stage_start=Time.get_ticks_usec()
  while not prepared.is_empty():
   var result: Dictionary=prepared.pop_front()
   var chunk: Dictionary=sites[result.site].chunks[result.chunk]
   var mesh=ArrayMesh.new()
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result.arrays)
   if mesh.get_surface_count()!=1:discard_jobs([result]);fail_update();return
   mesh.surface_set_material(0,chunk.material)
   if not result.collision:discard_jobs([result]);fail_update();return
   sites[result.site].node.add_child(result.body)
   result.mesh=mesh;staged.append(result)
   if Time.get_ticks_usec()-stage_start>=STAGE_BUDGET_USEC:break
  if prepared.is_empty():activate=true
  return
 if activate:return
 var refining=pending.is_empty() and not replacing and active_brushes.is_empty() and not preview_keys.is_empty()
 if pending.is_empty() and not replacing and not refining:return
 var old=cuts.duplicate(true);var affected=[]
 before_cuts=old.duplicate(true);before_undo=undo_stack.duplicate(true);before_redo=redo_stack.duplicate(true)
 var preview=false
 if refining:
  affected=[]
 elif replacing:
  affected=old+replacement;cuts=replacement;replacement=[];replacing=false;last_group=-1
 else:
  var group=int(pending[0].get("_stroke_id",0));var batch=[]
  preview=active_brushes.has(group)
  while not pending.is_empty() and int(pending[0].get("_stroke_id",0))==group:batch.append(pending.pop_front())
  if group==0 or group!=last_group:
   undo_stack.append(old);redo_stack.clear()
   if undo_stack.size()>64:undo_stack.pop_front()
  last_group=group;affected=batch;cuts=Compact.compact(cuts+batch)
 var jobs=[]
 for i in sites.size():
  var site: Dictionary=sites[i]
  for j in site.chunks.size():
   var chunk: Dictionary=site.chunks[j]
   var needs=refining and preview_keys.has(Vector2i(i,j))
   for f in affected:
    if Cuts.edit_bounds(f).intersects(chunk.bounds):needs=true;break
   if needs:jobs.append({"site":i,"chunk":j,"source":site.source,"arrays":chunk.arrays,"info":site.info,"preview":preview})
 changed_features=[]
 for i in maxi(old.size(),cuts.size()):
  if i<old.size() and i<cuts.size() and old[i]==cuts[i]:continue
  if i<old.size():changed_features.append(old[i])
  if i<cuts.size():changed_features.append(cuts[i])
 working_features=cuts.duplicate(true);revision+=1
 if jobs.is_empty():finish_update();return
 worker=Thread.new()
 if worker.start(build_jobs.bind(jobs,working_features))!=OK:
  worker=null;fail_update()
func _physics_process(_delta: float) -> void:
 if not activate:return
 for result in staged:
  var chunk: Dictionary=sites[result.site].chunks[result.chunk]
  var old_body: StaticBody3D=chunk.shape.get_parent()
  old_body.collision_layer=0;old_body.collision_mask=0
  result.body.collision_layer=1
  chunk.visual.mesh=result.mesh;chunk.shape=result.shape
  var key=Vector2i(result.site,result.chunk)
  if result.preview:preview_keys[key]=true
  else:preview_keys.erase(key)
  old_body.queue_free()
 staged.clear();activate=false;finish_update()
func discard_jobs(jobs: Array) -> void:
 for job in jobs:
  if not job.has("body") or not is_instance_valid(job.body):continue
  if job.body.is_inside_tree():job.body.queue_free()
  else:job.body.free()
func fail_update() -> void:
 cuts=before_cuts;undo_stack=before_undo;redo_stack=before_redo
 discard_jobs(prepared);discard_jobs(staged)
 prepared.clear();staged.clear();activate=false
 notice="Landscape update failed; previous visual and collision retained."
func finish_update() -> void:
 applied_revision=revision
 completed=cuts.size();current_signature=signature(cuts);notice="Landscape updated; nearby vegetation cleared. Water remains at its original level."
 update_vegetation()
 var painted_grass: Node=arena.get("painted_grass")
 if painted_grass and painted_grass.has_method("showcase_terrain_changed"):painted_grass.showcase_terrain_changed(changed_features)
func update_vegetation() -> void:
 restore_vegetation_masks()
 var showcases=arena.get("showcases")
 var forest=showcases.get("forest_mix") if showcases else null
 if forest:forest.update_rare_masks(self,cuts)
 if cuts.is_empty():return
 var seen_bodies={}
 for site in sites:
  var local_features=[]
  for f in cuts:
   if owner_for(Vector2(f.x,f.z))==sites.find(site):local_features.append(f)
  if local_features.is_empty():continue
  for batch in site.scatter:
   var batch_features=[]
   for f in local_features:
    if Cuts.edit_bounds(f).intersects(batch.bounds):batch_features.append(f)
   if batch_features.is_empty():continue
   var child: MultiMeshInstance3D=batch.visual
   if child:
    var authored: Array=child.get_meta("forest_authored_transforms") if child.has_meta("forest_authored_transforms") else []
    for i in child.multimesh.instance_count:
     var xf: Transform3D=authored[i] if not authored.is_empty() else child.multimesh.get_instance_transform(i)
     if affects_point(batch_features,Ring.coordinates(child.to_global(xf.origin))):
      hidden_instances.append({"node":child,"index":i,"transform":xf})
      xf.basis=Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO);child.multimesh.set_instance_transform(i,xf)
   var body: StaticBody3D=batch.body
   if body and not seen_bodies.has(body.get_instance_id()):
    seen_bodies[body.get_instance_id()]=true
    for shape in body.get_children():
     if shape is CollisionShape3D and not shape.disabled and affects_point(batch_features,Ring.coordinates(shape.global_position)):
      hidden_shapes.append(shape);shape.disabled=true
func affects_point(features: Array, point: Vector3) -> bool:
 for f in features:
  var q=Vector2(point.x-f.x,point.z-f.z)
  if f.kind=="tunnel" and f.has("end_x"):
   var axis=Vector2(f.end_x-f.x,f.end_z-f.z)
   var t=clampf(q.dot(axis)/maxf(axis.length_squared(),.001),0,1)
   if (q-axis*t).length()<=float(f.radius)+2:return true
  elif q.length()<=float(f.radius)*maxf(1.0,float(f.get("aspect",1)))+2:return true
 return false
func _exit_tree() -> void:
 if worker:
  var unfinished: Variant=worker.wait_to_finish();worker=null
  if unfinished is Array:discard_jobs(unfinished)
 discard_jobs(prepared);discard_jobs(staged)
