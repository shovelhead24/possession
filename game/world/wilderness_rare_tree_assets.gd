extends RefCounted
# Reproducible structural recipes; original meshes and materials are never mutated.
const VERSION = 1
const UPRIGHT = .40
const CROWN_CUT = .25

static func generate(source_lods: Array, definition: Dictionary) -> Array[Mesh]:
	var result: Array[Mesh]=[]
	for i in 3:result.append(_build(source_lods[i],definition))
	var height=maxf(.001,result[0].get_aabb().end.y)
	for i in 3:
		result[i]=_normalize_y(result[i],1.0/height)
		result[i].resource_name=str(definition.id)+"_lod"+str(i)
	# A coherent source mesh remains available if a bake is absent.
	result.append(result[2])
	for mesh in result:mesh.set_meta("rare_tree_recipe",{"version":VERSION,"definition":definition.duplicate(true),"normalization_height":height})
	return result

static func _build(source: Mesh, definition: Dictionary) -> ArrayMesh:
	var outputs=[];var bark=-1
	for s in source.get_surface_count():
		outputs.append(_buffer())
		if bark<0 and not source.surface_get_material(s) is ShaderMaterial:bark=s
	var family: String=definition.family;var q: Dictionary=definition.parameters
	var crowns: Array=q.get("crowns",[{}]) if family=="forked" else [{}]
	for s in source.get_surface_count():
		var arrays=source.surface_get_arrays(s);var leaf=source.surface_get_material(s) is ShaderMaterial
		var groups=_groups(arrays) if leaf else [_triangles(arrays)]
		for group in groups:
			if leaf and not _keep(_center(group),definition):continue
			for crown in crowns:
				for triangle in group:
					var polygon: Array=triangle
					if family=="forked":polygon=_clip(triangle,CROWN_CUT,true)
					elif family=="broken_topped":polygon=_clip(triangle,q.break_y,false)
					elif family=="old_sparse" and leaf:polygon=_clip(triangle,q.leaf_top,false)
					for k in range(1,polygon.size()-1):_emit(outputs[s],[_mapped(polygon[0],definition,crown),_mapped(polygon[k],definition,crown),_mapped(polygon[k+1],definition,crown)])
	if bark>=0:
		var radius=.003
		for p in source.surface_get_arrays(bark)[Mesh.ARRAY_VERTEX]:
			if p.y<=.08:radius=maxf(radius,Vector2(p.x,p.z).length())
		radius=clampf(radius,.003,.020)
		if family=="forked":
			var joint=Vector3(0,maxf(UPRIGHT,q.fork_y),0)
			_frustum(outputs[bark],Vector3.ZERO,joint,radius,radius*.72)
			for crown in crowns:_frustum(outputs[bark],joint,crown.anchor,radius*.64,radius*.52*crown.width)
		else:
			var count: int=q.get("dead_limbs",0);var top=maxf(.46,float(q.get("break_y",.98))-.09)
			for i in count:
				var y=lerpf(.46,top,float(i+1)/(count+1));var angle=_noise(definition.seed,i,31)*TAU
				var length=float(q.get("limb_length",.2))*lerpf(.70,1.15,_noise(definition.seed,i,32));var lift=float(q.get("limb_lift",.035))
				var a=_warp(Vector3(0,y,0),definition,{})
				var b=_warp(Vector3(sin(angle)*length*.48,y+lift*.25,cos(angle)*length*.48),definition,{})
				var c=_warp(Vector3(sin(angle)*length,minf(1,y+lift),cos(angle)*length),definition,{})
				_frustum(outputs[bark],a,b,radius*.48,radius*.24);_frustum(outputs[bark],b,c,radius*.24,.0015)
			if family=="broken_topped":_frustum(outputs[bark],_warp(Vector3(0,q.break_y-.028,0),definition,{}),_warp(Vector3(0,q.break_y+.014,0),definition,{}),radius*.60,radius*.48,definition.seed)
	return _assemble(source,outputs)

static func _warp(p: Vector3, definition: Dictionary, crown: Dictionary) -> Vector3:
	var q: Dictionary=definition.parameters
	if definition.family=="forked":
		var crown_u=(p.y-CROWN_CUT)/(1-CROWN_CUT)
		var crown_xz=Vector2(p.x,p.z).rotated(crown.yaw)*crown.width+crown.bend*crown_u*crown_u
		return crown.anchor+Vector3(crown_xz.x,crown_u*crown.height,crown_xz.y)
	if p.y<=UPRIGHT:return p
	var u=clampf((p.y-UPRIGHT)/(1-UPRIGHT),0,1);var bend: Vector2=q.get("bend",Vector2.ZERO)
	var xz=Vector2(p.x,p.z).rotated(float(q.get("twist",0))*u*u)*lerpf(1,float(q.get("taper",1)),u)
	xz+=bend*u*u+Vector2(-bend.y,bend.x)*float(q.get("curl",0))*sin(PI*u)*u
	return Vector3(xz.x,UPRIGHT+(p.y-UPRIGHT)*(1-float(q.get("compression",0))*u),xz.y)

static func _mapped(v: Dictionary, definition: Dictionary, crown: Dictionary) -> Dictionary:
	var p: Vector3=v.p;const E=.0002
	var dx=(_warp(p+Vector3(E,0,0),definition,crown)-_warp(p-Vector3(E,0,0),definition,crown))/(2*E)
	var dy=(_warp(p+Vector3(0,E,0),definition,crown)-_warp(p-Vector3(0,E,0),definition,crown))/(2*E)
	var dz=(_warp(p+Vector3(0,0,E),definition,crown)-_warp(p-Vector3(0,0,E),definition,crown))/(2*E)
	var jacobian=Basis(dx,dy,dz);var normal: Vector3=v.n
	if absf(jacobian.determinant())>.000001:normal=jacobian.inverse().transposed()*normal
	return {"p":_warp(p,definition,crown),"n":normal.normalized(),"uv":v.uv,"c":v.c}

static func _keep(center: Vector3, definition: Dictionary) -> bool:
	if definition.family not in ["old_sparse","broken_topped"]:return true
	var q: Dictionary=definition.parameters;var angle=fposmod(atan2(center.z,center.x)+PI,TAU)
	var bias: Vector2=q.get("bias",Vector2.ZERO)
	var chance=clampf(float(q.get("keep",1))+Vector2(center.x,center.z).normalized().dot(bias)*.45,.05,1)
	return _noise(definition.seed,int(floor(center.y*8)),int(floor(angle/TAU*8)))<chance

static func _noise(seed: int, a: int, b: int) -> float:
	var n=(seed*73856093 ^ a*19349663 ^ b*83492791)&0x7fffffff
	n=((n ^ (n >> 13))*1274126177)&0x7fffffff
	return float(n)/2147483647.0

static func _clip(triangle: Array, height: float, above: bool) -> Array:
	var polygon=[]
	for i in triangle.size():
		var a: Dictionary=triangle[i];var b: Dictionary=triangle[(i+1)%triangle.size()]
		var ay: float=a.p.y-height;var by: float=b.p.y-height
		var ai=ay>=0 if above else ay<=0;var bi=by>=0 if above else by<=0
		if ai:polygon.append(a)
		if ai!=bi:
			var t=clampf(ay/(ay-by),0,1)
			polygon.append({"p":a.p.lerp(b.p,t),"n":a.n.lerp(b.n,t).normalized(),"uv":a.uv.lerp(b.uv,t),"c":a.c.lerp(b.c,t)})
	return polygon

static func _buffer() -> Dictionary:return {"v":[],"n":[],"uv":[],"c":[],"t":[]}
static func _triangles(arrays: Array) -> Array:
	var result=[];var indices=PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX]!=null:indices=arrays[Mesh.ARRAY_INDEX]
	var count=indices.size() if not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size()
	for i in range(0,count-2,3):
		var triangle=[]
		for j in 3:
			var ix: int=indices[i+j] if not indices.is_empty() else i+j
			triangle.append({"p":arrays[Mesh.ARRAY_VERTEX][ix],"n":arrays[Mesh.ARRAY_NORMAL][ix] if arrays[Mesh.ARRAY_NORMAL]!=null else Vector3.UP,"uv":arrays[Mesh.ARRAY_TEX_UV][ix] if arrays[Mesh.ARRAY_TEX_UV]!=null else Vector2.ZERO,"c":arrays[Mesh.ARRAY_COLOR][ix] if arrays[Mesh.ARRAY_COLOR]!=null else Color.WHITE})
		result.append(triangle)
	return result

static func _find(parents: Array, index: int) -> int:
	var at=index
	while parents[at]!=at:at=parents[at]
	while parents[index]!=index:
		var next: int=parents[index];parents[index]=at;index=next
	return at

static func _groups(arrays: Array) -> Array:
	var triangles=_triangles(arrays);var parents=[];var owners={};var normals=[]
	for i in triangles.size():
		parents.append(i)
		var face_a: Vector3=triangles[i][0].p;var face_b: Vector3=triangles[i][1].p;var face_c: Vector3=triangles[i][2].p
		normals.append((face_b-face_a).cross(face_c-face_a).normalized())
	for i in triangles.size():
		var keys: Array[String]=[]
		for v in triangles[i]:keys.append(str(Vector3i((v.p*100000).round())))
		for edge in 3:
			var ka=keys[edge];var kb=keys[(edge+1)%3];var key=ka+"|"+kb if ka<kb else kb+"|"+ka
			if owners.has(key):
				var other: int=owners[key]
				if absf(normals[i].dot(normals[other]))>.95:
					var root_a=_find(parents,i);var root_b=_find(parents,other)
					if root_a!=root_b:parents[root_a]=root_b
			else:owners[key]=i
	var groups={}
	for i in triangles.size():
		var at=_find(parents,i)
		if not groups.has(at):groups[at]=[]
		groups[at].append(triangles[i])
	return groups.values()

static func _center(group: Array) -> Vector3:
	var low=Vector3(INF,INF,INF);var high=Vector3(-INF,-INF,-INF)
	for triangle in group:
		for v in triangle:low=low.min(v.p);high=high.max(v.p)
	return (low+high)*.5

static func _emit(dst: Dictionary, triangle: Array):
	var p0: Vector3=triangle[0].p;var p1: Vector3=triangle[1].p;var p2: Vector3=triangle[2].p
	if (p1-p0).cross(p2-p0).length_squared()<1e-14:return
	var a: Vector2=triangle[1].uv-triangle[0].uv;var b: Vector2=triangle[2].uv-triangle[0].uv;var det=a.x*b.y-a.y*b.x
	var raw_t=(p1-p0).normalized();var raw_b=(p2-p0).normalized()
	if absf(det)>1e-9:raw_t=((p1-p0)*b.y-(p2-p0)*a.y)/det;raw_b=((p2-p0)*a.x-(p1-p0)*b.x)/det
	for v in triangle:
		var normal: Vector3=v.n.normalized();var tangent=(raw_t-normal*normal.dot(raw_t)).normalized()
		if tangent.length_squared()<.5:tangent=normal.cross(Vector3.RIGHT if absf(normal.x)<.9 else Vector3.UP).normalized()
		dst.v.append(v.p);dst.n.append(normal);dst.uv.append(v.uv);dst.c.append(v.c)
		dst.t.append_array([tangent.x,tangent.y,tangent.z,-1.0 if normal.cross(tangent).dot(raw_b)<0 else 1.0])

static func _assemble(source: Mesh, outputs: Array) -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for s in outputs.size():
		var data: Dictionary=outputs[s]
		if data.v.is_empty():continue
		var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array(data.v);arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array(data.n);arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array(data.uv);arrays[Mesh.ARRAY_COLOR]=PackedColorArray(data.c);arrays[Mesh.ARRAY_TANGENT]=PackedFloat32Array(data.t)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(mesh.get_surface_count()-1,source.surface_get_material(s))
	return mesh

static func _custom_triangle(dst: Dictionary, a: Vector3, b: Vector3, c: Vector3, hint: Vector3, ua: Vector2, ub: Vector2, uc: Vector2):
	if (b-a).cross(c-a).dot(hint)>0:
		var swap=b;b=c;c=swap;var swap_uv=ub;ub=uc;uc=swap_uv
	var normal=-(b-a).cross(c-a).normalized()
	_emit(dst,[{"p":a,"n":normal,"uv":ua,"c":Color.WHITE},{"p":b,"n":normal,"uv":ub,"c":Color.WHITE},{"p":c,"n":normal,"uv":uc,"c":Color.WHITE}])

static func _frustum(dst: Dictionary, a: Vector3, b: Vector3, r0: float, r1: float, jagged_seed: int=0):
	var length=a.distance_to(b)
	if length<.00001:return
	var axis=(b-a)/length;var right=axis.cross(Vector3.UP if absf(axis.y)<.95 else Vector3.RIGHT).normalized();var forward=axis.cross(right).normalized()
	var lower=[];var upper=[];var radial=[];const SIDES=8
	for i in SIDES:
		var angle=TAU*float(i)/SIDES;var outward=right*cos(angle)+forward*sin(angle)
		var spike=(_noise(jagged_seed,i,19)-.5)*length*.8 if jagged_seed!=0 else 0.
		radial.append(outward);lower.append(a+outward*r0);upper.append(b+outward*r1+axis*spike)
	for i in SIDES:
		var j=(i+1)%SIDES;var u0=float(i)/SIDES;var u1=float(i+1)/SIDES;var v=length*8;var normal: Vector3=(radial[i]+radial[j]).normalized()
		_custom_triangle(dst,lower[i],upper[i],upper[j],normal,Vector2(u0,0),Vector2(u0,v),Vector2(u1,v));_custom_triangle(dst,lower[i],upper[j],lower[j],normal,Vector2(u0,0),Vector2(u1,v),Vector2(u1,0))
		_custom_triangle(dst,a,lower[j],lower[i],-axis,Vector2(.5,.5),Vector2(1,1),Vector2(0,1));_custom_triangle(dst,b,upper[i],upper[j],axis,Vector2(.5,.5),Vector2(0,1),Vector2(1,1))

static func _normalize_y(source: Mesh, scale: float) -> ArrayMesh:
	var outputs=[]
	for s in source.get_surface_count():
		var dst=_buffer()
		for triangle in _triangles(source.surface_get_arrays(s)):
			for v in triangle:
				v.p=Vector3(v.p.x,v.p.y*scale,v.p.z);v.n=Vector3(v.n.x,v.n.y/scale,v.n.z).normalized()
			_emit(dst,triangle)
		outputs.append(dst)
	return _assemble(source,outputs)
