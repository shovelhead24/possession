extends RefCounted
## Deterministic convex building primitives shared by visuals, physics and shots.
static func box(size: Vector3, center := Vector3.ZERO, basis := Basis.IDENTITY) -> Dictionary:
	var shape=BoxShape3D.new();shape.size=size
	var mesh=BoxMesh.new();mesh.size=size
	var planes=[]
	for axis in 3:
		var normal=Vector3.ZERO;normal[axis]=1
		planes.append(Plane(normal,size[axis]*.5));planes.append(Plane(-normal,size[axis]*.5))
	return {"shape":shape,"pose":Transform3D(basis,center),"mesh":mesh,"planes":planes}

static func prism(vertices: PackedVector3Array, faces: Array, pose := Transform3D.IDENTITY) -> Dictionary:
	var center=Vector3.ZERO
	for vertex in vertices:center+=vertex
	center/=vertices.size()
	var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var planes=[]
	for face in faces:
		if face.size()<3:continue
		var a=vertices[face[0]];var b=vertices[face[1]];var c=vertices[face[2]]
		var normal=(b-a).cross(c-a).normalized()
		if normal.length_squared()<.1:continue
		if normal.dot((a+b+c)/3.0-center)<0:normal=-normal
		planes.append(Plane(normal,normal.dot(a)))
		for i in range(1,face.size()-1):
			b=vertices[face[i]];c=vertices[face[i+1]]
			if (b-a).cross(c-a).dot(normal)>0:
				var swap=b;b=c;c=swap
			for vertex in [a,b,c]:surface.set_normal(normal);surface.add_vertex(vertex)
	var shape=ConvexPolygonShape3D.new();shape.points=vertices
	# BoxMesh is indexed; append_from must receive indexed prisms too so a
	# combined surface's index buffer also references these custom faces.
	surface.index()
	return {"shape":shape,"pose":pose,"mesh":surface.commit(),"planes":planes}

static func wedge(size: Vector3, center := Vector3.ZERO, basis := Basis.IDENTITY) -> Dictionary:
	var s=size*.5
	var vertices=PackedVector3Array([Vector3(-s.x,-s.y,-s.z),Vector3(s.x,-s.y,-s.z),Vector3(s.x,-s.y,s.z),Vector3(-s.x,-s.y,s.z),Vector3(-s.x,s.y,-s.z),Vector3(s.x,s.y,-s.z)])
	return prism(vertices,[[0,3,2,1],[0,1,5,4],[0,4,3],[1,2,5],[4,5,2,3]],Transform3D(basis,center))

static func cylinder(radius: float, height: float, sides := 12, center := Vector3.ZERO, basis := Basis.IDENTITY) -> Dictionary:
	var vertices=PackedVector3Array();var faces=[];var bottom=[];var top=[]
	for y in [-height*.5,height*.5]:
		for i in sides:
			var angle=TAU*float(i)/sides
			vertices.append(Vector3(cos(angle)*radius,y,sin(angle)*radius))
	for i in sides:
		bottom.append(i);top.append(sides+i)
		faces.append([i,(i+1)%sides,(i+1)%sides+sides,i+sides])
	faces.append(bottom);faces.append(top)
	return prism(vertices,faces,Transform3D(basis,center))

static func beam(a: Vector3, b: Vector3, width := .25, depth := .25) -> Dictionary:
	var y=(b-a).normalized()
	var x=y.cross(Vector3.FORWARD if absf(y.dot(Vector3.UP))>.95 else Vector3.UP).normalized()
	var z=x.cross(y).normalized()
	return box(Vector3(width,a.distance_to(b),depth),(a+b)*.5,Basis(x,y,z))
