extends SceneTree
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/"
class Showcases extends Node:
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
 create_timer(180).timeout.connect(func():push_error("VISUAL_TIMEOUT");quit(1))
 run.call_deferred()
func idle(edit):
 while edit.busy():await process_frame
 await physics_frame;await physics_frame
func capture(filename):
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OUT+filename)
func run():
 root.size=Vector2i(1366,768);Ring.reset_origin()
 var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
 var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new()
 arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/visual-standalone-"+str(Time.get_ticks_usec())+".json")
 arena.showcases=Showcases.new();arena.add_child(arena.showcases);arena.showcases.sites=[info]
 var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate();arena.add_child(node)
 node.position=Ring.point(info.arc,info.base,info.lateral);arena.showcases.instances=[node]
 var edit=Edits.new();arena.add_child(edit);edit.setup(arena)
 var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.45,.55,.65)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.75,.75,.75);env.environment.ambient_light_energy=.6;arena.add_child(env)
 var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,30,0);sun.shadow_enabled=true;arena.add_child(sun)
 var source=edit.sites[0].source
 var origin=Vector2(info.arc+6.0,info.lateral-880.0)
 var camera=Camera3D.new();arena.add_child(camera);camera.current=true;camera.fov=65
 var camera_ground=source.surface_height(origin)
 camera.global_position=Ring.point(origin.x,camera_ground+13,origin.y)
 var target=Vector2(info.arc+6,info.lateral-785)
 camera.look_at(Ring.point(target.x,source.surface_height(target),target.y),Ring.up_at(camera.global_position))
 await physics_frame;await physics_frame;await capture("sdf-track-fixed-before.png")
 var point=Vector2(info.arc+6,info.lateral-850)
 var h=source.surface_height(point)
 var feature=Recipe.feature("hill",Vector3(point.x,h,point.y));feature.radius=12.0;feature.amount=4.0
 assert(edit.request_feature(feature));await idle(edit);await capture("sdf-track-fixed-after.png")
 var saved_instances=edit.hidden_instances.duplicate(true);var saved_shapes=edit.hidden_shapes.duplicate()
 print("SCATTER_FIXED_HIDDEN ",saved_instances.size()," instances; ",saved_shapes.size()," shapes")
 assert(not saved_instances.is_empty(),"Expected grass in terrain edit footprint")
 sun.shadow_enabled=false;await capture("sdf-track-fixed-no-shadows.png")
 var mat: ShaderMaterial=edit.sites[0].chunks[0].material
 assert(mat.get_shader_parameter("tracks_enabled"))
 mat.set_shader_parameter("tracks_enabled",false);await capture("sdf-track-fixed-no-mask.png")
 mat.set_shader_parameter("tracks_enabled",true)
 edit.undo();await idle(edit);await capture("sdf-track-fixed-undo.png")
 for r in saved_instances:
  assert(r.node.multimesh.get_instance_transform(r.index).is_equal_approx(r.transform),"Undo failed to restore a baked scatter instance")
 for shape in saved_shapes:assert(not shape.disabled,"Undo failed to restore a baked collision shape")
 # Also verify a real tree/rock batch and its associated collision, not just grass.
 var example={}
 for batch in edit.sites[0].scatter:
  if batch.body and batch.visual.multimesh.instance_count>0:
   var xf=batch.visual.multimesh.get_instance_transform(0)
   var c=Ring.coordinates(batch.visual.to_global(xf.origin))
   if absf(c.x-info.arc)<2300 and absf(c.z-info.lateral)<2300:
    example={"batch":batch,"coordinates":c};break
 assert(not example.is_empty(),"No suitable solid scatter instance")
 var c: Vector3=example.coordinates
 var tree_feature=Recipe.feature("hill",Vector3(c.x,source.surface_height(Vector2(c.x,c.z)),c.z));tree_feature.radius=5;tree_feature.amount=2
 assert(edit.request_feature(tree_feature));await idle(edit)
 print("SOLID_SCATTER_HIDDEN ",edit.hidden_instances.size()," instances; ",edit.hidden_shapes.size()," shapes")
 assert(not edit.hidden_shapes.is_empty(),"Terrain edit did not clear a solid scatter collider")
 var tree_shapes=edit.hidden_shapes.duplicate();var tree_instances=edit.hidden_instances.duplicate(true)
 edit.undo();await idle(edit)
 for shape in tree_shapes:assert(not shape.disabled,"Undo failed to restore tree collision")
 for r in tree_instances:assert(r.node.multimesh.get_instance_transform(r.index).is_equal_approx(r.transform),"Undo failed to restore tree instances")
 print("SDF_VISUAL_SCATTER_PASS");quit()
