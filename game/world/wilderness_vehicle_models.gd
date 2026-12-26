extends RefCounted
## Original procedural vehicle counterparts. Metres, ground Y=0, forward -Z.
## Paint/steel/rubber use the same finish values as the existing Warthog.
const Shapes=preload("res://world/forge_structure_shapes.gd")
const Finish=preload("res://world/warthog_finish.gd")
static var palette_cache={}

static func specs(kind: String) -> Dictionary:
	match kind:
		"mongoose":return {"name":"Mongoose","seat":Vector3(0,1.08,.24),"camera_distance":6.5,"camera_height":2.7,"hull_size":Vector3(1.18,.55,2.25),"hull_center":Vector3(0,.65,0),"mass":450.0}
		"ghost":return {"name":"Ghost","seat":Vector3(0,1.03,.65),"camera_distance":8.5,"camera_height":3.0,"hull_size":Vector3(2.65,.8,3.8),"hull_center":Vector3(0,.90,-.15),"mass":650.0}
		"scorpion":return {"name":"Scorpion","seat":Vector3(0,2.2,.9),"camera_distance":12.0,"camera_height":5.0,"hull_size":Vector3(3,1,5.5),"hull_center":Vector3(0,1,.1),"mass":2600.0}
		"plane":return {"name":"Plane","seat":Vector3(0,1.02,-1.9),"camera_distance":15.0,"camera_height":6.0,"hull_size":Vector3(2.2,1.2,9.6),"hull_center":Vector3(0,.1,-.4),"mass":2600.0}
	return {}

static func build(kind: String) -> Node3D:
	match kind:
		"mongoose":return mongoose()
		"ghost":return ghost()
		"scorpion":return scorpion()
		"plane":return preload("res://world/plane_model.gd").build()
	return null

static func palette() -> Dictionary:
	if not palette_cache.is_empty():return palette_cache
	var olive=Finish.surface(Color(.19,.235,.13),.12,.43)
	olive.clearcoat_enabled=true;olive.clearcoat=.15;olive.clearcoat_roughness=.55
	var purple=olive.duplicate();purple.albedo_color=Color(.235,.22,.33)
	var rubber=Finish.surface(Color(.025,.028,.027),0,.94)
	var noise=FastNoiseLite.new();noise.frequency=.14
	var grain=NoiseTexture2D.new();grain.width=128;grain.height=128;grain.noise=noise;grain.seamless=true;grain.as_normal_map=true;grain.bump_strength=.12
	rubber.normal_enabled=true;rubber.normal_texture=grain;rubber.normal_scale=.18
	palette_cache={"paint":olive,"alien":purple,"rubber":rubber,"rim":Finish.surface(Color(.16,.18,.13),.65,.48),"steel":Finish.surface(Color(.13,.145,.16),.8,.36),"dark":Finish.surface(Color(.045,.05,.052),.25,.65),"stencil":Finish.surface(Color(.53,.55,.43),.05,.65)}
	for item in [["headlight",Color(.78,.83,.67),1.1],["tail",Color(.48,.065,.025),.6],["energy",Color(.13,.49,.65),.7]]:
		var material=Finish.surface(item[1],0,.35);material.emission_enabled=true;material.emission=item[1];material.emission_energy_multiplier=item[2];palette_cache[item[0]]=material
	return palette_cache

static func group(parent: Node3D,label: String,point:=Vector3.ZERO) -> Node3D:
	var node=Node3D.new();node.name=label;parent.add_child(node);node.position=point;return node

static func mesh(parent: Node3D,geometry: Mesh,material: Material,point:=Vector3.ZERO,basis:=Basis.IDENTITY,label: String="Detail") -> MeshInstance3D:
	var node=MeshInstance3D.new();node.name=label;node.mesh=geometry;node.material_override=material;parent.add_child(node);node.transform=Transform3D(basis,point);return node

static func box(parent: Node3D,size: Vector3,point: Vector3,material: Material,basis:=Basis.IDENTITY) -> MeshInstance3D:
	var geometry=BoxMesh.new();geometry.size=size;return mesh(parent,geometry,material,point,basis)

static func cylinder(parent: Node3D,radius: float,length: float,point: Vector3,material: Material,basis:=Basis.IDENTITY,sides:=12) -> MeshInstance3D:
	var geometry=CylinderMesh.new();geometry.top_radius=radius;geometry.bottom_radius=radius;geometry.height=length;geometry.radial_segments=sides;geometry.rings=1;return mesh(parent,geometry,material,point,basis)

static func beam(parent: Node3D,a: Vector3,b: Vector3,width: float,depth: float,material: Material) -> MeshInstance3D:
	var piece=Shapes.beam(a,b,width,depth);return mesh(parent,piece.mesh,material,piece.pose.origin,piece.pose.basis)

static func armour(parent: Node3D,size: Vector3,point: Vector3,material: Material,bevel:=.10,basis:=Basis.IDENTITY) -> MeshInstance3D:
	var s=size*.5;var cut=minf(bevel,minf(s.x,s.z)*.55);var edge=minf(bevel,s.y*.45)
	var vertices=PackedVector3Array();var faces=[]
	for ring in [[-s.y,cut*.6],[-s.y+edge,0.0],[s.y-edge,0.0],[s.y,cut*.6]]:
		var x=s.x-ring[1];var z=s.z-ring[1]
		for p in [Vector2(-x+cut,-z),Vector2(x-cut,-z),Vector2(x,-z+cut),Vector2(x,z-cut),Vector2(x-cut,z),Vector2(-x+cut,z),Vector2(-x,z-cut),Vector2(-x,-z+cut)]:vertices.append(Vector3(p.x,ring[0],p.y))
	faces.append([0,1,2,3,4,5,6,7]);faces.append([24,25,26,27,28,29,30,31])
	for ring in 3:
		for i in 8:faces.append([ring*8+i,ring*8+(i+1)%8,(ring+1)*8+(i+1)%8,(ring+1)*8+i])
	var piece=Shapes.prism(vertices,faces)
	return mesh(parent,piece.mesh,material,point,basis,"Armour")

static func wedge(parent: Node3D,size: Vector3,point: Vector3,material: Material,basis:=Basis.IDENTITY) -> MeshInstance3D:
	var piece=Shapes.wedge(size,point,basis);return mesh(parent,piece.mesh,material,piece.pose.origin,piece.pose.basis,"SlopedArmour")

static func bake(parent: Node3D) -> void:
	# Combine static direct children by material while leaving named wheel,
	# roller, turret and barrel roots untouched for the driving controllers.
	var materials={};var originals=[]
	for child in parent.get_children():
		if not child is MeshInstance3D:continue
		var material=child.material_override
		if not material:continue
		var key=material.get_instance_id()
		if not materials.has(key):
			var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES);materials[key]={"surface":surface,"material":material}
		materials[key].surface.append_from(child.mesh,0,child.transform);originals.append(child)
	for child in originals:child.free()
	for item in materials.values():mesh(parent,item.surface.commit(),item.material,Vector3.ZERO,Basis.IDENTITY,"BatchedDetail")

static func bake_roller(parent: Node3D) -> void:
	# These small road-wheel hubs share one metal finish. Vertex colours retain
	# the recessed black centre and painted rim without three draws per roller.
	var p=palette()
	if not p.has("roller"):
		var material=Finish.surface(Color.WHITE,.65,.48);material.vertex_color_use_as_albedo=true;p["roller"]=material
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for child in parent.get_children():
		if not child is MeshInstance3D:continue
		var arrays=child.mesh.surface_get_arrays(0)
		var vertices=arrays[Mesh.ARRAY_VERTEX];var normals=arrays[Mesh.ARRAY_NORMAL];var indices=arrays[Mesh.ARRAY_INDEX]
		for index in indices:
			surface.set_color(child.material_override.albedo_color);surface.set_normal(child.basis*normals[index]);surface.add_vertex(child.transform*vertices[index])
		child.free()
	surface.index();mesh(parent,surface.commit(),p.roller,Vector3.ZERO,Basis.IDENTITY,"RoadWheel")

static func mongoose() -> Node3D:
	var root=Node3D.new();root.name="Mongoose";var p=palette();var hull=group(root,"Hull")
	armour(hull,Vector3(.85,.32,1.95),Vector3(0,.54,0),p.dark)
	armour(hull,Vector3(1.05,.38,.9),Vector3(0,.85,-.81),p.paint)
	wedge(hull,Vector3(1.08,.28,.48),Vector3(0,.73,-1.25),p.paint,Basis(Vector3.UP,PI))
	armour(hull,Vector3(.85,.30,.73),Vector3(0,.80,.97),p.paint)
	for side in [-1.0,1.0]:
		beam(hull,Vector3(side*.45,.42,-1),Vector3(side*.45,.53,1.06),.09,.09,p.steel)
		beam(hull,Vector3(side*.43,.48,0),Vector3(side*.68,.55,-.94),.07,.07,p.steel)
		beam(hull,Vector3(side*.43,.48,0),Vector3(side*.68,.55,.94),.07,.07,p.steel)
		armour(hull,Vector3(.45,.15,.82),Vector3(side*.65,.92,-.9),p.paint,.07)
		armour(hull,Vector3(.48,.14,.82),Vector3(side*.65,.91,.91),p.paint,.07)
		box(hull,Vector3(.25,.08,.15),Vector3(side*.32,.85,-1.47),p.headlight)
		box(hull,Vector3(.18,.06,.05),Vector3(side*.3,.84,1.36),p.tail)
		box(hull,Vector3(.19,.06,.68),Vector3(side*.48,.54,.14),p.dark)
		for z in [-.08,.08,.24,.4]:box(hull,Vector3(.19,.018,.025),Vector3(side*.48,.58,z),p.steel)
		cylinder(hull,.065,.48,Vector3(side*.34,.63,.91),p.steel,Basis(Vector3.RIGHT,PI*.5))
		cylinder(hull,.042,.02,Vector3(side*.34,.63,1.16),p.dark,Basis(Vector3.RIGHT,PI*.5))
	# Compact open saddle, rear passenger pad, handlebars and exposed engine.
	armour(hull,Vector3(.43,.17,.69),Vector3(0,.98,.15),p.rubber,.06)
	armour(hull,Vector3(.48,.12,.37),Vector3(0,.97,.77),p.rubber,.05)
	armour(hull,Vector3(.38,.42,.56),Vector3(0,.61,.13),p.steel,.07)
	for y in [.5,.58,.66,.74]:box(hull,Vector3(.43,.025,.49),Vector3(0,y,.12),p.dark)
	beam(hull,Vector3(0,.9,-.40),Vector3(0,1.23,-.38),.06,.07,p.steel)
	beam(hull,Vector3(-.38,1.25,-.35),Vector3(.38,1.25,-.35),.06,.06,p.steel)
	for side in [-1.0,1.0]:box(hull,Vector3(.16,.07,.07),Vector3(side*.35,1.25,-.35),p.rubber)
	box(hull,Vector3(.18,.10,.12),Vector3(0,1.18,-.49),p.dark,Basis(Vector3.RIGHT,-.25))
	box(hull,Vector3(.11,.06,.012),Vector3(0,1.2,-.553),p.energy)
	for z in [-1.43,1.4]:beam(hull,Vector3(-.52,.58,z),Vector3(.52,.58,z),.09,.09,p.steel)
	box(hull,Vector3(.09,.015,.46),Vector3(-.16,1.047,-.79),p.stencil)
	bake(hull)
	var index=0
	for z in [-.95,.94]:
		for side in [-1.0,1.0]:
			index+=1;quad_wheel(root,index,Vector3(side*.74,.4,z),side)
	return root

static func quad_wheel(parent: Node3D,index: int,point: Vector3,side: float) -> void:
	var p=palette();var tyre=CylinderMesh.new();tyre.top_radius=.38;tyre.bottom_radius=.38;tyre.height=.32;tyre.radial_segments=16;tyre.rings=1
	# A MeshInstance root makes Wishbone's unchanged four-wheel scan unambiguous.
	var wheel=mesh(parent,tyre,p.rubber,point,Basis(Vector3.FORWARD,PI*.5),"Wheel"+str(index))
	for sign_value in [-1.0,1.0]:
		cylinder(wheel,.245,.035,Vector3(0,sign_value*.17,0),p.rim)
		cylinder(wheel,.13,.04,Vector3(0,sign_value*.19,0),p.steel)
		cylinder(wheel,.067,.048,Vector3(0,sign_value*.215,0),p.dark)
		for i in 5:
			var angle=i*TAU/5
			cylinder(wheel,.018,.025,Vector3(sin(angle)*.175,sign_value*.198,cos(angle)*.175),p.steel,Basis.IDENTITY,6)
	for i in 20:
		var angle=i*TAU/20
		var tread_point=Vector3(sin(angle)*.378,0,cos(angle)*.378)
		box(wheel,Vector3(.15,.34,.055),tread_point,p.rubber,Basis(Vector3.UP,angle))
	bake(wheel)
	wheel.set_meta("wheel_radius",.4);wheel.set_meta("wheel_side",side)

static func ghost() -> Node3D:
	var root=Node3D.new();root.name="Ghost";var hull=group(root,"Hull");var p=palette()
	armour(hull,Vector3(1.04,.42,2.55),Vector3(0,.48,.12),p.dark,.18)
	armour(hull,Vector3(1.04,.46,1.1),Vector3(0,.84,-.78),p.alien,.16)
	wedge(hull,Vector3(1.14,.42,1.0),Vector3(0,.71,-1.64),p.alien,Basis(Vector3.UP,PI))
	for side in [-1.0,1.0]:
		ghost_wing(hull,side,p.alien)
		armour(hull,Vector3(.62,.42,1.15),Vector3(side*.94,.45,.28),p.dark,.12,Basis(Vector3.UP,side*.25))
		armour(hull,Vector3(.66,.32,1.05),Vector3(side*.99,.69,.33),p.alien,.15,Basis(Vector3.UP,side*.25))
		cylinder(hull,.24,.13,Vector3(side*.95,.42,.91),p.steel,Basis(Vector3.RIGHT,PI*.5),12)
		cylinder(hull,.17,.145,Vector3(side*.95,.42,.93),p.dark,Basis(Vector3.RIGHT,PI*.5),12)
		cylinder(hull,.105,.15,Vector3(side*.95,.42,.95),p.energy,Basis(Vector3.RIGHT,PI*.5),12)
		beam(hull,Vector3(side*.40,.50,.64),Vector3(side*.89,.44,.4),.09,.13,p.steel)
		armour(hull,Vector3(.31,.23,1.40),Vector3(side*.54,.56,1.19),p.alien,.1,Basis(Vector3.UP,-side*.24))
		cylinder(hull,.12,.64,Vector3(side*.70,.70,-1.93),p.dark,Basis(Vector3.RIGHT,PI*.5))
		cylinder(hull,.075,.035,Vector3(side*.70,.70,-2.27),p.energy,Basis(Vector3.RIGHT,PI*.5))
		beam(hull,Vector3(side*.52,.77,-1.08),Vector3(side*1.23,.73,-1.66),.035,.055,p.steel)
		beam(hull,Vector3(side*1.24,.56,-1.67),Vector3(side*1.34,.58,-1.99),.028,.04,p.energy)
		beam(hull,Vector3(side*.30,1.05,.38),Vector3(side*.36,1.33,.12),.065,.065,p.steel)
		box(hull,Vector3(.09,.10,.18),Vector3(side*.36,1.30,.15),p.rubber,Basis(Vector3.RIGHT,-.3))
	# Open rider cradle, low backrest and raised control cowl remain legible.
	armour(hull,Vector3(.59,.16,.73),Vector3(0,.94,.65),p.rubber,.08)
	armour(hull,Vector3(.65,.44,.18),Vector3(0,1.14,1.05),p.dark,.07,Basis(Vector3.RIGHT,-.18))
	armour(hull,Vector3(.73,.25,.58),Vector3(0,1.24,-.05),p.alien,.1,Basis(Vector3.RIGHT,-.2))
	box(hull,Vector3(.36,.10,.035),Vector3(0,1.35,.25),p.energy,Basis(Vector3.RIGHT,-.3))
	armour(hull,Vector3(.76,.40,.64),Vector3(0,.67,1.44),p.alien,.13)
	for x in [-.23,-.115,0.0,.115,.23]:box(hull,Vector3(.055,.025,.29),Vector3(x,.875,1.46),p.dark)
	for side in [-1.0,1.0]:box(hull,Vector3(.055,.035,.39),Vector3(side*.33,.21,.08),p.energy)
	bake(hull)
	for side in [-1.0,1.0]:
		var muzzle=Marker3D.new();muzzle.name="MuzzleLeft" if side<0 else "MuzzleRight";root.add_child(muzzle);muzzle.position=Vector3(side*.70,.70,-2.32)
	return root

static func ghost_wing(parent: Node3D,side: float,material: Material) -> void:
	var plan=[Vector3(.43,.93,.10),Vector3(1.42,.67,-.70),Vector3(1.65,.54,-1.92),Vector3(1.33,.66,-2.25),Vector3(.61,.91,-1.53)]
	var vertices=PackedVector3Array()
	for height in [-.22,0.0]:
		for p in plan:vertices.append(Vector3(p.x*side,p.y+height,p.z))
	var piece=Shapes.prism(vertices,[[0,1,2,3,4],[5,6,7,8,9],[0,1,6,5],[1,2,7,6],[2,3,8,7],[3,4,9,8],[4,0,5,9]])
	mesh(parent,piece.mesh,material,Vector3.ZERO,Basis.IDENTITY,"SweptWing")

static func scorpion() -> Node3D:
	var root=Node3D.new();root.name="Scorpion";var hull=group(root,"Hull");var p=palette()
	armour(hull,Vector3(2.65,.62,4.8),Vector3(0,.80,.1),p.dark,.18)
	armour(hull,Vector3(2.95,.47,4.45),Vector3(0,1.23,.20),p.paint,.21)
	wedge(hull,Vector3(2.85,.64,1.15),Vector3(0,1.04,-2.16),p.paint,Basis(Vector3.UP,PI))
	armour(hull,Vector3(2.65,.37,.68),Vector3(0,1.16,2.23),p.paint,.12)
	for side in [-1.0,1.0]:
		beam(hull,Vector3(side*1.05,.75,-1.65),Vector3(side*1.8,.59,-1.65),.28,.35,p.steel)
		beam(hull,Vector3(side*1.05,.75,1.65),Vector3(side*1.8,.59,1.65),.28,.35,p.steel)
		armour(hull,Vector3(.54,.26,2.30),Vector3(side*1.30,1.37,.05),p.paint,.08)
		box(hull,Vector3(.23,.10,.09),Vector3(side*.98,1.14,-2.75),p.headlight)
		box(hull,Vector3(.21,.08,.06),Vector3(side*.94,1.19,2.60),p.tail)
		cylinder(hull,.11,.42,Vector3(side*.9,.99,2.49),p.steel,Basis(Vector3.RIGHT,PI*.5))
		cylinder(hull,.075,.025,Vector3(side*.9,.99,2.72),p.dark,Basis(Vector3.RIGHT,PI*.5))
		for z in [1.58,1.73,1.88,2.03,2.18]:box(hull,Vector3(.64,.035,.055),Vector3(side*.56,1.465,z),p.dark)
		box(hull,Vector3(.095,.015,.46),Vector3(side*.88,1.475,-1.59),p.stencil)
	cylinder(hull,.90,.22,Vector3(0,1.48,.25),p.steel,Basis.IDENTITY,16)
	bake(hull)
	for side in [-1.0,1.0]:
		for z in [-1.65,1.65]:track_pod(root,side,z)
	var turret=group(root,"Turret",Vector3(0,1.25,.25))
	armour(turret,Vector3(2.03,.61,2.0),Vector3(0,.50,.12),p.paint,.23)
	wedge(turret,Vector3(1.57,.36,.74),Vector3(0,.59,-.88),p.paint,Basis(Vector3.UP,PI))
	armour(turret,Vector3(1.61,.30,.65),Vector3(0,.46,1.14),p.paint,.12)
	cylinder(turret,.39,.13,Vector3(-.29,.86,.37),p.steel,Basis.IDENTITY,12)
	cylinder(turret,.31,.11,Vector3(-.29,.94,.37),p.paint,Basis.IDENTITY,12)
	for side in [-1.0,1.0]:
		box(turret,Vector3(.11,.12,.53),Vector3(side*.99,.57,.25),p.steel)
		box(turret,Vector3(.035,.07,.25),Vector3(side*1.055,.58,.25),p.stencil)
	box(turret,Vector3(.22,.16,.28),Vector3(.63,.90,-.35),p.dark)
	box(turret,Vector3(.17,.08,.025),Vector3(.63,.93,-.505),p.energy)
	beam(turret,Vector3(.76,.75,.85),Vector3(.76,1.42,.85),.025,.025,p.steel)
	var barrel=group(turret,"Barrel",Vector3(0,.35,-.75))
	armour(barrel,Vector3(.52,.40,1.12),Vector3(0,0,-.36),p.paint,.08)
	cylinder(barrel,.13,2.95,Vector3(0,0,-2.05),p.steel,Basis(Vector3.RIGHT,PI*.5),12)
	for z in [-.85,-1.08,-2.92]:cylinder(barrel,.18,.12,Vector3(0,0,z),p.dark,Basis(Vector3.RIGHT,PI*.5),12)
	armour(barrel,Vector3(.39,.31,.40),Vector3(0,0,-3.56),p.dark,.055)
	cylinder(barrel,.105,.025,Vector3(0,0,-3.775),p.rubber,Basis(Vector3.RIGHT,PI*.5),12)
	var muzzle=Marker3D.new();muzzle.name="Muzzle";barrel.add_child(muzzle);muzzle.position=Vector3(0,0,-3.84)
	bake(barrel);bake(turret)
	return root

static func track_pod(parent: Node3D,side: float,z: float) -> void:
	var p=palette();var label=("Front" if z<0 else "Rear")+("Left" if side<0 else "Right")
	var pod=group(parent,"Track"+label,Vector3(side*1.8,0,z));pod.set_meta("track_pod",true);pod.set_meta("track_side",side)
	armour(pod,Vector3(1.04,.62,2.20),Vector3(0,.48,0),p.rubber,.22)
	armour(pod,Vector3(1.12,.24,2.35),Vector3(0,.99,0),p.paint,.13)
	for sign_value in [-1.0,1.0]:
		box(pod,Vector3(.10,.34,1.64),Vector3(sign_value*.48,.64,0),p.dark)
		beam(pod,Vector3(sign_value*.54,.82,-.84),Vector3(sign_value*.54,.82,.84),.07,.07,p.steel)
	# Individually articulated road-wheel pivots can roll independently.
	for i in 4:
		var roller=group(pod,"Roller"+str(i),Vector3(side*.55,.43,-.78+i*.52))
		roller.set_meta("track_wheel_radius",.255);roller.set_meta("track_side",side)
		cylinder(roller,.255,.09,Vector3.ZERO,p.steel,Basis(Vector3.FORWARD,PI*.5),10)
		cylinder(roller,.13,.11,Vector3.ZERO,p.rim,Basis(Vector3.FORWARD,PI*.5),10)
		cylinder(roller,.055,.13,Vector3.ZERO,p.dark,Basis(Vector3.FORWARD,PI*.5),8)
		bake_roller(roller)
	# Separate shoes follow a chamfered belt: tread gaps reveal the machinery.
	for i in 10:
		for y in [.145,.81]:box(pod,Vector3(1.08,.105,.17),Vector3(0,y,-.88+i*.196),p.dark)
	for end in [-1.0,1.0]:
		for i in 4:
			var angle=-PI*.5+PI*(i+.5)/4
			var at=Vector3(0,.48+sin(angle)*.32,end*(.88+cos(angle)*.32))
			box(pod,Vector3(1.08,.10,.19),at,p.dark,Basis(Vector3.RIGHT,-end*angle))
	bake(pod)
