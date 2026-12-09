extends "res://world/performance_tree_assets.gd"
const Definitions=preload("res://world/wilderness_tree_variants.gd")
const Rare=preload("res://world/wilderness_rare_tree_variants.gd")
const Catalog=preload("res://world/wilderness_tree_catalog.gd")
const Generator=preload("res://world/wilderness_rare_tree_assets.gd")
const ImpostorSettings=preload("res://world/wilderness_tree_impostor_settings.gd")

func load_meshes() -> Dictionary:
	var variants=load_source_meshes().duplicate()
	if "--authored-pine-billboards" in OS.get_cmdline_user_args():return variants
	var signature=ImpostorSettings.source_signature()
	for definition in Catalog.DEFINITIONS:
		if definition.profile.pack=="fir":continue
		var bake=ImpostorSettings.load_valid(definition.id,signature)
		if not bake:
			push_warning("Pine impostor bake missing or stale for "+definition.id+"; run bake_wilderness_tree_impostors.gd to regenerate.")
			continue
		var levels: Array=variants[definition.id].duplicate()
		levels[3]=preload("res://world/wilderness_tree_impostor.gd").from_bake(bake)
		variants[definition.id]=levels
	return variants

func load_source_meshes() -> Dictionary:
	var archive=ProjectSettings.globalize_path(ARCHIVE).simplify_path()
	var identity="wilderness-twenty-two-v1"
	for path in [archive,PINE_SOURCE,get_script().resource_path,"res://world/wilderness_tree_variants.gd","res://world/wilderness_rare_tree_variants.gd","res://world/wilderness_tree_catalog.gd","res://world/wilderness_rare_tree_assets.gd","res://world/performance_tree_assets.gd","res://world/tree_patch_assets.gd",FOLIAGE.resource_path]:identity+=FileAccess.get_sha256(path)
	identity+=str(Engine.get_version_info().hex)
	var cache="user://wilderness-trees-"+identity.sha256_text()+".res"
	if FileAccess.file_exists(cache):
		var cached=ResourceLoader.load(cache)
		if cached and cached.has_meta("variants"):return cached.get_meta("variants")
	var legacy=preload("res://world/tree_patch_assets.gd").new().load_meshes()
	var doc=GLTFDocument.new();var state=GLTFState.new()
	assert(doc.append_from_file(ProjectSettings.globalize_path(PINE_SOURCE),state)==OK)
	var source=doc.generate_scene(state)
	for node in source.find_children("*","MeshInstance3D",true,false):
		for surface in node.mesh.get_surface_count():
			var material=node.mesh.surface_get_material(surface)
			if not material is BaseMaterial3D:continue
			var id=material.get_instance_id()
			if not materials.has(id):
				if "Clusters" in material.resource_name or "Billboard" in material.resource_name:
					var cutout=ShaderMaterial.new();cutout.shader=FOLIAGE
					cutout.set_shader_parameter("tex",ImageTexture.create_from_image(prepare_foliage_image(material.albedo_texture.get_image())))
					cutout.set_shader_parameter("cut",.5);cutout.set_shader_parameter("tint",Color(.76,.84,.74));materials[id]=cutout
				else:
					var bark=material.duplicate();bark.roughness=1;bark.metallic=0;bark.normal_enabled=false;bark.ao_enabled=false;materials[id]=bark
			node.mesh.surface_set_material(surface,materials[id])
	var raw={};var regex=RegEx.new();regex.compile("^(Pine_.+?)(?:_Billboard)?_LOD(\\d)")
	walk(source,source,regex,raw);source.free()
	var result={}
	for definition in Definitions.DEFINITIONS:
		if definition.profile.pack=="fir":result[definition.id]=legacy[definition.source];continue
		var meshes: Dictionary=raw[definition.source];var factor=1.0/meshes[0].get_aabb().size.y;var base=trunk_base(meshes[0]);var levels: Array[Mesh]=[]
		for level in 4:
			var pivot=base+Vector3(0,0,-20.0*level)
			if level<3:assert((trunk_base(meshes[level])-pivot).length()*factor<.025,"Tree LOD root mismatch")
			var mesh=ArrayMesh.new();append(mesh,meshes[level],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),-pivot*factor));levels.append(mesh)
		result[definition.id]=levels
	for definition in Rare.DEFINITIONS:result[definition.id]=Generator.generate(result[definition.source],definition)
	var resource=Resource.new();resource.set_meta("variants",result);assert(ResourceSaver.save(resource,cache)==OK)
	return result
