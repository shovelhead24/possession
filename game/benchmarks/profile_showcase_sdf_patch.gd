extends SceneTree
## Paired meshing timings against exact pre-optimization mesh arrays. All output
## is isolated from the player's edit journal; no scene assets are changed.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Cuts=preload("res://world/terrain_drive_cuts.gd")
const Source=preload("res://world/showcase_height_source.gd")
const Patch=preload("res://world/showcase_sdf_patch.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
const Mountain=preload("res://world/mountain_infill.gd")
const OUT="res://../../sky-test/showcase-patch-profile"
class Fixtures extends Node:
 var sites=[]
 var instances=[]
class Destruction extends RefCounted:
 var save_path=""
 func valid_features(features: Array) -> bool:return Recipe.validate(Recipe.document(features))
class Arena extends Node3D:
 var showcases: Node
 var destruction: RefCounted
 var ready_to_play=true
func _initialize():run.call_deferred()
func run():
 Ring.reset_origin()
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
 var record="--record-reference" in OS.get_cmdline_user_args()
 var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
 var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new()
 arena.destruction.save_path=ProjectSettings.globalize_path(OUT+"/isolated-"+str(Time.get_ticks_usec())+".json")
 var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate()
 arena.add_child(node);node.position=Ring.point(info.arc,info.base,info.lateral)
 arena.showcases=Fixtures.new();arena.add_child(arena.showcases)
 arena.showcases.sites=[info];arena.showcases.instances=[node]
 var edit=Edits.new();arena.add_child(edit);edit.setup(arena)
 var source=edit.sites[0].source
 var x: float=info.arc;var z: float=info.lateral+info.landing[2]+12.3
 var y: float=source.surface_height(Vector2(x,z))
 var hill=Recipe.feature("hill",Vector3(x,y,z));hill.radius=12.0;hill.amount=8.0
 var mountain=Recipe.feature("mountain",Vector3(x,y,z));mountain.radius=32.0;mountain.height=32.0
 var tunnel=Recipe.feature("tunnel",Vector3(x-25,y-5,z));tunnel.radius=4.0
 tunnel.end_x=x+25;tunnel.end_y=y-5;tunnel.end_z=z
 var cases=[["raise12",[hill]],["mountain32",[mountain]],["tunnel50",[tunnel]]]
 for item in cases:
  var results=[];var builders=[];var chunks=[]
  var started=Time.get_ticks_usec();var vertices=0;var triangles=0
  for chunk in edit.sites[0].chunks:
   var affected=false
   for f in item[1]:
    if Cuts.edit_bounds(f).intersects(chunk.bounds):affected=true;break
   if not affected:continue
   var builder=Patch.new();builder.source=source
   var arrays=builder.build(chunk.arrays,info,item[1])
   builders.append(builder);chunks.append(chunk)
   results.append(arrays);vertices+=arrays[Mesh.ARRAY_VERTEX].size();triangles+=arrays[Mesh.ARRAY_INDEX].size()/3
  var elapsed=(Time.get_ticks_usec()-started)/1000.0
  var path=OUT+"/"+item[0]+".bin"
  if record:
   var file=FileAccess.open(path,FileAccess.WRITE);file.store_var(results);file.close()
  else:
   var file=FileAccess.open(path,FileAccess.READ);assert(file!=null,"Missing reference: run --record-reference first")
   var baseline=file.get_var();file.close()
   assert(var_to_bytes(geometry_only(results))==var_to_bytes(geometry_only(baseline)),"Changed mesh arrays for "+item[0])
  print("PATCH_PROFILE ",item[0]," ms=",elapsed," chunks=",results.size()," vertices=",vertices," triangles=",triangles," exact_reference=",not record)
  if not record:
   started=Time.get_ticks_usec()
   var reused=0;var rebuilt=0
   for i in builders.size():
    var cached=builders[i].build(chunks[i].arrays,info,item[1])
    assert(var_to_bytes(cached)==var_to_bytes(results[i]),"Cached cell changed output")
    reused+=builders[i].profile.reused_cells;rebuilt+=builders[i].profile.rebuilt_cells
   print("PATCH_CACHE ",item[0]," ms=",(Time.get_ticks_usec()-started)/1000.0," reused=",reused," rebuilt=",rebuilt)
   assert(reused>0 and rebuilt==0,"Identical recipe did not reuse cells")
   if item[0]=="mountain32":
    var top=y+Mountain.sample(mountain,Vector2(x,z),Mountain.grid(mountain))
    var crater=Recipe.feature("carve",Vector3(x,top,z));crater.radius=3.0
    var next=item[1]+[crater];started=Time.get_ticks_usec();reused=0;rebuilt=0
    var revised=[]
    for i in builders.size():
     revised.append(builders[i].build(chunks[i].arrays,info,next))
     reused+=builders[i].profile.reused_cells;rebuilt+=builders[i].profile.rebuilt_cells
    print("PATCH_APPEND crater_after_mountain ms=",(Time.get_ticks_usec()-started)/1000.0," reused=",reused," rebuilt=",rebuilt)
    assert(reused>0 and rebuilt>0,"Incremental edit must rebuild only touched cells")
    for i in builders.size():
     var fresh=Patch.new();fresh.source=source
     assert(var_to_bytes(revised[i])==var_to_bytes(fresh.build(chunks[i].arrays,info,next)),"Incremental patch differs from a fresh build")
 # Measure actual worker publication and vegetation work as process-frame gaps.
 var previous=Time.get_ticks_usec();var frames=PackedFloat64Array();var started=previous
 assert(edit.request_feature(mountain))
 while edit.busy():
  await process_frame
  var now=Time.get_ticks_usec();frames.append((now-previous)/1000.0);previous=now
 frames.sort()
 print("PATCH_INTEGRATION mountain32 total_ms=",(Time.get_ticks_usec()-started)/1000.0," p95_frame_ms=",frames[floori((frames.size()-1)*.95)]," max_frame_ms=",frames[-1]," frames=",frames.size())
 print("SHOWCASE_PATCH_PROFILE_PASS")
 quit()

# Shading now derives from the sampled lattice. The persistent geometry and
# collision must still reproduce the pre-optimization reference exactly.
func geometry_only(value):
	if not value is Array:return value
	if value.size()==Mesh.ARRAY_MAX and value[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		var copy=value.duplicate();copy[Mesh.ARRAY_NORMAL]=null;return copy
	var result=[]
	for item in value:result.append(geometry_only(item))
	return result
