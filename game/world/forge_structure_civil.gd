extends RefCounted
## Civil recipes use shared 4 m plan units and 3 m storeys. Every opening is
## assembled from convex pieces: the displayed surface and collision agree.
const Shapes=preload("res://world/forge_structure_shapes.gd")

static func build(entry: Dictionary) -> Array:
	var params: Dictionary=entry.get("params",{})
	var size: Vector3=params.get("size",Vector3(4,3,4))
	var variant: String=params.get("variant","")
	match entry.get("recipe",""):
		"block":return [Shapes.box(size)]
		"bridge":return bridge(size,variant)
		"platform":return platform(size,variant,params)
		"incline":return incline(size,variant,params)
		"rock":return rock(size,variant,int(params.get("seed",variant.hash())))
		"grid":return grid(size,float(params.get("spacing",4.0)))
	return []

static func bridge(size: Vector3, variant: String) -> Array:
	var result=[]
	var thickness=minf(.4,size.y*.4)
	# Parallel walking faces remain level; diagonal bridge variants have a
	# diagonal footprint rather than a tilted walking surface.
	var width=minf(4.0,size.x*.35) if variant.begins_with("diagonal") else size.x
	var shear=(size.x-width)*.5 if variant.begins_with("diagonal") else 0.0
	var polygon=[Vector2(-width*.5-shear,-size.z*.5),Vector2(width*.5-shear,-size.z*.5),Vector2(width*.5+shear,size.z*.5),Vector2(-width*.5+shear,size.z*.5)]
	result.append(extrude(polygon,-thickness*.5,thickness*.5))
	for side in [-1.0,1.0]:
		var a=Vector3(side*(width*.5-.15)-shear,thickness*.5+.35,-size.z*.5)
		var b=Vector3(side*(width*.5-.15)+shear,thickness*.5+.35,size.z*.5)
		result.append(Shapes.beam(a,b,.14,.18))
		for t in [0.0,.25,.5,.75,1.0]:
			var at=a.lerp(b,t);at.y=thickness*.5+.175
			result.append(Shapes.box(Vector3(.14,.35,.14),at))
	return result

static func platform(size: Vector3, variant: String, params: Dictionary) -> Array:
	var result=[]
	var thickness=minf(.45,maxf(.2,size.y*.15))
	match variant:
		"dish","dish_open":
			return dish(size,variant=="dish_open",int(params.get("segments",32)))
		"corner_45":
			return [extrude([Vector2(-size.x*.5,-size.z*.5),Vector2(size.x*.5,-size.z*.5),Vector2(-size.x*.5,size.z*.5)],-thickness*.5,thickness*.5)]
		"corner_2x2","corner_4x4":
			var width=minf(size.x,size.z)*.35
			return [Shapes.box(Vector3(size.x,thickness,width),Vector3(0,0,-size.z*.5+width*.5)),Shapes.box(Vector3(width,thickness,size.z-width),Vector3(-size.x*.5+width*.5,0,width*.5))]
		"y","y_large":
			var radius=minf(size.x,size.z)*.5
			var width=radius*.48
			result.append(Shapes.cylinder(width*.7,thickness,12))
			for i in 3:
				var direction=Vector3(sin(i*TAU/3),0,cos(i*TAU/3))
				result.append(Shapes.beam(Vector3.ZERO,direction*radius,width,thickness))
			return result
		"landing_pad":
			var polygon=[]
			for i in 8:polygon.append(Vector2(cos(i*TAU/8)*size.x*.5,sin(i*TAU/8)*size.z*.5))
			result.append(extrude(polygon,-thickness*.5,thickness*.5))
			for x in [-.32,.32]:
				for z in [-.32,.32]:result.append(Shapes.box(Vector3(.5,maxf(.4,size.y-thickness),.5),Vector3(x*size.x,-size.y*.5,z*size.z)))
			return result
		"ramped":
			var run=size.z*.25;var height=maxf(.5,size.y)
			result.append(Shapes.box(Vector3(size.x,thickness,size.z*.5),Vector3(0,height*.5-thickness*.5,0)))
			for side in [-1.0,1.0]:
				var basis=Basis(Vector3.UP,PI if side<0 else 0.0)
				result.append(Shapes.wedge(Vector3(size.x,height,run),Vector3(0,0,side*(size.z*.25+run*.5)),basis))
			return result
		"staircase":
			var count=maxi(4,int(params.get("steps",ceili(size.y/.1875))))
			for i in count:
				var height=size.y*float(i+1)/count
				result.append(Shapes.box(Vector3(size.x,height,size.z/count),Vector3(0,-size.y*.5+height*.5,size.z*.5-size.z*(i+.5)/count)))
			return result
		"sniper_nest":
			result.append(Shapes.box(Vector3(size.x,thickness,size.z)))
			var wall_height=minf(1.2,maxf(.75,size.y*.45))
			for side in [-1.0,1.0]:result.append(Shapes.box(Vector3(.3,wall_height,size.z),Vector3(side*(size.x*.5-.15),thickness*.5+wall_height*.5,0)))
			result.append(Shapes.box(Vector3(size.x,wall_height,.3),Vector3(0,thickness*.5+wall_height*.5,-size.z*.5+.15)))
			return result
		_:
			result.append(Shapes.box(Vector3(size.x,thickness,size.z)))
			# A shallow underside spine distinguishes structural decks from blocks.
			if size.y>thickness+.1:result.append(Shapes.box(Vector3(size.x*.65,minf(size.y-thickness,.45),size.z*.65),Vector3(0,-thickness*.5-.2,0)))
	return result

static func incline(size: Vector3, variant: String, params: Dictionary) -> Array:
	if variant.begins_with("circular"):
		return circular_ramp(size,float(params.get("angle",PI)),int(params.get("segments",32)))
	if variant=="stunt":return stunt_ramp(size,int(params.get("segments",20)))
	if variant.begins_with("bank"):
		# A bank rises across its width; rotate a continuous wedge 90 degrees.
		return [Shapes.wedge(Vector3(size.z,size.y,size.x),Vector3.ZERO,Basis(Vector3.UP,PI*.5))]
	var result=[Shapes.wedge(size)]
	if variant.begins_with("bridge"):
		for side in [-1.0,1.0]:
			var a=Vector3(side*(size.x*.5-.12),size.y*.5+.3,-size.z*.5)
			var b=Vector3(side*(size.x*.5-.12),-size.y*.5+.3,size.z*.5)
			result.append(Shapes.beam(a,b,.14,.14))
	return result

static func circular_ramp(size: Vector3, angle: float, segments: int) -> Array:
	var result=[]
	segments=clampi(segments,16,96)
	var outer=minf(size.x,size.z)*.5
	var inner=outer*.5
	var thickness=minf(.3,size.y*.2)
	for i in segments:
		var t0=float(i)/segments;var t1=float(i+1)/segments
		var a0=-angle*.5+angle*t0;var a1=-angle*.5+angle*t1
		var y0=-size.y*.5+size.y*t0;var y1=-size.y*.5+size.y*t1
		var a=Vector3(sin(a0)*inner,y0,cos(a0)*inner)
		var b=Vector3(sin(a0)*outer,y0,cos(a0)*outer)
		var c=Vector3(sin(a1)*outer,y1,cos(a1)*outer)
		var d=Vector3(sin(a1)*inner,y1,cos(a1)*inner)
		# Triangles are planar. Adjacent segments share exactly the same top
		# endpoints, giving continuous collision with no stair risers.
		result.append(triangle_slab(a,b,c,thickness));result.append(triangle_slab(a,c,d,thickness))
	return result

static func stunt_ramp(size: Vector3,count: int) -> Array:
	var result=[];var thickness=minf(.3,size.y*.15)
	count=clampi(count,12,64)
	for i in count:
		var t0=float(i)/count;var t1=float(i+1)/count
		var z0=size.z*.5-size.z*t0;var z1=size.z*.5-size.z*t1
		var y0=-size.y*.5+size.y*t0*t0;var y1=-size.y*.5+size.y*t1*t1
		var a=Vector3(-size.x*.5,y0,z0);var b=Vector3(size.x*.5,y0,z0)
		var c=Vector3(size.x*.5,y1,z1);var d=Vector3(-size.x*.5,y1,z1)
		result.append(triangle_slab(a,b,c,thickness));result.append(triangle_slab(a,c,d,thickness))
	return result

static func dish(size: Vector3, opened: bool,count: int) -> Array:
	var result=[];var thickness=.25
	count=clampi(count,16,64)
	var start=PI*.125 if opened else 0.0
	var angle=TAU-PI*.25 if opened else TAU
	var center=Vector3(0,-size.y*.5,0)
	for i in count:
		var a=start+angle*float(i)/count;var b=start+angle*float(i+1)/count
		var p=Vector3(cos(a)*size.x*.5,size.y*.5,sin(a)*size.z*.5)
		var q=Vector3(cos(b)*size.x*.5,size.y*.5,sin(b)*size.z*.5)
		result.append(triangle_slab(center,p,q,thickness))
	return result

static func rock(size: Vector3, variant: String, seed_value: int) -> Array:
	if variant=="arch":return rock_arch(size,seed_value)
	var rng=RandomNumberGenerator.new();rng.seed=seed_value
	var count=9;var vertices=[];var faces=[];var outline=[]
	for i in count:
		var angle=i*TAU/count
		var radius=rng.randf_range(.94,1.06)
		outline.append(Vector2(cos(angle)*size.x*.5*radius,sin(angle)*size.z*.5*radius))
	var lean=Vector2(rng.randf_range(-.12,.12)*size.x,rng.randf_range(-.12,.12)*size.z)
	for ring in [[-.5,.65],[-.2,1.0],[.3,.8],[.5,.45]]:
		for point in outline:vertices.append(Vector3(point.x*ring[1]+lean.x*ring[0],size.y*ring[0],point.y*ring[1]+lean.y*ring[0]))
	var bottom=[];var top=[]
	for i in count:bottom.append(i);top.append(3*count+i)
	faces.append(bottom);faces.append(top)
	for ring in 3:
		for i in count:
			var next=(i+1)%count
			faces.append([ring*count+i,ring*count+next,(ring+1)*count+next,(ring+1)*count+i])
	return [Shapes.prism(vertices,faces)]

static func rock_arch(size: Vector3, seed_value: int) -> Array:
	var result=[];var count=12;var rng=RandomNumberGenerator.new();rng.seed=seed_value
	var outer=[]
	for i in count+1:outer.append(1.0 if i in [0,count] else rng.randf_range(.97,1.04))
	for i in count:
		var a=float(i)*PI/count;var b=float(i+1)*PI/count
		var polygon=[Vector2(cos(a)*size.x*.29,-size.y*.5+sin(a)*size.y*.70),Vector2(cos(a)*size.x*.5*outer[i],-size.y*.5+sin(a)*size.y*outer[i]),Vector2(cos(b)*size.x*.5*outer[i+1],-size.y*.5+sin(b)*size.y*outer[i+1]),Vector2(cos(b)*size.x*.29,-size.y*.5+sin(b)*size.y*.70)]
		var vertices=[]
		for z in [-size.z*.5,size.z*.5]:
			for point in polygon:vertices.append(Vector3(point.x,point.y,z))
		result.append(Shapes.prism(vertices,[[0,1,2,3],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]))
	return result

static func grid(size: Vector3, spacing: float) -> Array:
	var result=[];var thickness=.035
	var nx=clampi(roundi(size.x/maxf(.25,spacing)),1,64)
	var nz=clampi(roundi(size.z/maxf(.25,spacing)),1,64)
	for i in nx+1:result.append(Shapes.box(Vector3(thickness,thickness,size.z),Vector3(-size.x*.5+size.x*i/nx,0,0)))
	for i in nz+1:result.append(Shapes.box(Vector3(size.x,thickness,thickness),Vector3(0,0,-size.z*.5+size.z*i/nz)))
	return result

static func extrude(polygon: Array, low: float, high: float) -> Dictionary:
	var vertices=[];var faces=[];var bottom=[];var top=[];var count=polygon.size()
	for height in [low,high]:
		for point in polygon:vertices.append(Vector3(point.x,height,point.y))
	for i in count:bottom.append(i);top.append(count+i)
	faces.append(bottom);faces.append(top)
	for i in count:faces.append([i,(i+1)%count,(i+1)%count+count,i+count])
	return Shapes.prism(vertices,faces)

static func triangle_slab(a: Vector3,b: Vector3,c: Vector3,thickness: float) -> Dictionary:
	return Shapes.prism([a,b,c,a-Vector3.UP*thickness,b-Vector3.UP*thickness,c-Vector3.UP*thickness],[[0,1,2],[3,4,5],[0,1,4,3],[1,2,5,4],[2,0,3,5]])
