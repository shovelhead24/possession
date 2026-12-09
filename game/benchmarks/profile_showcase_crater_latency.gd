extends SceneTree
## Uses a read-only copied player recipe and independently stored mesh arrays.
## No live player scene or save is opened. Run --record-reference before a change.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Prepared=preload("res://world/sdf_prepared_recipe.gd")
const Cuts=preload("res://world/terrain_drive_cuts.gd")
const Source=preload("res://world/showcase_height_source.gd")
const Patch=preload("res://world/showcase_sdf_patch.gd")
const OUT="res://../../sky-test/edited-terrain-issues/crater-profile"
func _initialize():run.call_deferred()
func run():
 Ring.reset_origin()
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
 var paired="--paired-reference" in OS.get_cmdline_user_args()
 var legacy=GDScript.new()
 var legacy_prepared=GDScript.new()
 if paired:
  legacy_prepared.source_code=FileAccess.get_file_as_string(OUT+"/sdf_prepared_recipe_before.gd.txt");assert(legacy_prepared.reload()==OK)
  legacy.source_code=FileAccess.get_file_as_string(OUT+"/showcase_sdf_patch_before.gd.txt").replace('const Prepared=preload("res://world/sdf_prepared_recipe.gd")','var Prepared: GDScript')
  assert(legacy.reload()==OK)
 var record="--record-reference" in OS.get_cmdline_user_args()
 var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
 var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate()
 root.add_child(node);node.position=Ring.point(info.arc,info.base,info.lateral)
 var source=Source.new();assert(source.load_site(info,node))
 var features=JSON.parse_string(FileAccess.get_file_as_string("res://../../sky-test/edited-terrain-issues/terrain-drive-edits.json.showcases.json")).features
 var point=Vector2(9997.3,9292.1)
 var prepared=Prepared.prepare(features)
 var low=source.surface_height(point)-20;var high=low+200
 for i in 30:
  var mid=(low+high)*.5
  if Prepared.compose(Vector3(point.x,mid,point.y),mid-source.surface_height(point),features,prepared)<0:low=mid
  else:high=mid
 var crater=Recipe.feature("carve",Vector3(point.x,high,point.y));crater.radius=3.0
 print("CRATER_FIXTURE features=",features.size()," position=",crater.x,",",crater.y,",",crater.z)
 var chunks=[]
 for child in node.get_children():
  if not child is MeshInstance3D or child.material_override or not child.mesh:continue
  var arrays=child.mesh.surface_get_arrays(0)
  var bounds=Rect2();var first=true
  for uv in arrays[Mesh.ARRAY_TEX_UV]:
   var p=Vector2(info.arc,info.lateral)+uv
   if first:bounds=Rect2(p,Vector2.ZERO);first=false
   else:bounds=bounds.expand(p)
  if Cuts.edit_bounds(crater).intersects(bounds):chunks.append(arrays)
 var hill=Recipe.feature("hill",Vector3(point.x,source.surface_height(point),point.y));hill.radius=12.0;hill.amount=12.0
 var mountain=Recipe.feature("mountain",Vector3(point.x,source.surface_height(point),point.y));mountain.radius=32.0;mountain.height=32.0
 var tunnel=Recipe.feature("tunnel",Vector3(point.x-25,source.surface_height(point)-3,point.y));tunnel.radius=4.0
 tunnel.end_x=point.x+25;tunnel.end_y=tunnel.y;tunnel.end_z=point.y
 var cases=[["unedited",[]],["hill12",[hill]],["mountain32",[mountain]],["tunnel50",[tunnel]],["player44",features]]
 if paired:cases=[["player44",features]]
 if "--validate-normals" in OS.get_cmdline_user_args():cases=[["player44",features]]
 var modes=["reference","current"] if paired else ["current"]
 for mode in modes:
  print("CRATER_MODE ",mode)
  for fixture in cases:
   var builders=[];var initial=[];var started=Time.get_ticks_usec()
   for arrays in chunks:
    var builder=legacy.new() if mode=="reference" else Patch.new();builder.source=source;builders.append(builder)
    if mode=="reference":builder.Prepared=legacy_prepared
    initial.append(builder.build(arrays,info,fixture[1]))
   print("CRATER_INITIAL ",fixture[0]," ms=",(Time.get_ticks_usec()-started)/1000.0," chunks=",chunks.size())
   validate_normals(initial,chunks)
   var snapshots=[]
   for repeat in 3:
    var next: Array=fixture[1].duplicate(true)
    for i in repeat+1:
     var impact=crater.duplicate(true);impact.x+=i*.8;next.append(impact)
    var results=[];var profiles=[];started=Time.get_ticks_usec()
    for i in builders.size():
     results.append(builders[i].build(chunks[i],info,next));profiles.append(builders[i].profile.duplicate(true))
    print("CRATER_APPEND ",fixture[0]," repeat=",repeat," ms=",(Time.get_ticks_usec()-started)/1000.0," profiles=",profiles)
    validate_normals(results,chunks)
    snapshots.append(results)
   var path=OUT+"/"+fixture[0]+".bin"
   if record:
    var file=FileAccess.open(path,FileAccess.WRITE);file.store_var([initial,snapshots]);file.close()
   else:
    var file=FileAccess.open(path,FileAccess.READ);assert(file!=null,"Record pre-change meshes first")
    var baseline=file.get_var();file.close()
    assert(var_to_bytes(geometry_only(initial))==var_to_bytes(geometry_only(baseline[0])),"Changed initial "+fixture[0])
    assert(var_to_bytes(geometry_only(snapshots))==var_to_bytes(geometry_only(baseline[1])),"Changed crater meshes "+fixture[0])
    print("CRATER_GEOMETRY_EXACT ",fixture[0]," true")
 print("CRATER_LATENCY_PROFILE_PASS");quit()

# Shading now derives from the sampled lattice. The persistent geometry and
# collision must still reproduce the pre-optimization reference exactly.
func geometry_only(value):
 if not value is Array:return value
 if value.size()==Mesh.ARRAY_MAX and value[Mesh.ARRAY_VERTEX] is PackedVector3Array:
  var copy=value.duplicate();copy[Mesh.ARRAY_NORMAL]=null;return copy
 var result=[]
 for item in value:result.append(geometry_only(item))
 return result
func validate_normals(results,bases):
 var seen={};var shared=0;var worst=0.0
 for chunk in results.size():
  var a=results[chunk];var count=bases[chunk][Mesh.ARRAY_VERTEX].size()
  for i in range(count,a[Mesh.ARRAY_VERTEX].size()):
   var normal: Vector3=a[Mesh.ARRAY_NORMAL][i]
   assert(normal.is_finite() and absf(normal.length()-1)<.001,"Invalid sampled-field normal")
   var key: Vector3=a[Mesh.ARRAY_VERTEX][i].snappedf(.0001)
   if seen.has(key):
    shared+=1;worst=maxf(worst,normal.distance_to(seen[key]))
   else:seen[key]=normal
 assert(worst<.01,"Edited cell boundary has inconsistent shading normals: "+str(worst))
 print("CRATER_NORMALS shared=",shared," max_delta=",worst)
