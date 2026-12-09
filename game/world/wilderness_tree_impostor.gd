extends RefCounted
## Camera-facing multi-view foliage assets; source meshes and placement stay intact.
const ImpostorShader=preload("res://world/wilderness_tree_impostor.gdshader")
const TransitionShader=preload("res://world/wilderness_tree_transition.gdshader")
static var sparse_coverage_shader: Shader

static func sparse_shader() -> Shader:
	if not sparse_coverage_shader:
		# Preserve native MSAA's fractional coverage on exposed twigs/trunk tips.
		# Dense, previously accepted pines retain their original cutout shader.
		sparse_coverage_shader=Shader.new()
		sparse_coverage_shader.code=ImpostorShader.code.replace("render_mode cull_disabled,skip_vertex_transform;","render_mode cull_disabled,skip_vertex_transform,depth_draw_always,alpha_to_coverage_and_one;").replace("uniform float cut=.45;","uniform float cut=.45;\nuniform bool coverage_msaa=true;").replace("if(albedo.a<cut){discard;}","if(albedo.a<(coverage_msaa?.004:cut)){discard;}\n ALPHA=coverage_msaa?albedo.a:1.0;")
		sparse_coverage_shader.code=sparse_coverage_shader.code.replace("foliage_type=step(.5,data.a);","foliage_type=step(.5,data.a);\n float root_v=.5+frame_center.y*cos(radians(atlas_tile.y*35.0))/frame_size;\n if(coverage_msaa && foliage_type<.5 && abs(UV.x-.5)*frame_size<.035 && abs(UV.y-root_v)*frame_size<.10){ALPHA=max(ALPHA,.35);}")
		sparse_coverage_shader.set_meta("rare_sparse_coverage",true)
	return sparse_coverage_shader

static func from_bake(bake: Resource, wind: bool=false) -> ArrayMesh:
	var center: Vector3=bake.get_meta("center",Vector3(0,.5,0))
	var side: float=bake.get_meta("frame_size",1.0)
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner in [[Vector2(0,1),Vector2(-.5,-.5)],[Vector2(1,1),Vector2(.5,-.5)],[Vector2(1,0),Vector2(.5,.5)],[Vector2(0,1),Vector2(-.5,-.5)],[Vector2(1,0),Vector2(.5,.5)],[Vector2(0,0),Vector2(-.5,.5)]]:
		surface.set_uv(corner[0]);surface.set_normal(Vector3.FORWARD);surface.add_vertex(center+Vector3(corner[1].x*side,corner[1].y*side,0))
	var mesh=surface.commit();var material=ShaderMaterial.new();material.shader=ImpostorShader
	if str(bake.get_meta("id","")).begins_with("wilderness_rare_"):material.shader=sparse_shader()
	material.set_shader_parameter("albedo_atlas",bake.get_meta("albedo"));material.set_shader_parameter("normal_atlas",bake.get_meta("normals"))
	material.set_shader_parameter("frame_center",center);material.set_shader_parameter("frame_size",side);material.set_shader_parameter("wind_enabled",wind)
	material.set_shader_parameter("tile_size",float(bake.get_meta("tile_size",128)))
	material.set_shader_parameter("max_mip_level",float(bake.get_meta("max_mip_level",5)))
	material.set_shader_parameter("cut",float(bake.get_meta("cut",.45)))
	material.set_shader_parameter("view_bounds",view_bounds(bake))
	mesh.surface_set_material(0,material);mesh.set_meta("wilderness_impostor",true);mesh.set_meta("impostor_bake",bake)
	var cull_radius=side*sqrt(2.0)*.5+center.length()
	mesh.custom_aabb=AABB(-Vector3.ONE*cull_radius,Vector3.ONE*cull_radius*2.0)
	return mesh

static func view_bounds(bake: Resource) -> PackedVector4Array:
	if bake.has_meta("runtime_view_bounds"):return bake.get_meta("runtime_view_bounds")
	var image: Image=bake.get_meta("albedo").get_image()
	if image.is_compressed():image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var data=image.get_data();var width=image.get_width();var tile: int=bake.get_meta("tile_size",128)
	var padding: int=maxi(2,int(bake.get_meta("gutter",8))*2)
	var result=PackedVector4Array()
	for row in 3:
		for column in 8:
			var low=Vector2i(tile,tile);var high=Vector2i(-1,-1)
			for y in tile:
				for x in tile:
					if data[((row*tile+y)*width+column*tile+x)*4+3]>0:low=low.min(Vector2i(x,y));high=high.max(Vector2i(x,y))
			if high.x<0:result.append(Vector4(0,0,1,1));continue
			low=(low-Vector2i.ONE*padding).max(Vector2i.ZERO);high=(high+Vector2i.ONE*(padding+1)).min(Vector2i.ONE*tile)
			result.append(Vector4(float(low.x)/tile,float(low.y)/tile,float(high.x)/tile,float(high.y)/tile))
	bake.set_meta("runtime_view_bounds",result)
	return result

static func prepare_transition(source_lod2: Mesh, impostor: Mesh, wind: bool=false, fade_start: float=90.0, fade_end: float=130.0, normalize_height: bool=true, instance_fade: bool=false) -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for surface in source_lod2.get_surface_count():
		var original=source_lod2.surface_get_material(surface)
		var material=transition_material(original,wind)
		set_fade(material,false,fade_start,fade_end,normalize_height,instance_fade)
		append_surface(mesh,source_lod2,surface,material)
	for surface in impostor.get_surface_count():
		var material=impostor.surface_get_material(surface).duplicate() as ShaderMaterial
		set_fade(material,true,fade_start,fade_end,normalize_height,instance_fade)
		append_surface(mesh,impostor,surface,material)
	mesh.set_meta("wilderness_impostor_transition",true)
	var far_bounds=(impostor as ArrayMesh).custom_aabb if impostor is ArrayMesh else impostor.get_aabb()
	mesh.custom_aabb=source_lod2.get_aabb().merge(far_bounds)
	return mesh

static func append_surface(target: ArrayMesh, source: Mesh, surface: int, material: Material) -> void:
	var builder=SurfaceTool.new();builder.begin(Mesh.PRIMITIVE_TRIANGLES);builder.append_from(source,surface,Transform3D.IDENTITY);builder.commit(target)
	target.surface_set_material(target.get_surface_count()-1,material)

static func set_fade(material: ShaderMaterial, far: bool, start: float, end: float, normalize_height: bool=true, instance_fade: bool=false) -> void:
	material.set_shader_parameter("lod_fade_enabled",true);material.set_shader_parameter("lod_far_surface",far)
	material.set_shader_parameter("lod_fade_start",start);material.set_shader_parameter("lod_fade_end",end)
	material.set_shader_parameter("lod_normalize_height",normalize_height);material.set_shader_parameter("lod_instance_fade",instance_fade)

static func transition_material(original: Material, wind: bool) -> ShaderMaterial:
	var material=ShaderMaterial.new();material.shader=TransitionShader;material.set_shader_parameter("wind_enabled",wind)
	var shader_bark=original is ShaderMaterial and original.get_shader_parameter("bark_colour")!=null
	if original is ShaderMaterial and not shader_bark:
		material.set_shader_parameter("foliage",true)
		for key in ["tex","cut","tint","wrap","sun_gain"]:
			var value=original.get_shader_parameter(key)
			if value!=null:material.set_shader_parameter(key,value)
	else:
		material.set_shader_parameter("foliage",false)
		if shader_bark:
			for key in ["bark_colour","bark_tex","bark_has_texture","bark_uv_scale","bark_uv_offset"]:
				var value=original.get_shader_parameter(key)
				if value!=null:material.set_shader_parameter(key,value)
		elif original is BaseMaterial3D:
			material.set_shader_parameter("bark_colour",original.albedo_color)
			material.set_shader_parameter("bark_uv_scale",original.uv1_scale);material.set_shader_parameter("bark_uv_offset",original.uv1_offset)
			material.set_shader_parameter("bark_has_texture",original.albedo_texture!=null)
			if original.albedo_texture:material.set_shader_parameter("bark_tex",original.albedo_texture)
	return material
