extends SceneTree
## Exercise actual painted instances against a published, edited showcase.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Edits=preload("res://world/showcase_sdf_edits.gd")
const Painter=preload("res://world/grass_paint.gd")
const OUT="C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/"
class Showcases extends Node:
	var sites=[]
	var instances=[]
	var grass_cards=[]
class Destruction extends RefCounted:
	var save_path=""
	func valid_features(features: Array) -> bool:return Recipe.validate(Recipe.document(features))
	func busy() -> bool:return false
class Kit extends Node:
	var driving=false
	var car: Node3D
class Arena extends Node3D:
	var showcases: Node
	var destruction: RefCounted
	var showcase_edits: Node
	var painted_grass: Node
	var camera: Camera3D
	var ready_to_play=true
	var vehicle_kit=Kit.new()
func _initialize():
	create_timer(180).timeout.connect(func():push_error("SHOWCASE_GRASS_TIMEOUT");quit(1))
	run.call_deferred()
func idle(edit):
	while edit.busy():await process_frame
	await physics_frame;await physics_frame
func settle(painter):
	while painter.busy() or painter.legacy_pending:await physics_frame
	for cell in painter.cells:painter.dirty[cell]=true
	for i in 10:painter.clock=0;await process_frame
func visible_count(painter):
	var count=0
	for cell in painter.batches:
		for batch in painter.batches[cell]:count+=batch.multimesh.instance_count
	return count
func paint(painter,point):
	assert(painter.begin_paint(point,{"radius":2.0,"density":400.0,"height":1.0,"species":-1,"erase":false}))
	painter.release();await settle(painter)
func run():
	root.size=Vector2i(1000,700);Ring.reset_origin()
	var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
	var arena=Arena.new();root.add_child(arena);arena.destruction=Destruction.new()
	var prefix=ProjectSettings.globalize_path("res://../sky-test/showcase-grass-"+str(Time.get_ticks_usec()))
	arena.destruction.save_path=prefix+"-terrain.json"
	arena.showcases=Showcases.new();arena.add_child(arena.showcases);arena.showcases.sites=[info]
	var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate();arena.add_child(node)
	node.position=Ring.point(info.arc,info.base,info.lateral);arena.showcases.instances=[node]
	var edit=Edits.new();arena.showcase_edits=edit;arena.add_child(edit);edit.setup(arena)
	var painter=Painter.new();arena.painted_grass=painter;arena.add_child(painter)
	painter.arena=arena;painter.store.path=prefix+"-grass.json";painter.store.base=edit.sites[0].source.base_hash
	for i in 3:painter.meshes.append(load("res://assets/showcases/grass-card-"+str(i)+".res"))
	var x: float=info.arc;var z: float=info.lateral+info.landing[2]+12.3
	var h: float=edit.sites[0].source.surface_height(Vector2(x,z))
	var point=Ring.point(x,h,z)
	arena.camera=Camera3D.new();arena.add_child(arena.camera);arena.camera.current=true
	arena.camera.global_position=Ring.point(x+9,h+8,z+10);arena.camera.look_at(point,Ring.up_at(point))
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.45,.55,.65);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_energy=.8;arena.add_child(env)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,30,0);arena.add_child(sun)
	await physics_frame;await physics_frame;await settle(painter)
	await paint(painter,point)
	var before=painter.store.records.size();assert(before>20 and visible_count(painter)==before)
	var hill=Recipe.feature("hill",Vector3(x,h,z));hill.radius=5;hill.amount=3
	assert(edit.request_feature(hill))
	assert(not painter.begin_paint(point,{"radius":2.0,"density":400.0,"height":1.0,"species":0,"erase":false}),"Painting must wait for published terrain")
	await idle(edit);await settle(painter)
	assert(visible_count(painter)==0 and painter.store.records.size()==before,"Old grass must be hidden without deleting authored records")
	await paint(painter,point)
	var added=painter.store.records.size()-before
	assert(added>20 and visible_count(painter)==added,"New grass on edited ground was hidden or old occupancy blocked repaint")
	for r in painter.store.records:
		if r.id>before:assert(r.has("terrain_support") and r.y>h+.5)
	painter.undo_paint();await settle(painter);assert(visible_count(painter)==0)
	painter.redo_paint();await settle(painter);assert(visible_count(painter)==added)
	assert(painter.store.save());var signature=painter.store.signature()
	painter.load_paint();await settle(painter)
	assert(painter.store.signature()==signature and not painter.store.unsaved() and visible_count(painter)==added,"Save/load changed terrain support identity")
	edit.undo();await idle(edit);await settle(painter)
	assert(visible_count(painter)==before,"Terrain undo should restore original grass and hide raised grass")
	edit.redo();await idle(edit);await settle(painter);assert(visible_count(painter)==added)
	# Reload terrain from its JSON representation to exercise integer/double and
	# one-ULP changes without invalidating grass painted on the same recipe.
	assert(edit.save_edits());assert(edit.replace_features([]));await idle(edit)
	assert(edit.load_edits());await idle(edit);await settle(painter)
	assert(visible_count(painter)==added,"Loaded terrain recipe changed grass support")
	var distant=Recipe.feature("hill",Vector3(x+100,h,z));distant.radius=5;distant.amount=1
	assert(edit.request_feature(distant));await idle(edit);await settle(painter)
	assert(visible_count(painter)==added,"An unrelated distant edit invalidated local painted grass")
	edit.undo();await idle(edit);await settle(painter)
	# Recreate an older save containing the previously invisible painted attempt.
	var records=painter.store.records.duplicate(true)
	for r in records:r.erase("terrain_support")
	var legacy=JSON.stringify({"schema":1,"base":painter.store.base,"frame":"terrain-drive-ring-metres","grass":records},"\t",true,true)
	var file=FileAccess.open(painter.store.path,FileAccess.WRITE);file.store_string(legacy);file.close()
	painter.load_paint();await settle(painter)
	assert(visible_count(painter)==added,"Legacy grass already on the edited collision was not recovered")
	assert(painter.store.unsaved() and FileAccess.get_file_as_string(painter.store.path)==legacy,"Legacy recovery must not overwrite player saves")
	for r in painter.store.records:
		assert(r.has("terrain_support")==bool(r.id>before),"Floating legacy grass was promoted")
	assert(painter.store.save());signature=painter.store.signature();painter.load_paint();await settle(painter)
	assert(painter.store.signature()==signature and not painter.store.unsaved() and visible_count(painter)==added)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+"showcase-grass-edited-support.png")
	print("SHOWCASE_GRASS_SUPPORT_PASS original=",before," painted_on_edit=",added," collision, occupancy, paint undo/redo, terrain undo/redo, save/load, legacy recovery")
	quit()
