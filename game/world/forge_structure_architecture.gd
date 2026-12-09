extends RefCounted
## Authored modular architecture. Hollow forms are assemblies of convex pieces.
const S=preload("res://world/forge_structure_shapes.gd")

static func build(entry: Dictionary) -> Array:
	var p: Dictionary=entry.get("params",{})
	var size: Vector3=p.get("size",Vector3(4,3,4))
	var variant: String=p.get("variant","standard")
	match entry.get("recipe",""):
		"arch_bunker":return bunker(size,variant,int(p.get("segments",8)))
		"arch_pyramid":return pyramid(size)
		"arch_room":return room(size,int(p.get("rooms",2)))
		"arch_tower":return tower(size,int(p.get("storeys",2)))
		"arch_antenna":return antenna(size,variant)
		"arch_brace":return brace(size,variant)
		"arch_column":return column(size)
		"arch_cover":return cover(size,variant,bool(p.get("glass",false)))
		"arch_glass_sail":return glass_sail(size)
		"arch_railing":return railing(size)
		"arch_teleporter_frame":return teleporter_frame(size)
		"arch_strut":return strut(size)
		"arch_walkway_cover":return walkway_cover(size)
		"arch_door":return opening_wall(size,variant,false,false,float(p.get("opening",2.0)))
		"arch_window":return opening_wall(size,variant,true,bool(p.get("glass",false)))
		"arch_wall":return wall(size,variant)
		"arch_tunnel":return tunnel(size)
	return []

static func add_box(pieces: Array, size: Vector3, point: Vector3, basis: Basis=Basis.IDENTITY) -> void:
	pieces.append(S.box(size,point,basis))

static func add_local(pieces: Array, additions: Array, pose: Transform3D) -> void:
	for piece in additions:
		piece.pose=pose*piece.pose;pieces.append(piece)

static func pane(size: Vector3, center: Vector3, basis: Basis=Basis.IDENTITY) -> Dictionary:
	var piece=S.box(size,center,basis);piece["glass"]=true;return piece

static func triangle(a: Vector3, b: Vector3, c: Vector3, thickness: float) -> Dictionary:
	var n=(b-a).cross(c-a).normalized()*thickness*.5
	return S.prism(PackedVector3Array([a-n,b-n,c-n,a+n,b+n,c+n]),[[0,2,1],[3,4,5],[0,1,4,3],[1,2,5,4],[2,0,3,5]])

static func portal(width: float, height: float, depth: float, opening_width: float=2.0, opening_height: float=2.5, sill: float=0.0) -> Array:
	var pieces=[]
	var clear_width=minf(opening_width,width-.4);var clear_height=minf(opening_height,height-sill-.2)
	var side=(width-clear_width)*.5
	for sign_value in [-1.0,1.0]:add_box(pieces,Vector3(side,height,depth),Vector3(sign_value*(clear_width+side)*.5,height*.5,0))
	var header=height-sill-clear_height
	add_box(pieces,Vector3(clear_width,header,depth),Vector3(0,height-header*.5,0))
	if sill>0:add_box(pieces,Vector3(clear_width,sill,depth),Vector3(0,sill*.5,0))
	return pieces

static func bunker(size: Vector3, variant: String, sides: int=8) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z;var thick=.35
	if variant=="round":
		var radius=minf(w,d)*.5;var apothem=radius*cos(PI/sides);var chord=2*radius*sin(PI/sides)
		pieces.append(S.cylinder(radius,.25,sides,Vector3(0,-.125,0),Basis(Vector3.UP,PI/sides)))
		pieces.append(S.cylinder(radius,.3,sides,Vector3(0,h-.15,0),Basis(Vector3.UP,PI/sides)))
		for i in sides:
			var angle=TAU*i/sides;var center=Vector3(sin(angle)*apothem,0,cos(angle)*apothem)
			var basis=Basis(Vector3.UP,angle)
			if i==0:add_local(pieces,portal(chord+.1,h-.3,thick,2.0,h-.65),Transform3D(basis,center))
			else:add_box(pieces,Vector3(chord+.12,h-.3,thick),center+Vector3.UP*(h-.3)*.5,basis)
		return pieces
	add_box(pieces,Vector3(w,.25,d),Vector3(0,-.125,0))
	add_box(pieces,Vector3(w,.3,d),Vector3(0,h-.15,0))
	for sign_value in [-1.0,1.0]:
		var side_pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(sign_value*(w-thick)*.5,0,0))
		if variant in ["small","small_covered"]:
			add_box(pieces,Vector3(thick,h-.3,d),Vector3(sign_value*(w-thick)*.5,(h-.3)*.5,0))
		else:add_local(pieces,portal(d,h-.3,thick,minf(3,d*.5),minf(1.1,h*.35),.9),side_pose)
	add_local(pieces,portal(w,h-.3,thick,minf(2.4,w*.55),h-.65),Transform3D(Basis.IDENTITY,Vector3(0,0,d*.5-thick*.5)))
	add_box(pieces,Vector3(w,h-.3,thick),Vector3(0,(h-.3)*.5,-d*.5+thick*.5))
	# Chamfer-like roof shoulders and legs keep the bunker distinct from a room.
	for sign_value in [-1.0,1.0]:
		pieces.append(S.beam(Vector3(sign_value*w*.5,0,-d*.35),Vector3(sign_value*w*.39,h-.3,-d*.35),.38,.5))
	if variant=="small_covered":
		var extension=minf(3,d*.5)
		add_box(pieces,Vector3(w,.25,extension),Vector3(0,h-.125,d*.5+extension*.5))
		for sign_value in [-1.0,1.0]:add_box(pieces,Vector3(.3,h,.3),Vector3(sign_value*(w*.5-.2),h*.5,d*.5+extension-.2))
	if variant=="ramp":
		# A shallow exterior approach reaches the roof without filling the room.
		var length=maxf(h*1.5,d)
		pieces.append(S.wedge(Vector3(minf(3,w-.5),h,length),Vector3(0,h*.5,-d*.5-length*.5),Basis(Vector3.UP,PI)))
	return pieces

static func room(size: Vector3, count: int) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z;var thick=.3
	add_box(pieces,Vector3(w,.25,d),Vector3(0,-.125,0));add_box(pieces,Vector3(w,.25,d),Vector3(0,h-.125,0))
	for z in [-1.0,1.0]:
		for i in count:
			add_local(pieces,portal(w/count,h-.25,thick,2.2,h-.6),Transform3D(Basis.IDENTITY,Vector3(-w*.5+w*(i+.5)/count,0,z*(d-thick)*.5)))
	for x in [-1.0,1.0]:
		add_local(pieces,portal(d,h-.25,thick,minf(3,d*.5),1.2,.8),Transform3D(Basis(Vector3.UP,PI*.5),Vector3(x*(w-thick)*.5,0,0)))
	for i in range(1,maxi(1,count)):
		add_local(pieces,portal(d,h-.25,.2,2.5,h-.6),Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-w*.5+w*i/count,0,0)))
	return pieces

static func stairs(pieces: Array, width: float, rise: float, length: float, pose: Transform3D) -> void:
	var flight=[S.wedge(Vector3(width,rise,length),Vector3(0,rise*.5,0))]
	var count=maxi(4,ceili(rise/.15))
	for i in count:
		var top=rise*float(i+1)/count
		var tread=S.box(Vector3(width,.08,length/count),Vector3(0,top-.04,length*.5-length*(i+.5)/count))
		# Smooth walkable slope below visual treads; CharacterBody has no step-up.
		tread["solid"]=false;flight.append(tread)
	for x in [-1.0,1.0]:flight.append(S.beam(Vector3(x*(width-.12)*.5,.08,length*.5),Vector3(x*(width-.12)*.5,rise,-length*.5),.12,.15))
	add_local(pieces,flight,pose)

static func tower(size: Vector3, storeys: int) -> Array:
	var pieces=[];var w=maxf(size.x,8);var d=maxf(size.z,8);var h=size.y;var levels=maxi(2,storeys);var rise=h/levels
	var deck_width=w-4;var deck_depth=d-3.6
	add_box(pieces,Vector3(w,.3,d),Vector3(0,-.15,0))
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]:add_box(pieces,Vector3(.35,h,.35),Vector3(x*(deck_width-.5)*.5,h*.5,z*(deck_depth-.5)*.5))
	for level in range(1,levels+1):
		var y=level*rise
		add_box(pieces,Vector3(deck_width,.25,deck_depth),Vector3(0,y-.125,0))
		var side=1.0 if level%2==1 else -1.0
		var stair_x=side*(w*.5-1)
		var basis=Basis.IDENTITY if side>0 else Basis(Vector3.UP,PI)
		stairs(pieces,1.8,rise,deck_depth,Transform3D(basis,Vector3(stair_x,(level-1)*rise,0)))
		var landing_z=-side*(d*.5-.9)
		add_box(pieces,Vector3(w,.25,1.8),Vector3(0,y-.125,landing_z))
		# The landing spans both flights; its inner side is open to the central deck.
		var outer_z=-side*(d*.5-.06)
		pieces.append(S.beam(Vector3(-w*.5,y+.85,outer_z),Vector3(w*.5,y+.85,outer_z),.12,.12))
		for x in [-1.0,1.0]:add_box(pieces,Vector3(.12,.85,.12),Vector3(x*(w-.12)*.5,y+.425,outer_z))
	return pieces

static func pyramid(size: Vector3) -> Array:
	var pieces=[];var levels=4
	for i in levels:
		var factor=1.0-float(i)*.2
		add_box(pieces,Vector3(size.x*factor,size.y/levels,size.z*factor),Vector3(0,size.y*(i+.5)/levels,0))
	# A broad ramp face gives access rather than an inaccessible stack of ledges.
	pieces.append(S.wedge(Vector3(size.x*.3,size.y,size.z),Vector3(0,size.y*.5,size.z*.5)))
	return pieces

static func antenna(size: Vector3, variant: String) -> Array:
	var pieces=[];var h=size.y;var width=minf(size.x,size.z)
	add_box(pieces,Vector3(width,.3,width),Vector3(0,.15,0))
	add_box(pieces,Vector3(.28,h-.3,.28),Vector3(0,(h+.3)*.5,0))
	for sign_value in [-1.0,1.0]:pieces.append(S.beam(Vector3(sign_value*width*.4,.3,0),Vector3(0,h*.6,0),.16,.18))
	if variant=="satellite":
		var radius=minf(size.x,h*.65)*.45;var center=Vector3(0,h*.7,0)
		for i in 8:
			var a=TAU*i/8;var b=TAU*(i+1)/8
			var rim_a=center+Vector3(cos(a)*radius,sin(a)*radius,radius*.2)
			var rim_b=center+Vector3(cos(b)*radius,sin(b)*radius,radius*.2)
			pieces.append(triangle(center+Vector3(0,0,-radius*.35),rim_a,rim_b,.08))
		pieces.append(S.beam(center+Vector3(0,0,-radius*.35),center+Vector3(0,0,radius*.85),.08,.08))
	else:
		for i in 3:
			var angle=TAU*i/3;var p=Vector3(cos(angle)*width*.4,h*.76,sin(angle)*width*.4)
			pieces.append(S.beam(Vector3(0,h*.45,0),p,.12,.18));pieces.append(S.beam(p,Vector3(p.x,h,p.z),.08,.12))
	return pieces

static func brace(size: Vector3, variant: String) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z
	var depths=[0.0] if variant!="tunnel" else [-d*.5,d*.5]
	for z in depths:
		pieces.append(S.beam(Vector3(-w*.5,0,z),Vector3(-w*.28,h,z),.35,.4))
		pieces.append(S.beam(Vector3(w*.5,0,z),Vector3(w*.28,h,z),.35,.4))
		pieces.append(S.beam(Vector3(-w*.28,h,z),Vector3(w*.28,h,z),.35,.4))
		for side in [-1.0,1.0]:add_box(pieces,Vector3(w*.2,.2,.7),Vector3(side*w*.4,.1,z))
	if variant=="tunnel":
		for side in [-1.0,1.0]:pieces.append(S.beam(Vector3(side*w*.28,h,-d*.5),Vector3(side*w*.28,h,d*.5),.3,.3))
	elif variant=="large":pieces.append(S.beam(Vector3(-w*.38,h*.5,0),Vector3(w*.38,h*.5,0),.24,.3))
	return pieces

static func column(size: Vector3) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z
	add_box(pieces,Vector3(w,.3,d),Vector3(0,.15,0));add_box(pieces,Vector3(w,.3,d),Vector3(0,h-.15,0))
	add_box(pieces,Vector3(w*.55,h-.6,d*.55),Vector3(0,h*.5,0))
	for sign_value in [-1.0,1.0]:pieces.append(S.beam(Vector3(sign_value*w*.45,.3,0),Vector3(sign_value*w*.25,h-.3,0),.18,d*.75))
	return pieces

static func cover(size: Vector3, variant: String, glass: bool) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z
	add_box(pieces,Vector3(w,.2,maxf(.6,d)),Vector3(0,.1,0))
	if glass or variant=="glass":
		pieces.append(pane(Vector3(w-.3,h-.25,.12),Vector3(0,(h+.25)*.5,0)))
		for sign_value in [-1.0,1.0]:add_box(pieces,Vector3(.18,h,.22),Vector3(sign_value*(w-.18)*.5,h*.5,0))
		add_box(pieces,Vector3(w,.15,.22),Vector3(0,h-.075,0))
	else:
		add_box(pieces,Vector3(w,h*.7,maxf(.25,d*.4)),Vector3(0,h*.35,0))
		if variant=="crenellation":
			var count=maxi(2,roundi(w));var unit=w/count
			for i in count:
				if i%2==0:add_box(pieces,Vector3(unit,h*.3,maxf(.25,d*.4)),Vector3(-w*.5+unit*(i+.5),h*.85,0))
		else:
			for side in [-1.0,1.0]:pieces.append(S.wedge(Vector3(w*.35,h*.3,maxf(.3,d*.6)),Vector3(side*w*.32,h*.8,0)))
	return pieces

static func glass_sail(size: Vector3) -> Array:
	var a=Vector3(-size.x*.5,0,0);var b=Vector3(size.x*.5,0,0);var c=Vector3(size.x*.3,size.y,0)
	var sheet=triangle(a,b,c,.12);sheet["glass"]=true
	return [sheet,S.beam(a,b,.18,.2),S.beam(b,c,.18,.2),S.beam(c,a,.18,.2),S.box(Vector3(size.x*.5,.2,maxf(size.z,.6)),Vector3(0,-.1,0))]

static func railing(size: Vector3) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=maxf(.12,size.z)
	for y in [h*.5,h-.06]:add_box(pieces,Vector3(w,.12,d),Vector3(0,y,0))
	var segments=maxi(1,ceili(w/2))
	for i in range(segments+1):add_box(pieces,Vector3(.12,h,d),Vector3(-w*.5+w*i/segments,h*.5,0))
	return pieces

static func teleporter_frame(size: Vector3) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=maxf(.35,size.z)
	add_box(pieces,Vector3(w,.25,d),Vector3(0,.125,0))
	for side in [-1.0,1.0]:
		pieces.append(S.beam(Vector3(side*w*.5,.25,0),Vector3(side*w*.38,h*.78,0),.28,d))
		pieces.append(S.beam(Vector3(side*w*.38,h*.78,0),Vector3(side*w*.2,h,0),.28,d))
	add_box(pieces,Vector3(w*.4,.25,d),Vector3(0,h,0))
	return pieces

static func strut(size: Vector3) -> Array:
	var a=Vector3(-size.x*.5,0,-size.z*.5);var b=Vector3(size.x*.5,size.y,size.z*.5)
	return [S.beam(a,b,.4,.5),S.box(Vector3(1,.2,.8),a),S.box(Vector3(1,.2,.8),b)]

static func walkway_cover(size: Vector3) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]:
			add_box(pieces,Vector3(.25,h,.25),Vector3(x*(w-.25)*.5,h*.5,z*(d-.25)*.5))
			pieces.append(S.beam(Vector3(x*(w-.25)*.5,h*.65,z*(d-.25)*.5),Vector3(x*w*.25,h,z*(d-.25)*.5),.18,.2))
	add_box(pieces,Vector3(w,.25,d),Vector3(0,h-.125,0))
	return pieces

static func opening_wall(size: Vector3, variant: String, window: bool, glass: bool=false, opening: float=2.0) -> Array:
	if not window:return portal(size.x,size.y,size.z,opening,size.y-.5)
	var count=2 if variant=="double" else (4 if variant=="coliseum" else 1)
	var pieces=[];var unit=size.x/count
	for i in count:
		var opening_width=unit*.62
		var sill=minf(.85,size.y*.25) if window else 0.0
		var opening_height=size.y-sill-.45
		var center_x=-size.x*.5+unit*(i+.5)
		add_local(pieces,portal(unit,size.y,size.z,opening_width,opening_height,sill),Transform3D(Basis.IDENTITY,Vector3(center_x,0,0)))
		if glass:pieces.append(pane(Vector3(opening_width,opening_height,.08),Vector3(center_x,sill+opening_height*.5,0)))
	return pieces

static func wall(size: Vector3, variant: String) -> Array:
	var pieces=[]
	if variant=="corner":
		var thick=minf(.4,minf(size.x,size.z)*.2)
		add_box(pieces,Vector3(size.x,size.y,thick),Vector3(0,size.y*.5,-size.z*.5+thick*.5))
		add_box(pieces,Vector3(thick,size.y,size.z-thick),Vector3(-size.x*.5+thick*.5,size.y*.5,thick*.5))
	elif variant=="curved":
		var radius=maxf(size.x,size.z);var segments=8;var arc=PI*.5/segments
		for i in segments:
			var angle=arc*(i+.5)
			add_box(pieces,Vector3(2*radius*sin(arc*.5)+.04,size.y,.3),Vector3(sin(angle)*radius,size.y*.5,cos(angle)*radius),Basis(Vector3.UP,angle))
	else:
		add_box(pieces,size,Vector3(0,size.y*.5,0))
		if variant=="coliseum":
			var count=maxi(2,roundi(size.x/4))
			for i in range(count+1):add_box(pieces,Vector3(.18,size.y,.15),Vector3(-size.x*.5+size.x*i/count,size.y*.5,size.z*.5+.05))
	return pieces

static func tunnel(size: Vector3) -> Array:
	var pieces=[];var w=size.x;var h=size.y;var d=size.z;var thick=.3
	add_box(pieces,Vector3(w,.25,d),Vector3(0,-.125,0));add_box(pieces,Vector3(w,.3,d),Vector3(0,h-.15,0))
	for x in [-1.0,1.0]:add_box(pieces,Vector3(thick,h-.3,d),Vector3(x*(w-thick)*.5,(h-.3)*.5,0))
	for z in [-1.0,1.0]:
		for x in [-1.0,1.0]:pieces.append(S.beam(Vector3(x*(w-.6)*.5,0,z*(d-.2)*.5),Vector3(x*w*.32,h-.3,z*(d-.2)*.5),.2,.25))
	return pieces
