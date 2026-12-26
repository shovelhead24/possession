extends RefCounted
## Compile Compatibility variants in the real viewport before the loading preview.
## Reuse the loaded materials. Sample both mesh and instanced drawing.
var single := {}
var batches := {}

func include_material(material: Material, instanced: bool):
	if not material:return
	var variants=batches if instanced else single
	var key=material.shader if material is ShaderMaterial else material
	if key:variants[key]=material

func include_shader(shader: Shader):
	var material=ShaderMaterial.new()
	material.shader=shader
	include_material(material,false)

func collect(arena: Node):
	for node in arena.find_children("*","GeometryInstance3D",true,false):
		if node.get_viewport()!=arena.get_viewport():continue
		if node is MeshInstance3D and node.mesh:
			for i in node.mesh.get_surface_count():
				include_material(node.get_active_material(i),false)
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var mesh=node.multimesh.mesh
			for i in mesh.get_surface_count():
				include_material(node.material_override if node.material_override else mesh.surface_get_material(i),true)
	# Local and painted batches are created only after ready_to_play.
	for levels in arena.trees.variants.values():
		for mesh in levels:
			for i in mesh.get_surface_count():
				include_material(mesh.surface_get_material(i),true)
	for material in arena.showcases.wind_materials:include_material(material,true)
	# Enemy rigs have already been packed and removed by the loading sequence.
	# Read their shared meshes without creating an actor or advancing animation.
	for scene in preload("res://world/aliens/lizard_actor.gd").cached_scenes.values():
		var state=scene.get_state()
		for n in state.get_node_count():
			if state.get_node_type(n)!=&"MeshInstance3D":continue
			for i in state.get_node_property_count(n):
				if state.get_node_property_name(n,i)!=&"mesh":continue
				var mesh=state.get_node_property_value(n,i)
				for surface in mesh.get_surface_count():
					include_material(mesh.surface_get_material(surface),false)
	include_shader(preload("res://world/aliens/elite_skin.gdshader"))
	# The player's own arms, first drawn when a seat is viewed in first person.
	include_shader(preload("res://world/near_body.gdshader"))
	include_shader(preload("res://world/flyover_ground.gdshader"))
	include_shader(preload("res://cloud_layer_shader.gdshader"))
	include_material(arena.sky_comparison.legacy._mat,false)
	for material in arena.cloud_review.cached.materials:include_material(material,true)
	include_material(arena.cloud_review.rain.material,true)
	include_material(arena.ring_landing.grid_material(),false)
	# Materials created on demand by Scorpion rollers, rockets and grenade flashes.
	var roller=StandardMaterial3D.new()
	roller.vertex_color_use_as_albedo=true
	include_material(roller,false)
	var flame=StandardMaterial3D.new()
	flame.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	include_material(flame,false)
	var flash=StandardMaterial3D.new()
	flash.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	include_material(flash,false)
	include_material(preload("res://world/aliens/enemy_rocket.gd").glow_material(Color.ORANGE),false)

func draw_samples(arena: Node, parent: Node3D):
	var box=BoxMesh.new()
	box.size=Vector3.ONE*.2
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.use_custom_data=true
	batch.mesh=box
	batch.instance_count=1
	batch.set_instance_transform(0,Transform3D.IDENTITY)
	batch.set_instance_color(0,Color.WHITE)
	batch.set_instance_custom_data(0,Color.WHITE)
	# Wait between small groups so a cold cache can report progress.
	var queue=single.values()+batches.values()
	var headlight=SpotLight3D.new()
	headlight.position.z=-10;headlight.spot_range=50;headlight.spot_angle=27;headlight.light_energy=.01
	parent.get_parent().add_child(headlight)
	const GROUP=4
	for index in queue.size():
		var material=queue[index]
		# Inside and outside the camera's 28 m fill light, each with and without
		# the headlight that shines from 10 to 60 m.
		for distance in [4.0,16.0,45.0,80.0]:
			var sample
			if index<single.size():
				sample=MeshInstance3D.new()
				sample.mesh=box
			else:
				sample=MultiMeshInstance3D.new()
				sample.multimesh=batch
			sample.material_override=material
			sample.position.z=-distance
			parent.add_child(sample)
		if (index+1)%GROUP==0 or index+1==queue.size():
			arena.loading.log_event("Preparing world shaders %d / %d" % [index+1,queue.size()])
			arena.daylight.environment.fog_enabled=true
			await RenderingServer.frame_post_draw
			arena.daylight.environment.fog_enabled=false
			await RenderingServer.frame_post_draw
			for sample in parent.get_children():sample.free()
	headlight.free()

func run(arena: Node) -> void:
	if DisplayServer.get_name()=="headless" or not RenderingServer.is_render_loop_enabled():return
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":return
	var start=Time.get_ticks_usec()
	var samples=Node3D.new()
	samples.name="ShaderSamples"
	samples.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	arena.camera.add_child(samples)
	var env: Environment=arena.daylight.environment
	var previous_fog=env.fog_enabled
	var review=arena.cloud_review
	var previous_mode=review.mode
	arena.loading.log_event("Preparing landscape lighting")
	env.fog_enabled=true
	# Let the camera's local light reach its first position before sampling fog.
	await RenderingServer.frame_post_draw
	arena.loading.log_event("Preparing weapons and sky")
	var weapons=arena.weapons
	var visibility=[]
	for model in weapons.models:
		visibility.append(model.visible)
		model.show()
	var update_mode=weapons.view.render_target_update_mode
	weapons.view.render_target_update_mode=SubViewport.UPDATE_ONCE
	review.set_mode(2)
	# Draw a HUD primitive while the loading layer still covers the screen.
	var hud=Node2D.new()
	hud.draw.connect(func():
		hud.draw_primitive(PackedVector2Array([Vector2.ZERO,Vector2(2,0),Vector2(0,2)]),
			PackedColorArray([Color.WHITE]),PackedVector2Array()))
	arena.add_child(hud)
	await RenderingServer.frame_post_draw
	hud.free()
	for i in weapons.models.size():weapons.models[i].visible=visibility[i]
	weapons.view.render_target_update_mode=update_mode
	collect(arena)
	await draw_samples(arena,samples)
	env.fog_enabled=previous_fog
	review.set_mode(previous_mode)
	samples.free()
	print("SHADER_WARMUP single=",single.size()," batches=",batches.size()," start_us=",start," end_us=",Time.get_ticks_usec())
