extends SceneTree
## Isolated in-memory editing regression on accepted showcase terrain.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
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
func _initialize():
 create_timer(180).timeout.connect(func():push_error("SDF_TOOLS_TIMEOUT");quit(1))
 run.call_deferred()
func wait_done(edit):
 var deadline=Time.get_ticks_msec()+90000
 while edit.busy() and Time.get_ticks_msec()<deadline:await process_frame
 assert(not edit.busy(),"SDF update timed out")
 await physics_frame;await physics_frame
func height(arena,point):
 var up=Ring.up_at(point)
 var hit=arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+up*40,point-up*40,1))
 assert(not hit.is_empty(),"Missing terrain collision")
 return Ring.coordinates(hit.position).y
func run():
 Ring.reset_origin()
 var site=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
 var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new()
 arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/showcase-tools-"+str(Time.get_ticks_usec())+".json")
 arena.showcases=Fixtures.new();arena.add_child(arena.showcases);arena.showcases.sites=[site]
 var node=(load("res://assets/showcases/"+site.id+".scn") as PackedScene).instantiate();arena.add_child(node)
 node.position=Ring.point(site.arc,site.base,site.lateral);arena.showcases.instances=[node]
 var edit=Edits.new();arena.add_child(edit);edit.setup(arena)
 await physics_frame;await physics_frame
 var x: float=site.arc;var z: float=site.lateral+site.landing[2]+12.3
 var source=edit.sites[0].source;var base: float=source.surface_height(Vector2(x,z))
 var p=Ring.point(x,base,z);var initial=height(arena,p)
 var hill=Recipe.feature("hill",Vector3(x,base,z));hill.radius=5.0;hill.amount=5.0
 assert(edit.request_feature(hill));await wait_done(edit)
 var raised=height(arena,p);assert(raised-initial>3.0,"Raise did not lift physical terrain")
 var left=height(arena,Ring.point(x-.15,base,z));var right=height(arena,Ring.point(x+.15,base,z))
 assert(absf(left-right)<1.0,"Raised seam is discontinuous")
 var boundary=Ring.point(x+25.0,base,z)
 assert(absf(height(arena,boundary)-source.surface_height(Vector2(x+25.0,z)))<.15,"Unchanged cell boundary moved or has a hole")
 for chunk in edit.sites[0].chunks:
  if chunk.bounds.has_point(Vector2(x-1,z)) or chunk.bounds.has_point(Vector2(x+1,z)):
   var arr=chunk.visual.mesh.surface_get_arrays(0)
   assert(arr[Mesh.ARRAY_VERTEX].size()==arr[Mesh.ARRAY_TEX_UV].size() and arr[Mesh.ARRAY_VERTEX].size()==arr[Mesh.ARRAY_COLOR].size() and arr[Mesh.ARRAY_VERTEX].size()==arr[Mesh.ARRAY_TEX_UV2].size(),"Edited shader attributes do not match geometry")
 edit.undo();await wait_done(edit);assert(absf(height(arena,p)-initial)<.1,"Undo did not restore ground")
 edit.redo();await wait_done(edit);assert(height(arena,p)-initial>3.0,"Redo did not restore hill")
 assert(edit.replace_features([]));await wait_done(edit)
 var lower=Recipe.feature("lower",Vector3(x,base,z));lower.radius=5.0;lower.amount=4.0
 assert(edit.request_feature(lower));await wait_done(edit)
 assert(initial-height(arena,p)>2.0,"Lower did not depress physical terrain")
 assert(edit.replace_features([]));await wait_done(edit)
 var mountain=Recipe.feature("mountain",Vector3(x,base,z));mountain.radius=5.0;mountain.height=8.0;mountain.erosion_steps=0
 assert(edit.request_feature(mountain));await wait_done(edit)
 assert(height(arena,p)-initial>.3,"Mountain generator did not raise physical terrain")
 assert(edit.replace_features([]));await wait_done(edit)
 var tunnel=Recipe.feature("tunnel",Vector3(x-10,base-4.0,z));tunnel.radius=3.0
 tunnel.end_x=x+10;tunnel.end_y=base-4.0;tunnel.end_z=z
 assert(edit.request_feature(tunnel));await wait_done(edit)
 var up=Ring.up_at(p)
 var query=PhysicsRayQueryParameters3D.create(Ring.point(x,base-4,z),Ring.point(x,base-15,z),1)
 query.hit_back_faces=true
 var floor_hit=arena.get_world_3d().direct_space_state.intersect_ray(query)
 assert(not floor_hit.is_empty(),"Tunnel has no physical floor")
 var tunnel_floor=Ring.coordinates(floor_hit.position).y
 assert(base-tunnel_floor>5.5,"Tunnel did not produce a subterranean opening")
 var oversized=Recipe.feature("hill",Vector3(x,base,z));oversized.radius=33.0;oversized.amount=1.0
 assert(not edit.request_feature(oversized) and "32 m" in edit.notice,"Oversized brush was not clearly rejected")
 var high=Recipe.feature("mountain",Vector3(x,base,z));high.radius=10;high.height=33
 assert(not edit.request_feature(high) and "32 m" in edit.notice,"Oversized mountain was not clearly rejected")
 var max_tunnel=tunnel.duplicate(true);max_tunnel.x=x-52;max_tunnel.end_x=x+52
 assert(edit.valid_feature(max_tunnel),"A 100 m tunnel selection plus entrance padding was rejected")
 var long_tunnel=tunnel.duplicate(true);long_tunnel.end_x=x+120
 assert(not edit.request_feature(long_tunnel) and "100 m" in edit.notice,"Oversized tunnel was not clearly rejected")
 var invalid={"schema":1,"frame":"terrain-drive-ring-metres","bases":edit.hashes(),"features":[oversized]}
 var text=JSON.stringify(invalid)
 var file=FileAccess.open(edit.save_path,FileAccess.WRITE);file.store_string(text);file.close()
 assert(not edit.load_edits(),"Invalid saved recipe was accepted")
 assert(FileAccess.get_file_as_string(edit.save_path)==text and edit.cuts.size()==1,"Invalid save or current terrain was changed")
 print("SHOWCASE_SDF_TOOLS_PASS rise=",raised-initial," tunnel_depth=",base-tunnel_floor," seam, untouched boundary, UV/color, undo/redo")
 quit()
