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
func apply_and_measure(edit, f, title):
 edit.process_max_usec=0;edit.physics_max_usec=0;edit.worker_usec=0;edit.vegetation_usec=0;edit.finish_usec=0
 var before=Performance.get_monitor(Performance.MEMORY_STATIC)
 var start=Time.get_ticks_usec()
 assert(edit.request_feature(f));await wait_done(edit)
 print("SDF_EDIT_PROFILE ",title," total_ms=",(Time.get_ticks_usec()-start)/1000.0," current_memory_delta_mb=",(Performance.get_monitor(Performance.MEMORY_STATIC)-before)/1048576.0," peak_static_mb=",Performance.get_monitor(Performance.MEMORY_STATIC_MAX)/1048576.0)
 print("PUBLICATION_PROFILE ",title," process_max_ms=",edit.process_max_usec/1000.0," physics_max_ms=",edit.physics_max_usec/1000.0," worker_ms=",edit.worker_usec/1000.0," vegetation_ms=",edit.vegetation_usec/1000.0," finish_ms=",edit.finish_usec/1000.0)
 assert(edit.replace_features([]));await wait_done(edit)
func run():
 Ring.reset_origin()
 var site=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
 var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new()
 arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/showcase-profile-"+str(Time.get_ticks_usec())+".json")
 arena.showcases=Fixtures.new();arena.add_child(arena.showcases);arena.showcases.sites=[site]
 var node=(load("res://assets/showcases/"+site.id+".scn") as PackedScene).instantiate();arena.add_child(node)
 node.position=Ring.point(site.arc,site.base,site.lateral);arena.showcases.instances=[node]
 var edit=Measured.new();arena.add_child(edit);edit.setup(arena)
 await physics_frame;await physics_frame
 var x: float=site.arc+111;var z: float=site.lateral+site.landing[2]+17.3
 var h: float=edit.sites[0].source.surface_height(Vector2(x,z))
 var hill=Recipe.feature("hill",Vector3(x,h,z));hill.radius=12.0;hill.amount=4.0
 await apply_and_measure(edit,hill,"raise radius 12 m, 4 m dose")
 var mountain=Recipe.feature("mountain",Vector3(x,h,z));mountain.radius=32.0;mountain.height=24.0
 await apply_and_measure(edit,mountain,"mountain radius 32 m, height 24 m")
 var tunnel=Recipe.feature("tunnel",Vector3(x-25,h-4,z));tunnel.radius=4.0
 tunnel.end_x=x+25;tunnel.end_y=h-4;tunnel.end_z=z
 await apply_and_measure(edit,tunnel,"tunnel radius 4 m, length 50 m")
 print("SDF_EDIT_PROFILE_DONE");quit()

class Measured extends "res://world/showcase_sdf_edits.gd":
 var process_max_usec=0
 var physics_max_usec=0
 var worker_usec=0
 func _process(delta: float) -> void:
  var started=Time.get_ticks_usec()
  super._process(delta)
  process_max_usec=maxi(process_max_usec,Time.get_ticks_usec()-started)
 func _physics_process(delta: float) -> void:
  var started=Time.get_ticks_usec()
  super._physics_process(delta)
  physics_max_usec=maxi(physics_max_usec,Time.get_ticks_usec()-started)
 func build_jobs(jobs: Array, snapshot: Array) -> Array:
  var started=Time.get_ticks_usec()
  var result=super.build_jobs(jobs,snapshot)
  worker_usec=Time.get_ticks_usec()-started
  return result
 func update_vegetation() -> void:
  var started=Time.get_ticks_usec()
  super.update_vegetation()
  vegetation_usec=Time.get_ticks_usec()-started
 func finish_update() -> void:
  var started=Time.get_ticks_usec()
  super.finish_update()
  finish_usec=Time.get_ticks_usec()-started
 var vegetation_usec=0
 var finish_usec=0
