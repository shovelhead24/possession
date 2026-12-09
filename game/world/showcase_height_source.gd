extends RefCounted
## Read the exact accepted showcase mesh as a reusable heightfield base.
## Heights are ring-relative metres. This is a read-only building block: it
## does not replace scene meshes, collisions, or the existing SDF editor.
const N=192
const HALF=2400.0
const STEP=25.0
var heights=PackedFloat32Array()
var site: Dictionary
var base_hash=""
func load_site(info: Dictionary, node: Node3D) -> bool:
	site=info.duplicate(true)
	heights.resize((N+1)*(N+1));heights.fill(NAN)
	var count=0
	for child in node.get_children():
		if not child is MeshInstance3D or child.material_override or not child.mesh:continue
		var a=child.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
		var h: PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
		if uv.size()!=h.size():return false
		for i in uv.size():
			var x=roundi((uv[i].x+HALF)/STEP);var z=roundi((uv[i].y+HALF)/STEP)
			if x<0 or x>N or z<0 or z>N:return false
			var index=z*(N+1)+x
			if is_finite(heights[index]):
				if not is_equal_approx(heights[index],h[i].x):return false
			else:heights[index]=h[i].x;count+=1
	if count!=(N+1)*(N+1):return false
	base_hash=FileAccess.get_sha256("res://assets/showcases/"+str(site.id)+".scn")
	return not base_hash.is_empty()
func surface_height(point: Vector2) -> float:
	if heights.size()!=(N+1)*(N+1):return NAN
	var x=(point.x-float(site.arc)+HALF)/STEP
	var z=(point.y-float(site.lateral)+HALF)/STEP
	if x<0.0 or x>N or z<0.0 or z>N:return NAN
	var ix=mini(floori(x),N-1);var iz=mini(floori(z),N-1)
	var fx=x-ix;var fz=z-iz;var k=iz*(N+1)+ix
	var a=heights[k];var b=heights[k+1];var c=heights[k+N+1];var d=heights[k+N+2]
	# Match the mesh diagonal, not a bilinear surface between its triangles.
	var h=a+(b-a)*fx+(c-a)*fz if fx+fz<=1.0 else d+(c-d)*(1.0-fx)+(b-d)*(1.0-fz)
	return float(site.base)+h
func sample_density(point: Vector3) -> float:
	# This is a vertical heightfield density, not a true Euclidean distance.
	return point.y-surface_height(Vector2(point.x,point.z))
