extends SceneTree
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
const Editor=preload("res://world/terrain_drive_editor.gd")
class Showcases extends Node:
	var sites=[]
	var instances=[]
class Destruction extends Node:
	var save_path=""
	func valid_features(features: Array) -> bool:return Recipe.validate(Recipe.document(features))
	func busy() -> bool:return false
class Arena extends Node3D:
	var showcases: Node
	var destruction: Node
	var showcase_edits: Node
	var camera: Camera3D
	var ready_to_play=true
	func is_showcase_footprint(_point: Vector3) -> bool:return true
func _initialize():
	create_timer(180).timeout.connect(func():push_error("BRUSH_CADENCE_TIMEOUT");quit(1))
	run.call_deferred()
func idle(edit):
	while edit.busy():await process_frame
	await physics_frame;await physics_frame
func run():
	Engine.max_fps=120;Ring.reset_origin()
	var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
	var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new();arena.add_child(arena.destruction)
	arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/brush-cadence-"+str(Time.get_ticks_usec())+".json")
	arena.showcases=Showcases.new();arena.add_child(arena.showcases);arena.showcases.sites=[info]
	var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate();arena.add_child(node)
	node.position=Ring.point(info.arc,info.base,info.lateral);arena.showcases.instances=[node]
	var edit=Edits.new();arena.showcase_edits=edit;arena.add_child(edit);edit.setup(arena)
	var baseline=JSON.parse_string(FileAccess.get_file_as_string("res://../../sky-test/edited-terrain-issues/terrain-drive-edits.json.showcases.json")).features
	assert(edit.replace_features(baseline));await idle(edit)
	arena.camera=Camera3D.new();arena.add_child(arena.camera)
	var editor=Editor.new();arena.add_child(editor);editor.setup(arena)
	var x=9997.3;var z=9292.1
	var hit=arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Ring.point(x,650,z),Ring.point(x,400,z),1))
	assert(not hit.is_empty());var point: Vector3=hit.position
	editor.select_tool("lower" if "--lower" in OS.get_cmdline_user_args() else "hill");editor.radius_control.value=12;editor.strength=4
	var revision: int=edit.applied_revision;var gaps=[];var started=Time.get_ticks_usec();var previous=started
	editor.start_stroke(point)
	for frame in 180:
		editor.active_stroke.brush.dab(Ring.coordinates(point),editor.strength/60.0);editor.flush_strokes()
		await physics_frame
		if revision!=edit.applied_revision:
			print("BRUSH_PHASES ",edit.last_profiles)
			var now=Time.get_ticks_usec();gaps.append((now-previous)/1000.0);previous=now;revision=edit.applied_revision
	editor.finish_stroke()
	while not editor.input_strokes.is_empty() or edit.busy():editor.flush_strokes();await process_frame
	var final=arena.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Ring.point(x,650,z),Ring.point(x,400,z),1))
	assert(not final.is_empty());var moved=(final.position-point).dot(Ring.up_at(point))
	assert(absf(moved)>10,"Brush lost input doses")
	print("BRUSH_CADENCE ",editor.tool," updates_during_hold=",gaps.size()," gaps_ms=",gaps," total_ms=",(Time.get_ticks_usec()-started)/1000.0," displacement_m=",moved)
	quit()
