extends SceneTree
## Render a controlled diagonal geometry edge and shader cutout in each mode.
class FakeReview:
	var tabs: TabContainer
	var dialog: AcceptDialog
class FakeArena extends Node3D:
	var cloud_review: FakeReview
func _initialize():run.call_deferred()
func image_for(graphics: Node, mode: int) -> Image:
	graphics.set_quality(mode)
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func difference(a: Image,b: Image) -> int:
	var x=a.get_data();var y=b.get_data();var different=0
	assert(x.size()==y.size())
	for i in x.size():
		if abs(int(x[i])-int(y[i]))>=3:different+=1
	return different
func cutout_difference(a: Image,b: Image) -> int:
	var different=0
	for y in range(125,355):
		for x in range(500,610):
			if absf(a.get_pixel(x,y).r-b.get_pixel(x,y).r)>.02:different+=1
	return different
func cutout_transition(a: Image) -> int:
	var count=0
	for y in range(125,355):
		for x in range(500,610):
			var c=a.get_pixel(x,y).r
			if c>.08 and c<.92:count+=1
	return count
func run():
	root.size=Vector2i(640,480)
	var arena=FakeArena.new();root.add_child(arena)
	var review=FakeReview.new();arena.cloud_review=review
	review.dialog=AcceptDialog.new();arena.add_child(review.dialog);review.tabs=TabContainer.new();review.dialog.add_child(review.tabs)
	var graphics=preload("res://world/wilderness_graphics.gd").new();arena.add_child(graphics);graphics.setup(arena)
	var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.02,.02,.02);arena.add_child(env)
	var camera=Camera3D.new();arena.add_child(camera);camera.position=Vector3(0,0,8);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=6;camera.make_current()
	var mesh=ArrayMesh.new();var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-3,-2,0),Vector3(2.4,-1.55,0),Vector3(-.7,2.4,0)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2]);mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.cull_mode=BaseMaterial3D.CULL_DISABLED;material.albedo_color=Color.WHITE
	var triangle=MeshInstance3D.new();triangle.mesh=mesh;triangle.material_override=material;arena.add_child(triangle)
	var shader=Shader.new();shader.code="shader_type spatial; render_mode unshaded, cull_disabled; void fragment(){if(fract(UV.x*8.0+UV.y*3.7)>.36) discard; ALBEDO=vec3(1.0);}"
	var cutout_material=ShaderMaterial.new();cutout_material.shader=shader
	var quad=QuadMesh.new();quad.size=Vector2(2,3)
	var cutout=MeshInstance3D.new();cutout.mesh=quad;cutout.material_override=cutout_material;cutout.position=Vector3(2.55,0,.1);arena.add_child(cutout)
	var off=await image_for(graphics,0);var msaa=await image_for(graphics,1);var ssaa=await image_for(graphics,3)
	var combined=await image_for(graphics,5)
	assert(root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.25))
	off.save_png("C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/aa-fixture-off.png")
	ssaa.save_png("C:/Users/Bran the builder/Documents/Codex/2026-10-27/c-users-bran-the-builder-documents/work/aa-fixture-ssaa.png")
	var d_msaa=difference(off,msaa);var d_ssaa=difference(off,ssaa)
	var d_combined=difference(ssaa,combined)
	var d_cutout=cutout_difference(off,ssaa)
	var transition_off=cutout_transition(off);var transition_ssaa=cutout_transition(ssaa)
	print("AA_PIXEL_DIFFERENCE msaa=",d_msaa," supersampling=",d_ssaa," combined_delta=",d_combined," cutout=",d_cutout," cutout_edge_pixels=",transition_off,"/",transition_ssaa)
	assert(d_msaa>50,"MSAA must change the rendered geometry edge")
	assert(d_ssaa>50,"Supersampling must change the rendered geometry edge")
	assert(d_combined>50,"Combined mode must change edges relative to supersampling alone")
	assert(d_cutout>50,"Supersampling must change the cutout edges")
	assert(transition_ssaa>transition_off+50,"Supersampling must smooth the cutout edges")
	assert(root.screen_space_aa==Viewport.SCREEN_SPACE_AA_DISABLED)
	print("WILDERNESS_AA_RENDER_PASS");quit()
