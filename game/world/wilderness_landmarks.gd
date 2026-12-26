extends Node
## Sparse, non-colliding megastructures on the distant ring surface.
const Ring=preload("res://world/terrain_drive_ring.gd")
## Four landmarks spanning 150 km, centred across the ring's 50 km width.
const ARCS=[-75000.0,-25000.0,25000.0,75000.0]
const LATERAL=0.0
const MAPPED_ARC=25000.0
const HEIGHTS=[3600.0,3900.0,3600.0,3900.0]
var structures: Array[Node3D]=[]
var stone: Material
var dark: Material
var glow: Material
var arena: Node3D
var air_state=[]
func landmark_material(color: Color, metallic: float, roughness: float, emission: Color) -> ShaderMaterial:
	var mat=ShaderMaterial.new();mat.shader=preload("res://world/wilderness_landmark.gdshader")
	mat.set_shader_parameter("base_color",color);mat.set_shader_parameter("material_metallic",metallic);mat.set_shader_parameter("material_roughness",roughness)
	mat.set_shader_parameter("emissive_color",Vector3(emission.r,emission.g,emission.b));return mat
func setup(owner_arena: Node3D):
	# After the day cycle and the weather, so the towers never lag the ring behind them.
	arena=owner_arena;process_priority=105
	stone=landmark_material(Color(.35,.39,.40),.45,.68,Color.BLACK)
	dark=landmark_material(Color(.075,.11,.13),.6,.58,Color.BLACK)
	glow=landmark_material(Color(.1,.62,.68),0.0,.6,Color(.075,1.2,1.35))
	update_haze()
	for i in ARCS.size():
		var arc: float=ARCS[i]
		var height: float=arena.backdrop._far_terrain_h(arc,LATERAL)
		if not is_finite(height):continue
		var point=Ring.point(arc,height-30.0,LATERAL)
		var structure=Node3D.new();structure.name="DistantStructure%d" % i
		structure.set_meta("floating_origin_root",true);arena.add_child(structure)
		structure.position=point
		structure.basis=Ring.tangent_basis(point,0.3)
		structure.scale=Vector3.ONE*(HEIGHTS[i]/78.0)
		structure.set_meta("ring_arc",arc);structure.set_meta("ring_lateral",LATERAL)
		build_structure(structure,78.0);structures.append(structure)
		# Only the tower in the Dolomites can be reached.
		if arena.get("dolomites") and arena.dolomites.terrain and arena.dolomites.terrain.area.has_point(Vector2(arc,LATERAL)):make_solid(structure)
	part_clouds()
## Tell the low clouds where the towers stand, and how wide they are up there.
func part_clouds():
	var places=PackedVector4Array()
	var map=Image.create_from_data(290,238,false,Image.FORMAT_RGH,FileAccess.get_file_as_bytes("res://assets/terrain/cloud-flow.bin"))
	var wind=ImageTexture.create_from_image(map)
	for structure in structures:
		# The wind map already goes round the tower among the mountains.
		if structure.get_meta("ring_arc")==MAPPED_ARC:continue
		var at: Vector3=structure.position+Ring.offset()
		places.append(Vector4(at.x,at.y,at.z,structure.scale.x*10.5))
	var count=places.size()
	while places.size()<4:places.append(Vector4.ZERO)
	for mat in arena.sky_comparison.legacy.cached.materials:
		mat.set_shader_parameter("spires",places);mat.set_shader_parameter("spire_count",count)
		mat.set_shader_parameter("wind_map",wind);mat.set_shader_parameter("wind_mapped",true)
## Solid foot and shaft. Physics shapes must not be scaled, so they are built at
## full size beside the drawn tower.
func make_solid(structure: Node3D):
	var body=StaticBody3D.new();body.name="TowerSolid";body.collision_layer=2;body.collision_mask=0
	body.set_meta("floating_origin_root",true);arena.add_child(body)
	body.transform=Transform3D(structure.basis.orthonormalized(),structure.position)
	var size: float=structure.scale.x
	for part in [[Vector3(30,3,23),Vector3(0,1,0)],[Vector3(25,2.5,4),Vector3(0,5,-9)],[Vector3(13,78*.17,10),Vector3(0,78*.09,0)]]:
		var shape=CollisionShape3D.new();shape.shape=BoxShape3D.new();shape.shape.size=part[0]*size;shape.position=part[1]*size;body.add_child(shape)
	var shaft=CollisionShape3D.new();var hull=ConvexPolygonShape3D.new();var points=PackedVector3Array()
	for v in tapered(78.0).get_faces():
		if not points.has(v*size):points.append(v*size)
	hull.points=points;shaft.shape=hull;body.add_child(shaft)
func _process(_delta: float):
	if arena:update_haze()
## Distant air is lit by its own sun, as on the ring, so the towers need the
## cycle's state as well as the haze.
func update_haze():
	var sky=arena.sky_comparison;var cycle=arena.cloud_review.day_cycle
	var state=[sky.weather_haze_density,sky.haze_amount,sky.haze_height,sky.haze_far_clear,arena.backdrop.horizon_color,Ring.offset(),cycle.enabled,arena.daylight.sun.global_basis.z]
	if state==air_state:return
	air_state=state
	for mat in [stone,dark,glow]:
		sky.air_for(mat)
		mat.set_shader_parameter("ring_cycle_enabled",cycle.enabled)
		mat.set_shader_parameter("cycle_sun",state[-1])
func box(parent: Node3D, size: Vector3, position: Vector3, material: Material):
	var shape=BoxMesh.new();shape.size=size
	var visual=MeshInstance3D.new();visual.mesh=shape;visual.material_override=material
	visual.position=position;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(visual)
func build_structure(parent: Node3D, height: float):
	box(parent,Vector3(30,3,23),Vector3(0,1,0),dark)
	box(parent,Vector3(13,height*.17,10),Vector3(0,height*.09,0),dark)
	var tower=MeshInstance3D.new();tower.mesh=tapered(height);tower.material_override=stone
	tower.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(tower)
	box(parent,Vector3(2.4,height*.76,.45),Vector3(0,height*.45,-7.1),dark)
	box(parent,Vector3(.85,height*.75,.6),Vector3(0,height*.45,-7.4),glow)
	box(parent,Vector3(25,2.5,4),Vector3(0,5,-9),stone)
func tapered(height: float) -> ArrayMesh:
	var v=[Vector3(-11,5,-7),Vector3(11,5,-7),Vector3(11,5,7),Vector3(-11,5,7),Vector3(-5,height,-4),Vector3(5,height,-4),Vector3(5,height,4),Vector3(-5,height,4)]
	var faces=[[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7],[4,5,6,7],[3,2,1,0]]
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		for n in [0,1,2,0,2,3]:st.add_vertex(v[face[n]])
	st.generate_normals();return st.commit()
