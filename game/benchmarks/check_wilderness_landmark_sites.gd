extends SceneTree
const Ring=preload("res://world/terrain_drive_ring.gd")
const Landmarks=preload("res://world/wilderness_landmarks.gd")
func _initialize():run.call_deferred()
func run():
	var landmarks=Landmarks.new()
	var tower=landmarks.tapered(78.0)
	var normals: PackedVector3Array=tower.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert(normals[0].z<0.0,"Front face must point outward")
	assert(is_zero_approx(Landmarks.LATERAL))
	assert(Landmarks.ARCS.size()==4)
	for i in range(1,Landmarks.ARCS.size()):assert(is_equal_approx(Landmarks.ARCS[i]-Landmarks.ARCS[i-1],50000.0))
	for height in Landmarks.HEIGHTS:assert(height>=3600)
	landmarks.free();print("LANDMARK_SITES_PASS");quit()
