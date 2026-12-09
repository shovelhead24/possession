extends SceneTree
## Focused upload/LOD regression; no arena loading or save-file access.
const Patch=preload("res://world/tree_patch.gd")
const Impostor=preload("res://world/wilderness_tree_impostor.gd")
class Arena extends Node3D:
	var camera: Camera3D
	var edited_render_lods: Node
class Budget extends RefCounted:
	var enabled=true
	var distances=PackedFloat32Array()
	var density=PackedFloat32Array([1.5])
	func invalidate():pass
	func select(items: Array,_count: int,camera: Camera3D) -> PackedInt32Array:
		distances=PackedFloat32Array([camera.position.distance_squared_to(items[0].transform.origin)])
		return PackedInt32Array([2 if sqrt(distances[0])*1.5<95 else 3])
var failed=false
func check(ok: bool,message: String):
	if not ok:failed=true;push_error(message)
func _initialize():
	create_timer(45).timeout.connect(func():push_error("WILDERNESS_PAINTED_IMPOSTORS_TIMEOUT");quit(1))
	run.call_deferred()
func frame():
	await process_frame
	await RenderingServer.frame_post_draw
func run():
	var arena=Arena.new();root.add_child(arena)
	arena.camera=Camera3D.new();arena.add_child(arena.camera)
	var patch=Patch.new();arena.add_child(patch);patch.set_physics_process(false);patch.arena=arena
	var box=BoxMesh.new();var surface=SurfaceTool.new();surface.create_from(box,0);var mesh=surface.commit();mesh.surface_set_material(0,StandardMaterial3D.new())
	var image=Image.create(1024,384,false,Image.FORMAT_RGBA8);image.fill(Color(.2,.3,.1,1))
	var normal=Image.create(1024,384,false,Image.FORMAT_RGBA8);normal.fill(Color(.5,.5,1,1))
	var bake=Resource.new()
	for pair in [["center",Vector3(0,.5,0)],["frame_size",1.5],["albedo",ImageTexture.create_from_image(image)],["normals",ImageTexture.create_from_image(normal)]]:bake.set_meta(pair[0],pair[1])
	var impostor=Impostor.from_bake(bake)
	patch.variants={"test":[mesh,mesh,mesh,impostor]};patch.names=["test"];patch.retire_empty_batches=true
	var pose=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*10),Vector3.ZERO)
	patch.candidates.assign([{"valid":true,"revision":0,"point":Vector2.ZERO,"height":10.0,"transform":pose,"variant":0,"lod":2,"body":null}]);patch.count_limit=1
	arena.camera.position=Vector3(0,0,106);patch.update_batches();await frame()
	check(patch.batches.size()==1,"Painted transition created extra batches")
	var first: MultiMeshInstance3D=patch.batches.values()[0]
	check(first.multimesh.mesh.has_meta("wilderness_impostor_transition") and first.multimesh.use_custom_data,"Painted transition did not use its combined mesh/custom fade")
	var fade=first.multimesh.get_instance_custom_data(0).a
	check(fade>0 and fade<.5,"Painted transition fade outside expected band")
	arena.camera.position.z=114;patch.update_batches();await frame()
	check(is_instance_valid(first) and first.multimesh.get_instance_custom_data(0).a>fade,"Moving camera did not update fade when transforms stayed fixed")
	check(first.multimesh.get_instance_transform(0)==pose,"Painted transition changed a placement")
	arena.camera.position.z=140;patch.update_batches();await frame()
	check(patch.batches.size()==1 and patch.batches.values()[0].multimesh.mesh==impostor,"Far painted tree did not retire the combined mesh")
	patch.foliage_budget=Budget.new();arena.camera.position.z=62;patch.update_batches();await frame()
	var budget_batch: MultiMeshInstance3D=patch.batches.values()[0]
	check(budget_batch.multimesh.mesh.has_meta("wilderness_impostor_transition"),"Density-adjusted handoff missed its transition")
	check(absf(budget_batch.multimesh.get_instance_custom_data(0).a-smoothstep(87.0,103.0,93.0))<.005,"Density-adjusted fade did not match the CPU budget")
	patch.forced_lod=2;patch.update_batches();await frame()
	check(patch.batches.size()==1 and patch.batches.values()[0].multimesh.mesh==mesh,"Forced mesh LOD did not bypass fading")
	patch.forced_lod=3;patch.update_batches();await frame()
	check(patch.batches.values()[0].multimesh.mesh==impostor,"Forced billboard LOD did not bypass fading")
	patch.set_enabled(false);await frame();check(patch.batches.is_empty(),"Disabled painted trees retained transition batches")
	arena.queue_free();await frame();await frame()
	if not failed:print("WILDERNESS_PAINTED_IMPOSTORS_PASS fade uploads, density budget, exact placements, forced LODs, batch retirement; no saves")
	quit(1 if failed else 0)
