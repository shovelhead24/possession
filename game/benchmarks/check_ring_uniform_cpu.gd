extends SceneTree
## Compare resulting uniforms with the unchanged reference through input changes.
const Ring=preload("res://world/terrain_drive_ring.gd")
const PARAMS=["moon_direction","moon_color","sun_direction","sun_color","light_tint","cycle_moon","cycle_moon_gain","planet_image","planet_direction","local_up","day","star_rot","star_axis","ring_cycle_enabled","cycle_sun","cycle_origin","cycle_radius","cycle_sun_gain","cycle_ambient_gain"]
const UNIFORMS="uniform vec3 moon_direction; uniform vec3 moon_color; uniform vec3 sun_direction; uniform vec3 sun_color; uniform vec3 light_tint; uniform vec3 cycle_moon; uniform float cycle_moon_gain; uniform sampler2D planet_image; uniform vec3 planet_direction; uniform vec3 local_up; uniform float day; uniform float star_rot; uniform vec3 star_axis; uniform bool ring_cycle_enabled; uniform vec3 cycle_sun; uniform vec3 cycle_origin; uniform float cycle_radius; uniform float cycle_sun_gain; uniform float cycle_ambient_gain;"
class Arena extends Node3D:
	var daylight: Dictionary={}
	var camera: Camera3D
	var sky_comparison: Dictionary={}
	var backdrop: Dictionary={}
class Clouds extends Node3D:
	var materials: Array[ShaderMaterial]=[]
class Water extends MeshInstance3D:
	var material: ShaderMaterial
func _initialize():
	create_timer(45).timeout.connect(func():push_error("RING_UNIFORM_TIMEOUT");quit(1))
	run.call_deferred()
func material(sky: bool=false) -> ShaderMaterial:
	var result=ShaderMaterial.new();var shader=Shader.new()
	shader.code=("shader_type sky;" if sky else "shader_type spatial;")+UNIFORMS+("void sky(){ COLOR=vec3(0.0); }" if sky else "void fragment(){ ALBEDO=vec3(0.0); }")
	result.shader=shader;return result
func fixture(reference: bool, texture: Texture2D) -> Node:
	var review=load("res://benchmarks/performance_reference/performance_cloud_review_cpu.gd" if reference else "res://world/performance_cloud_review.gd").new()
	var arena=Arena.new();root.add_child(arena)
	arena.camera=Camera3D.new();arena.add_child(arena.camera)
	var sun=DirectionalLight3D.new();arena.add_child(sun);sun.rotation=Vector3(-.8,.4,0)
	arena.daylight={"sun":sun}
	arena.backdrop={"_mat":material(),"_wall_mat":material()}
	var sky=Sky.new();sky.sky_material=material(true)
	arena.sky_comparison={"painted_material":material(true),"original_sky":sky}
	review.arena=arena;review.cached=Clouds.new();arena.add_child(review.cached)
	for i in 3:review.cached.materials.append(material())
	review.upper=material();review.landscape_water=material();review.planet_texture=texture
	review.water=Water.new();review.water.material=material();arena.add_child(review.water)
	review.day_cycle=preload("res://world/performance_day_cycle.gd").new();arena.add_child(review.day_cycle)
	review.day_cycle.enabled=true
	review.weather_profile={"upper_fill":.2,"sun_gain":.8,"ambient_gain":.9,"is_original":false}
	review.moonlight=DirectionalLight3D.new();arena.add_child(review.moonlight)
	review.moon_fill=OmniLight3D.new();arena.add_child(review.moon_fill)
	return review
func state(review: Node) -> Array:
	var materials=[review.water.material,review.landscape_water,review.arena.backdrop._mat,review.arena.backdrop._wall_mat,review.upper,review.arena.sky_comparison.painted_material,review.arena.sky_comparison.original_sky.sky_material]
	materials.append_array(review.cached.materials)
	var result=[]
	for mat in materials:
		var row={}
		for parameter in PARAMS:row[parameter]=mat.get_shader_parameter(parameter)
		result.append(row)
	result.append([review.moonlight.global_basis,review.moonlight.light_energy,review.moon_fill.global_position,review.moon_fill.light_energy])
	return result
func measure(review: Node, label: String):
	var start=Time.get_ticks_usec()
	for i in 5000:
		review.day_cycle.hour=12.0+i*.0002
		review.arena.daylight.sun.rotation.y=i*.0001
		review.update_ring_lighting()
	var usec=(Time.get_ticks_usec()-start)/5000.0
	print("RING_UNIFORM_CPU ",JSON.stringify({"case":label,"mean_usec":usec}))
	return usec
func run():
	Ring.reset_origin()
	var image=Image.create(1,1,false,Image.FORMAT_RGBA8)
	var texture=ImageTexture.create_from_image(image)
	var reference=fixture(true,texture);var current=fixture(false,texture)
	for step in 16:
		if step==5:Ring.origin_x=8000;Ring.origin_y=600;Ring.origin_z=9000
		for review in [reference,current]:
			review.arena.camera.global_position=Ring.point(step*2000,300,step*400)
			review.day_cycle.hour=step*1.5
			review.day_cycle.enabled=step%4!=0
			review.weather_profile.sun_gain=.3+step*.01
			review.weather_profile.ambient_gain=.4+step*.01
			review.weather_profile.upper_fill=step/16.0
			review.arena.daylight.sun.rotation=Vector3(-step*.08,.4,0)
			review.update_ring_lighting()
			# Repeated calls must retain the same state when constants are cached.
			review.update_ring_lighting()
		assert(state(reference)==state(current),"Ring uniform mismatch at state %d" % step)
	# Shader changes must force previously cached constants to be sent again.
	for review in [reference,current]:
		review.mode=0;review.day_cycle.enabled=false;review.weather_profile.is_original=true
		review.select_shaders();review.update_ring_lighting()
	assert(state(reference)==state(current),"Uniforms changed when leaving cycle shaders")
	for review in [reference,current]:
		review.day_cycle.enabled=true;review.select_shaders();review.update_ring_lighting()
	assert(state(reference)==state(current),"Uniforms changed when restoring cycle shaders")
	var old_a=measure(reference,"legacy-a");var new_a=measure(current,"current-a")
	var new_b=measure(current,"current-b");var old_b=measure(reference,"legacy-b")
	Ring.reset_origin()
	print("RING_UNIFORM_CPU_PASS ",JSON.stringify({"equivalent_states":18,"legacy_mean_usec":(old_a+old_b)*.5,"current_mean_usec":(new_a+new_b)*.5}))
	reference.free();current.free();quit()
