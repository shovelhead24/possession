extends RefCounted
## Original procedural strike plane. Metres, nose along -Z, origin at its middle.
const Models = preload("res://world/wilderness_vehicle_models.gd")

## Skin through rings of z, half width, half height, centre height and squareness.
static func hull(rings: Array, sides := 20) -> ArrayMesh:
	var st := SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(0)
	var points := []
	for r in rings:
		var row := []
		for i in sides:
			var a := TAU*i/sides;var c := cos(a);var s := sin(a);var e: float=2.0/r[4]
			row.append(Vector3(signf(c)*pow(absf(c),e)*r[1],r[3]+signf(s)*pow(absf(s),e)*r[2],r[0]))
		points.append(row)
	for k in rings.size()-1:
		for i in sides:
			var j := (i+1)%sides
			for p in [points[k][i],points[k+1][i],points[k][j],points[k][j],points[k+1][i],points[k+1][j]]: st.add_vertex(p)
	st.index();st.generate_normals();return st.commit()

## A wing between two aerofoil sections: leading edge point, chord and thickness of each.
static func wing(a: Vector3, chord_a: float, thick_a: float, b: Vector3, chord_b: float, thick_b: float, out: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(0,0),Vector2(.07,.55),Vector2(.3,1),Vector2(.65,.62),Vector2(1,.04),Vector2(.65,-.4),Vector2(.3,-.55),Vector2(.07,-.4)]
	var up := Vector3.BACK.cross(out).normalized();up=up if up.y>=0 or absf(out.y)>.8 else -up
	var rows := []
	for end in [[a,chord_a,thick_a],[b,chord_b,thick_b]]:
		var row := []
		for p in profile: row.append(end[0]+Vector3.BACK*p.x*end[1]+up*p.y*end[2])
		rows.append(row)
	var middle: Vector3=(a+b)*.5+Vector3.BACK*(chord_a+chord_b)*.22
	for i in profile.size():
		var j := (i+1)%profile.size()
		for t in [[rows[0][i],rows[1][i],rows[0][j]],[rows[0][j],rows[1][i],rows[1][j]],[rows[1][0],rows[1][i],rows[1][j]]]:
			var n: Vector3=(t[1]-t[0]).cross(t[2]-t[0])
			if n.length()<.000001: continue
			# Godot draws clockwise faces; turn each one outwards.
			var order: Array=[t[0],t[1],t[2]] if n.dot((t[0]+t[1]+t[2])/3.0-middle)<0 else [t[0],t[2],t[1]]
			var out_normal: Vector3=-(order[1]-order[0]).cross(order[2]-order[0]).normalized()
			for v in order: st.set_normal(out_normal);st.add_vertex(v)
	# Models.bake() joins indexed pieces only.
	st.index();return st.commit()

static func build() -> Node3D:
	var p := Models.palette();var root := Node3D.new();root.name="Plane"
	var body := Models.group(root,"Body")
	Models.mesh(body,hull([[-6.2,.03,.03,-.12,2],[-5.7,.2,.15,-.1,2.1],[-4.6,.46,.36,-.02,2.4],[-3.2,.66,.55,.08,2.7],[-1.4,.86,.68,.12,3],[.6,.98,.66,.1,3.2],[2.6,.86,.56,.1,3],[4.2,.6,.4,.14,2.6],[4.9,.42,.26,.16,2.4]]),p.paint)
	var glass := StandardMaterial3D.new();glass.albedo_color=Color(.05,.075,.085);glass.metallic=.7;glass.roughness=.12
	Models.mesh(body,hull([[-3.75,.05,.03,.42,2],[-3.2,.33,.3,.5,2.2],[-2.2,.46,.52,.6,2.2],[-1.1,.44,.5,.64,2.2],[-.1,.3,.3,.66,2.2],[.7,.08,.08,.66,2]]),glass)
	Models.mesh(body,hull([[-1.15,.462,.522,.64,2.2],[-1.0,.462,.522,.64,2.2]]),p.steel)
	for side in [-1.0,1.0]:
		var out := Vector3(side,0,0)
		# Swept wing with a cranked tip, tailplane and canted fins.
		Models.mesh(body,wing(Vector3(side*.8,.02,-.9),3.5,.24,Vector3(side*4.2,-.06,1.1),1.7,.12,out),p.paint)
		Models.mesh(body,wing(Vector3(side*4.2,-.06,1.1),1.7,.12,Vector3(side*5.9,.3,2.35),.75,.05,out),p.dark)
		Models.mesh(body,wing(Vector3(side*.55,.12,3.5),1.7,.12,Vector3(side*2.5,.08,4.55),.75,.05,out),p.paint)
		Models.mesh(body,wing(Vector3(side*.95,.4,2.7),1.9,.09,Vector3(side*1.65,2.15,4.1),.8,.04,Vector3(side*.37,.93,0)),p.paint)
		Models.mesh(body,wing(Vector3(side*1.53,1.85,3.86),1.0,.055,Vector3(side*1.66,2.18,4.12),.78,.045,Vector3(side*.37,.93,0)),p.stencil)
		# Engines beside the spine, with open mouths.
		Models.mesh(body,hull([[-.9,.40,.36,.18,3.6],[-.7,.46,.42,.18,3.4],[1.2,.5,.46,.2,3],[3.2,.46,.42,.2,2.4],[4.5,.36,.34,.2,2]]).duplicate(),p.paint,Vector3(side*1.12,0,0))
		Models.mesh(body,hull([[-.86,.36,.32,.18,3.6],[-.84,.02,.02,.18,2]]),p.dark,Vector3(side*1.12,0,0))
		Models.cylinder(body,.33,.5,Vector3(side*1.12,.2,4.5),p.steel,Basis(Vector3.RIGHT,PI/2),18)
		Models.cylinder(body,.27,.04,Vector3(side*1.12,.2,4.76),p.energy,Basis(Vector3.RIGHT,PI/2),18)
		# Guns under the wing roots, rails and wing lights.
		Models.cylinder(body,.075,2.2,Vector3(side*1.45,-.22,-1.0),p.steel,Basis(Vector3.RIGHT,PI/2),10)
		Models.armour(body,Vector3(.26,.24,1.3),Vector3(side*1.45,-.2,.3),p.dark,.06)
		Models.box(body,Vector3(.09,.2,1.5),Vector3(side*3.1,-.17,1.1),p.dark)
		Models.cylinder(body,.1,1.9,Vector3(side*3.1,-.33,.9),p.stencil,Basis(Vector3.RIGHT,PI/2),10)
		var lamp: StandardMaterial3D=(p.tail if side<0 else p.energy)
		Models.box(body,Vector3(.05,.05,.24),Vector3(side*5.92,.31,2.7),lamp)
		var muzzle := Node3D.new();muzzle.name="MuzzleLeft" if side<0 else "MuzzleRight";root.add_child(muzzle);muzzle.position=Vector3(side*1.45,-.22,-2.2)
	Models.box(body,Vector3(.5,.03,1.4),Vector3(0,.78,1.7),p.dark);Models.box(body,Vector3(.16,.05,.16),Vector3(0,-.52,-1.6),p.tail)
	Models.bake(body)
	var gear := Models.group(root,"Gear")
	for foot in [Vector3(0,-1.0,-3.1),Vector3(-1.7,-1.0,1.5),Vector3(1.7,-1.0,1.5)]:
		Models.beam(gear,Vector3(foot.x*.75,-.2,foot.z-.15),foot+Vector3(0,.05,0),.11,.11,p.steel)
		Models.cylinder(gear,.35,.22,foot,p.rubber,Basis(Vector3.BACK,PI/2),18);Models.cylinder(gear,.16,.24,foot,p.rim,Basis(Vector3.BACK,PI/2),12)
	Models.bake(gear)
	var flames := Models.group(root,"Glow")
	var fire := StandardMaterial3D.new();fire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;fire.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;fire.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;fire.albedo_color=Color(.25,.6,1,.55);fire.cull_mode=BaseMaterial3D.CULL_DISABLED;fire.disable_fog=true
	for side in [-1.0,1.0]:
		var cone := CylinderMesh.new();cone.top_radius=.02;cone.bottom_radius=.26;cone.height=1.1;cone.radial_segments=14;cone.cap_bottom=false
		var holder := Models.group(flames,"Flame",Vector3(side*1.12,.2,4.78))
		var flame := Models.mesh(holder,cone,fire,Vector3(0,0,.55),Basis(Vector3.RIGHT,PI/2));flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
