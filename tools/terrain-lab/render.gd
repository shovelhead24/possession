extends SceneTree
## Same camera and light, with and without landform detail. Writes PNGs.
## godot --windowed --path tools/terrain-lab --script res://render.gd -- --dem=<folder> --case=corridor --out=<folder>
const Cases = preload("res://cases.gd")
const Dem = preload("res://dem_window.gd")
const N := 481
const STEP := 5.0
var info: Dictionary
var region: Dictionary
var Detail: GDScript
var dem: RefCounted
var heights: PackedFloat32Array
var masks: PackedFloat32Array
var detailed := false
func _initialize() -> void: run.call_deferred()
func fill(z: int) -> void:
	for x in N:
		var p := Vector2(x-(N-1)/2,z-(N-1)/2)*STEP
		var k := z*N+x
		if not detailed:
			heights[k] = dem.bilinear(p);masks[k] = 0.0
			continue
		var s: Vector3 = dem.smooth(p)
		var d: Vector2 = Detail.sample(info.at.x+p.x,info.at.y+p.y,Vector2(s.y,s.z),region)
		heights[k] = s.x+d.x;masks[k] = d.y
func height_at(p: Vector2) -> float:
	var x := clampi(roundi(p.x/STEP)+(N-1)/2,0,N-1);var z := clampi(roundi(p.y/STEP)+(N-1)/2,0,N-1)
	return heights[z*N+x]
func surface() -> ArrayMesh:
	var vertices := PackedVector3Array();var normals := PackedVector3Array();var colours := PackedColorArray();var indices := PackedInt32Array()
	vertices.resize(N*N);normals.resize(N*N);colours.resize(N*N)
	for z in N:
		for x in N:
			var k := z*N+x
			vertices[k] = Vector3((x-(N-1)/2)*STEP,heights[k],(z-(N-1)/2)*STEP)
			var l := k-1 if x>0 else k;var r := k+1 if x<N-1 else k
			var u := k-N if z>0 else k;var d := k+N if z<N-1 else k
			var n := Vector3((heights[l]-heights[r])/((r-l)*STEP),1,(heights[u]-heights[d])/((d-u)/N*STEP)).normalized()
			normals[k] = n
			# Same slope-based palette on both. Damp channels use the gully mask.
			var rock := smoothstep(.55,.95,Vector2(n.x,n.z).length()/n.y)
			var c := Color(.30,.33,.15).lerp(Color(.33,.31,.28),rock)
			colours[k] = c.lerp(Color(.15,.21,.09),clampf(-masks[k],0,1)*.55*(1.0-rock)).lerp(Color(.42,.38,.22),clampf(masks[k],0,1)*.35*(1.0-rock))
			if x<N-1 and z<N-1: indices.append_array([k,k+1,k+N,k+1,k+N+1,k+N])
	var arrays := [];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_COLOR]=colours;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
func run() -> void:
	var id := Cases.option("case","corridor")
	info=Cases.CASES[id];Detail=Cases.detail();region=Detail.REGIONS[info.region];dem=Dem.new()
	if not dem.open(Cases.option("dem"),info.dem,info.at,Cases.HALF): push_error("elevation source");quit(1);return
	heights.resize(N*N);masks.resize(N*N)
	var world := Node3D.new();root.add_child(world)
	var sun := DirectionalLight3D.new();sun.rotation_degrees=Vector3(-28,-60,0);sun.light_color=Color(1,.93,.82);sun.light_energy=1.5;world.add_child(sun)
	var holder := WorldEnvironment.new();var env := Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(.60,.69,.78)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.55,.65,.8);env.ambient_light_energy=.45
	env.fog_enabled=true;env.fog_light_color=Color(.60,.69,.78);env.fog_density=.00025;holder.environment=env;world.add_child(holder)
	var ground := MeshInstance3D.new();world.add_child(ground)
	var material := StandardMaterial3D.new();material.vertex_color_use_as_albedo=true;material.vertex_color_is_srgb=true;material.roughness=1;material.metallic_specular=.1;ground.material_override=material
	var camera := Camera3D.new();camera.far=6000;camera.fov=60;world.add_child(camera);camera.current=true
	var eyes := []
	for pass_index in 2:
		detailed = pass_index==1
		var clock := Time.get_ticks_msec()
		var job := WorkerThreadPool.add_group_task(fill,N,4)
		WorkerThreadPool.wait_for_group_task_completion(job)
		print("GENERATED ",N*N," samples in ",Time.get_ticks_msec()-clock," ms")
		ground.mesh=surface()
		if not detailed:
			# Choose views on the untouched ground: aerial from downhill of the
			# steepest slope, and a low chase-camera view closer to it.
			var steep := Vector2.ZERO;var most := -INF
			for z in range(-600,601,40):
				for x in range(-600,601,40):
					var s: Vector3=dem.smooth(Vector2(x,z))
					if Vector2(s.y,s.z).length()>most: most=Vector2(s.y,s.z).length();steep=Vector2(x,z)
			var gradient: Vector3=dem.smooth(steep);var down := -Vector2(gradient.y,gradient.z).normalized()
			eyes=[["aerial",steep+down*950.0,steep,420.0],["low",steep+down*420.0,steep,8.0]]
		for view in eyes:
			# The aerial camera may sit past the patch edge; measure from its target.
			var level := height_at(view[2] if view[3]>100.0 else view[1])
			camera.position=Vector3(view[1].x,level+view[3],view[1].y)
			camera.look_at(Vector3(view[2].x,height_at(view[2]),view[2].y))
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(Cases.option("out")+"/%s_%s_%s.png" % [id,view[0],"after" if detailed else "before"])
	print("RENDER_DONE ",id);quit()
