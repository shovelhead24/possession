extends SceneTree
const Source=preload("res://world/showcase_height_source.gd")
func _initialize():
	var sites=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))
	for site in sites:
		var node=(load("res://assets/showcases/"+site.id+".scn") as PackedScene).instantiate()
		var source=Source.new();assert(source.load_site(site,node),"Could not load accepted showcase mesh")
		for child in node.get_children():
			if not child is MeshInstance3D or child.material_override or not child.mesh:continue
			var arrays=child.mesh.surface_get_arrays(0)
			var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var h: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
			for i in uv.size():
				var p=Vector2(site.arc+uv[i].x,site.lateral+uv[i].y)
				assert(absf(source.surface_height(p)-(float(site.base)+h[i].x))<.01)
		var k=77*193+82
		var a=source.heights[k];var b=source.heights[k+1];var c=source.heights[k+193];var d=source.heights[k+194]
		for fraction in [Vector2(.25,.25),Vector2(.75,.75)]:
			var expected=a+(b-a)*fraction.x+(c-a)*fraction.y if fraction.x+fraction.y<=1.0 else d+(c-d)*(1.0-fraction.x)+(b-d)*(1.0-fraction.y)
			var point=Vector2(site.arc-2400+(82+fraction.x)*25,site.lateral-2400+(77+fraction.y)*25)
			assert(absf(source.surface_height(point)-(float(site.base)+expected))<.01)
		assert(is_nan(source.surface_height(Vector2(site.arc+2401,site.lateral))))
		assert(source.base_hash.length()==64)
		node.free()
	print("SHOWCASE_HEIGHT_SOURCE_PASS");quit()
