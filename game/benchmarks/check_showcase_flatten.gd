extends SceneTree
## Real visible/collidable flattening, driven through the editor's stroke API.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
const HomeEdits=preload("res://world/terrain_drive_destruction.gd")
const Editor=preload("res://world/terrain_drive_editor.gd")
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/"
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
	create_timer(180).timeout.connect(func():push_error("SHOWCASE_FLATTEN_TIMEOUT");quit(1))
	run.call_deferred()
func idle(edit):
	while edit.busy():await process_frame
	await physics_frame;await physics_frame
func drain(editor,edit):
	while not editor.input_strokes.is_empty() or edit.busy():
		editor.flush_strokes();await process_frame
	await physics_frame;await physics_frame
func ground(arena,x,z,height):
	var ray=PhysicsRayQueryParameters3D.create(Ring.point(x,height+35,z),Ring.point(x,height-35,z),1)
	var hit=arena.get_world_3d().direct_space_state.intersect_ray(ray)
	assert(not hit.is_empty(),"Flatten removed terrain collision")
	return hit.position
func mesh_signature(edit):
	var result=[]
	for chunk in edit.sites[0].chunks:
		var arrays=chunk.visual.mesh.surface_get_arrays(0)
		result.append([arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_INDEX]])
	return result
func capture(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name)
func run():
	root.size=Vector2i(1100,800);Ring.reset_origin()
	var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
	var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new();arena.add_child(arena.destruction)
	arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/showcase-flatten-"+str(Time.get_ticks_usec())+".json")
	arena.showcases=Showcases.new();arena.add_child(arena.showcases);arena.showcases.sites=[info]
	var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate();arena.add_child(node)
	node.position=Ring.point(info.arc,info.base,info.lateral);arena.showcases.instances=[node]
	var edit=Edits.new();arena.showcase_edits=edit;arena.add_child(edit);edit.setup(arena)
	var x: float=info.arc+8;var z: float=info.lateral+info.landing[2]+12.3
	var h: float=edit.sites[0].source.surface_height(Vector2(x,z))
	arena.camera=Camera3D.new();arena.add_child(arena.camera);arena.camera.current=true
	arena.camera.global_position=Ring.point(x+19,h+18,z+26);arena.camera.look_at(Ring.point(x,h,z),Ring.up_at(arena.camera.global_position))
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.45,.55,.65);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_energy=.8;arena.add_child(env)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,30,0);arena.add_child(sun)
	var editor=Editor.new();arena.add_child(editor);editor.setup(arena);editor.select_tool("flatten");editor.radius_control.value=5
	assert(editor.tool_buttons.size()==5 and editor.tool_buttons[2].button_pressed and not editor.strength_row.visible)
	assert("first clicked height" in editor.tool_help.text)
	await physics_frame;await physics_frame
	var hill=Recipe.feature("hill",Vector3(x+6,h,z));hill.radius=4;hill.amount=5
	var lower=Recipe.feature("lower",Vector3(x-6,h,z));lower.radius=4;lower.amount=3
	assert(edit.request_feature(hill));assert(edit.request_feature(lower));await idle(edit)
	var start=ground(arena,x,z,h);var target: float=Ring.coordinates(start).y
	var high_before: float=Ring.coordinates(ground(arena,x+6,z,h)).y
	var low_before: float=Ring.coordinates(ground(arena,x-6,z,h)).y
	assert(high_before-target>3 and target-low_before>1,"Expected raised and lowered terrain around selected plane")
	var mesh_before=mesh_signature(edit)
	await capture("showcase-flatten-before.png")
	var previous_edits: int=edit.cuts.size();var previous_undo: int=edit.undo_stack.size()
	editor.start_stroke(start)
	for frame in 90:
		editor.active_stroke.brush.dab(Ring.coordinates(start),editor.strength/60.0)
		editor.flush_strokes();await physics_frame
	await idle(edit)
	assert(edit.cuts.size()==previous_edits+1,"Stationary flatten hold stacked redundant journal entries")
	for direction in [1,-1]:
		var next=ground(arena,x+direction*6,z,h)
		editor.active_stroke.brush.dab(Ring.coordinates(next),1)
		editor.flush_strokes()
	editor.finish_stroke();await drain(editor,edit)
	var high_after: float=Ring.coordinates(ground(arena,x+6,z,h)).y
	var low_after: float=Ring.coordinates(ground(arena,x-6,z,h)).y
	assert(absf(high_after-target)<.2 and absf(low_after-target)<.2,"Flatten did not level raised and lowered collision toward first-click plane")
	assert(edit.undo_stack.size()==previous_undo+1,"A dragged flatten stroke needs one undo step")
	var flattened=mesh_signature(edit);assert(flattened!=mesh_before,"Flatten changed no visible geometry")
	var stamps=0
	for f in edit.cuts:
		if f.kind!="flatten":continue
		stamps+=1;assert(not f.has("amount") and absf(f.y-target)<.001,"Flatten must retain the locked plane and exact full-strength soft falloff")
	assert(stamps>1 and stamps<12,"Flatten drag failed to interpolate bounded spatial stamps")
	var home=HomeEdits.new();assert(home.valid_features([edit.cuts.back()]),"Home backend rejected the shared flatten tool");home.free()
	assert(edit.save_edits())
	editor.panel.show();editor.scope_hint.show()
	editor.state_label.text="Showcase landscape · 1046 edits · Unsaved changes\nTrees: 3889 · Saved"
	editor.notice.text="Landscape updated; nearby vegetation cleared. Water remains at its original level."
	await process_frame;await process_frame
	assert(editor.panel.get_global_rect().end.x<=root.size.x,"Long tool status pushed the panel off screen")
	await capture("showcase-flatten-after.png")
	edit.undo();await idle(edit)
	assert(mesh_signature(edit)==mesh_before and absf(Ring.coordinates(ground(arena,x+6,z,h)).y-high_before)<.02,"Flatten undo did not restore visible terrain and collision")
	edit.redo();await idle(edit);assert(mesh_signature(edit)==flattened)
	assert(edit.replace_features([]));await idle(edit)
	assert(edit.load_edits());await idle(edit)
	assert(mesh_signature(edit)==flattened and absf(Ring.coordinates(ground(arena,x-6,z,h)).y-target)<.2,"Flatten save/reload differs from live geometry and collision")
	print("SHOWCASE_FLATTEN_PASS target=",target," high=",high_before," -> ",high_after," low=",low_before," -> ",low_after," stamps=",stamps," oneundo, holdwithoutbloat, visible/collision, save/reload")
	quit()
